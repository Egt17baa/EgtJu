"""VEGA-7, in the pose in which its skeleton was bound: it looks to +z, its left is +x and its arms are open.

A white shell in panels, with a gap between them, over a machine of dark metal that is seen in its joints: bellows, pistons
and cables. The lights of its body go out from the feet up as it loses health: the order of each one says when, from 0 to 1.
Of what is on both sides, only the left one is here."""
import numpy as np

from ..model import Model, again, between, blend
from ..shapes import (around, ball, bolt, bolts, box, curve, drum, gap, inlay, is_fine, lathe, loft, prism, ring, rod, slab, strokes, together, tube, under)

#: The orders of what does not tell the health: what is always lit, and the eyes, that add how high each point is.
ALWAYS, EYE = 1.5, 2.5
#: How bright the main lines are, and the thin ones.
LINE, FINE = 3.0, 2.2


def build(only=()):
    """only: the names of what is wanted of it, to look at it sooner."""
    m = Model()
    for make in (_head, _neck, _chest, _belly, _pack, _shoulder, _arm, _bracer, _bare_arm, _hand, _hips, _thigh, _knee, _shin, _foot):
        if not only or make.__name__[1:] in only:
            make(m)
    return m


def _mirrored(points):
    return [(-x, y) for x, y in points]


def _head(m):
    m.part("head", "head.001", share=1.5, error=0.0009)

    def helmet(g=0.0):
        """A pebble, wider than tall."""
        return loft("y", [(1.520, (0.0, 0.0), (0.095, 0.112, 0.170, 0.170), 2.8), (1.550, (0.0, 0.0), (0.138, 0.168, 0.232, 0.232), 3.0),
                          (1.62, (0.0, 0.0), (0.162, 0.202, 0.268, 0.268), 3.2), (1.73, (0.0, 0.0), (0.169, 0.213, 0.279, 0.279), 3.3),
                          (1.82, (0.0, 0.0), (0.160, 0.196, 0.268, 0.268), 3.2), (1.876, (0.0, 0.0), (0.130, 0.156, 0.234, 0.234), 3.0),
                          (1.912, (0.0, 0.0), (0.082, 0.096, 0.172, 0.172), 2.7)], g, 220, 110, (0.018, 0.020))
    # Its face is a mask with two windows, and not a screen: the crest comes down between them as the nose of a helmet.
    window = [(0.05, 1.668), (0.112, 1.634), (0.198, 1.656), (0.256, 1.752), (0.222, 1.838), (0.05, 1.836)]
    sides = [window, _mirrored(window)]
    jaw = [(-0.10, 1.40), (0.10, 1.40), (0.122, 1.582), (0.088, 1.618), (-0.088, 1.618), (-0.122, 1.582)]
    crest = [(-0.028, 1.60), (0.028, 1.60), (0.05, 1.855), (0.05, 2.1), (-0.05, 2.1), (-0.05, 1.855)]
    tail = [(-0.05, 1.852), (0.05, 1.852), (0.05, 2.1), (-0.05, 2.1)]
    ridge = prism(crest, 0.0, 0.4, corner=0.004) | prism(tail, -0.4, 0.02, corner=0.012)
    ridge_out = prism(crest, 0.0, 0.4, grow=0.003) | prism(tail, -0.4, 0.02, corner=0.012, grow=0.003)
    line = [(-0.5, 1.2), (0.5, 1.2), (0.5, 1.716), (0.102, 1.716), (0.056, 1.656), (-0.056, 1.656), (-0.102, 1.716), (-0.5, 1.716)]
    behind = box(0.9, 0.9, 0.36, at=(0, 1.7, -0.20))
    vent = [(-0.088, 1.748), (0.088, 1.748), (0.074, 1.826), (-0.074, 1.826)]
    body = helmet()
    windows = [prism(w, 0.02, 0.4, corner=0.02) for w in sides]
    shell = body - [w - helmet(-0.013) for w in windows]
    shell = shell - [ridge_out - helmet(-0.012), prism(jaw, 0.0, 0.4, corner=0.01, grow=0.003) - helmet(-0.012),
                     prism(vent, -0.4, -0.05, corner=0.012) - helmet(-0.012), gap(helmet, line, "z", -0.4, -0.03, 0.019, 0.006)]
    lower = box(0.9, 0.4, 0.9, at=(0, 1.3965, 0))
    upper = box(0.9, 0.5, 0.9, at=(0, 1.8515, 0))
    white, pearl = shell & upper, shell & lower
    if is_fine():
        white = white - [slab(helmet, "z", -0.018, 0.0045), slab(helmet, "x", 0.152, 0.004) - box(0.9, 0.9, 0.5, at=(0, 1.7, 0.2321)),
                         slab(helmet, "x", -0.152, 0.004) - box(0.9, 0.9, 0.5, at=(0, 1.7, 0.2321))]
    m.add(white, "white")
    m.add(pearl, "pearl")
    m.add(under(helmet, 0.0075), "rubber")
    for w in sides:
        m.add(inlay(helmet, prism(w, 0.02, 0.4, corner=0.02, grow=-0.001), -0.03, -0.0055), "glass")
        m.add(inlay(helmet, prism(w, 0.02, 0.4, corner=0.02, grow=0.0055) - prism(w, 0.0, 0.5, corner=0.02, grow=-0.0045), -0.02, 0.0022), "graphite")
    m.add(inlay(helmet, ridge, -0.02, 0.0095) - ([slab(lambda g: helmet(g + 0.0095), "z", 0.075, 0.004, 0.004)] if is_fine() else []), "blue")
    m.lamp(inlay(helmet, box(0.02, 0.6, 0.19, at=(0, 2.0, -0.012), corner=0.0), 0.0, 0.0125), FINE, 0.98)
    chin = inlay(helmet, prism(jaw, 0.0, 0.4, corner=0.01), -0.02, 0.0085)
    if is_fine():
        chin = chin - [prism([(x - 0.007, 1.547), (x + 0.007, 1.547), (x + 0.007, 1.592), (x - 0.007, 1.592)], 0.0, 0.4, corner=0.006) - helmet(-0.004)
                       for x in (-0.054, -0.027, 0.0, 0.027, 0.054)]
    m.add(chin, "graphite")
    for x in (-0.118, 0.118):
        eye = [(x - 0.031, 1.692), (x + 0.031, 1.692), (x + 0.031, 1.808), (x - 0.031, 1.808)]
        m.lamp(inlay(helmet, prism(eye, 0.1, 0.4, corner=0.018), -0.012, 0.0005), 4.2, lambda p: EYE + (p[:, 1] - 1.75) / 0.058 * 0.4)
    # Behind: a line from ear to ear that goes down in the middle, and what lets its heat out.
    m.lamp((prism(line, -0.4, -0.03, grow=0.0055) - prism(line, -0.5, 0.1, grow=-0.0055)) & (helmet(0.0035) - helmet(-0.009)) & behind, LINE, 0.9)
    m.lamp((helmet(0.0035) - helmet(-0.008)) & box(0.9, 0.0105, 0.36, at=(0, 1.599, -0.20)), FINE, 0.92)
    m.add(inlay(helmet, prism(vent, -0.4, -0.05, corner=0.012, grow=-0.0012), -0.02, -0.0105), "rubber")
    for y in (1.760, 1.779, 1.798, 1.816):
        m.add(inlay(helmet, prism(vent, -0.4, -0.05, corner=0.012, grow=-0.0012) & box(0.4, 0.0085, 0.6, at=(0, y, -0.2)).turn("x", 0), -0.013, -0.001), "gun")
    m.fine(lambda: bolts(body, [(s * 0.128, 1.80, -1.0) for s in (1, -1)] + [(s * 0.112, 1.625, -1.0) for s in (1, -1)], (0, 0, 1), 0.0062), "steel")
    m.fine(lambda: bolts(body, [(s * 0.21, 1.625, 1.0) for s in (1, -1)], (0, 0, -1), 0.0058), "steel")

    # The drums at its ears.
    m.part("ear", "head.001", twin=True, share=1.2, error=0.0011)
    at = (0.0, 1.72, 0.005)
    rim = lathe([(0.0, 0.235), (0.118, 0.235), (0.130, 0.252), (0.130, 0.284), (0.119, 0.300), (0.0, 0.300)], "x", 144, at)
    if is_fine():
        rim = rim - [box(0.030, 0.014, 0.0075, at=(0.272, 0.130, 0)).turn("x", a).move(*at) for a in np.arange(36) * 10.0]
    m.add(rim - lathe([(0.091, 0.291), (0.112, 0.291), (0.112, 0.32), (0.091, 0.32)], "x", 144, at), "graphite")
    m.lamp(lathe([(0.0945, 0.285), (0.1085, 0.285), (0.1085, 0.3005), (0.105, 0.3035), (0.098, 0.3035), (0.0945, 0.3005)], "x", 72, at), LINE, 0.95)
    cap = lathe([(0.0, 0.28), (0.088, 0.28), (0.088, 0.318), (0.080, 0.330), (0.052, 0.335), (0.050, 0.329), (0.0, 0.329)], "x", 144, at)
    m.add(cap - [box(0.02, 0.0045, 0.045, at=(0.330, 0, 0.068)).turn("x", a).move(*at) for a in (90, 210, 330)], "white")
    m.add(lathe([(0.0, 0.32), (0.044, 0.32), (0.044, 0.334), (0.036, 0.341), (0.0, 0.341)], "x", 96, at), "blue")
    m.add(lathe([(0.0, 0.33), (0.018, 0.33), (0.018, 0.343), (0.013, 0.347), (0.0, 0.347)], "x", 64, at), "steel")
    m.fine(lambda: [bolt((0.326, 1.72 + a, 0.005 + b), (1, 0, 0), 0.0055) for a, b in around(6, 0.068, 60)], "steel")
    # An aerial, only on its left: it works alone, far from everybody.
    m.part("aerial", "head.001", share=0.7, voxel=0.002, casts=False)
    foot, tip = np.array((0.300, 1.832, -0.020)), np.array((0.3035, 2.066, -0.119))
    way = (tip - foot) / np.linalg.norm(tip - foot)
    m.add(tube([foot - way * 0.03, foot + way * 0.045, foot + way * 0.055], [0.019, 0.017, 0.010]), "graphite")
    m.add(tube([foot, foot + way * 0.10, tip], [0.0095, 0.008, 0.005]), "gun")
    for t in (0.062, 0.098, 0.128):
        m.add(tube([foot + way * t, foot + way * (t + 0.012)], 0.0125), "blue" if t < 0.07 else "steel")
    m.lamp(ball(0.0145, at=(0.3035, 2.0745, -0.122), around=20), LINE, 0.96)


def _neck(m):
    m.part("neck", blend("y", (1.445, "chest"), (1.545, "head.001")), share=0.5, error=0.003)
    m.add(drum(0.058, 1.40, 1.60, at=(0, 0, 0.0)), "rubber")
    if not is_fine():
        m.add(drum(0.074, 1.424, 1.548), "rubber")
    for k in range(6 if is_fine() else 0):
        m.add(ring(0.066, 0.0105, at=(0, 1.432 + k * 0.0215, 0.0), around=96), "rubber")
    for s in (1, -1):
        m.add(tube(curve([(s * 0.045, 1.44, -0.075), (s * 0.066, 1.485, -0.092), (s * 0.058, 1.53, -0.086), (s * 0.04, 1.565, -0.06)]), 0.0085), "copper")
        m.add([tube([(s * 0.078, 1.43, 0.03), (s * 0.078, 1.495, 0.034)], 0.012), tube([(s * 0.078, 1.49, 0.034), (s * 0.075, 1.57, 0.04)], 0.007)], "steel")


def _chest(m):
    m.part("chest", "chest", share=1.0, error=0.0014)

    def body(g=0.0):
        return loft("y", [(1.095, (0.0, 0.0), (0.085, 0.100, 0.105, 0.105), 2.8), (1.15, (0.0, 0.0), (0.112, 0.142, 0.148, 0.148), 2.9),
                          (1.24, (0.0, 0.0), (0.138, 0.178, 0.196, 0.196), 3.0), (1.34, (0.0, 0.0), (0.150, 0.190, 0.230, 0.230), 3.0),
                          (1.42, (0.0, 0.0), (0.142, 0.168, 0.236, 0.236), 3.0), (1.472, (0.0, 0.0), (0.112, 0.118, 0.202, 0.202), 2.8),
                          (1.502, (0.0, 0.0), (0.075, 0.075, 0.13, 0.13), 2.6)], g, 200, 100, (0.012, 0.015))
    breast = [(-0.4, 1.7), (-0.4, 1.325), (-0.168, 1.243), (-0.05, 1.178), (0.05, 1.178), (0.168, 1.243), (0.4, 1.325), (0.4, 1.7)]
    heart = [(0.0, 1.283), (0.050, 1.331), (0.034, 1.396), (-0.034, 1.396), (-0.050, 1.331)]
    vent = [(0.098, 1.262), (0.176, 1.293), (0.186, 1.338), (0.104, 1.306)]
    belly = [(-0.092, 1.118), (0.092, 1.118), (0.140, 1.216), (0.058, 1.168), (-0.058, 1.168), (-0.140, 1.216)]
    beam = [(0.062, 1.376), (0.124, 1.420), (0.4, 1.420), (0.4, 1.4335), (0.119, 1.4335), (0.054, 1.3885)]
    socket = ball(0.130, at=(0.238, 1.345, -0.045), axis="x").both()
    holes = [socket, drum(0.093, 1.44, 1.7, at=(0, 0, -0.012))]
    front = prism(breast, -0.01, 0.5, corner=0.014)
    cuts = [prism(heart, 0.0, 0.5, corner=0.008, grow=0.0165) - body(-0.012)]
    for one in (vent, _mirrored(vent)):
        cuts.append(prism(one, 0.05, 0.5, corner=0.008) - body(-0.011))
    for one in (beam, _mirrored(beam)):
        cuts.append(prism(one, 0.05, 0.5, grow=0.004) - body(-0.002))
    plate = (body(0.0045) & front) - holes - cuts
    if is_fine():
        plate = plate - [slab(lambda g: body(g + 0.0045), "x", 0.0, 0.0045) - box(0.1, 0.24, 0.6, at=(0, 1.28, 0.2)),
                         gap(lambda g: body(g + 0.0045), [(-0.30, 1.262), (-0.30, 1.348), (-0.076, 1.348), (-0.076, 1.262)], "z", 0.05, 0.5, 0.0038, 0.005) - box(0.6, 0.6, 0.6, at=(0.23, 1.3, 0)),
                         gap(lambda g: body(g + 0.0045), [(0.30, 1.262), (0.30, 1.348), (0.076, 1.348), (0.076, 1.262)], "z", 0.05, 0.5, 0.0038, 0.005) - box(0.6, 0.6, 0.6, at=(-0.23, 1.3, 0))]
    m.add(plate, "white")
    rest = body() - [prism(breast, -0.014, 0.5, corner=0.014, grow=0.004) - body(-0.009)] - holes - [prism(belly, 0.0, 0.5, corner=0.008, grow=0.003) - body(-0.009)]
    if is_fine():
        rest = rest - [slab(body, "y", 1.205, 0.0042) - box(0.9, 0.6, 0.5, at=(0, 1.2, 0.238))]
    m.add(rest, "pearl")
    m.add(inlay(body, prism(belly, 0.0, 0.5, corner=0.008), -0.02, 0.0045), "blue")
    # The light of its heart, and two lines that go from it to the shoulders.
    m.add(inlay(body, prism(heart, 0.0, 0.5, corner=0.008, grow=0.0145) - prism(heart, -0.1, 0.6, corner=0.006, grow=0.0012), -0.02, 0.0135), "graphite")
    m.lamp(inlay(body, prism(heart, 0.0, 0.5, corner=0.006), -0.02, 0.0085), LINE, 0.99)
    for one in (beam, _mirrored(beam)):
        m.lamp(inlay(body, prism(one, 0.05, 0.5), -0.004, 0.0080) - socket, FINE, 0.7)
    for one in (vent, _mirrored(vent)):
        m.add(inlay(body, prism(one, 0.05, 0.5, corner=0.008, grow=-0.001), -0.025, -0.010), "rubber")
        s = 1 if one is vent else -1
        m.add([inlay(body, prism(one, 0.05, 0.5, corner=0.008, grow=-0.001) & box(0.0085, 0.2, 0.6, at=(s * x, 1.3, 0.2)).turn("z", -s * 14, (s * x, 1.3, 0)), -0.014, 0.002)
               for x in (0.113, 0.131, 0.149, 0.167)], "gun")
    whole = body(0.0045)
    m.fine(lambda: bolts(whole, [(s * x, y, 1.0) for s in (1, -1) for x, y in ((0.046, 1.262), (0.19, 1.385), (0.095, 1.225))], (0, 0, -1), 0.0062), "steel")
    # Where the arms go in.
    for s in (1, -1):
        way = (s, 0, 0)
        m.add(tube([(s * 0.10, 1.345, -0.045), (s * 0.135, 1.345, -0.045)], 0.098, 64), "graphite")
        m.add(ring(0.090, 0.0095, "x", at=(s * 0.142, 1.345, -0.045)), "steel")
    collar = lathe([(0.078, 1.45), (0.114, 1.45), (0.114, 1.492), (0.106, 1.502), (0.084, 1.502), (0.078, 1.496)], "y", 128, (0, 0, -0.012))
    m.add(collar, "graphite")
    m.fine(lambda: [bolt((x, 1.5015, z - 0.012), (0, 1, 0), 0.0055) for x, z in around(10, 0.0955)], "steel")
    # At its back, under the pack: the ends of its ribs.
    for s in (1, -1):
        m.add([inlay(body, prism([(s * 0.052, y), (s * 0.135, y + 0.012), (s * 0.135, y + 0.022), (s * 0.052, y + 0.010)], -0.5, -0.02, corner=0.003), -0.01, 0.005)
               for y in (1.128, 1.152, 1.176)], "gun")


def _belly(m):
    """Bellows between the hips and the chest, with what goes through them."""
    spine = blend("y", (0.985, "hips"), (1.035, "spine1"), (1.09, "spine2"), (1.15, "chest"))
    m.part("belly", spine, share=0.7, error=0.0022)

    def flat(p):
        return (p - [0, 0, 0.0]) * [1.0, 1.0, 0.80] + [0, 0, 0.016]
    profile = [(0.0, 0.955)] + ([] if is_fine() else [(0.116, 0.960), (0.116, 1.160)])
    for k in range(7 if is_fine() else 0):
        y = 0.962 + k * 0.029
        profile += [(0.102, y), (0.116, y + 0.005), (0.119, y + 0.0115), (0.116, y + 0.018), (0.102, y + 0.023)]
    m.add(lathe(profile + [(0.0, 1.166)], "y", 128).warp(flat), "rubber")
    for s in (1, -1):
        m.add(tube(curve([(s * 0.055, 0.965, 0.100), (s * 0.074, 1.03, 0.124), (s * 0.070, 1.10, 0.126), (s * 0.050, 1.165, 0.108)]), 0.0095), "copper")
        m.add(tube(curve([(s * 0.030, 0.965, 0.106), (s * 0.044, 1.04, 0.127), (s * 0.040, 1.10, 0.126), (s * 0.026, 1.165, 0.108)]), 0.007), "blue")
        m.add([tube([(s * 0.128, 0.96, 0.012), (s * 0.134, 1.075, 0.016)], 0.0145), tube([(s * 0.133, 1.07, 0.016), (s * 0.138, 1.165, 0.02)], 0.0085),
               tube([(s * 0.1338, 1.066, 0.016), (s * 0.1344, 1.08, 0.016)], 0.0175)], "steel")
        m.add(tube(curve([(s * 0.062, 0.965, -0.074), (s * 0.078, 1.03, -0.097), (s * 0.074, 1.10, -0.098), (s * 0.058, 1.165, -0.082)]), 0.0095), "copper")
    # What protects its back where it bends: a scale over another one.
    m.part("scales", spine, share=1.0, error=0.0014)
    for k, (y, half, coat) in enumerate(((1.112, 0.092, "white"), (1.066, 0.084, "white"), (1.020, 0.076, "white"))):
        def scale(g=0.0, y=y, half=half):
            return loft("y", [(y - 0.030, (-0.094, 0.0), (0.026, 0.02, half * 0.72, half * 0.72), 3.0), (y - 0.004, (-0.094, 0.0), (0.036, 0.02, half, half), 3.4),
                              (y + 0.026, (-0.088, 0.0), (0.028, 0.02, half * 0.94, half * 0.94), 3.2)], g, 120, 40, (0.006, 0.006))
        middle = box(0.034, 0.1, 0.2, at=(0, y, -0.12))
        m.add(scale() - [middle - scale(-0.006)], coat)
        m.add(inlay(scale, box(0.030, 0.1, 0.2, at=(0, y, -0.12)), -0.012, 0.003), "blue")
        m.fine(lambda scale=scale, y=y, half=half: bolts(scale(), [(s * half * 0.62, y, -1.0) for s in (1, -1)], (0, 0, 1), 0.0052), "steel")


def _pack(m):
    """On its back, the most seen of all: a disc with a ring of light, between two tanks and two short fins."""
    height = 1.315
    m.part("pack", "boosterpack", share=1.5, error=0.0009)

    def body(g=0.0):
        return loft("y", [(1.122, (-0.15, 0.0), (0.066, 0.06, 0.080, 0.080), 3.2), (1.160, (-0.15, 0.0), (0.098, 0.07, 0.116, 0.116), 3.8),
                          (1.25, (-0.15, 0.0), (0.111, 0.08, 0.134, 0.134), 4.2), (1.34, (-0.15, 0.0), (0.113, 0.08, 0.139, 0.139), 4.2),
                          (1.42, (-0.15, 0.0), (0.105, 0.08, 0.128, 0.128), 3.8), (1.474, (-0.15, 0.0), (0.072, 0.06, 0.096, 0.096), 3.2)], g, 200, 100, (0.014, 0.016))
    well = drum(0.1165, -0.4, -0.246, "z", 144, (0, height, 0))
    grille = [(-0.058, 1.146), (0.058, 1.146), (0.070, 1.182), (-0.070, 1.182)]
    shell = body() - [well, prism(grille, -0.4, -0.1, corner=0.006) - body(-0.011)]
    if is_fine():
        shell = shell - [slab(body, "y", 1.4385, 0.0045), slab(body, "x", 0.0, 0.0042) - box(0.9, 0.30, 0.9, at=(0, 1.29, 0))]
    m.add(shell & box(0.9, 0.5, 0.9, at=(0, 1.4475, -0.15)), "white")
    m.add(shell & box(0.9, 0.3, 0.9, at=(0, 1.0425, -0.15)), "white")
    m.add(under(body, 0.0075) - drum(0.10, -0.4, -0.236, "z", 96, (0, height, 0)), "rubber")
    m.add(inlay(body, prism(grille, -0.4, -0.1, corner=0.006, grow=-0.001) & (together([box(0.2, 0.0065, 0.6, at=(0, y, -0.2)) for y in (1.1525, 1.1645, 1.1765)])), -0.016, 0.0), "gun")
    m.fine(lambda: inlay(body, strokes("VEGA-7", 0.0165, 0.0034, at=(0.0, 1.4535), low=-0.4, up=-0.1, flip=True), -0.004, 0.0004), "ink")
    # The bezel of the disc, that is milled.
    bezel = lathe([(0.083, -0.240), (0.113, -0.240), (0.113, -0.277), (0.107, -0.2865), (0.092, -0.2865), (0.083, -0.272)], "z", 160, (0, height, 0))
    if is_fine():
        bezel = bezel - [box(0.007, 0.012, 0.02, at=(0, 0.113, -0.280)).turn("z", a).move(y=height) for a in np.arange(24) * 15.0 + 7.5]
    m.add(bezel, "graphite")
    m.fine(lambda: [bolt((x, height + y, -0.2862), (0, 0, -1), 0.0052) for x, y in around(8, 0.0985, 22.5)], "steel")
    m.add(drum(0.087, -0.260, -0.232, "z", 128, (0, height, 0)), "glass")
    m.add(lathe([(0.078, -0.25), (0.0835, -0.25), (0.0835, -0.266), (0.078, -0.266)], "z", 128, (0, height, 0)), "steel")

    # The ring empties as a clock does, from the top: what is left of its health.
    def left(p):
        return 0.02 + 0.93 * (np.arctan2(p[:, 0], height - p[:, 1]) / (2.0 * np.pi) + 0.5)
    m.lamp(ring(0.0625, 0.0125, "z", at=(0, height, -0.2625), around=96) - box(0.01, 0.09, 0.2, at=(0, height + 0.065, -0.26)), LINE, left, error=0.0006)
    m.add(lathe([(0.0, -0.292), (0.013, -0.292), (0.017, -0.288), (0.017, -0.280), (0.034, -0.276), (0.040, -0.262), (0.040, -0.24), (0.0, -0.24)], "z", 96, (0, height, 0)), "steel")
    m.add(lathe([(0.0205, -0.2835), (0.029, -0.2805), (0.029, -0.27), (0.0205, -0.27)], "z", 96, (0, height, 0)), "blue")

    # The tanks.
    m.part("tank", "boosterpack", twin=True, share=1.2)

    def tank(solid):
        return solid.turn("z", 9).turn("x", 4).move(0.180, 1.3, -0.192)
    r = 0.056
    t = np.linspace(0.0, np.pi / 2, 9)
    low = [(r * np.sin(a), -0.108 - 0.040 * np.cos(a)) for a in t]
    high = [(r * np.cos(a), 0.108 + 0.044 * np.sin(a)) for a in t]
    flask = lathe(low + high, "y", 128)
    if is_fine():
        flask = flask - [lathe([(r - 0.0035, y - 0.0018), (r + 0.01, y - 0.0018), (r + 0.01, y + 0.0018), (r - 0.0035, y + 0.0018)], "y", 128) for y in (-0.030, 0.062)]
    m.add(tank(flask), "white")
    m.add(tank(lathe([(0.03, -0.090), (r + 0.0035, -0.090), (r + 0.0035, -0.052), (0.03, -0.052)], "y", 128)), "blue")
    m.lamp(tank(lathe([(0.03, -0.1115), (r - 0.002, -0.1115), (r + 0.0035, -0.109), (r + 0.0035, -0.0985), (0.03, -0.0985)], "y", 64)), FINE, 0.5)
    m.add(tank(lathe([(0.03, 0.074), (r + 0.0055, 0.074), (r + 0.0055, 0.098), (0.03, 0.098)], "y", 128)), "graphite")
    m.add(tank(box(0.030, 0.034, 0.022, at=(0, 0.086, -r - 0.004), corner=0.004)), "gun")
    m.fine(lambda: [tank(bolt((x, 0.086, -r - 0.015), (0, 0, -1), 0.0045)) for x in (-0.008, 0.008)], "steel")
    m.add(tank(lathe([(0.0, 0.145), (0.024, 0.145), (0.024, 0.158), (0.012, 0.160), (0.012, 0.172), (0.0, 0.172)], "y", 64)), "steel")
    m.add(tank(lathe([(0.022, -0.205), (0.029, -0.205), (0.047, -0.200), (0.043, -0.178), (0.030, -0.160), (0.030, -0.138), (0.022, -0.138)], "y", 96)), "gun")
    m.add(tank(drum(0.034, -0.176, -0.140, "y", 64)), "graphite")
    m.lamp(tank(drum(0.034, -0.190, -0.180, "y", 32)), 2.4, ALWAYS)
    top = [(0.180 - 0.025, 1.3 + 0.166, -0.192 + 0.011), (0.146, 1.480, -0.176), (0.112, 1.474, -0.160), (0.088, 1.45, -0.155)]
    m.add(tube(curve(top), 0.0085), "steel")
    m.add(tube(curve([(0.158, 1.225, -0.10), (0.170, 1.18, -0.115), (0.150, 1.145, -0.125), (0.10, 1.150, -0.13)]), 0.010), "copper")
    m.add(box(0.05, 0.028, 0.05, at=(0.138, 1.36, -0.165), corner=0.005), "graphite")
    m.add(box(0.05, 0.028, 0.05, at=(0.146, 1.24, -0.165), corner=0.005), "graphite")

    # The fins.
    m.part("fin", "boosterpack", twin=True, voxel=0.0023, share=1.1)

    def fin(solid):
        return solid.turn("z", -30, (0, 1.4, 0)).move(x=0.115)
    blade = [(1.418, -0.150), (1.420, -0.245), (1.572, -0.305), (1.594, -0.285), (1.502, -0.150)]
    leaf = prism(blade, -0.0125, 0.0125, "x", 0.010)
    if is_fine():
        leaf = leaf - [prism(blade, 0.0100, 0.05, "x", 0.008, grow=-0.014) - prism(blade, 0.0, 0.1, "x", 0.008, grow=-0.0178),
                       prism(blade, -0.05, -0.0100, "x", 0.008, grow=-0.014) - prism(blade, -0.1, 0.0, "x", 0.008, grow=-0.0178)]
    m.add(fin(leaf), "white")
    m.add(fin(prism([(1.395, -0.160), (1.395, -0.240), (1.436, -0.254), (1.442, -0.160)], -0.018, 0.018, "x", 0.007)), "graphite")
    m.lamp(fin(prism([(1.445, -0.262), (1.577, -0.314), (1.587, -0.298), (1.445, -0.242)], -0.0152, 0.0152, "x", 0.004)), LINE, 0.85)
    m.fine(lambda: [fin(bolt((s * 0.018, 1.418, z), (s, 0, 0), 0.0058)) for s in (1, -1) for z in (-0.185, -0.225)], "steel")


def _shoulder(m):
    m.part("pad", "shoulderpad-adjust.L", twin=True, share=1.2, error=0.0010)

    def dome(g=0.0):
        return loft("x", [(0.148, (1.44, -0.045), (0.070, 0.050, 0.098, 0.098), 2.5), (0.20, (1.44, -0.045), (0.098, 0.091, 0.138, 0.138), 2.6),
                          (0.28, (1.44, -0.045), (0.108, 0.106, 0.152, 0.152), 2.6), (0.36, (1.44, -0.045), (0.108, 0.094, 0.147, 0.147), 2.6),
                          (0.425, (1.44, -0.045), (0.104, 0.066, 0.126, 0.126), 2.6), (0.470, (1.44, -0.045), (0.080, 0.028, 0.084, 0.084), 2.4)], g, 200, 100, (0.02, 0.022))
    arch = [(1.2, -0.158), (1.2, 0.068), (1.375, 0.068), (1.446, 0.012), (1.446, -0.102), (1.375, -0.158)]
    hole = prism(arch, 0.0, 0.9, "x", 0.026)
    below = box(1.0, 0.4, 1.0, at=(0.3, 1.137, 0))
    hollow = [hole, below, dome(-0.016) & box(1.0, 1.0, 1.0, at=(0.3, 0.92, 0))]
    stripe = box(0.070, 1.0, 1.0, at=(0.262, 1.5, 0.0))
    band = box(1.0, 0.0150, 1.0, at=(0.815, 1.4025, 0.0))
    slot = box(1.0, 0.0230, 1.0, at=(0.811, 1.4025, 0.0)) - dome(-0.0045)
    seam = box(0.077, 1.0, 1.0, at=(0.262, 1.5, 0.0)) - dome(-0.008)
    shell = dome() - hollow - [seam, slot]
    if is_fine():
        lid = [(-0.108, 0.325), (-0.108, 0.405), (0.018, 0.405), (0.018, 0.325)]
        shell = shell - [gap(dome, lid, "y", 1.42, 1.8, 0.0042, 0.006, 0.012)]
    outer = box(1.0, 1.0, 1.0, at=(0.7975, 1.4, 0))
    m.add(shell & box(1.0, 0.5, 1.0, at=(0.3, 1.6525, 0)), "white")
    m.add(shell & box(1.0, 0.3, 1.0, at=(0.3, 1.2475, 0)), "pearl")
    m.add((inlay(dome, stripe, -0.012, 0.0035) - hollow) - ([slab(lambda g: dome(g + 0.0035), "z", z, 0.004, 0.004) for z in (-0.125, 0.035)] if is_fine() else []), "blue")
    m.add(under(dome, 0.0065) - [hole, below, dome(-0.018)], "rubber")
    m.lamp(((dome(0.0038) - dome(-0.006)) & band) - hole, LINE, 0.75)
    m.add(((dome(0.0045) - dome(-0.02)) & (prism(arch, 0.0, 0.9, "x", 0.026, 0.0115) - prism(arch, -0.1, 1.0, "x", 0.026, -0.001))) - below, "graphite")
    whole = dome()
    m.fine(lambda: bolts(whole, [(x, 2.0, z) for x, z in ((0.335, -0.095), (0.392, -0.090), (0.335, 0.006), (0.392, 0.0))], (0, -1, 0), 0.006), "steel")
    m.fine(lambda: bolts(whole, [(0.262, 2.0, z) for z in (-0.155, 0.065)], (0, -1, 0), 0.0068), "steel")
    m.fine(lambda: bolts(whole, [(x, 1.372, -1.0) for x in (0.21, 0.36)], (0, 0, 1), 0.0062) + bolts(whole, [(x, 1.372, 1.0) for x in (0.21, 0.36)], (0, 0, -1), 0.0062), "steel")
    # Its number, on both: they share what is under it, and there it is in the shade. Mirrored, it would read backwards.
    label = prism([(-0.095, 0.336), (0.005, 0.336), (0.005, 0.394), (-0.095, 0.394)], 1.42, 1.8, "y", 0.010)
    for side, bone in ((1, "shoulderpad-adjust.L"), (-1, "shoulderpad-adjust.R")):
        def under_it(g=0.0, side=side):
            return dome(g) if side > 0 else dome(g).mirror()
        m.part("number" if side > 0 else "number_r", bone, voxel=0.0024, error=0.0018, casts=False)
        m.add(inlay(under_it, label if side > 0 else label.mirror(), -0.003, 0.003), "blue")
        m.fine(lambda: inlay(under_it, strokes("07", 0.036, 0.008, "y", (0.0, 0.0), 1.4, 1.8).turn("y", 180).move(side * 0.365, 0, -0.045), 0.001, 0.0035), "white")


def _arm(m):
    y, z = 1.348, -0.052
    m.part("upper_arm", "upper_arm.L", twin=True, share=0.7, error=0.0022)
    m.add(ball(0.084, at=(0.192, y, -0.044), axis="x"), "graphite")
    m.add(lathe([(0.0, 0.235), (0.074, 0.235), (0.078, 0.243), (0.078, 0.262), (0.072, 0.270), (0.0, 0.270)], "x", 96, (0, y, z)), "steel")
    ribs = [(0.0, 0.262)] + ([] if is_fine() else [(0.066, 0.262), (0.066, 0.345)])
    for k in range(5 if is_fine() else 0):
        x = 0.268 + k * 0.0145
        ribs += [(0.060, x), (0.068, x + 0.004), (0.068, x + 0.0085), (0.060, x + 0.0125)]
    m.add(lathe(ribs + [(0.0, 0.345)], "x", 96, (0, y, z)), "rubber")
    m.add(lathe([(0.0, 0.330), (0.066, 0.330), (0.073, 0.338), (0.073, 0.366), (0.066, 0.374), (0.0, 0.374)], "x", 96, (0, y, z)), "pearl")
    for a in (35.0, 145.0, 215.0, 325.0):
        rods = [rod((0.245, 0.079, 0), (0.300, 0.079, 0), 0.0105), rod((0.298, 0.079, 0), (0.352, 0.079, 0), 0.0065)]
        m.add([one.turn("x", a).move(0, y, z) for one in rods], "steel")
    m.part("elbow", "forearm.L", twin=True, share=0.7, error=0.002)
    at = (0.392, 0.0, -0.066)
    m.add(lathe([(0.0, 1.288), (0.056, 1.288), (0.061, 1.294), (0.061, 1.402), (0.056, 1.408), (0.0, 1.408)], "y", 96, at), "graphite")
    m.add([lathe([(0.0, 1.400), (0.044, 1.400), (0.044, 1.414), (0.038, 1.420), (0.0, 1.420)], "y", 96, at), lathe([(0.0, 1.296), (0.044, 1.296), (0.044, 1.282), (0.038, 1.276), (0.0, 1.276)], "y", 96, at)], "steel")
    m.add([drum(0.022, 1.414, 1.4245, "y", 64, at), drum(0.022, 1.2715, 1.28, "y", 64, at)], "blue")
    m.fine(lambda: [bolt((at[0] + a, 1.419, at[2] + b), (0, 1, 0), 0.0045) for a, b in around(6, 0.031)], "gun")
    m.add(lathe([(0.0, 0.40), (0.052, 0.40), (0.052, 0.445), (0.064, 0.452), (0.064, 0.47), (0.052, 0.477), (0.052, 0.53), (0.0, 0.53)], "x", 96, (0, 1.347, -0.064)), "gun")
    m.part("elbow_cable", between((0.30, 1.35, -0.12), (0.47, 1.35, -0.10), "upper_arm.L", "forearm.L"), twin=True, share=0.5, error=0.002, casts=False)
    m.add(tube(curve([(0.285, 1.375, -0.115), (0.345, 1.388, -0.140), (0.42, 1.384, -0.142), (0.49, 1.372, -0.105)]), 0.0095), "copper")
    m.add(tube(curve([(0.285, 1.332, -0.115), (0.345, 1.320, -0.140), (0.42, 1.322, -0.142), (0.49, 1.334, -0.105)]), 0.0075), "blue")


def _bracer(m):
    """The left one has its armour. The right one is bare: the glove goes there."""
    y, z = 1.35, -0.050
    m.part("bracer", "forearm.L.003", share=1.0, error=0.0011)

    def body(g=0.0):
        return loft("x", [(0.402, (y, z), (0.082, 0.082, 0.080, 0.080), 2.5), (0.45, (y, z), (0.101, 0.102, 0.097, 0.097), 2.7),
                          (0.55, (y, z), (0.122, 0.126, 0.117, 0.117), 3.0), (0.65, (y, z), (0.130, 0.135, 0.126, 0.126), 3.2),
                          (0.725, (y, z), (0.127, 0.131, 0.123, 0.123), 3.2), (0.778, (y, z), (0.108, 0.110, 0.104, 0.104), 3.0)], g, 180, 90, (0.012, 0.014))
    bore = drum(0.074, 0.3, 0.9, "x", 96, (0, y, z))
    lid = [(-0.112, 0.468), (-0.128, 0.662), (0.028, 0.662), (0.012, 0.468)]
    line = box(0.196, 0.0135, 1.0, at=(0.565, 1.368, z))
    slot = box(0.204, 0.0215, 1.0, at=(0.565, 1.368, z)) - body(-0.0045)
    vent = [(0.592, 1.292), (0.660, 1.292), (0.660, 1.332), (0.592, 1.332)]
    grille = prism(vent, -0.5, -0.05, corner=0.006)
    shell = body() - [bore, prism(lid, 1.38, 1.7, "y", 0.014, 0.0035) - body(-0.011), slot, grille - body(-0.011)]
    if is_fine():
        shell = shell - [slab(body, "x", 0.502, 0.0042) - box(0.4, 0.2, 0.4, at=(0.5, 1.49, z)), slab(body, "y", 1.268, 0.0042) - box(0.5, 0.5, 0.5, at=(0.25, 1.3, z)),]
    m.add(shell & box(0.4, 1.0, 1.0, at=(0.4965, y, z)), "white")
    m.add(shell & box(0.2, 1.0, 1.0, at=(0.8015, y, z)), "pearl")
    m.add(under(body, 0.0075) - bore, "rubber")
    cover = inlay(body, prism(lid, 1.38, 1.7, "y", 0.014), -0.018, 0.0045)
    if is_fine():
        cover = cover - [prism([(-0.075, a), (-0.075, a + 0.010), (-0.030, a + 0.010), (-0.030, a)], 1.3, 1.7, "y", 0.0045) - body(-0.004) for a in (0.585, 0.605, 0.625)]
    m.add(cover, "blue")
    m.fine(lambda: bolts(body(0.0045), [(a, 2.0, b) for a, b in ((0.488, -0.094), (0.488, -0.006), (0.642, -0.106), (0.642, 0.008))], (0, -1, 0), 0.0062), "steel")
    m.add([inlay(body, prism(vent, -0.5, -0.05, corner=0.006, grow=-0.001) & box(0.0075, 0.2, 0.5, at=(x, 1.31, -0.2)), -0.016, 0.0) for x in (0.601, 0.6175, 0.634, 0.6505)], "gun")
    m.lamp((body(0.0038) - body(-0.007)) & line, LINE, 0.6)
    m.add(lathe([(0.066, 0.755), (0.098, 0.755), (0.104, 0.763), (0.104, 0.787), (0.096, 0.795), (0.066, 0.795)], "x", 128, (0, y, z)), "blue")
    m.add(lathe([(0.056, 0.77), (0.074, 0.77), (0.074, 0.802), (0.056, 0.802)], "x", 96, (0, y, z)), "steel")
    m.fine(lambda: [bolt((0.7945, y + a, z + b), (1, 0, 0), 0.0055) for a, b in around(8, 0.086)], "steel")
    m.add(lathe([(0.0, 0.41), (0.076, 0.41), (0.084, 0.417), (0.084, 0.428), (0.076, 0.436), (0.0, 0.436)], "x", 96, (0, y, z)), "graphite")
    m.add(drum(0.05, 0.70, 0.79, "x", 64, (0, y, z)), "rubber")


def _bare_arm(m):
    y, z = 1.35, -0.05
    m.part("bare_arm", "forearm.R.003", share=0.5, error=0.003)
    m.add(lathe([(0.0, -0.785), (0.056, -0.785), (0.064, -0.777), (0.064, -0.43), (0.056, -0.405), (0.0, -0.405)], "x", 96, (0, y, z)), "graphite")
    for x in (-0.745, -0.60, -0.455):
        m.add(lathe([(0.03, x - 0.02), (0.080, x - 0.02), (0.084, x - 0.014), (0.084, x + 0.014), (0.080, x + 0.02), (0.03, x + 0.02)], "x", 96, (0, y, z)), "pearl")
    for a in (45.0, 135.0, 225.0, 315.0):
        m.add([one.turn("x", a).move(0, y, z) for one in (rod((-0.74, 0.069, 0), (-0.60, 0.069, 0), 0.010), rod((-0.61, 0.069, 0), (-0.46, 0.069, 0), 0.0065))], "steel")
    for a in (0.0, 90.0, 180.0, 270.0):
        m.add(rod((-0.75, 0.066, 0), (-0.45, 0.066, 0), 0.007).turn("x", a).move(0, y, z), "copper")


def _hand(m):
    m.part("palm", "palm.L", twin=True, share=0.8)
    y, z = 1.360, -0.045

    def body(g=0.0):
        return loft("x", [(0.790, (y - 0.004, z), (0.030, 0.034, 0.052, 0.052), 3.0), (0.835, (y, z), (0.038, 0.040, 0.078, 0.080), 3.2),
                          (0.90, (y, z), (0.038, 0.040, 0.086, 0.086), 3.4), (0.950, (y - 0.006, z), (0.030, 0.032, 0.082, 0.082), 3.2)], g, 128, 60, (0.008, 0.01))
    m.add(body(), "graphite")
    m.add(ball(0.041, at=(0.775, 1.349, z), axis="x"), "gun")
    top = [(-0.105, 0.812), (-0.118, 0.905), (0.028, 0.905), (0.015, 0.812)]
    plate = inlay(body, prism(top, 1.36, 1.6, "y", 0.014), -0.004, 0.0105)
    if is_fine():
        plate = plate - [slab(lambda g: body(g + 0.0105), "z", b, 0.0036, 0.005) for b in (-0.073, -0.017)]
    m.add(plate, "white")
    m.fine(lambda: [bolt((a, 1.4105, b), (0, 1, 0), 0.0052) for a, b in ((0.84, -0.095), (0.84, 0.005))], "steel")
    for b in (0.013, -0.045, -0.102):
        m.add(drum(0.0265, b - 0.022, b + 0.022, "z", 64, (0.957, 1.352, 0)), "gun")
    m.add(ball(0.030, at=(0.876, 1.342, 0.030), axis="z"), "gun")
    # Three fingers that are the same one, and a thumb.
    others = (again(("index", "middle"), (-0.003, 0.0, -0.058)), again(("index", "ring"), (-0.008, 0.0, -0.115)))
    for bone, start, end, tall in (("f_index.01.L", 0.972, 1.012, 0.0215), ("f_index.02.L", 1.014, 1.058, 0.0205), ("f_index.03.L", 1.060, 1.110, 0.0190)):
        m.part(bone.replace(".", "_"), bone, twin=True, copies=others, share=0.55, voxel=0.0024, error=0.0018, casts=False)
        last = end > 1.1
        mid = 1.348 if not last else 1.341

        def bar(g=0.0, start=start, end=end, tall=tall, mid=mid, last=last):
            return loft("x", [(start - 0.004, (mid, 0.013), (tall * 0.8, tall * 0.85, 0.018, 0.018), 3.4), (start + 0.012, (mid, 0.013), (tall, tall, 0.0215, 0.0215), 3.6),
                              (end - 0.012, (mid - 0.002 * last, 0.013), (tall * 0.95, tall * 0.92, 0.0205, 0.0205), 3.6),
                              (end, (mid - 0.005 * last, 0.013), (tall * 0.7, tall * 0.6, 0.016, 0.016), 3.0)], g, 72, 40, (0.004, 0.010 if last else 0.004))
        m.add(bar(), "graphite")
        m.add(inlay(bar, prism([(-0.004, start + 0.006), (-0.004, end - 0.007), (0.030, end - 0.007), (0.030, start + 0.006)], mid, 1.5, "y", 0.005), -0.004, 0.0055), "pearl")
        if not last:
            m.add(drum(0.0165, -0.0105, 0.0365, "z", 48, (end + 0.001, 1.346, 0)), "gun")
    spots = [np.array((0.876, 1.342, 0.030)), np.array((0.901, 1.342, 0.086)), np.array((0.938, 1.342, 0.115)), np.array((0.984, 1.341, 0.138))]
    for k in range(3):
        m.part("thumb_%d" % k, "thumb.0%d.L" % (k + 1), twin=True, share=0.55, voxel=0.0024, error=0.0018, casts=False)
        a, b = spots[k], spots[k + 1]
        way = (b - a) / np.linalg.norm(b - a)
        m.add(tube([a, a + way * 0.008, b - way * 0.008, b - way * 0.001], [0.018, 0.0225, 0.0205, 0.015]), "graphite")
        m.add(tube([a + way * 0.012 + [0, 0.010, 0], b - way * 0.010 + [0, 0.010, 0]], [0.0165, 0.0150]), "pearl")
        if k < 2:
            m.add(tube([b - [0, 0.021, 0], b + [0, 0.021, 0]], 0.0150), "gun")


def _hips(m):
    m.part("hips", "hips", share=0.8, error=0.0016)

    def body(g=0.0):
        return loft("y", [(0.782, (0.0, 0.0), (0.040, 0.044, 0.060, 0.060), 2.8), (0.83, (0.0, 0.0), (0.082, 0.084, 0.098, 0.098), 3.0),
                          (0.90, (0.0, 0.0), (0.112, 0.114, 0.146, 0.146), 3.2), (0.96, (0.0, 0.0), (0.120, 0.124, 0.165, 0.165), 3.2),
                          (1.004, (0.0, 0.0), (0.110, 0.114, 0.152, 0.152), 3.0)], g, 180, 70, (0.012, 0.010))
    belt = box(0.9, 0.052, 0.9, at=(0, 0.968, 0))
    core = body() - [drum(0.070, 0.092, 0.4, "x", 96, (0, 0.847, 0.018)).both()]
    m.add(core - [box(0.9, 0.060, 0.9, at=(0, 0.968, 0)) - body(-0.007)], "graphite")
    hoop = inlay(body, belt, -0.012, 0.0065)
    if is_fine():
        hoop = hoop - [slab(lambda g: body(g + 0.0065), "x", s * 0.082, 0.0042, 0.006) for s in (1, -1)]
    m.add(hoop, "white")
    shield = [(-0.034, 0.812), (0.034, 0.812), (0.070, 0.932), (-0.070, 0.932)]
    m.add(inlay(body, prism(shield, 0.0, 0.5, corner=0.010), -0.01, 0.0135), "white")
    m.add(inlay(body, prism([(-0.016, 0.838), (0.016, 0.838), (0.030, 0.906), (-0.030, 0.906)], 0.0, 0.5, corner=0.007), 0.004, 0.0165), "blue")
    # Behind, a plate and its tools: it has mended this place all its life.
    m.add(inlay(body, prism([(-0.030, 0.812), (0.030, 0.812), (0.042, 0.928), (-0.042, 0.928)], -0.5, 0.0, corner=0.010), -0.01, 0.0105), "pearl")
    m.fine(lambda: bolts(body(0.0105), [(s * 0.024, 0.905, -1.0) for s in (1, -1)] + [(0.0, 0.832, -1.0)], (0, 0, 1), 0.0056), "steel")
    for angle in (149.0, 211.0):
        case = box(0.080, 0.088, 0.046, at=(0, 0.914, 0.158), corner=0.010)
        if is_fine():
            case = case - box(0.2, 0.0035, 0.01, at=(0, 0.932, 0.183))
        m.add(case.turn("y", angle), "blue")
        m.add(box(0.024, 0.030, 0.052, at=(0, 0.930, 0.159), corner=0.003).turn("y", angle), "steel")
    m.add(drum(0.056, 0.10, 0.172, "x", 96, (0, 0.847, 0.018), 0.004).both(), "graphite")
    m.add(lathe([(0.0, 0.165), (0.043, 0.165), (0.043, 0.178), (0.037, 0.184), (0.0, 0.184)], "x", 96, (0, 0.847, 0.018)).both(), "steel")
    m.add(drum(0.020, 0.18, 0.1885, "x", 64, (0, 0.847, 0.018), 0.002).both(), "blue")


def _thigh(m):
    m.part("thigh", "thigh.L", twin=True, share=0.75)

    def body(g=0.0):
        return loft("y", [(0.612, (0.034, 0.128), (0.062, 0.062, 0.062, 0.066), 3.0), (0.66, (0.032, 0.130), (0.076, 0.076, 0.074, 0.080), 3.4),
                          (0.75, (0.030, 0.132), (0.086, 0.088, 0.080, 0.090), 3.4), (0.82, (0.026, 0.134), (0.079, 0.080, 0.074, 0.084), 3.2),
                          (0.872, (0.022, 0.135), (0.050, 0.054, 0.048, 0.056), 2.6)], g, 160, 70, (0.010, 0.012))
    channel = box(0.052, 0.176, 0.2, at=(0.122, 0.725, -0.10), corner=0.010)
    joint = drum(0.060, -0.1, 0.113, "x", 96, (0, 0.847, 0.018))
    shell = body() - [channel, joint, gap(body, [(0.076, 0.655), (0.170, 0.655), (0.170, 0.812), (0.076, 0.812)], "z", 0.03, 0.4, 0.0045, 0.006, 0.014)]
    m.add(shell & box(0.6, 0.6, 0.6, at=(0.12, 0.948, 0)), "white")
    m.add(shell & box(0.6, 0.4, 0.6, at=(0.12, 0.4435, 0)), "pearl")
    m.add(under(body, 0.008) - [box(0.046, 0.166, 0.2, at=(0.122, 0.725, -0.114), corner=0.008), joint], "rubber")
    m.add(drum(0.037, 0.535, 0.66, "y", 64, (0.118, 0, 0.034)), "graphite")
    m.add([rod((0.122, 0.640, -0.030), (0.122, 0.735, -0.033), 0.0170), rod((0.122, 0.73, -0.033), (0.122, 0.815, -0.028), 0.0095), rod((0.122, 0.727, -0.033), (0.122, 0.742, -0.033), 0.0205)], "steel")
    whole = body()
    m.fine(lambda: bolts(whole, [(x, a, 1.0) for x in (0.092, 0.154) for a in (0.676, 0.79)], (0, 0, -1), 0.0055), "steel")
    m.add(inlay(body, prism([(0.728, -0.020), (0.728, 0.050), (0.762, 0.050), (0.762, -0.020)], 0.13, 0.4, "x", 0.010), -0.004, 0.004), "blue")


def _knee(m):
    m.part("knee", "knee.L", twin=True, share=0.75)
    at = (0.0, 0.558, 0.034)
    m.add(drum(0.054, 0.056, 0.172, "x", 96, at, 0.004), "graphite")
    m.add([lathe([(0.0, 0.165), (0.041, 0.165), (0.041, 0.178), (0.035, 0.184), (0.0, 0.184)], "x", 96, at), lathe([(0.0, 0.062), (0.041, 0.062), (0.041, 0.050), (0.035, 0.044), (0.0, 0.044)], "x", 96, at)], "steel")
    m.add(drum(0.019, 0.18, 0.189, "x", 64, at, 0.002), "blue")
    m.add(drum(0.040, 0.44, 0.56, "y", 64, (0.114, 0, 0.030)), "gun")
    m.part("knee_cable", between((0.09, 0.64, -0.02), (0.09, 0.47, -0.02), "thigh.L", "shin.L"), twin=True, share=0.5, error=0.002, casts=False)
    m.add([tube(curve([(x, 0.655, -0.018), (x, 0.60, -0.052), (x, 0.52, -0.056), (x, 0.455, -0.030)]), 0.0095) for x in (0.094, 0.146)], "copper")
    m.part("kneepad", "kneepad.L", twin=True, share=1.0)

    def pad(g=0.0):
        return loft("y", [(0.428, (0.130, 0.115), (0.026, 0.044, 0.030, 0.030), 3.0), (0.49, (0.130, 0.115), (0.034, 0.068, 0.054, 0.056), 3.6),
                          (0.575, (0.130, 0.115), (0.038, 0.080, 0.067, 0.069), 4.0), (0.645, (0.130, 0.115), (0.034, 0.062, 0.061, 0.063), 3.6),
                          (0.694, (0.130, 0.115), (0.022, 0.032, 0.044, 0.045), 3.0)], g, 160, 70, (0.010, 0.010))
    badge = [(0.086, 0.508), (0.144, 0.508), (0.154, 0.600), (0.115, 0.640), (0.076, 0.600)]
    shell = pad() - [box(0.4, 0.4, 0.1, at=(0.115, 0.56, 0.076)), prism(badge, 0.1, 0.4, corner=0.010, grow=0.0035) - pad(-0.009)]
    m.add(shell & box(0.4, 0.4, 0.4, at=(0.115, 0.6815, 0.15)), "white")
    m.add(shell & box(0.4, 0.2, 0.4, at=(0.115, 0.3775, 0.15)), "pearl")
    m.add(under(pad, 0.0075) - box(0.4, 0.4, 0.1, at=(0.115, 0.56, 0.078)), "rubber")
    m.add(inlay(pad, prism(badge, 0.1, 0.4, corner=0.010), -0.016, 0.003), "blue")
    m.fine(lambda: bolts(pad(0.003), [(0.115, 0.530, 1.0), (0.115, 0.612, 1.0)], (0, 0, -1), 0.0065), "steel")
    m.add([box(0.012, 0.050, 0.110, at=(x, 0.555, 0.088)) for x in (0.0485, 0.1805)], "graphite")


def _shin(m):
    m.part("shin", "shin.L", twin=True, share=0.95, error=0.0011)
    x0 = 0.118

    def boot(g=0.0):
        """It opens towards the floor."""
        return loft("y", [(0.072, (-0.010, x0), (0.126, 0.122, 0.112, 0.128), 3.2), (0.13, (-0.012, x0), (0.133, 0.128, 0.116, 0.136), 3.5),
                          (0.22, (-0.012, x0), (0.130, 0.124, 0.113, 0.132), 3.6), (0.34, (-0.010, x0), (0.116, 0.112, 0.102, 0.118), 3.5),
                          (0.46, (-0.004, x0), (0.096, 0.094, 0.090, 0.102), 3.2), (0.548, (0.002, x0), (0.078, 0.076, 0.078, 0.086), 3.0)], g, 180, 100, (0.012, 0.012))
    top = box(0.108, 0.16, 0.150, at=(x0, 0.560, 0.022), corner=0.02)
    bottom = box(0.170, 0.10, 0.185, at=(x0, 0.068, -0.006), corner=0.03)
    pod_hole = box(0.136, 0.300, 0.2, at=(x0, 0.322, -0.17), corner=0.020)
    front = [(0.076, 0.186), (0.160, 0.186), (0.154, 0.468), (0.082, 0.468)]
    shell = boot() - [top, bottom, pod_hole - boot(-0.012)]
    if is_fine():
        shell = shell - [gap(boot, front, "z", 0.02, 0.4, 0.0045, 0.006, 0.010), slab(boot, "z", -0.012, 0.004) - box(0.6, 0.6, 0.6, at=(x0, 0.0, 0)) - box(0.6, 0.3, 0.6, at=(x0, 0.6485, 0)),
                         prism([(0.255, 0.012), (0.255, 0.060), (0.262, 0.060), (0.262, 0.012)], 0.1, 0.5, "x", 0.003) - boot(-0.008),
                         prism([(0.275, 0.012), (0.275, 0.060), (0.282, 0.060), (0.282, 0.012)], 0.1, 0.5, "x", 0.003) - boot(-0.008),
                         prism([(0.295, 0.012), (0.295, 0.060), (0.302, 0.060), (0.302, 0.012)], 0.1, 0.5, "x", 0.003) - boot(-0.008)]
    m.add(shell & box(0.6, 0.3205, 0.6, at=(x0, 0.32525, 0)), "white")
    m.add(shell & box(0.6, 0.2, 0.6, at=(x0, 0.0605, 0)), "pearl")
    m.add(shell & box(0.6, 0.1, 0.6, at=(x0, 0.5595, 0)), "pearl")
    m.add((inlay(boot, box(0.6, 0.026, 0.6, at=(x0, 0.4985, 0)), -0.010, 0.004)) - top, "blue")
    m.add(under(boot, 0.0075) - [top, bottom], "rubber")
    whole = boot()
    m.fine(lambda: bolts(whole, [(x, a, 1.0) for x, a in ((0.090, 0.203), (0.146, 0.203), (0.095, 0.452), (0.141, 0.452))], (0, 0, -1), 0.006), "steel")
    m.fine(lambda: bolts(whole, [(1.0, a, b) for a, b in ((0.115, 0.045), (0.115, -0.060))], (-1, 0, 0), 0.0068), "steel")
    # What is at its calf shines, and is what tells the health first.

    def pod(g=0.0):
        return loft("y", [(0.180, (-0.115, x0), (0.060, 0.03, 0.044, 0.044), 3.0), (0.225, (-0.115, x0), (0.094, 0.03, 0.060, 0.060), 3.6),
                          (0.33, (-0.112, x0), (0.100, 0.03, 0.0635, 0.0635), 3.8), (0.42, (-0.105, x0), (0.090, 0.03, 0.058, 0.058), 3.6), (0.466, (-0.100, x0), (0.055, 0.03, 0.042, 0.042), 3.0)],
                    g, 120, 60, (0.012, 0.012))
    slit = [(x0 - 0.0165, 0.222), (x0 + 0.0165, 0.222), (x0 + 0.0165, 0.432), (x0 - 0.0165, 0.432)]
    hull = pod() - [prism(slit, -0.5, -0.1, corner=0.008, grow=0.0035) - pod(-0.006)]
    if is_fine():
        hull = hull - [box(0.012, 0.0045, 0.4, at=(x0 + s * 0.055, a, -0.15)) for s in (1, -1) for a in (0.27, 0.285, 0.30, 0.315, 0.33, 0.345, 0.36)]
    m.add(hull, "graphite")
    m.lamp(inlay(pod, prism(slit, -0.5, -0.1, corner=0.008), -0.012, 0.0045), LINE, lambda p: 0.04 + 0.3 * np.clip((p[:, 1] - 0.222) / 0.210, 0.0, 1.0))
    m.part("ankle", between((0.118, 0.20, -0.10), (0.118, 0.07, -0.10), "shin.L", "foot.L"), twin=True, share=0.5, error=0.002, casts=False)
    for x in (x0 - 0.062, x0 + 0.062):
        m.add([rod((x, 0.150, -0.080), (x, 0.085, -0.100), 0.0125), rod((x, 0.09, -0.098), (x, 0.045, -0.110), 0.0080)], "steel")


def _foot(m):
    x0 = 0.118
    m.part("foot", "foot.L", twin=True, share=0.75, use=2.2)
    m.add(ball(0.056, at=(x0, 0.112, -0.012), axis="x"), "gun")
    sole = [(-0.132, x0 - 0.092), (-0.160, x0 - 0.062), (-0.160, x0 + 0.062), (-0.132, x0 + 0.092), (0.127, x0 + 0.103), (0.127, x0 - 0.103)]

    def base(g=0.0):
        return loft("z", [(-0.152, (x0, 0.040), (0.060, 0.060, 0.012, 0.050), 3.2), (-0.10, (x0, 0.040), (0.088, 0.088, 0.012, 0.074), 3.4),
                          (0.02, (x0, 0.040), (0.096, 0.096, 0.012, 0.076), 3.4), (0.126, (x0, 0.040), (0.096, 0.096, 0.012, 0.058), 3.4)], g, 140, 60, (0.012, 0.004))
    tread = prism(sole, 0.0, 0.052, "y", 0.012, grow=0.004)
    if is_fine():
        tread = tread - [box(0.4, 0.012, 0.010, at=(x0, 0.0, a)) for a in (-0.13, -0.10, -0.07, -0.04, -0.01, 0.02, 0.05, 0.08, 0.108)]
    m.add(tread, "rubber")
    heel = base() - [box(0.4, 0.2, 0.0045, at=(x0, 0.13, -0.062)) - base(-0.006)]
    m.add(heel & box(0.4, 0.4, 0.2, at=(x0, 0.1, -0.162)), "graphite")
    m.add(heel & box(0.4, 0.4, 0.4, at=(x0, 0.1, 0.138)), "graphite")
    m.add([rod((x0 + s * 0.090, 0.080, -0.02), (x0 + s * 0.106, 0.080, -0.02), 0.020) for s in (1, -1)], "steel")
    m.part("toe", "toe.L", twin=True, share=1.0, use=2.6)
    tip = [(0.131, x0 - 0.103), (0.131, x0 + 0.103), (0.228, x0 + 0.095), (0.286, x0 + 0.055), (0.286, x0 - 0.055), (0.228, x0 - 0.095)]
    tread = prism(tip, 0.0, 0.050, "y", 0.014)
    if is_fine():
        tread = tread - [box(0.4, 0.012, 0.010, at=(x0, 0.0, a)) for a in (0.155, 0.185, 0.215, 0.245)]
    m.add(tread, "rubber")

    def cap(g=0.0):
        return loft("z", [(0.130, (x0, 0.036), (0.099, 0.099, 0.012, 0.064), 3.2), (0.19, (x0, 0.036), (0.097, 0.097, 0.012, 0.056), 3.0),
                          (0.245, (x0, 0.036), (0.080, 0.080, 0.012, 0.040), 2.7), (0.288, (x0, 0.036), (0.050, 0.050, 0.010, 0.018), 2.4)], g, 140, 60, (0.004, 0.014))
    shell = cap() - [box(0.4, 0.2, 0.026, at=(x0, 0.14, 0.166)) - cap(-0.007)]
    m.add(shell, "white")
    m.add(inlay(cap, box(0.4, 0.2, 0.019, at=(x0, 0.142, 0.166)), -0.012, 0.0022), "blue")
    m.fine(lambda: bolts(cap(), [(x0 + s * 0.060, 1.0, 0.205) for s in (1, -1)], (0, -1, 0), 0.0065), "steel")
