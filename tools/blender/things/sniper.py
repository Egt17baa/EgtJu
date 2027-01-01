"""The sniper: a needle of glossy pink that stands in the air around a single eye, with a rail twice as long as its head is wide. It
looks to -z; in the game it is twice as large. Its shots leave from the end of its rail: see MUZZLE in Sniper. Of what is on both
sides, only that at +x is here, but for its needles: they are whole, one up and one down, and each is a piece."""
import math

import numpy as np

from ..model import Model
from ..shapes import bolts, box, drum, facets, is_fine, lathe, plate, prism, ring, rod, sides, tube
from .machinery import coil, hose, line, pad, ribbon, screws, tears

#: The orders of its lights. Those of its rail go from 0, at its breech, to 1: how far its charge has got.
LINES, EYES, IRIS = 1.5, 2.5, 3.5
LINE = 2.3
RAIL = -0.35
MUZZLE = -1.75
#: Where the middle of its eye is.
EYE = 0.02


def build(only=()):
    m = Model(1.0, 2.6)
    for make in (_head, _eye, _needles, _rail, _pods, _tears):
        if not only or make.__name__[1:] in only:
            make(m)
    return m


def _core(g=0.0):
    planes = [((0, 0, 1), (0, 0, 0.36)), ((0, 0, -1), (0, 0, -0.2)), ((0, 1, 0.3), (0, 0.27, 0)), ((0, -1, 0.25), (0, -0.25, 0)),
              *sides(((1, 0, 0.35), (0.22, 0, 0)), ((1, 1, 0.4), (0.155, 0.17, 0)), ((1, -1, 0.4), (0.155, -0.16, 0)))]
    return facets(planes, g - 0.02).round(0.03 + 0.5 * g, 5)


def _head(m):
    m.part("head", "", piece="body", share=0.8, error=0.002)
    m.add(_core() - drum(0.155, -0.6, -0.08, "z", 64, (0, EYE, 0)), "graphite")
    m.add(hose([(0.1, 0.16, 0.3), (0.2, 0.02, 0.44), (0.17, -0.22, 0.5), (0.05, RAIL, 0.4)], 0.024, 0.02, 0.006), "copper")
    m.add(hose([(-0.1, 0.16, 0.3), (-0.2, 0.02, 0.44), (-0.17, -0.22, 0.5), (-0.05, RAIL, 0.4)], 0.024, 0.02, 0.006), "rubber")
    m.part("cheeks", "", True, piece="body", share=1.2, error=0.0014)
    for low, high in ((-0.14, 0.035), (0.055, 0.31)):
        region = [(low, 0.05), (high, 0.05), (high, 0.5), (low, 0.5)]
        armour = pad(_core, region, "y", -0.5, 0.5, 0.028, 0.009, 0.012)
        middle = (low + high) / 2
        if is_fine() and low > 0:
            # It breathes.
            armour = armour - [box(1, 0.013, 0.13, at=(0.5, y, 0.19)) - _core(0.010) for y in (-0.036, 0.0, 0.036)]
        m.add(armour, "pink")
        m.fine(lambda: bolts(_core(0.028), [(1, y, middle if low < 0 else z) for y in (0.075, -0.075) for z in ((0,) if low < 0 else (0.09, 0.28))], (-1, 0, 0), 0.008), "steel")
    m.part("fan", "", piece="body", share=0.7)
    m.add(lathe([(0, 0.33), (0.10, 0.33), (0.118, 0.34), (0.122, 0.36), (0.118, 0.385), (0.10, 0.392), (0.088, 0.385), (0.085, 0.365), (0, 0.362)], "z", 72, (0, EYE, 0)), "gun")
    m.fine(lambda: [box(0.07, 0.013, 0.012, at=(0.05, 0, 0.366)).turn("z", a).move(y=EYE) for a in range(0, 360, 45)] + [drum(0.022, 0.36, 0.38, "z", 32, (0, EYE, 0), 0.004)], "steel")


def _eye(m):
    """Rings, one inside the other, that go inwards."""
    at = (0, EYE, 0)
    m.part("eye", "", piece="body", share=1.2, error=0.0012)
    shell = lathe([(0.15, -0.1), (0.205, -0.1), (0.218, -0.115), (0.222, -0.13), (0.222, -0.265), (0.214, -0.29), (0.2, -0.302), (0.182, -0.302), (0.172, -0.29), (0.16, -0.24)], "z", 112, at)
    if is_fine():
        shell = shell - [box(0.05, 0.022, 0.075, at=(0.222, 0, -0.195)).turn("z", a).move(y=EYE) for a in np.arange(0, 360, 22.5)]
    m.add(shell, "gun")
    m.add(ring(0.202, 0.011, "z", (0, EYE, -0.297), 96, 12), "blush")
    m.lamp(lathe([(0.150, -0.235), (0.176, -0.235), (0.176, -0.285), (0.168, -0.290), (0.156, -0.276)], "z", 48, at), 2.7, EYES)
    m.add(lathe([(0.085, -0.13), (0.158, -0.13), (0.158, -0.235), (0.146, -0.238), (0.098, -0.178)], "z", 80, at), "graphite")
    m.fine(lambda: [lathe([(0.118, -0.19), (0.126, -0.19), (0.126, -0.219), (0.118, -0.209)], "z", 80, at)], "copper")

    def dome(radius, wide):
        t = np.linspace(0.0, math.asin(wide / radius), 10 if is_fine() else 5)
        return lathe([(0.0, -0.12), (wide, -0.12)] + [(radius * math.sin(a), -radius * math.cos(a)) for a in t[::-1]], "z", 64, at)
    m.add(dome(0.205, 0.1), "glass")
    m.lamp(dome(0.211, 0.05), 3.2, IRIS)
    # A hood over it.
    m.part("hood", "", piece="body", share=1.0)
    hood = [(-0.262, 0.08), (-0.225, 0.2), (-0.115, 0.285), (0.115, 0.285), (0.225, 0.2), (0.262, 0.08), (0.237, 0.07), (0.198, 0.175), (0.1, 0.25), (-0.1, 0.25), (-0.198, 0.175), (-0.237, 0.07)]
    m.add(plate(hood, 0.12, 0.40, "z", 0.0, 0.006, 0.006).turn("y", 180), "blush")


#: In (how far from its middle, z): the front of each needle and its back, and its plates: from, to, paint.
NEEDLES = (
    ("shield_l", 1.0, [(0.22, -0.13), (0.62, -0.16), (1.12, -0.04), (1.78, 0.3)], [(0.22, 0.3), (0.72, 0.27), (1.2, 0.3), (1.78, 0.33)], ((0.3, 0.68, "pink"), (0.70, 1.07, "blush"), (1.09, 1.52, "pink"))),
    ("shield_r", -1.0, [(0.24, -0.06), (0.6, -0.12), (1.0, -0.08), (1.77, 0.12)], [(0.24, 0.3), (0.66, 0.26), (1.05, 0.2), (1.77, 0.15)], ((0.42, 0.74, "pink"), (0.76, 1.11, "blush"), (1.13, 1.54, "pink"))))


def _needles(m):
    """One up and one down, that is longer. Their front is a line of light."""
    for piece, side, front, back, plates in NEEDLES:
        fy, fz = np.array(front).T
        by, bz = np.array(back).T
        steps = np.linspace(fy[0], fy[-1], 22)
        smooth = np.ones(3) / 3.0

        def soft(at, values):
            v = np.interp(steps, at, values)
            v[1:-1] = np.convolve(v, smooth, "valid")
            return v
        ahead, behind, wide = soft(fy, fz), soft(by, bz), np.interp(steps, [0.2, 0.6, 1.2, 1.78], [0.075, 0.098, 0.066, 0.006])

        def blade(g=0.0, first=0, side=side, ahead=ahead, behind=behind, wide=wide):
            rows = []
            for y, a, b, w in zip(steps, ahead, behind, wide):
                long = b - a
                edge = min(0.014, w)
                rows.append([(edge + g, side * y, a - g), (w + g, side * y, a + long * 0.36), (w + g, side * y, a + long * 0.62), (edge * 0.6 + g, side * y, b + g),
                             (-edge * 0.6 - g, side * y, b + g), (-w - g, side * y, a + long * 0.62), (-w - g, side * y, a + long * 0.36), (-edge - g, side * y, a - g)])
            return ribbon(rows)
        name = "up" if side > 0 else "down"
        m.part(name, "", piece=piece, share=1.1, error=0.0016)
        m.add(blade(), "graphite")
        for low, high, paint in plates:
            # Their ends slant, and they leave its front bare.
            def region(by, low=low, high=high):
                planes = [((0, side, 0.35), (0, side * high, 0.05)), ((0, -side, -0.35), (0, side * low, 0.05)), ((1, 0, 0), (0.4, 0, 0)), ((-1, 0, 0), (-0.4, 0, 0)), ((0, 0, 1), (0, 0, 0.6))]
                return facets(planes + [((0, 0, -1), (0, 0, -0.6))], by)
            bare = ribbon([[(0.5, side * y, a - 0.4), (0.5, side * y, a + 0.045), (-0.5, side * y, a + 0.045), (-0.5, side * y, a - 0.4)] for y, a in zip([0.0, *steps, 2.0], [ahead[0], *ahead, ahead[-1] + 0.15])])
            thick = 0.022 if low < 1.0 else 0.016
            armour = ((blade(thick) & region(-0.006)) | (blade(thick - 0.008) & region(0.0))) - bare - blade(-0.012)
            if is_fine() and low < 1.0:
                armour = armour - ((blade(1.0) & region(-0.030)) - (blade(2.0) & region(-0.037)) - blade(thick - 0.006) - box(0.03, 9, 9))
            m.add(armour, paint)
            m.fine(lambda: [one for s in (1, -1) for one in bolts(blade(thick), [(s, side * (low + 0.09), 0.10), (s, side * (high - 0.12), 0.13)], (-s, 0, 0), 0.0085)], "steel")
        line_of = ribbon([[(w, side * y, a - 0.016), (w, side * y, a + 0.028), (-w, side * y, a + 0.028), (-w, side * y, a - 0.016)] for y, a, w in zip(steps[1:-1], ahead[1:-1], np.minimum(0.021, wide[1:-1] + 0.006))])
        m.lamp(line_of, LINE, LINES)
        m.part(name + "_root", "", piece="body", share=0.7)
        root = facets([((0, 1, 0), (0, max(side * 0.17, side * 0.33), 0)), ((0, -1, 0), (0, min(side * 0.17, side * 0.33), 0)), ((0, 0, 1), (0, 0, 0.27)), ((0, 0, -1), (0, 0, -0.1)), *sides(((1, side * 0.4, 0), (0.125, side * 0.25, 0)))]).round(0.012)
        m.add(root, "gun")
        m.fine(lambda: [one for s in (1, -1) for one in bolts(root, [(s, side * 0.25, z) for z in (-0.04, 0.08, 0.2)], (-s, 0, 0), 0.015)], "copper")


def _rail(m):
    y = RAIL

    def breech(g=0.0):
        return facets([((0, 0, 1), (0, 0, 0.42)), ((0, 0, -1), (0, 0, -0.16)), ((0, 1, 0.12), (0, y + 0.13, 0)), ((0, -1, 0.2), (0, y - 0.13, 0)),
                       *sides(((1, 0, 0.12), (0.115, y, 0)), ((1, 1, 0.2), (0.08, y + 0.09, 0)), ((1, -1, 0.2), (0.08, y - 0.09, 0)))], g).round(0.016)
    m.part("breech", "", piece="cannon", share=0.9)
    m.add(breech(), "graphite")
    for s in (1, -1):
        region = [(y - 0.075, -0.06), (y + 0.075, -0.06), (y + 0.075, 0.33), (y - 0.075, 0.33)]
        lid = pad(breech, region, "x", 0.0 if s > 0 else -0.5, 0.5 if s > 0 else 0.0, 0.018, 0.007, 0.02)
        stripe = box(1, 1, 0.07, at=(0, y, 0.245))
        m.add(lid - stripe, "blush")
        m.add(lid & stripe, "pink")
        m.fine(lambda: bolts(breech(0.018), [(s, y + a, z) for a in (0.05, -0.05) for z in (-0.03, 0.18, 0.305)], (-s, 0, 0), 0.0075), "steel")
    m.part("rail", "", piece="cannon", share=0.9, error=0.0012)
    for side in (1.0, -1.0):
        planes = [((0, 0, 1), (0, 0, 0.0)), ((0, 0, -1), (0, 0, MUZZLE + 0.12)), ((0, side, -0.022), (0, y + side * 0.100, 0)), ((0, -side, 0), (0, y + side * 0.052, 0)), *sides(((1, 0, -0.012), (0.040, 0, 0)))]
        bar = facets(planes).round(0.009)
        m.add(bar, "gun")
        m.fine(lambda: [one for s in (1, -1) for one in bolts(bar, [(s, y + side * (0.076 + 0.011 * z), z) for z in np.linspace(-1.2, -0.25, 9)], (-s, 0, 0), 0.008)], "copper")
    m.add(drum(0.019, MUZZLE + 0.04, 0.0, "z", 24, (0, y, 0)), "steel")
    # The light goes along it, coil after coil.
    count = 10
    for k in range(count):
        z = -0.25 - 0.13 * k
        m.lamp(lathe([(0.0, z - 0.034), (0.044, z - 0.034), (0.047, z - 0.026), (0.047, z + 0.026), (0.044, z + 0.034), (0.0, z + 0.034)], "z", 16, (0, y, 0)), LINE * 1.2, (k + 0.4) / count)
    for z, paint in ((-0.44, "blush"), (-0.83, "pink"), (-1.22, "blush")):
        clamp = plate([(-0.066, y - 0.118), (0.066, y - 0.118), (0.076, y), (0.066, y + 0.118), (-0.066, y + 0.118), (-0.076, y)], z - 0.030, z + 0.030, "z", 0.012, 0.008, 0.008)
        m.add(clamp - drum(0.048, -2, 0, "z", 32, (0, y, 0)), paint)
    # Its end, with the ring that aims.
    z = MUZZLE
    end = lathe([(0.05, z - 0.02), (0.085, z - 0.02), (0.096, z - 0.002), (0.103, z + 0.02), (0.103, z + 0.12), (0.097, z + 0.142), (0.075, z + 0.17), (0.05, z + 0.17)], "z", 72, (0, y, 0))
    if is_fine():
        end = end - [box(0.05, 0.026, 0.075, at=(0.105, 0, z + 0.07)).turn("z", a).move(y=y) for a in range(30, 390, 60)]
    m.add(end, "steel")
    m.lamp(ring(0.067, 0.014, "z", (0, y, z - 0.022), 28, 8), LINE * 1.2, 0.97)
    aim = lathe([(0.176, z + 0.05), (0.200, z + 0.05), (0.204, z + 0.056), (0.204, z + 0.104), (0.200, z + 0.11), (0.176, z + 0.11), (0.172, z + 0.104), (0.172, z + 0.056)], "z", 88, (0, y, 0))
    m.add([aim & box(0.5, 1, 1, at=(s * 0.30, y, z)) for s in (1, -1)], "pink")
    for turn in (20, -20, 160, -160):
        a = np.radians(turn)
        m.add(rod((math.cos(a) * 0.09, y + math.sin(a) * 0.09, z + 0.08), (math.cos(a) * 0.185, y + math.sin(a) * 0.185, z + 0.08), 0.012), "gun")
    # What holds it to the head.
    m.part("yoke", "", piece="cannon", share=0.7)
    arm = plate([(y + 0.05, -0.1), (y + 0.05, 0.28), (-0.12, 0.2), (-0.12, -0.08)], 0.056, 0.104, "x", 0.014, 0.008, 0.008)
    m.add([arm, arm.mirror()], "gun")
    m.add(rod((0.0, -0.14, -0.2), (0.0, y + 0.11, -0.62), 0.022), "steel")


def _pods(m):
    """Two small ones that keep it upright."""
    m.part("arm", "", True, piece="pod_l", share=0.7)
    m.add(plate([(0.12, -0.025), (0.44, 0.015), (0.44, 0.070), (0.12, 0.05)], 0.04, 0.16, "z", 0.0, 0.010, 0.010), "gun")

    def shape(g=0.0):
        return facets([((0, 1, 0.25), (0, 0.2, 0.1)), ((0, -1, 0.25), (0, -0.15, 0.1)), ((0, 0, -1), (0, 0, -0.1)), ((1, 0, 0.2), (0.52, 0, 0.1)), ((-1, 0, 0.2), (0.42, 0, 0.1)), ((0, 0, 1), (0, 0, 0.42)),
                       ((1, 0, -0.7), (0.52, 0, 0.0)), ((-1, 0, -0.7), (0.42, 0, 0))], g)
    m.part("pod", "", True, piece="pod_l", share=1.0)
    whole = shape().round(0.014)
    band = box(1, 1, 0.06, at=(0.47, 0, 0.215))
    if is_fine():
        whole = whole - ((box(1, 1, 0.007, at=(0.47, 0, 0.175)) | box(1, 1, 0.007, at=(0.47, 0, 0.255))) - shape(-0.007))
    m.add(whole - band, "pink")
    m.add(whole & band, "blush")
    m.fine(lambda: bolts(shape(), [(1, 0.10, 0.10), (1, -0.05, 0.10)], (-1, 0, 0), 0.0085), "steel")
    m.lamp(box(0.03, 0.2, 0.03, at=(0.47, 0.025, -0.088)), LINE, LINES)


def _tears(m):
    """Where its pieces come apart."""
    wires = ("blush", "copper", "pink", "rubber")
    tears(m, "tear", [("shield_l", (0.0, 0.31, 0.09), ("z", 180.0)), ("shield_r", (0.0, -0.33, 0.12), ("z", 0.0)), ("body", (0.0, 0.29, 0.09), ("z", 0.0)), ("body", (0.0, -0.29, 0.12), ("z", 180.0)),
                      ("pod_l", (0.16, 0.012, 0.10), ("z", 90.0)), ("pod_r", (-0.16, 0.012, 0.10), ("z", -90.0)), ("cannon", (0.0, -0.20, 0.10), ("z", 0.0))], 0.06, wires)
