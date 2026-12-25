"""Hard-surface modelling with distance fields, for the characters that are made here.

A solid is a function from points (N x 3) to their distance to its surface, negative inside, and a box
that holds it. What is joined or cut gets round edges for free, and those edges are what catches the light on
a machine. mesh() turns a solid into triangles, many and even: tools/build_characters.gd simplifies them."""
import numpy as np


class Solid:
    def __init__(self, field, low, high):
        self.field, self.low, self.high = field, np.asarray(low, float), np.asarray(high, float)

    def __call__(self, p):
        return self.field(p)

    def __or__(self, other):
        return self.join(other)

    def __sub__(self, other):
        return self.cut(other)

    def __and__(self, other):
        return self.keep(other)

    def join(self, other, soft=0.0):
        return Solid(lambda p: soft_min(self(p), other(p), soft),
                     np.minimum(self.low, other.low) - soft * 0.3, np.maximum(self.high, other.high) + soft * 0.3)

    def cut(self, other, edge=0.0):
        return Solid(lambda p: soft_max(self(p), -other(p), edge), self.low, self.high)

    def keep(self, other, edge=0.0):
        return Solid(lambda p: soft_max(self(p), other(p), edge),
                     np.maximum(self.low, other.low), np.minimum(self.high, other.high))

    def grow(self, by):
        return Solid(lambda p: self(p) - by, self.low - max(by, 0.0), self.high + max(by, 0.0))

    def shell(self, thick):
        """Only its skin, inwards."""
        return Solid(lambda p: np.maximum(self(p), -self(p) - thick), self.low, self.high)

    def move(self, x=0.0, y=0.0, z=0.0):
        by = np.array([x, y, z], float)
        return Solid(lambda p: self(p - by), self.low + by, self.high + by)

    def turn(self, axis, degrees, about=(0, 0, 0)):
        spin, about = rotation(axis, degrees), np.asarray(about, float)
        corners = (_corners(self.low, self.high) - about) @ spin.T + about
        return Solid(lambda p: self((p - about) @ spin + about), corners.min(0), corners.max(0))

    def place(self, basis, at):
        """basis: its axes, as columns, of length one."""
        basis, at = np.asarray(basis, float), np.asarray(at, float)
        corners = _corners(self.low, self.high) @ basis.T + at
        return Solid(lambda p: self((p - at) @ basis), corners.min(0), corners.max(0))

    def mirror(self):
        """The one of the other side of x."""
        flip = np.array([-1.0, 1.0, 1.0])
        return Solid(lambda p: self(p * flip), self.high * [-1, 0, 0] + self.low * [0, 1, 1],
                     self.low * [-1, 0, 0] + self.high * [0, 1, 1])

    def both(self):
        """With its twin on the other side of x."""
        return Solid(lambda p: self(np.column_stack([np.abs(p[:, 0]), p[:, 1:]])),
                     [-self.high[0], *self.low[1:]], self.high)

    def bend(self, warp, spare=0.0):
        """warp: takes a point of the bent solid to where it was."""
        return Solid(lambda p: self(warp(p)), self.low - spare, self.high + spare)


def _corners(low, high):
    return np.array([[(low, high)[i >> k & 1][k] for k in range(3)] for i in range(8)])


def rotation(axis, degrees):
    a = np.radians(degrees)
    c, s = np.cos(a), np.sin(a)
    return np.array({"x": [[1, 0, 0], [0, c, -s], [0, s, c]], "y": [[c, 0, s], [0, 1, 0], [-s, 0, c]],
                     "z": [[c, -s, 0], [s, c, 0], [0, 0, 1]]}[axis], float)


def soft_max(a, b, r):
    """Of round edges with that radius."""
    if r <= 0.0:
        return np.maximum(a, b)
    x, y = np.maximum(a + r, 0.0), np.maximum(b + r, 0.0)
    return np.minimum(np.maximum(a, b), -r) + np.sqrt(x * x + y * y)


def soft_min(a, b, r):
    return -soft_max(-a, -b, r)


def box(x, y, z, edge=0.0, at=(0, 0, 0)):
    """Of that size, whole."""
    half, at = np.array([x, y, z], float) / 2.0, np.asarray(at, float)

    def field(p):
        q = np.abs(p - at) - half + edge
        return np.linalg.norm(np.maximum(q, 0.0), axis=1) + np.minimum(q.max(1), 0.0) - edge
    return Solid(field, at - half, at + half)


def ball(x, y=None, z=None, at=(0, 0, 0)):
    radii, at = np.array([x, y or x, z or x], float), np.asarray(at, float)

    def field(p):
        q = (p - at) / radii
        k0, k1 = np.linalg.norm(q, axis=1), np.linalg.norm(q / radii, axis=1)
        return np.where(k1 > 1e-9, k0 * (k0 - 1.0) / np.maximum(k1, 1e-9), -radii.min())
    return Solid(field, at - radii, at + radii)


def facets(planes, edge, low, high):
    """What is behind every plane: (normal, a point of it)."""
    ready = []
    for normal, point in planes:
        n = np.asarray(normal, float)
        n = n / np.linalg.norm(n)
        ready.append((n, float(n @ np.asarray(point, float))))

    def field(p):
        d = p @ ready[0][0] - ready[0][1]
        for n, offset in ready[1:]:
            d = soft_max(d, p @ n - offset, edge)
        return d
    return Solid(field, low, high)


def outline(points, q):
    """Distance from q (N x 2) to a closed line of points."""
    v = np.asarray(points, float)
    least = np.full(len(q), np.inf)
    inside = np.zeros(len(q), bool)
    for i in range(len(v)):
        a, b = v[i], v[i - 1]
        e, w = b - a, q - a
        t = np.clip(w @ e / (e @ e), 0.0, 1.0)[:, None]
        least = np.minimum(least, ((w - e * t) ** 2).sum(1))
        c1, c2 = q[:, 1] >= a[1], q[:, 1] < b[1]
        c3 = e[0] * w[:, 1] > e[1] * w[:, 0]
        inside ^= (c1 & c2 & c3) | (~c1 & ~c2 & ~c3)
    return np.sqrt(least) * np.where(inside, -1.0, 1.0)


AXES = {"x": (1, 2, 0), "y": (2, 0, 1), "z": (0, 1, 2)}


def plate(points, low, high, edge=0.0, corner=0.0, axis="z"):
    """An outline with thickness along an axis. The outline is in the two that follow it: x, y for z; y, z for x;
    z, x for y. corner: how round the outline itself is."""
    u, v, w = AXES[axis]
    points = np.asarray(points, float)
    middle, half = (low + high) / 2.0, (high - low) / 2.0

    def field(p):
        d = outline(points, p[:, [u, v]]) if corner <= 0.0 else _round_outline(points, p[:, [u, v]], corner)
        return soft_max(d, np.abs(p[:, w] - middle) - half, edge)
    lows, highs = np.zeros(3), np.zeros(3)
    lows[[u, v]], highs[[u, v]] = points.min(0), points.max(0)
    lows[w], highs[w] = low, high
    return Solid(field, lows, highs)


def _round_outline(points, q, corner):
    return outline(shrink(points, corner), q) - corner


def shrink(points, by):
    """The same outline, moved inwards. Its points go around counterclockwise, or it grows."""
    v = np.asarray(points, float)
    area = np.sum(v[:, 0] * np.roll(v[:, 1], -1) - np.roll(v[:, 0], -1) * v[:, 1])
    if area < 0.0:
        v = v[::-1]
    before, after = v - np.roll(v, 1, 0), np.roll(v, -1, 0) - v
    n1 = np.column_stack([-before[:, 1], before[:, 0]]) / np.linalg.norm(before, axis=1)[:, None]
    n2 = np.column_stack([-after[:, 1], after[:, 0]]) / np.linalg.norm(after, axis=1)[:, None]
    bisector = n1 + n2
    return v + bisector * (by * 2.0 / np.maximum((bisector ** 2).sum(1), 0.3))[:, None]


def lathe(points, axis="y", edge=0.0):
    """An outline of (radius, height) turned around an axis."""
    points = np.asarray(points, float)
    u, v, w = AXES[axis]

    def field(p):
        q = np.column_stack([np.hypot(p[:, u], p[:, v]), p[:, w]])
        return outline(points, q) if edge <= 0.0 else _round_outline(points, q, edge)
    reach = points[:, 0].max()
    lows, highs = np.full(3, -reach), np.full(3, reach)
    lows[w], highs[w] = points[:, 1].min(), points[:, 1].max()
    return Solid(field, lows, highs)


def drum(radius, low, high, edge=0.0, axis="y"):
    return lathe([(0.0, low), (radius, low), (radius, high), (0.0, high)], axis) if edge <= 0.0 else Solid(
        lambda p, a=AXES[axis]: soft_max(np.hypot(p[:, a[0]], p[:, a[1]]) - radius,
                                          np.abs(p[:, a[2]] - (low + high) / 2.0) - (high - low) / 2.0, edge),
        *_drum_box(radius, low, high, axis))


def _drum_box(radius, low, high, axis):
    lows, highs = np.full(3, -radius), np.full(3, radius)
    lows[AXES[axis][2]], highs[AXES[axis][2]] = low, high
    return lows, highs


def ring(radius, thick, at=0.0, axis="y"):
    u, v, w = AXES[axis]
    lows, highs = np.full(3, -radius - thick), np.full(3, radius + thick)
    lows[w], highs[w] = at - thick, at + thick
    return Solid(lambda p: np.hypot(np.hypot(p[:, u], p[:, v]) - radius, p[:, w] - at) - thick, lows, highs)


def tube(points, radius, tip=None):
    """A round bar along a line of points. tip: its radius at the end, if it changes."""
    v = np.asarray(points, float)
    radii = np.linspace(radius, radius if tip is None else tip, len(v))

    def field(p):
        least = np.full(len(p), np.inf)
        for i in range(len(v) - 1):
            e, w = v[i + 1] - v[i], p - v[i]
            t = np.clip(w @ e / max(e @ e, 1e-12), 0.0, 1.0)
            least = np.minimum(least, np.linalg.norm(w - e * t[:, None], axis=1) - (radii[i] + (radii[i + 1] - radii[i]) * t))
        return least
    return Solid(field, v.min(0) - radii.max(), v.max(0) + radii.max())



def groove(solid, cutter, wide=0.006, deep=0.006):
    """A line cut into the skin of a solid where it meets the border of a cutter: a seam between panels."""
    return Solid(lambda p: soft_max(solid(p), -np.maximum(np.abs(cutter(p)) - wide / 2.0, -solid(p) - deep), 0.0),
                 solid.low, solid.high)


def inlay(solid, cutter, wide=0.012, deep=0.006, over=0.0):
    """What fills that line: light, set into the seam. over: how much it stands out."""
    return Solid(lambda p: np.maximum(np.abs(cutter(p)) - wide / 2.0, np.abs(solid(p) - (over - deep) / 2.0) - (over + deep) / 2.0),
                 solid.low - over, solid.high + over)


def slope(solid, p, step):
    g = np.empty_like(p)
    for k in range(3):
        e = np.zeros(3)
        e[k] = step
        g[:, k] = solid(p + e) - solid(p - e)
    return g / (2.0 * step)


def mesh(solid, cell):
    """Its surface as points and triangles, by dual contouring: the edges come out as sharp as they are."""
    low, high = solid.low - 2.5 * cell, solid.high + 2.5 * cell
    count = np.ceil((high - low) / cell).astype(int) + 1
    axes = [low[k] + cell * np.arange(count[k]) for k in range(3)]
    # In slices, so that a large one does not fill the memory.
    values = np.empty(count, np.float32)
    z, y = np.meshgrid(axes[2], axes[1])
    for i in range(0, count[0], 16):
        xs = axes[0][i:i + 16]
        p = np.column_stack([np.repeat(xs, y.size), np.tile(y.ravel(), len(xs)), np.tile(z.ravel(), len(xs))])
        values[i:i + 16] = solid(p).reshape(len(xs), count[1], count[2])
    inside = values < 0.0
    if any(inside.take([0, 1, -2, -1], k).any() for k in range(3)):
        raise ValueError("the solid comes out of its box: %s to %s" % (solid.low, solid.high))
    corners = np.zeros(count - 1, np.uint8)
    for k in range(8):
        i, j, l = k & 1, k >> 1 & 1, k >> 2 & 1
        corners += inside[i:count[0] - 1 + i, j:count[1] - 1 + j, l:count[2] - 1 + l]
    cells = np.argwhere((corners > 0) & (corners < 8))
    index = np.full(count - 1, -1, np.int64)
    index[tuple(cells.T)] = np.arange(len(cells))
    # Of every edge of the grid that crosses the surface: where, and which way the surface looks there. Each cell gets
    # the point that is the closest to the planes of all of its edges.
    planes, pull, total, weight = np.zeros((len(cells), 3, 3)), np.zeros((len(cells), 3)), np.zeros((len(cells), 3)), np.zeros(len(cells))
    quads = []
    for axis in range(3):
        step = np.eye(3, dtype=int)[axis]
        a, b = np.eye(3, dtype=int)[(axis + 1) % 3], np.eye(3, dtype=int)[(axis + 2) % 3]
        starts = inside[:count[0] - step[0], :count[1] - step[1], :count[2] - step[2]]
        ends = inside[step[0]:, step[1]:, step[2]:]
        edges = np.argwhere(starts != ends)
        leaves = starts[tuple(edges.T)]
        near, far = low + edges * cell, low + (edges + step) * cell
        v0, v1 = values[tuple(edges.T)].astype(float), values[tuple((edges + step).T)].astype(float)
        for _ in range(3):
            at = near + (far - near) * (v0 / (v0 - v1))[:, None]
            v = solid(at)
            same = (v < 0.0) == (v0 < 0.0)
            near[same], v0[same], far[~same], v1[~same] = at[same], v[same], at[~same], v[~same]
        way = slope(solid, at, cell * 0.02)
        way /= np.linalg.norm(way, axis=1, keepdims=True) + 1e-20
        around = np.stack([index[tuple((edges - o).T)] for o in (a * 0, a, a + b, b)], 1)
        for k in range(4):
            np.add.at(planes, around[:, k], way[:, :, None] * way[:, None, :])
            np.add.at(pull, around[:, k], way * (way * at).sum(1, keepdims=True))
            np.add.at(total, around[:, k], at)
            np.add.at(weight, around[:, k], 1.0)
        quads += [around[leaves], around[~leaves][:, ::-1]]
    middle = total / weight[:, None]
    soft = 0.03
    points = np.linalg.solve(planes + soft * np.eye(3), (pull + soft * middle)[:, :, None])[:, :, 0]
    corner = low + cells * cell
    points = np.clip(points, corner - 0.1 * cell, corner + 1.1 * cell)
    quads = np.concatenate(quads)
    # Each square is cut by its shorter diagonal, or the edges would look like a saw.
    c = points[quads]
    long = np.linalg.norm(c[:, 0] - c[:, 2], axis=1) > np.linalg.norm(c[:, 1] - c[:, 3], axis=1)
    triangles = np.concatenate([quads[~long][:, [0, 1, 2]], quads[~long][:, [0, 2, 3]],
                                quads[long][:, [0, 1, 3]], quads[long][:, [1, 2, 3]]])
    return points, triangles


def skin(solid, region, over=0.002, deep=0.006):
    """What a region covers of the surface of a solid, as a thin layer that stands out a little."""
    return Solid(lambda p: np.maximum(np.maximum(solid(p) - over, -solid(p) - deep), region(p)),
                 np.maximum(solid.low - over, region.low), np.minimum(solid.high + over, region.high))
