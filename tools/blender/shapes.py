"""The solids that the robot is made of, with the module of Blender (bpy): lofts, prisms, turned pieces and tubes, that are
cut and joined with each other. As in the game: metres, y upwards, z forwards, and x to the left of who is modelled.

Everything is a Solid. A shell is a function of how much it grows, so that what covers it, what is sunk into it and
what is under it follow its surface: see inlay() and gap()."""
import math

import bmesh
import bpy
import numpy as np

#: The fine model is what is baked; the other one, what the triangles of the game come from.
fine = True
#: If something has been written since what it goes to last asked: see Model.add.
written = False

_AXES = {"x": 0, "y": 1, "z": 2}


def is_fine():
    """What is too small for the triangles of the game, as gaps and screws, is only made if this is so."""
    return fine


def around(count, radius, start=0.0):
    """Spots in a circle: (cosine, sine) times the radius. start: of the first one, in degrees."""
    return [(radius * math.cos(t), radius * math.sin(t)) for t in np.arange(count) / count * 2.0 * math.pi + math.radians(start)]


def scale_of(count, least=8):
    """How many sides something takes: fewer if it is not the fine model."""
    return max(int(count if fine else count * 0.5), least)


def _link(mesh):
    thing = bpy.data.objects.new("solid", mesh)
    bpy.context.scene.collection.objects.link(thing)
    return thing


def from_faces(points, faces):
    mesh = bpy.data.meshes.new("solid")
    mesh.from_pydata([tuple(map(float, p)) for p in points], [], [tuple(map(int, f)) for f in faces])
    mesh.validate()
    return Solid(_link(mesh))


class Solid:
    """A closed surface, whose faces look outwards."""

    def __init__(self, thing):
        self.thing = thing

    @property
    def is_empty(self):
        return len(self.thing.data.polygons) == 0

    def _with(self, other, what):
        others = other if isinstance(other, (list, tuple)) else [other]
        result = self
        for one in others:
            made, least = None, 1e9
            # Manifold is far faster and more robust, but it takes nothing with a hole in it.
            for solver, first in (("MANIFOLD", result), ("MANIFOLD", None), ("EXACT", result)):
                if made and (least < 1.01 or solver == "EXACT"):
                    break
                # What is left of a face, with a line cut into it, may be a face that no triangles fill well: then, triangles from the start.
                first = first or result.sliced("x", ())
                modifier = first.thing.modifiers.new("cut", "BOOLEAN")
                modifier.operation, modifier.object, modifier.solver = what, one.thing, solver
                graph = bpy.context.evaluated_depsgraph_get()
                mesh = bpy.data.meshes.new_from_object(first.thing.evaluated_get(graph))
                first.thing.modifiers.remove(modifier)
                over = _overfilled(mesh) if solver == "EXACT" or _is_closed(mesh) and len(mesh.polygons) else 1e9
                if over < least or solver == "EXACT":
                    made, least = mesh, over
                else:
                    bpy.data.meshes.remove(mesh)
            result = Solid(_link(made))
        return result

    def __sub__(self, other):
        return self._with(other, "DIFFERENCE")

    def __and__(self, other):
        return self._with(other, "INTERSECT")

    def __or__(self, other):
        return self._with(other, "UNION")

    def _points(self):
        points = np.empty(len(self.thing.data.vertices) * 3, np.float32)
        self.thing.data.vertices.foreach_get("co", points)
        return points.reshape(-1, 3).astype(float)

    def warp(self, change, flips=False):
        """The same with its points where a function takes them. flips: if it turns it inside out."""
        mesh = self.thing.data.copy()
        mesh.vertices.foreach_set("co", change(self._points()).astype(np.float32).ravel())
        if flips:
            mesh.flip_normals()
        mesh.update()
        return Solid(_link(mesh))

    def move(self, x=0.0, y=0.0, z=0.0):
        return self.warp(lambda p: p + [x, y, z])

    def turn(self, axis, degrees, about=(0.0, 0.0, 0.0)):
        matrix, about = rotation(axis, degrees), np.array(about)
        return self.warp(lambda p: (p - about) @ matrix.T + about)

    def round(self, by, steps=3, least=25.0):
        """With its edges round, those that turn more than so many degrees: what is seen from afar needs edges that catch the light."""
        modifier = self.thing.modifiers.new("round", "BEVEL")
        modifier.width, modifier.segments, modifier.limit_method, modifier.angle_limit = by, steps, "ANGLE", math.radians(least)
        modifier.offset_type, modifier.use_clamp_overlap = "OFFSET", True
        mesh = bpy.data.meshes.new_from_object(self.thing.evaluated_get(bpy.context.evaluated_depsgraph_get()))
        self.thing.modifiers.remove(modifier)
        return Solid(_link(mesh))

    def sliced(self, axis, places):
        """The same, with its faces cut at some places along an axis: what is bent needs points where it bends."""
        mesh = bmesh.new()
        mesh.from_mesh(self.thing.data)
        # A face with a hollow would not bend well.
        bmesh.ops.triangulate(mesh, faces=mesh.faces)
        way = [float(k == _AXES[axis]) for k in range(3)]
        for at in places:
            bmesh.ops.bisect_plane(mesh, geom=[*mesh.verts, *mesh.edges, *mesh.faces], dist=1e-6, plane_co=[at * w for w in way], plane_no=way)
        result = bpy.data.meshes.new("solid")
        mesh.to_mesh(result)
        mesh.free()
        return Solid(_link(result))

    def mirror(self):
        return self.warp(lambda p: p * [-1.0, 1.0, 1.0], True)

    def both(self):
        """It and its image on the other side of x, that do not touch."""
        return together([self, self.mirror()])

    def bounds(self):
        points = self._points()
        return points.min(0), points.max(0)


def _is_closed(mesh):
    counts = np.zeros(len(mesh.edges), int)
    edges = np.empty(len(mesh.loops), np.int32)
    mesh.loops.foreach_get("edge_index", edges)
    np.add.at(counts, edges, 1)
    return bool((counts == 2).all())


def _overfilled(mesh):
    """How much its triangles cover, by what its faces do: more than 1 if they cover something twice."""
    mesh.calc_loop_triangles()
    return sum(t.area for t in mesh.loop_triangles) / max(sum(p.area for p in mesh.polygons), 1e-9)


def together(solids):
    """Several in one, as they are."""
    points, faces, count = [], [], 0
    for solid in solids:
        mesh = solid.thing.data
        points.append(solid._points())
        faces += [tuple(v + count for v in face.vertices) for face in mesh.polygons]
        count += len(mesh.vertices)
    return from_faces(np.concatenate(points), faces)


def rotation(axis, degrees):
    c, s = math.cos(math.radians(degrees)), math.sin(math.radians(degrees))
    k = _AXES[axis]
    matrix = np.eye(3)
    a, b = (k + 1) % 3, (k + 2) % 3
    matrix[a, a], matrix[a, b], matrix[b, a], matrix[b, b] = c, -s, s, c
    return matrix


def hull(points):
    """The smallest thing without hollows that holds some points."""
    mesh = bmesh.new()
    for point in points:
        mesh.verts.new(tuple(map(float, point)))
    made = bmesh.ops.convex_hull(mesh, input=mesh.verts)
    bmesh.ops.delete(mesh, geom=list({v for v in made["geom_interior"] + made["geom_unused"] if isinstance(v, bmesh.types.BMVert)}), context="VERTS")
    bmesh.ops.dissolve_limit(mesh, angle_limit=0.004, verts=mesh.verts, edges=mesh.edges)
    bmesh.ops.recalc_face_normals(mesh, faces=mesh.faces)
    result = bpy.data.meshes.new("solid")
    mesh.to_mesh(result)
    mesh.free()
    return Solid(_link(result))


def sides(*planes):
    """The same planes and those of the other side of x: see facets()."""
    return [one for (way, at) in planes for one in ((way, at), ((-way[0], way[1], way[2]), (-at[0], at[1], at[2])))]


def facets(planes, grow=0.0):
    """What is left between some planes, each one that much outwards. planes: (which way each one looks, a point of it)."""
    ways = np.array([p[0] for p in planes], float)
    ways /= np.linalg.norm(ways, axis=1, keepdims=True)
    far = (ways * np.array([p[1] for p in planes], float)).sum(1) + grow
    found = []
    for i in range(len(ways)):
        for j in range(i + 1, len(ways)):
            for k in range(j + 1, len(ways)):
                three = ways[[i, j, k]]
                if abs(np.linalg.det(three)) > 1e-4:
                    at = np.linalg.solve(three, far[[i, j, k]])
                    if (ways @ at < far + 1e-6).all():
                        found.append(at)
    return hull(np.unique(np.round(found, 6), axis=0))


def _along(at, axis):
    """From (one side, the other one, along) to x, y, z: around y they are z and x, and so on."""
    k = _AXES[axis]
    result = np.empty_like(at)
    result[:, (k + 1) % 3], result[:, (k + 2) % 3], result[:, k] = at[:, 0], at[:, 1], at[:, 2]
    return result


def _smooth(at, values, where):
    """A curve through some values that never goes over them."""
    at, values = np.asarray(at, float), np.asarray(values, float)
    step = np.diff(at)
    slope = np.diff(values, axis=0) / step[:, None]
    tangents = np.zeros_like(values)
    for k in range(1, len(at) - 1):
        a, b = slope[k - 1], slope[k]
        same = a * b > 0
        w1, w2 = 2 * step[k] + step[k - 1], step[k] + 2 * step[k - 1]
        tangents[k][same] = (w1 + w2) / (w1 / a[same] + w2 / b[same])
    tangents[0], tangents[-1] = slope[0], slope[-1]
    i = np.clip(np.searchsorted(at, where, "right") - 1, 0, len(at) - 2)
    t = ((where - at[i]) / step[i])[:, None]
    h = step[i][:, None]
    return ((1 + 2 * t) * (1 - t) ** 2 * values[i] + t * (1 - t) ** 2 * h * tangents[i]
            + t * t * (3 - 2 * t) * values[i + 1] + t * t * (t - 1) * h * tangents[i + 1])


def _skin(rings):
    """A closed surface through rings with as many points each."""
    count, around = len(rings), len(rings[0])
    faces = []
    for i in range(count - 1):
        for k in range(around):
            m = (k + 1) % around
            faces.append((i * around + k, i * around + m, (i + 1) * around + m, (i + 1) * around + k))
    faces.append(tuple(range(around - 1, -1, -1)))
    faces.append(tuple((count - 1) * around + k for k in range(around)))
    return np.concatenate(rings), faces


def loft(axis, stations, grow=0.0, around=160, along=90, round_ends=(0.02, 0.02)):
    """A body along an axis. Each station: (where, (middle), (half sizes, one for each way: -a, +a, -b, +b), how square: 2 is
    an ellipse). Its ends are rounded: how far that starts from each one, in metres."""
    around, along = scale_of(around), scale_of(along)
    where = [s[0] for s in stations]
    values = np.array([[*s[1], *s[2], s[3]] for s in stations])
    low, high = where[0], where[-1]
    # Closer to each other where the ends are rounded.
    t = 0.5 - 0.5 * np.cos(np.linspace(0.0, np.pi, along))
    at = low + (high - low) * t
    shape = _smooth(where, values, at)
    turn = (np.arange(around) + 0.5) / around * 2.0 * np.pi
    c, s = np.cos(turn), np.sin(turn)
    rings = []
    span = high - low
    for spot, (ma, mb, a0, a1, b0, b1, e) in zip(at, shape):
        shrink = 0.0
        for near, size in ((spot - low, round_ends[0]), (high - spot, round_ends[1])):
            if size > 0.0 and near < size:
                shrink += size * (1.0 - math.sqrt(max(1.0 - (1.0 - near / size) ** 2, 0.0)))
        a = np.where(c < 0, a0, a1) + grow - shrink
        b = np.where(s < 0, b0, b1) + grow - shrink
        a, b = np.maximum(a, 0.0015), np.maximum(b, 0.0015)
        r = (np.abs(c / a) ** e + np.abs(s / b) ** e) ** (-1.0 / e)
        moved = spot + grow * (2.0 * (spot - low) / span - 1.0)
        rings.append(np.column_stack([ma + r * c, mb + r * s, np.full(around, moved)]))
    points, faces = _skin(rings)
    return from_faces(_along(points, axis), faces)


def offset(points, by):
    """A polygon that goes around counterclockwise, with its sides that far outwards."""
    p = np.asarray(points, float)
    way = np.roll(p, -1, 0) - p
    way /= np.linalg.norm(way, axis=1, keepdims=True)
    out = np.column_stack([way[:, 1], -way[:, 0]])
    result = []
    for k in range(len(p)):
        a, b = out[k - 1], out[k]
        result.append(p[k] + (a + b) * by / (1.0 + a @ b))
    return np.array(result)


def rounded(points, corner, steps=6):
    """The same polygon, with round corners."""
    p = np.asarray(points, float)
    if corner <= 0.0:
        return p
    result = []
    for k in range(len(p)):
        a, b = p[k - 1] - p[k], p[(k + 1) % len(p)] - p[k]
        la, lb = np.linalg.norm(a), np.linalg.norm(b)
        a, b = a / la, b / lb
        half = math.acos(np.clip(a @ b, -1.0, 1.0)) / 2.0
        if half > math.radians(86):
            result.append(p[k])
            continue
        reach = min(corner / math.tan(half), la * 0.48, lb * 0.48)
        r = reach * math.tan(half)
        middle = p[k] + (a + b) / np.linalg.norm(a + b) * (r / math.sin(half))
        first, last = p[k] + a * reach - middle, p[k] + b * reach - middle
        start, turn = math.atan2(first[1], first[0]), 0.0
        turn = (math.atan2(last[1], last[0]) - start + math.pi) % (2.0 * math.pi) - math.pi
        for t in np.linspace(0.0, 1.0, steps):
            result.append(middle + r * np.array([math.cos(start + turn * t), math.sin(start + turn * t)]))
    return np.array(result)


def counterclockwise(points):
    p = np.asarray(points, float)
    q = np.roll(p, -1, 0)
    return p if (p[:, 0] * q[:, 1] - q[:, 0] * p[:, 1]).sum() > 0 else p[::-1]


def prism(points, low, high, axis="z", corner=0.0, grow=0.0):
    """A polygon, pulled along an axis. Around z its points are (x, y); around x, (y, z); around y, (z, x)."""
    p = counterclockwise(points)
    if grow:
        p = offset(p, grow)
    p = rounded(p, max(corner + grow, 0.0) if corner else 0.0)
    count = len(p)
    rings = [np.column_stack([p, np.full(count, z)]) for z in (low, high)]
    made, faces = _skin(rings)
    return from_faces(_along(made, axis), faces)


def plate(points, low, high, axis="z", corner=0.0, edge=0.01, under=0.0, steps=5):
    """A prism whose edges are round at its high end, and at the low one with under, in metres."""
    p = rounded(counterclockwise(points), corner) if corner else counterclockwise(points)
    steps = steps if fine else 3
    turn = np.linspace(0.0, np.pi / 2.0, steps)
    rows = [(low + under * (1.0 - math.sin(t)), under * (1.0 - math.cos(t))) for t in turn[::-1]] if under else [(low, 0.0)]
    rows += [(high - edge * (1.0 - math.sin(t)), edge * (1.0 - math.cos(t))) for t in turn] if edge else [(high, 0.0)]
    rings = [np.column_stack([offset(p, -inside) if inside else p, np.full(len(p), at)]) for at, inside in rows]
    made, faces = _skin(rings)
    return from_faces(_along(made, axis), faces)


def box(x, y, z, at=(0.0, 0.0, 0.0), corner=0.0):
    """Its size, and where its middle is. corner: of its upright edges, seen from z."""
    p = [(-x / 2, -y / 2), (x / 2, -y / 2), (x / 2, y / 2), (-x / 2, y / 2)]
    return prism(p, -z / 2, z / 2, "z", corner).move(*at)


def soft_box(x, y, z, at=(0.0, 0.0, 0.0), radius=0.01, steps=4):
    """A box with all its edges round. at: its middle."""
    made = box(x, y, z)
    bevel = made.thing.modifiers.new("bevel", "BEVEL")
    bevel.width, bevel.segments, bevel.limit_method = min(radius, min(x, y, z) * 0.49), scale_of(steps, 2), "NONE"
    mesh = bpy.data.meshes.new_from_object(made.thing.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    return Solid(_link(mesh)).move(*at)


def lathe(profile, axis="y", around=96, at=(0.0, 0.0, 0.0)):
    """Something turned. profile: (radius, along), closed, or from the axis to the axis."""
    p = np.asarray(profile, float)
    around = scale_of(around, 12)
    turn = np.arange(around) / around * 2.0 * np.pi
    is_ring = p[:, 0].min() > 1e-6
    if not is_ring:
        # From one end of the axis to the other: the points on it are only one.
        if p[0, 0] > 1e-6:
            p = np.vstack([[0.0, p[0, 1]], p])
        if p[-1, 0] > 1e-6:
            p = np.vstack([p, [0.0, p[-1, 1]]])
    if ((p[:, 0] * np.roll(p[:, 1], -1) - np.roll(p[:, 0], -1) * p[:, 1]).sum()) < 0:
        p = p[::-1]
    points, faces = [], []
    rows = []
    for r, z in p:
        if r <= 1e-6:
            rows.append([len(points)] * around)
            points.append((0.0, 0.0, z))
        else:
            rows.append(list(range(len(points), len(points) + around)))
            points += [(r * math.cos(t), r * math.sin(t), z) for t in turn]
    pairs = len(rows) if is_ring else len(rows) - 1
    for i in range(pairs):
        a, b = rows[i], rows[(i + 1) % len(rows)]
        for k in range(around):
            m = (k + 1) % around
            face = [a[k], a[m], b[m], b[k]]
            face = [v for j, v in enumerate(face) if v != face[j - 1]]
            if len(face) > 2:
                faces.append(face)
    return from_faces(_along(np.array(points), axis), faces).move(*at)


def drum(radius, low, high, axis="y", around=96, at=(0.0, 0.0, 0.0), edge=0.0):
    e = edge
    profile = [(0.0, low), (radius - e, low), (radius, low + e), (radius, high - e), (radius - e, high), (0.0, high)] if e else \
        [(0.0, low), (radius, low), (radius, high), (0.0, high)]
    return lathe(profile, axis, around, at)


def ring(radius, thick, axis="y", at=(0.0, 0.0, 0.0), around=128, sides=16):
    t = np.arange(scale_of(sides)) / scale_of(sides) * 2.0 * np.pi
    return lathe([(radius + thick * math.cos(a), thick * math.sin(a)) for a in t], axis, around, at)


def ball(radius, at=(0.0, 0.0, 0.0), axis="y", around=72):
    t = np.linspace(-np.pi / 2, np.pi / 2, scale_of(40, 10))
    return lathe([(radius * max(math.cos(a), 0.0) if abs(a) < 1.57 else 0.0, radius * math.sin(a)) for a in t], axis, around, at)


def curve(points, count=48):
    """A smooth line through some points."""
    p = np.asarray(points, float)
    p = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    result = []
    for t in np.linspace(0.0, len(p) - 3 - 1e-9, scale_of(count, 6)):
        i, f = int(t), t % 1.0
        a, b, c, d = p[i:i + 4]
        result.append(0.5 * (2 * b + (c - a) * f + (2 * a - 5 * b + 4 * c - d) * f * f + (3 * b - a - 3 * c + d) * f ** 3))
    return np.array(result)


def tube(points, radius, sides=20):
    """Along a line. radius: one, or one for each point."""
    p = np.asarray(points, float)
    radii = np.broadcast_to(radius, len(p))
    sides = scale_of(sides)
    ways = np.gradient(p, axis=0)
    ways /= np.linalg.norm(ways, axis=1, keepdims=True)
    side = np.cross(ways[0], [0.31, 0.2, 0.93] if abs(ways[0][0]) > 0.5 else [1.0, 0.13, 0.07])
    turn = np.arange(sides) / sides * 2.0 * np.pi
    rings = []
    for point, way, r in zip(p, ways, radii):
        side = side - way * (side @ way)
        side /= np.linalg.norm(side)
        rings.append(point + r * (np.cos(turn)[:, None] * side + np.sin(turn)[:, None] * np.cross(way, side)))
    return from_faces(*_skin(rings))


def rod(start, end, radius, sides=24):
    return tube([start, end], radius, sides)


def bolt(at, way, radius, high=None):
    """The head of a screw with six sides sunk in it."""
    way = np.asarray(way, float) / np.linalg.norm(way)
    high = high or radius * 0.55
    head = tube([np.array(at) - way * radius, np.array(at) + way * high * 0.7, np.array(at) + way * high], [radius, radius, radius * 0.86], 28)
    return head - tube([np.array(at) + way * high * 0.25, np.array(at) + way * high * 2.0], radius * 0.52, 6)


def inlay(shell, region, low, high):
    """What there is of a shell between two depths, inside a region: a plate that follows its surface."""
    return (shell(high) - shell(low)) & region


def under(shell, deep):
    """What is seen at the bottom of the gaps between the plates of a shell. For the triangles of the game it is nearly as high as
    the plates, or each gap would be a ditch with its own."""
    return shell(-deep if fine else -0.0012)


def gap(shell, points, axis, low, high, wide=0.005, deep=0.007, corner=0.0):
    """What to take out of a shell to leave a line sunk along the border of a polygon."""
    outer = prism(points, low, high, axis, corner, wide / 2.0)
    inner = prism(points, low - 1.0, high + 1.0, axis, corner, -wide / 2.0)
    return (outer - inner) - shell(-deep)


def slab(shell, axis, at, wide=0.005, deep=0.007, turned=None, size=2.0):
    """The same, along a plane. turned: (axis, degrees, about)."""
    sizes = [size, size, size]
    sizes[_AXES[axis]] = wide
    spot = [0.0, 0.0, 0.0]
    spot[_AXES[axis]] = at
    plane = box(*sizes, at=spot)
    if turned:
        plane = plane.turn(*turned)
    return plane - shell(-deep)


def land(shell_solid, spots, way):
    """Where lines from some spots, along a way, meet a solid, and which way it looks there."""
    from mathutils import Vector
    way = Vector(way).normalized()
    found = []
    for spot in np.asarray(spots, float).reshape(-1, 3):
        hit, at, normal, _ = shell_solid.thing.ray_cast(Vector(spot), way)
        if not hit:
            raise ValueError("nothing there: %s" % spot)
        found.append((np.array(at), np.array(normal)))
    return found


def bolts(solid, spots, way, radius):
    """Screws where some lines, from those spots and along a way, meet a solid."""
    return [bolt(at, normal, radius) for at, normal in land(solid, spots, way)]


def strokes(text, high, wide, axis="z", at=(0.0, 0.0), low=0.0, up=1.0, flip=False):
    """Our own letters, for its marks: each one is some bars. flip: to be read from the back."""
    letters = {"V": [[(0, 1), (0.5, 0), (1, 1)]], "E": [[(1, 1), (0, 1), (0, 0), (1, 0)], [(0, 0.5), (0.8, 0.5)]],
               "G": [[(1, 1), (0, 1), (0, 0), (1, 0), (1, 0.5), (0.55, 0.5)]], "A": [[(0, 0), (0.5, 1), (1, 0)], [(0.22, 0.34), (0.78, 0.34)]],
               "7": [[(0, 1), (1, 1), (0.4, 0)]], "0": [[(0, 0), (1, 0), (1, 1), (0, 1), (0, 0)]], "-": [[(0.1, 0.5), (0.9, 0.5)]]}
    span, bars = high * 0.62, []
    total = len(text) * (span + wide * 2.0) - wide * 2.0
    for k, letter in enumerate(text):
        for line in letters.get(letter, []):
            for a, b in zip(line, line[1:]):
                a, b = np.array(a) * [span, high], np.array(b) * [span, high]
                way = (b - a) / np.linalg.norm(b - a)
                side = np.array([-way[1], way[0]]) * wide / 2.0
                a, b = a - way * wide / 2.0, b + way * wide / 2.0
                left = np.array([k * (span + wide * 2.0) - total / 2.0, -high / 2.0])
                quad = np.array([a - side, b - side, b + side, a + side]) + left
                if flip:
                    quad = quad * [-1.0, 1.0]
                bars.append(prism(quad + np.array(at), low, up, axis))
    global written
    written = True
    result = bars[0]
    for bar in bars[1:]:
        result = result | bar
    return result
