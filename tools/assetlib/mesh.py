"""Operations on the triangles of a level: leaving out, splitting and joining."""
import fast_simplification
import numpy as np
from scipy.spatial import cKDTree

from .gltf import Part


def merge(parts):
    """One part per material."""
    groups = {}
    for part in parts:
        groups.setdefault(part.material, []).append(part)
    result = []
    for material, group in sorted(groups.items()):
        offsets = np.cumsum([0] + [len(g.p) for g in group[:-1]])
        result.append(Part(material, np.concatenate([g.p for g in group]), np.concatenate([g.n for g in group]),
                           np.concatenate([g.uv for g in group]),
                           np.concatenate([g.tris + o for g, o in zip(group, offsets)])))
    return result


def areas_and_normals(part):
    a, b, c = (part.p[part.tris[:, i]] for i in range(3))
    cross = np.cross(b - a, c - a)
    length = np.linalg.norm(cross, axis=1)
    return length / 2.0, cross / (length[:, None] + 1e-20)


def split(part, limit, rounds=12):
    """Splits the edges longer than limit(midpoints), always the same way in both
    triangles of an edge, so that no cracks open."""
    p, n, uv, tris = part.p, part.n, part.uv, part.tris
    done = []
    for _ in range(rounds):
        edges = np.concatenate([tris[:, [0, 1]], tris[:, [1, 2]], tris[:, [2, 0]]])
        first, second = p[edges[:, 0]], p[edges[:, 1]]
        long = np.linalg.norm(first - second, axis=1) > limit((first + second) / 2.0)
        long = long.reshape(3, -1).T
        count = long.sum(1)
        done.append(tris[count == 0])
        tris, long, count = tris[count > 0], long[count > 0], count[count > 0]
        if len(tris) == 0:
            break
        # Turned so that the first edge is split and, with two, the third one is not.
        lead = np.where(count == 1, long.argmax(1), np.where(count == 2, (long.argmin(1) + 1) % 3, 0))
        rows = np.arange(len(tris))
        tris = np.stack([tris[rows, (lead + i) % 3] for i in range(3)], 1)
        pairs = np.sort(np.concatenate([tris[:, [0, 1]], tris[:, [1, 2]], tris[:, [2, 0]]]), axis=1)
        unique, where = np.unique(pairs, axis=0, return_inverse=True)
        where = where.reshape(3, -1) + len(p)
        a, b = unique[:, 0], unique[:, 1]
        normals = n[a] + n[b]
        p = np.concatenate([p, (p[a] + p[b]) / 2.0])
        n = np.concatenate([n, normals / (np.linalg.norm(normals, axis=1, keepdims=True) + 1e-12)])
        uv = np.concatenate([uv, (uv[a] + uv[b]) / 2.0])
        ab, bc, ca = where
        one, two, three = count == 1, count == 2, count == 3
        t = tris
        pieces = [
            np.stack([t[one, 0], ab[one], t[one, 2]], 1), np.stack([ab[one], t[one, 1], t[one, 2]], 1),
            np.stack([ab[two], t[two, 1], bc[two]], 1), np.stack([t[two, 0], ab[two], bc[two]], 1),
            np.stack([t[two, 0], bc[two], t[two, 2]], 1),
            np.stack([t[three, 0], ab[three], ca[three]], 1), np.stack([ab[three], t[three, 1], bc[three]], 1),
            np.stack([ca[three], bc[three], t[three, 2]], 1), np.stack([ab[three], bc[three], ca[three]], 1),
        ]
        tris = np.concatenate(pieces)
    else:
        done.append(tris)
    return Part(part.material, p, n, uv, np.concatenate(done))


def weld(part):
    """Joins the vertices that are the same, and drops the ones without triangles."""
    keys = np.concatenate([np.round(part.p, 3), np.round(part.n, 2), np.round(part.uv, 4)], 1) + 0.0
    _, first, where = np.unique(keys, axis=0, return_index=True, return_inverse=True)
    tris = where.reshape(-1)[part.tris]
    good = (tris[:, 0] != tris[:, 1]) & (tris[:, 1] != tris[:, 2]) & (tris[:, 2] != tris[:, 0])
    joined = Part(part.material, part.p[first], part.n[first], part.uv[first], tris[good])
    return joined.keep(np.ones(len(joined.tris), bool))


def simplify(part, reduction, force=3):
    """Fewer triangles, without touching texture seams: vertices keep their own normal and uv.
    force: from 0 to 10, how much it insists on reaching the reduction."""
    part = weld(part)
    _, where = np.unique(np.round(part.p, 3), axis=0, return_inverse=True)
    first = np.unique(where.reshape(-1), return_index=True)[1]
    points, tris = part.p[first], where.reshape(-1)[part.tris]
    new_points, new_tris = fast_simplification.simplify(points.astype(np.float32), tris.astype(np.int32),
                                                        target_reduction=reduction, agg=force)
    if len(new_tris) == 0:
        return part
    # Each new corner takes the attributes of the old corner that is nearest in place and in facing.
    a, b, c = (new_points[new_tris[:, i]] for i in range(3))
    facing = np.cross(b - a, c - a)
    facing /= np.linalg.norm(facing, axis=1, keepdims=True) + 1e-12
    corners = new_points[new_tris].reshape(-1, 3)
    faces = np.repeat(facing, 3, axis=0)
    _, old_facing = areas_and_normals(part)
    old_corner = part.tris.reshape(-1)
    features = np.concatenate([part.p[old_corner], np.repeat(old_facing, 3, axis=0) * 0.15], 1)
    wanted = np.concatenate([corners, faces * 0.15], 1)
    nearest = old_corner[cKDTree(features).query(wanted)[1]]
    return weld(Part(part.material, corners, part.n[nearest], part.uv[nearest], np.arange(len(corners)).reshape(-1, 3)))


def clip(part, normal, offset):
    """Only what is on the side where dot(p, normal) >= offset, cutting the triangles."""
    side = part.p @ np.asarray(normal, float) - offset
    inside = side[part.tris] >= 0.0
    count = inside.sum(1)
    p, n, uv, tris = [part.p], [part.n], [part.uv], [part.tris[count == 3]]
    size = len(part.p)
    for kept in (1, 2):
        rows = part.tris[count == kept]
        if len(rows) == 0:
            continue
        flags = inside[count == kept]
        # Turned so that the corner alone on its side comes first.
        lead = flags.argmax(1) if kept == 1 else flags.argmin(1)
        a, b, c = (rows[np.arange(len(rows)), (lead + i) % 3] for i in range(3))
        cuts = []
        for other in (b, c):
            t = (side[a] / (side[a] - side[other]))[:, None]
            for values, source in ((p, part.p), (n, part.n), (uv, part.uv)):
                values.append(source[a] + (source[other] - source[a]) * t)
            cuts.append(np.arange(len(rows)) + size)
            size += len(rows)
        if kept == 1:
            tris.append(np.stack([a, cuts[0], cuts[1]], 1))
        else:
            tris += [np.stack([cuts[0], b, c], 1), np.stack([cuts[0], c, cuts[1]], 1)]
    return Part(part.material, np.concatenate(p), np.concatenate(n), np.concatenate(uv), np.concatenate(tris))


def bend(part, shift, squeeze):
    """Moves a piece of a ring outwards, narrowing its angle so that it keeps its shape."""
    radius = np.hypot(part.p[:, 0], part.p[:, 2])
    angle = np.arctan2(part.p[:, 0], part.p[:, 2])
    turned = angle * (squeeze - 1.0)
    p = np.stack([np.sin(angle * squeeze) * (radius + shift), part.p[:, 1],
                  np.cos(angle * squeeze) * (radius + shift)], 1)
    n = np.stack([part.n[:, 0] * np.cos(turned) + part.n[:, 2] * np.sin(turned), part.n[:, 1],
                  part.n[:, 2] * np.cos(turned) - part.n[:, 0] * np.sin(turned)], 1)
    return Part(part.material, p, n, part.uv, part.tris)


def triangles(parts):
    return sum(len(part.tris) for part in parts)


def reduced(parts, wanted):
    """With this many triangles at most. The simplifier can stop early, so it insists a bit more each time."""
    for force in range(3, 11):
        if wanted is None or triangles(parts) <= wanted:
            break
        parts = [simplify(part, 1.0 - wanted / triangles(parts), force) for part in parts]
    return parts
