"""The glove of the vortex, along the forearm that wears it: +y goes to the hand, 0 is the elbow.

A coil of copper with rings of light, in a frame of dark metal, and five petals around it. They are hinged at the wrist, and are
modelled closed, over the sleeve. gauntlet.gdshader opens them, and lights the line of each one from its hinge to its tip, one
petal after another, as it fills up."""
import math

import numpy as np

from ..model import Model, again
from ..shapes import around, bolt, box, counterclockwise, from_faces, is_fine, lathe, offset, prism, ring, rod, rounded, tube

PETALS = 5
#: Where the hinges are: how far from the arm, and along it. gauntlet.gdshader has them too.
HINGE = (0.1975, 0.424)
#: The ends of a petal along the arm.
BASE, TIP = 0.4155, -0.0212
#: The orders of its lights: that of a petal is its number, and the part of the way to its tip. The others:
ALWAYS, COILS = -1.0, 10.0
LINE, PANEL = 1.0, 0.16
STEP = 360.0 / PETALS


def build(only=()):
    m = Model()
    _sleeve(m)
    _wrist(m)
    _petal(m)
    return m


def _sleeve(m):
    m.part("sleeve", "", share=0.9, error=0.0022)
    # The ends of the frame, and the bars that join them.
    low = lathe([(0.0975, -0.048), (0.142, -0.048), (0.162, -0.036), (0.166, -0.024), (0.166, 0.064), (0.158, 0.078), (0.0975, 0.078)], "y", 160)
    high = lathe([(0.0975, 0.346), (0.158, 0.346), (0.168, 0.360), (0.168, 0.424), (0.158, 0.440), (0.0975, 0.440)], "y", 160)
    if is_fine():
        low = low - [box(0.05, 0.036, 0.018, at=(0.176, 0.020, 0), corner=0.006).turn("y", a) for a in np.arange(20) * 18.0]
        high = high - [box(0.05, 0.026, 0.018, at=(0.178, 0.392, 0), corner=0.006).turn("y", a) for a in np.arange(20) * 18.0]
    m.add([low, high], "graphite")
    m.add(lathe([(0.12, 0.050), (0.1695, 0.050), (0.1695, 0.062), (0.12, 0.062)], "y", 160), "blue")
    m.add(lathe([(0.0975, -0.078), (0.138, -0.078), (0.150, -0.070), (0.150, -0.050), (0.0975, -0.046)], "y", 160), "steel")
    m.fine(lambda: [bolt((x, -0.0775, z), (0, -1, 0), 0.0062) for x, z in around(10, 0.124)], "gun")
    # The coil: what is wound shines as copper does, between the rings of light, that are seen as the petals open.
    m.add(lathe([(0.0975, 0.06), (0.132, 0.06), (0.132, 0.36), (0.0975, 0.36)], "y", 128), "rubber")
    for y in (0.0955, 0.1650, 0.2570, 0.3280):
        rows = 5 if 0.1 < y < 0.3 else 3
        if is_fine():
            m.add([ring(0.1465, 0.0050, at=(0, y + (k - (rows - 1) / 2) * 0.0098, 0), around=128, sides=12) for k in range(rows)], "copper")
        else:
            half = rows * 0.0049
            m.add(lathe([(0.13, y - half), (0.1495, y - half), (0.1515, y - half + 0.003), (0.1515, y + half - 0.003), (0.1495, y + half), (0.13, y + half)], "y", 128), "copper")
    for k, y in enumerate((0.1265, 0.2110, 0.3010)):
        m.lamp(ring(0.1500, 0.0155, at=(0, y, 0), around=88, sides=12), LINE * 1.2, COILS + 0.1 + k * 0.3)
    for i in range(PETALS):
        # Between two petals, where they are always in sight.
        a = STEP * (i + 0.5)
        m.add(box(0.022, 0.300, 0.026, at=(0.1615, 0.211, 0)).turn("y", a), "gun")
        m.add(rod((0.1735, 0.075, 0), (0.1735, 0.35, 0), 0.0058).turn("y", a), "steel")


def _wrist(m):
    """A collar with the hinges, and the ring around it that is seen from anywhere."""
    m.part("wrist", "", share=0.9)
    collar = lathe([(0.100, 0.432), (0.176, 0.432), (0.196, 0.450), (0.196, 0.470), (0.184, 0.504), (0.166, 0.514), (0.100, 0.514)], "y", 160)
    m.add(collar - lathe([(0.134, 0.503), (0.161, 0.503), (0.161, 0.53), (0.134, 0.53)], "y", 128), "gun")
    m.lamp(ring(0.1475, 0.0145, at=(0, 0.5115, 0), around=88, sides=12), LINE, ALWAYS)
    m.add(lathe([(0.100, 0.505), (0.128, 0.505), (0.128, 0.520), (0.120, 0.526), (0.100, 0.526)], "y", 128), "steel")
    m.add(lathe([(0.17, 0.452), (0.1995, 0.452), (0.1995, 0.466), (0.17, 0.466)], "y", 160), "blue")
    m.part("rim", "", share=1.0, error=0.0014)
    rim = lathe([(0.2775, 0.434), (0.300, 0.429), (0.327, 0.436), (0.336, 0.448), (0.336, 0.466), (0.326, 0.482), (0.304, 0.4895), (0.284, 0.483), (0.2775, 0.474)], "y", 200)
    if is_fine():
        rim = rim - [box(0.030, 0.026, 0.0045, at=(0.340, 0.470, 0)).turn("y", a) for a in np.arange(40) * 9.0 + 4.5]
    m.add(rim - [lathe([(0.2895, 0.484), (0.3095, 0.484), (0.3095, 0.50), (0.2895, 0.50)], "y", 200), lathe([(0.3305, 0.4435), (0.35, 0.4435), (0.35, 0.4605), (0.3305, 0.4605)], "y", 200),
                 lathe([(0.290, 0.42), (0.314, 0.42), (0.314, 0.436), (0.290, 0.436)], "y", 200)], "graphite")
    # The one that the player sees: from behind, the others are on the far side.
    m.lamp(lathe([(0.292, 0.4275), (0.295, 0.4250), (0.309, 0.4250), (0.312, 0.4275), (0.312, 0.440), (0.292, 0.440)], "y", 112), LINE, ALWAYS)
    m.lamp(lathe([(0.2915, 0.478), (0.3075, 0.478), (0.3075, 0.4905), (0.3045, 0.4930), (0.2945, 0.4930), (0.2915, 0.4905)], "y", 112), LINE, ALWAYS)
    m.lamp(lathe([(0.325, 0.4455), (0.3375, 0.4455), (0.3395, 0.448), (0.3395, 0.456), (0.3375, 0.4585), (0.325, 0.4585)], "y", 112), LINE, ALWAYS)
    m.add(lathe([(0.268, 0.446), (0.281, 0.446), (0.281, 0.468), (0.268, 0.468)], "y", 200), "steel")
    m.part("spoke", "", share=0.8)
    copies = []
    for i in range(PETALS):
        beam = prism([(0.186, 0.446), (0.276, 0.452), (0.276, 0.474), (0.186, 0.492)], -0.0165, 0.0165, "z", 0.003)
        beam = beam - prism([(0.210, 0.4555), (0.262, 0.4575), (0.262, 0.4675), (0.210, 0.4765)], -0.1, 0.1, "z", 0.003)
        copies.append(beam.turn("y", STEP * i))
    m.add(copies, "steel")
    m.add([box(0.040, 0.034, 0.050, at=(0.1955, 0.4285, 0), corner=0.008).turn("y", STEP * i) for i in range(PETALS)], "graphite")


def _petal(m):
    # A leaf of a barrel: pointed towards the elbow.
    middle, half = 0.5 * (BASE + TIP), 0.5 * (BASE - TIP)
    leaf = [(0.042, BASE), (0.108, BASE - 0.053), (0.1225, BASE - 0.159), (0.105, BASE - 0.286), (0.036, TIP), (-0.036, TIP), (-0.105, BASE - 0.286),
            (-0.1225, BASE - 0.159), (-0.108, BASE - 0.053), (-0.042, BASE)]

    def cut(low, high, outer, inner=None, corner=0.012):
        """What there is between two outlines, that far inside the leaf, bent around the arm. low, high: how far from it."""
        def piece(by):
            line = rounded(offset(counterclockwise(leaf), -by), corner)
            # With points inside, or it would be flat between its borders.
            return _bent_plate(line, low, high, middle, half)
        whole = piece(outer)
        return whole if inner is None else whole - _bent_plate(rounded(offset(counterclockwise(leaf), -inner), corner), low - 0.05, high + 0.05, middle, half)

    def along(p):
        return 0.98 * np.clip((BASE - p[:, 1]) / (BASE - TIP), 0.0, 1.0)
    others = tuple(again(turn=("y", STEP * i), limb=i, order=float(i)) for i in range(1, PETALS))
    m.part("petal", "", limb=1, share=1.25, voxel=0.0024, copies=others)
    frame = cut(0.2075, 0.2325, 0.0, 0.0245)
    if is_fine():
        frame = frame - [box(0.05, 0.0045, 0.4, at=(0.249, y, 0)) for y in (0.075, 0.130, 0.330)]
    m.add(frame, "graphite")
    m.add(cut(0.2055, 0.2125, 0.010, 0.05), "gun")
    m.lamp(cut(0.2045, 0.2360, 0.0255, 0.0385, 0.010), LINE, along)
    m.add([box(0.022, 0.050, 0.052, at=(0.222, 0.396, 0), corner=0.006), box(0.014, 0.034, 0.020, at=(0.2345, 0.384, 0), corner=0.004)], "gun")
    m.add(tube([(0.2065, 0.4175, -0.034), (0.2065, 0.4175, 0.034)], 0.0125), "steel")
    m.fine(lambda: [bolt((0.2325, 0.402, z), (1, 0, 0), 0.0060) for z in (-0.017, 0.017)], "steel")
    # Its enamel, that lights up a little with it.
    m.part("enamel", "", limb=1, share=1.2, copies=others, glow=PANEL, order=along, voxel=0.0024)
    plate = cut(0.2085, 0.2300, 0.0395)
    if is_fine():
        plate = plate - [box(0.05, 0.19, 0.0040, at=(0.2675, 0.200, z)) for z in (-0.0335, 0.0335)]
    m.add(plate, "violet")
    rib = [(0.092, -0.008), (0.070, 0.0), (0.092, 0.008), (0.318, 0.0145), (0.332, 0.0), (0.318, -0.0145)]
    m.add(_bent_plate(rounded(counterclockwise([(z, y) for y, z in rib]), 0.003), 0.2200, 0.2362, middle, half), "steel")
    m.fine(lambda: [bolt((0.2530, y, 0), (1, 0, 0), 0.0058) for y in (0.29, 0.125)], "gun")


def _bent_plate(line, low, high, middle, half):
    """A polygon, whose points are (across, along the arm), as a plate that goes around the arm and is thickest in the middle."""
    line = np.asarray(line, float)
    fine = 0.006 if is_fine() else 0.012
    # A plate cut in bands across, so that it can bend.
    flat = prism(line[:, ::-1], -1.0, 1.0, "x")
    lowest, highest = line.min(0), line.max(0)
    zs = np.arange(lowest[0] - fine, highest[0] + fine * 2, fine)
    ys = np.arange(lowest[1] - fine, highest[1] + fine * 2, fine)
    count_z, count_y = len(zs), len(ys)
    points, faces = [], []
    for level in (low, high):
        for z in zs:
            for y in ys:
                r = level + 0.0225 * (1.0 - ((y - middle) / half) ** 2)
                # The width of the leaf is measured flat, as it was drawn.
                points.append((math.sqrt(max(r * r - z * z, 0.0)), y, z))
    top = count_z * count_y

    def at(level, i, j):
        return level * top + i * count_y + j
    for i in range(count_z - 1):
        for j in range(count_y - 1):
            faces.append((at(1, i, j), at(1, i, j + 1), at(1, i + 1, j + 1), at(1, i + 1, j)))
            faces.append((at(0, i, j), at(0, i + 1, j), at(0, i + 1, j + 1), at(0, i, j + 1)))
    for i in range(count_z - 1):
        faces.append((at(0, i, 0), at(1, i, 0), at(1, i + 1, 0), at(0, i + 1, 0)))
        faces.append((at(0, i, count_y - 1), at(0, i + 1, count_y - 1), at(1, i + 1, count_y - 1), at(1, i, count_y - 1)))
    for j in range(count_y - 1):
        faces.append((at(0, 0, j), at(0, 0, j + 1), at(1, 0, j + 1), at(1, 0, j)))
        faces.append((at(0, count_z - 1, j), at(1, count_z - 1, j), at(1, count_z - 1, j + 1), at(0, count_z - 1, j + 1)))
    return from_faces(points, faces) & flat
