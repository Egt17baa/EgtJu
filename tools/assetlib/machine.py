"""Puts a machine together: solids, each with the bone that carries it and what it is made of."""
import hashlib
from dataclasses import dataclass, field

import numpy as np

from . import solid as sd

#: What things are made of: color (sRGB), metallic and roughness.
PAINTS = {
    "white": ((0.93, 0.945, 0.96), 0.0, 0.26),
    "pearl": ((0.74, 0.79, 0.85), 0.1, 0.3),
    "blue": ((0.02, 0.33, 0.55), 0.15, 0.24),
    "graphite": ((0.15, 0.165, 0.2), 0.45, 0.36),
    "rubber": ((0.055, 0.06, 0.075), 0.0, 0.62),
    "steel": ((0.66, 0.69, 0.74), 0.95, 0.27),
    "gun": ((0.3, 0.32, 0.37), 0.9, 0.34),
    "glass": ((0.012, 0.018, 0.035), 0.0, 0.06),
    "violet": ((0.42, 0.13, 0.82), 0.2, 0.28),
    "coal": ((0.17, 0.185, 0.22), 0.5, 0.4),
    "acid": ((0.84, 0.97, 0.06), 0.0, 0.32),
    "neon": ((0.03, 0.04, 0.05), 0.0, 0.4),
}


@dataclass
class Part:
    points: np.ndarray
    triangles: np.ndarray
    bone: str
    paint: str
    #: How far the simplified one can be from this one, in metres.
    error: float
    #: How much it shines, and, for each point, which light it belongs to: see machine.gdshaderinc.
    glow: float = 0.0
    order: np.ndarray | None = None
    #: What moves by itself, in the shader: 0 if it does not.
    limb: int = 0
    #: The part of a broken machine that it goes with.
    piece: str = ""

    def key(self):
        shape = self.points.astype(np.float32).tobytes() + self.triangles.astype(np.int32).tobytes()
        return hashlib.sha1(shape + repr(self.error).encode()).hexdigest()[:20]


@dataclass
class Machine:
    #: How roughly it is modelled: 1 for what is saved, more to look at it quickly.
    coarse: float = 1.0
    #: How far a simplified part can be from what was modelled, in metres, if it does not say another one.
    error: float = 0.001
    parts: list = field(default_factory=list)

    def add(self, solid, bone, paint, cell=0.004, error=None, glow=0.0, order=0.0, limb=0, piece=""):
        """order: a number, or a function of the points."""
        points, triangles = sd.mesh(solid, cell * self.coarse)
        if len(triangles) == 0:
            raise ValueError("nothing left of a part of %s, %s" % (bone, paint))
        orders = order(points) if callable(order) else np.full(len(points), float(order))
        self.parts.append(Part(points, triangles, bone, paint, error or self.error, glow, orders, limb, piece))

    def pair(self, solid, bone, paint, order=0.0, piece="", **more):
        """On both sides of x. In the name of the bone, and of the piece, * is the side."""
        for side, one in (("L", solid), ("R", solid.mirror())):
            turned = (lambda p: order(p * [-1.0, 1.0, 1.0])) if callable(order) and side == "R" else order
            self.add(one, bone.replace("*", side), paint, order=turned, piece=piece.replace("*", side.lower()), **more)


def soften(points, triangles, crease=62.0):
    """The normals of a surface with round edges: large faces count for more, so they look flat and only the edges
    between them bend the light. Points where it turns more than the crease are split. Returns new points,
    triangles, normals and which point each one was."""
    c = points[triangles]
    cross = np.cross(c[:, 1] - c[:, 0], c[:, 2] - c[:, 0])
    area = np.linalg.norm(cross, axis=1)
    good = area > 1e-12
    triangles, c, cross, area = triangles[good], c[good], cross[good], area[good]
    unit = cross / area[:, None]
    limit = np.cos(np.radians(crease))
    around = [[] for _ in points]
    for t, corners in enumerate(triangles.tolist()):
        for k, v in enumerate(corners):
            around[v].append((t, k))
    angles = np.empty((len(triangles), 3))
    for k in range(3):
        a, b = c[:, (k + 1) % 3] - c[:, k], c[:, (k + 2) % 3] - c[:, k]
        cosine = (a * b).sum(1) / (np.linalg.norm(a, axis=1) * np.linalg.norm(b, axis=1) + 1e-20)
        angles[:, k] = np.arccos(np.clip(cosine, -1.0, 1.0))
    corner = np.empty((len(triangles), 3, 3))
    for faces in around:
        if not faces:
            continue
        t, k = np.array(faces).T
        n = unit[t]
        summed = (((n @ n.T) > limit) * (angles[t, k] * area[t])[None]) @ n
        corner[t, k] = summed / (np.linalg.norm(summed, axis=1, keepdims=True) + 1e-20)
    flat = np.column_stack([triangles.reshape(-1, 1), np.round(corner.reshape(-1, 3) * 200.0)])
    _, first, back = np.unique(flat, axis=0, return_index=True, return_inverse=True)
    source = triangles.reshape(-1)[first]
    return points[source], back.reshape(-1, 3), corner.reshape(-1, 3)[first], source


def shade(points, normals, scene, reach=0.3, rays=96):
    """How much of the light of around gets to each point, from 0 to 1."""
    i = np.arange(rays) + 0.5
    up, turn = np.sqrt(1.0 - i / rays), i * 2.399963
    side = np.sqrt(1.0 - up * up)
    helper = np.where(np.abs(normals[:, :1]) > 0.9, [[0.0, 1.0, 0.0]], [[1.0, 0.0, 0.0]])
    u = np.cross(helper, normals)
    u /= np.linalg.norm(u, axis=1, keepdims=True) + 1e-20
    v = np.cross(normals, u)
    result = np.empty(len(points))
    for start in range(0, len(points), 4096):
        part = slice(start, start + 4096)
        ways = ((side * np.cos(turn))[None, :, None] * u[part][:, None] + (side * np.sin(turn))[None, :, None] * v[part][:, None]
                + up[None, :, None] * normals[part][:, None])
        origins = np.broadcast_to((points[part] + normals[part] * 0.002)[:, None], ways.shape)
        found = scene.run(origins.reshape(-1, 3).astype(np.float32), ways.reshape(-1, 3).astype(np.float32), output=True)
        near = np.where(found["primID"] >= 0, np.clip(1.0 - found["tfar"] / reach, 0.0, 1.0), 0.0)
        result[part] = 1.0 - near.reshape(ways.shape[:2]).mean(1)
    return result


def refine(points, triangles, normals, order, test, longest, most=0.13, passes=2):
    """Cuts the edges along which the shade changes too much to be told by their two ends."""
    for _ in range(passes):
        level = test(points, normals)
        edges = np.sort(np.concatenate([triangles[:, [0, 1]], triangles[:, [1, 2]], triangles[:, [2, 0]]]), 1)
        edges, back = np.unique(edges, axis=0, return_inverse=True)
        middle = points[edges].mean(1)
        bent = normals[edges].sum(1)
        bent /= np.linalg.norm(bent, axis=1, keepdims=True) + 1e-20
        cut = np.linalg.norm(points[edges[:, 0]] - points[edges[:, 1]], axis=1) > longest
        cut[cut] = np.abs(test(middle[cut], bent[cut]) - level[edges[cut]].mean(1)) > most
        if not cut.any():
            break
        added = np.full(len(edges), -1)
        added[cut] = len(points) + np.arange(cut.sum())
        points, normals = np.vstack([points, middle[cut]]), np.vstack([normals, bent[cut]])
        order = np.concatenate([order, order[edges[cut]].mean(1)])
        made = []
        for corners, marks in zip(triangles.tolist(), added[back.reshape(3, -1).T].tolist()):
            made += _cut(corners, marks)
        triangles = np.array(made)
    return points, triangles, normals, order


def _cut(corners, marks):
    """marks: the new point of the edge that starts at each corner; -1 if it stays whole."""
    count = sum(mark >= 0 for mark in marks)
    a, b, c = corners
    if count == 0:
        return [corners]
    if count == 3:
        ab, bc, ca = marks
        return [[a, ab, ca], [ab, b, bc], [ca, bc, c], [ab, bc, ca]]
    # Turned until the first edge is cut, and the last one is not.
    while not (marks[0] >= 0 and marks[2] < 0):
        marks, corners = marks[1:] + marks[:1], corners[1:] + corners[:1]
    a, b, c = corners
    if count == 1:
        return [[a, marks[0], c], [marks[0], b, c]]
    return [[a, marks[0], marks[1]], [marks[0], b, marks[1]], [a, marks[1], c]]
