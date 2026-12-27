"""The escort: a tortoise. A broad shell over its shoulders, two shields as wide as doors with the cells of its dome on them, and
behind its small cannon an arch of five lenses, that throws the dome. It looks to +z, its left is +x and the floor is y = 0:
the skeleton of the sentinel moves it, and its legs are those of the sentinel under other armour."""
import numpy as np

from . import sentinel
from .plates import circle, sided, slab
from .skins import Coat, SkinnedMachine, along, curve, rivets, seam, sink
from .solid import Solid, box, drum, facets, lathe, plate, ring, skin, soft_max

#: The orders of its lights. Those of the cannon go from 0, at its breech, to 1: how far its charge has got.
LINES, EYES, FUEL, LENSES = 1.5, 2.5, 3.5, 4.5
LINE = 2.0
SHOULDER = sentinel.SHOULDER
COATS = {
    "green": Coat((0.03, 0.42, 0.25), 0.0, 0.42, 0.5, share=1.0),
    "ivory": Coat((0.87, 0.86, 0.78), 0.0, 0.42, 0.45, share=0.9),
    "iron": Coat((0.135, 0.15, 0.16), 0.55, 0.48, 0.35),
    "gun": Coat((0.34, 0.35, 0.38), 0.9, 0.4, 0.2, 0.25),
    "bright": Coat((0.6, 0.61, 0.64), 0.92, 0.33, 0.0, 0.3, share=0.8),
    "steel": Coat((0.7, 0.71, 0.73), 0.95, 0.22, 0.0, 0.2),
    "rubber": Coat((0.045, 0.045, 0.05), 0.0, 0.78),
    "glass": Coat((0.02, 0.022, 0.03), 0.0, 0.07),
    "neon": Coat((0.03, 0.03, 0.03), 0.0, 0.4),
}
#: Of its legs: what is painted otherwise in the sentinel.
REPAINTED = {"amber": "green", "red": "ivory", "brass": "gun", "bone": "ivory"}
#: The arch, in x and y: its middle and its radius. It stands behind the cannon and leans over it, that has to turn all around inside it:
#: nothing that is over its shell can be nearer to the turret than its muzzle.
ARCH, ARCH_RADIUS, ARCH_Z, ARCH_LEAN = (0.0, 1.86), 1.66, -0.88, 9.0
LENS_ANGLES = (8.0, 49.0, 90.0)
LENS_SIZE = 1.22


def build(coarse=1.0):
    m = SkinnedMachine(coarse, 0.0045, coats=COATS)
    _trunk(m)
    _head(m)
    _rear(m)
    _arch(m)
    _cannon(m)
    _arms(m)
    _shields(m)
    before = len(m.parts)
    sentinel._legs(m)
    for part in m.parts[before:]:
        part.paint = REPAINTED.get(part.paint, part.paint)
    return m


def cells(size, deep, u=0, v=1):
    """How deep the lines of a honeycomb are at each point: the pattern of the dome."""
    def field(p):
        at = np.column_stack([p[:, u], p[:, v]]) / size
        step = np.array([1.0, 3.0 ** 0.5])
        a, b = at % step - step / 2.0, (at - step / 2.0) % step - step / 2.0
        g = np.abs(np.where(((a * a).sum(1) < (b * b).sum(1))[:, None], a, b))
        edge = 0.5 - np.maximum(g @ (step / 2.0), g[:, 0])
        return deep * np.clip(1.0 - edge / 0.09, 0.0, 1.0)
    return field


def combed(solid, region, size, deep=0.007, u=0, v=1):
    """Only for its relief: a honeycomb sunk into what the region covers."""
    lines = cells(size, deep, u, v)
    return Solid(lambda p: solid(p) + lines(p) * np.clip(-region(p) / 0.006, 0.0, 1.0), solid.low, solid.high)


def _trunk(m):
    bone, more = "Body", {"piece": "body"}
    trunk = facets([((0, 1, 0), (0, 1.5, 0)), ((0, -1, 0.3), (0, 0.5, 0)), ((0, 0.4, 1), (0, 1.2, 0.72)), ((0, -1.1, 1), (0, 0.7, 0.8)), ((0, 0.3, -1), (0, 1.0, -0.8))]
                   + sided(((1, 0, 0.1), (0.9, 1.1, 0)), ((1, -0.6, 0.1), (0.8, 0.75, 0)), ((1, 0, -0.8), (0.62, 1.0, -0.72)), ((0.62, 0, 1), (0, 1.1, 1.04))),
                   0.02, [-1.15, 0.05, -1.3], [1.15, 2.0, 1.25])
    m.add(trunk, bone, "iron", error=0.006, relief=seam(seam(trunk, box(3, 0.24, 3, at=(0, 0.92, 0))), box(3, 3, 0.5, at=(0, 1, 0.02))), **more)
    for z, paint in ((0.29, "ivory"), (-0.42, "green")):
        side = box(0.6, 0.44, 0.4, 0.0, at=(0.8, 0.98, z))
        armour = slab(trunk, side, 0.05, edge=0.014)
        m.twins(armour, bone, paint, relief=rivets(seam(armour, side.grow(-0.05)), [(1.3, 0.83, z - 0.14), (1.3, 0.83, z + 0.14), (1.3, 1.13, z - 0.14), (1.3, 1.13, z + 0.14)], 0.012), **more)
    # Its shell is a wedge in front, so that its shields do not cut it when they come back at each step. It goes over its shoulders, with scales that overlap from the front to the back.
    shell = facets([((0, 1, 0), (0, 1.74, 0)), ((0, 1, 0.62), (0, 1.7, 0.36)), ((0, 1, -0.5), (0, 1.7, -0.5)), ((0, 0.25, 1), (0, 1.5, 0.86)), ((0, 0.25, -1), (0, 1.5, -0.94))]
                   + sided(((0.42, 1, 0), (0.62, 1.74, 0)), ((1.1, 1, 0), (1.27, 1.52, 0)), ((1, 0.3, 0), (1.47, 1.4, 0)), ((1, 0.2, 1), (0.9, 1.5, 0.4)), ((1, 0.3, -0.9), (1.08, 1.5, -0.78))),
                   0.022, [-1.7, 1.2, -1.2], [1.7, 1.95, 1.1])
    under = facets([((0, 1, 0), (0, 1.36, 0))] + sided(((0.32, 1, 0), (0.95, 1.36, 0))), 0.0, [-2, 0, -2], [2, 1.4, 2])
    hull = shell.grow(-0.045).cut(under)
    m.add(hull, bone, "iron", error=0.006, **more)
    for low, high, paint in ((-1.0, -0.415, "green"), (-0.385, 0.275, "green"), (0.305, 1.1, "green")):
        region = facets([((0.25, 0, 1), (0, 0, high)), ((-0.25, 0, -1), (0, 0, low)), ((-1, 0, 0), (0.50, 0, 0)), ((0.3, -1, 0), (0.9, 1.37, 0))], 0.0, [0.4, 1.2, low - 0.45], [1.7, 1.95, high + 0.05])
        armour = slab(hull, region, 0.05, edge=0.016)
        fine = seam(armour, region.grow(-0.055))
        middle = (max(low, -0.9) + min(high, 0.85)) / 2.0 - 0.2
        m.twins(armour, bone, paint, relief=rivets(fine, [(0.62, 1.8, middle - 0.1), (0.62, 1.8, middle + 0.22), (0.8 if high > 1.0 else 1.3, 1.7, middle - 0.18), (0.8 if high > 1.0 else 1.3, 1.7, middle + 0.1)], 0.013), share=1.1, **more)
    ridge = facets([((1, 0, 0), (0.47, 0, 0)), ((0, 0, -1), (0, 0, 0.32)), ((-1, 0, 0), (0.05, 0, 0)), ((0, -1, 0), (0, 1.38, 0))], 0.0, [0, 1.3, 0.3], [0.5, 1.95, 1.1])
    armour = slab(hull, ridge, 0.04, edge=0.014)
    slots = Solid(lambda p: np.maximum(np.abs((p[:, 2] - 0.4) % 0.05 - 0.025) - 0.012, ridge.grow(-0.06)(p)), ridge.low, ridge.high)
    m.twins(armour, bone, "ivory", relief=sink(armour, slots, 0.016, 0.004), **more)
    # A line of light along its border, under the scales.
    rim = Solid(lambda p: np.maximum(np.abs(p[:, 1] + 0.32 * np.maximum(np.abs(p[:, 0]) - 0.95, 0.0) - 1.40) - 0.017, 0.34 - p[:, 0]), [0.3, 1.1, -1.2], [1.8, 1.6, 1.2])
    m.twins(skin(hull, rim, 0.016, 0.02), bone, "neon", cell=0.006, glow=LINE, order=LINES, **more)
    hub = lathe([(0, 0.6), (0.27, 0.6), (0.27, 0.9), (0.2, 0.93), (0.17, 0.93), (0.17, 1.02), (0, 1.02)], "x", 0.01).move(y=1.03)
    m.twins(hub, bone, "gun", **more)
    # What feeds the arch runs under its belly.
    m.add(lathe([(0, -0.4), (0.13, -0.4), (0.16, -0.36), (0.16, 0.36), (0.13, 0.4), (0, 0.4)], "x", 0.01).move(y=0.53, z=0.3), bone, "gun", **more)
    m.rod(curve([(0.3, 0.52, 0.3), (0.34, 0.47, 0.1), (0.32, 0.5, -0.25), (0.26, 0.62, -0.55)], 9), 0.036, bone, "rubber", ribs=(0.009, 0.026), **more)


def _head(m):
    """Low and wide, drawn back under its shell: a single band of light from side to side."""
    bone, more = "Body", {"piece": "body", "cell": 0.006}
    skull = facets([((0, 1, 0.42), (0, 1.3, 1.02)), ((0, -1, 0.25), (0, 0.72, 1.0)), ((0, 0.25, 1), (0, 1.05, 1.2)), ((0, -0.7, 1), (0, 0.9, 1.2)), ((0, 0, -1), (0, 1, 0.7))]
                   + sided(((1, 0.1, 0.55), (0.52, 1, 0.98)), ((1, -0.8, 0.2), (0.46, 0.8, 0.98)), ((1, 1.1, 0.3), (0.44, 1.24, 0.95))),
                   0.02, [-0.75, 0.5, 0.65], [0.75, 1.5, 1.4])
    slit = plate([(-0.75, 1.005), (0.75, 1.005), (0.75, 1.1), (0.0, 1.075), (-0.75, 1.1)], 0.85, 1.6, corner=0.004)
    m.add(skull.cut(slit, 0.006), bone, "iron", **more)
    m.add(skin(skull.grow(-0.024), slit.grow(0.004), 0.0, 0.03), bone, "neon", glow=2.4, order=EYES, error=0.002, piece="body", cell=0.005)
    brow = plate([(-0.75, 1.14), (0.0, 1.11), (0.75, 1.14), (0.75, 1.6), (-0.75, 1.6)], 0.72, 1.6, corner=0.004)
    cowl = slab(skull, brow, 0.055, edge=0.014)
    m.add(cowl, bone, "green", relief=seam(seam(cowl, box(0.36, 3, 3)), plate([(-0.4, 1.19), (0.4, 1.19), (0.4, 1.7), (-0.4, 1.7)], 0.8, 1.6)), share=1.4, **more)
    mask = plate([(-0.34, 0.965), (0.34, 0.965), (0.2, 0.7), (-0.2, 0.7)], 0.9, 1.6, corner=0.006)
    guard = slab(skull, mask, 0.05, edge=0.014)
    slots = Solid(lambda p: np.maximum(np.abs((p[:, 0] + 0.025) % 0.05 - 0.025) - 0.012, np.maximum(np.abs(p[:, 0]) - 0.13, np.abs(p[:, 1] - 0.85) - 0.05)), [-0.4, 0.5, 0.8], [0.4, 1.1, 1.6])
    m.add(guard, bone, "ivory", relief=sink(guard, slots, 0.018, 0.004), share=1.5, **more)
    cheek = facets([((-1, -0.62, 0), (0.37, 0.965, 0)), ((0, 1, 0), (0, 0.965, 0)), ((0, 0, -1), (0, 0, 0.76))], 0.0, [0.2, 0.5, 0.75], [0.75, 0.97, 1.5])
    m.twins(slab(skull, cheek, 0.035, edge=0.012), bone, "gun", **more)
    m.rod(curve([(0.4, 0.8, 1.02), (0.56, 0.74, 0.95), (0.6, 0.8, 0.76), (0.5, 0.88, 0.62)], 10), 0.04, bone, "rubber", ribs=(0.011, 0.03), piece="body")


def _rear(m):
    """Its weak side: the cell that feeds the arch lies across its back, behind glass."""
    bone, more = "Bone.001", {"piece": "body"}
    hips = facets([((0, 1, 0.1), (0, 1.12, -0.7)), ((0, -1, 0), (0, 0.55, 0)), ((0, 0, -1), (0, 0.8, -0.9)), ((0, 0, 1), (0, 0.8, -0.35))]
                  + sided(((1, 0.2, -0.2), (0.46, 0.85, -0.7))), 0.02, [-0.8, 0.45, -1.05], [0.8, 1.35, -0.25])
    m.add(hips, bone, "iron", relief=seam(hips, box(0.5, 0.3, 3, at=(0, 0.82, 0))), **more)
    m.twins(drum(0.14, 0.3, 0.57, 0.015, "x").move(y=sentinel.KNEE[1], z=sentinel.KNEE[2]), bone, "gun", **more)
    more = {"piece": "tank", "cell": 0.007}
    at = {"y": 1.16, "z": -1.14}
    m.add(lathe([(0, -0.34), (0.19, -0.34), (0.19, 0.34), (0, 0.34)], "x", 0.01).move(**at), "FuelTank", "neon", glow=1.4, order=FUEL, **more)
    cap = lathe([(0, 0.28), (0.25, 0.28), (0.25, 0.41), (0.2, 0.47), (0.1, 0.47), (0.1, 0.51), (0, 0.51)], "x", 0.012)
    m.twins(cap.move(**at), "FuelTank", "ivory", relief=seam(cap, box(0.06, 3, 3, at=(0.345, 0, 0)), 0.014).move(**at), **more)
    m.bolts(cap.move(**at), circle(0.155, 6, "x", (1.0, 1.16, -1.14)), (-1, 0, 0), 0.02, "FuelTank", piece="tank")
    for k in (-1, 0, 1):
        band = lathe([(0.185, 0.16 * k - 0.028), (0.235, 0.16 * k - 0.028), (0.235, 0.16 * k + 0.028), (0.185, 0.16 * k + 0.028)], "x", 0.006)
        m.add(band.move(**at), "FuelTank", "gun", error=0.003, **more)
    for angle in (35.0, 100.0, 165.0):
        a = np.radians(angle)
        m.add(box(0.62, 0.045, 0.045, 0.008).turn("x", angle).move(0.0, 1.16 + np.cos(a) * 0.235, -1.14 - np.sin(a) * 0.235), "FuelTank", "green", **more)
    m.twins(box(0.1, 0.32, 0.3, 0.014, at=(0.3, 1.0, -0.98)), "FuelTank", "iron", **more)
    m.rod(curve([(0.42, 1.2, -1.14), (0.62, 1.24, -1.12), (0.76, 1.45, -0.95), (0.66, 1.62, -0.84)], 10), 0.04, "FuelTank", "rubber", ribs=(0.01, 0.028), piece="tank")


def _lean(solid):
    return solid.turn("x", ARCH_LEAN, (0, ARCH[1], ARCH_Z))


def _arch(m):
    """What throws the dome: half a ring that stands on its back, with a lens on it every so many degrees."""
    bone, more = "Body", {"piece": "body", "cell": 0.008}
    x, y = ARCH
    z = ARCH_Z

    def polar(p):
        return np.hypot(p[:, 0] - x, p[:, 1] - y), np.degrees(np.arctan2(p[:, 1] - y, np.abs(p[:, 0] - x)))

    def arc(inner, outer, back, front, edge, first=-14.0, last=90.0):
        """Part of a ring: between two radii and two angles."""
        def field(p):
            r, a = polar(p)
            d = soft_max(np.maximum(inner - r, r - outer), np.maximum(z + back - p[:, 2], p[:, 2] - z - front), edge)
            return soft_max(d, np.radians(np.maximum(first - a, a - last)) * r if last < 90.0 else np.radians(first - a) * r, edge)
        return Solid(field, [x - outer, y - 0.6, z + back], [x + outer, y + outer, z + front])
    r = ARCH_RADIUS
    frame = arc(r - 0.085, r + 0.085, -0.075, 0.075, 0.018)
    ticks = Solid(lambda p: np.maximum(np.abs((polar(p)[1] + 2.05) % 8.2 - 4.1) - 0.5, r - 0.02 - polar(p)[0]), frame.low, frame.high)
    m.add(_lean(frame), bone, "iron", relief=_lean(sink(frame, ticks, 0.012, 0.3)), **more)
    m.add(_lean(arc(r - 0.03, r + 0.004, 0.05, 0.088, 0.0)), bone, "neon", glow=LINE, order=LINES, piece="body", cell=0.006)
    m.add(_lean(arc(r - 0.12, r - 0.075, -0.045, 0.045, 0.008)), bone, "bright", error=0.003, piece="body", cell=0.007)
    # Between the lenses, plates that cover its outside.
    for low, high in ((21.0, 37.0), (61.0, 78.0)):
        cover = arc(r + 0.05, r + 0.135, -0.095, 0.095, 0.014, low, high)
        # The arc is on both sides of x: its twin is the other half.
        cover.low[0] = 0.0
        m.twins(_lean(cover), bone, "green", relief=_lean(seam(cover, arc(0, 3, -0.055, 0.055, 0.0, low + 2.5, high - 2.5), 0.012)), **more)
    for angle in LENS_ANGLES:
        a = np.radians(angle)
        out = np.array([np.cos(a), np.sin(a), 0.0])
        basis = np.column_stack([[out[1], -out[0], 0.0], out, [0.0, 0.0, 1.0]])
        at = np.array([x, y, z]) + out * r

        def put(solid, basis=basis, at=at):
            larger = Solid(lambda p: solid(p / LENS_SIZE) * LENS_SIZE, solid.low * LENS_SIZE, solid.high * LENS_SIZE)
            return _lean(larger.place(basis, at))
        # Along its own y it points outwards: a shield with a lens in its middle, that looks ahead.
        head = plate([(-0.16, -0.13), (0.16, -0.13), (0.205, 0.05), (0.09, 0.3), (-0.09, 0.3), (-0.205, 0.05)], -0.11, 0.11, 0.02, 0.015)
        socket = drum(0.128, 0.05, 0.3, 0.0, "z")
        inner = plate([(-0.13, -0.1), (0.13, -0.1), (0.17, 0.045), (0.07, 0.27), (-0.07, 0.27), (-0.17, 0.045)], -0.3, 0.3)
        add = m.add if angle == 90.0 else m.twins
        add(put(head.cut(socket, 0.008)), bone, "ivory", relief=put(seam(head, inner, 0.012, 0.007)), share=1.3, **more)
        add(put(lathe([(0.094, 0.06), (0.126, 0.06), (0.126, 0.135), (0.11, 0.15), (0.094, 0.13)], "z", 0.005)), bone, "gun", piece="body", cell=0.006)
        bulb = Solid(lambda p: np.maximum(np.linalg.norm(p - [0, 0, 0.0], axis=1) - 0.135, np.maximum(np.hypot(p[:, 0], p[:, 1]) - 0.099, 0.06 - p[:, 2])), [-0.1, -0.1, 0.06], [0.1, 0.1, 0.14])
        add(put(bulb), bone, "neon", glow=2.6, order=LENSES, error=0.005, piece="body", cell=0.006)
    # Its feet, on the shell, and the bars that hold it from behind.
    foot = facets([((0, 1, 0), (0, 1.72, 0)), ((0, -1, 0), (0, 1.34, 0)), ((0, 0, 1), (0, 0, z + 0.15)), ((0, 0, -1), (0, 0, z - 0.17)), ((-1, 0.6, 0), (1.12, 1.36, 0)), ((1, -0.7, 0), (1.48, 1.36, 0))], 0.02,
                  [0.9, 1.28, z - 0.2], [1.8, 1.8, z + 0.2])
    m.twins(foot, bone, "gun", relief=seam(foot, box(3, 0.1, 3, at=(0, 1.55, 0))), **more)
    m.rod([(1.42, 1.5, z - 0.12), (1.53, 2.1, z - 0.22)], 0.055, bone, "gun", sides=10, ribs=(0.004, 0.09), piece="body")
    m.rod([(1.521, 2.05, z - 0.213), (1.46, 2.66, z + 0.05)], 0.034, bone, "steel", piece="body")
    m.rod(curve([(0.92, 1.48, -0.86), (1.16, 1.7, -1.22), (1.25, 2.35, -1.16), (1.18, 3.02, -0.78)], 12), 0.032, bone, "rubber", ribs=(0.009, 0.026), piece="body")


def _cannon(m):
    """Small: it hardly ever shoots."""
    turret, more = "Cannon-TrackTurret", {"piece": "cannon"}
    m.add(lathe([(0, 1.62), (0.4, 1.62), (0.4, 1.76), (0.36, 1.79), (0, 1.79)], "y", 0.01).move(z=-0.12), "Body", "gun", piece="body")
    side = plate([(1.78, -0.42), (1.78, 0.2), (1.92, 0.26), (2.05, 0.18), (2.08, -0.05), (1.98, -0.46)], 0.17, 0.25, 0.012, 0.02, "x")
    m.twins(side, turret, "iron", **more)
    cover = plate([(1.83, -0.38), (1.83, 0.1), (1.98, 0.14), (2.03, -0.04), (1.95, -0.4)], 0.25, 0.285, 0.012, 0.015, "x")
    m.twins(cover, turret, "green", relief=rivets(seam(cover, cover.grow(-0.02)), [(0.285, 1.86, 0.06), (0.285, 1.86, -0.34)], 0.01), share=1.2, **more)
    breech = box(0.36, 0.2, 0.26, 0.03, at=(0, 1.9, -0.36))
    m.add(breech, turret, "gun", relief=seam(breech, box(0.2, 0.1, 2, at=(0, 1.9, -0.36))), **more)
    cradle = box(0.32, 0.2, 0.4, 0.03, at=(0, 1.95, 0.02))
    m.add(cradle, "Cannon_TrackElevation", "iron", **more)
    m.rod([(0.0, 1.835, 0.1), (0.0, 1.835, 0.62)], 0.04, "Cannon_TrackElevation", "gun", sides=10, ribs=(0.004, 0.09), alone=True, **more)
    bone = "CannonAnimRecoil"
    m.rod([(0.0, 1.835, 0.6), (0.0, 1.835, 1.0)], 0.024, bone, "steel", alone=True, **more)
    sleeve = lathe([(0.05, 0.2), (0.115, 0.2), (0.125, 0.24), (0.125, 0.5), (0.1, 0.54), (0.05, 0.54)], "z", 0.008).move(y=1.95)
    m.add(sleeve, bone, "ivory", relief=seam(sleeve, box(3, 3, 0.2, at=(0, 0, 0.37)), 0.012), share=1.2, **more)
    m.add(drum(0.05, 0.2, 1.22, 0.01, "z").move(y=1.95), bone, "steel", **more)
    for k in range(4):
        z = 0.61 + 0.13 * k
        m.add(lathe([(0.03, z - 0.035), (0.085, z - 0.035), (0.085, z + 0.035), (0.03, z + 0.035)], "z", 0.0).move(y=1.95), bone, "neon", cell=0.006, error=0.005, glow=LINE * 1.2, order=(k + 0.5) / 4.5, **more)
        m.add(lathe([(0.03, z + 0.045), (0.1, z + 0.045), (0.1, z + 0.085), (0.03, z + 0.085)], "z", 0.005).move(y=1.95), bone, "gun", cell=0.006, **more)
    muzzle = lathe([(0.055, 1.08), (0.12, 1.08), (0.14, 1.12), (0.14, 1.28), (0.115, 1.33), (0.055, 1.33)], "z", 0.008).move(y=1.95)
    m.add(muzzle, bone, "bright", relief=seam(muzzle, box(3, 3, 0.08, at=(0, 0, 1.2)), 0.014), cell=0.006, error=0.003, share=1.2, **more)
    m.add(ring(0.085, 0.017, 1.33, "z").move(y=1.95), bone, "neon", cell=0.006, error=0.005, glow=LINE, order=0.98, **more)


def _arms(m):
    """Thick, and they end in pads as those of an elephant."""
    arm, more = "*-Arm", {"piece": "arm_*"}
    x, y, z = SHOULDER
    pad = facets([((0, 1, 0), (0, 1.27, 0)), ((0, -1, 0), (0, 0.78, 0)), ((0, 0, 1), (0, 1, 0.3)), ((0, 0, -1), (0, 1, -0.36)), ((1, 0.2, 0), (1.55, 1.03, 0)), ((-1, 0, 0), (1.0, 1, 0)),
                  ((0, 1, 1), (0, 1.2, 0.25)), ((0, 1, -1), (0, 1.2, -0.31)), ((0, -1, 1), (0, 0.84, 0.25)), ((0, -1, -1), (0, 0.84, -0.3))], 0.02, [0.9, 0.7, -0.5], [1.75, 1.45, 0.45])
    m.pair(pad, arm, "iron", **more)
    outer = facets([((-1, 0, 0), (1.2, 0, 0)), ((0, 1, 0), (0, 1.25, 0)), ((0, -1, 0), (0, 0.8, 0))], 0.0, [1.1, 0.7, -0.5], [1.75, 1.4, 0.45])
    armour = slab(pad, outer.cut(drum(0.17, 1.0, 2.0, axis="x").move(y=y, z=z), 0.01), 0.05, edge=0.016)
    m.pair(armour, arm, "green", relief=rivets(armour, [(1.8, 1.17, 0.18), (1.8, 1.17, -0.24), (1.8, 0.88, 0.18), (1.8, 0.88, -0.24)], 0.013), share=1.1, **more)
    hub = lathe([(0, 0.965), (0.15, 0.965), (0.15, 1.6), (0.12, 1.64), (0.07, 1.64), (0.07, 1.67), (0, 1.67)], "x", 0.01).move(y=y, z=z)
    m.pair(hub, arm, "gun", **more)
    m.bolts(hub, circle(0.1, 6, "x", (1.9, y, z)), (-1, 0, 0), 0.02, arm, **more)
    beam = box(0.32, 0.66, 0.26, 0.03, at=(x, 0.7, 0.0)).turn("x", -22, SHOULDER)
    m.pair(beam, arm, "iron", **more)
    cuff = slab(beam, box(0.5, 0.26, 0.6, at=(x, 0.6, 0.13)).turn("x", -22, (x, 0.6, 0.13)), 0.045, edge=0.014)
    m.pair(cuff, arm, "ivory", relief=seam(cuff, box(0.2, 3, 3, at=(x, 0, 0)), 0.013), **more)
    sentinel.pistons(m, (1.13, 1.41), 0.058)
    m.rod([(x, 0.3, 0.1), (x, 0.24, 0.66)], 0.1, "*-ArmExtender", "gun", sides=12, ribs=(0.012, 0.05), **more)
    fist = facets([((0, 1, 0), (0, 0.46, 0)), ((0, -1, 0), (0, 0.06, 0)), ((0, 0.4, 1), (0, 0.25, 1.0)), ((0, 0, -1), (0, 0, 0.42)), ((1, 0.25, 0), (1.56, 0.2, 0)),
                   ((-1, 0.25, 0), (0.98, 0.2, 0)), ((0, 1, 1), (0, 0.42, 0.9))], 0.02, [0.8, -0.05, 0.3], [1.75, 0.6, 1.2])
    m.pair(fist, "*-Hand", "iron", **more)
    plated = slab(fist, box(0.5, 0.5, 0.36, 0.0, at=(x, 0.42, 0.94)), 0.04, edge=0.014)
    m.pair(plated, "*-Hand", "green", relief=seam(plated, box(0.3, 3, 3, at=(x, 0, 0))), **more)
    # Three short toes.
    toe, three = 1.09, [(0.18, 0, 0), (0.36, 0, 0)]
    block = plate([(0.3, 0.9), (0.27, 1.08), (0.12, 1.2), (0.0, 1.2), (0.0, 0.92)], toe - 0.075, toe + 0.075, 0.016, 0.012, "x")
    m.pair(block, "*-Fingers", "bright", copies=three, **more)
    m.pair(lathe([(0, -0.02), (0.27, -0.02), (0.29, 0.02), (0.24, 0.12), (0, 0.12)], "y", 0.01).move(x, 0.02, 0.66), "*-Hand", "gun", **more)
    sentinel.hinges(m)


def _shields(m):
    """As wide as doors, with cells as those of the dome in the middle."""
    bone, more = "*-Shield", {"piece": "shield_*"}
    outer = [(0.92, 0.26), (1.78, 0.26), (2.08, 0.62), (2.14, 1.3), (1.98, 1.84), (1.74, 2.08), (0.98, 1.96), (0.76, 1.66), (0.74, 0.5)]
    middle = np.array([1.42, 1.16])

    def smaller(by, x=0.0):
        """Its outline, that much inwards."""
        p = np.array(outer) - middle
        size = np.linalg.norm(p, axis=1, keepdims=True)
        return [tuple(q) for q in middle + p * (1.0 - by / size)]

    def bent(solid):
        return solid.bend(lambda p: np.column_stack([p[:, 0], p[:, 1], p[:, 2] + 0.3 * (p[:, 0] - 1.42) ** 2 + 0.08 * (p[:, 1] - 1.16) ** 2]), 0.32)

    def spots(points, z):
        p = np.asarray(points, float)
        return np.column_stack([p, z - 0.3 * (p[:, 0] - 1.42) ** 2 - 0.08 * (p[:, 1] - 1.16) ** 2])
    back = plate(outer, 0.93, 0.99, 0.014, 0.03)
    frame = plate(outer, 0.97, 1.05, 0.018, 0.03).cut(plate(smaller(0.1), 0.9, 1.2, 0.0, 0.02), 0.008)
    m.pair(bent(back), bone, "iron", relief=bent(seam(back, plate(smaller(0.4), 0.8, 1.2))), **more)
    m.pair(bent(frame), bone, "green", relief=rivets(bent(frame), spots(along(smaller(0.05), 0.2), 1.05), 0.013), share=1.4, **more)
    # Two plates, above and below, and between them the emitter: a field of cells in a frame of light.
    whole = plate(smaller(0.115), 0.9, 1.035, 0.016, 0.015)
    window = plate([(0.95, 0.86), (1.2, 0.68), (1.68, 0.68), (1.9, 0.92), (1.9, 1.44), (1.68, 1.66), (1.2, 1.6), (0.95, 1.42)], 0.8, 1.2, 0.0, 0.015)
    for high, paint in ((True, "ivory"), (False, "ivory")):
        half = box(3, 2, 2, at=(1.42, 2.175 if high else 0.145, 1))
        armour = whole.cut(window.grow(0.062), 0.01) & half
        dots = [(1.08, 1.74), (1.72, 1.86), (1.96, 1.6)] if high else [(0.96, 0.52), (1.42, 0.44), (1.86, 0.62)]
        m.pair(bent(armour), bone, paint, relief=rivets(bent(seam(armour, plate(smaller(0.17), 0.5, 1.5).cut(window.grow(0.115)) & half.grow(-0.05))), spots(dots, 1.035), 0.014), share=1.2, **more)
    edge = plate([(0.95, 0.86), (1.2, 0.68), (1.68, 0.68), (1.9, 0.92), (1.9, 1.44), (1.68, 1.66), (1.2, 1.6), (0.95, 1.42)], 0.95, 1.055, 0.0, 0.015)
    m.pair(bent(Solid(lambda p: np.maximum(np.maximum(window(p) - 0.052, 0.012 - window(p)), np.maximum(0.97 - p[:, 2], p[:, 2] - 1.022)), window.low * [1, 1, 0] + [-0.06, -0.06, 0.97], window.high * [1, 1, 0] + [0.06, 0.06, 1.022])),
           bone, "gun", cell=0.007, **more)
    m.pair(bent(Solid(lambda p: np.maximum(np.abs(window(p) + 0.004) - 0.017, np.maximum(0.96 - p[:, 2], p[:, 2] - 1.03)), window.low * [1, 1, 0] + [-0.02, -0.02, 0.96], window.high * [1, 1, 0] + [0.02, 0.02, 1.03])),
           bone, "neon", cell=0.006, glow=LINE, order=LINES, **more)
    field = plate([(0.95, 0.86), (1.2, 0.68), (1.68, 0.68), (1.9, 0.92), (1.9, 1.44), (1.68, 1.66), (1.2, 1.6), (0.95, 1.42)], 0.95, 1.012, 0.0, 0.015).keep(window.grow(-0.02))
    m.pair(bent(field), bone, "green", cell=0.007, relief=bent(combed(field, window.grow(-0.03), 0.17, 0.011)), share=1.7, **more)
    # In its middle, a boss with a lens.
    boss = lathe([(0, 0.98), (0.2, 0.98), (0.2, 1.05), (0.17, 1.09), (0.116, 1.09), (0.116, 1.06), (0, 1.06)], "z", 0.01).move(1.42, 1.16)
    m.pair(boss, bone, "ivory", relief=seam(boss, drum(0.145, 0, 2, axis="z").move(1.42, 1.16), 0.012), share=1.2, cell=0.007, **more)
    m.pair(drum(0.108, 1.03, 1.078, 0.01, "z").move(1.42, 1.16), bone, "neon", cell=0.006, glow=2.2, order=LENSES, error=0.006, **more)
    m.bolts(boss, circle(0.175, 6, "z", (1.42, 1.16, 1.3), 0.5), (0, 0, -1), 0.018, bone, **more)
    # What carries it, seen from behind.
    m.pair(box(0.08, 1.25, 0.12, 0.014, at=(1.16, 1.15, 0.87)), bone, "gun", copies=[(0.52, 0, 0)], **more)
    m.pair(box(0.66, 0.09, 0.09, 0.014, at=(1.42, 0.75, 0.86)), bone, "iron", copies=[(0, 0.45, 0), (0, 0.9, 0)], **more)
    mount = box(0.4, 0.3, 0.24, 0.03, at=(1.28, 0.68, 0.8))
    m.pair(mount, bone, "ivory", relief=seam(mount, box(0.22, 1, 1, at=(1.28, 0.68, 0.8))), **more)
    m.rod([(1.06, 0.7, 0.74), (1.5, 0.7, 0.74)], 0.085, bone, "gun", sides=12, **more)
    for at, to in ((1.2, 1.18), (1.38, 1.64)):
        m.rod([(at, 0.74, 0.72), (to, 1.22, 0.76)], 0.045, bone, "gun", sides=10, **more)
        m.rod([(to, 1.2, 0.757), (to, 1.62, 0.8)], 0.026, bone, "steel", **more)
