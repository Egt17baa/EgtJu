"""The sniper: a needle that stands in the air around a single eye, with a rail twice as long as its head is wide. It looks to
-z; in the game it is twice as large. Its shots leave from the end of its rail: see MUZZLE in Sniper."""
import numpy as np

from .plates import circle, sided, slab
from .skins import Coat, SkinnedMachine, curve, rivets, seam, sink
from .solid import Solid, box, drum, facets, lathe, plate, ring, skin

#: The orders of its lights. Those of its rail go from 0, at its breech, to 1: how far its charge has got.
LINES, EYES, IRIS = 1.5, 2.5, 3.5
LINE = 2.1
RAIL = -0.35
MUZZLE = -1.75
COATS = {
    "pink": Coat((0.74, 0.11, 0.44), 0.0, 0.4, 0.45, share=1.0),
    "pearl": Coat((0.8, 0.79, 0.83), 0.0, 0.4, 0.4, share=0.8),
    "iron": Coat((0.125, 0.125, 0.155), 0.55, 0.46, 0.35),
    "gun": Coat((0.34, 0.35, 0.38), 0.9, 0.4, 0.2, 0.25),
    "steel": Coat((0.7, 0.71, 0.75), 0.95, 0.22, 0.0, 0.2, share=0.8),
    "rubber": Coat((0.045, 0.045, 0.05), 0.0, 0.78),
    "glass": Coat((0.02, 0.022, 0.03), 0.0, 0.07),
    "neon": Coat((0.03, 0.03, 0.03), 0.0, 0.4),
}


def build(coarse=1.0):
    m = SkinnedMachine(coarse, 0.0022, coats=COATS)
    _head(m)
    _needles(m)
    _rail(m)
    _sides(m)
    return m


def _head(m):
    more = {"piece": "body", "cell": 0.006}
    head = facets([((0, 0, 1), (0, 0, 0.36)), ((0, 0, -1), (0, 0, -0.2)), ((0, 1, 0.3), (0, 0.27, 0)), ((0, -1, 0.25), (0, -0.25, 0))] + sided(((1, 0, 0.35), (0.22, 0, 0)), ((1, 1, 0.4), (0.155, 0.17, 0)), ((1, -1, 0.4), (0.155, -0.16, 0))),
                  0.016, [-0.4, -0.45, -0.25], [0.4, 0.45, 0.4])
    core = head.grow(-0.02)
    bore = drum(0.155, -0.6, -0.08, 0.0, "z").move(y=0.02)
    m.add(core.cut(bore, 0.004), "", "iron", relief=seam(core, box(3, 3, 0.16, at=(0, 0, 0.12))), **more)
    for low, high in ((-0.14, 0.03), (0.06, 0.31)):
        region = facets([((0, 0, 1), (0, 0, high)), ((0, 0, -1), (0, 0, low)), ((-1, 0, 0), (0.05, 0, 0))], 0.0, [0, -0.5, low - 0.01], [0.5, 0.5, high + 0.01])
        plated = slab(core, region, 0.026, edge=0.008)
        middle = (low + high) / 2
        fine = rivets(seam(plated, region.grow(-0.026), 0.009, 0.006), [(0.4, 0.09, middle), (0.4, -0.08, middle), (0.09, 0.4, middle)], 0.007)
        if low > 0:
            fine = sink(fine, Solid(lambda p: np.maximum(np.abs((p[:, 1] - 0.0) % 0.036 - 0.018) - 0.008, np.maximum(np.abs(p[:, 1]) - 0.055, np.abs(p[:, 2] - 0.19) - 0.06)), head.low, head.high), 0.012, 0.003)
        m.twins(plated, "", "pink", relief=fine, share=1.2, **more)
    # The eye: rings, one inside the other, that go inwards.
    def at_eye(solid):
        return solid.move(y=0.02)
    tube = lathe([(0.15, -0.1), (0.205, -0.1), (0.215, -0.13), (0.215, -0.27), (0.2, -0.3), (0.178, -0.3), (0.16, -0.24)], "z", 0.005)
    notches = Solid(lambda p: np.maximum(np.cos(np.arctan2(p[:, 1], p[:, 0]) * 16.0) * -0.02 + 0.008, np.abs(p[:, 2] + 0.2) - 0.035), tube.low, tube.high)
    m.add(at_eye(tube), "", "gun", relief=at_eye(sink(tube, notches, 0.008, 0.004)), share=1.2, **more)
    m.add(at_eye(ring(0.166, 0.013, -0.262, "z")), "", "neon", glow=2.6, order=EYES, **more)
    m.add(at_eye(lathe([(0.085, -0.13), (0.155, -0.13), (0.155, -0.235), (0.14, -0.235), (0.095, -0.175)], "z", 0.003)), "", "iron", **more)
    dome = Solid(lambda p: np.maximum(np.linalg.norm(p - [0, 0, 0.0], axis=1) - 0.21, np.maximum(np.hypot(p[:, 0], p[:, 1]) - 0.1, p[:, 2] + 0.12)), [-0.1, -0.1, -0.22], [0.1, 0.1, -0.1])
    m.add(at_eye(dome), "", "glass", error=0.0012, **more)
    m.add(at_eye(Solid(lambda p: np.maximum(np.linalg.norm(p, axis=1) - 0.213, np.maximum(np.hypot(p[:, 0], p[:, 1]) - 0.045, p[:, 2] + 0.12)), [-0.05, -0.05, -0.216], [0.05, 0.05, -0.1])), "", "neon",
          glow=3.0, order=IRIS, error=0.0012, **more)
    # A hood over it.
    hood = plate([(-0.24, 0.1), (-0.2, 0.2), (-0.1, 0.27), (0.1, 0.27), (0.2, 0.2), (0.24, 0.1), (0.215, 0.09), (0.18, 0.175), (0.09, 0.24), (-0.09, 0.24), (-0.18, 0.175), (-0.215, 0.09)], -0.4, -0.12, 0.006, 0.0)
    m.add(hood, "", "pearl", error=0.0025, **more)


def _needles(m):
    """One up and one down, that is longer. Their front is a line of light."""
    for piece, side, points, plates in (
            ("shield_l", 1.0, [(0.22, -0.13), (0.62, -0.16), (1.12, -0.04), (1.77, 0.3), (1.2, 0.3), (0.72, 0.27), (0.22, 0.3)], ((0.3, 0.68, "pink"), (0.71, 1.06, "pearl"), (1.09, 1.5, "pink"))),
            ("shield_r", -1.0, [(0.24, -0.06), (0.6, -0.12), (1.0, -0.08), (1.76, 0.12), (1.05, 0.2), (0.66, 0.26), (0.24, 0.3)], ((0.42, 0.74, "pink"), (0.77, 1.1, "pearl"), (1.13, 1.52, "pink")))):
        more = {"piece": piece, "cell": 0.007}
        # In (y, z). Its section is that of a blade: wide in the middle.
        outline = [(side * y, z) for y, z in points]
        flat = plate(outline, -0.2, 0.2, 0.0, 0.006, "x")
        far = lambda p: np.interp(side * p[:, 1], [0.2, 0.6, 1.2, 1.78], [0.075, 0.095, 0.062, 0.008])

        def wide(p, by=0.0, flat=flat, far=far):
            return np.abs(p[:, 0]) - np.minimum(far(p) + by, 0.42 * np.maximum(-flat(p) + by, 0.0) + 0.012 + by)
        blade = Solid(lambda p, flat=flat, wide=wide: np.maximum(flat(p), wide(p) * 0.92), flat.low * [0.6, 1, 1], flat.high * [0.6, 1, 1])
        m.add(blade, "", "iron", error=0.0025, relief=seam(blade, box(3, 3, 0.05, at=(0, 0, 0.1)), 0.012), **more)
        for low, high, paint in plates:
            region = facets([((0, side, 0.35), (0, side * high, 0.05)), ((0, -side, -0.35), (0, side * low, 0.05)), ((-1, 0, 0), (0.012, 0, 0))], 0.0, [0, min(side * low, side * high) - 0.2, -0.3], [0.2, max(side * low, side * high) + 0.2, 0.5])
            inner = plate(outline, -0.2, 0.2, 0.0, 0.006, "x").grow(-0.034)
            plated = slab(blade, region.keep(inner), 0.02, edge=0.007)
            fine = seam(plated, region.keep(inner).grow(-0.028), 0.01, 0.006)
            dots = [(0.3, side * (low + 0.06), 0.09), (0.3, side * (high - 0.07), 0.12)]
            m.twins(plated, "", paint, relief=rivets(fine, dots, 0.008), share=1.2, **more)
        front = points[:4]
        line = [(side * y, z - 0.012) for y, z in front] + [(side * y, z + 0.024) for y, z in front[::-1]]
        m.add(plate(line, -0.017, 0.017, 0.0, 0.0, "x"), "", "neon", glow=LINE, order=LINES, error=0.002, **more)
        root = facets([((0, 1, 0), (0, max(side * 0.17, side * 0.32), 0)), ((0, -1, 0), (0, min(side * 0.17, side * 0.32), 0)), ((0, 0, 1), (0, 0, 0.27)), ((0, 0, -1), (0, 0, -0.1))] + sided(((1, side * 0.4, 0), (0.12, side * 0.25, 0))), 0.012,
                      [-0.25, -0.4, -0.12], [0.25, 0.4, 0.3])
        m.add(root, "", "gun", piece="body", cell=0.006)
        m.bolts(root, [(0.4, side * 0.25, z) for z in (-0.04, 0.08, 0.2)], (-1, 0, 0), 0.015, "", piece="body")


def _rail(m):
    more = {"piece": "cannon", "cell": 0.006}
    y = RAIL
    breech = facets([((0, 0, 1), (0, 0, 0.42)), ((0, 0, -1), (0, 0, -0.16)), ((0, 1, 0.12), (0, y + 0.13, 0)), ((0, -1, 0.2), (0, y - 0.13, 0))] + sided(((1, 0, 0.12), (0.115, y, 0)), ((1, 1, 0.2), (0.08, y + 0.09, 0)), ((1, -1, 0.2), (0.08, y - 0.09, 0))),
                    0.012, [-0.2, y - 0.25, -0.2], [0.2, y + 0.25, 0.45])
    m.add(breech, "", "iron", relief=seam(breech, box(3, 0.07, 3, at=(0, y, 0)), 0.012), **more)
    lid = slab(breech, box(0.5, 0.14, 0.34, at=(0.25, y, 0.14)), 0.016, edge=0.006)
    m.twins(lid, "", "pearl", relief=rivets(lid, [(0.2, y + 0.045, 0.02), (0.2, y - 0.045, 0.02), (0.2, y + 0.045, 0.26), (0.2, y - 0.045, 0.26)], 0.008), **more)
    for side in (1.0, -1.0):
        bar = facets([((0, 0, 1), (0, 0, 0.0)), ((0, 0, -1), (0, 0, MUZZLE + 0.12)), ((0, side, -0.022), (0, y + side * 0.098, 0)), ((0, -side, 0), (0, y + side * 0.052, 0))] + sided(((1, 0, -0.012), (0.036, 0, 0))), 0.007,
                     [-0.08, y - 0.16, MUZZLE], [0.08, y + 0.16, 0.05])
        m.add(bar, "", "gun", error=0.0015, relief=rivets(bar, [(s * 0.03, y + side * 0.076, z) for s in (1, -1) for z in np.linspace(-1.5, -0.25, 11)], 0.007), **more)
    m.add(drum(0.019, MUZZLE + 0.04, 0.0, 0.0, "z").move(y=y), "", "steel", **more)
    # The light goes along it, coil after coil.
    count = 10
    for k in range(count):
        z = -0.25 - 0.13 * k
        m.add(lathe([(0.024, z - 0.03), (0.044, z - 0.03), (0.044, z + 0.03), (0.024, z + 0.03)], "z", 0.0).move(y=y), "", "neon", error=0.004, glow=LINE * 1.2, order=(k + 0.4) / count, piece="cannon", cell=0.005)
    for z in (-0.44, -0.83, -1.22):
        clamp = plate([(-0.062, y - 0.115), (0.062, y - 0.115), (0.07, y), (0.062, y + 0.115), (-0.062, y + 0.115), (-0.07, y)], z - 0.028, z + 0.028, 0.008, 0.012)
        m.add(clamp.cut(drum(0.048, -2, 0, axis="z").move(y=y)), "", "pink" if z == -0.83 else "iron", **more)
    # Its end, with the ring that aims.
    z = MUZZLE
    m.add(lathe([(0.05, z - 0.02), (0.085, z - 0.02), (0.1, z + 0.02), (0.1, z + 0.13), (0.075, z + 0.17), (0.05, z + 0.17)], "z", 0.006).move(y=y), "", "steel",
          relief=sink(lathe([(0.05, z - 0.02), (0.085, z - 0.02), (0.1, z + 0.02), (0.1, z + 0.13), (0.075, z + 0.17), (0.05, z + 0.17)], "z", 0.006),
                      Solid(lambda p: np.maximum(0.012 - 0.03 * np.cos(np.arctan2(p[:, 1], p[:, 0]) * 6.0), np.abs(p[:, 2] - z - 0.075) - 0.035), [-1, -1, -2], [1, 1, 0]), 0.012, 0.004).move(y=y), **more)
    m.add(ring(0.066, 0.013, z - 0.022, "z").move(y=y), "", "neon", error=0.004, glow=LINE * 1.2, order=0.97, **more)
    aim = Solid(lambda p: np.maximum(np.abs(np.hypot(p[:, 0], p[:, 1] - y) - 0.19) - 0.011, np.maximum(np.abs(p[:, 2] - z - 0.08) - 0.03, 0.05 - np.abs(p[:, 0]))), [-0.21, y - 0.21, z + 0.04], [0.21, y + 0.21, z + 0.12])
    m.add(aim, "", "pink", error=0.002, **more)
    for turn in (20, -20, 160, -160):
        a = np.radians(turn)
        m.rod([(np.cos(a) * 0.09, y + np.sin(a) * 0.09, z + 0.08), (np.cos(a) * 0.185, y + np.sin(a) * 0.185, z + 0.08)], 0.012, "", "gun", sides=6, piece="cannon", alone=True)
    # What holds it to the head.
    m.twins(plate([(y + 0.05, -0.1), (y + 0.05, 0.28), (-0.12, 0.2), (-0.12, -0.08)], 0.06, 0.1, 0.01, 0.01, "x"), "", "gun", piece="cannon", cell=0.006)
    m.rod([(0.0, -0.14, -0.2), (0.0, y + 0.11, -0.62)], 0.022, "", "steel", alone=True, piece="cannon")
    m.rod(curve([(0.1, 0.16, 0.3), (0.2, 0.02, 0.44), (0.17, -0.22, 0.5), (0.05, y, 0.4)], 9), 0.024, "", "rubber", sides=7, ribs=(0.007, 0.022), piece="body")


def _sides(m):
    """Two small pods that keep it upright."""
    more = {"piece": "pod_*", "cell": 0.006}
    arm = plate([(0.12, -0.025), (0.44, 0.02), (0.44, 0.065), (0.12, 0.045)], 0.04, 0.16, 0.01, 0.005)
    m.twins(arm, "", "gun", **more)
    pod = facets([((0, 1, 0.25), (0, 0.2, 0.1)), ((0, -1, 0.25), (0, -0.15, 0.1)), ((0, 0, -1), (0, 0, -0.1)), ((1, 0, 0.2), (0.52, 0, 0.1)), ((-1, 0, 0.2), (0.42, 0, 0.1)), ((0, 0, 1), (0, 0, 0.42)), ((1, 0, -0.7), (0.52, 0, 0.0)), ((-1, 0, -0.7), (0.42, 0, 0))], 0.012,
                 [0.35, -0.3, -0.15], [0.6, 0.35, 0.45])
    m.twins(pod, "", "pink", relief=seam(seam(pod, box(3, 3, 0.2, at=(0, 0, 0.16)), 0.01, 0.006), box(3, 0.1, 3, at=(0, 0.03, 0)), 0.01, 0.006), **more)
    m.twins(box(0.026, 0.2, 0.03, 0.0, at=(0.47, 0.025, -0.08)), "", "neon", glow=LINE, order=LINES, **more)
