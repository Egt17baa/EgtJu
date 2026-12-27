"""The hunter: a low wedge that leans forward on four skates, with two scythes that go ahead of it along the floor and
three fins as those of a shark. It looks to -z; in the game it is 1.45 times as large, and FLOOR is where the floor is."""
import numpy as np

from .plates import sided, slab
from .skins import Coat, SkinnedMachine, curve, rivets, seam, sink
from .solid import Solid, box, drum, facets, lathe, plate, skin

#: The orders of its lights. Those of its scythes go from 0, at the shoulder, to 1, at the tip: how far its warning has got.
LINES, EYES, EXHAUSTS = 1.5, 2.5, 3.5
LINE = 2.2
FLOOR = -0.448
COATS = {
    "violet": Coat((0.33, 0.12, 0.66), 0.0, 0.4, 0.45, share=1.0),
    "night": Coat((0.085, 0.075, 0.13), 0.1, 0.4, 0.5, share=0.8),
    "iron": Coat((0.14, 0.145, 0.175), 0.55, 0.46, 0.35),
    "gun": Coat((0.34, 0.35, 0.38), 0.9, 0.4, 0.2, 0.25),
    "steel": Coat((0.7, 0.71, 0.75), 0.95, 0.22, 0.0, 0.2, share=0.8),
    "rubber": Coat((0.045, 0.045, 0.05), 0.0, 0.78),
    "glass": Coat((0.02, 0.022, 0.03), 0.0, 0.07),
    "neon": Coat((0.03, 0.03, 0.03), 0.0, 0.4),
}


def build(coarse=1.0):
    m = SkinnedMachine(coarse, 0.003, coats=COATS)
    _hull(m)
    _fins(m)
    _scythes(m)
    _skates(m)
    _exhausts(m)
    return m


def _hull(m):
    more = {"piece": "body", "cell": 0.007}
    # Its back is high and its face is at the floor.
    hull = facets([((0, 1, -0.52), (0, 0.13, 0)), ((0, 1, 0.3), (0, 0.29, 0.35)), ((0, -1, 0.02), (0, -0.27, 0)), ((0, 0.2, 1), (0, 0, 0.66)), ((0, 0.1, -1), (0, -0.2, -0.86))]
                  + sided(((1, 0.1, -0.32), (0.37, 0, 0)), ((1, 1.1, -0.45), (0.27, 0.1, 0)), ((1, -1.0, -0.2), (0.32, -0.18, 0)), ((1, 0, 0.8), (0.42, 0, 0.42))),
                  0.014, [-0.7, -0.45, -1.0], [0.7, 0.6, 0.85])
    core = hull.grow(-0.028)
    m.add(core, "", "iron", error=0.004, relief=seam(seam(core, box(3, 0.12, 3, at=(0, -0.12, 0))), box(3, 3, 0.34, at=(0, 0, 0.1))), **more)
    # Plates that overlap to the back, as scales.
    for k, (low, high, paint) in enumerate(((-0.8, -0.36, "violet"), (-0.4, 0.06, "violet"), (0.02, 0.5, "violet"))):
        region = facets([((0.5, 0, 1), (0, 0, high)), ((-0.5, 0, -1), (0, 0, low)), ((-1, 0, 0), (0.035, 0, 0)), ((0.15, -1, 0.27), (0, -0.08, 0))], 0.0, [0, -0.5, low - 0.4], [0.7, 0.6, high + 0.01])
        plated = slab(core, region, 0.05 - 0.012 * k, edge=0.012)
        fine = seam(plated, region.grow(-0.045), 0.012, 0.008)
        m.twins(plated, "", paint, relief=rivets(fine, [(0.09, 0.4, high - 0.12), (0.4, 0.05, high - 0.27), (0.4, 0.02, high - 0.36)], 0.009), share=1.2, **more)
    skirt = facets([((0, 0, 1), (0, 0, 0.3)), ((0, 0, -1), (0, 0, -0.82)), ((0, 1, 0), (0, -0.1, 0)), ((0, -1, 0), (0, -0.25, 0)), ((-1, 0, 0), (0.05, 0, 0))], 0.0, [0, -0.4, -0.9], [0.7, 0, 0.31])
    m.twins(slab(core, skirt, 0.028, edge=0.01), "", "night", relief=seam(slab(core, skirt, 0.028, edge=0.01), skirt.grow(-0.03), 0.011, 0.007), **more)
    m.add(skin(core, box(0.032, 1, 1.24, at=(0, 0.4, -0.12)), 0.012, 0.03), "", "neon", glow=LINE, order=LINES, **more)
    # Its eyes, narrow and tilted, under the first scale.
    eye = facets([((-0.42, 1, 0.12), (0.08, -0.115, -0.7)), ((0.34, -1, -0.1), (0.08, -0.165, -0.7)), ((0, 0, 1), (0, 0, -0.3)), ((-1, 0, 0), (0.045, 0, 0))], 0.0, [0, -0.4, -1.0], [0.6, 0.3, -0.29])
    m.twins(slab(core, eye.grow(0.022), 0.053, edge=0.006), "", "night", piece="body", cell=0.005)
    m.twins(skin(core.grow(0.05), eye, 0.006, 0.03), "", "neon", glow=2.8, order=EYES, error=0.0015, piece="body", cell=0.005)
    # What it rams with: a prow that cuts, held between two cheeks.
    line = [(0.0, -0.46), (-0.13, -0.86), (-0.29, -1.13), (-0.335, -1.12), (-0.33, -0.66), (-0.2, -0.5)]
    prow = plate(line, -0.05, 0.05, 0.0, 0.0, "x")
    front = plate([(-0.02, -0.4), (-0.17, -0.84), (-0.33, -1.13), (-1.0, -1.13), (-1.0, 0.0), (-0.02, 0.0)], -1.0, 1.0, 0.0, 0.0, "x")
    blade = Solid(lambda p: np.maximum(prow(p), np.abs(p[:, 0]) - 0.005 + 0.5 * np.minimum(front(p) - 0.03, 0.0)), prow.low, prow.high)
    m.add(blade, "", "steel", error=0.002, share=1.2, piece="body", cell=0.005)
    cheek = plate([(0.02, -0.5), (-0.15, -0.8), (-0.24, -0.96), (-0.3, -0.94), (-0.31, -0.62), (-0.22, -0.46)], 0.03, 0.085, 0.012, 0.012, "x")
    m.twins(cheek, "", "night", relief=rivets(seam(cheek, cheek.grow(-0.02), 0.01, 0.006), [(0.085, -0.22, -0.84), (0.085, -0.24, -0.66)], 0.01), share=1.2, piece="body", cell=0.006)
    for x in (0.16, 0.24):
        m.rod(curve([(x, 0.22, 0.52), (x + 0.05, 0.1, 0.72), (x + 0.02, -0.12, 0.7), (x - 0.04, -0.2, 0.52)], 9), 0.024, "", "rubber", sides=7, ribs=(0.007, 0.022), piece="body")


def _fins(m):
    """They lean ahead, and their front edge cuts."""
    for middle, size, at, lean, paint in ((True, 1.0, (0.0, 0.18, 0.1), 0.0, "violet"), (False, 0.8, (0.27, 0.13, 0.26), -24.0, "violet")):
        points = np.array([(0.0, 0.34), (0.0, -0.1), (0.2, -0.28), (0.44, -0.62), (0.38, -0.26), (0.24, 0.1), (0.1, 0.36)]) * size

        def put(solid):
            return solid.turn("z", lean).move(*at)
        fin = plate(points, -0.02, 0.02, 0.012, 0.004, "x")
        inner = plate([tuple(p) for p in points.mean(0) + (points - points.mean(0)) * 0.62], -0.034, 0.034, 0.006, 0.006, "x")
        near = [(0.03, -0.07), (0.21, -0.245), (0.4, -0.53), (0.388, -0.47), (0.222, -0.2), (0.03, -0.035)]
        edge = plate(np.array(near) * size, -0.026, 0.026, 0.0, 0.0, "x")
        blade = plate(np.array([(0.0, -0.05), (0.215, -0.235), (0.44, -0.62), (0.2, -0.3), (0.0, -0.13)]) * size, -0.012, 0.012, 0.006, 0.0, "x")
        add = (lambda solid, paint, **more: m.add(put(solid), "", paint, piece="body", **more)) if middle else (lambda solid, paint, **more: m.twins(put(solid), "", paint, piece="body", **more))
        add(fin, "iron", cell=0.006)
        add(inner, paint, cell=0.006, relief=put(seam(inner, inner.grow(-0.03), 0.01, 0.006)))
        add(edge, "neon", cell=0.006, glow=LINE, order=LINES)
        add(blade, "steel", cell=0.005, error=0.002)


def _scythes(m):
    """In (z, x): from its shoulder out and forward, to a point ahead of its face."""
    more = {"piece": "shield_*", "cell": 0.007}
    out = [(0.4, 0.52), (0.36, 0.86), (0.2, 1.14), (-0.08, 1.3), (-0.42, 1.31), (-0.76, 1.16), (-1.14, 0.84)]
    back = [(-0.8, 0.98), (-0.48, 1.08), (-0.16, 1.05), (0.02, 0.94), (0.12, 0.76), (0.14, 0.52)]
    outer, inner = np.array(out), np.array(back)
    long = np.linspace(0, 1, 40)

    def line(points):
        steps = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(points, axis=0), axis=1))])
        return np.column_stack([np.interp(long * steps[-1], steps, points[:, k]) for k in (0, 1)])
    a, b = line(outer), line(np.vstack([inner[::-1], outer[-1:]]))

    def between(low, high, until=38):
        """A band along it: 0 is its outer edge and 1 the inner one, that cuts. Near its point there is no room for some."""
        first, last = (a + (b - a) * low)[:until], (a + (b - a) * high)[:until]
        return [tuple(p) for p in np.vstack([first[:-1:3], first[-1:], last[::-1][::3]])]

    def tilted(solid):
        # Its outer edge almost on the floor, and its point down.
        return solid.turn("z", -20, (0.5, 0, 0)).turn("x", -3, (0, 0, 0.3)).move(y=0.0)
    body = plate(between(0.0, 0.94, 36), -0.03, 0.03, 0.016, 0.0, "y")
    m.pair(tilted(body), "", "iron", error=0.003, **more)
    edge = plate(between(0.74, 1.0, 36), -0.05, 0.05, 0.0, 0.0, "y")
    cut = plate(between(-0.6, 1.0), -0.3, 0.3, 0.0, 0.0, "y")
    m.pair(tilted(Solid(lambda p: np.maximum(edge(p), np.abs(p[:, 1]) - 0.009 + 0.4 * cut(p)), edge.low, edge.high)), "", "steel", error=0.0025, share=1.2, **more)
    order = lambda p: np.clip((0.4 - p[:, 2]) / 1.5, 0.0, 1.0)
    m.pair(tilted(plate(between(0.655, 0.735, 34), -0.043, 0.043, 0.0, 0.0, "y")), "", "neon", glow=LINE, order=order, **more)
    point = facets([((0.3, 0, 1), (0.9, 0, -0.93))], 0.0, [0.7, -0.1, -1.3], [1.3, 0.1, -0.8])
    m.pair(tilted(plate(between(-0.03, 0.97, 39), -0.037, 0.037, 0.0, 0.0, "y").keep(point, 0.006)), "", "steel", error=0.003, **more)
    m.pair(tilted(plate(between(-0.02, 0.05, 31), -0.038, 0.036, 0.004, 0.0, "y")), "", "gun", **more)
    plates = plate(between(0.09, 0.62), -0.056, 0.056, 0.012, 0.0, "y")
    for low, high, paint, dots in ((-0.02, 0.36, "violet", [(0.95, 0.2), (0.7, 0.28)]), (-0.44, -0.05, "violet", [(1.2, -0.13), (1.22, -0.36)]), (-0.9, -0.47, "night", [(1.17, -0.55), (1.09, -0.72)])):
        cutter = facets([((0.25, 0, 1), (1, 0, high)), ((-0.25, 0, -1), (1, 0, low))], 0.0, [0.4, -0.2, low - 0.3], [1.5, 0.2, high + 0.3])
        plated = plates.keep(cutter, 0.01)
        fine = seam(plated, plates.grow(-0.035) & cutter.grow(-0.035), 0.012, 0.008)
        m.pair(tilted(plated), "", paint, relief=tilted(rivets(fine, [(x, 0.056, z) for x, z in dots], 0.011)), share=1.3, **more)
    # The shoulder that swings it, and the piston that holds it.
    joint = lathe([(0, -0.1), (0.125, -0.1), (0.14, -0.08), (0.14, 0.08), (0.125, 0.1), (0.07, 0.1), (0.07, 0.125), (0, 0.125)], "y", 0.008).move(0.5, 0.0, 0.27)
    m.pair(joint, "", "gun", **more)
    m.pair(box(0.3, 0.13, 0.24, 0.02, at=(0.36, 0.0, 0.27)), "", "iron", piece="body", cell=0.008)
    m.rod([(0.36, 0.03, -0.18), (0.62, 0.02, -0.02)], 0.04, "", "gun", sides=9, ribs=(0.004, 0.08), piece="body")
    m.rod([(0.6, 0.02, -0.03), (0.98, -0.1, 0.1)], 0.023, "", "steel", piece="shield_*")


def _skates(m):
    """Four: it does not step, it slides."""
    for name, x, z, size, hip in (("leg_*", 0.46, 0.6, 1.0, (0.3, 0.0, 0.42)), ("fore_*", 0.34, -0.34, 0.72, (0.26, -0.14, -0.24))):
        more = {"piece": "leg_*", "cell": 0.007}
        at = np.array([x, 0.0, z])
        s = size
        blade = plate([(FLOOR, -0.3 * s), (FLOOR, 0.24 * s), (FLOOR + 0.05, 0.34 * s), (FLOOR + 0.085 * s, 0.2 * s), (FLOOR + 0.085 * s, -0.22 * s), (FLOOR + 0.16 * s, -0.42 * s), (FLOOR + 0.05, -0.4 * s)],
                      -0.014, 0.014, 0.006, 0.0, "x").move(*at)
        m.pair(blade, "", "steel", error=0.002, share=0.8, **more)
        shoe = plate([(FLOOR + 0.07 * s, -0.24 * s), (FLOOR + 0.07 * s, 0.22 * s), (FLOOR + 0.17 * s, 0.13 * s), (FLOOR + 0.19 * s, -0.12 * s)], -0.045 * s, 0.045 * s, 0.01, 0.0, "x").move(*at)
        m.pair(shoe, "", "night", relief=seam(shoe, box(1, 1, 0.12, at=tuple(at)), 0.012, 0.007), **more)
        ankle = np.array([x, FLOOR + 0.17 * s, z - 0.02])
        m.rod([ankle, np.array(hip)], 0.045 * s, "", "gun", sides=9, ribs=(0.005, 0.07), piece="leg_*")
        m.rod([ankle + [0, 0.02, 0.09 * s], np.array(hip) + [0.03, -0.02, 0.1 * s]], 0.022 * s, "", "steel", sides=7, piece="leg_*")
        m.rod([(hip[0] - 0.05, hip[1], hip[2]), (hip[0] + 0.09, hip[1], hip[2])], 0.075 * s, "", "gun", sides=12, piece="body")


def _exhausts(m):
    more = {"piece": "tank", "cell": 0.007}
    for y, x in ((0.09, 0.15),):
        shell = lathe([(0.075, 0.5), (0.125, 0.5), (0.13, 0.78), (0.1, 0.9), (0.082, 0.9), (0.105, 0.76), (0.1, 0.6)], "z", 0.005)
        ribs = Solid(lambda p: np.abs((p[:, 2] - 0.02) % 0.06 - 0.03) - 0.011, shell.low, shell.high)
        m.twins(shell.move(x, y), "", "gun", relief=sink(shell, ribs, 0.008, 0.004).move(x, y), **more)
        m.twins(drum(0.095, 0.7, 0.735, 0.004, "z").move(x, y), "", "neon", glow=2.4, order=EXHAUSTS, **more)
        m.twins(lathe([(0.1, 0.62), (0.142, 0.62), (0.142, 0.7), (0.1, 0.7)], "z", 0.006).move(x, y), "", "violet", **more)
