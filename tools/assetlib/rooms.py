"""Pieces of rooms with round corners: holes, frames, plates and lines of light, all made out of outlines.

An outline is flat, in (x, y), counterclockwise seen from +Z, and says which way is out at each point: so what follows it is
smooth in its curves and has its edges where they are. Everything is made looking at +Z; placed() takes it to its wall."""
import numpy as np

from .gltf import Part
from .outlines import faces, laid
from .pieces import BACKING, NEON, sheet


class Outline:
    def __init__(self, p, n):
        """p: its points, and n: which way is out at each one. Where it has a corner, the point is there twice."""
        self.p, self.n = np.asarray(p, float), np.asarray(n, float)

    def moved(self, out):
        """The same outline, this much larger."""
        before = np.roll(self.n, 1, 0)
        after = np.roll(self.n, -1, 0)
        same_before = np.linalg.norm(self.p - np.roll(self.p, 1, 0), axis=1) < 1e-9
        other = np.where(same_before[:, None], before, np.where((np.linalg.norm(self.p - np.roll(self.p, -1, 0), axis=1) < 1e-9)[:, None], after, self.n))
        middle = self.n + other
        return self.p + middle * (2 * out / (middle ** 2).sum(1))[:, None]


def rounded(x0, y0, x1, y1, radius, steps=6):
    """A rectangle with round corners. radius: one, or that of each corner, from the lower left one, counterclockwise."""
    radii = np.broadcast_to(radius, 4).astype(float)
    p, n = [], []
    for k, (x, y) in enumerate(((x0, y0), (x1, y0), (x1, y1), (x0, y1))):
        r = radii[k]
        middle = np.array([x + (r if x == x0 else -r), y + (r if y == y0 else -r)])
        angles = np.radians(180.0 + 90.0 * k + (np.linspace(0, 90, steps + 1) if r > 0 else np.array([0.0, 90.0])))
        way = np.stack([np.cos(angles), np.sin(angles)], 1)
        p.append(middle + way * r)
        n.append(way)
    return Outline(np.concatenate(p), np.concatenate(n))


def circle(x, y, radius, sides=40):
    angles = np.arange(sides) / sides * 2 * np.pi
    way = np.stack([np.cos(angles), np.sin(angles)], 1)
    return Outline(np.array([x, y]) + way * radius, way)


def corners(points):
    """An outline of straight sides, counterclockwise."""
    points = np.asarray(points, float)
    way = np.roll(points, -1, 0) - points
    out = np.stack([way[:, 1], -way[:, 0]], 1) / np.linalg.norm(way, axis=1, keepdims=True)
    return Outline(np.repeat(points, 2, axis=0), np.stack([np.roll(out, 1, 0), out], 1).reshape(-1, 2))


def moulding(materials, outline, profile, metres, first=None, last=None):
    """What follows an outline: a frame, the sides of a hole, the edge of a plate. profile: how far out and which z, from
    its inner side to its outer one if it looks at +Z. materials: one, or that of each stretch. first and last: the
    materials of the lids over the first and the last outline, if any."""
    count, parts = len(outline.p), []
    if isinstance(materials, str):
        materials = [materials] * (len(profile) - 1)
    rings = [np.c_[outline.moved(out), np.full(count, z)] for out, z in profile]
    around = np.concatenate([[0.0], np.cumsum(np.linalg.norm(np.diff(np.concatenate([outline.p, outline.p[:1]]), axis=0), axis=1))])
    i = np.arange(count)
    j = (i + 1) % count
    solid = np.linalg.norm(outline.p[i] - outline.p[j], axis=1) > 1e-9
    i, j = i[solid], j[solid]
    far = 0.0
    for k, material in enumerate(materials):
        (d0, z0), (d1, z1) = profile[k], profile[k + 1]
        long = np.hypot(d1 - d0, z1 - z0)
        if material and long > 1e-6:
            normal = np.c_[outline.n * (z0 - z1) / long, np.full(count, (d1 - d0) / long)]
            p = np.concatenate([rings[k], rings[k + 1], rings[k][:1], rings[k + 1][:1]])
            uv = np.concatenate([np.c_[around[:-1], np.full(count, far)], np.c_[around[:-1], np.full(count, far + long)],
                                 [[around[-1], far]], [[around[-1], far + long]]]) / metres
            end = np.where(j == 0, 2 * count, j)
            top = np.where(j == 0, 2 * count + 1, j + count)
            tris = np.concatenate([np.stack([i + count, top, end], 1), np.stack([i + count, end, i], 1)])
            part = Part(material, p, np.concatenate([normal, normal, normal[:1], normal[:1]]), uv, tris)
            a, b, c = (part.p[tris[:, m]] for m in range(3))
            parts.append(part.keep(np.linalg.norm(np.cross(b - a, c - a), axis=1) > 1e-9))
        far += long
    for ring, material, facing in ((rings[0], first, 1), (rings[-1], last, 1)):
        if material:
            parts.append(lid(material, ring, metres, facing))
    return parts


def lid(material, ring, metres, facing=1):
    """What is inside of a flat outline that bulges everywhere. facing: 1 if it looks at +Z."""
    keep = np.linalg.norm(ring - np.roll(ring, 1, 0), axis=1) > 1e-6
    ring = ring[keep]
    return faces(material, [ring if facing > 0 else ring[::-1]], metres)


def plate(material, outline, low, high, metres, bevel=0.04, edge=None):
    """A slab that stands out from low to high, with its edge cut."""
    profile = [(-bevel, high), (0.0, high - bevel * 0.8), (0.0, low)]
    return moulding(edge or material, outline, profile, metres, first=material)


def wall(material, x0, y0, x1, y1, hole, z, metres):
    """A flat rectangle with a hole, that has to bulge everywhere and leave its middle inside."""
    inner = hole.p[np.linalg.norm(hole.p - np.roll(hole.p, 1, 0), axis=1) > 1e-6]
    middle = inner.mean(0)
    box = np.array([(x0, y0), (x1, y0), (x1, y1), (x0, y1)], float)
    turn = lambda p: np.arctan2(p[:, 1] - middle[1], p[:, 0] - middle[0])
    angles = np.unique(np.round(np.concatenate([turn(inner), turn(box)]), 7))
    rays = np.stack([np.cos(angles), np.sin(angles)], 1)
    a, b = reach(inner, middle, rays), reach(box, middle, rays)
    j = np.roll(np.arange(len(angles)), -1)
    quads = np.stack([b, b[j], a[j], a], 1)
    good = np.linalg.norm(b - a, axis=1) + np.linalg.norm(b[j] - a[j], axis=1) > 1e-5
    return faces(material, np.concatenate([quads[good], np.full((good.sum(), 4, 1), z)], 2), metres)


def reach(polygon, middle, rays):
    """Where the rays from its middle leave a polygon."""
    a, b = polygon - middle, np.roll(polygon, -1, 0) - middle
    side = b - a
    cross = lambda u, v: u[..., 0] * v[..., 1] - u[..., 1] * v[..., 0]
    down = cross(rays[:, None], side[None])
    with np.errstate(divide="ignore", invalid="ignore"):
        far = cross(a, side)[None] / down
        along = cross(a[None], rays[:, None]) / down
    far = np.where((np.abs(down) > 1e-12) & (along > -1e-6) & (along < 1 + 1e-6) & (far > 0), far, np.inf)
    return middle + rays * far.min(1)[:, None]


def line(points, normal, width, closed=False):
    """A line of light through some points, as pieces.ribbon(), but as wide at its corners as anywhere. normal: which way it
    looks, one for all or one for each point. Its glow is a metre wide to each side (neon.gdshader): in a curve tighter than
    that, on a flat wall, it would fold over itself."""
    points = np.asarray(points, float)
    normals = np.broadcast_to(np.asarray(normal, float), points.shape)
    if closed:
        points, normals = np.concatenate([points, points[:1]]), np.concatenate([normals, normals[:1]])
    step = np.diff(points, axis=0)
    good = np.concatenate([[True], np.linalg.norm(step, axis=1) > 1e-6])
    points, normals = points[good], normals[good]
    step = np.diff(points, axis=0)
    long = np.linalg.norm(step, axis=1)
    step /= long[:, None]
    before, after = np.concatenate([step[-1:] if closed else step[:1], step]), np.concatenate([step, step[:1] if closed else step[-1:]])
    side = np.cross(normals, before) + np.cross(normals, after)
    side *= (width / (side ** 2).sum(1))[:, None]
    far = np.concatenate([[0.0], np.cumsum(long)])
    i = np.arange(len(points) - 1)[:, None] * 2
    return Part(NEON + BACKING, np.stack([points - side, points + side], 1).reshape(-1, 3), np.repeat(normals, 2, axis=0),
                np.stack([np.tile([0.0, 1.0], len(points)), np.repeat(far, 2)], 1), np.concatenate([i + [0, 3, 1], i + [0, 2, 3]]))


def ring_line(outline, out, z, width):
    """A line of light around an outline, looking at +Z."""
    points = outline.moved(out)
    return line(np.c_[points, np.full(len(points), z)], (0, 0, 1), width, closed=True)


def swept(materials, path, inward, profile, metres):
    """A section that follows a path, as an arch does. path: points; inward: which way its inside is, at each one; profile: how
    far in, and how far to the side. Smooth along the path, and with the edges of its section."""
    path, inward = np.asarray(path, float), np.asarray(inward, float)
    step = np.gradient(path, axis=0)
    step /= np.linalg.norm(step, axis=1, keepdims=True)
    side = np.cross(step, inward)
    far = np.concatenate([[0.0], np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))])
    if isinstance(materials, str):
        materials = [materials] * (len(profile) - 1)
    parts, across, count = [], 0.0, len(path)
    for material, (d0, s0), (d1, s1) in zip(materials, profile, profile[1:]):
        long = np.hypot(d1 - d0, s1 - s0)
        if material and long > 1e-6:
            a, b = path + inward * d0 + side * s0, path + inward * d1 + side * s1
            normal = (inward * (s1 - s0) - side * (d1 - d0)) / long
            i = np.arange(count - 1)
            tris = np.concatenate([np.stack([i, i + 1, i + 1 + count], 1), np.stack([i, i + 1 + count, i + count], 1)])
            uv = np.concatenate([np.c_[far, np.full(count, across)], np.c_[far, np.full(count, across + long)]]) / metres
            parts.append(facing(Part(material, np.concatenate([a, b]), np.concatenate([normal, normal]), uv, tris)))
        across += long
    return parts


def facing(part):
    """With its triangles towards where its normals say."""
    a, b, c = (part.p[part.tris[:, i]] for i in range(3))
    cross = np.cross(b - a, c - a)
    wrong = (cross * part.n[part.tris].sum(1)).sum(1) < 0
    part.tris[wrong] = part.tris[wrong][:, ::-1]
    return part.keep(np.linalg.norm(cross, axis=1) > 1e-9)


def cushion(material, corners_of, bulge, steps=8, metres=1.0):
    """A padded piece. corners_of: says where each (u, v), from 0 to 1, is on the plane of its seams, looking at +Z."""
    u, v = np.meshgrid(np.linspace(0, 1, steps + 1), np.linspace(0, 1, steps + 1), indexing="ij")
    full = lambda t: 1 - np.abs(2 * t - 1) ** 3.5
    p = corners_of(u, v)
    p[..., 2] += bulge * np.sqrt(np.clip(full(u) * full(v), 0, 1))
    du, dv = np.gradient(p, axis=0), np.gradient(p, axis=1)
    n = np.cross(du, dv)
    n /= np.linalg.norm(n, axis=2, keepdims=True) + 1e-12
    n[n[..., 2] < 0] *= -1
    i, k = (grid.ravel() for grid in np.meshgrid(np.arange(steps), np.arange(steps), indexing="ij"))
    at = lambda a, b: a * (steps + 1) + b
    tris = np.concatenate([np.stack([at(i, k), at(i + 1, k), at(i + 1, k + 1)], 1), np.stack([at(i, k), at(i + 1, k + 1), at(i, k + 1)], 1)])
    flat = p.reshape(-1, 3)
    return facing(Part(material, flat, n.reshape(-1, 3), laid(flat, np.array([0.0, 0.0, 1.0]), metres), tris))


def down(material, x0, x1, y, z0, z1):
    """A flat piece that looks down."""
    return sheet(material, (x0, y, z0), (x1 - x0, 0, 0), (0, 0, z1 - z0), 1.0)
