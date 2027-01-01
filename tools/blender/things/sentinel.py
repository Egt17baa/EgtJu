"""The sentinel, the robot that walks: a beast of dark machinery under round plates of amber paint, that carries two shields
as the bows of a ship. It looks to +z, its left is +x and the floor is y = 0, as in the robot of the Godot TPS demo, whose skeleton
moves it. Of what is on both sides, only the left one is here."""
import numpy as np

from ..model import Model, between, blend
from ..shapes import (bolts, box, counterclockwise, curve, drum, facets, inlay, is_fine, lathe, offset, plate, prism, ring, rod, sides, slab, tube)
from .machinery import along, hose, line, pad, piston, screws, tears

#: The orders of its lights. Those of the cannon go from 0, at its breech, to 1: how far its charge has got.
LINES, EYES, FUEL = 1.5, 2.5, 3.5
LINE = 2.4
SHOULDER = (1.26, 1.03, 0.0)
KNEE = (0.67, 0.78, -0.83)


def build(only=()):
    m = Model(2.0, 1.8)
    for make in (_trunk, _head, _rear, _cannon, arms, _shields, legs, _tears):
        if not only or make.__name__.strip("_") in only:
            make(m)
    return m


def _trunk(m):
    planes = [((0, 1, -0.24), (0, 1.6, 0)), ((0, -1, 0.3), (0, 0.5, 0)), ((0, 1.1, 1), (0, 1.47, 0.62)), ((0, -1.1, 1), (0, 0.66, 0.78)),
              ((0, 0.3, -1), (0, 1.0, -0.8)), ((0, 0, 1), (0, 1, 0.72)),
              *sides(((0.62, 0.1, 1), (0, 1.1, 1.0)), ((1, 0.25, 0.1), (0.8, 1.1, 0)), ((1, -0.6, 0.1), (0.76, 0.75, 0)),
                     ((1, 1.2, 0), (0.6, 1.5, 0)), ((1, 0, -0.8), (0.6, 1.0, -0.7)))]

    def shell(g=0.0):
        return facets(planes, g).round(0.07 + g * 0.5, 5)
    vent = [(0.8, -0.64), (1.1, -0.62), (1.1, -0.36), (0.8, -0.36)]
    m.part("hull", "Body", piece="body", error=0.005, share=0.5)
    hole = prism(vent, 0.3, 1.2, "x", 0.02) - shell(-0.15)
    hull = shell(-0.045) - [hole, hole.mirror()]
    if is_fine():
        hull = hull - [slab(lambda g: shell(g - 0.045), "y", y, 0.012, 0.012) for y in (0.80, 1.05)]
    m.add(hull, "graphite")
    # Under it: a compressor, its pipes and its ribs.
    at = (0.0, 0.53, 0.36)
    m.add(lathe([(0, -0.44), (0.15, -0.44), (0.18, -0.4), (0.18, 0.4), (0.15, 0.44), (0, 0.44)], "x", 72, at), "gun")
    m.fine(lambda: [ring(0.182, 0.010, "x", (x, at[1], at[2])) for x in np.linspace(-0.26, 0.26, 9)], "steel")
    m.add([lathe([(0, s * 0.3), (0.21, s * 0.3), (0.21, s * 0.36), (0, s * 0.36)], "x", 72, at) for s in (1, -1)], "scarlet")

    m.part("ribs", "Body", True, piece="body", share=0.7)
    for k in range(4):
        slat = box(0.16, 0.02, 0.3, at=(0.7, 0.85 + 0.07 * k, -0.49)).turn("z", -38, (0.7, 0.85 + 0.07 * k, 0)).turn("y", 20, (0.7, 0.85, -0.49))
        m.add(slat, "steel")
    m.add(hose([(0.3, 0.52, 0.3), (0.34, 0.47, 0.1), (0.32, 0.5, -0.25), (0.26, 0.62, -0.55)], 0.038), "rubber")
    m.add(tube(curve([(0.14, 0.52, 0.3), (0.16, 0.49, 0.0), (0.12, 0.56, -0.4)]), 0.024), "copper")

    # Three round plates on each side of its back.
    m.part("back", "Body", True, piece="body", share=0.8, error=0.0025)
    for k, (low, high) in enumerate(((-0.6, -0.235), (-0.19, 0.135), (0.18, 0.48))):
        region = [(1.2, low - 0.02), (1.2, high - 0.02), (2.2, high + 0.24), (2.2, low + 0.24)]
        paint = pad(shell, region, "x", 0.09, 1.2, 0.055, 0.02, 0.03)
        if is_fine():
            paint = paint - (line(region, "x", 0.05, 1.3, 0.055) - shell(0.045))
        # One stripe of ivory across each one, near the spine.
        band = box(0.09, 3.0, 3.0, at=(0.27, 1.5, 0.0))
        m.add(paint - band, "saffron")
        m.add(paint & band, "ivory")
        m.fine(lambda: bolts(paint, [(3.0, 1.25, low + 0.05), (3.0, 1.25, high - 0.05)], (-1, 0, 0), 0.013), "steel")
        m.fine(lambda: bolts(paint, [(0.62, 3.0, low + 0.13), (0.62, 3.0, high + 0.0)], (0, -1, 0), 0.013), "steel")
    m.part("flank", "Body", True, piece="body", error=0.0025)
    chest = [(0.8, 0.33), (1.145, 0.36), (1.145, 0.66), (0.96, 0.8), (0.8, 0.8)]
    paint = pad(shell, chest, "x", 0.15, 1.5, 0.05, 0.018, 0.02)
    if is_fine():
        paint = paint - (line(chest, "x", 0.1, 1.6, 0.045) - shell(0.04))
    m.add(paint, "scarlet")
    m.fine(lambda: bolts(paint, [(3.0, 0.835, 0.40), (3.0, 1.105, 0.42), (3.0, 0.835, 0.6)], (-1, 0, 0), 0.013), "steel")
    frame = [(0.755, -0.7), (1.145, -0.68), (1.145, -0.315), (0.755, -0.315)]
    m.add(pad(shell, frame, "x", 0.3, 1.5, 0.045, 0.016, 0.02, holes=[prism(vent, 0.2, 1.6, "x", 0.02, 0.008)]), "scarlet")
    # Over its neck, what lets the heat out.
    grate = [(0.04, 1.2), (0.52, 1.2), (0.43, 1.45), (0.04, 1.45)]
    lid = pad(shell, grate, "z", 0.4, 1.2, 0.04, 0.014, 0.015)
    if is_fine():
        lid = lid - [prism([(0.075, y), (0.44, y), (0.43, y + 0.02), (0.075, y + 0.02)], 0.3, 1.3, corner=0.009) - shell(0.02) for y in (1.235, 1.278, 1.321, 1.364, 1.407)]
    m.add(lid, "gun")
    # Its spine: a channel with a line of light between two rails.
    m.part("spine", "Body", piece="body", share=0.8)
    for s in (1, -1):
        m.add(inlay(shell, box(0.045, 1.4, 1.0, at=(s * 0.062, 1.6, -0.12)), -0.05, 0.03), "gun")
    m.lamp(inlay(shell, box(0.066, 1.0, 0.92, at=(0, 1.6, -0.16)), -0.05, 0.018), LINE, LINES)
    # What its arms turn in.
    m.part("socket", "Body", True, piece="body")
    hub = lathe([(0, 0.6), (0.29, 0.6), (0.29, 0.83), (0.275, 0.86), (0.24, 0.88), (0.17, 0.88), (0.17, 1.02), (0, 1.02)], "x", 96, (0, 1.03, 0))
    m.add(hub, "gun")
    m.add(lathe([(0.20, 0.86), (0.27, 0.86), (0.262, 0.892), (0.208, 0.892)], "x", 96, (0, 1.03, 0)), "steel")
    m.fine(lambda: screws((0.892, 1.03, 0), "x", 12, 0.235, 0.014), "gun")


def _head(m):
    """Thrust forward on a neck of rubber: two slits under a heavy brow, and a jaw that breathes through hoses."""
    planes = [((0, 1, 0.3), (0, 1.275, 1.05)), ((0, -1, 0.3), (0, 0.78, 1.05)), ((0, 0.6, 1), (0, 1.03, 1.33)), ((0, -0.75, 1), (0, 0.98, 1.33)), ((0, 0, -1), (0, 1, 0.86)),
              *sides(((1, 0.1, 0.45), (0.41, 1, 1.0)), ((1, -0.7, 0.2), (0.4, 0.84, 1.0)), ((1, 1.2, 0.2), (0.36, 1.24, 1.0)))]

    def skull(g=0.0):
        return facets(planes, g).round(0.05 + g * 0.5, 5)
    m.part("skull", "Body", piece="body", share=1.6, error=0.0022)
    slit = [(0.035, 0.975), (0.33, 1.082), (0.36, 1.165), (0.05, 1.07)]
    cut = prism(slit, 0.9, 1.6, corner=0.01) - skull(-0.06)
    m.add(skull() - [cut, cut.mirror()], "graphite")
    for s in (1, -1):
        shape = prism([(s * x, y) for x, y in slit], 0.9, 1.6, corner=0.01, grow=0.006)
        m.lamp(inlay(skull, shape, -0.09, -0.012), 2.6, EYES, error=0.0016)
    m.add(lathe([(0, 0.62), (0.30, 0.62), (0.30, 0.90), (0, 0.90)], "z", 72, (0, 1.0, 0)) if not is_fine() else
          hose([(0, 1.0, 0.62), (0, 1.0, 0.90)], 0.33, 0.062, 0.05), "rubber")
    # A crest between the eyes, that comes down as a beak.
    beak = [((0, 0.5, 1), (0, 1.02, 1.385)), ((0, -0.6, 1), (0, 0.98, 1.385)), ((0, 1, 0), (0, 1.12, 1)), ((0, -1, 0), (0, 0.82, 1)), ((0, 0, -1), (0, 1, 1.1)),
            *sides(((1, 0, 0.3), (0.040, 1, 1.35)))]
    m.add(facets(beak).round(0.012), "ivory")
    m.part("face", "Body", True, piece="body", share=1.4, error=0.0022)
    brow = [(0.05, 1.095), (0.2, 1.145), (0.52, 1.23), (0.52, 1.5), (0.05, 1.5)]
    cowl = pad(skull, brow, "z", 0.84, 1.6, 0.062, 0.018, 0.012)
    if is_fine():
        cowl = cowl - (line(brow, "z", 0.8, 1.7, 0.05) - skull(0.05))
    m.add(cowl, "saffron")
    m.add(pad(skull, [(-0.045, 1.09), (0.045, 1.09), (0.045, 1.6), (-0.045, 1.6)], "z", 0.84, 1.6, 0.07, 0.014, 0.012) & box(1, 3, 3, at=(0.5, 1, 1)), "ivory")
    cheek = [(0.075, 0.935), (0.33, 1.030), (0.5, 1.06), (0.5, 0.83), (0.26, 0.81), (0.12, 0.86)]
    guard = pad(skull, cheek, "z", 0.88, 1.6, 0.045, 0.015, 0.012)
    m.add(guard, "scarlet")
    m.fine(lambda: bolts(cowl, [(0.12, 1.16, 3), (0.32, 1.225, 3)], (0, 0, -1), 0.011) + bolts(guard, [(0.15, 0.90, 3), (0.32, 0.98, 3)], (0, 0, -1), 0.010), "steel")
    m.part("jaw", "Body", piece="body", share=1.5)
    chin = [((0, 1, 0), (0, 0.835, 1)), ((0, -1, 0.2), (0, 0.655, 1.1)), ((0, 0.1, 1), (0, 0.75, 1.28)), ((0, 0, -1), (0, 1, 0.88)), ((0, -0.8, 1), (0, 0.69, 1.26)),
            *sides(((1, 0, 0.5), (0.2, 0.7, 1.15)))]
    jaw = facets(chin).round(0.022)
    if is_fine():
        jaw = jaw - [box(0.024, 0.09, 0.1, at=(x, 0.755, 1.28), corner=0.01) for x in (-0.09, -0.045, 0, 0.045, 0.09)]
    m.add(jaw, "steel")
    m.add(facets(chin, -0.03), "rubber")
    # What it breathes through, and what moves its neck.
    m.part("breath", "Body", True, piece="body", share=0.7, error=0.0035)
    breath = curve([(0.2, 0.735, 1.16), (0.36, 0.68, 1.15), (0.5, 0.72, 0.98), (0.52, 0.84, 0.76), (0.44, 0.9, 0.62)], 24)
    m.add(hose([(0.2, 0.735, 1.16), (0.36, 0.68, 1.15), (0.5, 0.72, 0.98), (0.52, 0.84, 0.76), (0.44, 0.9, 0.62)], 0.045), "rubber")
    m.add([rod(breath[0], breath[len(breath) // 6], 0.056), rod(breath[-len(breath) // 4], breath[-1], 0.057)], "copper")
    case, bar = piston((0.25, 1.44, 0.56), (0.18, 1.24, 1.0), 0.044, 0.024)
    m.add(case, "gun")
    m.add(bar, "steel")


def _rear(m):
    """Its weak side: the fuel, behind glass, with nothing in front."""
    planes = [((0, 1, 0.1), (0, 1.12, -0.7)), ((0, -1, 0), (0, 0.55, 0)), ((0, 0, -1), (0, 0.8, -0.93)), ((0, 0, 1), (0, 0.8, -0.35)), *sides(((1, 0.2, -0.2), (0.46, 0.85, -0.7)))]

    def hips(g=0.0):
        return facets(planes, g).round(0.05 + 0.5 * g, 4)
    m.part("hips", "Bone.001", piece="body", share=0.4, error=0.004)
    m.add(hips(), "graphite")
    m.part("hip", "Bone.001", True, piece="body", share=0.9)
    cover = pad(hips, [(0.27, 0.63), (0.6, 0.63), (0.6, 1.07), (0.27, 1.07)], "z", -1.4, -0.63, 0.04, 0.014, 0.03)
    m.add(cover, "scarlet")
    m.fine(lambda: bolts(cover, [(0.32, 0.68, -3), (0.32, 1.02, -3), (0.44, 0.68, -3), (0.42, 1.02, -3)], (0, 0, 1), 0.013), "steel")
    m.add(drum(0.14, 0.3, 0.57, "x", 60, (0, KNEE[1], KNEE[2]), 0.02), "gun")
    # Two exhausts, up and back.
    m.part("exhaust", "Body", True, piece="body", share=0.8)
    spout = lathe([(0.0, 0.0), (0.085, 0.0), (0.085, 0.24), (0.102, 0.25), (0.102, 0.36), (0.075, 0.37), (0.07, 0.2), (0.0, 0.2)], "z", 60)
    m.add(spout.turn("y", 180).turn("x", 28).turn("y", -16).move(0.34, 1.14, -0.66), "steel")
    m.add(ring(0.088, 0.014, "z", (0, 0, 0.12)).turn("y", 180).turn("x", 28).turn("y", -16).move(0.34, 1.14, -0.66), "copper")

    def upright(solid):
        return solid.turn("x", 8, (0, 1.0, -1.1)).move(z=-1.12)
    m.part("tank", "FuelTank", piece="tank", error=0.0035)
    for low, high in ((0.6, 0.77), (1.35, 1.52)):
        cap = lathe([(0, low), (0.17, low), (0.235, low + 0.02), (0.25, low + 0.05), (0.25, high - 0.05), (0.235, high - 0.02), (0.17, high), (0, high)], "y", 96)
        if is_fine():
            cap = cap - [box(0.03, 0.07, 0.03, at=(0, (low + high) / 2, 0.252)).turn("y", a) for a in range(0, 360, 20)]
        m.add(upright(cap), "gun")
    m.add(upright(lathe([(0.17, 1.02), (0.235, 1.02), (0.235, 1.10), (0.17, 1.10)], "y", 96)), "steel")
    for angle in (45.0, 135.0, 225.0, 315.0):
        m.add(upright(plate([(-0.03, 0.73), (0.03, 0.73), (0.03, 1.39), (-0.03, 1.39)], 0.20, 0.25, "z", 0.0, 0.012).turn("y", angle)), "scarlet")
        m.add(upright(box(0.11, 0.09, 0.05, at=(0, 1.06, 0.245), corner=0.01).turn("y", angle)), "gun")
    m.lamp(upright(drum(0.198, 0.72, 1.4, "y", 40)), 1.7, FUEL)
    # Clamps that hold it to the hips, and the hoses that it feeds.
    for y in (0.74, 1.3):
        m.add([box(0.09, 0.09, 0.32, at=(s * 0.225, y, -0.98), corner=0.01) for s in (1, -1)], "graphite")
    m.add(box(0.3, 0.14, 0.24, at=(0, 0.78, -0.95), corner=0.02), "graphite")
    m.part("feed", "FuelTank", True, piece="tank", share=0.6, error=0.0035)
    top = [*_upright([(0.09, 1.48, -0.02), (0.13, 1.62, 0.02)]), (0.27, 1.52, -0.84), (0.34, 1.34, -0.64)]
    m.add(hose(top, 0.038, 0.03, 0.01), "rubber")
    m.add(rod(*_upright([(0.085, 1.48, -0.02), (0.105, 1.58, 0.0)]), 0.052), "copper")
    m.add(hose([*_upright([(0.12, 0.64, 0), (0.2, 0.54, 0.06)]), (0.33, 0.46, -0.98), (0.4, 0.62, -0.86)], 0.032, 0.026), "rubber")


def _upright(points):
    """Where those of the tank are, once it leans."""
    p = np.asarray(points, float) - [0, 1.0, -1.1]
    a = np.radians(8)
    return np.column_stack([p[:, 0], p[:, 1] * np.cos(a) - p[:, 2] * np.sin(a), p[:, 1] * np.sin(a) + p[:, 2] * np.cos(a)]) + [0, 1.0, -2.22]


def _cannon(m):
    """Two rails with coils between them, that light up one after the other, and what takes their recoil."""
    m.part("turntable", "Body", piece="body", share=0.8)
    base = lathe([(0, 1.48), (0.46, 1.48), (0.46, 1.60), (0.44, 1.635), (0.40, 1.65), (0.34, 1.65), (0.34, 1.72), (0, 1.72)], "y", 120, (0, 0, -0.12))
    m.add(base, "gun")
    m.add(lathe([(0.35, 1.64), (0.385, 1.64), (0.38, 1.672), (0.355, 1.672)], "y", 120, (0, 0, -0.12)), "copper")
    m.fine(lambda: screws((0, 1.645, -0.12), "y", 16, 0.42, 0.014), "steel")

    m.part("breech", "Cannon-TrackTurret", piece="cannon", share=0.8)
    m.add(box(0.44, 0.22, 0.3, at=(0, 1.86, -0.5), corner=0.03).round(0.02), "gun")
    m.add([box(0.36, 0.13, 0.022, at=(0, 2.0, -0.6 + 0.055 * k), corner=0.02) for k in range(5)], "steel")
    m.part("cheek", "Cannon-TrackTurret", True, piece="cannon", share=1.4)
    outline = [(1.68, -0.5), (1.68, 0.28), (1.88, 0.34), (2.06, 0.26), (2.12, -0.05), (2.0, -0.62), (1.8, -0.66)]
    m.add(plate(outline, 0.21, 0.32, "x", 0.03, 0.02), "graphite")
    lid = [(1.78, -0.56), (1.78, 0.02), (1.97, 0.08), (2.05, -0.04), (1.965, -0.56)]
    cover = plate(lid, 0.30, 0.372, "x", 0.02, 0.018)
    if is_fine():
        cover = cover - [prism([(1.83, z), (1.83, z + 0.028), (1.92, z + 0.028), (1.92, z)], 0.352, 0.5, "x", 0.012) for z in (-0.47, -0.41, -0.35, -0.29)]
    m.add(cover, "saffron")
    m.fine(lambda: bolts(cover, [(2, 1.81, -0.02), (2, 1.96, 0.02), (2, 1.945, -0.53)], (-1, 0, 0), 0.013), "steel")
    m.add(lathe([(0, 0.3), (0.105, 0.3), (0.105, 0.37), (0.085, 0.385), (0.05, 0.385), (0.05, 0.4), (0, 0.4)], "x", 60, (0, 1.94, 0.19)), "steel")
    m.fine(lambda: screws((0.385, 1.94, 0.19), "x", 6, 0.068, 0.010), "gun")
    m.add(hose([(0.2, 1.84, -0.62), (0.36, 1.8, -0.74), (0.42, 1.68, -0.62), (0.4, 1.6, -0.42)], 0.033, 0.028), "rubber")

    m.part("cradle", "Cannon_TrackElevation", piece="cannon", share=0.6)
    m.add(box(0.4, 0.24, 0.46, at=(0, 1.94, 0.02), corner=0.03), "graphite")
    # Its brakes: the cylinders stay, and the bars go back with the rails.
    m.part("brake", "Cannon_TrackElevation", True, piece="cannon", share=0.6)
    for y in (1.87, 2.03):
        m.add(tube([(0.245, y, 0.1), (0.245, y, 0.62), (0.245, y, 0.64)], [0.05, 0.05, 0.04], 24), "gun")
        m.fine(lambda: [ring(0.05, 0.006, "z", (0.245, y, z)) for z in (0.3, 0.42, 0.58)], "copper")
    m.part("recoil", "CannonAnimRecoil", True, piece="cannon")
    m.add([rod((0.245, y, 0.62), (0.245, y, 1.0), 0.026) for y in (1.87, 2.03)], "steel")
    m.add(plate([(0.16, 1.81), (0.29, 1.81), (0.29, 2.09), (0.16, 2.09)], 0.965, 1.035, "z", 0.02, 0.012, 0.012), "scarlet")
    rail = [(1.82, 0.2), (1.82, 1.3), (1.88, 1.46), (2.03, 1.46), (2.08, 1.34), (2.08, 0.2)]
    m.add(plate(rail, 0.105, 0.185, "x", 0.012, 0.014, 0.01), "ivory")
    m.fine(lambda: [one for z in (0.7, 0.82, 1.12, 1.24) for one in bolts(plate(rail, 0.105, 0.185, "x", 0.012, 0.014), [(2, 1.85, z), (2, 2.05, z)], (-1, 0, 0), 0.010)], "steel")
    m.lamp(prism([(1.925, 0.3), (1.925, 1.4), (1.972, 1.4), (1.972, 0.3)], 0.15, 0.193, "x", 0.01), LINE, lambda p: np.clip((p[:, 2] - 0.3) / 1.1, 0.0, 1.0))
    m.part("barrel", "CannonAnimRecoil", piece="cannon")
    m.add(drum(0.05, 0.2, 1.22, "z", 40, (0, 1.95, 0)), "steel")
    for z in (0.46, 0.66, 0.86, 1.06):
        m.add(box(0.24, 0.27, 0.035, at=(0, 1.95, z), corner=0.02), "gun")
    for k in range(5):
        z = 0.36 + 0.2 * k
        m.lamp(lathe([(0.03, z - 0.05), (0.095, z - 0.05), (0.105, z - 0.04), (0.105, z + 0.04), (0.095, z + 0.05), (0.03, z + 0.05)], "z", 24, (0, 1.95, 0)), LINE * 1.2, (k + 0.5) / 5.5)
    muzzle = plate([(-0.24, 1.79), (0.24, 1.79), (0.24, 2.03), (0.15, 2.13), (-0.15, 2.13), (-0.24, 2.03)], 1.17, 1.42, "z", 0.03, 0.022, 0.016)
    muzzle = muzzle - drum(0.085, 1.0, 1.6, "z", 60, (0, 1.95, 0))
    if is_fine():
        muzzle = muzzle - [box(0.1, 0.14, 0.03, at=(s * 0.25, 1.92, z), corner=0.012) for s in (1, -1) for z in (1.24, 1.30, 1.36)]
    m.add(muzzle, "gun")
    m.add(plate([(1.2, -0.13), (1.2, 0.13), (1.39, 0.10), (1.39, -0.10)], 2.12, 2.16, "y", 0.02, 0.01), "saffron")
    m.lamp(ring(0.095, 0.024, "z", (0, 1.95, 1.42), 32, 10), LINE, 0.98)


def arms(m, paint="saffron", second="scarlet", third="ivory"):
    """And the escort's too: its paint is another one."""
    x, y, z = SHOULDER
    planes = [((0, 1, 0), (0, 1.31, 0)), ((0, 0, 1), (0, 1, 0.29)), ((0, 0, -1), (0, 1, -0.37)), ((1, 0.3, 0), (1.5, 1.1, 0)), ((-1, 0, 0), (1.0, 1, 0)),
              ((0.6, 1, 0), (1.4, 1.28, 0)), ((0, 1, 1), (0, 1.25, 0.24)), ((0, 1, -1), (0, 1.25, -0.32)), ((0, -1, 0), (0, 0.9, 0))]

    def shoulder(g=0.0):
        return facets(planes, g).round(0.06 + 0.5 * g, 5)
    m.part("shoulder", "L-Arm", True, piece="arm_l", share=1.0, error=0.0028)
    m.add(shoulder(-0.012), "graphite")
    for region in ([(1.06, 0.01), (1.06, 0.5), (1.6, 0.5), (1.6, 0.01)], [(1.06, -0.6), (1.06, -0.035), (1.6, -0.035), (1.6, -0.6)]):
        armour = pad(shoulder, region, "x", 0.9, 1.9, 0.05, 0.02, 0.02)
        if is_fine():
            armour = armour - (line(region, "x", 0.8, 2.0, 0.05) - shoulder(0.038))
        band = box(0.085, 3, 3, at=(1.13, 1, 0))
        m.add(armour - band, paint)
        m.add(armour & band, third)
    m.fine(lambda: bolts(shoulder(0.05), [(1.42, 3, 0.06), (1.42, 3, -0.09), (1.05, 3, 0.06), (1.05, 3, -0.09)], (0, -1, 0), 0.014), "steel")
    m.part("hub", "L-Arm", True, piece="arm_l")
    m.add(lathe([(0, 0.965), (0.25, 0.965), (0.25, 1.49), (0.235, 1.515), (0.2, 1.53), (0.12, 1.53), (0.12, 1.565), (0, 1.565)], "x", 96, (0, y, z)), "gun")
    m.add(lathe([(0.135, 1.52), (0.165, 1.52), (0.160, 1.546), (0.140, 1.546)], "x", 80, (0, y, z)), "copper")
    m.fine(lambda: screws((1.53, y, z), "x", 8, 0.19, 0.014) + screws((1.565, y, z), "x", 5, 0.07, 0.012), "steel")
    # The upper arm goes down and forward, to the wrist.
    m.part("upper", "L-Arm", True, piece="arm_l", share=0.9)
    m.add(box(0.24, 0.66, 0.2, at=(x, 0.7, 0.0), corner=0.025).turn("x", -22, SHOULDER), "graphite")
    limb = [(0.96, -0.02), (0.9, 0.17), (0.5, 0.36), (0.36, 0.33), (0.36, 0.2), (0.62, 0.03), (0.8, -0.1)]
    cheek = plate(limb, x + 0.07, x + 0.205, "x", 0.03, 0.022)
    if is_fine():
        cheek = cheek - line(limb, "x", x + 0.197, x + 0.3, 0.035)
    m.add(cheek, second)
    m.add(plate(limb, x - 0.205, x - 0.07, "x", 0.03, 0.0, 0.022), second)
    m.fine(lambda: bolts(cheek, [(3, 0.86, 0.04), (3, 0.42, 0.28)], (-1, 0, 0), 0.015), "steel")
    m.add(hose([(1.05, 0.98, -0.22), (1.0, 0.78, -0.2), (1.02, 0.56, 0.02), (1.1, 0.42, 0.22)], 0.034, 0.028), "rubber")
    m.add(tube(curve([(1.44, 0.94, -0.24), (1.5, 0.74, -0.12), (1.46, 0.54, 0.08), (1.38, 0.42, 0.26)]), 0.026), "copper")
    _pistons(m, (1.17, 1.37), 0.062)
    m.part("extender", "L-ArmExtender", True, piece="arm_l", share=0.5)
    m.add(hose([(x, 0.3, 0.1), (x, 0.24, 0.66)], 0.088, 0.05, 0.016), "gun")
    fist_planes = [((0, 1, 0), (0, 0.44, 0)), ((0, -1, 0), (0, 0.03, 0)), ((0, 0.4, 1), (0, 0.25, 0.95)), ((0, 0, -1), (0, 0, 0.42)), ((1, 0.3, 0), (1.5, 0.25, 0)),
                   ((-1, 0.3, 0), (1.02, 0.25, 0)), ((0, 1, 1), (0, 0.4, 0.86))]

    def fist(g=0.0):
        return facets(fist_planes, g).round(0.04 + 0.5 * g, 4)
    m.part("fist", "L-Hand", True, piece="arm_l", error=0.0028)
    m.add(fist(), "graphite")
    # Three knuckles.
    for low, high in ((1.0, 1.16), (1.18, 1.34), (1.36, 1.52)):
        m.add(pad(fist, [(0.665, low), (1.3, low), (1.3, high), (0.665, high)], "y", 0.2, 0.7, 0.042, 0.016, 0.015), paint)
    side = pad(fist, [(0.11, 0.5), (0.35, 0.5), (0.28, 0.82), (0.11, 0.86)], "x", 1.3, 1.8, 0.03, 0.014, 0.02)
    m.add(side, second)
    m.fine(lambda: bolts(side, [(3, 0.15, 0.54), (3, 0.31, 0.54), (3, 0.15, 0.80)], (-1, 0, 0), 0.013), "steel")
    _hinges(m)
    # Three claws that hold the floor.
    m.part("claws", "L-Fingers", True, piece="arm_l", share=0.9, error=0.0028)
    for at in (1.08, 1.26, 1.44):
        m.add(plate([(0.31, 0.9), (0.27, 1.05), (0.17, 1.17), (0.0, 1.3), (-0.02, 1.27), (0.05, 1.08), (0.06, 0.92)], at - 0.055, at + 0.055, "x", 0.015, 0.02, 0.02), "steel")
        m.add(rod((at - 0.075, 0.24, 0.98), (at + 0.075, 0.24, 0.98), 0.07), "gun")
        m.fine(lambda: screws((at + 0.075, 0.24, 0.98), "x", 1, 0.0, 0.025), "steel")


def _pistons(m, places, thick):
    """Those that push each arm, at these two x. From its shortest to its longest there is almost a meter while it walks, looks around or is
    hit: no rod is as long as that without coming out of one of the ends of its sleeve, so each one goes from bone to bone."""
    way = np.array([0.0, -0.34, 0.185]) / np.hypot(0.34, 0.185)
    for one, x in zip((2, 1), places):
        sleeve, bar = "L-PistonArm%da" % one, "L-PistonArm%db" % one
        mouth = np.array([x, 0.68, 0.545])
        m.part("sleeve%d" % one, sleeve, True, piece="arm_l", share=0.6, error=0.0028)
        m.add(tube(np.array([(x, 1.02, 0.36), (x, 0.97, 0.386), (x, 0.7, 0.533), mouth]), [thick, thick, thick, 0.052], 28), "gun")
        m.add(tube([mouth - way * 0.02, mouth + way * 0.15, mouth + way * 0.17], [0.045, 0.045, 0.04]), "copper")
        m.fine(lambda: [tube([mouth - way * s, mouth - way * (s + 0.025)], thick * 1.07) for s in (0.06, 0.30)], "steel")
        end = np.array([x, 0.42, 0.685])
        m.part("bar%d" % one, between(mouth - way * 0.2, end, sleeve, bar), True, piece="arm_l", share=0.4, error=0.0025, voxel=0.005)
        m.add(rod(mouth - way * 0.22, end, 0.031, 20), "steel")
        m.part("eye%d" % one, bar, True, piece="arm_l", share=0.4)
        m.add(drum(0.055, x - 0.05, x + 0.05, "x", 40, (0, 0.42, 0.685), 0.008), "gun")


def _hinges(m):
    """What holds each shield to its hand: two hoses, as there are up to 0.4 m between both when it looks around."""
    for k, x in enumerate((0.985, 1.535)):
        m.part("holder%d" % k, "L-Hand", True, piece="arm_l", share=0.4)
        m.add(tube([(x, 0.2, 0.62), (x, 0.4, 0.646), (x, 0.405, 0.647), (x, 0.44, 0.652)], [0.05, 0.05, 0.062, 0.062]), "gun")
        path = [(x, 0.38, 0.643), (x, 0.45, 0.653), (x, 0.62, 0.697), (x, 0.68, 0.716)]
        m.part("link%d" % k, blend("y", (0.44, "L-Hand"), (0.62, "L-Shield")), True, piece="arm_l", share=0.4, error=0.0025, voxel=0.005)
        m.add(hose(path, 0.048, 0.03, 0.012), "rubber")
        m.part("mount%d" % k, "L-Shield", True, piece="shield_l", share=0.4)
        m.add(tube([(x, 0.61, 0.694), (x, 0.65, 0.707), (x, 0.655, 0.708), (x, 0.82, 0.76)], [0.06, 0.06, 0.032, 0.032]), "gun")


OUTER = [(1.2, 0.3), (1.5, 0.5), (1.72, 1.0), (1.82, 1.62), (1.7, 2.2), (1.42, 2.52), (1.3, 2.2), (0.98, 2.02), (0.86, 1.5), (0.84, 0.9), (0.96, 0.5)]


def _shields(m):
    middle = np.mean(OUTER, axis=0)

    def smaller(by):
        return [tuple(middle + (np.array(p) - middle) * by) for p in OUTER]

    def bent(solid):
        """As the bow of a ship: it throws to the sides what hits it. Its fold is round."""
        cut = solid.sliced("x", (1.0, 1.1, 1.18, 1.23, 1.255, 1.27, 1.285, 1.3, 1.315, 1.33, 1.345, 1.37, 1.42, 1.5, 1.6))
        return cut.warp(lambda p: p - np.outer(0.42 * (np.sqrt((p[:, 0] - 1.3) ** 2 + 0.05 ** 2) - 0.02), [0, 0, 1]))

    def tilted(at, high, wide=3.0):
        """A strip across it, that rises outwards."""
        return box(wide, high, 2, at=(1.3, at, 1.0)).turn("z", 24, (1.3, at, 1.0))
    m.part("shield", "L-Shield", True, piece="shield_l", share=1.4, error=0.0028)
    # A frame of bare metal as thick as a hand; in it, the line of light, and in the middle its round plates.
    m.add(bent(plate(OUTER, 0.93, 1.03, "z", 0.045, 0.028, 0.022) - prism(smaller(0.905), 0.985, 1.2, "z", 0.03)), "gun")
    m.fine(lambda: [bent(one) for one in bolts(plate(OUTER, 0.93, 1.03, "z", 0.045, 0.028), along(smaller(0.952), 0.19), (0, 0, -1), 0.014)], "steel")
    m.lamp(bent(prism(smaller(0.912), 0.975, 1.012, "z", 0.03) - prism(smaller(0.838), 0.9, 1.2, "z", 0.025)), LINE, LINES)
    inner = smaller(0.838)
    m.add(bent(prism(inner, 0.96, 1.02, "z", 0.025)), "graphite")
    # A plate above and one below, that swell; and between them, sunk, the boss that takes the blows.
    whole, raised = plate(inner, 0.96, 1.066, "z", 0.03, 0.034), box(3, 1.6, 2, at=(1.3, 2.555, 1)).turn("z", 24, (1.3, 1.755, 1))
    low = box(3, 1.6, 2, at=(1.3, 0.185, 1)).turn("z", 24, (1.3, 0.985, 1))
    upper, lower = whole & raised, whole & low
    if is_fine():
        rim = line(inner, "z", 1.054, 1.3, 0.05)
        upper, lower = upper - rim, lower - rim
        lower = lower - [(tilted(y, 0.030, w) & box(0.6, 3, 1, at=(1.28, 1, 1.55))) for y, w in ((0.74, 0.30), (0.67, 0.30), (0.60, 0.26))]
    stripes = tilted(1.90, 0.085)
    m.add(bent(upper - stripes), "saffron")
    m.add(bent(upper & stripes), "ivory")
    m.add(bent(lower), "saffron")
    m.fine(lambda: [bent(one) for one in bolts(whole, [(1.05, 1.76, 3), (1.6, 2.0, 3), (1.42, 2.26, 3), (1.02, 0.78, 3), (1.12, 0.62, 3), (1.45, 0.75, 3), (1.56, 1.0, 3)], (0, 0, -1), 0.016)], "steel")
    outline = [(1.12, 1.08), (1.36, 1.14), (1.5, 1.38), (1.5, 1.62), (1.4, 1.72), (1.2, 1.62), (1.07, 1.4)]
    collar = plate(offset(counterclockwise(outline), 0.07), 1.0, 1.085, "z", 0.04, 0.02) - prism(outline, 0.9, 1.3, "z", 0.03, 0.010)
    if is_fine():
        collar = collar - tilted(1.4, 0.012)
    m.add(bent(collar), "ivory")
    boss = plate(outline, 1.0, 1.125, "z", 0.035, 0.036)
    if is_fine():
        boss = boss - line(outline, "z", 1.115, 1.3, 0.06)
    m.add(bent(boss), "scarlet")
    m.fine(lambda: [bent(one) for one in bolts(collar, [(1.12, 1.035, 3), (1.026, 1.45, 3), (1.2, 1.665, 3), (1.54, 1.38, 3), (1.40, 1.125, 3)], (0, 0, -1), 0.013)
                    + bolts(boss, [(1.2, 1.24, 3), (1.2, 1.52, 3), (1.4, 1.34, 3), (1.4, 1.6, 3)], (0, 0, -1), 0.018)], "steel")
    # Clamps over its frame.
    for (cx, cy), lean in (((1.775, 1.5), -8), ((0.872, 1.42), -6), ((1.59, 0.74), -24)):
        clamp = plate([(cx - 0.06, cy - 0.075), (cx + 0.06, cy - 0.075), (cx + 0.06, cy + 0.075), (cx - 0.06, cy + 0.075)], 0.94, 1.055, "z", 0.02, 0.016).turn("z", lean, (cx, cy, 1.0))
        m.add(bent(clamp), "steel")
        m.fine(lambda: [bent(one) for one in bolts(clamp, [(cx, cy, 3)], (0, 0, -1), 0.026)], "gun")
    # What carries it, seen from behind.
    m.part("strut", "L-Shield", True, piece="shield_l", share=0.7, error=0.0035)
    for region in (raised, low):
        m.add(bent(plate(smaller(0.66), 0.885, 0.95, "z", 0.03, 0.0, 0.014) & region.move(0, 0.02 if region is raised else -0.02, 0)), "scarlet")
    m.add([box(0.07, 1.25, 0.12, at=(x, 1.35, 0.87), corner=0.014) for x in (1.12, 1.48)], "gun")
    m.add([box(0.46, 0.08, 0.09, at=(1.3, y, 0.85), corner=0.014) for y in (0.95, 1.4, 1.85)], "graphite")
    m.add(box(0.36, 0.3, 0.24, at=(1.28, 0.68, 0.8), corner=0.03).round(0.02), "saffron")
    m.add(rod((1.06, 0.7, 0.74), (1.5, 0.7, 0.74), 0.085), "gun")
    for at, to in ((1.2, 1.14), (1.38, 1.46)):
        case, bar = piston((at, 0.74, 0.72), (to, 1.68, 0.8), 0.047, 0.026, 0.5)
        m.add(case, "gun")
        m.add(bar, "steel")


def legs(m, paint="saffron", second="scarlet"):
    x, y, z = KNEE
    planes = [((0, 0.6, 1), (0, 1.0, -0.68)), ((0, 1, -0.75), (0, 0.98, -0.95)), ((0, -1, -0.1), (0, 0.56, -1.0)), ((0, 0, -1), (0, 0, -1.42)),
              ((1, 0, 0), (0.82, 0, 0)), ((-1, 0, 0), (0.56, 0, 0)), ((0, -0.6, 1), (0, 0.62, -0.66))]

    def thigh(g=0.0):
        return facets(planes, g).round(0.035 + 0.5 * g, 4)
    m.part("thigh", "L-Leg", True, piece="leg_l", error=0.0035)
    m.add(thigh(), "graphite")
    region = [(-0.98, 0.52), (-0.98, 0.86), (-1.40, 0.86), (-1.40, 0.52)]
    armour = pad(thigh, region, "y", 0.72, 1.4, 0.05, 0.018, 0.02)
    if is_fine():
        armour = armour - (line(region, "y", 0.5, 1.5, 0.045) - thigh(0.04))
    m.add(armour, paint)
    m.fine(lambda: bolts(armour, [(0.6, 3, -1.04), (0.78, 3, -1.04), (0.6, 3, -1.33), (0.78, 3, -1.33)], (0, -1, 0), 0.013), "steel")
    m.add(lathe([(0, 0.5), (0.16, 0.5), (0.16, 0.85), (0.145, 0.88), (0.13, 0.89), (0.07, 0.89), (0.07, 0.92), (0, 0.92)], "x", 80, (0, y, z)), "gun")
    m.add(lathe([(0.085, 0.88), (0.115, 0.88), (0.110, 0.905), (0.09, 0.905)], "x", 60, (0, y, z)), "copper")
    m.fine(lambda: screws((0.92, y, z), "x", 5, 0.042, 0.011), "steel")
    m.add(hose([(0.88, 0.94, -0.74), (0.95, 0.82, -0.9), (0.92, 0.66, -1.06), (0.8, 0.58, -1.16)], 0.028, 0.024), "rubber")
    # What pushes the leg: two bars on its sides.
    m.part("ram", "L-Leg", True, piece="leg_l", share=0.5)
    m.add([rod((at, 0.88, -1.04), (at, 0.72, -1.24), 0.042) for at in (0.53, 0.85)], "gun")
    m.part("shin", "L-LowerLeg", True, piece="leg_l", share=0.7)
    m.add([rod((at, 0.74, -1.215), (at, 0.5, -1.42), 0.024) for at in (0.53, 0.85)], "steel")
    m.add(plate([(0.72, -1.14), (0.62, -1.02), (0.34, -1.28), (0.4, -1.46), (0.62, -1.42)], 0.59, 0.75, "x", 0.03, 0.018, 0.018), "gun")
    m.add(rod((0.56, 0.5, -1.36), (0.78, 0.5, -1.36), 0.075), "steel")
    m.part("foot", "L-RearFoot", True, piece="leg_l", share=0.8)
    m.add(plate([(0.66, -1.4), (0.6, -1.32), (0.14, -1.24), (0.0, -1.2), (0.0, -1.52), (0.1, -1.56)], 0.58, 0.76, "x", 0.02, 0.018, 0.018), "gun")
    m.part("guard", "L-RearLegGuard", True, piece="leg_l", error=0.0028)
    outline = [(0.95, -1.4), (0.86, -1.32), (0.3, -1.52), (0.28, -1.6), (0.62, -1.68)]
    guard = plate(outline, 0.55, 0.79, "x", 0.03, 0.026, 0.026)
    m.add(guard - box(0.07, 3, 3, at=(0.67, 0.5, -1.5)), second)
    m.add(guard & box(0.07, 3, 3, at=(0.67, 0.5, -1.5)), paint)
    m.fine(lambda: bolts(guard, [(3, 0.84, -1.42), (3, 0.38, -1.57)], (-1, 0, 0), 0.015), "steel")


def _tears(m):
    """Where its pieces come apart."""
    tears(m, "tear", [("cannon", (0.0, 1.70, -0.12), ("x", 180.0)), ("body", (0.0, 1.66, -0.12), ("x", 0.0)), ("tank", (0.0, 1.0, -0.98), ("x", 90.0)),
                      ("shield_l", (1.28, 0.70, 0.74), ("x", -90.0)), ("shield_r", (-1.28, 0.70, 0.74), ("x", -90.0))], 0.16)
    tears(m, "joint_tear", [("arm_l", (0.96, 1.03, 0.0), ("z", 90.0)), ("arm_r", (-0.96, 1.03, 0.0), ("z", -90.0)), ("body", (0.98, 1.03, 0.0), ("z", -90.0)), ("body", (-0.98, 1.03, 0.0), ("z", 90.0)),
                      ("leg_l", (0.5, 0.78, -0.83), ("z", 90.0)), ("leg_r", (-0.5, 0.78, -0.83), ("z", -90.0))], 0.13, seed=8)
