"""The Guardian, the colossus that holds the cage: part of the station more than a robot. Pale plates as those of a
building over dark metal, gold where it turns, half a ring of the cage on its back and hands made to hold it. It looks to
+z, its left is +x and the floor is y = 0. Its bones are those of Guardian.bone_names(), which it follows to the
millimetre: the code moves them. See Guardian and guardian.gdshader."""
import numpy as np

from .heavy import (around, bars, box, circle, frame_of, grown, hub, panel, plate, sector, sided, slab)
from .skins import Coat, SkinnedMachine, along, curve, rivets, seam, sink
from .solid import Solid, drum, facets, lathe, ring, rotation, skin

SIZE, CENTER, HEIGHT, NEON = 1.0, 3.4, 7.4, (0.2, 0.85, 1.0)
#: The orders of its lights: those of a scale, from 0 to 1; its lines; its eyes; what its heart feeds; its heart; what
#: gets hot in its cannons.
LINES, EYES, VEINS, HEART, VENTS = 1.5, 2.5, 3.5, 4.5, 5.5
#: What it strikes with, for its shader: its hands, its cannons and its heart, as in Guardian.Weapon.
WEAPONS = {"arm": 1, "grip": 1, "cannon": 2, "hatch": 2, "petal": 3, "ring": 3}
#: What it loses. The rest of it stays there, down, for the story.
TORN = ("plate_l", "plate_r", "pack_l", "pack_r")
LINE = 2.2
CORE = (0.0, 4.05, 2.15)
#: Its bones, in the order of Guardian.bone_names().
BONES = ["hips", "chest", "head", "arm_l", "arm_r", "leg_l", "leg_r", "cannon_l", "cannon_r", "plate_l", "plate_r", "pack_l", "pack_r",
         *("petal_%d" % i for i in range(7)), "ring", "hatch_l", "hatch_r", "grip_l", "grip_r"]
SHOULDER = (3.0, 4.2, 0.2)
PIVOTS = {"cannon": (2.05, 5.6, -0.4), "plate": (2.6, 5.6, 0.1), "pack": (1.1, 5.1, -1.6), "leg": (1.75, 2.0, -2.0)}
#: Of the axis of its cannons.
AXIS = (2.05, 5.8)
#: As Guardian.PETAL_SCALES: the first half, that the other repeats.
PETALS = 7
PETAL_LONG = (2.1, 1.9, 1.68, 1.55)
#: How far out of a straight line its middle is: closed, they are a dome and not a cone.
BULGE = 0.3
PETAL_WIDE = (1.16, 1.0, 0.94, 0.94)
FINER = 1.0
#: Where its head turns, and how much larger it is than what is written.
NECK = np.array([0.0, 5.75, 0.4])
HEAD = 1.22
COATS = {
    "ivory": Coat((0.93, 0.92, 0.88), 0.0, 0.4, 0.4, share=1.0),
    "teal": Coat((0.03, 0.27, 0.33), 0.1, 0.4, 0.4, share=1.0),
    "black": Coat((0.045, 0.05, 0.06), 0.0, 0.45, 0.3),
    "iron": Coat((0.13, 0.145, 0.17), 0.6, 0.46, 0.3),
    "gun": Coat((0.3, 0.32, 0.36), 0.9, 0.38, 0.2, 0.25),
    "steel": Coat((0.72, 0.73, 0.75), 0.95, 0.22, 0.0, 0.2),
    "gold": Coat((0.86, 0.6, 0.24), 0.9, 0.28, 0.0, 0.15, share=0.7),
    "rubber": Coat((0.045, 0.047, 0.055), 0.0, 0.76),
    "neon": Coat((0.03, 0.03, 0.03), 0.0, 0.4),
}


def _add(m, add, solid, bone, paint, **more):
    getattr(m, add)(solid, bone, paint, **more)


def _hips(m):
    bone, more = "hips", {"piece": "body"}
    block = facets([((0, 1, 0), (0, 2.95, 0)), ((0, -1, 0.1), (0, 1.6, -0.6)), ((0, 0.2, 1), (0, 2.4, 0.75)), ((0, -0.8, 1), (0, 1.9, 0.6)), ((0, 0.1, -1), (0, 2.3, -2.3)), ((0, -0.8, -1), (0, 1.8, -2.1))]
                   + sided(((1, 0.1, 0), (1.2, 2.3, 0)), ((1, -0.9, 0), (1.0, 1.75, 0)), ((1, 0.9, 0), (1.05, 2.8, 0)), ((1, 0, 1), (1.05, 2.2, 0.55)), ((1, 0, -1), (1.05, 2.2, -2.05))), 0.03, [-1.5, 1.4, -2.6], [1.5, 3.1, 1.0])
    m.add(block, bone, "iron", relief=seam(seam(block, box(5, 0.5, 5, at=(0, 2.25, 0))), box(1.1, 5, 5)), cell=0.016, **more)
    front = plate([(-0.5, 2.7), (-0.72, 2.45), (-0.42, 1.85), (0.0, 1.55), (0.42, 1.85), (0.72, 2.45), (0.5, 2.7)], 0.3, 1.4, corner=0.03)
    panel(m, "add", block, front, 0.09, bone, "ivory", "body", inner=0.06, dot=0.02, spots=[(0.44, 2.6, 0.8), (-0.44, 2.6, 0.8), (0.3, 1.95, 0.7), (-0.3, 1.95, 0.7)])
    m.add(skin(block.grow(0.09), box(0.05, 0.62, 3, at=(0, 2.2, 1)), 0.008, 0.04), bone, "neon", glow=LINE, order=LINES, error=0.003, **more)
    back = plate([(-0.6, 2.75), (-0.8, 2.4), (-0.5, 1.8), (0.5, 1.8), (0.8, 2.4), (0.6, 2.75)], -2.7, -1.8, corner=0.03)
    panel(m, "add", block, back, 0.09, bone, "teal", "body", inner=0.06, dot=0.02, spots=[(0.55, 2.65, -2.4), (-0.55, 2.65, -2.4)])
    waist = lathe([(0, 2.75), (1.05, 2.75), (1.05, 2.95), (0.9, 3.0), (0.86, 3.35), (0, 3.35)], "y", 0.015).move(z=-0.5)
    m.add(waist, bone, "gun", relief=sink(waist, bars("y", 0.09, 0.04, box(24, 0.35, 24, at=(0, 3.18, 0))), 0.02), **more)
    m.bolts(waist, circle(0.98, 18, "y", (0, 3.2, -0.5)), (0, -1, 0), 0.045, bone, alone=True, **more)
    hub(m, bone, "body", (0, *PIVOTS["leg"][1:]), 0.52, 0.95, 1.45, add="twins")
    # Over its hips, a skirt of armour.
    skirt = plate([(3.0, -1.35), (3.06, -2.3), (2.75, -2.85), (2.05, -2.95), (1.72, -2.35), (1.95, -1.3)], 2.3, 2.44, 0.03, 0.04, "x").turn("z", 8, (2.37, 3.0, 0))
    m.twins(skirt, bone, "ivory", relief=seam(skirt, skirt.grow(-0.055) | box(0.3, 24, 24)), share=1.2, **more)
    m.twins(box(1.5, 0.22, 0.5, 0.03, at=(1.65, 2.8, -1.9)), bone, "gun", **more)
    # Its front hangs from its waist: pipes that go up into the chest.
    for x, z in ((0.55, 0.62), (0.8, 0.45)):
        m.rod(curve([(x, 2.6, z), (x + 0.12, 2.95, z + 0.35), (x + 0.1, 3.35, z + 0.4), (x, 3.65, z + 0.2)], 10), 0.075, bone, "rubber", ribs=(0.018, 0.055), **more)


def _chest(m):
    bone, more = "chest", {"piece": "chest"}
    trunk = facets([((0, 1, 0), (0, 5.5, 0)), ((0, 1, 0.7), (0, 5.42, 0.9)), ((0, -1, 0.05), (0, 3.1, 0)), ((0, 0.25, 1), (0, 4.6, 1.72)), ((0, -0.55, 1), (0, 3.6, 1.68)), ((0, 0.15, -1), (0, 4.4, -1.75)), ((0, -0.7, -1), (0, 3.5, -1.55))]
                   + sided(((1, 0.12, 0), (2.02, 4.5, 0)), ((1, -0.75, 0), (1.72, 3.6, 0)), ((1, 0.9, 0), (1.8, 5.25, 0)), ((1, 0, 0.9), (1.75, 4.5, 1.2)), ((1, 0, -1), (1.75, 4.4, -1.3))), 0.035, [-2.3, 2.9, -2.1], [2.3, 5.8, 2.1])
    well = drum(1.0, 1.35, 2.6, axis="z").move(y=CORE[1])
    m.add(trunk.cut(well), bone, "iron", relief=seam(seam(trunk, box(24, 0.9, 24, at=(0, 4.05, 0))), box(2.6, 24, 24)), cell=0.016, error=0.008, **more)
    # Its breast, on both sides of the heart, and over it.
    side = plate([(1.32, 3.32), (1.95, 3.7), (2.2, 4.3), (2.12, 4.95), (1.5, 5.32), (0.72, 5.32), (0.85, 5.12), (1.24, 4.72), (1.42, 4.1)], 0.4, 2.4, corner=0.04)
    panel(m, "twins", trunk, side, 0.12, bone, "ivory", "chest", inner=0.07, dot=0.024, spots=[(1.5, 3.6, 1.6), (1.9, 4.3, 1.3), (1.75, 4.95, 1.3), (1.0, 5.22, 1.5)], share=1.2)
    m.twins(skin(trunk.grow(0.12), plate([(1.62, 3.72), (1.66, 3.72), (1.86, 4.28), (1.78, 4.8), (1.4, 5.08), (1.38, 5.05), (1.74, 4.78), (1.81, 4.28)], 0.4, 2.4), 0.008, 0.04), bone, "neon", glow=LINE, order=LINES, error=0.003, **more)
    low = plate([(0.0, 2.72), (0.5, 2.85), (1.18, 3.2), (0.98, 3.38), (0.62, 2.98), (0.0, 2.85)], 0.7, 2.2, corner=0.01)
    m.twins(slab(trunk, low, 0.1), bone, "gold", **more)
    for low, high in ((-1.5, -0.95), (-0.85, 0.9)):
        region = box(1.1, 1.0, high - low, at=(2.1, 3.55, (low + high) / 2.0))
        panel(m, "twins", trunk, region, 0.07, bone, "teal", "chest", [(1.95, 3.9, low + 0.1), (1.95, 3.9, high - 0.1)], inner=0.06)
    # Between the shoulders and the neck: what holds the cannons, seen once the plates have gone.
    deck = box(3.9, 0.14, 1.9, 0.03, at=(0, 5.5, -0.35))
    m.add(deck, bone, "gun", relief=sink(deck, bars("x", 0.16, 0.05, box(24, 24, 1.5, at=(0, 5.5, -0.35))), 0.018), **more)
    for x in (1.72, 2.38):
        bracket = plate([(5.45, -0.95), (5.45, 0.2), (5.72, 0.0), (5.95, -0.25), (5.95, -0.55), (5.72, -0.85)], x - 0.055, x + 0.055, 0.012, 0.03, "x")
        m.twins(bracket, bone, "iron", **more)
    hub(m, bone, "chest", (0, *SHOULDER[1:]), 0.72, 1.7, 2.35, add="twins")
    shelf = plate([(5.42, -0.9), (5.42, 0.9), (5.2, 1.0), (4.95, 0.7), (4.95, -0.7), (5.2, -1.0)], 2.3, 3.5, 0.02, 0.03, "x")
    m.twins(shelf, bone, "gun", relief=sink(shelf, bars("z", 0.2, 0.08, box(1.0, 24, 1.5, at=(2.95, 5.4, 0))), 0.03), **more)
    m.bolts(shelf, [(x, 5.8, z) for x in (2.5, 3.3) for z in (-0.72, 0.72)], (0, -1, 0), 0.06, bone, **more)
    # The spine.
    for k in range(5):
        y = 3.4 + 0.42 * k
        bump = facets([((0, 1, 0), (0, y + 0.16, 0)), ((0, -1, 0), (0, y - 0.16, 0)), ((0, 0.3, -1), (0, y, -2.02)), ((1, 0, -0.5), (0.36, 0, -1.8)), ((-1, 0, -0.5), (-0.36, 0, -1.8)), ((0, 0, 1), (0, 0, -1.4))], 0.02, [-0.7, y - 0.3, -2.3], [0.7, y + 0.3, -1.2])
        m.add(bump, bone, "gold" if k % 2 == 0 else "gun", **more)
    neck = lathe([(0, 5.35), (0.62, 5.35), (0.62, 5.6), (0.52, 5.66), (0.36, 5.68), (0.36, 5.95), (0, 5.95)], "y", 0.012).move(z=0.35)
    m.add(neck, bone, "gun", relief=sink(neck, bars("y", 0.07, 0.03, box(24, 0.26, 24, at=(0, 5.82, 0))), 0.016), **more)


def _heart(m):
    """What it guards inside: a ball of light in a well, with a ring of gold teeth that turns."""
    bone, more = "chest", {"piece": "chest"}

    def at(solid):
        return solid.move(*CORE)
    well = lathe([(0.86, -0.75), (1.02, -0.75), (1.02, 0.02), (0.98, 0.06), (0.9, 0.06), (0.86, -0.1)], "z", 0.01)
    fins = Solid(lambda p, f=well: f(p) + 0.03 * (np.cos(np.arctan2(p[:, 1], p[:, 0]) * 28.0) > 0.2), well.low, well.high)
    m.add(at(well), bone, "gun", relief=at(fins), **more)
    m.add(at(drum(0.95, -0.78, -0.7, 0.01, "z")), bone, "black", error=0.01, **more)
    collar = lathe([(1.0, -0.6), (1.34, -0.6), (1.36, -0.12), (1.3, 0.02), (1.2, 0.06), (1.0, 0.06)], "z", 0.012)
    m.add(at(collar), bone, "ivory", relief=rivets(seam(at(collar), at(ring(1.17, 0.06, 0.05, "z"))), [np.add(p, CORE) for p in circle(1.3, 24, "z", (0, 0, 0.0))], 0.02), error=0.005, **more)
    for i in range(PETALS):
        a = np.degrees(2.0 * np.pi * (i + 1) / (PETALS + 1))
        hinge = drum(0.1, -0.34, 0.34, 0.015, "x").move(0, 1.0, 0.0) | box(0.36, 0.2, 0.2, 0.02, at=(0, 1.08, -0.08))
        m.add(at(hinge.turn("z", a)), bone, "steel", error=0.005, share=0.6, **more)
    heart = lathe([(0, -0.74), *[(0.74 * np.sin(t), -0.74 * np.cos(t)) for t in np.radians(np.arange(6, 175, 6))], (0, 0.74)], "z").move(0, 0, -0.1)
    m.add(at(heart), bone, "neon", glow=1.0, order=HEART, error=0.004, cell=0.02, **more)
    m.add(at(ring(0.875, 0.028, 0.075, "z")), bone, "neon", glow=2.4, order=VEINS, error=0.003, cell=0.012, **more)
    # What turns: its own bone.
    turning = lathe([(0.91, 0.03), (1.0, 0.03), (1.0, 0.12), (0.97, 0.15), (0.91, 0.12)], "z", 0.006)
    m.add(at(turning), "ring", "gold", piece="chest", error=0.004)
    for tooth in around(box(0.13, 0.09, 0.09, 0.012, at=(0, 0.985, 0.125)), 14, (0, 0, 0)):
        m.add(at(tooth), "ring", "gold", piece="chest", error=0.004, cell=0.012, share=0.5)


def _line(points, wide, low, high):
    """What is near a line of x and y, between two heights."""
    p = np.asarray(points, float)

    def field(q):
        least = np.full(len(q), np.inf)
        for a, b in zip(p, p[1:]):
            t = np.clip(((q[:, :2] - a) @ (b - a)) / ((b - a) @ (b - a)), 0.0, 1.0)
            least = np.minimum(least, np.linalg.norm(q[:, :2] - a - t[:, None] * (b - a), axis=1))
        return np.maximum(least - wide, np.maximum(low - q[:, 2], q[:, 2] - high))
    return Solid(field, [*(p.min(0) - wide), low], [*(p.max(0) + wide), high])


def _petal(m, i):
    """One of the plates that close over the heart: pale outside, and inside dark with veins of light. Its y goes along it
    and its z to the inside; open, it is a dish around the heart, and closed they are a dome."""
    long, wide = PETAL_LONG[i], PETAL_WIDE[i]
    a = 2.0 * np.pi * (i + 1) / (PETALS + 1)
    turned = rotation("z", np.degrees(a))
    root = np.array(CORE) + turned @ [0.0, 1.0, 0.0]
    rise = max(0.97 - 0.407 * long, 0.06) / 0.91
    bone, last = "petal_%d" % i, "petal_%d" % (PETALS - 1 - i)

    def lay(solid):
        def straight(p):
            t = np.clip(p[:, 1] / long, 0.0, 1.1)
            return np.column_stack([p[:, :2], p[:, 2] - rise * t ** 3 + BULGE * np.sin(np.pi * np.minimum(t, 1.0)) ** 2 * (1.0 - 0.3 * t) - 0.14 * (p[:, 0] / wide * 2.0) ** 2])
        bent = solid.bend(straight, 0.45)
        return bent.place(turned, root)
    w = wide / 2.0
    outline = [(-0.62 * w, 0.02), (-0.7 * w, 0.2 * long), (-w, 0.42 * long), (-0.98 * w, 0.66 * long), (-0.42 * w, long)]
    outline = (outline + [(-u, v) for u, v in outline[::-1]])[::-1]
    twin = (last, "petal_%d" % (PETALS - 1 - i))
    more = {"piece": "petal_%d" % i}
    if last != bone:
        more["twin"] = twin
    back = plate(outline, -0.05, 0.06, 0.018, 0.02)
    grooves = Solid(lambda p: np.maximum(np.abs(p[:, 0]) - w * 0.62 * (1.0 - 0.6 * p[:, 1] / long), np.abs(((p[:, 1] / 0.16 + 0.35 * np.abs(p[:, 0]) / 0.16) % 1.0) - 0.5) * 0.16 - 0.025), back.low, back.high)
    m.add(lay(back), bone, "iron", relief=lay(sink(back, Solid(lambda p: np.maximum(grooves(p), -p[:, 2]), back.low, back.high), 0.014)), error=0.006, **more)
    outer = plate(grown(outline, 0.95), -0.125, -0.045, 0.02, 0.02)
    spine = plate([(-0.09, 0.12 * long), (-0.13, 0.55 * long), (-0.05, 0.93 * long), (0.05, 0.93 * long), (0.13, 0.55 * long), (0.09, 0.12 * long)][::-1], -0.18, -0.1, 0.018, 0.01)
    fine = seam(seam(outer, plate(grown(outline, 0.82), -1, 1, corner=0.02)), box(24, 0.02, 24, at=(0, 0.52 * long, 0)), 0.02)
    dots = [(s * x * w, y * long, -0.12) for s in (1, -1) for x, y in ((0.55, 0.16), (0.8, 0.42), (0.5, 0.76))]
    m.add(lay(outer), bone, "ivory", relief=lay(rivets(fine, dots, 0.022)), share=1.3, **more)
    m.add(lay(spine), bone, "teal", error=0.005, **more)
    tip = plate([(-0.58 * w, 0.92 * long), (-0.44 * w, 1.02 * long), (0.44 * w, 1.02 * long), (0.58 * w, 0.92 * long)][::-1], -0.14, 0.08, 0.02, 0.01)
    m.add(lay(tip), bone, "gold", error=0.005, **more)
    # Inside: a line along it, and one along each of its edges.
    for points in ([(0, 0.1), (0, 0.5)], [(0.5, 0.3), (0.74, 0.44), (0.74, 0.64), (0.32, 0.9)], [(-0.5, 0.3), (-0.74, 0.44), (-0.74, 0.64), (-0.32, 0.9)]):
        p = np.array(points) * [w, long]
        m.add(lay(_line(p, 0.021, 0.04, 0.075)), bone, "neon", glow=2.3, order=VEINS, error=0.003, cell=0.01, **more)


def _petals(m):
    for i in range(PETALS // 2 + 1):
        _petal(m, i)


def _head(m):
    """The lantern of a lighthouse more than a face: a band of dark glass under a roof with a keel, with its two eyes in it."""
    first = len(m.parts)
    bone, more = "head", {"piece": "head"}

    def column(r, low, high, edge=0.02, at=0.4, deep=1.0):
        """With eight sides, one of them ahead."""
        a = np.radians(np.arange(8) * 45.0 + 22.5)
        r = r / np.cos(np.radians(22.5))
        return plate([(at + deep * r * np.cos(t), r * np.sin(t)) for t in a], low, high, edge, 0.0, "y")
    glass = column(0.4, 6.0, 6.75, at=0.44, deep=1.15)
    m.add(glass, bone, "black", error=0.004, **more)
    base = column(0.5, 5.86, 6.2, 0.03, at=0.44, deep=1.12) & facets([((0, 0.8, 1), (0, 6.2, 0.86)), ((0, 0, -1), (0, 6, -0.4)), ((0, -0.8, 1), (0, 5.86, 0.84))], 0.03, [-1, 5, -1], [1, 7, 2])
    m.add(base, bone, "ivory", relief=rivets(seam(base, box(24, 0.17, 24, at=(0, 6.02, 0))), [(s * 0.2, 6.02, 1.0) for s in (1, -1)], 0.014), error=0.004, share=1.5, cell=0.01, **more)
    chin = plate([(-0.16, 6.2), (-0.1, 5.76), (0.1, 5.76), (0.16, 6.2)], 0.7, 1.06, 0.02, 0.01)
    m.add(chin, bone, "teal", error=0.004, **more)
    # Its roof goes out ahead, as the peak of a cap.
    roof = facets([((0, -1, 0), (0, 6.52, 0)), ((0, -1, -0.12), (0, 6.52, 0.9)), ((0, 0.92, 0.42), (0, 6.86, 0.72)), ((0, 1, 0), (0, 6.95, 0)), ((0, 0.8, -0.6), (0, 6.86, -0.05)), ((0, 0.12, 1), (0, 6.58, 1.16)), ((0, 0, -1), (0, 6.6, -0.26))]
                  + sided(((1, 0.7, 0), (0.42, 6.82, 0)), ((1, 0, 0), (0.56, 6.6, 0)), ((0.9, 0, 1), (0.52, 6.6, 0.72)), ((0.8, 0, -1), (0.5, 6.6, 0.0))), 0.02, [-0.8, 6.3, -0.5], [0.8, 7.1, 1.4])
    m.add(roof, bone, "ivory", relief=seam(seam(roof, box(0.62, 24, 24, at=(0, 6, 0))), box(24, 24, 0.9, at=(0, 6, 0.95))), error=0.004, share=1.5, cell=0.01, **more)
    # The bars of the glass, and an eye on each side of the one in the middle.
    for turn in (0, 45, 90, 135, 180):
        t = np.radians(turn)
        x, z = np.sin(t) * 0.405, 0.44 + np.cos(t) * 0.465
        bar = box(0.055, 0.42, 0.055, 0.008).turn("y", turn).move(x, 6.36, z)
        (m.twins if 0 < turn < 180 else m.add)(bar, bone, "gold", error=0.004, cell=0.01, **more)
    m.twins(skin(glass, box(0.24, 0.085, 0.8, 0.0, at=(0.185, 6.385, 0.9)), 0.012, 0.03), bone, "neon", glow=3.2, order=EYES, error=0.003, cell=0.008, **more)
    m.add(skin(glass, box(4, 0.026, 4, at=(0, 6.235, 0.4)), 0.006, 0.03), bone, "neon", glow=1.7, order=LINES, error=0.003, cell=0.008, **more)
    keel = plate([(6.7, 1.0), (6.86, 0.98), (7.12, 0.62), (7.24, 0.1), (7.2, -0.42), (6.98, -0.44), (6.7, -0.24)], -0.05, 0.05, 0.014, 0.015, "x")
    m.add(keel, bone, "teal", relief=seam(keel, box(1, 24, 0.02, at=(0, 6, 0.2))), error=0.004, **more)
    edge = plate([(6.8, 1.04), (6.88, 1.04), (7.16, 0.65), (7.285, 0.11), (7.245, -0.45), (7.18, -0.42), (7.215, 0.1), (7.1, 0.6)], -0.072, 0.072, 0.012, 0.0, "x")
    m.add(edge, bone, "gold", error=0.004, **more)
    nape = facets([((0, 1, 0), (0, 6.6, 0)), ((0, -1, -0.3), (0, 5.8, -0.2)), ((0, 0.2, -1), (0, 6.1, -0.32)), ((0, 0, 1), (0, 6, 0.1)), ((1, 0, 0), (0.3, 6, 0)), ((-1, 0, 0), (-0.3, 6, 0))], 0.02, [-0.5, 5.6, -0.7], [0.5, 6.8, 0.2])
    m.add(nape, bone, "gun", relief=sink(nape, bars("y", 0.09, 0.04, nape.cut(box(24, 24, 0.2)).grow(0.02)), 0.018), **more)
    for part in m.parts[first:]:
        grown_by = _Grown(part.relief, part.solid)
        part.points = NECK + (part.points - NECK) * HEAD
        part.relief, part.solid = grown_by.relief, grown_by.solid


class _Grown:
    """What a part is baked from, as large as the part has become."""
    def __init__(self, relief, solid):
        self.relief, self.solid = (s and Solid(lambda p, s=s: s(NECK + (p - NECK) / HEAD) * HEAD, NECK + (s.low - NECK) * HEAD, NECK + (s.high - NECK) * HEAD) for s in (relief, solid))


def _cannons(m):
    x, y = AXIS
    bone, more = "cannon_*", {"piece": "cannon_*"}
    body = plate([(y - 0.33, -1.25), (y - 0.38, -0.6), (y - 0.38, 0.35), (y - 0.3, 0.55), (y + 0.3, 0.55), (y + 0.38, 0.3), (y + 0.38, -0.9), (y + 0.2, -1.25)], x - 0.33, x + 0.33, 0.03, 0.04, "x")
    m.pair(body, bone, "iron", relief=sink(body, bars("z", 0.1, 0.045, box(24, 0.3, 0.7, at=(x, y - 0.05, -0.85))), 0.02), **more)
    # Its chamber, that gets hot: rings, and light between them. See Guardian.VENT_PLACE.
    m.pair(drum(0.3, 0.4, 1.4, 0.0, "z").move(x, y), bone, "neon", glow=1.6, order=VENTS, error=0.006, cell=0.02, **more)
    for k in range(5):
        z = 0.56 + 0.155 * k
        m.pair(lathe([(0.27, z - 0.04), (0.42, z - 0.04), (0.44, z - 0.02), (0.44, z + 0.02), (0.42, z + 0.04), (0.27, z + 0.04)], "z", 0.006).move(x, y), bone, "steel" if k % 2 else "gun", error=0.004, share=0.7, **more)
    barrel = lathe([(0.2, 1.2), (0.36, 1.2), (0.4, 1.26), (0.4, 1.4), (0.33, 1.46), (0.33, 1.68), (0.38, 1.71), (0.38, 1.83), (0.3, 1.86), (0.24, 1.84), (0.22, 1.5)], "z", 0.008).move(x, y)
    m.pair(barrel, bone, "gun", error=0.004, **more)
    m.pair(lathe([(0.385, 1.29), (0.43, 1.29), (0.43, 1.37), (0.385, 1.37)], "z", 0.006).move(x, y), bone, "gold", error=0.004, **more)
    m.pair(drum(0.225, 1.45, 1.5, 0.0, "z").move(x, y), bone, "neon", glow=1.8, order=LINES, error=0.004, **more)
    # On its side, how far the warning has got.
    for k in range(6):
        slit = box(0.05, 0.13, 0.06, 0.008, at=(x - 0.335, y + 0.245, -0.9 + 0.2 * k))
        m.pair(slit, bone, "neon", glow=LINE, order=(k + 0.5) / 6.4, cell=0.01, copies=[(0.67, 0, 0)], **more)
    # The cover of the chamber: it opens from its back.
    hatch = plate([(y + 0.4, -0.86), (y + 0.5, -0.8), (y + 0.54, 0.4), (y + 0.5, 1.12), (y + 0.42, 1.2), (y + 0.42, 0.5), (y + 0.4, 0.4)], x - 0.36, x + 0.36, 0.02, 0.01, "x")
    m.pair(hatch, "hatch_*", "ivory", piece="cannon_*", relief=rivets(seam(hatch, box(0.56, 24, 1.75, at=(x, y, 0.15))), [(x + s * 0.3, y + 0.55, z) for s in (1, -1) for z in (-0.7, 0.05, 0.95)], 0.02), share=1.2)
    m.pair(box(0.1, 0.05, 1.3, 0.012, at=(x, y + 0.55, 0.1)), "hatch_*", "teal", piece="cannon_*")


def _plates(m):
    """What it loses first: the leaves of a gate on each shoulder, one over the other."""
    bone, more = "plate_*", {"piece": "plate_*"}
    leaves = (((2.72, 6.62), (4.55, 6.12), (5.3, 5.05), (5.15, 4.72), (4.86, 4.98), (4.25, 5.78), (2.72, 6.22)),
              ((2.9, 6.2), (4.25, 5.76), (4.82, 4.75), (4.66, 4.3), (4.4, 4.55), (3.9, 5.42), (2.9, 5.85)))
    for k, points in enumerate(leaves):
        deep = 1.42 - 0.2 * k
        shell = plate(points[::-1], 0.1 - deep, 0.1 + deep, 0.05, 0.05)
        # It narrows to the back and to the front, as a roof.
        shell = shell & facets([((0, 0.35, 1), (0, 6.4, 0.1 + deep * 0.72)), ((0, 0.35, -1), (0, 6.4, 0.1 - deep * 0.72)), ((0.5, 0, 1), (4.6, 0, 0.1 + deep * 0.86)), ((0.5, 0, -1), (4.6, 0, 0.1 - deep * 0.86))], 0.03, [2.5, 4, -1.6], [5.6, 6.8, 1.8])
        fine = shell
        for z in (-0.52, 0.72):
            fine = seam(fine, box(24, 24, 0.02, at=(0, 0, z)), 0.026, 0.014)
        if k == 0:
            fine = seam(fine, plate([(3.0, 7), (3.0, 4), (4.9, 4), (4.9, 7)][::-1], -3, 3), 0.026, 0.014)
        dots = [(x, 7.0 - 0.4 * (x - 2.72) - 0.55 * k, z) for x in (3.15, 3.75, 4.3) for z in (-0.62, 0.82)]
        m.pair(shell, bone, "ivory", relief=rivets(fine, np.array(dots) - [0, 0.45, 0], 0.03) if k == 0 else fine, cell=0.014, share=1.3, **more)
        # Its lower edge.
        a, b = np.array(points[2]), np.array(points[3])
        up = (np.array(points[1]) - a) / np.linalg.norm(np.array(points[1]) - a) * 0.13
        a = a + (b - a) * 0.68
        rim = shell.grow(0.022) & plate([a - up, b - up, b - up + (b - a), b + up + (b - a), b + up, a + up][::-1], -2, 3)
        m.pair(rim, bone, "gold", error=0.006, **more)
        # A line of light in each groove.
    roof = plate(leaves[0][::-1], -2, 2, 0.05, 0.05)
    m.pair(skin(roof, box(1.75, 3, 0.035, at=(3.95, 6, 0.1)), 0.004, 0.02), bone, "neon", glow=LINE, order=LINES, error=0.003, **more)
    frame = plate([(2.62, 5.75), (2.62, 6.35), (2.95, 6.3), (4.1, 5.5), (4.4, 4.7), (4.2, 4.6), (3.7, 5.2)][::-1], -0.5, 0.7, 0.02, 0.03)
    m.pair(frame, bone, "iron", **more)
    for z in (-0.35, 0.55):
        m.rod([(2.62, 5.62, z), (3.35, 5.35, z)], 0.1, bone, "gun", sides=10, **more)
        m.rod([(3.3, 5.37, z), (4.05, 5.1, z)], 0.06, bone, "steel", **more)


def _packs(m):
    """On its back: what feeds it, and half of the ring that it was made to hold."""
    bone, more = "pack_*", {"piece": "pack_*"}
    for x, z, high in ((0.62, -2.05, 6.05), (1.42, -1.95, 5.8)):
        low = high - 2.1
        tank = lathe([(0, low), (0.2, low), (0.34, low + 0.1), (0.34, high - 0.22), (0.26, high - 0.08), (0, high)], "y", 0.02).move(x, 0, z)
        m.pair(tank, bone, "teal", relief=seam(tank, box(24, 1.1, 24, at=(0, (low + high) / 2.0, 0))), **more)
        for y in (low + 0.4, high - 0.5):
            m.pair(lathe([(0.32, y - 0.06), (0.385, y - 0.06), (0.385, y + 0.06), (0.32, y + 0.06)], "y", 0.01).move(x, 0, z), bone, "gold", error=0.005, **more)
        slit = lathe([(0.3, low + 0.62), (0.352, low + 0.62), (0.352, high - 0.72), (0.3, high - 0.72)], "y").move(x, 0, z) & box(0.05, 24, 1, at=(x, 0, z - 0.4))
        m.pair(slit, bone, "neon", glow=LINE, order=LINES, error=0.003, **more)
    cradle = box(1.6, 0.3, 0.5, 0.03, at=(1.0, 4.75, -1.85))
    m.pair(cradle, bone, "iron", **more)
    # The half of the ring, with the clamps that closed on the cage.
    middle, r = (0.0, 4.75, -1.9), 2.95
    low, high = 6.0, 104.0

    def wedge(a, b):
        return sector(middle, 90.0 - b, 90.0 - a, "z")
    band = lathe([(r - 0.17, -0.13), (r + 0.1, -0.13), (r + 0.17, -0.06), (r + 0.17, 0.06), (r + 0.1, 0.13), (r - 0.17, 0.13)], "z", 0.02).move(*middle) & wedge(low, high)
    fine = band
    for a in np.linspace(low, high, 8)[1:-1]:
        fine = seam(fine, wedge(a, 400.0 - 1e-6 + a - 220.0), 0.026, 0.014)
    m.pair(band, bone, "ivory", relief=fine, cell=0.014, **more)
    m.pair(lathe([(r - 0.26, -0.08), (r - 0.15, -0.1), (r - 0.15, 0.1), (r - 0.26, 0.08)], "z", 0.01).move(*middle) & wedge(low, high), bone, "gun", error=0.006, **more)
    m.pair(lathe([(r - 0.02, 0.09), (r + 0.03, 0.09), (r + 0.03, 0.142), (r - 0.02, 0.142)], "z").move(*middle) & wedge(low + 4, high - 4), bone, "neon", glow=LINE, order=LINES, error=0.003, cell=0.012, **more)
    m.pair(lathe([(r - 0.02, -0.142), (r + 0.03, -0.142), (r + 0.03, -0.09), (r - 0.02, -0.09)], "z").move(*middle) & wedge(low + 4, high - 4), bone, "neon", glow=LINE, order=LINES, error=0.003, cell=0.012, **more)
    for a in (22.0, 52.0, 82.0):
        clamp = plate([(-0.24, r + 0.26), (-0.17, r - 0.3), (-0.07, r - 0.52), (0.07, r - 0.52), (0.17, r - 0.3), (0.24, r + 0.26)][::-1], -0.19, 0.19, 0.03, 0.02).turn("z", -a).move(*middle)
        m.pair(clamp, bone, "gold" if a == 52.0 else "teal", relief=seam(clamp, ring(r - 0.05, 0.12, 0.2, "z").move(*middle)), **more)
    for a in (40.0, 78.0):
        t = np.radians(a)
        m.rod([(1.0, 5.05, -1.9), (np.sin(t) * (r - 0.15), middle[1] + np.cos(t) * (r - 0.15), -1.9)], 0.085, bone, "iron", sides=10, **more)


def _arms(m):
    bone, more = "arm_*", {"piece": "arm_*"}
    x, y, z = SHOULDER
    hub(m, bone, "arm_*", SHOULDER, 0.62, 2.35, 3.75)
    ball = lathe([(0, 2.4), (0.6, 2.4), (0.78, 2.6), (0.78, 3.35), (0.6, 3.55), (0, 3.55)], "x", 0.03).move(0, y, z)
    m.pair(ball, bone, "iron", relief=sink(ball, bars("x", 0.17, 0.05, ball.grow(-0.0).cut(box(24, 24, 1.0, at=(3, y + 0.8, z))).grow(0.03)), 0.02), **more)
    m.pair(slab(ball, box(0.62, 1.4, 2.0, at=(2.98, y + 0.55, z)), 0.07), bone, "teal", **more)
    elbow, wrist = np.array([3.15, 2.75, -0.3]), np.array([3.15, 0.95, 0.75])
    upper = plate([(3.95, 0.5), (3.75, -0.35), (2.95, -0.85), (2.5, -0.6), (2.6, 0.05), (3.3, 0.6)], 2.72, 3.5, 0.03, 0.05, "x")
    m.pair(upper, bone, "gun", relief=seam(upper, plate([(3.7, 0.3), (3.6, -0.2), (2.95, -0.6), (2.75, -0.45), (3.3, 0.35)], 0, 9, axis="x")), **more)
    m.pair(lathe([(0, 2.55), (0.36, 2.55), (0.42, 2.62), (0.42, 3.66), (0.36, 3.73), (0.2, 3.73), (0.2, 3.7), (0, 3.7)], "x", 0.012).move(0, elbow[1], elbow[2]), bone, "gold", **more)
    # The forearm: a pillar, with its plates standing off it.
    core = plate([(3.05, -0.35), (2.6, -0.72), (1.2, 0.18), (0.85, 0.55), (0.95, 1.15), (1.35, 1.12), (2.75, 0.28)], 2.68, 3.62, 0.03, 0.06, "x")
    m.pair(core, bone, "iron", relief=seam(core, box(24, 0.03, 24, at=(0, 1.9, 0))), **more)
    shell = facets([((0, 0.86, 0.5), (0, 3.3, 0.45)), ((0, -0.86, 0.35), (0, 0.98, 1.2)), ((0, 0.42, 1), (0, 2.0, 1.14)), ((0, -0.5, -0.86), (0, 1.9, -0.6)), ((1, 0.06, 0), (3.95, 2.0, 0)), ((-1, 0, 0), (2.45, 2.0, 0)), ((1, 0, 0.9), (3.78, 2.2, 0.95)), ((-1, 0, 0.9), (2.62, 2.2, 0.95)),
                    ((1, 0, -1.0), (3.86, 1.9, -0.45))], 0.035, [2.3, 0.7, -1.1], [4.1, 3.7, 1.8])
    for low, high, paint in ((2.52, 3.5, "ivory"), (1.72, 2.45, "ivory"), (0.95, 1.65, "teal")):
        cutter = box(4, high - low, 6, at=(3.2, (low + high) / 2.0, 0)).turn("x", 24, (3.2, 2.0, 0.3))
        part = shell & cutter & box(24, 24, 3.4, at=(0, 2, 1.7 - 0.28))
        inner = shell.grow(-0.09)
        dots = [(px, (low + high) / 2.0 + dy, 1.4) for px in (2.72, 3.68) for dy in (-(high - low) / 2 + 0.24, (high - low) / 2 - 0.06)]
        m.pair(part.cut(core.grow(-0.02)), bone, paint, relief=seam(part, inner & cutter.grow(-0.09)) if paint == "ivory" else seam(part, cutter.grow(-0.08)), cell=0.014, share=1.15, **more)
    # The light goes down its forearm as it warns.
    for k in range(5):
        t = k / 4.0
        spot = np.array([3.2, 3.02 - 1.72 * t, 0])
        slit = skin(shell, box(0.8 - 0.07 * k, 0.075, 6, at=(3.2, spot[1], 2.6)).turn("x", 12, (3.2, spot[1], 1.0)), 0.004, 0.02)
        m.pair(slit, bone, "neon", glow=LINE, order=(k + 0.5) / 5.4, cell=0.01, error=0.003, **more)
    for px in (2.56, 3.78):
        m.rod([(px, 3.5, -0.35), (px, 2.35, -0.62)], 0.105, bone, "gun", sides=12, **more)
        m.rod([(px, 2.45, -0.6), (px, 1.2, 0.05)], 0.06, bone, "steel", sides=10, **more)
    m.rod(curve([(2.7, 3.9, -0.55), (2.5, 3.3, -0.95), (2.65, 2.4, -0.95), (2.9, 1.7, -0.45)], 12), 0.08, bone, "rubber", ribs=(0.02, 0.06), **more)
    # The hand: a clamp of three fingers around what it was made to hold.
    cuff = lathe([(0, -0.32), (0.5, -0.32), (0.58, -0.24), (0.58, 0.1), (0.5, 0.18), (0, 0.18)], "y", 0.02).place(frame_of(elbow - wrist), wrist)
    m.pair(cuff, bone, "gun", **more)
    m.pair(lathe([(0.55, -0.12), (0.63, -0.12), (0.63, 0.02), (0.55, 0.02)], "y", 0.01).place(frame_of(elbow - wrist), wrist), bone, "gold", error=0.005, **more)
    palm = box(1.1, 0.42, 0.8, 0.06, at=(3.15, 0.66, 1.0))
    m.pair(palm, bone, "iron", **more)
    ahead = [(0.86, 1.05), (0.98, 1.55), (0.72, 2.02), (0.3, 2.28), (0.0, 2.3), (0.0, 2.12), (0.28, 1.98), (0.5, 1.72), (0.56, 1.35), (0.46, 1.05)]
    behind = [(0.8, 0.95), (0.8, 0.45), (0.5, 0.05), (0.0, -0.1), (0.0, 0.12), (0.3, 0.3), (0.46, 0.55), (0.46, 0.95)]
    for low, high, points, grip in ((2.62, 2.98, ahead, "grip_*"), (3.32, 3.68, ahead, "grip_*"), (2.9, 3.4, behind[::-1], bone)):
        finger = plate(points, low, high, 0.03, 0.03, "x")
        m.pair(finger, grip, "ivory", relief=seam(seam(finger, box(24, 0.03, 24, at=(0, 0.62, 0))), plate(grown(points, 0.8), low - 1, high + 1, axis="x")) if points is ahead else seam(finger, box(24, 0.03, 24, at=(0, 0.5, 0))), piece="arm_*")
        end = finger.grow(0.018) & box(24, 0.34, 24, at=(0, 0.14, 0))
        m.pair(end, grip, "gold", error=0.006, piece="arm_*")
    m.rod([(2.52, 0.72, 1.12), (3.78, 0.72, 1.12)], 0.17, bone, "steel", sides=14, **more)


def _legs(m):
    bone, more = "leg_*", {"piece": "leg_*"}
    x, y, z = PIVOTS["leg"]
    hub(m, bone, "leg_*", (x, y, z), 0.46, 1.4, 2.25)
    thigh = plate([(2.35, -1.72), (2.4, -2.2), (1.9, -2.6), (1.0, -2.72), (0.95, -2.12), (1.6, -1.62)], 1.42, 2.1, 0.03, 0.06, "x")
    m.pair(thigh, bone, "iron", **more)
    shell = plate([(1.72, -1.9), (1.75, -2.72), (1.3, -2.92), (0.42, -2.9), (0.36, -1.95), (0.9, -1.78)], 1.3, 2.24, 0.04, 0.08, "x")
    m.pair(shell, bone, "ivory", relief=seam(seam(shell, box(24, 0.03, 24, at=(0, 1.05, 0)), 0.026, 0.014), plate([(1.6, -2.05), (1.6, -2.6), (0.55, -2.75), (0.5, -2.1), (0.95, -1.95)], 0, 9, axis="x")), share=1.1, **more)
    m.pair(box(0.035, 0.62, 0.05, at=(2.235, 0.88, -2.36)), bone, "neon", glow=LINE, order=LINES, cell=0.01, **more)
    foot = facets([((0, 1, 0), (0, 0.42, 0)), ((0, -1, 0), (0, 0, 0)), ((0, 0.7, 1), (0, 0.18, -1.45)), ((0, 0.7, -1), (0, 0.18, -3.4)), ((1, 0.6, 0), (2.5, 0.15, 0)), ((-1, 0.6, 0), (1.02, 0.15, 0)), ((1, 0, 1), (2.25, 0, -1.6)), ((-1, 0, 1), (1.27, 0, -1.6)), ((1, 0, -1), (2.25, 0, -3.2)), ((-1, 0, -1), (1.27, 0, -3.2))],
                  0.03, [0.8, -0.05, -3.6], [2.7, 0.6, -1.2])
    m.pair(foot, bone, "gun", relief=seam(foot, box(24, 0.24, 24, at=(0, 0, 0))), **more)
    panel(m, "pair", foot, box(0.8, 0.7, 0.8, at=(1.76, 0.3, -1.55)), 0.05, bone, "teal", "leg_*")
    panel(m, "pair", foot, box(0.8, 0.7, 0.6, at=(1.76, 0.3, -3.25)), 0.05, bone, "teal", "leg_*")
    m.pair(lathe([(0.3, 0.36), (0.52, 0.36), (0.52, 0.48), (0.3, 0.52)], "y", 0.012).move(1.77, 0, -2.4), bone, "gold", **more)
    # What pushes the hips up: it slides, as they go up and the feet do not.
    for px in (1.28, 2.26):
        m.rod([(px, 0.5, -1.72), (px, 1.35, -1.62)], 0.11, bone, "gun", sides=12, **more)
        m.rod([(px, 0.9, -1.665), (px, 2.05, -1.55)], 0.062, "hips", "steel", sides=10, piece="body")


PARTS = [_hips, _chest, _heart, _petals, _head, _cannons, _plates, _packs, _arms, _legs]


def build(coarse=1.0):
    m = SkinnedMachine(coarse * 1.4, 0.007, coats=COATS)
    for part in PARTS:
        part(m)
    for part in m.parts:
        # Its bones are of the game, and not of the robot of the demo.
        part.bone = part.bone.lower()
        part.twin = part.twin and (part.twin[0].lower(), part.twin[1] if part.twin[1] in TORN else "")
        part.piece = part.piece if part.piece in TORN else ""
        part.limb = WEAPONS.get(part.bone.split("_")[0], 0)
        part.error *= FINER
    return m
