"""What the machines that fight have in common: plates over a shell, joints, hoses, and what is seen where they are torn."""
import math

import numpy as np

from ..model import again
from ..shapes import (around, bolt, curve, drum, from_faces, is_fine, lathe, prism, ring, rod, rotation, together, tube)

#: The order of what glows in a tear, for as long as it is hot: see torn.gdshader.
HOT = 9.5


def pad(shell, points, axis, low, high, thick, edge=0.014, corner=0.02, deep=0.03, holes=()):
    """An armour plate over a shell: what a polygon takes of it, that is pulled along an axis. Its border is a step, that the light
    rounds. holes: what is taken out of it."""
    whole = shell(thick - edge) & prism(points, low, high, axis, corner)
    top = shell(thick) & prism(points, low, high, axis, max(corner - edge * 0.5, 0.004), -edge * 0.9)
    result = (whole | top) - shell(-deep)
    return result - list(holes) if holes else result


def line(points, axis, low, high, inside, wide=0.008, corner=0.02):
    """To take out of a plate: a line that goes around it that much inside its border."""
    return prism(points, low, high, axis, corner, -inside) - prism(points, low - 1.0, high + 1.0, axis, corner, -inside - wide)


def screws(centre, axis, count, radius, size, start=0.0):
    """In a circle around an axis, looking along it. axis: x, y or z, or -x and so on."""
    k = "xyz".index(axis[-1])
    way = [0.0, 0.0, 0.0]
    way[k] = -1.0 if axis[0] == "-" else 1.0
    result = []
    for a, b in around(count, radius, start):
        spot = list(centre)
        spot[(k + 1) % 3] += a
        spot[(k + 2) % 3] += b
        result.append(bolt(spot, way, size))
    return result


def hose(points, radius, pitch=0.03, deep=0.008, count=40):
    """With rings, that are only in the fine model."""
    path = curve(points, count) if len(points) > 2 else np.linspace(points[0], points[1], 12)
    if not is_fine():
        return tube(path, radius, 14)
    far = np.concatenate([[0.0], np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))])
    at = np.linspace(0.0, far[-1], max(int(far[-1] / pitch * 6), 12))
    dense = np.column_stack([np.interp(at, far, path[:, k]) for k in range(3)])
    return tube(dense, radius - deep * (0.5 - 0.5 * np.cos(at / pitch * 2.0 * np.pi)) ** 2, 18)


def coil(axis, low, high, radius, wire, at=(0.0, 0.0, 0.0)):
    """Turns of wire around an axis: a drum in the rough model."""
    if not is_fine():
        return drum(radius + wire * 0.6, low, high, axis, 24, at)
    t = np.linspace(low, high, int((high - low) / wire / 2.0) * 8 + 1)
    outline = [(radius + wire * (1.0 + math.cos((z - low) / wire * math.pi)) * 0.5, z) for z in t]
    return lathe([(0.0, low), *outline, (0.0, high)], axis, 40, at)


def piston(start, end, wide, thin, share=0.55):
    """A cylinder with its collar, and the bar that comes out of it: (cylinder, bar)."""
    start, end = np.asarray(start, float), np.asarray(end, float)
    mouth = start + (end - start) * share
    way = (end - start) / np.linalg.norm(end - start)
    case = tube([start, start + way * wide * 0.4, start + way * wide * 0.4001, mouth - way * wide * 0.7, mouth - way * wide * 0.69, mouth, mouth + way * wide * 0.12],
                [wide * 0.8, wide, wide * 0.9, wide * 0.9, wide, wide, wide * 0.7], 28)
    return case, rod(mouth - way * wide, end, thin, 20)


def hub(at, radius, low, high, count=8):
    """What something turns in, along x: (a drum with steps, the ring of copper on its face, what makes its screws). at: y and z."""
    cap = lathe([(0, low), (radius, low), (radius, high - 0.055), (radius * 0.95, high - 0.030), (radius * 0.84, high - 0.015), (radius * 0.6, high - 0.015), (radius * 0.6, high), (radius * 0.34, high),
                 (radius * 0.3, high - 0.03), (0, high - 0.03)], "x", 88, (0, *at))
    band = lathe([(radius * 0.34, high - 0.02), (radius * 0.56, high - 0.02), (radius * 0.54, high + 0.010), (radius * 0.37, high + 0.010)], "x", 72, (0, *at))
    return cap, band, lambda: screws((high - 0.015, *at), "x", count, radius * 0.73, radius * 0.07)


def stripes(axis, start, count, pitch, wide, low, high, lean=1.0):
    """Diagonal bars, to paint what they cover with the marks of danger of any machine: a band that goes from a point along the first
    of the two ways of prism(), as high as wide along the second one. lean: how far each one goes along it from its foot to its top."""
    u, v = start
    return together([prism([(u + pitch * k, v), (u + pitch * (k + 0.5), v), (u + pitch * (k + 0.5) + lean * wide, v + wide), (u + pitch * k + lean * wide, v + wide)], low, high, axis)
                     for k in range(count)])


def placed(solid, basis, at):
    """Where some axes, that are columns, take it."""
    basis = np.asarray(basis, float)
    return solid.warp(lambda p: p @ basis.T + at, bool(np.linalg.det(basis) < 0))


def frame_of(way, up=(0.0, 1.0, 0.0)):
    """Axes, as columns, whose y goes along something."""
    y = np.asarray(way, float) / np.linalg.norm(way)
    x = np.cross(y, np.asarray(up, float)) if abs(y @ np.asarray(up, float)) < 0.95 else np.cross(y, [0.0, 0.0, 1.0])
    x /= np.linalg.norm(x)
    return np.column_stack([x, y, np.cross(x, y)])


def grown(points, by):
    """An outline, larger or smaller around its middle."""
    p = np.asarray(points, float)
    middle = (p.min(0) + p.max(0)) / 2.0
    return [tuple(middle + (q - middle) * by) for q in p]


def arc(middle, inner, outer, first, last, step=3.0):
    """The outline of part of a ring, between two radii and two angles, in degrees from the first way of prism() to the second one."""
    count = max(int(math.ceil((last - first) / (step if is_fine() else step * 2.5))), 2)
    turn = np.radians(np.linspace(first, last, count + 1))
    way = np.column_stack([np.cos(turn), np.sin(turn)])
    return np.vstack([way * outer, way[::-1] * inner]) + middle


def along(points, step):
    """Spots along the border of a polygon, at that distance or a little less, in front of it."""
    p = np.asarray(points, float)
    result = []
    for a, b in zip(p, np.roll(p, -1, 0)):
        count = max(int(np.linalg.norm(b - a) / step), 1)
        result += [(*(a + (b - a) * (k + 0.5) / count), 3.0) for k in range(count)]
    return result


def ribbon(rows):
    """Through sections with as many points each, that go around: a blade, that is thin at one side."""
    count, sides = len(rows), len(rows[0])
    faces = [(i * sides + k, i * sides + (k + 1) % sides, (i + 1) * sides + (k + 1) % sides, (i + 1) * sides + k) for i in range(count - 1) for k in range(sides)]
    faces += [tuple(range(sides - 1, -1, -1)), tuple((count - 1) * sides + k for k in range(sides))]
    points = np.concatenate(rows)
    middle = points.mean(0)
    # Outwards, whichever way they were given.
    volume = sum(np.dot(points[f[0]] - middle, np.cross(points[f[i]] - middle, points[f[i + 1]] - middle)) for f in faces for i in range(1, len(f) - 1))
    return from_faces(points, faces if volume > 0 else [f[::-1] for f in faces])


def _ragged(radius, high, thick, seed, around=36):
    """The end of a tube whose metal has been torn: around y, from 0 up."""
    rng = np.random.default_rng(seed)
    tall = np.interp(np.arange(around), np.linspace(0, around, 13), np.append(t := rng.uniform(0.25, 1.0, 12), t[0])) * high
    flare = np.interp(np.arange(around), np.linspace(0, around, 10), np.append(f := rng.uniform(-0.10, 0.28, 9), f[0])) * radius
    rows = []
    turn = np.arange(around) / around * 2.0 * np.pi
    way = np.column_stack([np.sin(turn), np.zeros(around), np.cos(turn)])
    up = np.array([0.0, 1.0, 0.0])
    for r, h, f in ((radius, np.full(around, -0.3 * high), 0.0), (radius, tall * 0.45, 0.35), (radius, tall, 1.0),
                    (radius - thick, tall * 0.98, 1.0), (radius - thick, tall * 0.4, 0.3), (radius - thick, np.full(around, -0.3 * high), 0.0)):
        rows.append(way * (r + flare * f)[:, None] + up * np.asarray(h)[:, None])
    faces = []
    for i in range(len(rows)):
        j = (i + 1) % len(rows)
        for k in range(around):
            m = (k + 1) % around
            faces.append((i * around + k, i * around + m, j * around + m, j * around + k))
    return from_faces(np.concatenate(rows), faces)


def tears(m, name, places, radius, wires=("scarlet", "copper", "saffron", "rubber", "copper"), metal="gunmetal", seed=3):
    """What is seen where a machine comes apart: a collar of torn metal, a core of copper and what was inside its cables. It is modelled
    once, for all the places. places: (piece, where, which way: (axis, degrees) from up)."""
    first, start, way = places[0]
    base = rotation(*way)
    copies = []
    for piece, at, turn in places[1:]:
        if turn[0] != way[0] and way[1]:
            raise ValueError("the first one has to look up, or all of them turn around the same axis")
        more = turn[1] - way[1]
        copies.append(again(move=np.array(at) - rotation(turn[0], more) @ np.array(start), turn=(turn[0], more), piece=piece))
    m.part(name, "Body", piece=first, torn=True, copies=tuple(copies), share=0.7, error=0.08 * radius / m.coarse, casts=False, use=0.0)

    def put(solid):
        return placed(solid, base, start)
    r = radius
    m.add(put(_ragged(r, r * 0.75, r * 0.12, seed)), metal)
    m.add(put(_ragged(r * 0.72, r * 0.5, r * 0.1, seed + 1)), "steel")
    m.add(put(drum(r * 0.95, -r * 0.35, -r * 0.05, "y", 40)), "graphite")
    m.add(put(coil("y", -r * 0.1, r * 0.32, r * 0.40, r * 0.09)), "copper")
    rng = np.random.default_rng(seed + 2)
    for k, coat in enumerate(wires):
        a = 2.0 * math.pi * k / len(wires) + rng.uniform(-0.3, 0.3)
        out = np.array([math.sin(a), 0.0, math.cos(a)])
        side = np.array([math.cos(a), 0.0, -math.sin(a)]) * rng.uniform(-0.5, 0.5)
        long = rng.uniform(0.8, 1.5)
        up = np.array([0.0, 1.0, 0.0])
        path = [out * r * 0.55 - up * r * 0.1, out * r * 0.62 + up * r * 0.5 * long, (out * 1.05 + side * 0.5) * r + up * r * 0.95 * long, (out * 1.5 + side) * r + up * r * 0.8 * long]
        thick = r * rng.uniform(0.09, 0.13)
        line_of = curve(path, 24)
        m.add(put(tube(line_of[:-3], thick, 12)), coat)
        # Bare copper at its end.
        m.add(put(tube(line_of[-6:], thick * 0.55, 8)), "copper")
    # The edge of the metal, that is still hot.
    m.lamp(put(_ragged(r * 0.86, r * 0.52, r * 0.07, seed + 5, 24)), 1.0, HOT, error=0.06 * radius / m.coarse)
