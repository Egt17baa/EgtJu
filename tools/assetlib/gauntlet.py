"""The glove of the vortex, along the forearm that wears it: +y goes to the hand, 0 is the elbow.

Its petals are hinged at the wrist, and are modelled closed, over the sleeve. gauntlet.gdshader opens them, and lights
the line of each one from its hinge to its tip, one petal after another, as it fills up."""
import numpy as np

from .machine import Machine
from .solid import Solid, box, drum, facets, lathe, outline, ring, skin, soft_max

PETALS = 5
#: It is modelled at the size of the arm, and worn this much larger, across and along.
SIZE = np.array([1.25, 1.06, 1.25])
#: Where the hinges are before that: how far from the arm, and along it. gauntlet.gdshader has them after.
HINGE = (0.158, 0.4)
#: The ends of a petal along the arm.
BASE, TIP = 0.392, -0.02
#: The orders of its lights: that of a petal is its number, and the part of the way to its tip. The others:
ALWAYS, COILS = -1.0, 10.0
LINE, PANEL = 1.0, 0.16
STEP = 360.0 / PETALS


def build(coarse=1.0):
    m = Machine(coarse, 0.0018)
    _sleeve(m)
    _wrist(m)
    for i in range(PETALS):
        _petal(m, i)
    for part in m.parts:
        part.points = part.points * SIZE
    return m


def _sleeve(m):
    sides = [((np.cos(a), -0.05, np.sin(a)), (0.132 * np.cos(a), 0.2, 0.132 * np.sin(a))) for a in np.arange(10) * np.pi / 5]
    sleeve = facets(sides + [((0, -1, 0), (0, -0.045, 0)), ((0, 1, 0), (0, 0.42, 0))], 0.01, [-0.17, -0.06, -0.17], [0.17, 0.44, 0.17])
    waist = lathe([(0.122, 0.075), (0.3, 0.055), (0.3, 0.345), (0.122, 0.325)], "y", 0.006)
    sleeve = sleeve.cut(drum(0.078, -1, 1)).cut(waist, 0.004)
    m.add(sleeve, "", "graphite")
    # The coils, that are seen as the petals open.
    for k, y in enumerate((0.115, 0.2, 0.285)):
        m.add(ring(0.124, 0.0155, y), "", "neon", glow=LINE * 1.2, order=COILS + 0.1 + k * 0.3)
    for y in (0.157, 0.243):
        m.add(lathe([(0.11, y - 0.017), (0.137, y - 0.017), (0.137, y + 0.017), (0.11, y + 0.017)], "y", 0.004), "", "gun")
    m.add(lathe([(0.078, -0.075), (0.125, -0.07), (0.132, -0.045), (0.078, -0.04)], "y", 0.005), "", "steel")


def _wrist(m):
    """A collar with the hinges, and the ring around it that is seen from anywhere."""
    m.add(lathe([(0.08, 0.41), (0.148, 0.41), (0.158, 0.43), (0.15, 0.475), (0.08, 0.485)], "y", 0.006), "", "gun")
    m.add(ring(0.118, 0.012, 0.484), "", "neon", glow=LINE, order=ALWAYS)
    rim = lathe([(0.222, 0.405), (0.262, 0.412), (0.268, 0.436), (0.25, 0.462), (0.226, 0.455)], "y", 0.005)
    m.add(rim, "", "graphite")
    m.add(skin(rim, lathe([(0.2, 0.3), (0.2465, 0.3), (0.2465, 0.42), (0.2325, 0.42), (0.2325, 0.3)], "y"), 0.003, 0.004), "", "neon",
          cell=0.003, glow=LINE, order=ALWAYS)
    m.add(skin(rim, lathe([(0.255, 0.418), (0.3, 0.418), (0.3, 0.432), (0.255, 0.432)], "y"), 0.003, 0.004), "", "neon", cell=0.003, glow=LINE, order=ALWAYS)
    for i in range(PETALS):
        spoke = box(0.09, 0.026, 0.028, 0.005, at=(0.192, 0.442, 0.0))
        lug = box(0.03, 0.034, 0.07, 0.006, at=(0.155, 0.406, 0.0))
        for solid, paint in ((spoke, "steel"), (lug, "gun")):
            m.add(solid.turn("y", STEP * i), "", paint, cell=0.0035)


def _petal(m, i):
    # A leaf of a barrel: pointed towards the elbow.
    middle, half = 0.5 * (BASE + TIP), 0.5 * (BASE - TIP)
    leaf = np.array([(0.034, BASE), (0.088, BASE - 0.05), (0.098, BASE - 0.15), (0.084, BASE - 0.27), (0.03, TIP), (-0.03, TIP), (-0.084, BASE - 0.27),
                     (-0.098, BASE - 0.15), (-0.088, BASE - 0.05), (-0.034, BASE)])

    def barrel(low, high):
        """Thickest in the middle."""
        def wall(p):
            swell = 0.018 * (1.0 - ((p[:, 1] - middle) / half) ** 2)
            r = np.hypot(p[:, 0], p[:, 2]) - swell
            return np.maximum(r - high, low - r)
        return wall

    def cut(low, high, outer, inner):
        """What there is between two outlines, that far inside the leaf."""
        wall = barrel(low, high)

        def field(p):
            side = outline(leaf, p[:, [2, 1]])
            return soft_max(wall(p), np.maximum(side + outer, -side - inner), 0.003)
        return Solid(field, [0.1, TIP - 0.02, -0.12], [0.24, BASE + 0.02, 0.12])

    def along(p):
        return i + 0.98 * np.clip((BASE - p[:, 1]) / (BASE - TIP), 0.0, 1.0)
    turned = STEP * i
    for solid, paint, more in ((cut(0.166, 0.186, 0.0, 0.02), "graphite", {}),
                               (cut(0.164, 0.1885, 0.0205, 0.0345), "neon", {"glow": LINE, "order": along, "cell": 0.003}),
                               (cut(0.168, 0.184, 0.035, 1.0), "violet", {"glow": PANEL, "order": along}),
                               (box(0.012, 0.13, 0.022, 0.004, at=(0.203, 0.235, 0.0)), "steel", {"cell": 0.0035})):
        m.add(solid.turn("y", turned), "", paint, limb=i + 1, **more)
