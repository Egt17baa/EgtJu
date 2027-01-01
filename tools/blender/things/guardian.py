"""The Guardian, the colossus that holds the cage: part of the station more than a robot. Pale plates as those of a building over dark
metal, gold where it turns, half a ring of the cage on its back and hands made to hold it. It looks to +z, its left is +x and the floor
is y = 0. Its bones are those of Guardian.bone_names(), that BONES of sets.py repeats, and they are where it says, to the millimetre: the
code moves them. See Guardian and guardian.gdshader. Of what is on both sides, only the left one is here."""
import numpy as np

from ..model import Model, again
from ..shapes import (around, ball, bolts, box, curve, drum, facets, inlay, is_fine, lathe, plate, prism, ring, rod, rotation, sides, slab, tube)
from .machinery import arc, frame_of, grown, hose, hub, line, pad, placed, screws, tears

#: The orders of its lights: those of a scale, from 0 to 1; its lines; its eyes; what its heart feeds; its heart; what gets hot in its
#: cannons.
LINES, EYES, VEINS, HEART, VENTS = 1.5, 2.5, 3.5, 4.5, 5.5
#: What it strikes with, for its shader: its hands, its cannons and its heart, as in Guardian.Weapon.
WEAPONS = {"arm": 1, "grip": 1, "cannon": 2, "hatch": 2, "petal": 3, "ring": 3}
#: What it loses. The rest of it stays there, down, for the story.
LOST = ("plate", "pack")
LINE = 2.3
CORE = np.array((0.0, 4.05, 2.15))
SHOULDER = (3.0, 4.2, 0.2)
LEG = (1.75, 2.0, -2.0)
#: Of the axis of its cannons.
AXIS = (2.05, 5.8)
#: As Guardian.PETAL_SCALES: the first half, that the other repeats.
PETALS = 7
PETAL_LONG = (2.1, 1.9, 1.68, 1.55)
PETAL_WIDE = (1.16, 1.0, 0.94, 0.94)
#: How far out of a straight line its middle is: closed, they are a dome and not a cone.
BULGE = 0.3
#: Where its head turns, and how much larger it is than what is written.
NECK = np.array([0.0, 5.75, 0.4])
HEAD = 1.22


def build(only=()):
    m = Model(3.6, 1.35)
    for make in (_hips, _chest, _heart, _petals, _head, _cannons, _plates, _packs, _arms, _legs, _tears):
        if not only or make.__name__[1:] in only:
            make(m)
    return m


def _part(m, name, bone, twin=False, **more):
    """It strikes with what its bone says, and is lost with it."""
    kind = bone.split("_")[0]
    m.part(name, bone, twin, limb=WEAPONS.get(kind, 0), piece=bone if kind in LOST else "", **more)


def _plated(shell, region, axis, low, high, thick, inside=0.08):
    """A plate with a line sunk along its border."""
    result = pad(shell, region, axis, low, high, thick, 0.032, 0.035, 0.05)
    if is_fine() and inside:
        result = result - (line(region, axis, low - 0.1, high + 0.1, inside, 0.018) - shell(thick - 0.022))
    return result


def _hips(m):
    planes = [((0, 1, 0), (0, 2.95, 0)), ((0, -1, 0.1), (0, 1.6, -0.6)), ((0, 0.2, 1), (0, 2.4, 0.75)), ((0, -0.8, 1), (0, 1.9, 0.6)), ((0, 0.1, -1), (0, 2.3, -2.3)), ((0, -0.8, -1), (0, 1.8, -2.1)),
              *sides(((1, 0.1, 0), (1.2, 2.3, 0)), ((1, -0.9, 0), (1.0, 1.75, 0)), ((1, 0.9, 0), (1.05, 2.8, 0)), ((1, 0, 1), (1.05, 2.2, 0.55)), ((1, 0, -1), (1.05, 2.2, -2.05)))]

    def block(g=0.0):
        return facets(planes, g).round(0.06 + 0.5 * g, 4)
    _part(m, "hips", "hips", share=0.45)
    hull = block()
    if is_fine():
        hull = hull - [slab(block, "y", y, 0.022, 0.022, size=9) for y in (2.0, 2.5)]
    m.add(hull, "graphite")
    for region, low, high, paint, spots, way in (([(-0.5, 2.7), (-0.72, 2.45), (-0.42, 1.85), (0.0, 1.55), (0.42, 1.85), (0.72, 2.45), (0.5, 2.7)], 0.3, 1.4, "ivory", [(0.45, 2.6), (0.3, 1.97)], -1),
                                                 ([(-0.6, 2.75), (-0.8, 2.4), (-0.5, 1.8), (0.5, 1.8), (0.8, 2.4), (0.6, 2.75)], -2.7, -1.8, "petrol", [(0.55, 2.64), (0.45, 1.9)], 1)):
        armour = _plated(block, region, "z", low, high, 0.09)
        m.add(armour, paint)
        m.fine(lambda: bolts(armour, [(s * x, y, -9 * way) for s in (1, -1) for x, y in spots], (0, 0, way), 0.028), "ivory")
    m.lamp(inlay(block, box(0.06, 0.62, 3, at=(0, 2.2, 1.6)), 0.03, 0.105), LINE, LINES)
    waist = lathe([(0, 2.75), (1.05, 2.75), (1.05, 2.93), (1.03, 2.96), (0.9, 3.0), (0.86, 3.35), (0, 3.35)], "y", 112, (0, 0, -0.5))
    m.add(waist, "gun")
    m.fine(lambda: [ring(0.88, 0.022, "y", (0, y, -0.5), 128, 10) for y in np.arange(3.05, 3.34, 0.07)], "steel")
    m.fine(lambda: screws((0, 2.965, -0.5), "y", 18, 0.97, 0.032), "gold")
    _part(m, "skirt", "hips", True, share=1.0)
    m.add(hub(LEG[1:], 0.52, 0.95, 1.45)[0], "gun")
    # Over its hips, a skirt of armour.
    outline = [(3.0, -1.35), (3.06, -2.3), (2.75, -2.85), (2.05, -2.95), (1.72, -2.35), (1.95, -1.3)]
    skirt = plate(outline, 2.27, 2.45, "x", 0.04, 0.04, 0.03)
    if is_fine():
        skirt = skirt - line(outline, "x", 2.428, 3, 0.09, 0.018)
    stripe = prism([(1.0, -2.28), (3.5, -2.28), (3.5, -2.08), (1.0, -2.08)], 2.0, 2.6, "x")

    def leaning(solid):
        return solid.turn("z", 8, (2.37, 3.0, 0))
    m.add(leaning(skirt - stripe), "ivory")
    m.add(leaning(skirt & stripe), "petrol")
    m.fine(lambda: [leaning(one) for one in bolts(skirt, [(9, y, z) for y, z in ((2.92, -1.48), (2.90, -2.3), (2.10, -2.82), (2.05, -1.46))], (-1, 0, 0), 0.030)], "ivory")
    m.add(box(1.5, 0.22, 0.5, at=(1.65, 2.8, -1.9)).round(0.03), "gun")
    # Its front hangs from its waist: pipes that go up into the chest.
    for x, z, coat in ((0.55, 0.62, "copper"), (0.8, 0.45, "rubber")):
        m.add(hose([(x, 2.6, z), (x + 0.12, 2.95, z + 0.35), (x + 0.1, 3.35, z + 0.4), (x, 3.65, z + 0.2)], 0.078, 0.055, 0.018), coat)


def _trunk(g=0.0):
    planes = [((0, 1, 0), (0, 5.5, 0)), ((0, 1, 0.7), (0, 5.42, 0.9)), ((0, -1, 0.05), (0, 3.1, 0)), ((0, 0.25, 1), (0, 4.6, 1.72)), ((0, -0.55, 1), (0, 3.6, 1.68)), ((0, 0.15, -1), (0, 4.4, -1.75)),
              ((0, -0.7, -1), (0, 3.5, -1.55)),
              *sides(((1, 0.12, 0), (2.02, 4.5, 0)), ((1, -0.75, 0), (1.72, 3.6, 0)), ((1, 0.9, 0), (1.8, 5.25, 0)), ((1, 0, 0.9), (1.75, 4.5, 1.2)), ((1, 0, -1), (1.75, 4.4, -1.3)))]
    return facets(planes, g).round(0.07 + 0.5 * g, 4)


def _chest(m):
    _part(m, "trunk", "chest", share=0.45)
    hull = _trunk() - drum(1.0, 1.35, 2.6, "z", 112, (0, CORE[1], 0))
    if is_fine():
        hull = hull - [slab(_trunk, "y", y, 0.022, 0.022, size=9) for y in (3.6, 4.5)]
    m.add(hull, "graphite")
    # Its breast, on both sides of the heart, and over it.
    _part(m, "breast", "chest", True, share=1.1)
    side = [(1.32, 3.32), (1.95, 3.7), (2.2, 4.3), (2.12, 4.95), (1.5, 5.32), (0.72, 5.32), (0.85, 5.12), (1.24, 4.72), (1.42, 4.1)]
    armour = _plated(_trunk, side, "z", 0.4, 2.4, 0.12, 0.07)
    m.add(armour, "ivory")
    m.fine(lambda: bolts(armour, [(1.42, 3.46, 9), (1.98, 4.0, 9), (1.60, 5.18, 9), (0.92, 5.24, 9)], (0, 0, -1), 0.030), "ivory")
    path = np.array([(1.62, 3.72), (1.84, 4.28), (1.77, 4.79), (1.38, 5.06)])
    m.lamp(inlay(_trunk, prism(np.vstack([path, path[::-1] - [0.065, 0.02]]), 0.4, 2.4), 0.06, 0.135), LINE, LINES)
    low = [(0.0, 2.72), (0.5, 2.85), (1.18, 3.2), (0.98, 3.38), (0.62, 2.98), (0.0, 2.85)]
    m.add(inlay(_trunk, prism(low, 0.7, 2.2), -0.02, 0.1), "gold")
    for low, high in ((-1.5, -0.95), (-0.85, 0.9)):
        region = [(3.05, low), (4.05, low), (4.05, high), (3.05, high)]
        armour = _plated(_trunk, region, "x", 1.3, 2.65, 0.07, 0.07)
        m.add(armour, "petrol")
        m.fine(lambda: bolts(armour, [(9, 3.96, low + 0.06), (9, 3.96, high - 0.06)], (-1, 0, 0), 0.028), "ivory")
    m.add(hub(SHOULDER[1:], 0.72, 1.7, 2.35)[0], "gun")
    shelf = [(5.42, -0.9), (5.42, 0.9), (5.2, 1.0), (4.95, 0.7), (4.95, -0.7), (5.2, -1.0)]
    ledge = plate(shelf, 2.3, 3.5, "x", 0.02, 0.03)
    if is_fine():
        ledge = ledge - [box(0.95, 0.08, 0.08, at=(2.95, 5.42, z)) for z in np.arange(-0.6, 0.7, 0.2)]
    m.add(ledge, "gun")
    m.fine(lambda: bolts(ledge, [(x, 9, z) for x in (2.42, 3.40) for z in (-0.78, 0.78)], (0, -1, 0), 0.05), "ivory")
    # Between the shoulders and the neck: what holds the cannons, seen once the plates have gone.
    _part(m, "deck", "chest", share=0.45)
    deck = box(3.9, 0.14, 1.9, at=(0, 5.5, -0.35)).round(0.03)
    if is_fine():
        deck = deck - [box(0.05, 0.05, 1.5, at=(x, 5.565, -0.35)) for x in np.arange(-1.76, 1.8, 0.16) if abs(x) > 0.7]
    m.add(deck, "gun")
    _part(m, "brackets", "chest", True, share=0.7)
    m.add([plate([(5.45, -0.95), (5.45, 0.2), (5.72, 0.0), (5.95, -0.25), (5.95, -0.55), (5.72, -0.85)], x - 0.055, x + 0.055, "x", 0.03, 0.014, 0.014) for x in (1.72, 2.38)], "graphite")
    # The spine.
    _part(m, "spine", "chest", share=0.6)
    for k in range(5):
        y = 3.4 + 0.42 * k
        bump = facets([((0, 1, 0), (0, y + 0.16, 0)), ((0, -1, 0), (0, y - 0.16, 0)), ((0, 0.3, -1), (0, y, -2.02)), ((1, 0, -0.5), (0.36, 0, -1.8)), ((-1, 0, -0.5), (-0.36, 0, -1.8)), ((0, 0, 1), (0, 0, -1.4))])
        m.add(bump.round(0.03, 4), "gold" if k % 2 == 0 else "gun")
    m.add(lathe([(0, 5.35), (0.62, 5.35), (0.62, 5.58), (0.60, 5.62), (0.52, 5.66), (0.36, 5.68), (0.36, 5.95), (0, 5.95)], "y", 88, (0, 0, 0.35)), "gun")
    m.fine(lambda: [ring(0.365, 0.020, "y", (0, y, 0.35), 88, 10) for y in np.arange(5.72, 5.93, 0.05)], "rubber")


def _heart(m):
    """What it guards inside: a ball of light in a well, with a ring of gold teeth that turns."""
    _part(m, "well", "chest", share=0.55)
    m.add(lathe([(0.86, -0.75), (1.02, -0.75), (1.02, 0.02), (0.98, 0.06), (0.9, 0.06), (0.86, -0.1)], "z", 128, CORE), "gun")
    m.fine(lambda: [box(0.05, 0.05, 0.6, at=(0, 0.855, -0.45)).turn("z", a).move(*CORE) for a in range(0, 360, 12)], "copper")
    m.add(drum(0.95, -0.78, -0.7, "z", 64, CORE), "ink")
    hinges = []
    for i in range(PETALS):
        a = 360.0 * (i + 1) / (PETALS + 1)
        hinges += [one.turn("z", a).move(*CORE) for one in (drum(0.1, -0.34, 0.34, "x", 32, (0, 1.0, 0.0), 0.02), box(0.36, 0.2, 0.2, at=(0, 1.08, -0.08)))]
    m.add(hinges, "steel")
    m.lamp(ball(0.74, CORE - [0, 0, 0.1], "z", 56), 1.0, HEART, error=0.008)
    m.lamp(ring(0.875, 0.030, "z", CORE + [0, 0, 0.075], 72, 8), 2.4, VEINS)
    # Around it, where it is looked at the most.
    _part(m, "rim", "chest", share=1.3)
    m.add(lathe([(1.0, -0.6), (1.34, -0.6), (1.36, -0.12), (1.345, -0.05), (1.3, 0.02), (1.2, 0.06), (1.0, 0.06)], "z", 136, CORE), "ivory")
    m.fine(lambda: [lathe([(1.09, 0.03), (1.16, 0.03), (1.16, 0.068), (1.09, 0.068)], "z", 136, CORE)], "petrol")
    # What turns: its own bone.
    _part(m, "ring", "ring", share=0.7)
    m.add(lathe([(0.91, 0.03), (1.0, 0.03), (1.0, 0.12), (0.97, 0.15), (0.91, 0.12)], "z", 128, CORE), "gold")
    m.add([box(0.13, 0.09, 0.09, at=(0, 0.985, 0.125)).turn("z", 360.0 * k / 14).move(*CORE) for k in range(14)], "gold")


def _petals(m):
    for i in range(PETALS // 2 + 1):
        _petal(m, i)


def _petal(m, i):
    """One of the plates that close over the heart: pale outside, and inside dark with veins of light. Its y goes along it
    and its z to the inside; open, it is a dish around the heart, and closed they are a dome."""
    long, wide = PETAL_LONG[i], PETAL_WIDE[i]
    turn = 360.0 * (i + 1) / (PETALS + 1)
    turned = rotation("z", turn)
    root = CORE + turned @ [0.0, 1.0, 0.0]
    rise = max(0.97 - 0.407 * long, 0.06) / 0.91
    last = PETALS - 1 - i
    copies = ()
    if last != i:
        # They are the same on both sides: the other one is this one, turned around the heart.
        back = rotation("z", -2.0 * turn)
        copies = (again(("petal_%d" % i, "petal_%d" % last), CORE - back @ CORE, ("z", -2.0 * turn)),)

    def lay(solid):
        def bend(p):
            t = np.clip(p[:, 1] / long, 0.0, 1.1)
            return np.column_stack([p[:, :2], p[:, 2] + rise * t ** 3 - BULGE * np.sin(np.pi * np.minimum(t, 1.0)) ** 2 * (1.0 - 0.3 * t) + 0.14 * (p[:, 0] / wide * 2.0) ** 2])
        cut = solid.sliced("y", np.arange(0.1, 1.0, 0.09) * long).sliced("x", np.array((-0.7, -0.45, -0.2, 0.0, 0.2, 0.45, 0.7)) * wide / 2.0)
        return cut.warp(bend).warp(lambda p: p @ turned.T + root)
    w = wide / 2.0
    half = [(-0.62 * w, 0.02), (-0.7 * w, 0.2 * long), (-w, 0.42 * long), (-0.98 * w, 0.66 * long), (-0.42 * w, long)]
    outline = (half + [(-u, v) for u, v in half[::-1]])[::-1]
    _part(m, "petal%d" % i, "petal_%d" % i, copies=copies, share=1.6, error=0.0045)
    inside = plate(outline, -0.05, 0.06, "z", 0.02, 0.018)
    if is_fine():
        def ribs(s):
            return [prism([(s * 0.05, y), (s * 0.05, y + 0.05), (s * 0.55 * w * (1.0 - 0.45 * y / long), y - 0.10), (s * 0.55 * w * (1.0 - 0.45 * y / long), y - 0.15)], 0.046, 0.2) for y in np.arange(0.3, 0.86 * long, 0.16)]
        inside = inside - (ribs(1) + ribs(-1))
    m.add(lay(inside), "graphite")
    shape = grown(outline, 0.95)
    outer = plate([(-u, v) for u, v in shape], 0.045, 0.125, "z", 0.02, 0.022).turn("y", 180)
    band = box(4, 0.13, 1, at=(0, 0.70 * long, 0))
    if is_fine():
        outer = outer - line(shape, "z", -1, -0.108, 0.085, 0.016) - box(4, 0.018, 0.05, at=(0, 0.45 * long, -0.13))
    m.add(lay(outer - band), "ivory")
    m.add(lay(outer & band), "petrol")
    m.fine(lambda: [lay(one) for one in bolts(outer, [(s * x * w, y * long, -3) for s in (1, -1) for x, y in ((0.55, 0.16), (0.78, 0.44), (0.5, 0.82))], (0, 0, 1), 0.024)], "ivory")
    keel = [(-0.09, 0.12 * long), (-0.13, 0.55 * long), (-0.05, 0.93 * long), (0.05, 0.93 * long), (0.13, 0.55 * long), (0.09, 0.12 * long)]
    m.add(lay(plate(keel, 0.1, 0.18, "z", 0.0, 0.018).turn("y", 180)), "gold")
    m.add(lay(plate([(-0.58 * w, 0.92 * long), (-0.44 * w, 1.02 * long), (0.44 * w, 1.02 * long), (0.58 * w, 0.92 * long)], -0.14, 0.08, "z", 0.0, 0.018, 0.018)), "gold")
    # Inside: a line along it, and one along each of its edges.
    for points in ([(0, 0.1), (0, 0.5)], [(0.5, 0.3), (0.74, 0.44), (0.74, 0.64), (0.32, 0.9)], [(-0.5, 0.3), (-0.74, 0.44), (-0.74, 0.64), (-0.32, 0.9)]):
        p = np.array(points) * [w, long]
        way = np.gradient(p, axis=0)
        across = np.column_stack([-way[:, 1], way[:, 0]]) / np.linalg.norm(way, axis=1, keepdims=True) * 0.026
        m.lamp(lay(prism(np.vstack([p + across, (p - across)[::-1]]), 0.03, 0.078)), 2.4, VEINS)


def _head(m):
    """The lantern of a lighthouse more than a face: a band of dark glass under a roof with a keel, with its two eyes in it."""
    def big(solid):
        return solid.warp(lambda p: NECK + (p - NECK) * HEAD)

    def column(r, low, high, edge=0.0, at=0.44, deep=1.0, grow=0.0):
        """With eight sides, one of them ahead."""
        a = np.radians(np.arange(8) * 45.0 + 22.5)
        r = r / np.cos(np.radians(22.5))
        points = [(at + deep * r * np.cos(t), r * np.sin(t)) for t in a]
        return plate(points, low, high, "y", 0.0, edge, edge) if edge else prism(points, low, high, "y", 0.0, grow)

    def glass(g=0.0):
        return column(0.4, 6.0, 6.75, deep=1.15, grow=g)
    _part(m, "face", "head", share=1.6, error=0.0036)
    m.add(big(glass()), "glass")
    base = column(0.5, 5.86, 6.2, 0.028, deep=1.12) & facets([((0, 0.8, 1), (0, 6.2, 0.86)), ((0, 0, -1), (0, 6, -0.4)), ((0, -0.8, 1), (0, 5.86, 0.84)), ((0, 1, 0), (0, 7, 0)), ((0, -1, 0), (0, 5, 0)), *sides(((1, 0, 0), (1, 6, 0)))])
    if is_fine():
        base = base - (box(3, 0.014, 3, at=(0, 6.03, 0.4)) - column(0.486, 5, 7, deep=1.12))
    m.add(big(base), "ivory")
    m.add(big(plate([(-0.16, 6.2), (-0.1, 5.76), (0.1, 5.76), (0.16, 6.2)], 0.7, 1.07, "z", 0.01, 0.022)), "petrol")
    # Its roof goes out ahead, as the peak of a cap.
    planes = [((0, -1, 0), (0, 6.52, 0)), ((0, -1, -0.12), (0, 6.52, 0.9)), ((0, 0.92, 0.42), (0, 6.86, 0.72)), ((0, 1, 0), (0, 6.95, 0)), ((0, 0.8, -0.6), (0, 6.86, -0.05)), ((0, 0.12, 1), (0, 6.58, 1.16)), ((0, 0, -1), (0, 6.6, -0.26)),
              *sides(((1, 0.7, 0), (0.42, 6.82, 0)), ((1, 0, 0), (0.56, 6.6, 0)), ((0.9, 0, 1), (0.52, 6.6, 0.72)), ((0.8, 0, -1), (0.5, 6.6, 0.0)))]

    def roof(g=0.0):
        return facets(planes, g).round(0.024 + 0.5 * g, 4)
    cap = roof()
    if is_fine():
        cap = cap - [slab(roof, "x", x, 0.013, 0.013, size=20) for x in (0.31, -0.31)] - slab(roof, "z", 0.5, 0.013, 0.013, size=20)
    m.add(big(cap), "ivory")
    # The bars of the glass, and an eye on each side of the one in the middle.
    for turn in np.radians(np.arange(0, 360, 45)):
        m.add(big(box(0.055, 0.42, 0.055, corner=0.008).turn("y", np.degrees(turn)).move(np.sin(turn) * 0.405, 6.36, 0.44 + np.cos(turn) * 0.465)), "gold")
    for s in (1, -1):
        m.lamp(big(inlay(glass, box(0.24, 0.095, 0.8, at=(s * 0.185, 6.385, 0.9)), -0.03, 0.014)), 3.3, EYES)
    m.lamp(big(column(0.408, 6.215, 6.250, deep=1.15)), 1.8, LINES)
    # Around x, in (y, z).
    m.add(big(plate([(6.7, 1.0), (6.86, 0.98), (7.12, 0.62), (7.24, 0.1), (7.2, -0.42), (6.98, -0.44), (6.7, -0.24)], -0.05, 0.05, "x", 0.0, 0.014, 0.014)), "petrol")
    m.add(big(plate([(6.8, 1.04), (6.88, 1.04), (7.16, 0.65), (7.285, 0.11), (7.245, -0.45), (7.18, -0.42), (7.215, 0.1), (7.1, 0.6)], -0.072, 0.072, "x", 0.0, 0.016, 0.016)), "gold")
    nape = facets([((0, 1, 0), (0, 6.6, 0)), ((0, -1, -0.3), (0, 5.8, -0.2)), ((0, 0.2, -1), (0, 6.1, -0.32)), ((0, 0, 1), (0, 6, 0.1)), ((1, 0, 0), (0.3, 6, 0)), ((-1, 0, 0), (-0.3, 6, 0))]).round(0.02)
    if is_fine():
        nape = nape - [box(0.48, 0.04, 0.05, at=(0, y, -0.32 + 0.2 * (6.1 - y))) for y in (6.05, 6.14, 6.23, 6.32)]
    m.add(big(nape), "gun")


def _cannons(m):
    x, y = AXIS
    _part(m, "cannon", "cannon_l", True, share=0.9)
    body = plate([(y - 0.33, -1.25), (y - 0.38, -0.6), (y - 0.38, 0.35), (y - 0.3, 0.55), (y + 0.3, 0.55), (y + 0.38, 0.3), (y + 0.38, -0.9), (y + 0.2, -1.25)], x - 0.33, x + 0.33, "x", 0.04, 0.03, 0.03)
    if is_fine():
        body = body - [box(0.05, 0.3, 0.045, at=(x + s * 0.33, y - 0.05, z), corner=0.0) for s in (1, -1) for z in np.arange(-1.12, -0.5, 0.1)]
    m.add(body, "graphite")
    # Its chamber, that gets hot: rings, and light between them. See Guardian.VENT_PLACE.
    m.lamp(drum(0.3, 0.4, 1.4, "z", 32, (x, y, 0)), 1.7, VENTS)
    for k in range(5):
        z = 0.56 + 0.155 * k
        m.add(lathe([(0.27, z - 0.04), (0.42, z - 0.04), (0.44, z - 0.02), (0.44, z + 0.02), (0.42, z + 0.04), (0.27, z + 0.04)], "z", 64, (x, y, 0)), "steel" if k % 2 else "gun")
    m.add(lathe([(0.2, 1.2), (0.36, 1.2), (0.4, 1.26), (0.4, 1.4), (0.33, 1.46), (0.33, 1.68), (0.365, 1.70), (0.38, 1.73), (0.38, 1.81), (0.365, 1.84), (0.3, 1.86), (0.24, 1.84), (0.22, 1.5)], "z", 72, (x, y, 0)), "ivory")
    m.add(lathe([(0.385, 1.29), (0.425, 1.29), (0.435, 1.30), (0.435, 1.36), (0.425, 1.37), (0.385, 1.37)], "z", 72, (x, y, 0)), "gold")
    m.lamp(drum(0.23, 1.42, 1.51, "z", 32, (x, y, 0)), 1.9, LINES)
    # On its sides, how far the warning has got.
    for s in (1, -1):
        for k in range(6):
            m.lamp(box(0.07, 0.14, 0.075, at=(x + s * 0.325, y + 0.245, -0.9 + 0.2 * k)), LINE * 1.2, (k + 0.5) / 6.4)
    # The cover of the chamber: it opens from its back.
    _part(m, "hatch", "hatch_l", True, share=1.1)
    hatch = plate([(y + 0.4, -0.86), (y + 0.5, -0.8), (y + 0.54, 0.4), (y + 0.5, 1.12), (y + 0.42, 1.2), (y + 0.42, 0.5), (y + 0.4, 0.4)], x - 0.36, x + 0.36, "x", 0.01, 0.024, 0.024)
    m.add(hatch, "ivory")
    m.fine(lambda: bolts(hatch, [(x + s * 0.3, 9, z) for s in (1, -1) for z in (-0.7, 0.05, 0.95)], (0, -1, 0), 0.026), "ivory")
    m.add(box(0.12, 0.07, 1.3, at=(x, y + 0.54, 0.1)).round(0.014), "petrol")


LEAVES = (((2.72, 6.62), (4.55, 6.12), (5.3, 5.05), (5.15, 4.72), (4.86, 4.98), (4.25, 5.78), (2.72, 6.22)),
          ((2.9, 6.2), (4.25, 5.76), (4.82, 4.75), (4.66, 4.3), (4.4, 4.55), (3.9, 5.42), (2.9, 5.85)))


def _plates(m):
    """What it loses first: the leaves of a gate on each shoulder, one over the other."""
    _part(m, "leaves", "plate_l", True, share=1.25)
    for k, points in enumerate(LEAVES):
        deep = 1.42 - 0.2 * k

        def shell(g=0.0):
            whole = prism(points, 0.1 - deep, 0.1 + deep, "z", 0.0, g)
            # It narrows to the back and to the front, as a roof.
            return whole & facets([((0, 0.35, 1), (0, 6.4, 0.1 + deep * 0.72)), ((0, 0.35, -1), (0, 6.4, 0.1 - deep * 0.72)), ((0.5, 0, 1), (4.6, 0, 0.1 + deep * 0.86)), ((0.5, 0, -1), (4.6, 0, 0.1 - deep * 0.86)),
                                   ((0, 1, 0), (0, 9, 0)), ((0, -1, 0), (0, 3, 0)), ((1, 0, 0), (7, 0, 0)), ((-1, 0, 0), (1, 0, 0))], g)
        leaf = shell().round(0.045, 4, 30)
        if is_fine():
            leaf = leaf - [box(9, 9, 0.022, at=(4, 6, z)) - shell(-0.022) for z in ((-0.52, 0.72) if k == 0 else (0.1,))]
        # Its lower edge.
        a, b = np.array(points[2]), np.array(points[3])
        up = (np.array(points[1]) - a) / np.linalg.norm(np.array(points[1]) - a) * 0.17
        end = prism([a + up, b + up + (b - a), b - up * 3 + (b - a), a - up * 3 + (a - b)], -3, 3)
        stripe = prism([a + up * 3.0, b + up * 3.0 + (b - a) * 3, b + up * 2.2 + (b - a) * 3, a + up * 2.2], -3, 3).move(*((a - b) * 0.2), 0.0) if k == 0 else None
        body = leaf - end
        if stripe:
            m.add(body & stripe, "petrol")
            body = body - stripe
        m.add(body, "ivory")
        m.add(leaf & end, "gold")
        if k == 0:
            m.fine(lambda: bolts(leaf, [(x, 9, z) for x in (3.0, 4.2) for z in (-0.64, -0.40, 0.60, 0.84)], (0, -1, 0), 0.036), "ivory")
    m.lamp(inlay(lambda g: prism(LEAVES[0], -2, 2, "z", 0.0, g), prism([(3.0, 5.6), (4.42, 5.95), (4.42, 6.5), (3.0, 7.0)], 0.07, 0.13), -0.03, 0.014), LINE, LINES)
    _part(m, "frame", "plate_l", True, share=0.7)
    m.add(plate([(2.62, 5.75), (2.62, 6.35), (2.95, 6.3), (4.1, 5.5), (4.4, 4.7), (4.2, 4.6), (3.7, 5.2)], -0.5, 0.7, "z", 0.03, 0.022, 0.022), "graphite")
    for z in (-0.35, 0.55):
        m.add(rod((2.62, 5.62, z), (3.35, 5.35, z), 0.1), "gun")
        m.add(rod((3.3, 5.37, z), (4.05, 5.1, z), 0.06), "steel")
        m.add(rod((3.28, 5.376, z), (3.38, 5.339, z), 0.115), "gold")


def _packs(m):
    """On its back: what feeds it, and half of the ring that it was made to hold."""
    _part(m, "tanks", "pack_l", True, share=0.9)
    for x, z, high in ((0.62, -2.05, 6.05), (1.42, -1.95, 5.8)):
        low, at = high - 2.1, (x, 0, z)
        m.add(lathe([(0, low), (0.2, low), (0.30, low + 0.045), (0.34, low + 0.13), (0.34, high - 0.24), (0.315, high - 0.13), (0.22, high - 0.04), (0, high)], "y", 72, at), "petrol")
        for y in (low + 0.4, high - 0.5):
            m.add(lathe([(0.32, y - 0.06), (0.375, y - 0.06), (0.387, y - 0.045), (0.387, y + 0.045), (0.375, y + 0.06), (0.32, y + 0.06)], "y", 72, at), "gold")
        m.lamp(drum(0.352, low + 0.62, high - 0.72, "y", 56, at) & box(0.07, 24, 0.5, at=(x, 5, z - 0.4)), LINE, LINES)
    m.add(box(1.6, 0.3, 0.5, at=(1.0, 4.75, -1.85)).round(0.03), "graphite")
    # The half of the ring, with the clamps that closed on the cage. From 6 to 104 degrees from up.
    middle, r = np.array((0.0, 4.75)), 2.95
    first, last = -14.0, 84.0
    _part(m, "hoop", "pack_l", True, share=0.9)

    def hoop(g=0.0, a=first, b=last):
        return plate(arc(middle, r - 0.17 - g, r + 0.17 + g, a, b), -1.9 - 0.13 - g, -1.9 + 0.13 + g, "z", 0.0, 0.05 + 0.5 * g, 0.05 + 0.5 * g)
    band = hoop()
    if is_fine():
        band = band - [box(9, 0.022, 9, at=(4.6 + r - 0.5, 0, 0)).turn("z", a).move(0, middle[1], 0) - hoop(-0.022, first - 1, last + 1) for a in np.linspace(first, last, 8)[1:-1]]
    m.add(band, "ivory")
    m.add(prism(arc(middle, r - 0.26, r - 0.15, first, last), -2.0, -1.8), "gun")
    m.lamp(prism(arc(middle, r - 0.028, r + 0.038, first + 4, last - 4), -1.9 + 0.09, -1.9 + 0.146), LINE, LINES)
    m.lamp(prism(arc(middle, r - 0.028, r + 0.038, first + 4, last - 4), -1.9 - 0.146, -1.9 - 0.09), LINE, LINES)
    outline = [(-0.24, r + 0.26), (-0.17, r - 0.3), (-0.07, r - 0.52), (0.07, r - 0.52), (0.17, r - 0.3), (0.24, r + 0.26)]
    for a in (22.0, 52.0, 82.0):
        clamp = plate(outline, -0.19, 0.19, "z", 0.02, 0.03, 0.03)
        if is_fine():
            clamp = clamp - line(outline, "z", 0.176, 1, 0.05, 0.016) - line(outline, "z", -1, -0.176, 0.05, 0.016)
        m.add(clamp.turn("z", -a).move(0, middle[1], -1.9), "gold" if a == 52.0 else "petrol")
    for a in (40.0, 78.0):
        t = np.radians(a)
        m.add(rod((1.0, 5.05, -1.9), (np.sin(t) * (r - 0.15), middle[1] + np.cos(t) * (r - 0.15), -1.9), 0.085), "gun")


def _arms(m):
    x, y, z = SHOULDER
    _part(m, "shoulder", "arm_l", True, share=0.8)
    cap, band, make = hub(SHOULDER[1:], 0.62, 2.35, 3.75, 10)
    m.add(cap, "gun")
    m.add(band, "gold")
    m.fine(make, "steel")

    def round_(g=0.0):
        return lathe([(0, 2.4 - g), (0.6, 2.4 - g), (0.73 + g * 0.7, 2.47 - g * 0.5), (0.78 + g, 2.6), (0.78 + g, 3.35), (0.73 + g * 0.7, 3.48 + g * 0.5), (0.6, 3.55 + g), (0, 3.55 + g)], "x", 88, (0, y, z))
    m.add(round_(), "graphite")
    m.fine(lambda: [ring(0.78, 0.020, "x", (at, y, z), 88, 10) for at in (2.75, 3.0, 3.25)], "steel")
    m.add(inlay(round_, box(0.62, 1.4, 2.0, at=(2.98, y + 0.55, z)), -0.02, 0.07).round(0.02, 3, 50), "petrol")
    elbow, wrist = np.array([3.15, 2.75, -0.3]), np.array([3.15, 0.95, 0.75])
    _part(m, "upper", "arm_l", True, share=0.8)
    outline = [(3.95, 0.5), (3.75, -0.35), (2.95, -0.85), (2.5, -0.6), (2.6, 0.05), (3.3, 0.6)]
    upper = plate(outline, 2.72, 3.5, "x", 0.05, 0.03, 0.03)
    if is_fine():
        upper = upper - line(outline, "x", 3.482, 4, 0.14, 0.02)
    m.add(upper, "gun")
    cap, band, make = hub(elbow[1:], 0.42, 2.55, 3.74, 8)
    m.add(cap, "gold")
    m.add(band, "steel")
    m.fine(make, "steel")
    # The forearm: a pillar, with its plates standing off it.
    _part(m, "forearm", "arm_l", True, share=1.0)

    m.add(plate([(3.05, -0.35), (2.6, -0.72), (1.2, 0.18), (0.85, 0.55), (0.95, 1.15), (1.35, 1.12), (2.75, 0.28)], 2.68, 3.62, "x", 0.06, 0.03, 0.03), "graphite")
    planes = [((0, 0.86, 0.5), (0, 3.3, 0.45)), ((0, -0.86, 0.35), (0, 0.98, 1.2)), ((0, 0.42, 1), (0, 2.0, 1.14)), ((0, -0.5, -0.86), (0, 1.9, -0.6)), ((1, 0.06, 0), (3.95, 2.0, 0)), ((-1, 0, 0), (2.45, 2.0, 0)), ((1, 0, 0.9), (3.78, 2.2, 0.95)),
              ((-1, 0, 0.9), (2.62, 2.2, 0.95)), ((1, 0, -1.0), (3.86, 1.9, -0.45)), ((0, 0, -1), (0, 0, -0.28))]
    tilt = rotation("x", 24)
    for low, high, paint in ((2.52, 3.5, "ivory"), (1.72, 2.45, "ivory"), (0.95, 1.65, "petrol")):
        ends = [(tuple(tilt @ [0, s, 0]), tuple(tilt @ (np.array([3.2, at, 0]) - [3.2, 2.0, 0.3]) + [3.2, 2.0, 0.3])) for s, at in ((1, high), (-1, low))]
        armour = facets(planes + ends).round(0.045, 4) - prism([(3.4, -0.75), (2.6, -0.75), (0.9, 0.18), (0.9, 0.95), (1.35, 1.0), (2.75, 0.26), (3.4, 0.0)], 2.66, 3.64, "x")
        if is_fine():
            # A line sunk around its front.
            armour = armour - (facets([(way, tuple(np.array(at) - np.array(way) / np.linalg.norm(way) * 0.07)) for way, at in ends] + [((0, 0, 1), (0, 0, 9)), ((0, 0, -1), (0, 0, 0.62)), ((1, 0, 0), (9, 0, 0)), ((-1, 0, 0), (0, 0, 0))])
                               - facets([(way, tuple(np.array(at) - np.array(way) / np.linalg.norm(way) * 0.088)) for way, at in ends] + [((0, 0, 1), (0, 0, 9.5)), ((0, 0, -1), (0, 0, 0.5)), ((1, 0, 0), (9.5, 0, 0)), ((-1, 0, 0), (-0.5, 0, 0))])
                               - facets(planes, -0.020))
        m.add(armour, paint)
        middle = (low + high) / 2.0
        m.fine(lambda: bolts(armour, [(9, middle + 0.10, 0.35)], (-1, 0, 0), 0.034), "ivory")
    # The light goes down its forearm as it warns.

    def shell(g=0.0):
        return facets(planes, g)
    for k in range(5):
        t = k / 4.0
        at = 3.02 - 1.72 * t
        m.lamp(inlay(shell, box(0.8 - 0.07 * k, 0.085, 6, at=(3.2, at, 2.6)).turn("x", 12, (3.2, at, 1.0)) & box(9, 9, 3, at=(3.2, 2, 2.0)), -0.04, 0.012), LINE * 1.1, (k + 0.5) / 5.4)
    _part(m, "rams", "arm_l", True, share=0.6)
    for at in (2.56, 3.78):
        m.add(rod((at, 3.5, -0.35), (at, 2.35, -0.62), 0.105), "gun")
        m.add(rod((at, 2.42, -0.604), (at, 2.33, -0.625), 0.118), "gold")
        m.add(rod((at, 2.45, -0.6), (at, 1.2, 0.05), 0.06), "steel")
    m.add(hose([(2.7, 3.9, -0.55), (2.5, 3.3, -0.95), (2.65, 2.4, -0.95), (2.9, 1.7, -0.45)], 0.08, 0.06, 0.02), "rubber")
    # The hand: a clamp of three fingers around what it was made to hold.
    _part(m, "hand", "arm_l", True, share=0.8)
    basis = frame_of(elbow - wrist)
    m.add(placed(lathe([(0, -0.32), (0.5, -0.32), (0.56, -0.29), (0.58, -0.24), (0.58, 0.1), (0.56, 0.15), (0.5, 0.18), (0, 0.18)], "y", 72), basis, wrist), "gun")
    m.add(placed(lathe([(0.55, -0.12), (0.62, -0.12), (0.635, -0.105), (0.635, 0.005), (0.62, 0.02), (0.55, 0.02)], "y", 72), basis, wrist), "gold")
    m.add(box(1.1, 0.42, 0.8, at=(3.15, 0.66, 1.0)).round(0.06), "graphite")
    m.add(rod((2.52, 0.72, 1.12), (3.78, 0.72, 1.12), 0.17), "steel")
    ahead = [(0.86, 1.05), (0.98, 1.55), (0.72, 2.02), (0.3, 2.28), (0.0, 2.3), (0.0, 2.12), (0.28, 1.98), (0.5, 1.72), (0.56, 1.35), (0.46, 1.05)]
    behind = [(0.8, 0.95), (0.8, 0.45), (0.5, 0.05), (0.0, -0.1), (0.0, 0.12), (0.3, 0.3), (0.46, 0.55), (0.46, 0.95)]
    _finger(m, 2.9, 3.4, behind)
    _part(m, "fingers", "grip_l", True, share=0.8)
    for low, high in ((2.62, 2.98), (3.32, 3.68)):
        _finger(m, low, high, ahead)


def _finger(m, low, high, points):
    finger = plate(points, low, high, "x", 0.03, 0.03, 0.03)
    end = box(24, 0.31, 24, at=(0, 0.155 - 0.01, 0))
    if is_fine():
        finger = finger - (box(24, 0.024, 24, at=(0, 0.62, 0)) - prism(grown(points, 0.94), low + 0.022, high - 0.022, "x"))
    m.add(finger - end, "ivory")
    m.add(finger & end, "gold")


def _legs(m):
    x, y, z = LEG
    _part(m, "thigh", "leg_l", True, share=0.8)
    cap, band, make = hub((y, z), 0.46, 1.4, 2.25)
    m.add(cap, "gun")
    m.add(band, "gold")
    m.fine(make, "steel")
    m.add(plate([(2.35, -1.72), (2.4, -2.2), (1.9, -2.6), (1.0, -2.72), (0.95, -2.12), (1.6, -1.62)], 1.42, 2.1, "x", 0.06, 0.03, 0.03), "graphite")
    _part(m, "shin", "leg_l", True, share=1.0)
    outline = [(1.72, -1.9), (1.75, -2.72), (1.3, -2.92), (0.42, -2.9), (0.36, -1.95), (0.9, -1.78)]
    shell = plate(outline, 1.3, 2.24, "x", 0.08, 0.045, 0.045)
    if is_fine():
        shell = shell - line(outline, "x", 2.220, 3, 0.13, 0.02) - (box(9, 0.026, 9, at=(4, 1.12, 0)) - prism(grown(outline, 0.96), 1.32, 2.215, "x"))
    band = box(9, 0.13, 9, at=(0, 1.42, 0))
    m.add(shell - band, "ivory")
    m.add(shell & band, "petrol")
    m.lamp(box(0.05, 0.62, 0.075, at=(2.235, 0.80, -2.36)), LINE, LINES)
    planes = [((0, 1, 0), (0, 0.42, 0)), ((0, -1, 0), (0, 0, 0)), ((0, 0.7, 1), (0, 0.18, -1.45)), ((0, 0.7, -1), (0, 0.18, -3.4)), ((1, 0.6, 0), (2.5, 0.15, 0)), ((-1, 0.6, 0), (1.02, 0.15, 0)), ((1, 0, 1), (2.25, 0, -1.6)),
              ((-1, 0, 1), (1.27, 0, -1.6)), ((1, 0, -1), (2.25, 0, -3.2)), ((-1, 0, -1), (1.27, 0, -3.2))]

    def foot(g=0.0):
        return facets(planes, g).round(0.03 + 0.5 * g, 4)
    _part(m, "foot", "leg_l", True, share=0.8)
    m.add(foot(), "gun")
    for low, high in ((-1.9, -1.2), (-3.6, -2.95)):
        m.add(pad(foot, [(low, 1.36), (high, 1.36), (high, 2.16), (low, 2.16)], "y", 0.06, 0.8, 0.05, 0.02, 0.03), "petrol")
    m.add(lathe([(0.3, 0.36), (0.52, 0.36), (0.52, 0.475), (0.50, 0.495), (0.3, 0.52)], "y", 72, (1.77, 0, -2.4)), "gold")
    m.add([rod((at, 0.5, -1.72), (at, 1.35, -1.62), 0.11) for at in (1.28, 2.26)], "gun")
    m.add([rod((at, 1.28, -1.628), (at, 1.36, -1.619), 0.122) for at in (1.28, 2.26)], "gold")
    # What pushes the hips up: it slides, as they go up and the feet do not.
    _part(m, "jack", "hips", True, share=0.5)
    m.add([rod((at, 0.9, -1.665), (at, 2.05, -1.55), 0.062) for at in (1.28, 2.26)], "steel")


def _tears(m):
    """Where its pieces come apart."""
    tears(m, "tear", [("plate_l", (2.70, 5.86, 0.1), ("z", 90.0)), ("plate_r", (-2.70, 5.86, 0.1), ("z", -90.0)), ("pack_l", (0.36, 4.75, -1.85), ("z", 90.0)), ("pack_r", (-0.36, 4.75, -1.85), ("z", -90.0))],
          0.26, ("ivory", "copper", "petrol", "rubber", "gold"))
