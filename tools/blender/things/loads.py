"""What is heavy in the hangar, a function for each: the container that is moved, and that hangs from the beams, an engine of a
ship and the stand that holds it out of there. They are as long as z, with their middle over the origin. The container and the stand
are on y = 0, and the engine goes around it: on its stand it is 1.55 m high (Hangar.ENGINE_AXIS)."""
import numpy as np

from ..model import Model, again
from ..shapes import around, bolt, box, curve, drum, is_fine, lathe, prism, ring, rod, soft_box, strokes, tube

CONTAINER = (2.06, 2.05, 3.96)
#: Of the engine: its radius and its length. The same as in tools/assetlib/ships.py.
RADIUS, LENGTH = 0.80, 5.6


def container(only=()):
    """A frame with its castings, ribbed sides, a door at each end and its light."""
    m = Model()
    x, y, z = CONTAINER[0] / 2, CONTAINER[1], CONTAINER[2] / 2
    # Turned for the other side, and not mirrored: it has its number.
    m.part("sides", "", error=0.006, voxel=0.008, copies=(again(turn=("y", 180.0)),))
    side = soft_box(0.07, y - 0.30, z * 2 - 0.30, at=(x - 0.060, y / 2, 0), radius=0.012, steps=2)
    if is_fine():
        side = side - [_groove(x, k, y) for k in np.arange(-1.65, 1.66, 0.275) if abs(k) > 0.60]
    m.add(side, "white")
    m.add(soft_box(0.050, 1.10, 1.02, at=(x - 0.030, y / 2 + 0.02, 0), radius=0.014), "blue")
    m.fine(lambda: _turned(strokes("07", 0.52, 0.085, at=(0, y / 2 + 0.06), low=x - 0.02, up=x - 0.001)), "white")
    m.fine(lambda: soft_box(0.012, 0.055, 0.80, at=(x - 0.005, 0.62, 0), radius=0.004), "orange")
    # Hazard bars, under its light.
    m.fine(lambda: [prism([(0.17, k), (0.17, k + 0.12), (0.235, k + 0.18), (0.235, k + 0.06)], x - 0.02, x - 0.004, "x") for k in np.arange(-1.6, 1.5, 0.24)], "orange")
    m.lamp(soft_box(0.030, 0.050, 1.10, at=(x - 0.012, 1.72, 0), radius=0.008, steps=2), 1.0, 0.0, error=0.004)
    m.part("frame", "", twin=True, error=0.006, voxel=0.008)
    for high in (0.085, y - 0.085):
        m.add(soft_box(0.150, 0.150, z * 2 - 0.20, at=(x - 0.080, high, 0), radius=0.020), "graphite")
    for s in (-1, 1):
        m.add(soft_box(0.150, y - 0.10, 0.150, at=(x - 0.080, y / 2, s * (z - 0.080)), radius=0.020), "graphite")
        for high in (0.105, y - 0.105):
            cast = soft_box(0.21, 0.21, 0.23, at=(x - 0.105, high, s * (z - 0.115)), radius=0.024)
            if is_fine():
                cast = cast - [soft_box(0.06, 0.075, 0.120, at=(x, high, s * (z - 0.115)), radius=0.026), soft_box(0.10, 0.075, 0.06, at=(x - 0.105, high, s * z), radius=0.026),
                               soft_box(0.075, 0.06, 0.12, at=(x - 0.105, 0 if high < 1 else y, s * (z - 0.115)), radius=0.026)]
            m.add(cast, "orange")
        m.fine(lambda s=s: [bolt((x - 0.006, k, s * (z - 0.080)), (1, 0, 0), 0.018) for k in (0.42, 0.78, 1.27, 1.63)], "steel")
    # Both ends are the same door.
    m.part("doors", "", error=0.0045, voxel=0.005, copies=(again(turn=("y", 180.0)),))
    door = soft_box(x * 2 - 0.28, y - 0.28, 0.07, at=(0, y / 2, z - 0.065), radius=0.012, steps=2)
    if is_fine():
        door = door - box(0.016, 3, 0.05, at=(0, y / 2, z - 0.03))
    m.add(door, "white")
    m.fine(lambda: [soft_box(0.40, 0.52, 0.03, at=(s * 0.40, h, z - 0.039), radius=0.006) for s in (-1, 1) for h in (0.62, 1.42)], "white")
    for s in (-1, 1):
        for k in (0.14, 0.66):
            m.add(rod((s * k, 0.17, z - 0.026), (s * k, y - 0.17, z - 0.026), 0.016, 12), "steel")
            m.fine(lambda s=s, k=k: [soft_box(0.075, 0.06, 0.05, at=(s * k, h, z - 0.024), radius=0.010) for h in (0.30, 0.86, 1.20, 1.74)], "graphite")
        m.add(soft_box(0.30, 0.050, 0.032, at=(s * 0.28, 1.02, z - 0.017), radius=0.010), "orange")
    m.add([soft_box(x * 2 - 0.3, 0.150, 0.150, at=(0, h, z - 0.080), radius=0.020) for h in (0.085, y - 0.085)], "graphite")
    m.part("top", "", error=0.007, voxel=0.010, share=0.7)
    roof = soft_box(x * 2 - 0.26, 0.05, z * 2 - 0.26, at=(0, y - 0.050, 0), radius=0.012, steps=2)
    if is_fine():
        roof = roof - [soft_box(x * 2 - 0.5, 0.036, 0.13, at=(0, y - 0.022, k), radius=0.014) for k in np.arange(-1.65, 1.66, 0.275)]
    m.add(roof, "white")
    m.add(soft_box(x * 2 - 0.26, 0.05, z * 2 - 0.26, at=(0, 0.060, 0), radius=0.012, steps=2), "graphite")
    m.add([soft_box(x * 2 - 0.2, 0.09, 0.14, at=(0, 0.050, k), radius=0.014) for k in (-1.15, -0.4, 0.4, 1.15)], "gun")
    return m


def _groove(x, k, y):
    return soft_box(0.055, y - 0.50, 0.135, at=(x - 0.020, y / 2, k), radius=0.022, steps=3)


def _turned(solid):
    """From looking along z to looking along x, to be read from there."""
    return solid.turn("y", 90)


def _lathe(profile, around=128):
    """Along the engine: 0 is its mouth."""
    return lathe(profile, "z", around, at=(0, 0, -LENGTH / 2))


def engine(only=()):
    m = Model()
    r, l = RADIUS, LENGTH
    m.part("mouth", "", error=0.010, voxel=0.007)
    m.add(_lathe([(r * 0.84, 0.05), (r * 0.86, 0.01), (r * 0.90, 0.0), (r * 0.97, 0.07), (r, 0.26), (r, 0.40), (r * 0.80, 0.40), (r * 0.78, 0.30)]), "steel")
    m.part("shell", "", error=0.009, voxel=0.007)
    shell = _lathe([(0.60, 0.385), (r + 0.004, 0.385), (r + 0.006, l * 0.33), (r + 0.004, l * 0.68), (r * 0.94, l * 0.715), (0.60, l * 0.715)], 160)
    if is_fine():
        shell = shell - [_lathe([(r - 0.012, k - 0.006), (r + 0.1, k - 0.006), (r + 0.1, k + 0.006), (r - 0.012, k + 0.006)], 160) for k in (1.10, 3.20)] \
            - [box(0.012, 0.05, l * 0.32, at=(0, r, 0)).turn("z", a).move(0, 0, d) for a in (35, 90, 145, 215, 270, 325) for d in (-1.75, 0.55)]
    m.add(shell, "white")
    # Hardly over the shell: what is more than 9 mm over the triangles of the game is not always baked.
    m.add(_lathe([(r - 0.02, l * 0.34), (r + 0.007, l * 0.34), (r + 0.008, l * 0.341), (r + 0.008, l * 0.459), (r + 0.007, l * 0.46), (r - 0.02, l * 0.46)], 160), "orange")
    m.fine(lambda: [_lathe([(r - 0.02, l * k - 0.028), (r + 0.011, l * k - 0.028), (r + 0.011, l * k + 0.028), (r - 0.02, l * k + 0.028)], 160) for k in (0.352, 0.448)], "graphite")
    m.fine(lambda: [bolt((p, q, d), (p, q, 0), 0.022, 0.007) for p, q in around(24, r) for d in (-2.30, -1.80, 0.32)], "steel")
    # What is opened to mend it, and its number.
    for s in (-1, 1):
        m.add(soft_box(0.05, 0.42, 0.80, at=(s * (r - 0.008), 0.02, -1.36), radius=0.018), "blue")
        m.fine(lambda s=s: _turned(strokes("07", 0.24, 0.042, at=(1.36, 0.02), low=0.0, up=r + 0.020)) if s > 0
               else _turned(strokes("07", 0.24, 0.042, at=(1.36, 0.02), low=0.0, up=r + 0.020)).turn("y", 180).move(0, 0, -2.72), "white")
        m.fine(lambda s=s: [soft_box(0.04, 0.032, 0.62, at=(s * (r - 0.010), -0.13 + k * 0.066, 0.62), radius=0.010) for k in range(5)], "ink")
    m.part("nozzle", "", error=0.012, voxel=0.007)
    nozzle = _lathe([(0.50, l * 0.70), (r * 0.935, l * 0.70), (r * 0.925, l * 0.745), (r * 0.90, l * 0.75), (r * 0.86, l * 0.92), (r * 0.72, l), (r * 0.65, l), (r * 0.61, l * 0.90), (0.50, l * 0.88)], 144)
    if is_fine():
        nozzle = nozzle - [soft_box(0.030, 0.050, 0.74, at=(0, 0, 0), radius=0.012).turn("y", -1.9).move(r * 0.88, 0, 0).turn("z", k * 20.0).move(0, 0, l * 0.835 - l / 2) for k in range(18)]
    m.add(nozzle, "graphite")
    m.add(drum(0.52, l * 0.865, l * 0.885, "z", 64, at=(0, 0, -l / 2)), "copper")
    m.part("fan", "", error=0.012, voxel=0.005, share=0.8)
    m.add(_lathe([(r * 0.86, 0.02), (r * 0.80, 0.36), (r * 0.80, 0.56), (r * 0.9, 0.56), (r * 0.9, 0.02)]), "graphite")
    m.add(drum(r * 0.84, 0.44, 0.52, "z", 72, at=(0, 0, -l / 2)), "ink")
    for k in range(12):
        m.add(soft_box(0.20, r * 0.60, 0.016, at=(0, r * 0.51, 0), radius=0.005, steps=2).turn("y", 32).turn("z", k * 30.0).move(0, 0, 0.33 - l / 2), "steel")
    m.add(_lathe([(0, -0.01), (0.045, 0.0), (0.12, 0.10), (0.185, 0.27), (0.195, 0.44), (0, 0.44)], 56), "orange")
    m.part("pipes", "", twin=True, error=0.012, voxel=0.005, share=0.8)
    for a, wide in ((-52, 0.030), (-60, 0.022)):
        c, s = np.cos(np.radians(a)), np.sin(np.radians(a))
        m.add(tube(curve([(c * q, s * q, w) for q, w in ((r - 0.04, -0.45), (r + 0.045, -0.30), (r + 0.045, 0.40), (r + 0.045, 0.95), (r - 0.06, 1.12))], 40), wide, 14), "copper")
    return m


def stand(only=()):
    m = Model()
    m.part("stand", "", error=0.014, voxel=0.007, share=0.8)
    for at in (-1.70, 1.50):
        cradle = prism([(-1.05, 0.20), (1.05, 0.20), (0.80, 1.12), (0.70, 1.20), (0.50, 0.98), (0.27, 0.80), (0.0, 0.735), (-0.27, 0.80), (-0.50, 0.98), (-0.70, 1.20), (-0.80, 1.12)], at - 0.15, at + 0.15, "z", 0.04)
        m.add(cradle - prism([(-0.62, 0.36), (0.62, 0.36), (0.50, 0.68), (0.0, 0.58), (-0.50, 0.68)], at - 1, at + 1, "z", 0.05), "graphite")
        m.fine(lambda at=at: [bolt((p, q, at + s * 0.15), (0, 0, s), 0.026) for p, q in ((-0.86, 0.32), (0.86, 0.32), (-0.72, 0.98), (0.72, 0.98)) for s in (-1, 1)], "steel")
        for s in (-1, 1):
            m.add(drum(0.21, -0.085, 0.085, "x", 48, at=(s * 0.95, 0.21, at), edge=0.030), "rubber")
            m.add(drum(0.115, -0.095, 0.095, "x", 36, at=(s * 0.95, 0.21, at), edge=0.012), "orange")
    m.add([soft_box(0.16, 0.16, 3.70, at=(s * 0.60, 0.35, -0.10), radius=0.022) for s in (-1, 1)], "orange")
    m.add([soft_box(1.10, 0.09, 0.12, at=(0, 0.35, k), radius=0.016) for k in (-0.8, 0.0, 0.8)], "gun")
    return m


def speaker(only=()):
    """A loudspeaker of the wall, that travels in a seat. It looks at -z: its back is at z = 0, and it stands on y = 0."""
    m = Model()
    m.part("case", "", error=0.0025, voxel=0.003, share=2.6)
    case = soft_box(0.52, 0.56, 0.31, at=(0, 0.28, -0.155), radius=0.045)
    if is_fine():
        case = case - box(1, 1, 0.006, at=(0, 0.28, -0.235))
    m.add(case, "white")
    m.add(soft_box(0.43, 0.47, 0.07, at=(0, 0.28, -0.295), radius=0.022), "graphite")
    m.add(soft_box(0.40, 0.05, 0.19, at=(0, 0.570, -0.155), radius=0.018), "orange")
    for y, r in ((0.21, 0.135), (0.43, 0.055)):
        cone = [(r * 1.14, 0.05), (r * 1.14, 0.004), (r * 1.10, 0.0), (r * 0.99, 0.0), (r * 0.95, 0.006), (r * 0.88, 0.0), (r * 0.80, 0.010), (r * 0.34, 0.040), (r * 0.30, 0.034), (0, 0.022), (0, 0.05)]
        m.add(lathe(cone, "z", 56, at=(0, y, -0.345)), "steel" if r > 0.1 else "gun")
    m.fine(lambda: [_ring_of(0.21, 0.135 * k) for k in (0.55, 0.68)], "ink")
    m.fine(lambda: [bolt((p, q, -0.330), (0, 0, -1), 0.010) for p in (-0.19, 0.19) for q in (0.07, 0.49)], "steel")
    m.fine(lambda: [soft_box(0.05, 0.010, 0.02, at=(-0.145, 0.405 + k * 0.022, -0.330), radius=0.003) for k in range(4)], "ink")
    m.lamp(soft_box(0.075, 0.022, 0.02, at=(0.140, 0.430, -0.332), radius=0.004, steps=2), 1.0, 0.0, error=0.002)
    # What is left of its cable.
    m.part("cable", "", error=0.004, voxel=0.003, share=1.5)
    m.add(tube(curve([(0.0, 0.3, -0.02), (0.02, 0.29, 0.05), (0.06, 0.20, 0.11), (0.11, 0.08, 0.11), (0.13, 0.02, 0.06)], 24), 0.018, 8), "rubber")
    return m


def _ring_of(y, radius):
    return ring(radius, 0.004, "z", at=(0, y, -0.327), around=48, sides=8)


def door(only=()):
    """The threshold of the door of the endless mode: a ring that is set on the floor, around its light. One walks over it."""
    m = Model()
    m.part("ring", "", error=0.012, voxel=0.007, copies=tuple(again(turn=("y", 90.0 * k)) for k in (1, 2, 3)))
    quarter = prism([(0, 0), (4, 0), (4, 4), (0, 4)], -1, 1, "y")
    m.add(lathe([(1.84, -0.01), (1.84, 0.022), (1.86, 0.030), (2.06, 0.030), (2.16, 0.0), (2.16, -0.01)], "y", 128) & quarter, "graphite")
    for turn in (15, 45, 75):
        m.add(soft_box(0.36, 0.050, 0.50, at=(2.01, 0.013, 0), radius=0.014).turn("y", -turn), "white")
        m.fine(lambda turn=turn: [prism([(-0.035, 1.90), (0.035, 1.90), (0.0, 1.96), (-0.07, 1.96)], 0.030, 0.0395, "y").turn("y", 90 - turn + k * 3.4) for k in (-2, -1, 0, 1, 2)], "orange")
        m.fine(lambda turn=turn: [bolt((2.12, 0.037, z), (0, 1, 0), 0.014).turn("y", -turn) for z in (-0.18, 0.18)], "steel")
    m.lamp(lathe([(1.985, 0.0), (1.985, 0.034), (2.015, 0.034), (2.015, 0.0)], "y", 72) & quarter, 1.0, 0.0, error=0.004)
    return m
