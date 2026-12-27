"""Machines whose fine detail is in textures: what is modelled is larger than a hand, and the seams, the small bolts, the
bevels and the wear are baked from the same solids (solid.py) into a color, a relief and what each point is made of.
What is the same on both sides, or in every bolt, takes its place in the textures only once."""
from dataclasses import dataclass, field

import numpy as np
import xatlas
from PIL import Image
from scipy.ndimage import distance_transform_edt
from scipy.spatial import cKDTree

from . import machine
from . import solid as sd

FLIP = np.array([-1.0, 1.0, 1.0])
#: How far the baked detail can be from the triangles, in metres.
REACH = 0.024
#: Of the pictures, how many points are read for each one that is saved, on each side.
FINER = 2
SKY_RAYS = 64
#: How large something is to cast a shadow, from corner to corner, in metres.
CASTING = 0.42


@dataclass(frozen=True)
class Coat:
    """color: sRGB. chips: how easily its edges lose it. brushed: how much its shine changes along its lines. share: of the
    textures, by the metre, from the usual: what is painted is what is looked at."""
    color: tuple
    metallic: float
    roughness: float
    chips: float = 0.0
    brushed: float = 0.0
    share: float = 0.42


BARE = Coat((0.60, 0.60, 0.61), 0.92, 0.3)


@dataclass
class Skin(machine.Part):
    #: What its small detail is baked from. If there is none, it is as flat as its triangles.
    relief: sd.Solid | None = None
    #: The one that was modelled: its edges are those that lose the paint, and not those of its relief.
    solid: sd.Solid | None = None
    #: How much of the textures it takes, by the metre, from the usual.
    share: float = 1.0
    #: Regions painted with something else: (solid, coat).
    marks: tuple = ()
    #: The bone and the piece of the same thing on the other side of x.
    twin: tuple | None = None
    #: Those with the same one are the same shape, and share their place in the textures.
    stamp: str = ""
    #: Its triangles are already those that it needs.
    is_ready: bool = False
    #: The same thing again, moved by each of these.
    copies: tuple = ()
    #: The bones, one for each side, of its points of order 1, if it goes from one bone to another: see SkinnedMachine.link().
    tail: tuple = ()

    def everywhere(self):
        """Each time that it is there: bone, piece, how it is mirrored and how it is moved."""
        for by in ((0.0, 0.0, 0.0), *self.copies):
            yield self.bone, self.piece, np.ones(3), np.array(by)
            if self.twin:
                yield *self.twin, FLIP, np.array(by) * FLIP


@dataclass
class SkinnedMachine(machine.Machine):
    coats: dict = field(default_factory=dict)
    #: Once finished, in the order of its points: (piece, how many of them are of it).
    spans: list = field(default_factory=list)

    def add(self, solid, bone, paint, cell=0.008, error=None, glow=0.0, order=0.0, piece="", relief=None, share=1.0, marks=(), twin=None, copies=(), limb=0):
        points, triangles = sd.mesh(solid, cell * self.coarse)
        if len(triangles) == 0:
            raise ValueError("nothing left of a part of %s, %s" % (bone, paint))
        orders = order(points) if callable(order) else np.full(len(points), float(order))
        self.parts.append(Skin(points, triangles, bone, paint, error or self.error, glow, orders, limb, piece, relief or solid, solid, share, tuple(marks), twin, copies=tuple(copies)))

    def pair(self, solid, bone, paint, piece="", **more):
        """On both sides of x. In the names of the bone and of the piece, * is the side."""
        self.add(solid, bone.replace("*", "L"), paint, piece=piece.replace("*", "l"), twin=(bone.replace("*", "R"), piece.replace("*", "r")), **more)

    def twins(self, solid, bone, paint, piece="", **more):
        """The same on the other side, in the same bone."""
        self.pair(solid, bone, paint, piece=piece, **more)

    def raw(self, points, triangles, bone, paint, piece="", relief=None, share=1.0, stamp="", alone=False, glow=0.0, order=0.0, copies=(), limb=0):
        """What is already triangles. alone: only on this side."""
        twin = None if alone else (bone.replace("*", "R"), piece.replace("*", "r"))
        self.parts.append(Skin(np.asarray(points, float), np.asarray(triangles, int), bone.replace("*", "L"), paint, self.error, glow, np.full(len(points), float(order)), limb,
                               piece.replace("*", "l"), relief, None, share, (), twin, stamp, True, tuple(copies)))

    def rod(self, points, radius, bone, paint, sides=8, ribs=None, share=0.7, **more):
        """A bar along a line. ribs: (how deep, how far one is from the next)."""
        self.raw(*sweep(points, radius, sides), bone, paint, relief=ribbed(points, radius, *(ribs or (0.0, 1.0))), share=share, **more)

    def link(self, points, radius, bone, tail, held, paint, **more):
        """A rod between two bones, that gets as long as the way from one to the other: its first points, as many as held, go
        with one, and the rest with the other. No pose can take it out of what holds it."""
        sides = more.get("sides", 8)
        self.rod(points, radius, bone, paint, **more)
        part = self.parts[-1]
        part.tail = (tail.replace("*", "L"), tail.replace("*", "R"))
        part.order = (np.arange(len(part.points)) // sides >= held).astype(float)

    def bolts(self, solid, spots, way, radius, bone, paint="steel", high=None, **more):
        """Heads of bolts where a line from each spot meets a solid."""
        way = np.asarray(way, float) / np.linalg.norm(way)
        at = np.asarray(spots, float).reshape(-1, 3).copy()
        for _ in range(60):
            at += way * np.clip(solid(at), -0.05, 0.05)[:, None]
        if (np.abs(solid(at)) > 0.004).any():
            raise ValueError("a bolt of %s has nothing to hold: %s" % (bone, np.asarray(spots).reshape(-1, 3)[np.abs(solid(at)) > 0.004]))
        for point, normal in zip(at, sd.slope(solid, at, 0.004)):
            self.raw(*hexagon(point, normal, radius, high or radius * 0.6), bone, paint, stamp="bolt", share=0.05 / radius, **more)


def curve(points, count=10):
    """A smooth line through some points."""
    p = np.asarray(points, float)
    p = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    result = []
    for t in np.linspace(0.0, len(p) - 3 - 1e-9, count):
        i, f = int(t), t % 1.0
        a, b, c, d = p[i:i + 4]
        result.append(0.5 * (2 * b + (c - a) * f + (2 * a - 5 * b + 4 * c - d) * f * f + (3 * b - a - 3 * c + d) * f ** 3))
    return np.array(result)


def sweep(points, radius, sides):
    p = np.asarray(points, float)
    radii = np.broadcast_to(radius, len(p))
    ways = np.gradient(p, axis=0)
    ways /= np.linalg.norm(ways, axis=1, keepdims=True)
    side = np.cross(ways[0], [0.31, 0.2, 0.93] if abs(ways[0][0]) > 0.5 else [1.0, 0.13, 0.07])
    rings = []
    turn = np.arange(sides) / sides * 2.0 * np.pi
    for point, way, r in zip(p, ways, radii):
        side = side - way * (side @ way)
        side /= np.linalg.norm(side)
        rings.append(point + r * (np.cos(turn)[:, None] * side + np.sin(turn)[:, None] * np.cross(way, side)))
    triangles = []
    for i in range(len(p) - 1):
        for k in range(sides):
            a, b = i * sides + k, i * sides + (k + 1) % sides
            triangles += [[a, b, b + sides], [a, b + sides, a + sides]]
    last = (len(p) - 1) * sides
    for k in range(1, sides - 1):
        triangles += [[0, k + 1, k], [last, last + k, last + k + 1]]
    return np.concatenate(rings), np.array(triangles)


def ribbed(points, radius, deep, pitch):
    v = np.asarray(points, float)
    radii = np.broadcast_to(radius, len(v))
    ways = np.diff(v, axis=0)
    longs = np.linalg.norm(ways, axis=1)
    starts = np.concatenate([[0.0], np.cumsum(longs)])

    def field(p):
        least, along = np.full(len(p), np.inf), np.zeros(len(p))
        for i, (way, long) in enumerate(zip(ways, longs)):
            w = p - v[i]
            t = w @ way / long ** 2
            t = np.clip(t, 0.0 if i else -1.0, 1.0 if i < len(ways) - 1 else 2.0)
            d = np.linalg.norm(w - way * t[:, None], axis=1) - (radii[i] + (radii[i + 1] - radii[i]) * np.clip(t, 0, 1))
            closer = d < least
            least[closer], along[closer] = d[closer], starts[i] + t[closer] * long
        return least + deep * (1.0 - np.abs(np.sin(along / pitch * np.pi)))
    return sd.Solid(field, v.min(0) - radii.max(), v.max(0) + radii.max())


def hexagon(at, normal, radius, high):
    normal = normal / np.linalg.norm(normal)
    side = np.cross(normal, [0.0, 1.0, 0.0] if abs(normal[1]) < 0.8 else [1.0, 0.0, 0.0])
    side /= np.linalg.norm(side)
    up = np.cross(normal, side)
    turn = np.arange(6) / 6 * 2.0 * np.pi
    around = np.cos(turn)[:, None] * side + np.sin(turn)[:, None] * up
    points = np.concatenate([at - normal * 0.004 + around * radius, at + normal * high + around * radius * 0.86])
    triangles = [[k, (k + 1) % 6, 6 + (k + 1) % 6] for k in range(6)] + [[k, 6 + (k + 1) % 6, 6 + k] for k in range(6)]
    return points, triangles + [[6, 6 + k, 7 + k] for k in range(1, 5)]


def seam(solid, cutter, wide=0.016, deep=0.009):
    """Only for its relief: a line sunk into the skin of a solid along the border of a cutter."""
    return sd.Solid(lambda p: solid(p) + deep * _step(wide * 0.5, wide * 0.18, np.abs(cutter(p))), solid.low, solid.high)


def sink(solid, region, deep=0.01, soft=0.006):
    """Only for its relief: what the region covers goes inwards. Outwards, if deep is negative."""
    return sd.Solid(lambda p: solid(p) + deep * _step(soft, -soft, region(p)), solid.low, solid.high)


def rivets(solid, spots, radius):
    """Only for its relief: small round heads on a surface, each in its own hollow."""
    spots = np.asarray(spots, float).reshape(-1, 3).copy()
    for _ in range(12):
        spots -= sd.slope(solid, spots, 0.004) * solid(spots)[:, None]
    tree = cKDTree(spots)

    def field(p):
        away = np.minimum(tree.query(p, distance_upper_bound=radius * 4.0)[0], radius * 4.0) / radius
        return solid(p) + radius * (0.4 * _step(0.35, 0.0, np.abs(away - 1.3)) - 0.6 * np.sqrt(np.clip(1.0 - away * away, 0.0, 1.0)))
    return sd.Solid(field, solid.low, solid.high)


def along(points, step, closed=True):
    """Spots at the same distance along a line."""
    p = np.asarray(points, float)
    p = np.vstack([p, p[:1]]) if closed else p
    longs = np.concatenate([[0.0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
    count = max(int(round(longs[-1] / step)), 1)
    at = (np.arange(count) + 0.5) / count * longs[-1]
    return np.column_stack([np.interp(at, longs, p[:, k]) for k in range(p.shape[1])])


def noise(p, fine, seed=0):
    """From 0 to 1, without seams."""
    p = p * fine
    cell = np.floor(p).astype(np.int64)
    f = p - cell
    f = f * f * (3.0 - 2.0 * f)
    result = np.zeros(len(p))
    for k in range(8):
        o = np.array([k & 1, k >> 1 & 1, k >> 2 & 1])
        c = cell + o
        h = (c[:, 0] * 73856093 ^ c[:, 1] * 19349663 ^ c[:, 2] * 83492791 ^ seed * 2654435761) & 0xFFFFFFFF
        h = ((h ^ h >> 15) * 2246822519) & 0xFFFFFFFF
        h = ((h ^ h >> 13) * 3266489917) & 0xFFFFFFFF
        result += (h >> 8 & 0xFFFF) / 65535.0 * np.prod(np.where(o, f, 1.0 - f), axis=1)
    return result


def _step(low, high, x):
    t = np.clip((x - low) / (high - low), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def _linear(color):
    c = np.asarray(color, float)
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def _srgb(c):
    c = np.clip(c, 0.0, 1.0)
    return np.where(c <= 0.0031308, c * 12.92, 1.055 * c ** (1.0 / 2.4) - 0.055)


@dataclass
class _Shape:
    """A part with its place in the textures."""
    points: np.ndarray
    triangles: np.ndarray
    normals: np.ndarray
    order: np.ndarray
    uv: np.ndarray
    tangents: np.ndarray


def uncover(m, scene_of, far=0.7, rays=40):
    """Takes away the triangles that can never be seen, because others that move with them are all around, and gives
    less place in the textures to what hardly is."""
    around = {}
    # Nor what gets longer hides anything, nor is it known what will hide it.
    for part in [p for p in m.parts if not p.tail]:
        for bone, _, flip, by in part.everywhere():
            around.setdefault((bone, part.limb), []).append(part.points[part.triangles][:, ::int(flip[0])] * flip + by)
    scenes = {who: scene_of(np.concatenate(corners)) for who, corners in around.items()}
    i = np.arange(rays) + 0.5
    up, turn = 1.0 - i / rays, i * 2.399963
    side = np.sqrt(1.0 - up * up)
    for part in [p for p in m.parts if not p.stamp and not p.tail]:
        c = part.points[part.triangles]
        normal = np.cross(c[:, 1] - c[:, 0], c[:, 2] - c[:, 0])
        size = np.linalg.norm(normal, axis=1)
        normal /= size[:, None] + 1e-20
        u = np.cross(np.where(np.abs(normal[:, :1]) > 0.9, [[0.0, 1.0, 0.0]], [[1.0, 0.0, 0.0]]), normal)
        u /= np.linalg.norm(u, axis=1, keepdims=True) + 1e-20
        v = np.cross(normal, u)
        ways = (side * np.cos(turn))[None, :, None] * u[:, None] + (side * np.sin(turn))[None, :, None] * v[:, None] + up[None, :, None] * normal[:, None]
        seen, tries = np.zeros(len(c)), 0
        long = max(np.linalg.norm(c - c[:, [1, 2, 0]], axis=2).max(), 0.01)
        steps = min(int(long / 0.05) + 2, 9)
        for a in range(steps + 1):
            for b in range(steps + 1 - a):
                w = (np.array([a, b, steps - a - b]) + 0.1) / (steps + 0.3)
                spot = np.einsum("k,nkj->nj", w, c) + normal * 0.002
                # What is hidden of one of its copies can be in sight in another.
                for by in ((0.0, 0.0, 0.0), *part.copies):
                    found = scenes[part.bone, part.limb].run(np.repeat(spot + by, rays, 0).astype(np.float32), ways.reshape(-1, 3).astype(np.float32), output=True)
                    seen += ((found["primID"] < 0) | (found["tfar"] > far)).reshape(len(c), rays).mean(1)
                    tries += 1
        part.share *= float(np.clip(0.25 + 1.1 * (seen * size).sum() / tries / size.sum(), 0.3, 1.1))
        part.triangles = part.triangles[seen > 0.0]
    m.parts = [part for part in m.parts if len(part.triangles)]


def _unwrap(shapes, shares, size):
    """The place of each one in a square of that size. Returns the points of them that it had to split, and where they are."""
    points = np.concatenate([s[0] * share ** 0.5 for s, share in zip(shapes, shares)])
    normals = np.concatenate([s[2] for s in shapes])
    starts = np.cumsum([0] + [len(s[0]) for s in shapes])
    triangles = np.concatenate([s[1] + start for s, start in zip(shapes, starts)])
    options = xatlas.ChartOptions()
    options.normal_seam_weight = 1000.0
    options.max_iterations = 2
    options.max_cost = 6.0
    low, high, best = 60.0, 500.0, None
    for _ in range(8):
        pack = xatlas.PackOptions()
        pack.resolution, pack.padding, pack.bilinear = size, 2, True
        pack.texels_per_unit = (low * high) ** 0.5
        atlas = xatlas.Atlas()
        atlas.add_mesh(points.astype(np.float32), triangles.astype(np.uint32), normals.astype(np.float32))
        atlas.generate(options, pack)
        if atlas.atlas_count == 1 and atlas.width <= size and atlas.height <= size:
            low, best = pack.texels_per_unit, (atlas[0], atlas.width, atlas.height, atlas.chart_count, atlas.utilization)
        else:
            high = pack.texels_per_unit
    (source, corners, uv), width, height, charts, used = best
    print("skin: %d charts, %.0f points by the metre, %.2f used" % (charts, low, np.max(used)))
    return source.astype(int), corners.astype(int), uv * [width / size, height / size]


def _tangents(points, triangles, normals, uv):
    c, t = points[triangles], uv[triangles]
    a, b, s, r = c[:, 1] - c[:, 0], c[:, 2] - c[:, 0], t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]
    area = s[:, 0] * r[:, 1] - r[:, 0] * s[:, 1]
    size = np.linalg.norm(np.cross(a, b), axis=1)
    sign = np.sign(area)[:, None]
    along_u = (a * r[:, 1:] - b * s[:, 1:]) * sign
    along_v = (b * s[:, :1] - a * r[:, :1]) * sign
    u, v = np.zeros_like(points), np.zeros_like(points)
    for way, total in ((along_u, u), (along_v, v)):
        way = way / (np.linalg.norm(way, axis=1, keepdims=True) + 1e-20) * size[:, None]
        for k in range(3):
            np.add.at(total, triangles[:, k], way)
    lost = np.linalg.norm(u - normals * (u * normals).sum(1, keepdims=True), axis=1) < 1e-12
    u[lost] = np.cross(normals[lost], [0.31, 0.77, 0.55])
    u -= normals * (u * normals).sum(1, keepdims=True)
    u /= np.linalg.norm(u, axis=1, keepdims=True) + 1e-20
    way = np.where((np.cross(normals, u) * v).sum(1) < 0.0, -1.0, 1.0)
    return np.column_stack([u, way])


def _raster(shape, size):
    """The points of the picture that its triangles cover: which triangle, and how near its corners."""
    corners = shape.uv[shape.triangles] * size - 0.5
    ys, xs, which, near = [], [], [], []
    for t, (a, b, c) in enumerate(corners):
        area = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])
        if abs(area) < 1e-9:
            continue
        low = np.floor(np.minimum(np.minimum(a, b), c)).astype(int)
        high = np.ceil(np.maximum(np.maximum(a, b), c)).astype(int)
        x, y = np.meshgrid(np.arange(low[0], high[0] + 1), np.arange(low[1], high[1] + 1))
        x, y = x.ravel(), y.ravel()
        v = ((x - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (y - a[1])) / area
        w = ((b[0] - a[0]) * (y - a[1]) - (x - a[0]) * (b[1] - a[1])) / area
        spare = 0.7 * max(np.ptp(corners[t, :, 0]), np.ptp(corners[t, :, 1])) / abs(area)
        inside = (v >= -spare) & (w >= -spare) & (v + w <= 1.0 + spare) & (x >= 0) & (y >= 0) & (x < size) & (y < size)
        ys.append(y[inside]), xs.append(x[inside]), which.append(np.full(inside.sum(), t))
        near.append(np.column_stack([1.0 - v - w, v, w])[inside])
    return np.concatenate(ys), np.concatenate(xs), np.concatenate(which), np.concatenate(near)


def _bake_part(part, shape, coats, size, scene, pictures):
    """Fills its place in the pictures: color, what it is made of, and relief."""
    y, x, which, near = _raster(shape, size)
    corners = shape.triangles[which]

    def between(values):
        return (values[corners] * near[:, :, None]).sum(1)
    p, n = between(shape.points), between(shape.normals)
    n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-20
    tangents = between(shape.tangents[:, :3])
    sides = between(np.cross(shape.normals, shape.tangents[:, :3]) * shape.tangents[:, 3:])
    spot, facing, deep, edge, worn = p, n, np.zeros(len(p)), np.zeros(len(p)), np.zeros(len(p))
    if part.relief is not None:
        spot = p + n * REACH
        for _ in range(16):
            spot = spot - n * np.clip(part.relief(spot), -REACH * 0.3, REACH * 0.6)[:, None]
        deep = ((p - spot) * n).sum(1)
        lost = (np.abs(part.relief(spot)) > 0.002) | (np.abs(deep) > REACH * 1.5)
        spot[lost], deep[lost] = p[lost], 0.0
        facing = sd.slope(part.relief, spot, 0.0015)
        facing /= np.linalg.norm(facing, axis=1, keepdims=True) + 1e-20
        lost |= (facing * n).sum(1) < 0.05
        facing[lost] = n[lost]
        # Where the surface falls away on both sides it is an edge; where it rises, a corner that keeps dirt.
        helper = np.where(np.abs(facing[:, :1]) > 0.8, [[0.0, 1.0, 0.0]], [[1.0, 0.0, 0.0]])
        a = np.cross(facing, helper)
        a /= np.linalg.norm(a, axis=1, keepdims=True)
        b = np.cross(facing, a)
        for way in (a, -a, b, -b):
            edge += part.relief(spot + way * 0.012) / 0.048
        if part.solid is not None:
            worn = -part.solid(spot) / 0.012
            for way in (a, -a, b, -b):
                worn += part.solid(spot + way * 0.012) / 0.048
            worn[lost] = 0.0
        edge[lost] = 0.0
        hollow = np.zeros(len(p))
        for far in (0.012, 0.035):
            hollow += np.clip(1.0 - part.relief(spot + facing * far) / far, 0.0, 1.0) * 0.5
        hollow[lost] = 0.0
    else:
        hollow = np.zeros(len(p))
    coat = coats[part.paint]
    color = np.tile(_linear(coat.color), (len(p), 1))
    metallic, roughness = np.full(len(p), coat.metallic), np.full(len(p), coat.roughness)
    chips, brushed = np.full(len(p), coat.chips), np.full(len(p), coat.brushed)
    for region, other in part.marks:
        there = _step(0.0008, -0.0008, region(spot))
        for values, value in ((metallic, other.metallic), (roughness, other.roughness), (chips, other.chips), (brushed, other.brushed)):
            values += (value - values) * there
        color += (_linear(other.color) - color) * there[:, None]
    grain = noise(spot, 34.0, 1) * 0.6 + noise(spot, 90.0, 2) * 0.4
    broad = noise(spot, 5.0, 3)
    # The same color all over would look like plastic.
    color *= (0.93 + 0.14 * noise(spot, 2.3, 4) + 0.05 * (grain - 0.5))[:, None]
    lines = noise(spot * [1.0, 26.0, 1.0], 9.0, 5) - 0.5
    roughness += 0.12 * (broad - 0.5) + 0.05 * (grain - 0.5) + brushed * lines
    color *= (1.0 + brushed * lines * 0.8)[:, None]
    # An edge is a little lighter, and the paint is gone from some of it.
    ridge = np.clip(edge, 0.0, 0.4)
    color *= (1.0 + 0.9 * ridge)[:, None]
    bare = _step(0.0, 0.05, np.clip(worn, 0.0, 0.4) - 0.28 + 0.3 * chips * grain + 0.2 * chips * broad) * np.minimum(chips * 4.0, 1.0)
    color += (_linear(BARE.color) - color) * bare[:, None]
    metallic += (BARE.metallic - metallic) * bare
    roughness += (BARE.roughness - roughness) * bare
    # What is sunk keeps some dirt.
    sunk = np.clip(hollow * 1.3 + np.clip(deep, 0.0, 0.012) / 0.012 * 0.35, 0.0, 1.0)
    color *= (1.0 - 0.62 * sunk)[:, None]
    roughness += 0.22 * sunk
    basis = np.stack([tangents, sides, n], 1)
    seen = np.linalg.solve(basis.transpose(0, 2, 1), facing[:, :, None])[:, :, 0]
    seen /= np.linalg.norm(seen, axis=1, keepdims=True)
    few = np.arange(0, len(p))[(x % FINER == 0) & (y % FINER == 0)]
    sky = machine.shade(p[few] + n[few] * 0.003, n[few], scene, rays=SKY_RAYS)
    pictures["sky"][y[few] // FINER, x[few] // FINER] = sky
    pictures["color"][y, x] = color
    pictures["stuff"][y, x] = np.column_stack([1.0 - 0.6 * sunk, roughness, metallic])
    pictures["relief"][y, x] = seen
    pictures["is_there"][y, x] = True


def _shrink(picture, there):
    """Each of its points, from those that were read."""
    size = len(picture) // FINER
    weight = there.astype(float)[:, :, None]
    total = (picture * weight).reshape(size, FINER, size, FINER, -1).sum((1, 3))
    return total / np.maximum(weight.reshape(size, FINER, size, FINER, 1).sum((1, 3)), 1e-9)


def finish(m, size, scene_of, path):
    """All the parts in one, as build_characters.finish(), and their three textures: path + _albedo, _orm and _normal.
    Its columns (points, normals, tangents, uv, uv2, places and bones), its triangles, the names of its bones, and how many
    triangles cast its shadow."""
    uncover(m, scene_of)
    parts = m.parts
    soft = [machine.soften(p.points, p.triangles, 75.0) for p in parts]
    # Those that take a place in the textures: neither lights nor what repeats another one.
    owners, first = [], {}
    for i, part in enumerate(parts):
        if part.glow == 0.0 and (not part.stamp or part.stamp not in first):
            first[part.stamp or i] = i
            owners.append(i)
    source, corners, uv = _unwrap([soft[i] for i in owners], [parts[i].share * m.coats[parts[i].paint].share for i in owners], size)
    starts = np.cumsum([0] + [len(soft[i][0]) for i in owners])
    faces = np.cumsum([0] + [len(soft[i][1]) for i in owners])
    split = {}
    for k, i in enumerate(owners):
        tris = corners[faces[k]:faces[k + 1]]
        used, back = np.unique(tris, return_inverse=True)
        split[i] = (source[used] - starts[k], back.reshape(-1, 3), uv[used])
    shapes = []
    for i, part in enumerate(parts):
        points, triangles, normals, origin = soft[i]
        order = part.order[origin]
        if part.glow > 0.0:
            where = np.zeros((len(points), 2))
        else:
            chosen, triangles, where = split[first[part.stamp or i]]
            points, normals, order = points[chosen], normals[chosen], order[chosen]
        shapes.append(_Shape(points, triangles, normals, order, where, _tangents(points, triangles, normals, where)))
    scene = scene_of(np.concatenate([s.points[s.triangles][:, ::int(flip[0])] * flip + by for s, p in zip(shapes, parts) for _, _, flip, by in p.everywhere()]))
    big = size * FINER
    pictures = {"color": np.zeros((big, big, 3)), "stuff": np.zeros((big, big, 3)), "relief": np.zeros((big, big, 3)), "is_there": np.zeros((big, big), bool),
                "sky": np.full((size, size), np.nan)}
    for i in owners:
        _bake_part(parts[i], shapes[i], m.coats, big, scene, pictures)
    _save(pictures, path)
    return _columns(parts, shapes, m.spans)


def _save(pictures, path):
    there = pictures["is_there"]
    color, stuff, relief = (_shrink(pictures[k], there) for k in ("color", "stuff", "relief"))
    size = len(color)
    is_there = there.reshape(size, FINER, size, FINER).any((1, 3))
    sky = pictures["sky"]
    nearest = distance_transform_edt(np.isnan(sky), return_distances=False, return_indices=True)
    stuff[:, :, 0] *= sky[tuple(nearest)]
    relief /= np.linalg.norm(relief, axis=2, keepdims=True) + 1e-20
    # What is around each piece goes on with its border, or the pictures seen from afar would mix it with nothing.
    nearest = tuple(distance_transform_edt(~is_there, return_distances=False, return_indices=True))
    # No phone keeps more than 64 steps of what it is made of, and with them the file is far smaller.
    stuff = np.round(np.clip(stuff, 0.0, 1.0) * 63.0) / 63.0
    for title, values in (("albedo", _srgb(color)), ("orm", stuff), ("normal", relief * 0.5 + 0.5)):
        Image.fromarray(np.round(np.clip(values[nearest], 0.0, 1.0) * 255.0).astype(np.uint8)).save("%s_%s.png" % (path, title), optimize=True)


def _columns(parts, shapes, spans):
    """And how many triangles, the first ones, are of what is large enough to cast a shadow that is seen."""
    casts = [part.glow == 0.0 and not part.is_ready and np.linalg.norm(np.ptp(part.points, axis=0)) > CASTING for part in parts]
    order = sorted(range(len(parts)), key=lambda i: not casts[i])
    parts, shapes = [parts[i] for i in order], [shapes[i] for i in order]
    casting = sum(len(shape.triangles) * len(list(part.everywhere())) for part, shape in zip(parts, shapes[:sum(casts)]))
    names = sorted({bone for part in parts for bone in (*(bone for bone, _, _, _ in part.everywhere()), *part.tail)})
    columns, triangles, count = [], [], 0
    for part, shape in zip(parts, shapes):
        for bone, piece, flip, by in part.everywhere():
            n = len(shape.points)
            spans.append((piece, n))
            points = shape.points * flip + by
            bones = np.full(n, names.index(bone))
            if part.tail:
                bones[shape.order > 0.5] = names.index(part.tail[int(flip[0] < 0.0)])
            columns.append((points, shape.normals * flip, shape.tangents * [*flip, flip[0]], shape.uv, np.column_stack([np.full(n, part.glow), shape.order]),
                            np.column_stack([points, np.full(n, part.limb)]), bones))
            triangles.append(shape.triangles[:, ::int(flip[0])] + count)
            count += n
    return [np.concatenate(c) for c in zip(*columns)], np.concatenate(triangles)[:, ::-1], names, casting
