"""The escort: a tortoise of glossy green. A broad shell over its shoulders, two shields as wide as doors with the cells of its dome
on them, and behind its small cannon an arch of five lenses, that throws the dome. It looks to +z, its left is +x and the floor is
y = 0: the skeleton of the sentinel moves it, and its arms and legs are those of the sentinel in other paint. Of what is on both sides,
only the left one is here."""
import numpy as np

from ..model import Model
from ..shapes import bolts, box, counterclockwise, curve, drum, facets, inlay, is_fine, lathe, offset, plate, prism, ring, rod, sides, slab, tube
from . import sentinel
from .machinery import along, arc, hose, line, pad, piston, screws, tears

#: The orders of its lights. Those of the cannon go from 0, at its breech, to 1: how far its charge has got.
LINES, EYES, FUEL, LENSES = 1.5, 2.5, 3.5, 4.5
LINE = 2.2
#: The arch, in x and y: its middle and its radius. It stands behind the cannon and leans over it, that has to turn all around inside it:
#: nothing that is over its shell can be nearer to the turret than its muzzle.
ARCH, ARCH_RADIUS, ARCH_Z, ARCH_LEAN = (0.0, 1.86), 1.66, -0.88, 9.0
LENS_ANGLES = (8.0, 49.0, 90.0)
LENS_SIZE = 1.22


def build(only=()):
    m = Model(2.0, 2.1)
    for make in (_trunk, _shell, _head, _rear, _arch, _cannon, _limbs, _shields, _tears):
        if not only or make.__name__[1:] in only:
            make(m)
    return m


def _limbs(m):
    sentinel.arms(m, "emerald", "ivory", "ivory")
    sentinel.legs(m, "emerald", "ivory")


def _trunk(m):
    planes = [((0, 1, 0), (0, 1.5, 0)), ((0, -1, 0.3), (0, 0.5, 0)), ((0, 0.4, 1), (0, 1.2, 0.72)), ((0, -1.1, 1), (0, 0.7, 0.8)), ((0, 0.3, -1), (0, 1.0, -0.8)),
              *sides(((1, 0, 0.1), (0.9, 1.1, 0)), ((1, -0.6, 0.1), (0.8, 0.75, 0)), ((1, 0, -0.8), (0.62, 1.0, -0.72)), ((0.62, 0, 1), (0, 1.1, 1.04)))]

    def shell(g=0.0):
        return facets(planes, g).round(0.05 + g * 0.5, 5)
    m.part("trunk", "Body", piece="body", error=0.005, share=0.45)
    hull = shell()
    if is_fine():
        hull = hull - [slab(shell, "y", y, 0.012, 0.012) for y in (0.80, 1.05)]
    m.add(hull, "graphite")
    at = (0.0, 0.53, 0.30)
    m.add(lathe([(0, -0.40), (0.13, -0.40), (0.16, -0.36), (0.16, 0.36), (0.13, 0.40), (0, 0.40)], "x", 72, at), "gun")
    m.fine(lambda: [ring(0.162, 0.010, "x", (x, at[1], at[2])) for x in np.linspace(-0.24, 0.24, 9)], "copper")
    m.part("flank", "Body", True, piece="body", error=0.0025)
    for low, high, paint in ((0.10, 0.50, "ivory"), (-0.62, -0.22, "emerald")):
        region = [(0.76, low), (1.20, low), (1.20, high), (0.76, high)]
        armour = pad(shell, region, "x", 0.3, 1.5, 0.05, 0.018, 0.02)
        if is_fine():
            armour = armour - (line(region, "x", 0.2, 1.6, 0.045) - shell(0.04))
        m.add(armour, paint)
        m.fine(lambda: bolts(armour, [(3, y, z) for y in (0.80, 1.16) for z in (low + 0.04, high - 0.04)], (-1, 0, 0), 0.012), "steel")
    m.add(hose([(0.3, 0.52, 0.3), (0.34, 0.47, 0.1), (0.32, 0.5, -0.25), (0.26, 0.62, -0.55)], 0.038), "rubber")
    m.add(tube(curve([(0.14, 0.52, 0.3), (0.16, 0.49, 0.0), (0.12, 0.56, -0.4)]), 0.024), "copper")
    m.part("socket", "Body", True, piece="body")
    m.add(lathe([(0, 0.6), (0.27, 0.6), (0.27, 0.86), (0.25, 0.89), (0.2, 0.90), (0.17, 0.90), (0.17, 1.02), (0, 1.02)], "x", 96, (0, 1.03, 0)), "gun")
    m.add(lathe([(0.185, 0.87), (0.235, 0.87), (0.228, 0.912), (0.192, 0.912)], "x", 96, (0, 1.03, 0)), "copper")


def _dome(g=0.0):
    """Its shell is a wedge in front, so that its shields do not cut it when they come back at each step."""
    planes = [((0, 1, 0), (0, 1.74, 0)), ((0, 1, 0.62), (0, 1.7, 0.36)), ((0, 1, -0.5), (0, 1.7, -0.5)), ((0, 0.25, 1), (0, 1.5, 0.86)), ((0, 0.25, -1), (0, 1.5, -0.94)), ((0, -1, 0), (0, 1.2, 0)),
              *sides(((0.42, 1, 0), (0.62, 1.74, 0)), ((1.1, 1, 0), (1.27, 1.52, 0)), ((1, 0.3, 0), (1.47, 1.4, 0)), ((1, 0.2, 1), (0.9, 1.5, 0.4)), ((1, 0.3, -0.9), (1.08, 1.5, -0.78)))]
    return facets(planes, g - 0.045).round(0.06 + 0.5 * g, 5)


def _under(by=0.0):
    """What is not shell: under it there is room for its shoulders."""
    return facets([((0, 1, 0), (0, 1.36 - by, 0)), *sides(((0.32, 1, 0), (0.95, 1.36 - by, 0)), ((1, 0, 0), (3, 0, 0))), ((0, -1, 0), (0, 0.5, 0)), ((0, 0, 1), (0, 0, 2)), ((0, 0, -1), (0, 0, -2))])


def _shell(m):
    """It goes over its shoulders, with scales that overlap from the front to the back."""
    m.part("shell", "Body", piece="body", error=0.005, share=0.55)
    m.add(_dome() - _under(), "graphite")
    m.part("scales", "Body", True, piece="body", share=1.1, error=0.0028)
    for k, (low, high) in enumerate(((-1.0, -0.40), (-0.37, 0.265), (0.295, 1.1))):
        # In (z, x): they lean back towards their sides.
        region = [(low, 0.50), (high, 0.50), (high - 0.3, 1.75), (low - 0.3, 1.75)]
        thick = 0.055
        armour = pad(_dome, region, "y", 1.0, 2.2, thick, 0.022, 0.03) - _under(-0.012)
        if is_fine():
            armour = armour - ((line(region, "y", 0.9, 2.3, 0.055) - _dome(thick - 0.012)) - box(9, 0.8, 9, at=(0, 1.05, 0)))
        rim = prism([(high - 0.10, 0.3), (high + 0.3, 0.3), (high - 0.05, 1.9), (high - 0.435, 1.9)], 0.5, 2.5, "y")
        if k == 2:
            # The one in front has it at its side, where the shield is not over it.
            rim = prism([(0.0, 1.13), (2.0, 1.13), (2.0, 1.24), (0.0, 1.24)], 0.5, 2.5, "y")
        m.add(armour - rim, "emerald")
        m.add(armour & rim, "ivory")
        spots = (((0.62, -0.80), (0.62, -0.53), (0.95, -0.62)), ((0.62, -0.32), (0.62, 0.10), (0.95, -0.40), (0.95, 0.0)), ((0.62, 0.34), (0.62, 0.62), (0.95, 0.28)))[k]
        m.fine(lambda: bolts(armour, [(x, 3, z) for x, z in spots], (0, -1, 0), 0.014), "steel")
    grate = [(0.32, 0.05), (1.1, 0.05), (1.1, 0.475), (0.32, 0.475)]
    lid = pad(_dome, grate, "y", 1.38, 2.2, 0.045, 0.018, 0.02)
    if is_fine():
        lid = lid - [box(0.33, 1.0, 0.026, at=(0.262, 1.75, z), corner=0.012) - _dome(0.02) for z in (0.42, 0.475, 0.53, 0.585, 0.64)]
    m.add(lid, "ivory")
    m.part("nape", "Body", piece="body", share=0.9, error=0.0028)
    nape = [(-1.2, -0.47), (-0.60, -0.47), (-0.52, -0.3), (-0.52, 0.3), (-0.60, 0.47), (-1.2, 0.47)]
    cover = pad(_dome, nape, "y", 1.38, 2.2, 0.05, 0.02, 0.02)
    if is_fine():
        cover = cover - [box(0.44, 1.0, 0.028, at=(0, 1.75, z), corner=0.013) - _dome(0.02) for z in (-0.66, -0.715, -0.77)]
    m.add(cover, "ivory")
    m.fine(lambda: bolts(cover, [(s * 0.40, 3, z) for s in (1, -1) for z in (-0.64, -0.82)], (0, -1, 0), 0.014), "steel")
    # A line of light along its border, under the scales.
    strip = facets([((0.32, 1, 0), (0.95, 1.43, 0)), ((-0.32, -1, 0), (0.95, 1.385, 0)), ((1, 0, 0), (2, 0, 0)), ((-1, 0, 0), (0.62, 0, 0)), ((0, 0, 1), (0, 0, 2)), ((0, 0, -1), (0, 0, -2))])
    m.lamp((_dome(0.068) - _dome(-0.03)) & strip, LINE, LINES)


def _head(m):
    """Low and wide, drawn back under its shell: a single band of light from side to side."""
    planes = [((0, 1, 0.42), (0, 1.3, 1.02)), ((0, -1, 0.25), (0, 0.72, 1.0)), ((0, 0.25, 1), (0, 1.05, 1.2)), ((0, -0.7, 1), (0, 0.9, 1.2)), ((0, 0, -1), (0, 1, 0.7)),
              *sides(((1, 0.1, 0.55), (0.52, 1, 0.98)), ((1, -0.8, 0.2), (0.46, 0.8, 0.98)), ((1, 1.1, 0.3), (0.44, 1.24, 0.95)))]

    def skull(g=0.0):
        return facets(planes, g).round(0.045 + g * 0.5, 5)
    m.part("skull", "Body", piece="body", share=1.5, error=0.0022)
    slit = [(-0.75, 1.0), (0.75, 1.0), (0.75, 1.11), (0.0, 1.085), (-0.75, 1.11)]
    m.add(skull() - (prism(slit, 0.80, 1.6) - skull(-0.05)), "graphite")
    m.lamp(inlay(skull, prism(slit, 0.85, 1.6, "z", 0.0, 0.006), -0.08, -0.014), 2.6, EYES, error=0.0016)
    brow = [(-0.75, 1.145), (0.0, 1.118), (0.75, 1.145), (0.75, 1.6), (-0.75, 1.6)]
    cowl = pad(skull, brow, "z", 0.74, 1.6, 0.06, 0.018, 0.012)
    if is_fine():
        cowl = cowl - (line(brow, "z", 0.7, 1.7, 0.045) - skull(0.048))
    crest = box(0.17, 3, 3, at=(0, 1, 1))
    m.add(cowl - crest, "emerald")
    m.add(cowl & crest, "ivory")
    guard = pad(skull, [(-0.34, 0.962), (0.34, 0.962), (0.2, 0.7), (-0.2, 0.7)], "z", 0.9, 1.6, 0.05, 0.016, 0.015)
    if is_fine():
        guard = guard - [box(0.024, 0.11, 1, at=(x, 0.85, 1.2), corner=0.011) - skull(0.015) for x in np.linspace(-0.12, 0.12, 5)]
    m.add(guard, "ivory")
    m.fine(lambda: bolts(cowl, [(x, 1.19, 3) for x in (-0.36, -0.16, 0.16, 0.36)], (0, 0, -1), 0.012) + bolts(guard, [(s * x, y, 3) for s in (1, -1) for x, y in ((0.26, 0.92), (0.165, 0.745))], (0, 0, -1), 0.012), "steel")
    m.part("jowl", "Body", True, piece="body", share=0.9)
    m.add(pad(skull, [(0.38, 0.962), (0.7, 0.962), (0.7, 0.68), (0.235, 0.68)], "z", 0.77, 1.6, 0.035, 0.014, 0.012), "gun")
    m.add(hose([(0.4, 0.8, 1.02), (0.56, 0.74, 0.95), (0.6, 0.8, 0.76), (0.5, 0.88, 0.62)], 0.042), "rubber")


def _rear(m):
    """Its weak side: the cell that feeds the arch lies across its back, behind glass."""
    planes = [((0, 1, 0.1), (0, 1.12, -0.7)), ((0, -1, 0), (0, 0.55, 0)), ((0, 0, -1), (0, 0.8, -0.9)), ((0, 0, 1), (0, 0.8, -0.35)), *sides(((1, 0.2, -0.2), (0.46, 0.85, -0.7)))]

    def hips(g=0.0):
        return facets(planes, g).round(0.05 + 0.5 * g, 4)
    m.part("hips", "Bone.001", piece="body", share=0.45, error=0.004)
    m.add(hips(), "graphite")
    plated = [(-0.30, 0.62), (0.30, 0.62), (0.30, 0.90), (-0.30, 0.90)]
    cover = pad(hips, plated, "z", -1.4, -0.6, 0.04, 0.014, 0.03)
    if is_fine():
        cover = cover - [box(0.36, 0.024, 1, at=(0, y, -1.2), corner=0.011) - hips(0.012) for y in (0.70, 0.76, 0.82)]
    m.add(cover, "ivory")
    m.part("knee", "Bone.001", True, piece="body", share=0.6)
    m.add(drum(0.14, 0.3, 0.57, "x", 60, (0, sentinel.KNEE[1], sentinel.KNEE[2]), 0.02), "gun")
    at = (0, 1.16, -1.14)
    m.part("tank", "FuelTank", piece="tank", error=0.0035)
    m.lamp(drum(0.19, -0.32, 0.32, "x", 40, at), 1.8, FUEL)
    for k in (-1, 0, 1):
        x = 0.16 * k
        m.add(lathe([(0.17, x - 0.026), (0.225, x - 0.026), (0.235, x - 0.016), (0.235, x + 0.016), (0.225, x + 0.026), (0.17, x + 0.026)], "x", 80, at), "gun")
    for angle in (35.0, 100.0, 165.0):
        a = np.radians(angle)
        m.add(box(0.60, 0.05, 0.05, corner=0.008).turn("x", angle).move(0.0, at[1] + np.cos(a) * 0.235, at[2] - np.sin(a) * 0.235), "emerald")
    m.part("cap", "FuelTank", True, piece="tank", error=0.003)
    end = lathe([(0, 0.28), (0.235, 0.28), (0.25, 0.295), (0.25, 0.41), (0.24, 0.44), (0.2, 0.47), (0.1, 0.47), (0.1, 0.51), (0, 0.51)], "x", 96, at)
    band = drum(0.4, 0.325, 0.375, "x", 40, at)
    m.add(end - band, "ivory")
    m.add(end & band, "emerald")
    m.fine(lambda: screws((0.47, at[1], at[2]), "x", 6, 0.155, 0.018), "steel")
    m.add(box(0.1, 0.32, 0.3, at=(0.3, 1.0, -0.98), corner=0.014), "graphite")
    m.add(hose([(0.42, 1.2, -1.14), (0.62, 1.24, -1.12), (0.76, 1.45, -0.95), (0.66, 1.62, -0.84)], 0.042, 0.028), "copper")


def _lean(solid):
    return solid.turn("x", ARCH_LEAN, (0, ARCH[1], ARCH_Z))


def _arc(inner, outer, low, high, first=-14.0, last=194.0, edge=0.0):
    """Part of a ring around the middle of the arch: between two radii, two depths and two angles."""
    return _lean(plate(arc(ARCH, inner, outer, first, last), ARCH_Z + low, ARCH_Z + high, "z", 0.0, edge, edge))


def _arch(m):
    """What throws the dome: half a ring that stands on its back, with a lens on it every so many degrees."""
    r = ARCH_RADIUS
    m.part("arch", "Body", piece="body", share=0.8, error=0.003)
    m.add(_arc(r - 0.085, r + 0.085, -0.075, 0.075, edge=0.018), "gun")
    m.add(_arc(r - 0.115, r - 0.078, -0.045, 0.045), "steel")
    m.lamp(_arc(r - 0.036, r + 0.010, 0.05, 0.092), LINE, LINES)
    # Between the lenses, plates that cover its outside.
    m.part("covers", "Body", True, piece="body", share=1.0, error=0.003)
    for low, high in ((21.0, 37.0), (61.0, 78.0)):
        cover = _arc(r + 0.035, r + 0.140, -0.100, 0.100, low, high, 0.022)
        m.add(cover, "emerald")
        spots = [np.array(ARCH) + (r + 0.09) * np.array([np.cos(np.radians(a)), np.sin(np.radians(a))]) for a in (low + 2.5, high - 2.5)]
        m.fine(lambda: bolts(cover, [(x, y, 3) for x, y in spots], (0, 0, -1), 0.014), "steel")
    # Each lens looks ahead from a shield, that points outwards.
    for angle in LENS_ANGLES:
        m.part("lens%d" % angle, "Body", angle != 90.0, piece="body", share=1.2, error=0.0028)
        a = np.radians(angle)

        def put(solid, a=a, angle=angle):
            at = [ARCH[0] + np.cos(a) * r, ARCH[1] + np.sin(a) * r, ARCH_Z]
            return _lean(solid.warp(lambda p: p * LENS_SIZE).turn("z", angle - 90.0).move(*at))
        outline = [(-0.16, -0.13), (0.16, -0.13), (0.205, 0.05), (0.09, 0.3), (-0.09, 0.3), (-0.205, 0.05)]
        head = plate(outline, -0.11, 0.11, "z", 0.02, 0.022, 0.016)
        if is_fine():
            head = head - line(outline, "z", 0.102, 0.3, 0.022, 0.006) - drum(0.127, 0.06, 0.3, "z", 64)
        m.add(put(head), "ivory")
        m.add(put(lathe([(0.09, 0.05), (0.126, 0.05), (0.126, 0.135), (0.119, 0.148), (0.108, 0.150), (0.094, 0.13)], "z", 64)), "gun")
        bulge = np.linspace(0.0, 0.82, 8 if is_fine() else 4)
        m.lamp(put(lathe([(0.0, 0.05), (0.099, 0.05)] + [(0.135 * np.sin(t), 0.009 + 0.135 * np.cos(t)) for t in bulge[::-1]], "z", 28)), 2.9, LENSES)
    # Its feet, on the shell, and the bars that hold it from behind.
    z = ARCH_Z
    m.part("arch_foot", "Body", True, piece="body", share=0.7, error=0.003)
    foot = facets([((0, 1, 0), (0, 1.72, 0)), ((0, -1, 0), (0, 1.34, 0)), ((0, 0, 1), (0, 0, z + 0.15)), ((0, 0, -1), (0, 0, z - 0.17)), ((-1, 0.6, 0), (1.12, 1.36, 0)), ((1, -0.7, 0), (1.48, 1.36, 0))]).round(0.022)
    m.add(foot, "gun")
    case, bar = piston((1.42, 1.5, z - 0.12), (1.46, 2.66, z + 0.05), 0.056, 0.034, 0.5)
    m.add(case, "gun")
    m.add(bar, "steel")
    m.add(hose([(0.92, 1.48, -0.86), (1.16, 1.7, -1.22), (1.25, 2.35, -1.16), (1.18, 3.02, -0.78)], 0.034, 0.028), "copper")


def _cannon(m):
    """Small: it hardly ever shoots."""
    m.part("turntable", "Body", piece="body", share=0.7)
    m.add(lathe([(0, 1.62), (0.4, 1.62), (0.4, 1.755), (0.385, 1.78), (0.36, 1.79), (0, 1.79)], "y", 96, (0, 0, -0.12)), "gun")
    m.fine(lambda: [lathe([(0.355, 1.78), (0.380, 1.78), (0.374, 1.80), (0.36, 1.80)], "y", 96, (0, 0, -0.12))], "copper")
    m.part("breech", "Cannon-TrackTurret", piece="cannon", share=0.7)
    m.add(box(0.36, 0.2, 0.26, at=(0, 1.9, -0.36), corner=0.03).round(0.02), "gun")
    m.part("cheek", "Cannon-TrackTurret", True, piece="cannon", share=1.0)
    m.add(plate([(1.78, -0.42), (1.78, 0.2), (1.92, 0.26), (2.05, 0.18), (2.08, -0.05), (1.98, -0.46)], 0.17, 0.25, "x", 0.02, 0.016), "graphite")
    lid = [(1.82, -0.39), (1.82, 0.12), (1.98, 0.16), (2.04, -0.04), (1.955, -0.41)]
    cover = plate(lid, 0.24, 0.298, "x", 0.015, 0.016)
    if is_fine():
        cover = cover - line(lid, "x", 0.288, 0.5, 0.028)
    m.add(cover, "emerald")
    m.fine(lambda: bolts(cover, [(2, 1.86, 0.06), (2, 1.86, -0.34)], (-1, 0, 0), 0.012), "steel")
    m.part("cradle", "Cannon_TrackElevation", piece="cannon", share=0.6)
    m.add(box(0.32, 0.2, 0.4, at=(0, 1.95, 0.02), corner=0.03), "graphite")
    m.add(tube([(0.0, 1.835, 0.1), (0.0, 1.835, 0.60), (0.0, 1.835, 0.62)], [0.04, 0.04, 0.034], 24), "gun")
    m.part("barrel", "CannonAnimRecoil", piece="cannon", share=0.9)
    m.add(rod((0.0, 1.835, 0.6), (0.0, 1.835, 1.0), 0.024), "steel")
    m.add(lathe([(0.05, 0.2), (0.115, 0.2), (0.128, 0.215), (0.128, 0.50), (0.112, 0.53), (0.05, 0.54)], "z", 64, (0, 1.95, 0)), "ivory")
    m.fine(lambda: [ring(0.128, 0.007, "z", (0, 1.95, z)) for z in (0.26, 0.44)], "steel")
    m.add(drum(0.05, 0.2, 1.22, "z", 40, (0, 1.95, 0)), "steel")
    for k in range(4):
        z = 0.61 + 0.13 * k
        m.lamp(lathe([(0.0, z - 0.038), (0.084, z - 0.038), (0.09, z - 0.028), (0.09, z + 0.028), (0.084, z + 0.038), (0.0, z + 0.038)], "z", 24, (0, 1.95, 0)), LINE * 1.2, (k + 0.5) / 4.5)
        m.add(lathe([(0.03, z + 0.045), (0.098, z + 0.045), (0.104, z + 0.052), (0.104, z + 0.078), (0.098, z + 0.085), (0.03, z + 0.085)], "z", 48, (0, 1.95, 0)), "gun")
    muzzle = lathe([(0.055, 1.10), (0.12, 1.10), (0.14, 1.125), (0.145, 1.15), (0.145, 1.28), (0.135, 1.31), (0.115, 1.33), (0.055, 1.33)], "z", 72, (0, 1.95, 0))
    if is_fine():
        muzzle = muzzle - [box(0.06, 0.04, 0.09, at=(0.15, 0, 1.21)).turn("z", a).move(y=1.95) for a in range(0, 360, 60)]
    m.add(muzzle, "steel")
    m.lamp(ring(0.088, 0.018, "z", (0, 1.95, 1.33), 28, 8), LINE, 0.98)


OUTER = [(0.92, 0.26), (1.78, 0.26), (2.08, 0.62), (2.14, 1.3), (1.98, 1.84), (1.74, 2.08), (0.98, 1.96), (0.76, 1.66), (0.74, 0.5)]
WINDOW = [(0.95, 0.86), (1.2, 0.68), (1.68, 0.68), (1.9, 0.92), (1.9, 1.44), (1.68, 1.66), (1.2, 1.6), (0.95, 1.42)]


def _shields(m):
    """As wide as doors, with cells as those of the dome in the middle."""
    middle = np.array([1.42, 1.16])

    def bent(solid):
        solid = solid.sliced("x", np.arange(0.86, 2.1, 0.14)).sliced("y", (0.6, 0.9, 1.45, 1.75))
        return solid.warp(lambda p: np.column_stack([p[:, 0], p[:, 1], p[:, 2] - 0.3 * (p[:, 0] - middle[0]) ** 2 - 0.08 * (p[:, 1] - middle[1]) ** 2]))
    m.part("shield", "L-Shield", True, piece="shield_l", share=1.3, error=0.0028)
    m.add(bent(prism(OUTER, 0.93, 0.985, "z", 0.03, -0.012)), "graphite")
    frame = plate(OUTER, 0.945, 1.055, "z", 0.035, 0.026, 0.02) - prism(OUTER, 0.9, 1.2, "z", 0.03, -0.105)
    m.add(bent(frame), "emerald")
    m.fine(lambda: [bent(one) for one in bolts(frame, along(_inwards(OUTER, 0.052), 0.21), (0, 0, -1), 0.014)], "steel")
    # Two plates, above and below, and between them the emitter: a field of cells in a frame of light.
    whole = plate(_inwards(OUTER, 0.118), 0.95, 1.050, "z", 0.025, 0.022) - prism(WINDOW, 0.9, 1.2, "z", 0.015, 0.060)
    if is_fine():
        whole = whole - line(_inwards(OUTER, 0.118), "z", 1.040, 1.2, 0.05) - box(3, 0.02, 0.4, at=(1.42, 1.16, 1.2))
    m.add(bent(whole), "ivory")
    m.fine(lambda: [bent(one) for one in bolts(whole, [(1.08, 1.76, 3), (1.72, 1.90, 3), (1.87, 1.66, 3), (0.96, 0.50, 3), (1.42, 0.43, 3), (1.86, 0.58, 3)], (0, 0, -1), 0.017)], "steel")
    m.add(bent(prism(WINDOW, 0.95, 1.026, "z", 0.015, 0.056) - prism(WINDOW, 0.9, 1.2, "z", 0.015, 0.012)), "gun")
    m.lamp(bent(prism(WINDOW, 0.95, 1.034, "z", 0.015, 0.016) - prism(WINDOW, 0.9, 1.2, "z", 0.015, -0.024)), LINE, LINES)
    inside = prism(WINDOW, 0.9, 1.2, "z", 0.015, -0.028)
    if is_fine():
        size = 0.098
        cells = []
        for row in range(-7, 8):
            for column in range(-4, 5):
                x, y = middle[0] + size * 3.0 ** 0.5 * (column + 0.5 * (row % 2)), middle[1] + size * 1.5 * row
                corners = [(x + (size - 0.007) * np.cos(a), y + (size - 0.007) * np.sin(a)) for a in np.radians(np.arange(30, 390, 60))]
                cell = plate(corners, 0.95, 1.016, "z", 0.0, 0.010) & inside
                if not cell.is_empty:
                    cells.append(bent(cell))
        m.add(bent(prism(WINDOW, 0.95, 1.002, "z", 0.015, -0.026)), "graphite")
        m.add(cells, "emerald")
    else:
        m.add(bent(prism(WINDOW, 0.95, 1.016, "z", 0.015, -0.026)), "emerald")
    # In its middle, a boss with a lens.
    at = (*middle, 0.0)
    boss = lathe([(0, 0.98), (0.2, 0.98), (0.21, 0.99), (0.21, 1.045), (0.2, 1.065), (0.17, 1.09), (0.125, 1.095), (0.112, 1.085), (0.112, 1.05), (0, 1.05)], "z", 88, at)
    m.add(boss, "ivory")
    m.lamp(lathe([(0, 1.03), (0.106, 1.03), (0.106, 1.080), (0.06, 1.100), (0, 1.106)], "z", 28, at), 2.6, LENSES)
    m.fine(lambda: bolts(boss, [(middle[0] + 0.178 * np.cos(a), middle[1] + 0.178 * np.sin(a), 3) for a in np.radians(np.arange(30, 390, 60))], (0, 0, -1), 0.016), "steel")
    # What carries it, seen from behind.
    m.part("strut", "L-Shield", True, piece="shield_l", share=0.6, error=0.0035)
    m.add([box(0.08, 1.25, 0.12, at=(x, 1.15, 0.87), corner=0.014) for x in (1.16, 1.68)], "gun")
    m.add([box(0.66, 0.09, 0.09, at=(1.42, y, 0.86), corner=0.014) for y in (0.75, 1.2, 1.65)], "graphite")
    m.add(box(0.4, 0.3, 0.24, at=(1.28, 0.68, 0.8), corner=0.03).round(0.02), "ivory")
    m.add(rod((1.06, 0.7, 0.74), (1.5, 0.7, 0.74), 0.085), "gun")
    for x, to in ((1.2, 1.18), (1.38, 1.64)):
        case, bar = piston((x, 0.74, 0.72), (to, 1.62, 0.8), 0.047, 0.027, 0.55)
        m.add(case, "gun")
        m.add(bar, "steel")


def _inwards(points, by):
    return offset(counterclockwise(points), -by)


def _tears(m):
    """Where its pieces come apart."""
    wires = ("ivory", "copper", "emerald", "rubber", "copper")
    tears(m, "tear", [("cannon", (0.0, 1.78, -0.12), ("x", 180.0)), ("body", (0.0, 1.74, -0.12), ("x", 0.0)), ("tank", (0.0, 1.0, -0.92), ("x", 90.0)),
                      ("shield_l", (1.28, 0.70, 0.74), ("x", -90.0)), ("shield_r", (-1.28, 0.70, 0.74), ("x", -90.0))], 0.16, wires)
    tears(m, "joint_tear", [("arm_l", (0.96, 1.03, 0.0), ("z", 90.0)), ("arm_r", (-0.96, 1.03, 0.0), ("z", -90.0)), ("body", (0.98, 1.03, 0.0), ("z", -90.0)), ("body", (-0.98, 1.03, 0.0), ("z", 90.0)),
                            ("leg_l", (0.5, 0.78, -0.83), ("z", 90.0)), ("leg_r", (-0.5, 0.78, -0.83), ("z", -90.0))], 0.13, wires, seed=8)
