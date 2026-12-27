"""The drone: a hornet of dark crimson. A beak of steel, two wings bent as those of a gull that reach forward like claws,
two fins, and a gun under it. It looks to -z and its middle is at the origin: see Drone, that counts on where its gun
ends. Its right wing, all that is beyond HINGE in drone.gdshader, hangs once it is about to break."""
import numpy as np

from .plates import circle, lifted, sided, slab
from .skins import Coat, SkinnedMachine, curve, rivets, seam, sink
from .solid import Solid, box, drum, facets, lathe, plate, ring, skin

#: The orders of its lights. Those of the gun go from 0, at its breech, to 1: how far its charge has got.
LINES, EYES, ENGINES = 1.5, 2.5, 3.5
LINE = 2.0
#: How high its wing is, by how far from its middle.
GULL = [(0.0, -0.02), (0.36, 0.0), (0.62, 0.13), (0.9, 0.24), (1.15, 0.16), (1.4, -0.08), (1.72, -0.5)]
COATS = {
    "crimson": Coat((0.45, 0.02, 0.065), 0.0, 0.42, 0.5, share=1.0),
    "bone": Coat((0.86, 0.83, 0.76), 0.0, 0.45, 0.45, share=0.8),
    "iron": Coat((0.13, 0.14, 0.165), 0.55, 0.46, 0.35),
    "gun": Coat((0.34, 0.35, 0.38), 0.9, 0.4, 0.2, 0.25),
    "steel": Coat((0.7, 0.71, 0.73), 0.95, 0.22, 0.0, 0.2, share=0.8),
    "rubber": Coat((0.045, 0.045, 0.05), 0.0, 0.78),
    "glass": Coat((0.02, 0.022, 0.03), 0.0, 0.07),
    "neon": Coat((0.03, 0.03, 0.03), 0.0, 0.4),
}


#: How much larger its engines are than they were drawn, and where they are.
ENGINE, ENGINE_AT = 1.36, (0.49, -0.225, 0.1)


def build(coarse=1.0):
    m = SkinnedMachine(coarse, 0.003, coats=COATS)
    _hull(m)
    _wings(m)
    _engines(m)
    _gun(m)
    return m


def _hull(m):
    more = {"piece": "body", "cell": 0.007}
    hull = facets([((0, 1, -0.24), (0, 0.25, 0)), ((0, -1, -0.2), (0, -0.2, 0)), ((0, 0.25, 1), (0, 0, 0.56)), ((0, -0.8, 1), (0, -0.16, 0.42)), ((0, 0, -1), (0, 0, -0.86))]
                  + sided(((1, 0, -0.3), (0.31, 0, 0)), ((1, 0.95, -0.3), (0.22, 0.19, 0)), ((1, -1.1, -0.25), (0.2, -0.15, 0)), ((1, 0, 0.7), (0.28, 0, 0.4))),
                  0.014, [-0.6, -0.5, -1.0], [0.6, 0.6, 0.8])
    core = hull.grow(-0.026)
    m.add(core, "", "iron", error=0.004, relief=seam(seam(core, box(3, 3, 0.4, at=(0, 0, 0.0))), box(3, 0.13, 3)), **more)
    # Its plates: a cowl in two along its spine, and cheeks.
    for low, high, paint in ((-0.8, -0.28, "crimson"), (-0.245, 0.16, "crimson"), (0.195, 0.6, "crimson")):
        region = facets([((0, 0, 1), (0, 0, high)), ((0, 0, -1), (0, 0, low)), ((-1, 0, 0), (0.028, 0, 0)), ((0.35, -1, 0), (0, 0.035, 0))], 0.0, [0, -0.6, low - 0.01], [0.6, 0.6, high + 0.01])
        plated = slab(core, region, 0.034, edge=0.01)
        m.twins(plated, "", paint, relief=rivets(seam(plated, region.grow(-0.04), 0.011, 0.007), [(0.1, 0.4, low + 0.07), (0.1, 0.4, high - 0.07), (0.4, 0.1, high - 0.07)], 0.008), share=1.2, **more)
    chin = facets([((0, 0, 1), (0, 0, 0.12)), ((0, 0, -1), (0, 0, -0.68)), ((0, 1, 0), (0, -0.055, 0))], 0.0, [-0.6, -0.6, -0.7], [0.6, 0.0, 0.14])
    under = slab(core, chin, 0.026, edge=0.01)
    m.add(under, "", "crimson", relief=seam(under, chin.grow(-0.05), 0.011, 0.007), **more)
    # Its spine shines, and so do its two eyes: long, as those of what hunts.
    m.add(skin(core, box(0.03, 1, 1.1, at=(0, 0.4, 0.0)), 0.012, 0.03), "", "neon", glow=LINE, order=LINES, **more)
    eye = facets([((0.42, 1, 0.36), (0.1, 0.09, -0.66)), ((-0.3, -1, -0.28), (0.1, -0.008, -0.66)), ((0, 0, 1), (0, 0, -0.3)), ((-1, 0, 0), (0.05, 0, 0))], 0.0, [0, -0.4, -0.95], [0.6, 0.4, -0.29])
    m.twins(skin(hull, eye, 0.016, 0.03), "", "neon", glow=2.6, order=EYES, error=0.0015, piece="body", cell=0.005)
    m.twins(slab(core, eye.grow(0.022), 0.037, edge=0.006), "", "iron", piece="body", cell=0.005)
    # The beak.
    beak = facets([((0, 1, -0.17), (0, 0.07, -0.8)), ((0, -1, -0.27), (0, -0.055, -0.8)), ((0, 0, 1), (0, 0, -0.72))] + sided(((1, 0, -0.18), (0.075, 0, -0.8)), ((1, 0.8, -0.24), (0.05, 0.05, -0.8))),
                  0.004, [-0.2, -0.2, -1.4], [0.2, 0.2, -0.7])
    m.add(beak, "", "steel", error=0.0015, share=1.3, piece="nose", cell=0.005)
    collar = facets([((0, 1, 0), (0, 0.115, 0)), ((0, -1, 0), (0, -0.1, 0)), ((0, 0, 1), (0, 0, -0.74)), ((0, 0, -1), (0, 0, -0.86))] + sided(((1, 0, 0), (0.115, 0, 0)), ((1, 1, 0), (0.08, 0.08, 0)), ((1, -1, 0), (0.08, -0.07, 0))),
                    0.01, [-0.2, -0.2, -0.9], [0.2, 0.2, -0.7])
    m.add(collar, "", "gun", relief=seam(collar, box(1, 1, 0.05, at=(0, 0, -0.8)), 0.012), piece="nose", cell=0.005)
    # What sees, on its brow, and its two fins.
    m.add(lathe([(0, -0.42), (0.042, -0.42), (0.042, -0.24), (0, -0.2)], "z", 0.006).move(y=0.235, z=0.06), "", "gun", **more)
    m.add(drum(0.03, -0.43, -0.4, 0.004, "z").move(y=0.235, z=0.06), "", "glass", **more)
    outline = [(0.12, 0.08), (0.16, 0.5), (0.42, 0.74), (0.78, 0.98), (0.7, 0.72), (0.5, 0.54), (0.4, 0.4), (0.12, 0.42)]
    fin = plate(outline, -0.018, 0.018, 0.01, 0.006, "x")
    inner = plate([(0.24, 0.24), (0.27, 0.48), (0.46, 0.66), (0.6, 0.78), (0.52, 0.65), (0.4, 0.5), (0.34, 0.36)], -0.03, 0.03, 0.006, 0.006, "x")

    def raised(solid):
        return solid.turn("z", -30, (0, 0.1, 0)).move(x=0.13)
    m.twins(raised(fin), "", "iron", **more)
    m.twins(raised(inner), "", "crimson", relief=raised(sink(inner, plate([(0.32, 0.36), (0.34, 0.46), (0.44, 0.58), (0.42, 0.5)], -1, 1, axis="x"), 0.008)), **more)
    edge = plate([(0.2, 0.1), (0.24, 0.51), (0.5, 0.74), (0.76, 0.955), (0.75, 0.925), (0.51, 0.715), (0.262, 0.495), (0.222, 0.1)], -0.024, 0.024, 0.0, 0.0, "x")
    m.twins(raised(edge), "", "neon", glow=LINE, order=LINES, **more)
    for x in (0.12, 0.2):
        m.rod(curve([(x, -0.1, 0.44), (x + 0.03, -0.24, 0.42), (x, -0.33, 0.26), (x - 0.05, -0.36, 0.12)], 8), 0.021, "", "rubber", sides=7, ribs=(0.006, 0.02), piece="body")


def _wings(m):
    """A flat plate, raised as a gull. Its front edge is a blade, and behind it runs a line of light."""
    more = {"piece": "wing_*", "cell": 0.007}
    # In (z, x).
    front = [(-0.2, 0.34), (-0.2, 0.62), (-0.25, 0.95), (-0.4, 1.22), (-0.66, 1.46), (-1.02, 1.64)]
    rear = [(-0.62, 1.66), (-0.24, 1.54), (0.04, 1.32), (0.2, 1.04), (0.27, 0.7), (0.32, 0.34)]
    whole = front + rear

    def moved(points, by):
        """Towards its middle line, from its front."""
        far = np.array(rear[::-1], float)
        near = np.array(points, float)
        way = far - near
        return [tuple(p) for p in near + way / np.linalg.norm(way, axis=1, keepdims=True) * by]

    def strip(a, b, low, high, edge=0.0):
        return plate(moved(front, a) + moved(front, b)[::-1], low, high, edge, 0.0, "y")

    def up(solid):
        """Thick at its root: from the front, that is how it is seen most, a flat plate would be a line."""
        thick = Solid(lambda p: solid(p / np.column_stack([np.ones(len(p)), 2.4 - 1.4 * np.clip((p[:, 0] - 0.4) / 0.95, 0.0, 1.0), np.ones(len(p))])),
                      solid.low * [1, 2.4, 1], solid.high * [1, 2.4, 1])
        return lifted(thick, GULL, 0.02)
    core = plate(whole, -0.026, 0.026, 0.014, 0.012, "y")
    keep = facets([((-1, 0, 0), (0.56, 0, 0))], 0.0, [0.5, -1, -1.3], [1.9, 1, 1])
    m.pair(up(core).keep(keep), "*-wing", "iron", error=0.003, **more)
    # The blade: thin in front.
    blade = plate(moved(front, -0.045) + moved(front, 0.07)[::-1], -0.045, 0.045, 0.0, 0.0, "y")
    sharp = strip(-0.05, 0.4, -0.2, 0.2)
    m.pair(up(Solid(lambda p: np.maximum(blade(p), np.abs(p[:, 1]) - 0.008 + 0.55 * sharp(p)), blade.low, blade.high)).keep(keep), "*-wing", "crimson", error=0.0025, share=1.2, **more)
    m.pair(up(strip(0.066, 0.092, -0.034, 0.034)).keep(keep), "*-wing", "neon", glow=LINE, order=LINES, **more)
    # On top and under, plates in three along it.
    body = plate(whole, -0.05, 0.05, 0.01, 0.012, "y")
    inside = plate(moved(front, 0.108) + [(z - 0.02, x - 0.01) for z, x in rear], -0.05, 0.05, 0.008, 0.01, "y")
    for low, high, paint in ((0.6, 0.93, "crimson"), (0.95, 1.29, "crimson"), (1.31, 1.62, "bone")):
        cut = facets([((1, 0, 0.35), (high, 0, 0)), ((-1, 0, -0.35), (low, 0, 0))], 0.0, [0.3, -0.3, -1.1], [1.9, 0.3, 0.5])
        plated = inside.keep(cut, 0.008)
        fine = seam(plated, inside.grow(-0.045) & cut.grow(-0.035), 0.012, 0.007)
        m.pair(up(plated), "*-wing", paint, relief=up(rivets(fine, [((low + high) / 2 + 0.04, s, z) for s in (0.05, -0.05) for z in (-0.02, 0.1)] if high < 1.4 else [(1.44, 0.05, -0.33)], 0.009)), share=1.2, **more)
    # The joint that it turns in, and its bolts.
    joint = lathe([(0, -0.23), (0.13, -0.23), (0.145, -0.2), (0.145, 0.2), (0.13, 0.23), (0, 0.23)], "z", 0.01).move(0.585, 0.105, 0.04)
    m.pair(joint, "*-wing", "gun", relief=seam(joint, box(3, 3, 0.2, at=(0, 0, 0.04)), 0.014), **more)
    m.pair(box(0.3, 0.07, 0.3, 0.016, at=(0.4, 0.045, 0.05)).turn("z", 14, (0.4, 0.045, 0)), "*-root", "gun", piece="body", cell=0.007)
    m.pair(box(0.09, 0.2, 0.34, 0.016, at=(0.445, -0.03, 0.08)), "*-root", "iron", piece="body", cell=0.007)


def _engines(m):
    more = {"piece": "engine_*", "cell": 0.007}

    def put(solid):
        return Solid(lambda p: solid(p / ENGINE) * ENGINE, solid.low * ENGINE, solid.high * ENGINE).move(*ENGINE_AT)
    shell = lathe([(0.1, -0.3), (0.125, -0.31), (0.155, -0.2), (0.16, 0.12), (0.125, 0.36), (0.1, 0.36), (0.13, 0.1), (0.12, -0.2)], "z", 0.005)
    slots = Solid(lambda p: np.maximum(np.abs((p[:, 2] - 0.14) % 0.05 - 0.025) - 0.011, np.abs(p[:, 2] - 0.21) - 0.06), shell.low, shell.high)
    m.pair(put(shell), "", "iron", relief=put(sink(seam(shell, box(3, 3, 0.18, at=(0, 0, -0.06)), 0.012), slots, 0.01, 0.004)), **more)
    band = lathe([(0.15, -0.13), (0.172, -0.13), (0.172, 0.02), (0.15, 0.02)], "z", 0.006)
    m.pair(put(band), "", "crimson", **more)
    m.pair(put(ring(0.137, 0.013, -0.292, "z")), "", "steel", **more)
    # Two rings of light, to find it from the front.
    m.pair(put(ring(0.117, 0.017, -0.296, "z")), "", "neon", glow=LINE, order=LINES, error=0.002, **more)
    # What turns inside, seen from the front.
    fan = Solid(lambda p: np.maximum(np.hypot(p[:, 0], p[:, 1]) - 0.118, np.maximum(np.abs(p[:, 2] + 0.2) - 0.02, 0.3 * np.hypot(p[:, 0], p[:, 1]) * -np.cos(np.arctan2(p[:, 1], p[:, 0]) * 7.0 + p[:, 2] * 30.0))),
                [-0.13, -0.13, -0.23], [0.13, 0.13, -0.17])
    m.pair(put(fan), "", "gun", error=0.004, **more)
    m.pair(put(lathe([(0, -0.27), (0.035, -0.22), (0.045, -0.12), (0, -0.12)], "z", 0.004)), "", "bone", **more)
    m.pair(put(drum(0.112, 0.28, 0.31, 0.004, "z")), "", "neon", glow=2.4, order=ENGINES, **more)


def _gun(m):
    more = {"piece": "nose", "cell": 0.006}
    y = -0.4
    m.add(box(0.13, 0.13, 0.36, 0.014, at=(0, y, 0.0)), "", "iron", relief=seam(box(0.13, 0.13, 0.36, 0.014, at=(0, y, 0.0)), box(1, 0.05, 1, at=(0, y, 0)), 0.012), **more)
    m.add(box(0.09, 0.16, 0.2, 0.014, at=(0, -0.28, 0.0)), "", "gun", **more)
    rail = box(0.026, 0.105, 0.56, 0.007, at=(0.05, y, -0.43))
    m.twins(rail, "", "gun", relief=rivets(rail, [(0.07, y, z) for z in (-0.22, -0.34, -0.46, -0.58)], 0.007), **more)
    for k in range(4):
        m.add(drum(0.036, -0.26 - 0.12 * k, -0.2 - 0.12 * k, 0.008, "z").move(y=y), "", "neon", glow=LINE * 1.2, order=(k + 0.5) / 4.5, **more)
    m.add(drum(0.02, -0.7, -0.15, 0.0, "z").move(y=y), "", "steel", **more)
    end = lathe([(0.035, -0.77), (0.075, -0.77), (0.085, -0.75), (0.085, -0.66), (0.035, -0.66)], "z", 0.005).move(y=y)
    m.add(end, "", "steel", **more)
    m.add(ring(0.044, 0.012, -0.768, "z").move(y=y), "", "neon", glow=LINE, order=0.96, **more)
    m.bolts(box(0.13, 0.13, 0.36, 0.014, at=(0, y, 0.0)), [(0.3, y + 0.035, 0.12), (0.3, y - 0.035, -0.12)], (-1, 0, 0), 0.013, "", piece="nose")
