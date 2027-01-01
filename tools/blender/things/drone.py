"""The drone: a hornet of glossy crimson. A beak of steel, two wings bent as those of a gull that reach forward like claws, two
fins, and a gun under it. It looks to -z and its middle is at the origin: see Drone, that counts on where its gun ends. Its wing at
+x, all that is beyond HINGE in drone.gdshader, hangs once it is about to break. Of what is on both sides, only that at +x is here."""
import numpy as np

from ..model import Model
from ..shapes import bolts, box, drum, facets, inlay, is_fine, lathe, plate, prism, ring, sides
from .machinery import hose, line, pad, ribbon, screws, tears

#: The orders of its lights. Those of the gun go from 0, at its breech, to 1: how far its charge has got.
LINES, EYES, ENGINES = 1.5, 2.5, 3.5
LINE = 2.2
#: How high its wing is, by how far from its middle.
GULL = [(0.0, -0.02), (0.36, 0.0), (0.62, 0.13), (0.9, 0.24), (1.15, 0.16), (1.4, -0.08), (1.72, -0.5)]
#: How much larger its engines are than they are drawn, and where they are.
ENGINE, ENGINE_AT = 1.36, np.array((0.49, -0.225, 0.1))


def build(only=()):
    m = Model(1.2, 2.75)
    for make in (_hull, _nose, _fins, _wings, _engines, _gun, _tears):
        if not only or make.__name__[1:] in only:
            make(m)
    return m


def _core(g=0.0):
    planes = [((0, 1, -0.24), (0, 0.25, 0)), ((0, -1, -0.2), (0, -0.2, 0)), ((0, 0.25, 1), (0, 0, 0.56)), ((0, -0.8, 1), (0, -0.16, 0.42)), ((0, 0, -1), (0, 0, -0.86)),
              *sides(((1, 0, -0.3), (0.31, 0, 0)), ((1, 0.95, -0.3), (0.22, 0.19, 0)), ((1, -1.1, -0.25), (0.2, -0.15, 0)), ((1, 0, 0.7), (0.28, 0, 0.4)))]
    return facets(planes, g - 0.026).round(0.035 + 0.5 * g, 5)


def _hull(m):
    m.part("hull", "", piece="body", share=0.8, error=0.0025)
    m.add(_core(), "graphite")
    # Its spine shines.
    for s in (1, -1):
        m.add(inlay(_core, box(0.018, 1, 1.12, at=(s * 0.030, 0.4, 0.0)), -0.03, 0.030), "gun")
    m.lamp(inlay(_core, box(0.036, 1, 1.1, at=(0, 0.4, 0.0)), -0.03, 0.022), LINE, LINES)
    m.part("plates", "", True, piece="body", share=1.3, error=0.0016)
    # Its plates: a cowl in three along its spine, and cheeks.
    for low, high, paint in ((-0.8, -0.28, "crimson"), (-0.255, 0.14, "crimson"), (0.165, 0.6, "crimson")):
        region = [(low, 0.045), (high, 0.045), (high, 0.6), (low, 0.6)]
        armour = pad(_core, region, "y", 0.02, 0.7, 0.036, 0.011, 0.02)
        if is_fine():
            armour = armour - (line(region, "y", 0.0, 0.8, 0.035, 0.006) - _core(0.029))
        if high == 0.14:
            stripe = box(1, 1, 0.075, at=(0.5, 0.3, 0.055))
            m.add(armour & stripe, "ivory")
            armour = armour - stripe
        m.add(armour, paint)
        m.fine(lambda: bolts(_core(0.036), [(0.09, 1, low + 0.12), (0.09, 1, high - 0.06)], (0, -1, 0), 0.0085), "steel")
    chin = [(-0.68, -0.6), (0.12, -0.6), (0.12, -0.05), (-0.68, -0.05)]
    m.add(pad(_core, [(y, z) for z, y in chin], "x", -0.0001, 0.6, 0.028, 0.010, 0.02), "crimson")
    # Two long eyes, as those of what hunts, in a frame.
    eye = facets([((0.42, 1, 0.36), (0.1, 0.097, -0.66)), ((-0.3, -1, -0.28), (0.1, -0.012, -0.66)), ((0, 0, 1), (0, 0, -0.29)), ((-1, 0, 0), (0.05, 0, 0)), ((1, 0, 0), (0.6, 0, 0)), ((0, 0, -1), (0, 0, -0.95))])
    frame = facets([((0.42, 1, 0.36), (0.1, 0.097, -0.66)), ((-0.3, -1, -0.28), (0.1, -0.012, -0.66)), ((0, 0, 1), (0, 0, -0.29)), ((-1, 0, 0), (0.05, 0, 0)), ((1, 0, 0), (0.6, 0, 0)), ((0, 0, -1), (0, 0, -0.95))], 0.024)
    m.add((_core(0.050) - _core(-0.02)) & (frame - eye), "gun")
    m.lamp((_core(0.043) - _core(-0.02)) & eye, 2.8, EYES)
    for x in (0.12, 0.2):
        m.add(hose([(x, -0.1, 0.44), (x + 0.03, -0.24, 0.42), (x, -0.33, 0.26), (x - 0.05, -0.36, 0.12)], 0.022, 0.018, 0.005), "rubber" if x == 0.12 else "copper")


def _nose(m):
    m.part("beak", "", piece="nose", share=1.2, error=0.0012)
    beak = [((0, 1, -0.17), (0, 0.07, -0.8)), ((0, -1, -0.27), (0, -0.055, -0.8)), ((0, 0, 1), (0, 0, -0.72)), ((0, 0, -1), (0, 0, -1.16)),
            *sides(((1, 0, -0.18), (0.075, 0, -0.8)), ((1, 0.8, -0.24), (0.05, 0.05, -0.8)))]
    m.add(facets(beak).round(0.007), "steel")
    collar = [((0, 1, 0), (0, 0.118, 0)), ((0, -1, 0), (0, -0.102, 0)), ((0, 0, 1), (0, 0, -0.74)), ((0, 0, -1), (0, 0, -0.86)),
              *sides(((1, 0, 0), (0.118, 0, 0)), ((1, 1, 0), (0.082, 0.082, 0)), ((1, -1, 0), (0.082, -0.072, 0)))]
    m.add(facets(collar).round(0.014), "graphite")
    m.fine(lambda: [box(0.26, 0.26, 0.012, at=(0, 0.01, -0.80)) & facets(collar, 0.004)], "copper")


def _fins(m):
    m.part("cam", "", piece="body", share=0.8)
    m.add(lathe([(0, -0.42), (0.046, -0.42), (0.046, -0.24), (0.03, -0.215), (0, -0.2)], "z", 48, (0, 0.24, 0.06)), "gun")
    m.add(lathe([(0.030, -0.435), (0.046, -0.435), (0.046, -0.40), (0.030, -0.40)], "z", 48, (0, 0.24, 0.06)), "copper")
    m.add(drum(0.031, -0.428, -0.4, "z", 40, (0, 0.24, 0.06), 0.006), "glass")
    m.part("fin", "", True, piece="body", share=0.9, voxel=0.0026)
    def raised(solid):
        return solid.turn("z", -30, (0, 0.1, 0)).move(x=0.13)
    # Around x, in (y, z).
    shape = [(0.12, 0.08), (0.16, 0.5), (0.42, 0.74), (0.78, 0.98), (0.7, 0.72), (0.5, 0.54), (0.4, 0.4), (0.12, 0.42)]
    m.add(raised(plate(shape, -0.020, 0.020, "x", 0.012, 0.008, 0.008)), "crimson")
    m.add(raised(plate([(0.24, 0.24), (0.27, 0.48), (0.46, 0.66), (0.6, 0.78), (0.52, 0.65), (0.4, 0.5), (0.34, 0.36)], -0.028, 0.028, "x", 0.008, 0.007, 0.007)), "ivory")
    edge = [(0.2, 0.1), (0.24, 0.51), (0.5, 0.74), (0.76, 0.955), (0.75, 0.915), (0.515, 0.705), (0.270, 0.49), (0.228, 0.1)]
    m.lamp(raised(prism(edge, -0.026, 0.026, "x")), LINE, LINES)


def _wings(m):
    """A plate raised as a gull. Its front edge is a blade, and behind it runs a line of light."""
    # In (z, x).
    front = [(-0.2, 0.34), (-0.2, 0.62), (-0.25, 0.95), (-0.4, 1.22), (-0.66, 1.46), (-1.02, 1.64)]
    rear = [(-0.62, 1.66), (-0.24, 1.54), (0.04, 1.32), (0.2, 1.04), (0.27, 0.7), (0.32, 0.34)]

    def moved(points, by):
        """Towards its middle line, from its front."""
        far, near = np.array(rear[::-1], float), np.array(points, float)
        way = far - near
        return [tuple(p) for p in near + way / np.linalg.norm(way, axis=1, keepdims=True) * by]
    x, y = np.array(GULL).T
    fine = np.linspace(x[0], x[-1], 200)
    rises = np.interp(fine, x, y)
    for _ in range(3):
        rises = np.convolve(np.pad(rises, 10, "edge"), np.ones(21) / 21.0, "valid")

    def up(solid):
        """Thick at its root: from the front, that is how it is seen most, a flat plate would be a line."""
        def change(p):
            thick = 2.4 - 1.4 * np.clip((p[:, 0] - 0.4) / 0.95, 0.0, 1.0)
            return np.column_stack([p[:, 0], p[:, 1] * thick + np.interp(np.abs(p[:, 0]), fine, rises), p[:, 2]])
        return solid.sliced("x", np.arange(0.5, 1.7, 0.06)).warp(change)
    keep = box(1.4, 3, 3, at=(1.26, 0, 0))
    m.part("wing", "", True, piece="wing_l", share=1.1, error=0.0018)
    whole = front + rear
    m.add(up(plate([(z + (0.05 if (z, x) in front else 0.0), x) for z, x in whole], -0.028, 0.028, "y", 0.0, 0.01, 0.01) & keep), "graphite")
    # The blade, thin in front.
    bow, back = moved(front, -0.045), moved(front, 0.075)
    rows = []
    for (za, xa), (zb, xb) in zip(bow, back):
        rows.append([(xa, 0.0, za), (xa + (xb - xa) * 0.55, 0.030, za + (zb - za) * 0.55), (xb, 0.042, zb), (xb, -0.042, zb), (xa + (xb - xa) * 0.55, -0.030, za + (zb - za) * 0.55)])
    m.add(up(ribbon(rows) & keep), "crimson")
    m.lamp(up(prism(moved(front, 0.070) + moved(front, 0.102)[::-1], -0.038, 0.038, "y") & keep), LINE, LINES)
    # On top and under, plates in three along it.
    inside = moved(front, 0.116) + [(z - 0.02, x - 0.01) for z, x in rear]
    for low, high, paint in ((0.6, 0.93, "crimson"), (0.955, 1.29, "crimson"), (1.315, 1.62, "ivory")):
        def cut(g):
            return facets([((1, 0, 0.35), (high, 0, 0)), ((-1, 0, -0.35), (low, 0, 0)), ((0, 1, 0), (0, 1, 0)), ((0, -1, 0), (0, -1, 0)), ((0, 0, 1), (0, 0, 1)), ((0, 0, -1), (0, 0, -1.6))], g)
        armour = (prism(inside, -0.050, 0.050, "y") & cut(0.0)) | (prism(inside, -0.058, 0.058, "y", 0.0, -0.010) & cut(-0.010))
        if is_fine():
            armour = armour - ((prism(inside, -1, 1, "y", 0.0, -0.040) & cut(-0.036)) - (prism(inside, -2, 2, "y", 0.0, -0.047) & cut(-0.043)) - box(4, 0.102, 4))
        m.add(up(armour), paint)
        spots = {0.6: [(0.815, 0.16), (0.815, -0.04)], 0.955: [(1.17, 0.03), (1.17, -0.15)]}.get(low, [(1.44, -0.33)])
        m.fine(lambda: [up(one) for x, z in spots for one in bolts(armour, [(x, 1, z)], (0, -1, 0), 0.010) + bolts(armour, [(x, -1, z)], (0, 1, 0), 0.010)], "steel")
    # The joint that it turns in.
    at = (0.585, 0.105, 0.04)
    joint = lathe([(0, -0.23), (0.125, -0.23), (0.14, -0.222), (0.147, -0.2), (0.147, 0.2), (0.14, 0.222), (0.125, 0.23), (0, 0.23)], "z", 80, at)
    m.add(joint, "gun")
    m.add(lathe([(0.10, -0.24), (0.118, -0.24), (0.118, -0.22), (0.10, -0.22)], "z", 64, at), "copper")
    m.fine(lambda: screws((at[0], at[1], at[2] - 0.23), "-z", 6, 0.065, 0.011) + [ring(0.147, 0.006, "z", (at[0], at[1], at[2] + z)) for z in (-0.09, 0.09)], "steel")
    m.part("root", "", True, piece="body", share=0.7)
    m.add(box(0.3, 0.07, 0.3, at=(0.4, 0.045, 0.05), corner=0.016).turn("z", 14, (0.4, 0.045, 0)), "gun")
    m.add(box(0.09, 0.2, 0.34, at=(0.445, -0.03, 0.08), corner=0.016), "graphite")


def _engines(m):
    def put(solid):
        return solid.warp(lambda p: p * ENGINE + ENGINE_AT)
    m.part("engine", "", True, piece="engine_l", share=1.0, error=0.0018)
    shell = lathe([(0.1, -0.3), (0.112, -0.312), (0.128, -0.308), (0.155, -0.2), (0.162, 0.12), (0.125, 0.36), (0.1, 0.36), (0.13, 0.1), (0.12, -0.2)], "z", 96)
    if is_fine():
        shell = shell - [box(0.03, 0.4, 0.022, at=(0, 0.2, z)).turn("z", a) - drum(0.140, -1, 1, "z", 48) for z in (0.17, 0.215, 0.26) for a in range(0, 360, 45)]
    m.add(put(shell), "crimson")
    m.add(put(lathe([(0.145, -0.13), (0.174, -0.13), (0.178, -0.12), (0.178, 0.01), (0.174, 0.02), (0.145, 0.02)], "z", 96)), "ivory")
    m.fine(lambda: [put(one) for a in range(0, 360, 60) for one in bolts(drum(0.178, -0.13, 0.02, "z", 96), [(0, 1, -0.055)], (0, -1, 0), 0.008) for one in [one.turn("z", a)]], "steel")
    m.add(put(ring(0.139, 0.013, "z", (0, 0, -0.294), 80, 10)), "steel")
    # A ring of light, to find it from the front.
    m.lamp(put(ring(0.114, 0.016, "z", (0, 0, -0.300), 40, 8)), LINE, LINES)
    # What turns inside.
    blades = [box(0.075, 0.016, 0.05, at=(0.072, 0, -0.2)).turn("x", 32, (0, 0, -0.2)).turn("z", a) for a in range(0, 360, 40)] if is_fine() else []
    m.add([put(one) for one in blades], "steel")
    m.add(put(drum(0.119, -0.185, -0.12, "z", 48)), "graphite")
    m.add(put(lathe([(0, -0.27), (0.02, -0.262), (0.037, -0.22), (0.045, -0.12), (0, -0.12)], "z", 40)), "ivory")
    m.lamp(put(lathe([(0, 0.27), (0.112, 0.27), (0.112, 0.31), (0.06, 0.335), (0, 0.34)], "z", 24)), 2.4, ENGINES)


def _gun(m):
    y = -0.4
    m.part("gun", "", piece="nose", share=0.9)
    m.add(box(0.13, 0.13, 0.36, at=(0, y, 0.0), corner=0.02).round(0.012), "graphite")
    m.add(box(0.146, 0.085, 0.24, at=(0, y, 0.02), corner=0.012).round(0.008), "crimson")
    m.add(box(0.09, 0.16, 0.2, at=(0, -0.28, 0.0), corner=0.014), "gun")
    m.add(drum(0.02, -0.7, -0.15, "z", 32, (0, y, 0)), "steel")
    for k in range(4):
        m.lamp(lathe([(0.0, -0.26), (0.036, -0.26), (0.042, -0.252), (0.042, -0.208), (0.036, -0.2), (0.0, -0.2)], "z", 20, (0, y, -0.12 * k)), LINE * 1.2, (k + 0.5) / 4.5)
    m.add(lathe([(0.035, -0.77), (0.07, -0.77), (0.083, -0.757), (0.087, -0.74), (0.087, -0.68), (0.07, -0.655), (0.035, -0.655)], "z", 60, (0, y, 0)), "steel")
    m.lamp(ring(0.046, 0.013, "z", (0, y, -0.770), 28, 8), LINE, 0.96)
    m.part("rail", "", True, piece="nose", share=0.8)
    m.add(box(0.026, 0.105, 0.56, at=(0.052, y, -0.43), corner=0.007).round(0.006), "gun")
    m.fine(lambda: bolts(box(0.026, 0.105, 0.56, at=(0.052, y, -0.43)), [(1, y, z) for z in (-0.22, -0.34, -0.46, -0.58)], (-1, 0, 0), 0.008), "copper")


def _tears(m):
    """Where its pieces come apart."""
    tears(m, "tear", [("wing_l", (0.50, 0.10, 0.04), ("z", 90.0)), ("wing_r", (-0.50, 0.10, 0.04), ("z", -90.0)), ("body", (0.46, 0.06, 0.05), ("z", -90.0)), ("body", (-0.46, 0.06, 0.05), ("z", 90.0)),
                      ("engine_l", (0.49, -0.02, 0.1), ("z", 0.0)), ("engine_r", (-0.49, -0.02, 0.1), ("z", 0.0)), ("nose", (0.0, -0.22, 0.0), ("z", 0.0))], 0.085, ("ivory", "copper", "scarlet", "rubber"))
