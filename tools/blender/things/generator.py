"""The generator of a place, that is fed with scrap: a wide mouth that leans back, as a hopper, held by two arms over a
base that is bolted to the floor. Around the mouth goes its gauge, of 24 marks, and behind it stands its tank, that fills
up too. It looks to -z and the floor is y = 0. See Generator and generator.gdshader."""
import bmesh
import numpy as np

from ..model import Model
from ..shapes import around, bolt, box, curve, drum, from_faces, is_fine, lathe, prism, ring, rod, soft_box, together, tube

#: How far its mouth leans back, in degrees, and what it turns around: as in Generator and in its shader.
LEAN, PIVOT = 32.0, np.array((0.0, 1.45, 0.0))
#: The orders of its lights. Those of the gauge go from 0 to 1: how much charge lights each one. Those of its throat, from
#: HEART at the lip to one more at the bottom. Then what comes back each time that it is restored: lines, and a screen.
HEART, LINES, SCREENS = 2.0, (4.5, 5.5, 6.5), (7.5, 8.5, 9.5)
#: What turns by itself.
ROTOR = 1
MARKS = 24
TANK = (0.0, 0.0, 0.745)
TANK_LOW, TANK_HIGH = 0.46, 1.36
#: The wall of the throat: how far from its middle, by how deep.
WALL = ((-0.42, 0.655), (0.04, 0.345), (0.14, 0.27))


def build(only=()):
    m = Model()
    for name, make in (("base", _base), ("body", _body), ("arms", _arms), ("mouth", _mouth), ("throat", _throat), ("tank", _tank), ("cables", _cables)):
        if not only or name in only:
            make(m)
    return m


def _head(solid):
    """From the space of the mouth, that looks along -z around its own middle."""
    if isinstance(solid, list):
        return [_head(one) for one in solid]
    return solid.turn("x", LEAN).move(*PIVOT)


def _at(point):
    a, (x, y, z) = np.radians(LEAN), point
    return np.array((x, y * np.cos(a) - z * np.sin(a), y * np.sin(a) + z * np.cos(a))) + PIVOT


def _wall(z):
    return float(np.interp(z, *zip(*WALL)))


def _octagon(radius, low, high, corner=0.02):
    # Around y the points are (z, x).
    return prism(around(8, radius, 22.5), low, high, "y", corner)


def _base(m):
    m.part("base", "", error=0.004, voxel=0.005, share=0.8)
    m.add(_octagon(1.05, 0.0, 0.078), "graphite")
    m.add(_octagon(0.97, 0.05, 0.150), "gun")
    m.add(_octagon(0.90, 0.10, 0.162), "graphite")
    m.fine(lambda: [bolt((x, 0.149, z), (0, 1, 0), 0.016) for x, z in around(24, 0.905)], "steel")
    m.lamp(_octagon(0.985, 0.094, 0.118) - _octagon(0.93, 0.0, 0.3), 1.5, LINES[0], error=0.003)
    m.part("feet", "", twin=True, error=0.006, voxel=0.005, share=0.8)
    for turn in (45, -45):
        foot = soft_box(0.32, 0.098, 0.25, at=(0.97, 0.049, 0), radius=0.022)
        m.add(foot.turn("y", turn), "white")
        m.add(soft_box(0.12, 0.030, 0.19, at=(1.055, 0.100, 0), radius=0.010).turn("y", turn), "graphite")
        for d in (0.055, -0.055):
            m.add(drum(0.026, 0.09, 0.133, "y", 6, at=(1.055, 0, d), edge=0.004).turn("y", turn), "steel")


def _body(m):
    m.part("hull", "", error=0.005, voxel=0.005, share=0.8)
    side = [(-0.44, 0.60), (-0.38, 0.14), (0.42, 0.14), (0.50, 0.60), (0.42, 1.02), (-0.36, 1.02)]
    hull = prism([(y, z) for z, y in side], -0.60, 0.60, "x", 0.05)
    m.add(hull, "graphite")
    m.add(soft_box(1.12, 0.10, 0.80, at=(0, 0.19, 0.02), radius=0.02), "gun")
    m.fine(lambda: [soft_box(0.70, 0.022, 0.03, at=(0, 0.45 + k * 0.05, 0.475), radius=0.006) for k in range(7)], "gun")
    # Its armour: a plate on each side, with what lets it breathe.
    m.part("sides", "", twin=True, error=0.004, voxel=0.005)
    plate = soft_box(0.075, 0.62, 0.60, at=(0.615, 0.60, 0.03), radius=0.030)
    if is_fine():
        plate = plate - [soft_box(0.05, 0.030, 0.40, at=(0.655, 0.575 + k * 0.058, 0.03), radius=0.012) for k in range(5)] \
            - box(0.02, 0.008, 1, at=(0.652, 0.50, 0.03))
    m.add(plate, "white")
    m.fine(lambda: [soft_box(0.016, 0.030, 0.40, at=(0.632, 0.575 + k * 0.058, 0.03), radius=0.004) for k in range(5)], "graphite")
    m.add(soft_box(0.026, 0.080, 0.46, at=(0.648, 0.405, 0.03), radius=0.010), "orange")
    m.fine(lambda: [bolt((0.652, y, z), (1, 0, 0), 0.015) for y in (0.335, 0.865) for z in (-0.215, 0.275)], "steel")
    # The desk under the mouth, with its three screens.
    m.part("desk", "", error=0.004, voxel=0.005)

    def leant(solid):
        return solid.turn("x", 11.3, (0, 0.6, -0.47))
    m.add(leant(soft_box(1.00, 0.38, 0.11, at=(0, 0.60, -0.462), radius=0.030)), "white")
    m.add(leant(soft_box(0.90, 0.27, 0.03, at=(0, 0.60, -0.512), radius=0.012)), "graphite")
    for x in (0.28, 0.0, -0.28):
        m.add(leant(soft_box(0.252, 0.202, 0.026, at=(x, 0.60, -0.524), radius=0.010)), "gun")
    m.add(leant(soft_box(0.36, 0.022, 0.03, at=(0, 0.768, -0.512), radius=0.008)), "orange")
    m.fine(lambda: [bolt(leant(box(0.001, 0.001, 0.001, at=(s * 0.468, y, -0.516))).bounds()[0], (0, -0.19, -1), 0.012) for s in (-1, 1) for y in (0.45, 0.75)], "steel")
    for k, x in enumerate((0.28, 0.0, -0.28)):
        m.lamp(leant(box(0.215, 0.165, 0.020, at=(x, 0.60, -0.532))), 1.0, SCREENS[k])
    m.add(soft_box(0.82, 0.14, 0.07, at=(0, 0.26, -0.495), radius=0.018), "gun")
    m.fine(lambda: [soft_box(0.036, 0.080, 0.04, at=(k * 0.066, 0.26, -0.525), radius=0.008) for k in range(-5, 6)], "ink")


def _arms(m):
    m.part("arms", "", twin=True, error=0.004, voxel=0.005)
    m.add(prism([(0.12, -0.30), (0.12, 0.34), (0.50, 0.36), (1.18, 0.20), (1.50, 0.17), (1.62, 0.08), (1.62, -0.08), (1.50, -0.17), (1.15, -0.17), (0.50, -0.24)], 0.880, 0.960, "x", 0.04), "graphite")
    outline = [(0.23, -0.21), (0.23, 0.26), (0.50, 0.28), (1.18, 0.13), (1.22, 0.0), (1.15, -0.11), (0.50, -0.16)]
    slot = [(0.35, 0.010), (0.35, 0.052), (1.14, 0.014), (1.14, -0.028)]
    m.add(prism(outline, 0.93, 0.992, "x", 0.05) - prism(slot, 0.978, 1.2, "x"), "white")
    m.fine(lambda: [bolt((0.991, y, z), (1, 0, 0), 0.015) for y, z in ((0.29, -0.15), (0.29, 0.20), (0.52, 0.215), (0.55, -0.10), (1.10, -0.06))], "steel")
    m.add(prism([(0.50, 0.100), (0.50, 0.190), (0.98, 0.110), (1.04, 0.060)], 0.96, 1.000, "x", 0.012), "orange")
    m.lamp(prism(slot, 0.96, 0.9965, "x", 0.012), 1.6, LINES[1], error=0.003)
    # What the mouth turns in.
    m.part("hubs", "", twin=True, error=0.0055, voxel=0.005)
    pivot = (0, PIVOT[1], 0)
    m.add(lathe([(0, 0.78), (0.17, 0.78), (0.17, 0.99), (0.155, 1.008), (0.140, 1.012), (0.128, 1.030), (0, 1.030)], "x", 72, at=pivot), "orange")
    m.add(drum(0.078, 0.95, 1.046, "x", 6, at=pivot, edge=0.010), "steel")
    m.fine(lambda: [bolt((1.010, PIVOT[1] + p, q), (1, 0, 0), 0.012) for p, q in around(10, 0.148)], "gun")
    m.lamp(ring(0.103, 0.0125, "x", at=(1.032, PIVOT[1], 0), around=44, sides=8), 1.6, LINES[1], error=0.004)
    m.add(soft_box(0.21, 0.13, 0.68, at=(0.89, 0.195, 0.03), radius=0.022), "gun")
    m.add(soft_box(0.38, 0.11, 0.21, at=(0.74, 0.36, 0.05), radius=0.018), "gun")


def _mouth(m):
    """The lip, that says where to throw, the ring of the gauge and what covers it all."""
    m.part("lip", "", error=0.0055, voxel=0.005, share=1.1)
    lip = lathe([(0.630, -0.40), (0.650, -0.482), (0.672, -0.508), (0.755, -0.508), (0.780, -0.488), (0.785, -0.36), (0.65, -0.36)], "z", 144)
    m.add(_head(lip), "orange")

    def arrows():
        shape = [(0.655, 0.0), (0.745, 0.075), (0.745, 0.028), (0.690, 0.0), (0.745, -0.028), (0.745, -0.075)]
        return [_head(prism(shape, -0.5095, -0.49, "z").turn("z", 11.25 + k * 22.5)) for k in range(16)]
    m.fine(arrows, "ink")
    m.add(_head(lathe([(0.77, -0.470), (0.862, -0.470), (0.876, -0.455), (0.876, -0.31), (0.77, -0.31)], "z", 144)), "rubber")

    def level(points):
        # From the bottom to the top, by both sides.
        a, p = np.radians(LEAN), points - PIVOT
        high = p[:, 1] * np.cos(a) + p[:, 2] * np.sin(a)
        turn = np.degrees(np.arctan2(high, np.abs(p[:, 0]))) + 90.0
        return (np.floor(np.clip(turn / 360.0 * MARKS, 0.0, MARKS / 2 - 0.01)) + 0.5) / (MARKS / 2)
    wedge = lathe([(0.80, -0.484), (0.886, -0.484), (0.909, -0.462), (0.909, -0.352), (0.80, -0.345)], "z", 144)
    half = np.radians(360.0 / MARKS / 2.0 - 1.7)
    marks = [wedge & prism([(0, 0), (1.2 * np.cos(half), -1.2 * np.sin(half)), (1.2 * np.cos(half), 1.2 * np.sin(half))], -1, 1, "z").turn("z", (k + 0.5) * 360.0 / MARKS) for k in range(MARKS)]
    m.lamp(_head(together(marks)), 2.0, level, error=0.0045)
    m.part("cowl", "", error=0.0065, voxel=0.005)
    cowl = lathe([(0.78, -0.33), (0.862, -0.33), (0.892, -0.30), (0.896, -0.20), (0.890, -0.10), (0.85, 0.01), (0.77, 0.115), (0.67, 0.195), (0.55, 0.245), (0.30, 0.262), (0.30, 0.20), (0.70, 0.03), (0.78, -0.10)], "z", 160)
    if is_fine():
        cowl = cowl - [box(0.30, 0.010, 1, at=(0.86, 0, 0)).turn("z", k * 45.0 + 22.5) for k in range(8)] \
            - [soft_box(0.05, 0.034, 0.17, at=(0.895, 0, -0.10), radius=0.012).turn("z", k * 45.0 + d) for k in range(8) for d in (-9, -3, 3, 9)]
    m.add(_head(cowl), "white")
    m.add(_head(lathe([(0.86, -0.300), (0.9005, -0.296), (0.9025, -0.262), (0.86, -0.256)], "z", 160)), "orange")
    m.fine(lambda: _head([bolt((x, y, -0.225), (x, y, 0), 0.013) for x, y in [*around(8, 0.895, 16.0), *around(8, 0.895, 29.0)]]), "steel")
    # A coil of copper goes around its back.
    if is_fine():
        m.add(_head([ring(0.415 + k * 0.030, 0.017, "z", at=(0, 0, 0.262 - k * 0.0055), around=120, sides=10) for k in range(5)]), "copper")
    else:
        m.add(_head(lathe([(0.395, 0.2), (0.395, 0.270), (0.41, 0.277), (0.535, 0.258), (0.552, 0.245), (0.552, 0.2)], "z", 120)), "copper")
    m.lamp(_head(lathe([(0.78, 0.05), (0.843, 0.048), (0.835, 0.072), (0.797, 0.110), (0.780, 0.118), (0.75, 0.10)], "z", 96)), 1.6, LINES[2], error=0.0055)
    # Four clamps hold the lip, and two bars its weight.
    m.part("clamps", "", twin=True, error=0.006, voxel=0.005)
    for turn in (45, 135):
        m.add(_head(soft_box(0.13, 0.145, 0.27, at=(0, 0.885, -0.30), radius=0.024).turn("z", -turn)), "gun")
        m.add(_head([drum(0.024, 0.945, 0.972, "y", 6, at=(0, 0, z), edge=0.004).turn("z", -turn) for z in (-0.24, -0.36)]), "steel")
    low, tip = np.array((0.42, 0.20, -0.62)), _at((0.42, -0.72, -0.20))
    way = tip - low
    m.add(rod(low, low + way * 0.58, 0.058), "white")
    m.add(rod(low + way * 0.54, low + way * 0.62, 0.068), "graphite")
    m.add(rod(low + way * 0.5, tip, 0.032), "steel")
    m.add([drum(0.066, -0.055, 0.055, "x", 32, at=(0.42, p[1], p[2]), edge=0.010) for p in (low, tip)], "graphite")


def _throat(m):
    m.part("funnel", "", error=0.005, voxel=0.005)
    m.add(_head(lathe([(0.655, -0.42), (0.345, 0.04), (0.27, 0.14), (0.27, 0.2), (0.32, 0.2), (0.42, 0.05), (0.69, -0.35), (0.69, -0.42)], "z", 128)), "gun")
    m.add(_head(drum(0.30, 0.115, 0.205, "z", 64)), "graphite")
    m.fine(lambda: _head([rod((_wall(-0.40) * np.cos(t), _wall(-0.40) * np.sin(t), -0.40), (_wall(0.02) * np.cos(t), _wall(0.02) * np.sin(t), 0.02), 0.009, 10) for t in np.arange(20) * np.pi / 10]), "copper")
    for depth, z in ((0.05, -0.36), (0.35, -0.215), (0.65, -0.08)):
        m.lamp(_head(lathe([(_wall(z - 0.02) + 0.012, z - 0.02), (_wall(z) - 0.013, z), (_wall(z + 0.02) + 0.012, z + 0.02)], "z", 88)), 2.0, HEART + depth, error=0.0045)
    m.lamp(_head(drum(0.25, 0.1, 0.13, "z", 48)), 2.2, HEART + 0.95, error=0.003)
    # What turns: five blades that go down the wall, and what they turn around.
    m.part("rotor", "", limb=ROTOR, error=0.005, voxel=0.004, share=0.7)
    for k in range(5):
        spots, inner, outer = np.linspace(-0.30, 0.03, 9), [], []
        for z in spots:
            tall = 0.085 + 0.05 * min(max((z + 0.3) / 0.35, 0.0), 1.0)
            t = (k + (z + 0.3) * 2.2) / 5.0 * 2.0 * np.pi
            for r, line in ((_wall(z) - 0.016 - tall, inner), (_wall(z) - 0.016, outer)):
                line.append((r * np.cos(t), r * np.sin(t), z))
        inner, outer = np.array(inner), np.array(outer)
        m.add(_head(_blade(inner, outer, 0.011)), "steel")
    m.add(_head([box(0.245, 0.055, 0.044, at=(0.19, 0, 0.05), corner=0.0).turn("z", k * 72.0 + 28) for k in range(5)]), "gun")
    m.add(_head(lathe([(0, -0.085), (0.035, -0.072), (0.080, 0.02), (0.088, 0.075), (0, 0.075)], "z", 40)), "orange")


def _blade(inner, outer, half):
    """A sheet that winds down between two lines, half as thick on each side."""
    across = outer - inner
    along = np.gradient((inner + outer) / 2.0, axis=0)
    out = np.cross(along, across)
    out *= half / np.linalg.norm(out, axis=1, keepdims=True)
    rings = np.stack([inner - out, outer - out, outer + out, inner + out], 1)
    n, faces = len(rings), []
    for i in range(n - 1):
        for k in range(4):
            a, b = i * 4 + k, i * 4 + (k + 1) % 4
            faces.append((a, b, b + 4, a + 4))
    faces += [(3, 2, 1, 0), tuple((n - 1) * 4 + k for k in range(4))]
    made = from_faces(rings.reshape(-1, 3), faces)
    mesh = bmesh.new()
    mesh.from_mesh(made.thing.data)
    bmesh.ops.recalc_face_normals(mesh, faces=mesh.faces)
    mesh.to_mesh(made.thing.data)
    mesh.free()
    return made


def _tank(m):
    m.part("tank", "", error=0.006, voxel=0.005)
    m.add(lathe([(0, 0.12), (0.245, 0.12), (0.255, 0.13), (0.255, 0.29), (0.205, 0.36), (0.215, 0.385), (0.215, 0.45), (0.200, 0.470), (0, 0.47)], "y", 72, at=TANK), "gun")
    m.add(lathe([(0, 1.345), (0.195, 1.345), (0.215, 1.365), (0.215, 1.445), (0.195, 1.485), (0.150, 1.515), (0.09, 1.535), (0, 1.54)], "y", 72, at=TANK), "white")
    m.add(lathe([(0.2, 1.385), (0.2205, 1.388), (0.2205, 1.418), (0.2, 1.421)], "y", 72, at=TANK), "orange")
    m.fine(lambda: [bolt((x, 0.215, z + TANK[2]), (x, 0, z), 0.013) for x, z in around(10, 0.254)], "steel")
    m.lamp(drum(0.150, TANK_LOW, TANK_HIGH, "y", 44, at=TANK), 1.5, lambda p: np.clip((p[:, 1] - TANK_LOW) / (TANK_HIGH - TANK_LOW), 0.004, 1.0), error=0.003)
    # Its cage, that divides it in five.
    m.part("cage", "", error=0.007, voxel=0.004, share=0.8)
    for k in range(1, 5):
        y = TANK_LOW + (TANK_HIGH - TANK_LOW) * k / 5.0
        m.add(lathe([(0.144, y - 0.014), (0.172, y - 0.013), (0.172, y + 0.013), (0.144, y + 0.014)], "y", 56, at=TANK), "steel")
    m.add([rod((x, 0.42, z + TANK[2]), (x, 1.38, z + TANK[2]), 0.0185, 12) for x, z in around(4, 0.178, 45.0)], "steel")
    m.add([soft_box(0.30, 0.075, 0.30, at=(0, y, 0.56 if y < 0.5 else 0.52), radius=0.014) for y in (0.36, 1.0)], "graphite")


def _hose(points, radius, count=40):
    """Ribbed, where it is baked."""
    line = curve(points, count * 4 if is_fine() else count)
    if not is_fine():
        return tube(line, radius, 14)
    return tube(line, radius + 0.10 * radius * np.sign(np.sin(np.arange(len(line)) / 6.0 * 2.0 * np.pi)), 24)


def _cables(m):
    m.part("sockets", "", error=0.007, voxel=0.004)
    socket = [(0, 0), (0.17, 0), (0.17, 0.022), (0.130, 0.045), (0.118, 0.088), (0, 0.088)]
    for x, z in ((1.3, 1.12), (-1.3, 1.12), (0, 1.62)):
        m.add(lathe(socket, "y", 48, at=(x, 0, z)), "gun")
        m.fine(lambda x=x, z=z: [bolt((x + p, 0.024, z + q), (0, 1, 0), 0.011) for p, q in around(6, 0.150)], "steel")
    m.part("hoses", "", twin=True, error=0.0065, voxel=0.004, share=0.8)
    m.add(_hose([(0.17, 0.26, 0.86), (0.36, 0.30, 1.02), (0.66, 0.065, 1.20), (0.98, 0.060, 1.24), (1.20, 0.12, 1.16), (1.30, 0.06, 1.12)], 0.047), "rubber")
    m.add(_hose([(0.62, 0.42, 0.30), (0.74, 0.62, 0.44), (0.74, 1.10, 0.42), _at((0.62, -0.05, 0.12))], 0.030), "copper")
    m.add(_hose([(0.09, 1.48, 0.76), (0.12, 1.68, 0.80), (0.16, 1.76, 0.68), _at((0.16, 0.42, 0.20))], 0.037), "rubber")
    m.part("main", "", error=0.004, voxel=0.004, share=0.8)
    m.add(_hose([(0.0, 0.24, 0.95), (0.02, 0.26, 1.10), (0.06, 0.09, 1.30), (0.02, 0.13, 1.50), (0.0, 0.06, 1.62)], 0.063), "rubber")
