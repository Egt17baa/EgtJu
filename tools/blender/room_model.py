"""What the pieces of the rooms are modelled with: in metres, as they will be in the game, and made ten times smaller. See room.py."""
import numpy as np

from . import shapes as sh
from .model import Model

SCALE = 0.1


class Piece(Model):
    """A model in metres, whose parts are kept as they are: see Part.voxel."""

    def part(self, name, twin=False, copies=(), **more):
        copies = tuple({**copy, "move": tuple(np.array(copy["move"]) * SCALE)} for copy in copies)
        super().part(name, "room", twin, copies=copies, voxel=0.0, **more)

    def add(self, solid, coat):
        for one in solid if isinstance(solid, (list, tuple)) else [solid]:
            super().add(one.warp(lambda p: p * SCALE), coat)

    def glow(self, solid, which):
        """A light: which one of the lamps of assetlib/kits.py it is."""
        solid = solid if isinstance(solid, (list, tuple)) else [solid]
        self.lamp(sh.together([one.warp(lambda p: p * SCALE) for one in solid]), 1.0, float(which))


def cube(x0, x1, y0, y1, z0, z1, round=0.03):
    """A box, from where to where. Its edges are only round in what is baked."""
    size, middle = (x1 - x0, y1 - y0, z1 - z0), ((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)
    return sh.soft_box(*size, at=middle, radius=round, steps=3) if sh.is_fine() and round else sh.box(*size, at=middle)


def pane(x0, x1, y0, y1, z):
    """A flat light that looks at +Z, or at -Z if x0 is the larger one: two triangles."""
    return sh.from_faces([(x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z)], [(0, 1, 2, 3)])


def panels(xs, ys, z0, z1, gap=0.035, round=0.03, skip=()):
    """A wall of plates, with the lines between them: one box, for the triangles of the game. skip: (column, row) of the holes."""
    if not sh.is_fine() and not skip:
        return [cube(xs[0], xs[-1], ys[0], ys[-1], z0, z1)]
    g = gap / 2
    return [cube(a + g * (i > 0), b - g * (i < len(xs) - 2), c + g * (j > 0), d - g * (j < len(ys) - 2), z0, z1, round)
            for i, (a, b) in enumerate(zip(xs, xs[1:])) for j, (c, d) in enumerate(zip(ys, ys[1:])) if (i, j) not in skip]


def slant(points, z0, z1, corner=0.0):
    """A flat shape of any sides, seen from +Z."""
    return sh.prism(points, z0, z1, "z", corner)


def side(points, x0, x1, corner=0.0):
    """A section, as (z, y), that goes from x0 to x1."""
    return sh.prism([(y, z) for z, y in points], x0, x1, "x", corner)


def bolts(spots, way, radius=0.045):
    return [sh.bolt(at, way, radius) for at in spots]


def grid(xs, ys, z):
    return [(x, y, z) for x in xs for y in ys]


def hose(points, radius, sides=12, count=14):
    return sh.tube(sh.curve(points, count), radius, sides)


def bands(points, radius, every, wide, thick=0.03):
    """The rings that hold a straight pipe, from its first point to its last one."""
    a, b = np.array(points[0], float), np.array(points[-1], float)
    long = np.linalg.norm(b - a)
    way = (b - a) / long
    return [sh.tube([a + way * (t - wide / 2), a + way * (t + wide / 2)], radius + thick, 28) for t in np.arange(every / 2, long, every)]


def slice_of(solid, degrees):
    """Of something turned around y, what there is from z towards x until that angle, open: the rest are its copies."""
    points = solid._points()
    faces = []
    for face in solid.thing.data.polygons:
        middle = points[list(face.vertices)].mean(0)
        if 0.0 < np.degrees(np.arctan2(middle[0], middle[2])) < degrees:
            faces.append(tuple(face.vertices))
    return sh.from_faces(points, faces)


def half_of(solid):
    """What there is of it at x > 0, open: the other half is its twin. Something turned has to have a multiple of four sides."""
    points = solid._points()
    faces = [tuple(face.vertices) for face in solid.thing.data.polygons if points[list(face.vertices)][:, 0].mean() > 1e-4]
    return sh.from_faces(np.maximum(points, [0, -99, -99]), faces)


def hull(p):
    """Eight corners: four of a face, and the same four of the opposite one, in order."""
    return outwards(sh.from_faces(p, [(0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)]))


def outwards(solid):
    import bmesh
    mesh = bmesh.new()
    mesh.from_mesh(solid.thing.data)
    bmesh.ops.recalc_face_normals(mesh, faces=mesh.faces)
    mesh.to_mesh(solid.thing.data)
    return solid


def beam(path, wide, sizes, across=(1.0, 0.0, 0.0), cut=0.25):
    """What follows a line in a plane, with a section of four sides and its corners cut. sizes: how thick it is, one or that of
    each point; wide: along across, one or that of each point."""
    path = np.asarray(path, float)
    across = np.array(across)
    ways = np.gradient(path, axis=0)
    ways /= np.linalg.norm(ways, axis=1, keepdims=True)
    rings = []
    for at, way, size, w in zip(path, ways, np.broadcast_to(sizes, len(path)), np.broadcast_to(wide, len(path))):
        out = np.cross(way, across)
        h, t, c = w / 2, size / 2, min(w, size) * cut / 2
        rings.append([at + across * x + out * y for x, y in ((h - c, -t), (h, -t + c), (h, t - c), (h - c, t), (c - h, t), (-h, t - c), (-h, c - t), (c - h, -t))])
    points, faces = sh._skin(np.array(rings))
    return outwards(sh.from_faces(points, faces))
