"""What the two large machines share when they are modelled, on top of skins.py: armour over a hull, hydraulics, grilles
and lines of light sunk in a channel."""
import numpy as np

from .skins import rivets, seam
from .solid import Solid, box, lathe, plate, rotation, skin, soft_max


def step(low, high, x):
    t = np.clip((x - low) / (high - low), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def sided(*planes):
    """Those planes on both sides."""
    return [((s * n[0], n[1], n[2]), (s * at[0], at[1], at[2])) for n, at in planes for s in (1, -1)]


def slab(solid, region, thick, lift=0.0, edge=0.014):
    """A plate of armour over what a region covers of a solid, as thick as that."""
    low, high = np.maximum(solid.low - lift - thick, region.low), np.minimum(solid.high + lift + thick, region.high)
    return Solid(lambda p: np.maximum(soft_max(solid(p) - lift - thick, region(p), edge), lift - 0.012 - solid(p)), low, high)


def circle(radius, count, axis, at, turn=0.0):
    a = np.arange(count) / count * 2.0 * np.pi + turn
    u, v = {"x": (1, 2), "y": (2, 0), "z": (0, 1)}[axis]
    spots = np.tile(np.asarray(at, float), (count, 1))
    spots[:, u] += np.cos(a) * radius
    spots[:, v] += np.sin(a) * radius
    return spots


def bars(axis, pitch, wide, region, off=0.0):
    """The part of a region that is in stripes across an axis."""
    k = "xyz".index(axis)
    return Solid(lambda p: np.maximum(np.abs((p[:, k] - off) % pitch - pitch / 2.0) - wide / 2.0, region(p)), region.low, region.high)


def chevrons(region, pitch, axis="x", tilt=1.0, over="y", off=0.0):
    """Diagonal stripes, half of them, to paint what a region covers."""
    u, v = "xyz".index(axis), "xyz".index(over)
    return Solid(lambda p: np.maximum((np.abs((np.abs(p[:, u]) + tilt * p[:, v] - off) % pitch - pitch / 2.0) - pitch / 4.0) * 0.7, region(p)), region.low, region.high)


def sector(at, low, high, axis="z"):
    """What is between two angles around a line, in degrees, less than 180 apart."""
    u, v = {"x": (1, 2), "y": (2, 0), "z": (0, 1)}[axis]
    a, b = np.radians(low), np.radians(high)

    def field(p):
        x, y = p[:, u] - at[u], p[:, v] - at[v]
        return np.maximum(x * np.sin(a) - y * np.cos(a), -x * np.sin(b) + y * np.cos(b))
    return Solid(field, [-9, -9, -9], [9, 9, 9])


def around(solid, count, at, axis="z", turn=0.0):
    """The same solid several times around a line."""
    return [solid.turn(axis, turn + 360.0 * k / count, at) for k in range(count)]


def piston(m, base, tip, wide, bones, piece, reach=0.55, pair=True, copies=(), glow=None):
    """A cylinder with its bar: the first one hangs from the first bone, and the other from the second."""
    base, tip = np.asarray(base, float), np.asarray(tip, float)
    way = tip - base

    def at(t):
        return base + way * t
    more = {"piece": piece, "copies": copies, "alone": not pair}
    m.rod([at(0.0), at(0.04), at(reach - 0.06), at(reach)], np.array([wide * 0.8, wide, wide, wide * 0.86]), bones[0], "gun", sides=12, ribs=(0.005, 0.12), **more)
    m.rod([at(reach - 0.11), at(reach - 0.03)], wide * 1.16, bones[0], "brass", sides=12, **more)
    m.rod([at(reach - 0.02), at(1.0)], wide * 0.56, bones[1], "steel", sides=10, **more)
    side = np.array([wide * 1.15, 0.0, 0.0])
    for end, bone in ((0.0, bones[0]), (1.0, bones[1])):
        m.rod([at(end) - side, at(end) + side], wide * 0.95, bone, "gun", sides=10, **more)


def hub(m, bone, piece, at, radius, low, high, paint="gun", count=8, add="pair", face=1.0):
    """What something turns in, along x: a drum with steps and a ring of bolts. face: -1 if it looks to -x."""
    cap = lathe([(0, low), (radius, low), (radius, high - 0.05), (radius * 0.84, high - 0.015), (radius * 0.6, high - 0.015), (radius * 0.6, high), (radius * 0.34, high),
                 (radius * 0.3, high - 0.03), (0, high - 0.03)], "x", 0.008).move(0, at[1], at[2])
    getattr(m, add)(cap, bone, paint, piece=piece)
    m.bolts(cap, circle(radius * 0.72, count, "x", (high + 0.2, at[1], at[2]), 0.2), (-1, 0, 0), radius * 0.075, bone, piece=piece)
    return cap


def panel(m, add, solid, region, thick, bone, paint, piece, spots=(), inner=0.05, dot=0.013, share=1.0, marks=(), lift=0.0, edge=0.016, carve=None, cell=0.008):
    """A plate of armour with a seam along its border and rivets."""
    armour = slab(solid, region, thick, lift, edge)
    fine = seam(armour, region.grow(-inner)) if inner else armour
    if carve is not None:
        fine = carve(fine)
    if len(spots):
        fine = rivets(fine, spots, dot)
    getattr(m, add)(armour, bone, paint, piece=piece, relief=fine, share=share, marks=marks, cell=cell)
    return armour


def lit(m, add, solid, region, bone, piece, glow, order, over=0.003, deep=0.012, cell=0.006, **more):
    """A line of light on the skin of a solid."""
    getattr(m, add)(skin(solid, region, over, deep), bone, "neon", piece=piece, glow=glow, order=order, cell=cell, error=0.002, **more)


def grown(points, by):
    """An outline, larger or smaller around its middle."""
    p = np.asarray(points, float)
    middle = (p.min(0) + p.max(0)) / 2.0
    return [tuple(middle + (q - middle) * by) for q in p]


def frame_of(way, up=(0.0, 1.0, 0.0)):
    """Axes, as columns, whose y goes along something."""
    y = np.asarray(way, float) / np.linalg.norm(way)
    x = np.cross(y, np.asarray(up, float)) if abs(y @ np.asarray(up, float)) < 0.95 else np.cross(y, [0.0, 0.0, 1.0])
    x /= np.linalg.norm(x)
    return np.column_stack([x, y, np.cross(x, y)])


__all__ = ["step", "sided", "slab", "circle", "bars", "chevrons", "sector", "around", "piston", "hub", "panel", "lit", "grown", "frame_of", "rotation", "box", "plate"]
