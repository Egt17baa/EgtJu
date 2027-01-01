"""The hunter: a low wedge of glossy violet that leans forward on four skates, with two scythes that go ahead of it along the floor
and three fins as those of a shark. It looks to -z; in the game it is 1.45 times as large, and FLOOR is where the floor is. Of what is
on both sides, only that at +x is here."""
import numpy as np

from ..model import Model
from ..shapes import bolts, box, curve, drum, facets, inlay, is_fine, lathe, plate, prism, ring, rod, sides, tube
from .machinery import hose, line, pad, ribbon, screws, tears

#: The orders of its lights. Those of its scythes go from 0, at the shoulder, to 1, at the tip: how far its warning has got.
LINES, EYES, EXHAUSTS = 1.5, 2.5, 3.5
LINE = 2.4
FLOOR = -0.448


def build(only=()):
    m = Model(1.2, 2.75)
    for make in (_hull, _prow, _fins, _scythes, _skates, _exhausts, _tears):
        if not only or make.__name__[1:] in only:
            make(m)
    return m


def _core(g=0.0):
    planes = [((0, 1, -0.52), (0, 0.13, 0)), ((0, 1, 0.3), (0, 0.29, 0.35)), ((0, -1, 0.02), (0, -0.27, 0)), ((0, 0.2, 1), (0, 0, 0.66)), ((0, 0.1, -1), (0, -0.2, -0.86)),
              *sides(((1, 0.1, -0.32), (0.37, 0, 0)), ((1, 1.1, -0.45), (0.27, 0.1, 0)), ((1, -1.0, -0.2), (0.32, -0.18, 0)), ((1, 0, 0.8), (0.42, 0, 0.42)))]
    return facets(planes, g - 0.028).round(0.035 + 0.5 * g, 5)


def _hull(m):
    m.part("hull", "", piece="body", share=0.8, error=0.0025)
    m.add(_core(), "graphite")
    for s in (1, -1):
        m.add(inlay(_core, box(0.018, 1, 1.26, at=(s * 0.030, 0.4, -0.12)), -0.03, 0.030), "gun")
    m.lamp(inlay(_core, box(0.038, 1, 1.24, at=(0, 0.4, -0.12)), -0.03, 0.024), LINE, LINES)
    m.part("scales", "", True, piece="body", share=1.3, error=0.0016)
    # Plates that overlap to the back, as scales.
    for k, (low, high) in enumerate(((-0.8, -0.36), (-0.4, 0.06), (0.02, 0.5))):
        # Each one reaches further back at its sides.
        region = [(low, 0.045), (high, 0.045), (high - 0.30, 0.7), (low - 0.30, 0.7)]
        if k == 0:
            region = [(-1.0, 0.045), (high, 0.045), (high - 0.30, 0.7), (-1.0, 0.7)]
        thick = 0.054 - 0.013 * k
        armour = pad(_core, region, "y", (-0.29, -0.16, -0.06)[k], 0.7, thick, 0.013, 0.02)
        if is_fine():
            armour = armour - (line(region, "y", -0.3, 0.8, 0.04, 0.007) - _core(thick - 0.008))
        # Behind, a rim of a lighter one.
        rim = prism([(high - 0.055, 0.0), (high + 0.1, 0.0), (high - 0.20, 0.7), (high - 0.355, 0.7)], -0.2, 0.8, "y")
        m.add(armour - rim, "purple")
        m.add(armour & rim, "lilac")
        m.fine(lambda: bolts(_core(thick), [(0.10, 1, high - 0.15), (0.24 if k else 0.15, 1, high - 0.21)], (0, -1, 0), 0.0095), "steel")
    skirt = [(-0.25, -0.82), (-0.25, 0.3), (-0.1, 0.3), (-0.1, -0.82)]
    m.add(pad(_core, skirt, "x", 0.05, 0.7, 0.03, 0.010, 0.02), "night")
    # Its eyes, narrow and tilted, under the first scale.
    planes = [((-0.42, 1, 0.12), (0.08, -0.108, -0.7)), ((0.34, -1, -0.1), (0.08, -0.170, -0.7)), ((0, 0, 1), (0, 0, -0.29)), ((-1, 0, 0), (0.045, 0, 0)), ((1, 0, 0), (0.6, 0, 0)), ((0, 0, -1), (0, 0, -1.0))]
    m.add((_core(0.066) - _core(-0.02)) & (facets(planes, 0.022) - facets(planes)), "night")
    m.lamp((_core(0.060) - _core(-0.02)) & facets(planes), 2.9, EYES)
    for x, coat in ((0.16, "rubber"), (0.24, "copper")):
        m.add(hose([(x, 0.22, 0.52), (x + 0.05, 0.1, 0.72), (x + 0.02, -0.12, 0.7), (x - 0.04, -0.2, 0.52)], 0.025, 0.02, 0.006), coat)


def _prow(m):
    """What it rams with: it cuts, and is held between two cheeks."""
    m.part("prow", "", piece="body", share=1.1, error=0.0014)
    front = [(0.0, -0.46), (-0.13, -0.86), (-0.27, -1.10)]
    back = [(-0.2, -0.40), (-0.28, -0.66), (-0.335, -1.16)]
    rows = []
    for k, ((ya, za), (yb, zb)) in enumerate(zip(front, back)):
        way = np.array([yb - ya, zb - za]) / np.hypot(yb - ya, zb - za)
        y, z = np.array([ya, za]) + way * 0.10
        wide = (0.05, 0.05, 0.016)[k]
        rows.append([(0.005, ya, za), (wide, y, z), (wide, yb, zb), (-wide, yb, zb), (-wide, y, z), (-0.005, ya, za)])
    m.add(ribbon(rows), "steel")
    m.part("cheeks", "", True, piece="body", share=1.1, error=0.0016)
    outline = [(0.02, -0.5), (-0.15, -0.8), (-0.24, -0.96), (-0.3, -0.94), (-0.31, -0.62), (-0.22, -0.46)]
    cheek = plate(outline, 0.03, 0.092, "x", 0.02, 0.014)
    if is_fine():
        cheek = cheek - line(outline, "x", 0.086, 0.2, 0.022, 0.006)
    m.add(cheek, "purple")
    m.fine(lambda: bolts(cheek, [(1, -0.22, -0.84), (1, -0.25, -0.62), (1, -0.10, -0.62)], (-1, 0, 0), 0.010), "steel")


def _fins(m):
    """They lean ahead, and their front edge cuts."""
    for name, size, at, lean in (("fin", 1.0, (0.0, 0.18, 0.1), 0.0), ("side_fin", 0.8, (0.27, 0.13, 0.26), -24.0)):
        m.part(name, "", name != "fin", piece="body", share=0.9, voxel=0.0026)
        # Around x, in (y, z).
        points = np.array([(0.0, 0.34), (0.0, -0.1), (0.2, -0.28), (0.44, -0.62), (0.38, -0.26), (0.24, 0.1), (0.1, 0.36)]) * size

        def put(solid):
            return solid.turn("z", lean).move(*at)
        m.add(put(plate(points, -0.021, 0.021, "x", 0.006, 0.009, 0.009)), "night")
        m.add(put(plate(points.mean(0) + (points - points.mean(0)) * 0.66, -0.036, 0.036, "x", 0.012, 0.009, 0.009)), "purple")
        near = np.array([(0.03, -0.075), (0.21, -0.25), (0.4, -0.535), (0.387, -0.455), (0.222, -0.19), (0.03, -0.025)]) * size
        m.lamp(put(prism(near, -0.029, 0.029, "x")), LINE, LINES)
        rows = [[(0.0, y * size, z * size), (0.013, y * size, (z + back) * size), (-0.013, y * size, (z + back) * size)] for y, z, back in ((0.0, -0.135, 0.08), (0.2, -0.305, 0.07), (0.46, -0.66, 0.10))]
        m.add(put(ribbon(rows)), "steel")


def _scythes(m):
    """In (z, x): from its shoulder out and forward, to a point ahead of its face."""
    out = np.array([(0.4, 0.52), (0.36, 0.86), (0.2, 1.14), (-0.08, 1.3), (-0.42, 1.31), (-0.76, 1.16), (-1.14, 0.84)])
    back = np.array([(-0.8, 0.98), (-0.48, 1.08), (-0.16, 1.05), (0.02, 0.94), (0.12, 0.76), (0.14, 0.52)])
    long = np.linspace(0, 1, 40)

    def along(points):
        points = curve(points, 60)
        steps = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(points, axis=0), axis=1))])
        return np.column_stack([np.interp(long * steps[-1], steps, points[:, k]) for k in (0, 1)])
    a, b = along(np.column_stack([out, out[:, 0] * 0]))[:, :2], along(np.column_stack([np.vstack([back[::-1], out[-1:]]), np.zeros(7)]))[:, :2]

    def between(low, high, until=38):
        """A band along it: 0 is its outer edge and 1 the inner one, that cuts. Near its point there is no room for some."""
        first, last = (a + (b - a) * low)[:until], (a + (b - a) * high)[:until]
        band = np.vstack([first[:-1:2], first[-1:], last[::-1][::2]])
        return [tuple(p) for p, before in zip(band, np.roll(band, 1, 0)) if np.linalg.norm(p - before) > 0.004]

    def tilted(solid):
        # Its outer edge almost on the floor, and its point down.
        return solid.turn("z", -20, (0.5, 0, 0)).turn("x", -3, (0, 0, 0.3))
    m.part("scythe", "", True, piece="shield_l", share=1.2, error=0.0018)
    m.add(tilted(plate(between(0.02, 0.92, 36), -0.032, 0.032, "y", 0.0, 0.010, 0.010)), "graphite")
    # What cuts: thin at its edge.
    rows = []
    for k in range(0, 40, 2):
        p, q = a[k] + (b[k] - a[k]) * 0.73, a[k] + (b[k] - a[k]) * 1.03
        mid = p + (q - p) * 0.55
        thick = 0.042 * min(1.0, (41 - k) / 10.0)
        rows.append([(q[1], 0.0, q[0]), (mid[1], thick * 0.62, mid[0]), (p[1], thick, p[0]), (p[1], -thick, p[0]), (mid[1], -thick * 0.62, mid[0])])
    m.add(tilted(ribbon(rows)), "steel")
    m.lamp(tilted(prism(between(0.635, 0.745, 35), -0.050, 0.050, "y")), LINE, lambda p: np.clip((0.4 - p[:, 2]) / 1.5, 0.0, 1.0))
    # Its point.
    m.add(tilted(plate(between(-0.03, 1.03, 40), -0.040, 0.040, "y", 0.0, 0.012, 0.012) & facets([((0.3, 0, 1), (0.9, 0, -0.86)), ((-1, 0, 0), (0.5, 0, 0)), ((1, 0, 0), (1.5, 0, 0)), ((0, 1, 0), (0, 0.2, 0)),
                                                                                       ((0, -1, 0), (0, -0.2, 0)), ((0, 0, -1), (0, 0, -1.6))])), "steel")
    m.add(tilted(plate(between(-0.03, 0.05, 31), -0.045, 0.045, "y", 0.0, 0.010, 0.010)), "gun")
    band = between(0.075, 0.60, 36)
    for low, high, dots in ((-0.02, 0.36, [(0.95, 0.2), (0.7, 0.28)]), (-0.44, -0.045, [(1.2, -0.13), (1.22, -0.36)]), (-0.88, -0.465, [(1.17, -0.55), (1.09, -0.72)])):
        def cut(g):
            return facets([((0.25, 0, 1), (1, 0, high)), ((-0.25, 0, -1), (1, 0, low)), ((1, 0, 0), (1.6, 0, 0)), ((-1, 0, 0), (0.3, 0, 0)), ((0, 1, 0), (0, 1, 0)), ((0, -1, 0), (0, -1, 0))], g)
        armour = plate(band, -0.060, 0.060, "y", 0.0, 0.016, 0.016) & cut(0.0)
        rim = cut(0.0) - cut(-0.05) & box(4, 4, 4, at=(0, 0, high - 0.25 + 2.0 - 0.06))
        # The one at the shoulder has none.
        m.add(tilted(armour if high > 0.0 else armour - rim), "purple")
        if high < 0.0:
            m.add(tilted(armour & rim), "lilac")
        m.fine(lambda: [tilted(one) for x, z in dots for one in bolts(armour, [(x, 1, z)], (0, -1, 0), 0.012)], "steel")
    # The shoulder that swings it, and the piston that holds it.
    joint = lathe([(0, -0.1), (0.125, -0.1), (0.14, -0.088), (0.146, -0.07), (0.146, 0.07), (0.14, 0.088), (0.125, 0.1), (0.07, 0.1), (0.07, 0.125), (0, 0.125)], "y", 72, (0.5, 0.0, 0.27))
    m.add(joint, "gun")
    m.add(lathe([(0.085, 0.09), (0.112, 0.09), (0.108, 0.114), (0.088, 0.114)], "y", 64, (0.5, 0.0, 0.27)), "copper")
    m.fine(lambda: screws((0.5, 0.125, 0.27), "y", 5, 0.045, 0.011), "steel")
    m.add(rod((0.6, 0.02, -0.03), (0.98, -0.1, 0.1), 0.024), "steel")
    m.part("mount", "", True, piece="body", share=0.7)
    m.add(box(0.3, 0.13, 0.24, at=(0.36, 0.0, 0.27), corner=0.02).round(0.014), "graphite")
    m.add(tube([(0.36, 0.03, -0.18), (0.38, 0.029, -0.168), (0.60, 0.0205, -0.032), (0.62, 0.02, -0.02)], [0.034, 0.042, 0.042, 0.034], 24), "gun")


def _skates(m):
    """Four: it does not step, it slides."""
    for name, x, z, s, hip in (("rear", 0.46, 0.6, 1.0, (0.3, 0.0, 0.42)), ("fore", 0.34, -0.34, 0.72, (0.26, -0.14, -0.24))):
        m.part(name, "", True, piece="leg_l", share=0.8, error=0.002)
        at = np.array([x, 0.0, z])
        blade = plate([(FLOOR, -0.3 * s), (FLOOR, 0.24 * s), (FLOOR + 0.05, 0.34 * s), (FLOOR + 0.085 * s, 0.2 * s), (FLOOR + 0.085 * s, -0.22 * s), (FLOOR + 0.16 * s, -0.42 * s), (FLOOR + 0.05, -0.4 * s)],
                      -0.015, 0.015, "x", 0.0, 0.005, 0.005).move(*at)
        m.add(blade, "steel")
        m.add(plate([(FLOOR + 0.07 * s, -0.24 * s), (FLOOR + 0.07 * s, 0.22 * s), (FLOOR + 0.17 * s, 0.13 * s), (FLOOR + 0.20 * s, -0.12 * s)], -0.050 * s, 0.050 * s, "x", 0.02, 0.014, 0.014).move(*at), "purple")
        ankle, hip = np.array([x, FLOOR + 0.17 * s, z - 0.02]), np.array(hip)
        m.add(rod(ankle, hip, 0.046 * s), "gun")
        m.fine(lambda: [tube([ankle + (hip - ankle) * t, ankle + (hip - ankle) * (t + 0.06)], 0.052 * s) for t in (0.18, 0.36, 0.54)], "gun")
        m.add(rod(ankle + [0, 0.02, 0.09 * s], hip + [0.03, -0.02, 0.1 * s], 0.022 * s), "steel")
        m.part(name + "_hip", "", True, piece="body", share=0.6)
        m.add(drum(0.075 * s, hip[0] - 0.05, hip[0] + 0.09, "x", 48, (0, hip[1], hip[2]), 0.012), "gun")
        m.fine(lambda: [ring(0.045 * s, 0.006, "x", (hip[0] + 0.09, hip[1], hip[2]))], "copper")


def _exhausts(m):
    m.part("exhaust", "", True, piece="tank", share=0.9)
    x, y = 0.15, 0.09
    shell = lathe([(0.075, 0.5), (0.125, 0.5), (0.132, 0.78), (0.104, 0.9), (0.092, 0.908), (0.082, 0.9), (0.105, 0.76), (0.1, 0.6)], "z", 80, (x, y, 0))
    m.add(shell, "gun")
    m.fine(lambda: [ring(0.130, 0.006, "z", (x, y, z)) for z in (0.73, 0.76, 0.79)], "copper")
    m.add(lathe([(0.1, 0.60), (0.138, 0.60), (0.145, 0.61), (0.145, 0.69), (0.138, 0.70), (0.1, 0.70)], "z", 80, (x, y, 0)), "purple")
    m.lamp(lathe([(0, 0.70), (0.099, 0.70), (0.099, 0.745), (0.05, 0.775), (0, 0.78)], "z", 24, (x, y, 0)), 2.4, EXHAUSTS)


def _tears(m):
    """Where its pieces come apart."""
    tears(m, "tear", [("body", (0.15, 0.09, 0.62), ("x", 90.0)), ("body", (-0.15, 0.09, 0.62), ("x", 90.0)), ("tank", (0.15, 0.09, 0.54), ("x", -90.0)), ("tank", (-0.15, 0.09, 0.54), ("x", -90.0))],
          0.075, ("lilac", "copper", "purple", "rubber"))
    tears(m, "joint_tear", [("shield_l", (0.40, 0.0, 0.27), ("z", 90.0)), ("shield_r", (-0.40, 0.0, 0.27), ("z", -90.0)), ("body", (0.48, 0.0, 0.27), ("z", -90.0)), ("body", (-0.48, 0.0, 0.27), ("z", 90.0)),
                            ("leg_l", (0.30, 0.0, 0.42), ("z", 40.0)), ("leg_r", (-0.30, 0.0, 0.42), ("z", -40.0))], 0.08, ("lilac", "copper", "purple", "rubber"), seed=9)
