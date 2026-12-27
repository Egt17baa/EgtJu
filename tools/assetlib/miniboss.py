"""The Demoledor, the large robot that comes every fifth wave: a demolition machine with two rams for fists, that close
as the two halves of a gate, a furnace behind three plates and a gun of seven mouths. It looks to +z, its left is +x
and the floor is y = 0, as in the robot of the Godot TPS demo, whose skeleton moves it. The game draws it at 1.9 times
this size. See Miniboss and miniboss.gdshader."""
import numpy as np

from .heavy import (around, bars, box, chevrons, circle, frame_of, grown, hub, lit, panel, piston, plate, rotation, sector, sided, slab, step)
from .skins import Coat, SkinnedMachine, along, curve, rivets, seam, sink
from .solid import Solid, ball, drum, facets, lathe, ring, skin

SIZE, CENTER, HEIGHT, NEON = 1.9, 1.15, 4.6, (0.16, 0.42, 1.0)
#: The orders of its lights. Those of a scale go from 0 to 1: how far the warning has got.
SCALE, LINES, EYES, HEAT = 0.0, 1.5, 2.5, 3.5
LINE = 2.4
FINER = 0.6
#: What moves by itself, or goes: see miniboss.gdshader.
DOORS, JAW, HAMMER, FLAPS, FAN = 1, 2, 3, 4, 5
SHOULDER = (1.26, 1.03, 0.0)
HAND = (1.26, 0.19, 0.67)
KNEE = (0.67, 0.78, -0.83)
#: Along each arm: where its cylinder ends and where its bar begins, as in RamArms, and the way of the bone of the bar.
MOUTH, BAR_START, BAR_WAY = 0.62, 0.28, (0.0, -0.545, 0.304)
#: The middle of what burns inside: see Miniboss.CORE_AT.
FIRE = (0.0, 1.2, 0.86)
COATS = {
    "cobalt": Coat((0.07, 0.23, 0.72), 0.05, 0.42, 0.5, share=1.0),
    "bone": Coat((0.9, 0.9, 0.87), 0.0, 0.46, 0.5, share=1.0),
    "black": Coat((0.05, 0.055, 0.065), 0.0, 0.5, 0.4),
    "iron": Coat((0.17, 0.185, 0.215), 0.6, 0.46, 0.35),
    "gun": Coat((0.34, 0.355, 0.39), 0.9, 0.38, 0.2, 0.25),
    "bright": Coat((0.62, 0.635, 0.665), 0.93, 0.3, 0.0, 0.3, share=0.8),
    "steel": Coat((0.72, 0.73, 0.75), 0.95, 0.2, 0.0, 0.2),
    "brass": Coat((0.66, 0.4, 0.2), 0.9, 0.32, 0.0, 0.2),
    "burnt": Coat((0.34, 0.25, 0.27), 0.85, 0.42, 0.0, 0.2),
    "rubber": Coat((0.045, 0.047, 0.055), 0.0, 0.76),
    "neon": Coat((0.03, 0.03, 0.03), 0.0, 0.4),
}


def _hull(m):
    bone, more = "Body", {"piece": "body"}
    trunk = facets([((0, 1, 0), (0, 1.62, 0)), ((0, -1, 0.12), (0, 0.46, 0)), ((0, 0.5, 1), (0, 1.55, 0.74)), ((0, -0.5, 1), (0, 0.85, 0.82)), ((0, 0, 1), (0, 1, 0.8)),
                    ((0, 0.12, -1), (0, 1.1, -0.98))]
                   + sided(((1, 0.1, 0), (0.94, 1.1, 0)), ((1, -0.8, 0), (0.9, 0.8, 0)), ((1, 1, 0), (0.86, 1.6, 0)), ((1, 0, 0.8), (0.84, 1, 0.72)), ((1, 0, -0.9), (0.84, 1, -0.86))),
                   0.02, [-1.1, 0.3, -1.2], [1.1, 1.75, 1.0])
    mouth = drum(0.35, 0.45, 1.3, axis="z").move(y=FIRE[1])
    lines = seam(seam(trunk, box(3, 0.3, 3, at=(0, 1.0, 0))), box(3, 3, 0.5, at=(0, 1, -0.1)))
    m.add(trunk.cut(mouth), bone, "iron", error=0.006, relief=lines, cell=0.01, **more)
    # The furnace: a throat of ribs, its collar and the ring of heat around what burns.
    throat = lathe([(0.3, 0.52), (0.36, 0.52), (0.36, 0.86), (0.33, 0.86), (0.29, 0.6)], "z").move(y=FIRE[1])
    ribs = Solid(lambda p: throat(p) + 0.02 * step(0.2, 0.8, np.cos(np.arctan2(p[:, 1] - FIRE[1], p[:, 0]) * 18.0)), throat.low, throat.high)
    m.add(throat, bone, "burnt", relief=ribs, **more)
    m.add(drum(0.34, 0.5, 0.56, 0.01, "z").move(y=FIRE[1]), bone, "burnt", error=0.01, **more)
    collar = lathe([(0.33, 0.7), (0.475, 0.7), (0.475, 0.86), (0.445, 0.9), (0.36, 0.9), (0.33, 0.87)], "z", 0.008).move(y=FIRE[1])
    notches = Solid(lambda p: np.maximum(np.abs(((np.arctan2(p[:, 1] - FIRE[1], p[:, 0]) / np.pi * 6.0) % 1.0) - 0.5) - 0.06, collar(p) - 0.01), collar.low, collar.high)
    m.add(collar, bone, "bright", relief=sink(collar, notches, 0.012), error=0.003, **more)
    m.bolts(collar, circle(0.405, 12, "z", (0, FIRE[1], 1.2), np.pi / 12), (0, 0, -1), 0.026, bone, alone=True, **more)
    m.add(ring(0.335, 0.017, 0.875, "z").move(y=FIRE[1]), bone, "neon", glow=2.0, order=HEAT, error=0.003, cell=0.006, **more)
    # What gets hot around it: slits that glow, and the ribs between them, that the plates hide.
    for turn in (72, 101, 130, 159):
        spoke = box(0.034, 0.17, 1, at=(0, 0.6, 1.0)).turn("z", -turn).move(y=FIRE[1])
        m.twins(skin(trunk, spoke, 0.003, 0.02), bone, "neon", glow=1.7, order=HEAT, error=0.003, cell=0.006, **more)
    for turn in (57, 87, 116, 145, 180):
        rib = slab(trunk, box(0.1, 0.24, 1, 0.014, at=(0, 0.61, 1.0)).turn("z", -turn).move(y=FIRE[1]), 0.045)
        (m.twins if turn < 180 else m.add)(rib, bone, "gun", error=0.005, **more)
    # On its sides, over the shoulders: armour in steps.
    for k, (low, high) in enumerate(((-0.86, -0.42), (-0.38, 0.06), (0.10, 0.5))):
        region = plate([(1.0, low), (1.0, high), (1.42, high), (1.42, low)], 0.5, 1.4, corner=0.02, axis="x")
        panel(m, "twins", trunk, region, 0.05, bone, "cobalt", "body", [(1.0, y, z) for y in (1.05, 1.37) for z in (low + 0.05, high - 0.05)])
    for low, high in ((-0.8, -0.3), (-0.26, 0.24), (0.28, 0.62)):
        region = box(0.62, 0.6, high - low, at=(0.52, 1.7, (low + high) / 2.0))
        panel(m, "twins", trunk, region, 0.035, bone, "gun", "body", [(x, 1.65, z) for x in (0.27, 0.77) for z in (low + 0.045, high - 0.045)])
    # The belly: ribs, and what feeds it.
    belly = facets([((0, 1, 0), (0, 0.7, 0)), ((0, -1, 0), (0, 0.3, 0)), ((0, 0, 1), (0, 0, 0.62)), ((0, 0, -1), (0, 0, -0.5))] + sided(((1, -0.6, 0), (0.52, 0.45, 0))), 0.03, [-0.8, 0.2, -0.6], [0.8, 0.8, 0.7])
    m.add(belly, bone, "gun", relief=sink(belly, bars("z", 0.09, 0.045, belly.grow(-0.02).cut(box(3, 0.02, 3, at=(0, 0.5, 0))).grow(0.05)), 0.016), error=0.006, **more)
    m.rod(curve([(0.36, 0.62, 0.72), (0.5, 0.46, 0.7), (0.62, 0.4, 0.45), (0.6, 0.5, 0.1), (0.66, 0.62, -0.2)], 11), 0.055, bone, "rubber", ribs=(0.013, 0.04), **more)
    m.rod(curve([(0.24, 0.6, 0.74), (0.34, 0.38, 0.72), (0.42, 0.32, 0.4), (0.38, 0.42, -0.1)], 9), 0.036, bone, "brass", **more)
    m.rod([(0.36, 0.64, 0.7), (0.41, 0.55, 0.71)], 0.072, bone, "steel", sides=10, **more)
    # What its arms turn in.
    hub(m, bone, "body", (0, *SHOULDER[1:]), 0.3, 0.7, 1.0, add="twins")


def _face(m):
    """Two heavy brows, one on each side of the gun, with an eye under each."""
    bone, more = "Body", {"piece": "body"}
    brow = facets([((0, 1, 0.25), (0, 1.79, 0.7)), ((0, -1, 0.2), (0, 1.53, 0.8)), ((0, 0.75, 1), (0, 1.72, 0.92)), ((0, -0.8, 1), (0, 1.6, 0.94)), ((0, 0, -1), (0, 0, 0.4)),
                   ((-1, 0.4, 0), (0.24, 1.6, 0)), ((1, 0.1, 0.35), (0.86, 1.6, 0.7)), ((0.35, 1, 0), (0.6, 1.79, 0))], 0.018, [0.1, 1.4, 0.3], [1.0, 1.95, 1.1])
    slit = plate([(0.31, 1.605), (0.78, 1.665), (0.78, 1.72), (0.31, 1.66)], 0.6, 1.3, corner=0.006)
    m.twins(brow.cut(slit, 0.005), bone, "iron", error=0.003, share=1.2, **more)
    m.twins(skin(brow.grow(-0.028), slit.grow(0.006), 0.0, 0.03), bone, "neon", glow=2.8, order=EYES, error=0.002, cell=0.006, **more)
    top = plate([(0.27, 1.69), (0.82, 1.755), (0.9, 1.75), (0.9, 2.0), (0.27, 2.0)], 0.42, 1.3, corner=0.006)
    panel(m, "twins", brow, top, 0.04, bone, "bone", "body", [(0.32, 1.76, 0.9), (0.78, 1.78, 0.84), (0.34, 1.8, 0.5), (0.74, 1.78, 0.5)], share=1.3)
    # Lamps of work, over each brow.
    for x in (0.5, 0.7):
        lamp = lathe([(0, 0.52), (0.066, 0.52), (0.078, 0.6), (0.078, 0.74), (0.062, 0.74), (0.058, 0.715), (0, 0.715)], "z", 0.004).move(x, 1.9)
        m.twins(lamp, bone, "gun", cell=0.006, **more)
        m.twins(drum(0.057, 0.7, 0.722, 0.004, "z").move(x, 1.9), bone, "neon", glow=1.6, order=LINES, cell=0.006, **more)
    m.rod([(0.42, 1.79, 0.6), (0.42, 1.9, 0.6), (0.78, 1.9, 0.6), (0.78, 1.78, 0.6)], 0.018, bone, "gun", sides=6, **more)


def _doors(m):
    """The three plates over the furnace, that a hard hit tears off."""
    def bent(solid):
        return solid.bend(lambda p: np.column_stack([p[:, :2], p[:, 2] + 0.3 * np.abs(p[:, 0]) + 0.1 * np.abs(p[:, 1] - 1.2)]), 0.35)

    def spots(points, z):
        p = np.asarray(points, float)
        return np.column_stack([p, z - 0.3 * np.abs(p[:, 0]) - 0.1 * np.abs(p[:, 1] - 1.2)])
    door = [(0.016, 1.235), (0.62, 0.79), (0.8, 0.94), (0.86, 1.12), (0.86, 1.34), (0.7, 1.52), (0.34, 1.52), (0.24, 1.44), (0.016, 1.44)]
    jaw = [(0.0, 1.195), (0.6, 0.752), (0.64, 0.6), (0.5, 0.42), (0.24, 0.36), (-0.24, 0.36), (-0.5, 0.42), (-0.64, 0.6), (-0.6, 0.752)]
    for outline, limb, add, piece in ((door, DOORS, m.twins, "plate_*"), (jaw, JAW, m.add, "plate_low")):
        more = {"piece": piece, "limb": limb}
        inner, field = plate(grown(outline, 0.86), 0.9, 1.5, corner=0.02), plate(outline, 0.9, 1.5, corner=0.02)
        back = plate(outline, 1.075, 1.12, 0.012, 0.02)
        add(bent(back), "Body", "gun", relief=bent(rivets(back, np.column_stack([along(grown(outline, 0.93), 0.13), np.full(len(along(grown(outline, 0.93), 0.13)), 1.12)]), 0.013)), **more)
        front = plate(grown(outline, 0.86), 1.1, 1.165, 0.018, 0.02)
        stripes = chevrons(Solid(lambda p, f=field: np.maximum(f(p) + 0.055, p[:, 1] - (0.98 if limb == DOORS else 0.62)), front.low, front.high), 0.17, tilt=1.0)
        fine = seam(front, inner.grow(-0.05), 0.014)
        add(bent(front), "Body", "bone", relief=bent(fine), marks=[(bent(stripes), COATS["black"])], share=1.4, **more)
    # On each door, the bar that locks it and its hinges; on the jaw, two hooks.
    bar = box(0.13, 0.42, 0.07, 0.016, at=(0.58, 1.24, 1.17)).turn("z", -24, (0.58, 1.24, 1.17))
    m.twins(bent(bar), "Body", "cobalt", piece="plate_*", limb=DOORS, relief=bent(seam(bar, box(0.07, 0.34, 1, at=(0.58, 1.24, 1.17)).turn("z", -24, (0.58, 1.24, 1.17)))))
    m.bolts(bent(bar), [(0.52, 1.1, 1.4), (0.645, 1.385, 1.4)], (0, 0, -1), 0.03, "Body", piece="plate_*", limb=DOORS)
    for y in (1.06, 1.36):
        m.rod([(0.87, y - 0.07, 0.86), (0.87, y + 0.07, 0.86)], 0.052, "Body", "steel", sides=10, piece="plate_*", limb=DOORS)
    hook = box(0.1, 0.2, 0.09, 0.016, at=(0.3, 0.52, 1.17))
    m.twins(bent(hook), "Body", "cobalt", piece="plate_low", limb=JAW)
    m.bolts(bent(hook), spots([(0.3, 0.52)], 1.4), (0, 0, -1), 0.03, "Body", piece="plate_low", limb=JAW)


def _engine(m):
    """On its back: the motor, with its flaps, its chimneys and what cools it."""
    bone, more = "Body", {"piece": "body"}
    block = facets([((0, 1, 0), (0, 2.02, 0)), ((0, -1, 0), (0, 1.5, 0)), ((0, 0.5, 1), (0, 1.95, -0.62)), ((0, 0.25, -1), (0, 1.8, -1.2))]
                   + sided(((1, 0.2, 0), (0.66, 1.8, 0)), ((1, 1, 0), (0.6, 2.0, 0)), ((1, 0, -1), (0.6, 1.8, -1.16))), 0.025, [-0.85, 1.4, -1.35], [0.85, 2.15, -0.4])
    grille = plate([(1.62, -1.02), (1.62, -0.7), (1.86, -0.74), (1.86, -1.0)], 0.4, 1.0, corner=0.02, axis="x")
    m.add(block, bone, "iron", relief=sink(block, bars("y", 0.055, 0.03, grille.both()), 0.018, 0.004), error=0.006, **more)
    panel(m, "twins", block, box(0.6, 0.44, 0.8, at=(0.62, 1.95, -0.86)).cut(box(0.8, 0.2, 0.44, at=(0.6, 1.75, -0.86)), 0.01), 0.04, bone, "cobalt", "body",
          [(0.63, 1.93, -0.66), (0.63, 1.93, -1.06), (0.4, 2.02, -0.62), (0.4, 2.02, -1.1)])
    # The fan, behind its bars.
    at = (0, 1.76, -1.2)
    shroud = lathe([(0.24, -0.06), (0.33, -0.06), (0.33, 0.09), (0.3, 0.115), (0.26, 0.115), (0.24, 0.07)], "z", 0.008).turn("y", 180).turn("x", 8).move(*at)
    m.add(shroud, bone, "gun", **more)
    for blade in around(box(0.075, 0.24, 0.016, 0.004, at=(0, 0.14, 0)).turn("y", 34, (0, 0.14, 0)), 7, (0, 0, 0)):
        m.add(blade.turn("x", 8).move(*at), bone, "steel", error=0.004, cell=0.01, share=0.5, limb=FAN, **more)
    m.add(drum(0.07, -0.13, 0.02, 0.015, "z").move(*at), bone, "cobalt", **more)
    m.add((ring(0.17, 0.011, 0, "z") | box(0.5, 0.02, 0.02) | box(0.02, 0.5, 0.02)).turn("x", 8).move(at[0], at[1], at[2] - 0.115), bone, "steel", cell=0.006, error=0.003, **more)
    # The flaps over the hot air: they open as it gets ready to attack, and while it rests.
    m.add(skin(block, box(0.42, 0.4, 0.46, at=(0, 2.02, -0.87)), 0.006, 0.02), bone, "neon", glow=1.8, order=HEAT, error=0.003, **more)
    for z in (-0.72, -0.87, -1.02):
        flap = box(0.47, 0.03, 0.142, 0.008, at=(0, 2.045, z))
        m.add(flap, bone, "bone", limb=FLAPS, relief=seam(flap, box(0.36, 1, 0.08, at=(0, 2, z))), **more)
    # Four chimneys, leaning back.
    for x, z, high in ((0.44, -1.02, 2.62), (0.64, -0.86, 2.48)):
        pipe = lathe([(0, 1.86), (0.074, 1.86), (0.074, 2.3), (0.088, 2.32), (0.088, high - 0.03), (0.066, high), (0.058, high - 0.02), (0.058, 2.4), (0, 2.4)], "y", 0.005)
        pipe = pipe.turn("x", -14, (0, 1.9, 0)).turn("z", -5, (0, 1.9, 0)).move(x, 0, z)
        m.twins(pipe, bone, "bright", error=0.003, marks=[(box(4, 0.3, 4, at=(0, high - 0.06, -1)), COATS["burnt"])], **more)
        shield = lathe([(0.082, 2.02), (0.1, 2.02), (0.1, 2.26), (0.082, 2.26)], "y", 0.004).turn("x", -14, (0, 1.9, 0)).turn("z", -5, (0, 1.9, 0)).move(x, 0, z)
        m.twins(shield, bone, "gun", relief=sink(shield, bars("y", 0.05, 0.026, sector((x, 0, z - 0.06), 10, 170, "y")), 0.012, 0.003), **more)
    # A line of light from the brow to the motor, sunk between two rails.
    m.twins(box(0.022, 0.03, 0.62, 0.004, at=(0.215, 1.655, -0.72 + 0.31)), bone, "neon", glow=LINE, order=LINES, cell=0.006, **more)


def _rear(m):
    """The weight that balances it, and its fuel."""
    bone, more = "Bone.001", {"piece": "body"}
    hips = facets([((0, 1, 0), (0, 1.3, 0)), ((0, -1, -0.2), (0, 0.5, -0.8)), ((0, 0, -1), (0, 0.8, -1.02)), ((0, 0, 1), (0, 0.8, -0.35))] + sided(((1, 0, 0), (0.5, 0.85, -0.7))), 0.02, [-0.7, 0.35, -1.15], [0.7, 1.4, -0.25])
    m.add(hips, bone, "iron", error=0.006, **more)
    weight = facets([((0, 1, -0.3), (0, 1.42, -1.1)), ((0, -1, -0.5), (0, 0.9, -1.1)), ((0, 0.12, -1), (0, 1.15, -1.46)), ((0, -0.8, -1), (0, 1.0, -1.43)), ((0, 0, 1), (0, 0, -0.98))]
                    + sided(((1, 0, 0), (0.74, 1, 0)), ((1, 0, -1), (0.68, 1, -1.42)), ((1, 0.8, 0), (0.7, 1.34, 0)), ((1, -0.8, 0), (0.7, 0.98, 0))), 0.025, [-0.9, 0.75, -1.6], [0.9, 1.6, -0.9])
    stripes = chevrons(box(1.2, 0.17, 1, at=(0, 1.13, -1.4)), 0.2, tilt=1.0)
    fine = seam(sink(weight, box(1.24, 0.21, 1, at=(0, 1.13, -1.5)), 0.012), box(3, 0.42, 3, at=(0, 1.13, -1.4)))
    m.add(weight, bone, "cobalt", relief=rivets(fine, [(s * x, y, -1.45) for s in (1, -1) for x in (0.56,) for y in (0.98, 1.29)], 0.016), marks=[(stripes, COATS["black"]), (box(1.2, 0.17, 1, at=(0, 1.13, -1.4)), COATS["bone"]), (stripes, COATS["black"])], share=1.1, **more)
    m.twins(box(0.09, 0.05, 0.1, 0.012, at=(0.3, 1.47, -1.26)), bone, "gun", **more)
    m.rod([(0.3, 1.5, -1.26), (0.0, 1.5, -1.26)], 0.024, bone, "steel", **more)
    for x in (0.64,):
        m.twins(box(0.05, 0.05, 0.03, 0.006, at=(x, 1.13, -1.45)), bone, "neon", glow=2.0, order=LINES, cell=0.006, **more)
    more = {"piece": "tank"}
    tank = lathe([(0, -0.5), (0.13, -0.5), (0.185, -0.45), (0.185, 0.45), (0.13, 0.5), (0, 0.5)], "x", 0.01).move(0, 0.68, -1.2)
    m.add(tank, "FuelTank", "bone", relief=seam(tank, box(0.5, 1, 1, at=(0, 0.68, -1.2))), **more)
    for x in (0.0, 0.32):
        band = lathe([(0.18, x - 0.03), (0.205, x - 0.03), (0.205, x + 0.03), (0.18, x + 0.03)], "x", 0.005).move(0, 0.68, -1.2)
        (m.twins if x else m.add)(band, "FuelTank", "gun", **more)
    m.twins(box(0.07, 0.3, 0.1, 0.012, at=(0.32, 0.88, -1.12)), "FuelTank", "gun", **more)
    m.rod(curve([(0.48, 0.68, -1.2), (0.6, 0.7, -1.18), (0.62, 0.84, -1.0), (0.5, 0.95, -0.8)], 8), 0.036, "FuelTank", "rubber", ribs=(0.01, 0.028), **more)


def _cannon(m):
    """Seven barrels around a shaft, that turn as they shoot."""
    turret, elevation, bone, more = "Cannon-TrackTurret", "Cannon_TrackElevation", "CannonAnimRecoil", {"piece": "cannon"}
    y = 1.94
    base = lathe([(0, 1.58), (0.44, 1.58), (0.44, 1.68), (0.4, 1.715), (0.3, 1.715), (0.3, 1.76), (0, 1.76)], "y", 0.01).move(z=-0.17)
    m.add(base, "Body", "gun", piece="body")
    m.bolts(base, circle(0.37, 12, "y", (0, 1.9, -0.17), 0.1), (0, -1, 0), 0.028, "Body", alone=True, piece="body")
    outline = [(1.72, -0.46), (1.72, 0.2), (1.86, 0.32), (2.02, 0.32), (2.12, 0.2), (2.14, -0.3), (2.02, -0.5)]
    side = plate(outline, 0.255, 0.35, 0.014, 0.02, "x")
    m.twins(side, turret, "cobalt", relief=rivets(seam(side, plate(outline, 0.2, 0.5, axis="x").grow(-0.05)), [(0.35, 1.77, -0.4), (0.35, 1.77, 0.15), (0.35, 2.06, -0.3)], 0.013), share=1.2, **more)
    m.twins(plate([(2.1, -0.3), (2.18, -0.27), (2.18, 0.1), (2.1, 0.17)], 0.06, 0.3, 0.01, axis="x"), turret, "gun", **more)
    pivot = lathe([(0, 0.33), (0.12, 0.33), (0.12, 0.385), (0.1, 0.4), (0.06, 0.4), (0.06, 0.42), (0, 0.42)], "x", 0.004).move(y=y, z=0.1)
    m.twins(pivot, turret, "steel", **more)
    m.bolts(pivot, circle(0.08, 6, "x", (0.6, y, 0.1)), (-1, 0, 0), 0.015, turret, **more)
    # What it is fed from, and the belt.
    box_ = box(0.24, 0.3, 0.34, 0.025, at=(0.5, 1.9, -0.26))
    m.twins(box_, turret, "iron", relief=seam(box_, box(1, 0.2, 0.24, at=(0.5, 1.9, -0.26))), **more)
    m.twins(skin(box_, box(1, 0.05, 0.2, at=(0.62, 1.95, -0.26)), 0.003, 0.012), turret, "bone", cell=0.006, **more)
    motor = lathe([(0, -0.52), (0.13, -0.52), (0.17, -0.48), (0.17, -0.3), (0.21, -0.28), (0.21, -0.06), (0, -0.06)], "z", 0.01).move(y=y)
    m.add(motor, elevation, "gun", relief=sink(motor, bars("z", 0.045, 0.022, box(1, 1, 0.16, at=(0, y, -0.4))), 0.012, 0.004), **more)
    # What turns.
    magazine = lathe([(0, -0.02), (0.2, -0.02), (0.225, 0.02), (0.225, 0.34), (0.2, 0.38), (0, 0.38)], "z", 0.01).move(y=y)
    flutes = Solid(lambda p: np.minimum.reduce([np.hypot(p[:, 0] - a, p[:, 1] - b) - 0.055 for a, b, _ in circle(0.255, 7, "z", (0, y, 0), np.pi / 7 + np.pi / 2)]), [-0.4, 1.6, 0.03], [0.4, 2.3, 0.33])
    m.add(magazine.cut(flutes & box(1, 1, 0.26, at=(0, y, 0.18)), 0.006), bone, "bright", error=0.003, share=1.2, **more)
    barrel = lathe([(0, 0.36), (0.05, 0.36), (0.05, 0.62), (0.042, 0.64), (0.042, 1.66), (0.054, 1.68), (0.054, 1.79), (0.036, 1.79), (0.034, 1.6), (0, 1.6)], "z", 0.003)
    for a, b, _ in circle(0.128, 7, "z", (0, y, 0), np.pi / 2):
        m.add(barrel.move(a, b), bone, "gun", error=0.003, cell=0.007, share=0.55, marks=[(box(1, 4, 0.12, at=(0, 2, 1.76)), COATS["burnt"])], **more)
    m.add(drum(0.05, 0.3, 1.5, 0.01, "z").move(y=y), bone, "steel", **more)
    for z in (0.78, 1.14, 1.5):
        clamp = lathe([(0, z - 0.035), (0.185, z - 0.035), (0.2, z - 0.02), (0.2, z + 0.02), (0.185, z + 0.035), (0, z + 0.035)], "z", 0.004).move(y=y)
        m.add(clamp, bone, "cobalt" if z > 1.4 else "bright", error=0.003, cell=0.007, **more)
    for k in range(4):
        z = 0.56 + 0.18 * k + (0.14 if k > 0 else 0.0) + (0.0 if k < 3 else 0.0)
        z = (0.46, 0.96, 1.32, 1.585)[k]
        m.add(lathe([(0.03, z - 0.022), (0.082, z - 0.022), (0.082, z + 0.022), (0.03, z + 0.022)], "z", 0.004).move(y=y), bone, "neon", cell=0.006, glow=LINE, order=(k + 0.5) / 4.4, **more)


def _arms(m):
    arm, more = "*-Arm", {"piece": "arm_*"}
    x, y, z = SHOULDER
    # The fender: broad, and as heavy as the rest of it.
    pad = facets([((0, 1, 0), (0, 1.5, 0)), ((0, 1, 1), (0, 1.43, 0.3)), ((0, 1, -1), (0, 1.43, -0.32)), ((0, 0, 1), (0, 1, 0.46)), ((0, 0, -1), (0, 1, -0.48)), ((1, 0.25, 0), (1.68, 1.2, 0)),
                  ((-1, 0, 0), (0.99, 1, 0)), ((0.8, 1, 0), (1.56, 1.47, 0)), ((0, -1, 0), (0, 0.98, 0))], 0.02, [0.9, 0.9, -0.6], [1.8, 1.6, 0.6])
    m.pair(pad.grow(-0.012).cut(box(3, 0.2, 0.7, at=(0, 0.95, 0))), arm, "iron", error=0.006, **more)
    for low, high, paint in ((-0.62, -0.17, "cobalt"), (-0.13, 0.13, "bone"), (0.17, 0.6, "bone")):
        region = box(0.76, 0.62, high - low, at=(1.35, 1.38, (low + high) / 2.0))
        marks = [(chevrons(region, 0.2, axis="x", over="y", tilt=1.0, off=0.05), COATS["black"])] if low == -0.13 else ()
        far = 0.36 if low > 0.0 else -0.36
        dots = [(1.06, 1.4, far), (1.52, 1.4, far), (1.06, 1.14, far * 1.3), (1.6, 1.14, far * 1.3)] if low != -0.13 else ()
        panel(m, "pair", pad, region, 0.05, arm, paint, "arm_*", dots, marks=marks, share=1.1, inner=0.045)
    m.pair(skin(pad.grow(0.012), box(2, 0.6, 0.022, at=(1.4, 1.35, 0.15)), 0.0, 0.02), arm, "neon", glow=LINE, order=LINES, cell=0.007, error=0.003, **more)
    m.pair(skin(pad.grow(0.012), box(2, 0.6, 0.022, at=(1.4, 1.35, -0.15)), 0.0, 0.02), arm, "neon", glow=LINE, order=LINES, cell=0.007, error=0.003, **more)
    hub(m, arm, "arm_*", SHOULDER, 0.27, 1.0, 1.72)
    # The arm is a cylinder, and its bar gets to the fist, as long as needed: see RamArms, that takes both to that line.
    way = np.array(HAND) - SHOULDER
    long = np.linalg.norm(way)
    basis = frame_of(way, (0, 0, 1))
    sleeve = lathe([(0, 0.1), (0.17, 0.1), (0.21, 0.15), (0.21, 0.46), (0.24, 0.48), (0.24, MOUTH - 0.02), (0.22, MOUTH), (0.185, MOUTH), (0.185, MOUTH - 0.05), (0, MOUTH - 0.05)], "y", 0.008)
    m.pair(sleeve.place(basis, SHOULDER), arm, "gun", relief=sink(sleeve, bars("y", 0.08, 0.03, box(1, 0.26, 1, at=(0, 0.31, 0))), 0.012, 0.004).place(basis, SHOULDER), **more)
    m.pair(lathe([(0.2, 0.49), (0.25, 0.49), (0.25, 0.56), (0.2, 0.56)], "y", 0.008).place(basis, SHOULDER), arm, "cobalt", **more)
    # Two pistons by its side, that go with it. Across, and to the front.
    side, front = np.array([1.0, 0.0, 0.0]), np.array([0.0, -way[2], way[1]]) / -long
    for across in (-0.23, 0.23):
        line = SHOULDER + side * across + front * 0.2
        m.rod([line + way / long * t for t in (0.12, 0.17, 0.56, 0.59)], np.array([0.055, 0.066, 0.066, 0.052]), arm, "gun", sides=10, ribs=(0.004, 0.11), **more)
    for t in (0.2, 0.5):
        clamp = box(0.5, 0.05, 0.16, 0.012).place(np.column_stack([side, way / long, front]), SHOULDER + way / long * t + front * 0.2)
        m.pair(clamp, arm, "iron", **more)
    # Its bone only grows along itself, so at rest the bar leans as it does, from the fist.
    lean = rotation("x", np.degrees(np.arctan2(way[2], -way[1]) - np.arctan2(BAR_WAY[2], -BAR_WAY[1])))
    at_bar = lambda t, off=(0.0, 0.0, 0.0): np.array(HAND) + lean @ (np.asarray(off) + way / long * (t - long))
    bar = "*-PistonArm2b"
    m.rod([at_bar(BAR_START), at_bar(BAR_START + 0.36), at_bar(BAR_START + 0.375)], np.array([0.168, 0.168, 0.15]), bar, "bright", sides=18, **more)
    m.rod([at_bar(BAR_START + 0.3), at_bar(long)], 0.128, bar, "steel", sides=18, share=1.2, **more)
    for across in (-0.23, 0.23):
        off = side * across + front * 0.2
        m.rod([at_bar(BAR_START, off), at_bar(long, off)], 0.036, bar, "steel", sides=8, **more)
    m.rod(curve([(1.02, 0.96, -0.3), (0.98, 0.74, -0.26), (1.0, 0.56, -0.02), (1.1, 0.56, 0.2)], 10), 0.04, arm, "rubber", ribs=(0.011, 0.032), **more)
    # The heel of the fist: what holds the ram, down to the floor.
    fist = facets([((0, 1, 0), (0, 0.5, 0)), ((0, -1, 0), (0, 0.02, 0)), ((0, 0, 1), (0, 0, 0.82)), ((0, 0.5, -1), (0, 0.25, 0.32)), ((1, 0.2, 0), (1.56, 0.25, 0)), ((-1, 0.2, 0), (0.96, 0.25, 0))],
                  0.025, [0.8, -0.05, 0.1], [1.7, 0.6, 0.9])
    m.pair(fist, "*-Hand", "iron", relief=seam(fist, box(3, 0.2, 3, at=(0, 0.26, 0))), error=0.006, **more)
    panel(m, "pair", fist, box(0.8, 0.26, 0.3, at=(1.6, 0.27, 0.58)), 0.04, "*-Hand", "cobalt", "arm_*", [(1.57, 0.2, 0.48), (1.57, 0.34, 0.68)])
    # Two spurs that hold the floor behind it.
    spur = plate([(0.3, 0.42), (0.24, 0.3), (0.02, 0.1), (0.0, 0.18), (0.06, 0.44)], 1.03, 1.13, 0.012, 0.004, "x")
    m.pair(spur, "*-Hand", "steel", copies=[(0.36, 0, 0)], **more)


def _rams(m):
    """Its fists: a wall of armour each, with a face to break stone and teeth below. The weight behind it goes up as
    it gets ready, and comes down with the blow."""
    bone, more = "*-Shield", {"piece": "shield_*"}
    outer = [(0.92, 0.2), (1.62, 0.2), (1.68, 0.3), (1.68, 1.42), (1.5, 1.7), (1.16, 1.7), (0.85, 1.36), (0.85, 0.3)]

    def flat(low, high, by=1.0, edge=0.014, corner=0.03):
        return plate(grown(outer, by), low, high, edge, corner)
    back = flat(0.86, 0.95)
    m.pair(back, bone, "iron", error=0.006, relief=seam(back, flat(0.5, 1.5, 0.7)), **more)
    rim = flat(0.93, 1.06, edge=0.02).cut(flat(0.8, 1.3, 0.875, 0.0, 0.02), 0.008)
    m.pair(rim, bone, "bone", relief=rivets(rim, np.column_stack([along(grown(outer, 0.94), 0.2), np.full(len(along(grown(outer, 0.94), 0.2)), 1.06)]), 0.017), share=2.0, **more)
    channel = flat(0.9, 1.3, 0.875, 0.0, 0.02) - flat(0.8, 1.4, 0.83, 0.0, 0.02)
    m.pair(flat(0.93, 1.0, 1.0, 0.0) & channel & box(4, 0.98, 4, at=(0, 0.86, 1)), bone, "neon", cell=0.007, glow=LINE, order=LINES, error=0.003, **more)
    # Its face: above, a plate with the marks of danger of any machine; in the middle, the one that breaks.
    whole = flat(0.5, 1.5, 0.815, 0.0, 0.02)
    top = flat(0.94, 1.075, 0.815, 0.018, 0.02) & box(3, 0.6, 3, at=(0, 1.5, 1))
    stripes = chevrons(Solid(lambda p: np.maximum(whole(p) + 0.05, 1.26 - p[:, 1]), top.low, top.high), 0.26, tilt=1.0, off=-0.05)
    m.pair(top, bone, "bone", relief=seam(top, whole.grow(-0.045) & box(3, 0.5, 3, at=(0, 1.5, 1))), marks=[(stripes, COATS["black"]), (box(0.27, 0.37, 1, 0.02, at=(1.262, 1.347, 1.0)), COATS["black"])], share=1.3, **more)
    low = flat(0.94, 1.075, 0.815, 0.018, 0.02) & box(3, 0.4, 3, at=(0, 0.3, 1))
    m.pair(low, bone, "cobalt", relief=rivets(seam(low, whole.grow(-0.045) & box(3, 0.32, 3, at=(0, 0.3, 1))), [(1.02, 0.42, 1.075), (1.5, 0.42, 1.075)], 0.016), share=1.2, **more)
    die = box(0.62, 0.62, 0.22, 0.02, at=(1.265, 0.85, 1.02))
    m.pair(die, bone, "gun", relief=seam(die, box(0.56, 0.56, 2, at=(1.265, 0.85, 1.02))), **more)
    pitch = 0.185

    def studs(p):
        u, v = (np.abs((p[:, k] - c + pitch / 2.0) % pitch - pitch / 2.0) for k, c in ((0, 1.265), (1, 0.85)))
        side = np.maximum(u, v)
        return np.maximum(np.maximum(side - 0.082, p[:, 2] - 1.2 + (side - 0.035) * 0.9 * (side > 0.035)), 1.1 - p[:, 2])
    face = Solid(studs, [0.985, 0.57, 1.1], [1.545, 1.13, 1.2])
    m.pair(face & box(0.555, 0.555, 1, at=(1.265, 0.85, 1.15)), bone, "steel", error=0.004, **more)
    # Teeth, along the lower edge.
    tooth = plate([(0.26, 0.9), (0.26, 1.08), (0.12, 1.2), (0.03, 1.24), (0.05, 1.12), (0.1, 0.92)], 0.9, 1.04, 0.012, 0.004, "x")
    m.pair(tooth, bone, "steel", share=1.8, copies=[(0.195, 0, 0), (0.39, 0, 0), (0.585, 0, 0)], **more)
    # The rails of the weight, and the weight.
    for at in (0.99, 1.53):
        m.pair(box(0.06, 1.3, 0.16, 0.012, at=(at, 1.04, 0.8)), bone, "gun", **more)
    m.pair(box(0.62, 0.08, 0.2, 0.014, at=(1.26, 0.44, 0.78)), bone, "cobalt", **more)
    weight = facets([((0, 1, 0), (0, 1.62, 0)), ((0, -1, 0), (0, 1.02, 0)), ((0, 0, 1), (0, 0, 0.855)), ((0, 0.25, -1), (0, 1.3, 0.56)), ((1, 0, 0), (1.485, 0, 0)), ((-1, 0, 0), (1.035, 0, 0)), ((0, 1, -1), (0, 1.6, 0.62))],
                    0.02, [0.95, 0.95, 0.4], [1.6, 1.7, 0.95])
    marks = [(box(1, 0.09, 1, at=(1.26, 1.5, 0.6)), COATS["black"])]
    m.pair(weight, bone, "bone", limb=HAMMER, relief=seam(weight, box(3, 0.3, 3, at=(0, 1.27, 0))), marks=marks, **more)
    m.pair(box(0.3, 0.06, 0.05, 0.01, at=(1.26, 1.64, 0.76)), bone, "gun", limb=HAMMER, **more)
    m.rod([(1.26, 0.46, 0.7), (1.26, 1.1, 0.7)], 0.05, bone, "steel", limb=0, **more)
    # How far it has got, on the front: bars that light up one after the other.
    for k in range(5):
        m.pair(box(0.2, 0.034, 0.03, 0.006, at=(1.262, 1.215 + 0.066 * k, 1.073)), bone, "neon", glow=LINE * 1.1, order=(k + 0.5) / 5.4, cell=0.006, **more)


def _legs(m):
    leg, more = "*-Leg", {"piece": "leg_*"}
    x, y, z = KNEE
    hub(m, leg, "leg_*", KNEE, 0.23, 0.46, 1.0)
    thigh = plate([(0.98, -0.72), (0.92, -1.12), (0.66, -1.42), (0.5, -1.36), (0.52, -1.0), (0.66, -0.68)], 0.5, 0.86, 0.02, 0.03, "x")
    m.pair(thigh, leg, "iron", relief=seam(thigh, plate([(0.9, -0.8), (0.85, -1.1), (0.66, -1.32), (0.58, -1.28), (0.6, -1.0), (0.7, -0.78)], 0.3, 1.1, axis="x")), **more)
    shin = plate([(0.72, -1.14), (0.62, -1.02), (0.3, -1.2), (0.3, -1.48), (0.62, -1.44)], 0.54, 0.8, 0.014, 0.02, "x")
    m.pair(shin, "*-LowerLeg", "gun", **more)
    # Each stands on a short crawler track, that rocks on its axle as it walks.
    mid = (-1.32, 0.27)
    loop = [(mid[1] + r * np.sin(t), mid[0] + c + r * np.cos(t)) for c, r, start in ((0.2, 0.24, -90), (0.05, 0.25, 60), (-0.24, 0.22, 90)) for t in np.radians(np.linspace(start, start + (150 if c > 0.1 else 40 if c > 0.0 else 180), 9 if c != 0.05 else 3))]
    belt = plate(loop, 0.4, 0.95, 0.02, 0.0, "x")
    inside = plate(grown(loop, 0.8), 0.3, 1.1, 0.0, 0.0, "x")
    path = np.asarray(loop + loop[:1])
    steps = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))])
    count = 19
    at = np.linspace(0, steps[-1], count, endpoint=False)
    spots = np.column_stack([np.interp(at, steps, path[:, k]) for k in (0, 1)])
    more_by = np.column_stack([np.interp((at + 0.02) % steps[-1], steps, path[:, k]) for k in (0, 1)]) - spots
    m.pair(belt.cut(inside & box(9, 9, 9), 0.0), "*-RearFoot", "rubber", error=0.006, **more)
    for spot, way in zip(spots, more_by):
        lug = box(0.57, 0.05, 0.07, 0.008).turn("x", -np.degrees(np.arctan2(way[0], way[1]))).move(0.675, *spot)
        m.pair(lug, "*-RearFoot", "iron", error=0.006, cell=0.012, share=0.5, **more)
    frame = plate(grown(loop, 0.62), 0.42, 0.93, 0.014, 0.0, "x")
    m.pair(frame, "*-RearFoot", "gun", relief=seam(frame, plate(grown(loop, 0.5), 0.0, 2.0, 0.0, 0.0, "x")), **more)
    for z, r in ((-1.12, 0.15), (-1.55, 0.14)):
        wheel = lathe([(0, 0.385), (r - 0.03, 0.385), (r, 0.4), (r, 0.95), (r - 0.03, 0.965), (0, 0.965)], "x", 0.006).move(0, mid[1], z)
        m.pair(wheel, "*-RearFoot", "bright", relief=sink(wheel, ring(r * 0.62, r * 0.2, 0.965, "x").move(0, mid[1], z), 0.014), **more)
        m.bolts(wheel, circle(r * 0.3, 5, "x", (1.3, mid[1], z)), (-1, 0, 0), 0.022, "*-RearFoot", **more)
    cover = plate([(0.5, -1.62), (0.6, -1.5), (0.62, -1.18), (0.52, -1.02), (0.47, -1.02), (0.56, -1.2), (0.54, -1.48), (0.45, -1.62)], 0.38, 0.99, 0.01, 0.0, "x")
    m.pair(cover, "*-RearFoot", "bone", marks=[(chevrons(box(3, 3, 3, at=(0.67, 0.6, -1.32)), 0.18, over="z", off=0.03), COATS["black"])], **more)
    m.rod([(0.5, 0.6, -1.33), (0.84, 0.6, -1.33)], 0.08, "*-RearFoot", "gun", sides=12, **more)
    outline = [(1.0, -1.36), (0.9, -1.28), (0.44, -1.5), (0.42, -1.6), (0.66, -1.7), (0.92, -1.56)]
    guard = plate(outline, 0.46, 0.9, 0.018, 0.015, "x")
    m.pair(guard, "*-RearLegGuard", "cobalt", relief=rivets(seam(guard, plate(outline, 0, 2, axis="x").grow(-0.05).cut(box(0.3, 3, 5, at=(0.68, 0, 0)))), [(0.9, 0.86, -1.42), (0.9, 0.52, -1.56)], 0.014), **more)
    for at in (0.47, 0.89):
        m.rod([(at, 0.88, -1.0), (at, 0.68, -1.24)], 0.05, leg, "gun", sides=10, **more)
        m.rod([(at, 0.7, -1.215), (at, 0.4, -1.36)], 0.03, "*-LowerLeg", "steel", **more)


PARTS = [_hull, _face, _doors, _engine, _rear, _cannon, _arms, _rams, _legs]


def build(coarse=1.0):
    m = SkinnedMachine(coarse, 0.0045, coats=COATS)
    for part in PARTS:
        part(m)
    # It is seen larger than what the errors were written for.
    for part in m.parts:
        part.error *= FINER
    return m
