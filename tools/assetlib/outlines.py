"""Solid shapes made out of their outlines, with flat faces and textures laid in metres."""
import numpy as np

from .gltf import Part


def faces(material, polygons, metres):
    """Flat convex polygons, each one seen from the side where its corners go counterclockwise. The texture is
    laid on each one from the axis that it faces most, so that it goes on from one to the next."""
    p, n, uv, tris, count = [], [], [], [], 0
    for corners in polygons:
        corners = np.asarray(corners, float)
        normal = np.cross(corners[1:-1] - corners[0], corners[2:] - corners[0]).sum(0)
        size = np.linalg.norm(normal)
        if size < 1e-9:
            continue
        normal /= size
        p.append(corners)
        n.append(np.tile(normal, (len(corners), 1)))
        uv.append(laid(corners, normal, metres))
        first = np.arange(1, len(corners) - 1)
        tris.append(count + np.stack([0 * first, first, first + 1], 1))
        count += len(corners)
    return Part(material, np.concatenate(p), np.concatenate(n), np.concatenate(uv), np.concatenate(tris))


def laid(points, normal, metres):
    axis = np.abs(normal).argmax()
    along, across = {0: (2, 1), 1: (0, 2), 2: (0, 1)}[axis]
    return np.stack([points[:, along], -points[:, across]], 1) / metres


def loft(rings, materials, metres, caps=(None, None)):
    """The skin between outlines with the same number of corners. materials: of the face that starts at each corner, a
    name or a list with one for each stretch, None to leave it open. caps: of the first and of the last outline."""
    rings = np.asarray(rings, float)
    count, size, groups = len(rings), rings.shape[1], {}
    # Which way is out: the one that gives a positive volume.
    middle = rings.mean((0, 1))
    volume = 0.0
    quads = []
    for i in range(count - 1):
        for k in range(size):
            quad = [rings[i, k], rings[i, (k + 1) % size], rings[i + 1, (k + 1) % size], rings[i + 1, k]]
            a, b, c, d = (corner - middle for corner in quad)
            volume += a @ np.cross(b, c) + a @ np.cross(c, d)
            material = materials[k] if isinstance(materials, (list, tuple)) else materials
            quads.append((material[i] if isinstance(material, (list, tuple)) else material, quad))
    quads += [(caps[0], rings[0][::-1]), (caps[1], rings[-1])]
    for material, quad in quads:
        if material:
            groups.setdefault(material, []).append(quad if volume > 0 else quad[::-1])
    return [faces(material, group, metres) for material, group in groups.items()]


def prism(material, outline, origin, u, v, along, metres, caps=True):
    """An outline of (u, v) corners pushed along a way. material: one, or a list with one for each side."""
    origin, u, v, along = (np.asarray(value, float) for value in (origin, u, v, along))
    ring = origin + np.outer([corner[0] for corner in outline], u) + np.outer([corner[1] for corner in outline], v)
    cap = material if isinstance(material, str) else material[0]
    return loft([ring, ring + along], list(material) if not isinstance(material, str) else material, metres,
                (cap, cap) if caps else (None, None))


def slab(material, low, high, metres, bevel=0.0):
    """An upright box between two corners, with its four upright edges and the ones on top cut."""
    (x0, y0, z0), (x1, y1, z1) = low, high

    def ring(y, inset):
        a, b, c, d, e = x0 + inset, x1 - inset, z0 + inset, z1 - inset, bevel
        return [(a + e, y, c), (b - e, y, c), (b, y, c + e), (b, y, d - e), (b - e, y, d), (a + e, y, d), (a, y, d - e),
                (a, y, c + e)]

    if bevel <= 0.0:
        corners = [[(x0, y, z0), (x1, y, z0), (x1, y, z1), (x0, y, z1)] for y in (y0, y1)]
        return loft(corners, material, metres, (material, material))
    return loft([ring(y0, 0), ring(y1 - bevel, 0), ring(y1, bevel)], material, metres, (material, material))


def lathe(material, profile, sides, metres):
    """A shape turned around the Z axis. profile: its radius at each z, from one end to the other."""
    angles = np.arange(sides + 1) / sides * 2 * np.pi
    circle, size = np.stack([np.cos(angles), np.sin(angles)], 1), len(angles)
    p, n, uv, tris, count = [], [], [], [], 0
    for (r0, z0), (r1, z1) in zip(profile, profile[1:]):
        length = np.hypot(r1 - r0, z1 - z0)
        if length < 1e-6:
            continue
        out, ahead = (z1 - z0) / length, -(r1 - r0) / length
        for r, z, v in ((r0, z0, 0.0), (r1, z1, length)):
            p.append(np.c_[circle * r, np.full(size, z)])
            n.append(np.c_[circle * out, np.full(size, ahead)])
            uv.append(np.c_[angles * max(r0, r1) / metres, np.full(size, (z0 + v) / metres)])
        i = np.arange(size - 1)
        tris += [np.stack([i, i + 1, i + 1 + size], 1) + count, np.stack([i, i + 1 + size, i + size], 1) + count]
        count += 2 * size
    part = Part(material, np.concatenate(p), np.concatenate(n), np.concatenate(uv), np.concatenate(tris))
    a, b, c = (part.p[part.tris[:, i]] for i in range(3))
    facing = (np.cross(b - a, c - a) * part.n[part.tris].sum(1)).sum(1)
    part.tris[facing < 0] = part.tris[facing < 0][:, ::-1]
    good = np.linalg.norm(np.cross(b - a, c - a), axis=1) > 1e-9
    return part.keep(good)


def tube(material, points, radius, sides=8):
    """A hose or a pipe through some points."""
    points = np.asarray(points, float)
    ways = np.gradient(points, axis=0)
    ways /= np.linalg.norm(ways, axis=1, keepdims=True)
    helper = np.array([0.0, 1.0, 0.0]) if np.abs(ways[:, 1]).max() < 0.95 else np.array([0.31, 0.0, 0.95])
    angles = np.arange(sides) / sides * 2 * np.pi
    side = np.cross(helper, ways)
    side /= np.linalg.norm(side, axis=1, keepdims=True)
    up = np.cross(ways, side)
    normals = side[:, None] * np.cos(angles)[None, :, None] + up[:, None] * np.sin(angles)[None, :, None]
    rings = points[:, None] + normals * radius
    i, k = (grid.ravel() for grid in np.meshgrid(np.arange(len(points) - 1), np.arange(sides), indexing="ij"))
    a, b = i * sides + k, i * sides + (k + 1) % sides
    tris = np.concatenate([np.stack([a, b, b + sides], 1), np.stack([a, b + sides, a + sides], 1)])
    length = np.concatenate([[0.0], np.cumsum(np.linalg.norm(np.diff(points, axis=0), axis=1))])
    uv = np.stack([np.tile(angles / 6.28, len(points)), np.repeat(length, sides)], 1)
    return Part(material, rings.reshape(-1, 3), normals.reshape(-1, 3), uv, tris)
