"""Plants made of cards: each one is a square of the sheet of leaves of village.py. Their normals follow the whole
plant, not the card, so that the light falls on a tree as on something round."""
import numpy as np

from .gltf import Part
from .outlines import faces, prism, slab, tube
from .village import LEAVES, SPRIGS

METRES = 1.0
#: Of its square, what a card leaves out on each side.
INSET = 0.004


class Leaves:
    """Cards that are put together in a single part."""

    def __init__(self, seed=1):
        self.rng = np.random.default_rng(seed)
        self.p, self.n, self.uv = [], [], []

    def card(self, kind, foot, up, side, wide, high, normal):
        """foot: the middle of its lower edge. up and side: the way of its height and of its width, of length one."""
        foot, up, side = (np.asarray(v, float) for v in (foot, up, side))
        index = SPRIGS.index(kind)
        u, v = index % 4 / 4, index // 4 / 4
        near, far = INSET, 0.25 - INSET
        flip = self.rng.random() < 0.5
        half = side * wide / 2 * (-1 if flip else 1)
        self.p += [foot - half, foot + half, foot + half + up * high, foot - half + up * high]
        self.uv += [(u + near, v + far), (u + far, v + far), (u + far, v + near), (u + near, v + near)]
        normal = np.asarray(normal, float)
        self.n += list(normal) if normal.ndim == 2 else [normal] * 4

    def crown(self, kind, center, radii, count, size, inner=0.45, hole=0.0):
        """The leaves of a tree or a bush: around a middle, looking outwards. hole: how much of its underside is bare."""
        center, radii, rng = np.asarray(center, float), np.asarray(radii, float), self.rng
        golden = np.pi * (3 - np.sqrt(5))
        for i in range(count):
            y = 1 - (i + 0.5) / count * (2 - hole)
            ring = np.sqrt(max(1 - y * y, 0))
            a = golden * i + rng.normal(0, 0.25)
            way = np.array([np.cos(a) * ring, y, np.sin(a) * ring])
            foot = center + way * radii * rng.uniform(inner, 0.86)
            lean = way + rng.normal(0, 0.45, 3) + [0, 0.25, 0]
            lean /= np.linalg.norm(lean)
            side = np.cross(lean, rng.normal(0, 1, 3))
            side /= np.linalg.norm(side)
            wide = size * rng.uniform(0.8, 1.2)
            ends = np.array([foot - side * wide / 2, foot + side * wide / 2, foot + side * wide / 2 + lean * wide, foot - side * wide / 2 + lean * wide])
            round_ = (ends - center) / radii + [0, 0.35, 0]
            self.card(kind, foot, lean, side, wide, wide, round_ / np.linalg.norm(round_, axis=1, keepdims=True))

    def bed(self, kinds, corner, along, across, count, size, high=0.0):
        """Flowers and grass over a piece of ground, upright, half of them turned."""
        corner, along, across, rng = np.asarray(corner, float), np.asarray(along, float), np.asarray(across, float), self.rng
        rows = max(int(round(np.sqrt(count * np.linalg.norm(across) / np.linalg.norm(along)))), 1)
        for i in range(count):
            u, v = (i // rows + rng.uniform(0.2, 0.8)) / np.ceil(count / rows), (i % rows + rng.uniform(0.2, 0.8)) / rows
            self.tuft(kinds[rng.integers(len(kinds))], corner + along * u + across * v, size * rng.uniform(0.8, 1.2), high)

    def tuft(self, kind, foot, size, high=0.0, turn=None):
        """Two crossed cards. high: how much taller than wide."""
        turn = self.rng.uniform(0, np.pi) if turn is None else turn
        for a in (turn, turn + np.pi / 2):
            side = np.array([np.cos(a), 0, np.sin(a)])
            out = np.array([-side[2], 0, side[0]]) * 0.35 + [0, 1, 0]
            self.card(kind, foot, (0, 1, 0), side, size, size * (1 + high), out / np.linalg.norm(out))

    def climber(self, kind, corner, along, up, out, count, size, thick=0.22, shape=None):
        """What covers a wall. shape: says, for (u, v) from 0 to 1, whether there is something."""
        corner, along, up, out, rng = (*(np.asarray(v, float) for v in (corner, along, up, out)), self.rng)
        placed = 0
        while placed < count:
            u, v = rng.uniform(0, 1, 2)
            if shape is not None and not shape(u, v):
                continue
            placed += 1
            a = rng.normal(0, 0.6)
            unit = along / np.linalg.norm(along)
            way = np.array(up / np.linalg.norm(up)) * -np.cos(a) + unit * np.sin(a) + out * rng.uniform(0.1, 0.5)
            way /= np.linalg.norm(way)
            side = np.cross(way, out)
            side /= np.linalg.norm(side)
            wide = size * rng.uniform(0.75, 1.2)
            normal = out + rng.normal(0, 0.25, 3) + [0, 0.3, 0]
            self.card(kind, corner + along * u + up * v + out * rng.uniform(0.03, thick) - way * wide / 2, way, side, wide, wide, normal / np.linalg.norm(normal))

    def part(self):
        count = len(self.p) // 4
        first = np.arange(count)[:, None] * 4
        return Part(LEAVES, np.array(self.p), np.array(self.n), np.array(self.uv), np.concatenate([first + [0, 1, 2], first + [0, 2, 3]]))


def trunk(points, foot, tip, sides=8, material="bark"):
    """A trunk or a branch that gets thinner."""
    part = tube(material, points, 1.0, sides)
    points = np.asarray(points, float)
    radii = np.repeat(np.linspace(foot, tip, len(points)), sides)[:, None]
    middle = np.repeat(points, sides, axis=0)
    part.p = middle + (part.p - middle) * radii
    return part


def tree(leaves, at, kind, high, radii, count, size, branches=5, thick=0.2, lean=0.25):
    """A trunk that opens in branches, each one with its own cloud of leaves. high: of the middle of the crown."""
    rng, at = leaves.rng, np.asarray(at, float)
    radii = np.asarray(radii, float)
    fork = at + [rng.normal(0, lean), high - radii[1] * 0.95, rng.normal(0, lean)]
    bend = (at + fork) / 2 + [rng.normal(0, lean * 0.5), 0, rng.normal(0, lean * 0.5)]
    t = np.linspace(0, 1, 7)[:, None]
    parts = [trunk((1 - t) ** 2 * at + 2 * t * (1 - t) * bend + t ** 2 * fork, thick * 1.25, thick * 0.72, 9)]
    turn = rng.uniform(0, 6.28)
    centers = []
    for i in range(branches):
        a = turn + i * 2 * np.pi / branches
        end = at + [np.cos(a) * radii[0] * 0.55, high + rng.uniform(-0.15, 0.3) * radii[1], np.sin(a) * radii[2] * 0.55]
        elbow = fork + (end - fork) * [0.6, 0.35, 0.6]
        u = t[::2]
        parts.append(trunk((1 - u) ** 2 * fork + 2 * u * (1 - u) * elbow + u ** 2 * end, thick * 0.55, thick * 0.12, 5))
        centers.append(end)
    centers.append(at + [0, high + radii[1] * 0.45, 0])
    for center in centers:
        leaves.crown(kind, center, radii * 0.62, count // len(centers), size, hole=0.5)
    return parts


def cypress(leaves, at, high, wide):
    """Thin and upright."""
    rng, at = leaves.rng, np.asarray(at, float)
    count = int(high * 13)
    for i in range(count):
        t = (i + 0.5) / count
        r = wide * np.sin(np.pi * min(t * 0.86 + 0.14, 1.0)) ** 0.7 * (1 - t * 0.35)
        a = i * 2.4
        out = np.array([np.cos(a), 0, np.sin(a)])
        up = np.array([0, 1.0, 0]) + out * rng.uniform(-0.05, 0.22)
        up /= np.linalg.norm(up)
        size = rng.uniform(1.0, 1.35)
        side = np.cross(up, out)
        normal = out + [0, 0.3, 0]
        leaves.card("cypress", at + out * r * 0.62 + [0, 0.25 + t * (high - 1.2), 0], up, side / np.linalg.norm(side), size, size, normal / np.linalg.norm(normal))
    return [trunk([at, at + [0, high * 0.5, 0]], 0.13, 0.05, 6)]


def pot(at, wide, high, material="clay", soil="soil"):
    """A flower pot, round and thicker at its edge."""
    parts, x, y, z = [], *at
    angles = np.arange(11) / 10 * 2 * np.pi
    ring = lambda r, h: np.c_[x + np.cos(angles) * r, np.full(11, y + h), z + np.sin(angles) * r]
    outline = [(0.68, 0.0), (0.92, 0.82), (1.04, 0.82), (1.04, 1.0), (0.88, 0.94)]
    for (r0, h0), (r1, h1) in zip(outline, outline[1:]):
        a, b = ring(r0 * wide / 2, h0 * high), ring(r1 * wide / 2, h1 * high)
        quads = [[a[i + 1], a[i], b[i], b[i + 1]] for i in range(10)]
        parts.append(faces(material, quads, METRES))
    top = ring(0.88 * wide / 2, 0.94 * high)
    parts.append(faces(soil, [top[:-1][::-1]], METRES))
    return parts


def planter(low, high, material="stone_edge", wall=0.14):
    """A box of earth with a raised edge."""
    (x0, y0, z0), (x1, y1, z1) = low, high
    parts = []
    for a, b in (((x0, z0), (x1, z0 + wall)), ((x0, z1 - wall), (x1, z1)), ((x0, z0 + wall), (x0 + wall, z1 - wall)), ((x1 - wall, z0 + wall), (x1, z1 - wall))):
        parts += slab(material, (a[0], y0, a[1]), (b[0], y1, b[1]), METRES)
    parts.append(faces("soil", [[(x0, y1 - 0.08, z0), (x0, y1 - 0.08, z1), (x1, y1 - 0.08, z1), (x1, y1 - 0.08, z0)]], METRES))
    return parts


def ring_planter(center, radius, high, sides=16, wall=0.32, material="stone_edge"):
    """A round one, with an edge wide enough to sit on."""
    x, z = center
    angles = np.arange(sides + 1) / sides * 2 * np.pi
    ring = lambda r, y: np.c_[x + np.cos(angles) * r, np.full(sides + 1, y), z + np.sin(angles) * r]
    outline = [(radius - 0.08, 0.0), (radius - 0.08, high - 0.10), (radius, high - 0.10), (radius, high), (radius - wall, high), (radius - wall, high - 0.1)]
    parts = []
    for (r0, h0), (r1, h1) in zip(outline, outline[1:]):
        a, b = ring(r0, h0), ring(r1, h1)
        parts.append(faces(material, [[a[i + 1], a[i], b[i], b[i + 1]] for i in range(sides)], METRES))
    inner = ring(radius - wall, high - 0.1)
    middle = np.array([x, high - 0.02, z])
    parts.append(faces("soil", [[middle, inner[i + 1], inner[i]] for i in range(sides)], METRES))
    return parts
