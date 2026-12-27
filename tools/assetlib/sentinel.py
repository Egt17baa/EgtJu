"""The sentinel, the robot that walks: a beast of dark steel under plates of amber and red armour, that carries its two
shields as blades. It looks to +z, its left is +x and the floor is y = 0, as in the robot of the Godot TPS demo, whose
skeleton moves it. What is larger than a hand is modelled; the rest is relief, that skins.py bakes."""
import numpy as np

from .plates import circle, sided, slab
from .skins import Coat, SkinnedMachine, along, curve, rivets, seam, sink
from .solid import Solid, box, drum, facets, lathe, plate, ring, skin, soft_max

#: The orders of its lights. Those of the cannon go from 0, at its breech, to 1: how far its charge has got.
LINES, EYES, FUEL = 1.5, 2.5, 3.5
LINE = 2.2
SHOULDER = (1.26, 1.03, 0.0)
KNEE = (0.67, 0.78, -0.83)
COATS = {
    "amber": Coat((0.93, 0.52, 0.045), 0.0, 0.5, 0.55, share=1.0),
    "red": Coat((0.48, 0.04, 0.03), 0.0, 0.48, 0.5, share=1.0),
    "iron": Coat((0.17, 0.18, 0.205), 0.55, 0.5, 0.35),
    "gun": Coat((0.34, 0.35, 0.38), 0.9, 0.4, 0.2, 0.25),
    "bright": Coat((0.6, 0.61, 0.64), 0.92, 0.33, 0.0, 0.3, share=0.8),
    "steel": Coat((0.7, 0.71, 0.73), 0.95, 0.22, 0.0, 0.2),
    "brass": Coat((0.62, 0.42, 0.17), 0.9, 0.34, 0.0, 0.2),
    "rubber": Coat((0.045, 0.045, 0.05), 0.0, 0.78),
    "glass": Coat((0.02, 0.022, 0.03), 0.0, 0.07),
    "bone": Coat((0.9, 0.88, 0.8), 0.0, 0.5, 0.4),
    "neon": Coat((0.03, 0.03, 0.03), 0.0, 0.4),
}
#: What each one is in its pieces: see SENTINEL_COATS in enemy.gdshader.
WRECK_COATS = {"iron": 1, "gun": 1, "rubber": 1, "glass": 1, "neon": 1, "steel": 2, "bright": 2, "brass": 2, "bone": 2, "amber": 3, "red": 4}


def build(coarse=1.0):
    m = SkinnedMachine(coarse, 0.004, coats=COATS)
    _trunk(m)
    _head(m)
    _rear(m)
    _cannon(m)
    _arms(m)
    _shields(m)
    _legs(m)
    return m


def _trunk(m):
    bone, more = "Body", {"piece": "body"}
    trunk = facets([((0, 1, -0.24), (0, 1.6, 0)), ((0, -1, 0.3), (0, 0.5, 0)), ((0, 1.1, 1), (0, 1.47, 0.62)), ((0, -1.1, 1), (0, 0.66, 0.78)),
                    ((0, 0.3, -1), (0, 1.0, -0.8)), ((0, 0, 1), (0, 1, 0.72))]
                   + sided(((0.62, 0.1, 1), (0, 1.1, 1.0)), ((1, 0.25, 0.1), (0.8, 1.1, 0)), ((1, -0.6, 0.1), (0.76, 0.75, 0)),
                            ((1, 1.2, 0), (0.6, 1.5, 0)), ((1, 0, -0.8), (0.6, 1.0, -0.7))),
                   0.02, [-1.15, 0.05, -1.3], [1.15, 2.0, 1.25])
    hull = trunk.grow(-0.045)
    vent = plate([(0.8, -0.64), (1.1, -0.62), (1.1, -0.36), (0.8, -0.36)], 0.3, 1.2, corner=0.02, axis="x")
    lines = seam(seam(hull, box(3, 0.24, 3, at=(0, 0.92, 0))), box(3, 3, 0.5, at=(0, 1, 0.02)))
    m.add(hull.cut((vent & trunk.cut(trunk.grow(-0.15))).both()), bone, "iron", error=0.006, relief=lines.cut(vent.both()), **more)
    slat = box(0.16, 0.016, 0.3, 0.004, at=(0.7, 0.85, -0.49)).turn("z", -38, (0.7, 0.85, 0)).turn("y", 20, (0.7, 0.85, -0.49))
    m.twins(slat, bone, "gun", cell=0.006, error=0.003, copies=[(0, 0.07 * k, 0) for k in (1, 2, 3)], **more)
    # Three plates on each side of its back.
    for k, (low, high) in enumerate(((-0.6, -0.235), (-0.19, 0.135), (0.18, 0.48))):
        region = plate([(1.2, low - 0.02), (1.2, high - 0.02), (2.2, high + 0.24), (2.2, low + 0.24)], 0.1, 1.2, corner=0.02, axis="x")
        armour = slab(trunk, region, 0.05, edge=0.016)
        inner = plate([(1.27, low + 0.06), (1.27, high - 0.06), (2.2, high + 0.17), (2.2, low + 0.29)], 0.2, 1.2, axis="x")
        fine = seam(armour, inner)
        rows = [(0.83, 1.235, low + 0.05), (0.83, 1.235, high - 0.05), (0.62, 1.5, low + 0.1), (0.62, 1.5, high + 0.02)]
        m.twins(armour, bone, "amber", relief=rivets(fine, rows, 0.011), **more)
    chest = plate([(0.8, 0.33), (1.145, 0.36), (1.145, 0.66), (0.96, 0.8), (0.8, 0.8)], 0.15, 1.5, corner=0.015, axis="x")
    armour = slab(trunk, chest, 0.045, edge=0.014)
    fine = seam(armour, chest.grow(-0.045))
    m.twins(armour, bone, "red", relief=rivets(fine, [(0.72, 0.83, 0.39), (0.72, 1.11, 0.42), (0.55, 0.83, 0.66)], 0.011), **more)
    frame = plate([(0.755, -0.7), (1.145, -0.68), (1.145, -0.315), (0.755, -0.315)], 0.3, 1.5, corner=0.02, axis="x")
    armour = slab(trunk, frame.cut(vent.grow(0.008)), 0.04, edge=0.012)
    m.twins(armour, bone, "red", relief=rivets(armour, [(0.8, 0.775, -0.34), (0.8, 1.125, -0.34), (0.66, 0.775, -0.66), (0.66, 1.125, -0.65)], 0.01), **more)
    # Over its neck, what lets the heat out.
    grate = plate([(0.04, 1.2), (0.52, 1.2), (0.43, 1.45), (0.04, 1.45)], 0.4, 1.2, corner=0.012)
    armour = slab(trunk, grate, 0.035, edge=0.012)
    slots = Solid(lambda p: np.maximum(np.abs((p[:, 1] - 1.19) % 0.042 - 0.021) - 0.011, grate(p) + 0.045), grate.low, grate.high)
    m.twins(armour, bone, "gun", relief=rivets(sink(armour, slots, 0.016, 0.004), [(0.06, 1.22, 0.86), (0.48, 1.22, 0.86), (0.06, 1.43, 0.68), (0.41, 1.43, 0.68)], 0.01), **more)
    # Its spine: a channel with a line of light between two rails.
    m.add(skin(trunk, box(0.045, 1, 0.92, 0.0, at=(0, 1.6, -0.16)), -0.02, 0.045), bone, "neon", cell=0.006, glow=LINE, order=LINES, **more)
    m.twins(slab(trunk, box(0.04, 1.4, 1.0, 0.0, at=(0.055, 1.6, -0.12)), 0.012, edge=0.006), bone, "gun", cell=0.006, **more)
    # What its arms turn in.
    hub = lathe([(0, 0.6), (0.29, 0.6), (0.29, 0.845), (0.24, 0.88), (0.17, 0.88), (0.17, 1.02), (0, 1.02)], "x", 0.01).move(y=1.03)
    m.twins(hub, bone, "gun", **more)
    m.bolts(hub, circle(0.245, 8, "x", (1.2, 1.03, 0), 0.2), (-1, 0, 0), 0.026, bone, **more)
    # Under it: a compressor, its pipes and its ribs.
    m.add(lathe([(0, -0.44), (0.15, -0.44), (0.18, -0.4), (0.18, 0.4), (0.15, 0.44), (0, 0.44)], "x", 0.01).move(y=0.53, z=0.36), bone, "gun",
          relief=Solid(lambda p: np.hypot(p[:, 1] - 0.53, p[:, 2] - 0.36) - 0.18 + 0.012 * _step(0.4, 0.8, np.cos(p[:, 0] * 72.0)) * (np.abs(p[:, 0]) < 0.34),
                       [-0.44, 0.35, 0.18], [0.44, 0.71, 0.54]), **more)
    m.twins(lathe([(0, 0.3), (0.205, 0.3), (0.205, 0.36), (0, 0.36)], "x", 0.008).move(y=0.53, z=0.36), bone, "red", cell=0.006, **more)
    m.rod(curve([(0.3, 0.52, 0.3), (0.34, 0.47, 0.1), (0.32, 0.5, -0.25), (0.26, 0.62, -0.55)], 9), 0.036, bone, "rubber", ribs=(0.009, 0.026), **more)
    m.rod(curve([(0.14, 0.52, 0.3), (0.16, 0.49, 0.0), (0.12, 0.56, -0.4)], 6), 0.024, bone, "brass", **more)


def _step(low, high, x):
    t = np.clip((x - low) / (high - low), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def _head(m):
    """Thrust forward on a neck of rubber: two slits under a heavy brow, and a jaw that breathes through hoses."""
    bone, more = "Body", {"piece": "body", "cell": 0.006}
    skull = facets([((0, 1, 0.3), (0, 1.275, 1.05)), ((0, -1, 0.3), (0, 0.78, 1.05)), ((0, 0.6, 1), (0, 1.03, 1.33)), ((0, -0.75, 1), (0, 0.98, 1.33)), ((0, 0, -1), (0, 1, 0.86))]
                   + sided(((1, 0.1, 0.45), (0.41, 1, 1.0)), ((1, -0.7, 0.2), (0.4, 0.84, 1.0)), ((1, 1.2, 0.2), (0.36, 1.24, 1.0))),
                   0.016, [-0.6, 0.55, 0.8], [0.6, 1.45, 1.45])
    m.add(Solid(lambda p: np.hypot(p[:, 0], (p[:, 1] - 1.0) * 1.1) - 0.31 - 0.025 * np.cos((p[:, 2] - 0.7) * 2.0 * np.pi / 0.062), [-0.36, 0.66, 0.66], [0.36, 1.34, 0.9])
          & box(1, 1, 0.22, at=(0, 1, 0.78)), bone, "rubber", error=0.005, **more)
    slit = plate([(0.035, 0.985), (0.32, 1.085), (0.345, 1.15), (0.05, 1.06)], 0.9, 1.6, corner=0.004)
    m.add(skull.cut(slit.both(), 0.006), bone, "iron", relief=seam(skull.cut(slit.both(), 0.006), box(2, 0.12, 2, at=(0, 0.94, 1))), **more)
    m.twins(skin(skull.grow(-0.022), slit.grow(0.004), 0.0, 0.03), bone, "neon", glow=2.4, order=EYES, error=0.002, piece="body", cell=0.005)
    brow = plate([(0.018, 1.075), (0.2, 1.135), (0.5, 1.21), (0.5, 1.5), (0.018, 1.5)], 0.84, 1.6, corner=0.004)
    cowl = slab(skull, brow, 0.055, edge=0.014)
    fine = seam(cowl, plate([(0.075, 1.17), (0.2, 1.205), (0.5, 1.27), (0.5, 1.6), (0.075, 1.6)], 0.93, 1.6))
    m.twins(cowl, bone, "amber", relief=rivets(fine, [(0.05, 1.13, 1.3), (0.34, 1.2, 1.15), (0.36, 1.2, 0.95)], 0.009), share=1.4, **more)
    cheek = plate([(0.075, 0.945), (0.33, 1.035), (0.5, 1.06), (0.5, 0.83), (0.26, 0.81), (0.12, 0.86)], 0.88, 1.6, corner=0.006)
    guard = slab(skull, cheek, 0.04, edge=0.012)
    m.twins(guard, bone, "red", relief=seam(guard, cheek.grow(-0.04)), share=1.4, **more)
    m.add(facets([((0, 0.5, 1), (0, 1.02, 1.375)), ((0, -0.6, 1), (0, 0.98, 1.375)), ((1, 0, 0.3), (0.035, 1, 1.35)), ((-1, 0, 0.3), (-0.035, 1, 1.35)),
                  ((0, 1, 0), (0, 1.13, 1)), ((0, -1, 0), (0, 0.82, 1)), ((0, 0, -1), (0, 1, 1.1))], 0.008, [-0.12, 0.8, 1.08], [0.12, 1.15, 1.45]), bone, "bright", **more)
    jaw = facets([((0, 1, 0), (0, 0.835, 1)), ((0, -1, 0.2), (0, 0.655, 1.1)), ((0, 0.1, 1), (0, 0.75, 1.27)), ((0, 0, -1), (0, 1, 0.88)), ((0, -0.8, 1), (0, 0.69, 1.25))]
                 + sided(((1, 0, 0.5), (0.2, 0.7, 1.15))), 0.014, [-0.45, 0.55, 0.8], [0.45, 0.9, 1.35])
    slots = Solid(lambda p: np.maximum(np.abs((p[:, 0] + 0.0225) % 0.045 - 0.0225) - 0.011, np.maximum(np.abs(p[:, 0]) - 0.125, np.maximum(np.abs(p[:, 1] - 0.755) - 0.042, 1.2 - p[:, 2]))),
                  [-0.2, 0.6, 1.2], [0.2, 0.9, 1.4])
    m.add(jaw.cut(slots), bone, "bright", error=0.003, share=1.2, **more)
    m.add(jaw.grow(-0.055), bone, "rubber", error=0.01, **more)
    # What it breathes through, and what moves its neck.
    breath = curve([(0.2, 0.735, 1.16), (0.36, 0.68, 1.15), (0.5, 0.72, 0.98), (0.52, 0.84, 0.76), (0.44, 0.9, 0.62)], 12)
    m.rod(breath, 0.043, bone, "rubber", ribs=(0.011, 0.03), piece="body")
    m.rod([breath[0], breath[1]], 0.055, bone, "steel", sides=10, piece="body")
    m.rod([breath[-3], breath[-2]], 0.056, bone, "steel", sides=10, piece="body")
    m.rod(curve([(0.36, 1.1, 0.93), (0.5, 1.1, 0.86), (0.52, 1.13, 0.7)], 6), 0.026, bone, "brass", piece="body")
    m.rod([(0.24, 1.4, 0.6), (0.21, 1.33, 0.78)], 0.042, bone, "gun", sides=10, piece="body")
    m.rod([(0.21, 1.33, 0.78), (0.18, 1.24, 0.98)], 0.024, bone, "steel", piece="body")
    # A cold eye on its brow.
    m.add(lathe([(0, 1.0), (0.062, 1.0), (0.062, 1.245), (0.045, 1.245), (0.045, 1.225), (0, 1.225)], "z", 0.004).move(y=1.315), bone, "gun", share=1.2, **more)
    m.add(drum(0.043, 1.2, 1.234, 0.004, "z").move(y=1.315), bone, "glass", **more)


def _rear(m):
    """Its weak side: the fuel, behind glass, with nothing in front."""
    bone, more = "Bone.001", {"piece": "body"}
    hips = facets([((0, 1, 0.1), (0, 1.12, -0.7)), ((0, -1, 0), (0, 0.55, 0)), ((0, 0, -1), (0, 0.8, -0.93)), ((0, 0, 1), (0, 0.8, -0.35))]
                  + sided(((1, 0.2, -0.2), (0.46, 0.85, -0.7))), 0.02, [-0.8, 0.45, -1.05], [0.8, 1.35, -0.25])
    m.add(hips, bone, "iron", relief=seam(hips, box(0.5, 0.3, 3, at=(0, 0.82, 0))), **more)
    cover = slab(hips, box(0.24, 0.44, 0.7, 0.0, at=(0.4, 0.85, -0.98)), 0.035)
    m.twins(cover, bone, "red", relief=rivets(cover, [(0.32, 0.67, -1.0), (0.32, 1.03, -1.0), (0.46, 0.67, -1.0), (0.44, 1.03, -1.0)], 0.011), **more)
    hub = drum(0.14, 0.3, 0.57, 0.015, "x").move(y=KNEE[1], z=KNEE[2])
    m.twins(hub, bone, "gun", **more)
    # Two exhausts, up and back.
    pipe = lathe([(0.0, 0.0), (0.085, 0.0), (0.085, 0.24), (0.1, 0.25), (0.1, 0.36), (0.075, 0.37), (0.07, 0.2), (0.0, 0.2)], "z", 0.004)
    m.twins(pipe.turn("y", 180).turn("x", 28).turn("y", -16).move(0.34, 1.14, -0.66), "Body", "steel", cell=0.006, piece="body",
            marks=[(box(3, 3, 3, at=(0.34, 1.14, -2.4)), Coat((0.3, 0.22, 0.2), 0.8, 0.5))])

    def upright(solid):
        return solid.turn("x", 8, (0, 1.0, -1.1)).move(z=-1.12)
    more = {"piece": "tank", "cell": 0.007}
    m.add(upright(lathe([(0, 0.72), (0.18, 0.72), (0.19, 0.76), (0.19, 1.36), (0.18, 1.4), (0, 1.4)], "y", 0.01)), "FuelTank", "neon",
          glow=1.5, order=FUEL, **more)
    for low, high in ((0.6, 0.77), (1.35, 1.52)):
        cap = lathe([(0, low), (0.17, low), (0.25, low + 0.05), (0.25, high - 0.05), (0.17, high), (0, high)], "y", 0.01)
        notched = Solid(lambda p, c=cap: np.maximum(c(p), -np.maximum(0.243 - np.hypot(p[:, 0], p[:, 2]), 0.6 - np.cos(np.arctan2(p[:, 0], p[:, 2]) * 18.0)) * 0.05), cap.low, cap.high)
        m.add(upright(cap), "FuelTank", "gun", relief=upright(notched), **more)
    band = lathe([(0.185, 1.03), (0.232, 1.03), (0.232, 1.09), (0.185, 1.09)], "y", 0.006)
    m.add(upright(band), "FuelTank", "steel", error=0.003, **more)
    for angle in (45.0, 135.0, 225.0, 315.0):
        bar = box(0.052, 0.66, 0.036, 0.008, at=(0, 1.06, 0.222)).turn("y", angle)
        m.add(upright(bar), "FuelTank", "red", **more)
        lug = box(0.11, 0.09, 0.05, 0.01, at=(0, 1.06, 0.245)).turn("y", angle)
        m.add(upright(lug), "FuelTank", "gun", **more)
        a = np.radians(angle)
        way = np.array([np.sin(a), 0.0, np.cos(a)])
        m.bolts(upright(lug), upright_points([(0, 1.06, 0)] + way * 0.33), -way, 0.022, "FuelTank", alone=True, piece="tank")
    # Clamps that hold it to the hips, and the hoses that it feeds.
    for y in (0.74, 1.3):
        m.twins(box(0.09, 0.09, 0.32, 0.012, at=(0.225, y, -0.98)), "FuelTank", "iron", **more)
    m.add(box(0.3, 0.14, 0.24, 0.02, at=(0, 0.78, -0.95)), "FuelTank", "iron", **more)
    m.rod(curve([*upright_points([(0.09, 1.48, -0.02), (0.13, 1.62, 0.02)]), (0.27, 1.52, -0.84), (0.34, 1.34, -0.64)], 11), 0.036, "FuelTank", "rubber", ribs=(0.01, 0.028), piece="tank")
    m.rod(upright_points([(0.085, 1.48, -0.02), (0.105, 1.58, 0.0)]), 0.05, "FuelTank", "brass", sides=10, piece="tank")
    m.rod(curve([*upright_points([(0.12, 0.64, 0), (0.2, 0.54, 0.06)]), (0.33, 0.46, -0.98), (0.4, 0.62, -0.86)], 9), 0.03, "FuelTank", "rubber", ribs=(0.008, 0.024), piece="tank")


def upright_points(points):
    """Where those of the tank are, once it leans."""
    p = np.asarray(points, float) - [0, 1.0, -1.1]
    a = np.radians(8)
    return np.column_stack([p[:, 0], p[:, 1] * np.cos(a) - p[:, 2] * np.sin(a), p[:, 1] * np.sin(a) + p[:, 2] * np.cos(a)]) + [0, 1.0, -2.22]


def _cannon(m):
    """Two rails with coils between them, that light up one after the other, and what takes their recoil."""
    turret, more = "Cannon-TrackTurret", {"piece": "cannon"}
    base = lathe([(0, 1.5), (0.46, 1.5), (0.46, 1.62), (0.42, 1.65), (0.34, 1.65), (0.34, 1.72), (0, 1.72)], "y", 0.01).move(z=-0.12)
    m.add(base, "Body", "gun", piece="body")
    m.bolts(base, circle(0.39, 14, "y", (0, 1.9, -0.12), 0.1), (0, -1, 0), 0.024, "Body", alone=True, piece="body")
    outline = [(1.68, -0.5), (1.68, 0.28), (1.88, 0.34), (2.06, 0.26), (2.12, -0.05), (2.0, -0.62), (1.8, -0.66)]
    side = plate(outline, 0.23, 0.32, 0.012, 0.02, "x")
    m.twins(side, turret, "iron", relief=seam(side, plate(outline, 0.2, 0.4, axis="x").grow(-0.04)), **more)
    cover = plate([(1.78, -0.56), (1.78, 0.02), (1.97, 0.08), (2.05, -0.04), (1.965, -0.56)], 0.325, 0.365, 0.012, 0.015, "x")
    slots = Solid(lambda p: np.maximum(np.abs((p[:, 2] + 0.03) % 0.06 - 0.03) - 0.014, np.maximum(np.abs(p[:, 1] - 1.875) - 0.045, np.abs(p[:, 2] + 0.36) - 0.13)),
                  [0.2, 1.8, -0.5], [0.5, 2.0, -0.2])
    fine = rivets(sink(cover, slots, 0.016, 0.004), [(0.365, 1.81, 0.0), (0.365, 1.97, 0.03), (0.365, 1.81, -0.53), (0.365, 1.94, -0.53)], 0.011)
    m.twins(cover, turret, "amber", relief=fine, share=1.2, **more)
    breech = box(0.44, 0.22, 0.3, 0.03, at=(0, 1.86, -0.5))
    m.add(breech, turret, "gun", relief=seam(breech, box(0.26, 0.12, 2, at=(0, 1.86, -0.5))), **more)
    m.add(box(0.36, 0.13, 0.022, 0.005, at=(0, 2.0, -0.6)), turret, "gun", cell=0.006, copies=[(0, 0, 0.055 * k) for k in range(1, 5)], **more)
    hub = lathe([(0, 0.3), (0.105, 0.3), (0.105, 0.37), (0.085, 0.385), (0.05, 0.385), (0.05, 0.4), (0, 0.4)], "x", 0.004).move(y=1.94, z=0.19)
    m.twins(hub, turret, "steel", cell=0.006, **more)
    m.bolts(hub, circle(0.068, 6, "x", (0.5, 1.94, 0.19)), (-1, 0, 0), 0.012, turret, **more)
    m.rod(curve([(0.2, 1.84, -0.62), (0.36, 1.8, -0.74), (0.42, 1.68, -0.62), (0.4, 1.6, -0.42)], 9), 0.032, turret, "rubber", ribs=(0.009, 0.026), **more)
    cradle = box(0.4, 0.24, 0.46, 0.03, at=(0, 1.94, 0.02))
    m.add(cradle, "Cannon_TrackElevation", "iron", **more)
    # Its brakes: the cylinders stay, and the bars go back with the rails.
    two = [(0, 0.16, 0)]
    m.rod([(0.245, 1.87, 0.1), (0.245, 1.87, 0.16), (0.245, 1.87, 0.62), (0.245, 1.87, 0.64)], np.array([0.05, 0.05, 0.05, 0.04]), "Cannon_TrackElevation", "gun", sides=10,
          ribs=(0.004, 0.09), copies=two, **more)
    m.rod([(0.245, 1.87, 0.62), (0.245, 1.87, 1.0)], 0.026, "CannonAnimRecoil", "steel", copies=two, **more)
    m.twins(box(0.13, 0.28, 0.07, 0.012, at=(0.225, 1.95, 1.0)), "CannonAnimRecoil", "red", cell=0.006, **more)
    bone = "CannonAnimRecoil"
    rail = plate([(1.82, 0.2), (1.82, 1.3), (1.88, 1.46), (2.03, 1.46), (2.08, 1.34), (2.08, 0.2)], 0.105, 0.185, 0.01, 0.01, "x")
    m.twins(rail, bone, "iron", relief=rivets(rail, [(0.19, y, z) for y in (1.85, 2.05) for z in (0.7, 0.82, 1.12, 1.24)], 0.009), **more)
    m.twins(skin(rail, plate([(1.93, 0.3), (1.93, 1.4), (1.965, 1.4), (1.965, 0.3)], 0.15, 0.3, axis="x"), 0.004), bone, "neon", cell=0.006,
            glow=LINE, order=lambda p: np.clip((p[:, 2] - 0.3) / 1.1, 0.0, 1.0), **more)
    m.add(drum(0.05, 0.2, 1.22, 0.01, "z").move(y=1.95), bone, "steel", **more)
    for k in range(5):
        z = 0.36 + 0.2 * k
        m.add(lathe([(0.03, z - 0.05), (0.1, z - 0.05), (0.1, z + 0.05), (0.03, z + 0.05)], "z", 0.01).move(y=1.95), bone, "neon", cell=0.006,
              glow=LINE * 1.2, order=(k + 0.5) / 5.5, **more)
    m.add(box(0.24, 0.27, 0.03, 0.006, at=(0, 1.95, 0.46)).cut(drum(0.075, 0, 2, axis="z").move(y=1.95)), bone, "gun", cell=0.006,
          copies=[(0, 0, 0.2 * k) for k in (1, 2, 3)], **more)
    muzzle = plate([(-0.24, 1.79), (0.24, 1.79), (0.24, 2.03), (0.15, 2.13), (-0.15, 2.13), (-0.24, 2.03)], 1.17, 1.42, 0.014, 0.01)
    gills = Solid(lambda p: np.maximum(np.abs((p[:, 2] - 1.24) % 0.06 - 0.03) - 0.013, np.maximum(np.abs(p[:, 1] - 1.92) - 0.07, np.maximum(0.2 - np.abs(p[:, 0]), np.abs(p[:, 2] - 1.3) - 0.09))),
                  [-0.3, 1.8, 1.2], [0.3, 2.0, 1.4])
    m.add(muzzle.cut(drum(0.085, 1.0, 1.6, axis="z").move(y=1.95)).cut(gills), bone, "gun", cell=0.006, error=0.003, share=1.2, **more)
    top = plate([(-0.12, 1.2), (0.12, 1.2), (0.09, 1.4), (-0.09, 1.4)], 2.125, 2.155, 0.006, 0.01).turn("x", 0)
    top = Solid(lambda p, t=top: t(p[:, [0, 2, 1]]), [-0.12, 2.125, 1.2], [0.12, 2.155, 1.4])
    m.add(top, bone, "amber", cell=0.006, **more)
    m.add(ring(0.092, 0.02, 1.42, "z").move(y=1.95), bone, "neon", cell=0.006, glow=LINE, order=0.98, **more)


def _arms(m):
    arm, more = "*-Arm", {"piece": "arm_*"}
    x, y, z = SHOULDER
    pad = facets([((0, 1, 0), (0, 1.31, 0)), ((0, 0, 1), (0, 1, 0.29)), ((0, 0, -1), (0, 1, -0.37)), ((1, 0.3, 0), (1.5, 1.1, 0)), ((-1, 0, 0), (1.0, 1, 0)),
                  ((0.6, 1, 0), (1.4, 1.28, 0)), ((0, 1, 1), (0, 1.25, 0.24)), ((0, 1, -1), (0, 1.25, -0.32)), ((0, -1, 0), (0, 0.9, 0))],
                 0.02, [0.9, 0.85, -0.5], [1.7, 1.5, 0.45])
    m.pair(pad.grow(-0.012), arm, "iron", **more)
    front = plate([(1.1, 0.01), (1.1, 0.5), (1.6, 0.5), (1.6, 0.01)], 0.96, 1.8, corner=0.02, axis="x")
    back = plate([(1.1, -0.6), (1.1, -0.035), (1.6, -0.035), (1.6, -0.6)], 0.96, 1.8, corner=0.02, axis="x")
    for region, spots in ((front, [(1.05, 1.3, 0.05), (1.38, 1.3, 0.05), (1.05, 1.14, 0.33), (1.45, 1.14, 0.33)]),
                          (back, [(1.05, 1.3, -0.08), (1.38, 1.3, -0.08), (1.05, 1.14, -0.4), (1.45, 1.14, -0.4)])):
        armour = slab(pad, region, 0.045, edge=0.016)
        fine = seam(armour, region.grow(-0.05).cut(box(0.8, 1, 0.2, at=(1.24, 1.3, -0.01))))
        m.pair(armour, arm, "amber", relief=rivets(fine, spots, 0.012), share=1.1, **more)
    hub = lathe([(0, 0.965), (0.25, 0.965), (0.25, 1.5), (0.2, 1.53), (0.12, 1.53), (0.12, 1.565), (0, 1.565)], "x", 0.01).move(y=y, z=z)
    m.pair(hub, arm, "gun", **more)
    m.bolts(hub, circle(0.17, 8, "x", (1.8, y, z)), (-1, 0, 0), 0.022, arm, **more)
    # The upper arm goes down and forward, to the wrist.
    beam = box(0.24, 0.66, 0.2, 0.025, at=(x, 0.7, 0.0)).turn("x", -22, SHOULDER)
    m.pair(beam, arm, "iron", **more)
    for low, high in ((x + 0.085, x + 0.2), (x - 0.2, x - 0.085)):
        cheek = plate([(0.96, -0.02), (0.9, 0.17), (0.5, 0.36), (0.36, 0.33), (0.36, 0.2), (0.62, 0.03), (0.8, -0.1)], low, high, 0.012, 0.02, "x")
        inner = plate([(0.84, 0.03), (0.82, 0.13), (0.52, 0.28), (0.45, 0.25), (0.66, 0.1)], 1.0, 1.6, axis="x")
        m.pair(cheek, arm, "red", relief=seam(cheek, inner), **more)
    pistons(m, (1.17, 1.37), 0.062)
    m.rod([(x, 0.3, 0.1), (x, 0.24, 0.66)], 0.085, "*-ArmExtender", "gun", sides=10, ribs=(0.012, 0.05), **more)
    m.rod(curve([(1.05, 0.98, -0.22), (1.0, 0.78, -0.2), (1.02, 0.56, 0.02), (1.1, 0.42, 0.22)], 10), 0.032, arm, "rubber", ribs=(0.009, 0.026), **more)
    m.rod(curve([(1.44, 0.94, -0.24), (1.5, 0.74, -0.12), (1.46, 0.54, 0.08), (1.38, 0.42, 0.26)], 10), 0.026, arm, "rubber", ribs=(0.007, 0.022), **more)
    fist = facets([((0, 1, 0), (0, 0.44, 0)), ((0, -1, 0), (0, 0.03, 0)), ((0, 0.4, 1), (0, 0.25, 0.95)), ((0, 0, -1), (0, 0, 0.42)), ((1, 0.3, 0), (1.5, 0.25, 0)),
                   ((-1, 0.3, 0), (1.02, 0.25, 0)), ((0, 1, 1), (0, 0.4, 0.86))], 0.02, [0.8, -0.05, 0.3], [1.7, 0.6, 1.1])
    window = plate([(0.09, 0.5), (0.36, 0.5), (0.3, 0.78), (0.09, 0.84)], 0.8, 1.8, corner=0.02, axis="x")
    m.pair(fist, "*-Hand", "iron", relief=sink(sink(fist, window), window.grow(-0.045), -0.012), **more)
    knuckles = slab(fist, box(0.46, 0.4, 0.6, 0.0, at=(x, 0.4, 0.95)).cut(box(0.012, 1, 1, at=(1.17, 0.4, 1))).cut(box(0.012, 1, 1, at=(1.35, 0.4, 1))), 0.035, edge=0.012)
    m.pair(knuckles, "*-Hand", "amber", **more)
    m.pair(slab(fist, box(0.3, 0.2, 0.36, at=(1.55, 0.2, 0.66)), 0.03), "*-Hand", "red", **more)
    # What holds the shield to it.
    hinges(m)
    # Three claws that hold the floor.
    at, three = 1.08, [(0.18, 0, 0), (0.36, 0, 0)]
    claw = plate([(0.31, 0.9), (0.27, 1.05), (0.17, 1.17), (0.0, 1.3), (-0.02, 1.27), (0.05, 1.08), (0.06, 0.92)], at - 0.055, at + 0.055, 0.012, 0.004, "x")
    m.pair(claw, "*-Fingers", "steel", copies=three, **more)
    m.rod([(at - 0.075, 0.24, 0.98), (at + 0.075, 0.24, 0.98)], 0.07, "*-Fingers", "gun", sides=10, copies=three, **more)


def pistons(m, places, thick):
    """Those that push each arm, at these two x. From its shortest to its longest there is almost a meter while it walks, looks around or is
    hit: no rod is as long as that without coming out of one of the ends of its sleeve, so each one goes from bone to bone."""
    more = {"piece": "arm_*"}
    way = np.array([0.0, -0.34, 0.185]) / np.hypot(0.34, 0.185)
    for side, x in zip((2, 1), places):
        sleeve, rod = "*-PistonArm%da" % side, "*-PistonArm%db" % side
        mouth = np.array([x, 0.68, 0.545])
        m.rod(np.array([(x, 1.02, 0.36), (x, 0.97, 0.386), (x, 0.7, 0.533), mouth]), np.array([thick, thick, thick, 0.05]), sleeve, "gun",
              sides=10, ribs=(0.004, 0.11), **more)
        m.rod([mouth - way * 0.02, mouth + way * 0.17, mouth + way * 0.175, mouth + way * 0.2], np.array([0.041, 0.041, 0.047, 0.047]), sleeve, "gun", sides=10, **more)
        m.link([mouth - way * 0.22, (x, 0.42, 0.685)], 0.03, sleeve, rod, 1, "steel", **more)
        m.rod([(x - 0.05, 0.42, 0.685), (x + 0.05, 0.42, 0.685)], 0.055, rod, "gun", sides=10, **more)


def hinges(m):
    """What holds each shield to its hand: two hoses, as there are up to 0.4 m between both when it looks around."""
    for x in (0.985, 1.535):
        m.rod([(x, 0.2, 0.62), (x, 0.4, 0.646), (x, 0.405, 0.647), (x, 0.44, 0.652)], np.array([0.05, 0.05, 0.062, 0.062]), "*-Hand", "gun", sides=10, piece="arm_*")
        m.link([(x, 0.38, 0.643), (x, 0.45, 0.653), (x, 0.62, 0.697), (x, 0.68, 0.716)], np.array([0.048, 0.046, 0.046, 0.044]), "*-Hand", "*-Shield", 2, "rubber",
               sides=10, ribs=(0.011, 0.03), piece="arm_*")
        m.rod([(x, 0.61, 0.694), (x, 0.65, 0.707), (x, 0.655, 0.708), (x, 0.82, 0.76)], np.array([0.06, 0.06, 0.03, 0.03]), "*-Shield", "gun", sides=10, piece="shield_*")


def _shields(m):
    bone, more = "*-Shield", {"piece": "shield_*"}
    outer = [(1.2, 0.3), (1.5, 0.5), (1.72, 1.0), (1.82, 1.62), (1.7, 2.2), (1.42, 2.52), (1.3, 2.2), (0.98, 2.02), (0.86, 1.5), (0.84, 0.9), (0.96, 0.5)]
    middle = np.mean(outer, axis=0)

    def smaller(by):
        return [tuple(middle + (np.array(p) - middle) * by) for p in outer]

    def behind(p):
        """How far back it is because of its fold, that is round: a sharp one would be worn as an edge, in a straight line down all of its
        plates."""
        return 0.42 * np.sqrt((p[:, 0] - 1.3) ** 2 + 0.03 ** 2)

    def bent(solid):
        """As the bow of a ship: it throws to the sides what hits it."""
        return solid.bend(lambda p: np.column_stack([p[:, 0], p[:, 1], p[:, 2] + behind(p)]), 0.3)

    def spots(points, z):
        p = np.asarray(points, float)
        return np.column_stack([p, z - behind(p)])
    back = plate(outer, 0.93, 0.99, 0.014, 0.03)
    # The line of light runs in a channel, between the frame and the plates.
    channel = plate(smaller(0.905), 0.9, 1.1, 0.0, 0.02) - plate(smaller(0.86), 0.8, 1.2, 0.0, 0.02)
    frame = plate(outer, 0.97, 1.025, 0.014, 0.03).cut(plate(smaller(0.905), 0.9, 1.1, 0.0, 0.02), 0.006)
    m.pair(bent(back), bone, "iron", relief=bent(seam(back, plate(smaller(0.55), 0.8, 1.2))), **more)
    m.pair(bent(frame), bone, "iron", relief=rivets(bent(frame), spots(along(smaller(0.952), 0.17), 1.02), 0.013), share=2.0, **more)
    m.pair(bent(plate(outer, 0.98, 1.003) & channel), bone, "neon", cell=0.006, glow=LINE, order=LINES, **more)

    def tilted(at, high, wide=3.0):
        """A strip across it, that rises outwards."""
        return box(wide, high, 1, at=(1.3, at, 1.0)).turn("z", 24, (1.3, at, 1.0))
    body = plate(smaller(0.835), 0.96, 1.05, 0.016, 0.015)
    whole = plate(smaller(0.835), 0.5, 1.5, 0.0, 0.015)
    m.pair(bent(plate(smaller(0.82), 0.95, 1.004)), bone, "iron", **more)
    # Three slits below, and three stripes above.
    gills = tilted(0.72, 0.026, wide=0.3) | tilted(0.66, 0.026, wide=0.3) | tilted(0.6, 0.026, wide=0.26)
    stripes = [(tilted(1.87 + 0.055 * k, 0.03, wide=0.15).move(x=0.2), COATS["bone"]) for k in range(3)]
    top, low, band = box(3, 1.6, 1, at=(1.3, 2.555, 1)).turn("z", 24, (1.3, 1.755, 1)), box(3, 1.6, 1, at=(1.3, 0.185, 1)).turn("z", 24, (1.3, 0.985, 1)), tilted(1.37, 0.7)
    for region, middle_of, dots in ((top, 0.62, [(1.05, 1.76), (1.6, 2.0), (1.41, 2.24), (1.6, 1.98)]), (low, 0.62, [(1.02, 0.8), (1.02, 0.62), (1.5, 0.75), (1.55, 0.98)])):
        armour = body & region
        fine = seam(armour, plate(smaller(0.7), 0.5, 1.5) & region.grow(-0.07))
        if region is low:
            fine = sink(fine, gills, 0.018, 0.005)
        m.pair(bent(armour), bone, "amber", cell=0.007, relief=rivets(bent(fine), spots(dots, 1.05), 0.013), share=1.2, marks=stripes if region is top else (), **more)
    # In the middle, a sunk plate with a boss that takes the blows.
    sunk = plate(smaller(0.835), 0.957, 1.022, 0.01, 0.015) & band.grow(-0.012)
    m.pair(bent(sunk), bone, "gun", cell=0.007, relief=bent(seam(sunk, whole.grow(-0.06) & band.grow(-0.075), 0.02)), share=2.2, **more)
    outline = [(1.12, 1.08), (1.36, 1.14), (1.5, 1.38), (1.5, 1.62), (1.4, 1.72), (1.2, 1.62), (1.07, 1.4)]
    boss, ample = plate(outline, 0.98, 1.095, 0.022, 0.02), plate(outline, 0.5, 1.5, 0.0, 0.02)
    # Around it, a collar of bare steel in two halves; and on each side, one more plate with its window.
    halves = box(3, 0.05, 1, at=(1.29, 1.4, 1)).turn("z", 24, (1.29, 1.4, 1))
    collar = Solid(lambda p: np.maximum(soft_max(ample(p) - 0.062, p[:, 2] - 1.066, 0.014), np.maximum(0.98 - p[:, 2], 0.012 - ample(p))),
                   ample.low * [1, 1, 0] + [-0.07, -0.07, 0.98], ample.high * [1, 1, 0] + [0.07, 0.07, 1.066]).cut(halves, 0.006)
    m.pair(bent(collar), bone, "bright", cell=0.006, relief=rivets(bent(collar), spots([(1.12, 1.02), (1.03, 1.45), (1.2, 1.67), (1.44, 1.755), (1.54, 1.38), (1.42, 1.15)], 1.066), 0.011), **more)
    wings = (whole.grow(-0.035) & band.grow(-0.035)).cut(ample.grow(0.085), 0.01).keep(plate(smaller(0.9), 0.98, 1.044), 0.012)
    m.pair(bent(wings), bone, "iron", cell=0.007, relief=bent(sink(wings, Solid(lambda p: np.maximum(whole(p) + 0.08, np.maximum(band(p) + 0.09, 0.14 - ample(p))), whole.low, whole.high), 0.014)),
           share=2.0, **more)
    m.pair(bent(boss), bone, "red", cell=0.007, relief=bent(seam(boss, plate([(1.17, 1.16), (1.34, 1.2), (1.44, 1.4), (1.44, 1.58), (1.38, 1.64), (1.22, 1.56), (1.13, 1.38)], 0.8, 1.2))),
           share=1.2, **more)
    m.bolts(bent(boss), [(1.21, 1.24, 1.3), (1.21, 1.5, 1.3), (1.4, 1.32, 1.3), (1.4, 1.58, 1.3)], (0, 0, -1), 0.026, bone, **more)
    m.bolts(bent(body), [(1.0, 0.72, 1.3), (1.42, 2.28, 1.3)], (0, 0, -1), 0.028, bone, **more)
    # A handle, for the cranes.
    lug = box(0.05, 0.11, 0.09, 0.012, at=(1.1, 1.877, 0.99)).turn("z", 24, (1.1, 1.877, 0.99))
    m.pair(lug, bone, "gun", cell=0.006, **more)
    m.pair(lug.move(0.24, 0.106, 0.065), bone, "gun", cell=0.006, **more)
    m.rod([(1.06, 1.859, 1.012), (1.38, 2.001, 1.098)], 0.026, bone, "steel", **more)
    # Clamps over its frame.
    for clamp in (box(0.12, 0.15, 0.1, 0.014, at=(1.775, 1.5, 1.0)).turn("z", -8, (1.775, 1.5, 1.0)), box(0.12, 0.15, 0.1, 0.014, at=(0.872, 1.42, 1.0)).turn("z", -6, (0.872, 1.42, 1.0)),
                  box(0.12, 0.15, 0.1, 0.014, at=(1.59, 0.74, 1.0)).turn("z", -24, (1.59, 0.74, 1.0))):
        m.pair(bent(clamp), bone, "gun", cell=0.006, **more)
        middle_x, middle_y, _ = (clamp.low + clamp.high) / 2.0
        m.bolts(bent(clamp), [(middle_x, middle_y, 1.3)], (0, 0, -1), 0.026, bone, **more)
    # What carries it, seen from behind.
    for region in (top, low):
        lid = plate(smaller(0.66), 0.88, 0.94, 0.012, 0.015) & region.grow(-0.02)
        m.pair(bent(lid), bone, "red", relief=bent(seam(lid, plate(smaller(0.55), 0.5, 1.5) & region.grow(-0.07))), **more)
    m.pair(box(0.07, 1.25, 0.12, 0.014, at=(1.12, 1.35, 0.87)), bone, "gun", copies=[(0.36, 0, 0)], **more)
    m.pair(box(0.46, 0.08, 0.09, 0.014, at=(1.3, 0.95, 0.85)), bone, "iron", copies=[(0, 0.45, 0), (0, 0.9, 0)], **more)
    mount = box(0.36, 0.3, 0.24, 0.03, at=(1.28, 0.68, 0.8))
    m.pair(mount, bone, "red", relief=seam(mount, box(0.22, 1, 1, at=(1.28, 0.68, 0.8))), **more)
    m.rod([(1.06, 0.7, 0.74), (1.5, 0.7, 0.74)], 0.085, bone, "gun", sides=12, **more)
    for at, to in ((1.2, 1.14), (1.38, 1.46)):
        m.rod([(at, 0.74, 0.72), (to, 1.22, 0.76)], 0.045, bone, "gun", sides=10, **more)
        m.rod([(to, 1.2, 0.757), (to, 1.68, 0.8)], 0.026, bone, "steel", **more)


def _legs(m):
    leg, more = "*-Leg", {"piece": "leg_*"}
    x, y, z = KNEE
    thigh = facets([((0, 0.6, 1), (0, 1.0, -0.68)), ((0, 1, -0.75), (0, 0.98, -0.95)), ((0, -1, -0.1), (0, 0.56, -1.0)), ((0, 0, -1), (0, 0, -1.42)),
                    ((1, 0, 0), (0.82, 0, 0)), ((-1, 0, 0), (0.56, 0, 0)), ((0, -0.6, 1), (0, 0.62, -0.66))], 0.022, [0.45, 0.4, -1.55], [0.98, 1.2, -0.5])
    m.pair(thigh, leg, "iron", relief=seam(thigh, box(1, 0.16, 3, at=(x, 0.7, 0))), **more)
    region = box(0.34, 0.5, 0.44, 0.0, at=(0.69, 0.98, -1.12)).turn("x", 32, (0.69, 0.9, -1.0))
    armour = slab(thigh, region, 0.045, edge=0.014)
    m.pair(armour, leg, "amber", relief=rivets(seam(armour, region.grow(-0.045)), [(0.6, 0.98, -1.0), (0.78, 0.98, -1.0), (0.6, 0.83, -1.3), (0.78, 0.83, -1.3)], 0.011), **more)
    hub = lathe([(0, 0.5), (0.16, 0.5), (0.16, 0.86), (0.13, 0.89), (0.07, 0.89), (0.07, 0.92), (0, 0.92)], "x", 0.008).move(y=y, z=z)
    m.pair(hub, leg, "gun", **more)
    m.bolts(hub, circle(0.1, 6, "x", (1.2, y, z)), (-1, 0, 0), 0.019, leg, **more)
    shin = plate([(0.72, -1.14), (0.62, -1.02), (0.34, -1.28), (0.4, -1.46), (0.62, -1.42)], 0.59, 0.75, 0.012, 0.02, "x")
    m.pair(shin, "*-LowerLeg", "gun", **more)
    foot = plate([(0.66, -1.4), (0.6, -1.32), (0.14, -1.24), (0.0, -1.2), (0.0, -1.52), (0.1, -1.56)], 0.58, 0.76, 0.014, 0.015, "x")
    window = plate([(0.52, -1.36), (0.24, -1.31), (0.2, -1.47), (0.5, -1.45)], 0.3, 1.0, corner=0.015, axis="x")
    m.pair(foot, "*-RearFoot", "gun", relief=sink(foot, window, 0.014), marks=[(box(3, 0.15, 3, at=(0, 0.05, -1.4)), COATS["steel"])], **more)
    m.rod([(0.56, 0.5, -1.36), (0.78, 0.5, -1.36)], 0.075, "*-LowerLeg", "gun", sides=12, **more)
    outline = [(0.95, -1.4), (0.86, -1.32), (0.3, -1.52), (0.28, -1.6), (0.62, -1.68)]
    guard = plate(outline, 0.55, 0.79, 0.016, 0.015, "x")
    pocket = plate([(0.8, -1.43), (0.45, -1.535), (0.42, -1.6), (0.62, -1.63), (0.78, -1.56)], 0.3, 1.0, corner=0.01, axis="x")
    guard = guard.cut(pocket.cut(box(0.17, 3, 5, at=(0.67, 0, 0))), 0.006)
    m.pair(guard, "*-RearLegGuard", "red", relief=rivets(seam(guard, pocket.grow(0.03)), [(0.8, 0.88, -1.4), (0.8, 0.36, -1.56)], 0.012), **more)
    # What pushes the leg: two bars on its sides.
    m.rod([(0.53, 0.88, -1.04), (0.53, 0.72, -1.24)], 0.042, leg, "gun", sides=10, copies=[(0.32, 0, 0)], **more)
    m.rod([(0.53, 0.74, -1.215), (0.53, 0.5, -1.42)], 0.024, "*-LowerLeg", "steel", copies=[(0.32, 0, 0)], **more)
    m.rod(curve([(0.88, 0.94, -0.74), (0.95, 0.82, -0.9), (0.92, 0.66, -1.06), (0.8, 0.58, -1.16)], 8), 0.026, leg, "rubber", ribs=(0.007, 0.022), **more)
