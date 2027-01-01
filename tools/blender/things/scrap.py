"""The scrap that the vortex lifts, a function for each piece: see Debris. Each one stands on y = 0 with its middle over the origin,
and fills the box of its body, that is what is thrown and hit: SIZES. Nothing may stick out of it.

What has the coats "paint" or "plastic" takes its color from the game. What has a limb is not on all of them: a lid, a door, a
cap. Under it there has to be something to see, and the piece has to be as large without it."""
import numpy as np

from ..model import Model
from ..shapes import around, ball, bolt, box, curve, drum, is_fine, lathe, prism, ring, rod, soft_box, strokes, together, tube

#: The same as in Debris.VARIANTS.
SIZES = {
    "toolbox": (0.976, 0.548, 0.506), "instrument": (0.934, 0.619, 0.452), "tote": (0.524, 0.622, 0.939),
    "drum_white": (0.568, 0.888, 0.568), "drum_blue": (0.537, 0.968, 0.537), "drum_steel": (0.566, 0.826, 0.566), "gas_bottle": (0.502, 0.796, 0.502),
    "duct": (0.822, 0.556, 1.493), "switchgear": (0.833, 0.549, 1.4), "motor": (0.649, 0.557, 0.967),
    "cabinet": (0.978, 0.812, 2.106), "pipework": (0.928, 0.392, 2.22), "robot_plate": (0.471, 0.327, 0.826), "piston": (0.253, 0.252, 1.048),
}
#: Some do not have what has it.
LOOSE = 1
#: How bright its few lights are.
GLOW = 1.0


#: Each kind has its own colors in the shader: which one it is goes in all its points, as the order of a light would.
CRATE, BARREL, CARGO, CAR, SCRAP = range(5)


def _of(kind):
    def with_kind(make):
        def made(only=()):
            m = make(only)
            for part in m.parts.values():
                part.order = float(kind)
            return m
        return made
    return with_kind


def _model(name, error=0.0035, **more):
    m = Model()
    m.part("body", "", error=error, voxel=0.005, **more)
    return m, [s / 2.0 for s in SIZES[name]], SIZES[name][1]


def _loose(m, error=0.0035, **more):
    m.part("loose", "", limb=LOOSE, error=error, voxel=0.005, **more)


def _corners(x, z):
    return [(sx * x, sz * z) for sx in (-1, 1) for sz in (-1, 1)]


def _line(a, b, wide, low, high):
    """A bar on the plane of x and y, a bit longer than from one point to the other."""
    a, b = np.array(a), np.array(b)
    way = (b - a) / np.linalg.norm(b - a) * wide / 2.0
    side = np.array([-way[1], way[0]])
    return prism([a - way * 0.8 - side, b + way * 0.8 - side, b + way * 0.8 + side, a - way * 0.8 + side], low, high)


@_of(CRATE)
def toolbox(only=()):
    """A flight case, with metal corners."""
    m, (x, _, z), _ = _model("toolbox")
    m.add(soft_box(x * 2 - 0.07, 0.42, z * 2 - 0.05, at=(0, 0.235, 0), radius=0.012), "iron")
    for low, high in ((0.014, 0.296), (0.316, 0.462)):
        shell = soft_box(x * 2 - 0.022, high - low, z * 2 - 0.022, at=(0, (low + high) / 2, 0), radius=0.022)
        if is_fine():
            # Grooves around it, that make it stiff.
            shell = shell - [soft_box(0.030, high - low - 0.07, 0.03, at=(k * 0.112, (low + high) / 2, s * (z - 0.002)), radius=0.012) for k in (-3, -1, 0, 1, 3) for s in (-1, 1)]
        m.add(shell, "paint")
    for sx, sz in _corners(x - 0.046, z - 0.046):
        for y in (0.046, 0.430):
            m.add(soft_box(0.092, 0.092, 0.092, at=(sx, y, sz), radius=0.018, steps=5), "zinc")
            m.fine(lambda sx=sx, sz=sz, y=y: [bolt((sx, y, np.sign(sz) * z), (0, 0, np.sign(sz)), 0.011), bolt((np.sign(sx) * x, y, sz), (np.sign(sx), 0, 0), 0.011)], "iron")
    for s in (-1, 1):
        m.add(soft_box(0.090, 0.150, 0.030, at=(s * 0.225, 0.300, z - 0.015), radius=0.008), "zinc")
        m.fine(lambda s=s: soft_box(0.05, 0.06, 0.012, at=(s * 0.225, 0.318, z), radius=0.005), "iron")
        m.add(soft_box(0.055, 0.052, 0.080, at=(s * 0.175, 0.480, 0), radius=0.010), "zinc")
    m.add(tube(curve([(-0.175, 0.485, 0), (-0.150, 0.522, 0), (0, 0.526, 0), (0.150, 0.522, 0), (0.175, 0.485, 0)], 24), 0.0215, 16), "rubber")
    m.fine(lambda: soft_box(0.22, 0.09, 0.010, at=(0, 0.17, z - 0.011), radius=0.004), "sign")
    m.fine(lambda: strokes("7-0", 0.052, 0.011, at=(0, 0.17), low=z - 0.02, up=z - 0.004), "ink")
    return m


@_of(CRATE)
def instrument(only=()):
    """Something that measured something: a screen, its dials, and two handles to pull it out of its rack."""
    m, (x, _, z), y = _model("instrument")
    m.add(soft_box(x * 2 - 0.070, 0.560, z * 2 - 0.080, at=(0, 0.310, -0.034), radius=0.020), "paint")
    front = soft_box(x * 2 - 0.004, 0.590, 0.060, at=(0, 0.322, z - 0.075), radius=0.014)
    m.add(front, "paint")
    m.add(soft_box(0.80, 0.470, 0.020, at=(0, 0.322, z - 0.042), radius=0.008), "iron")
    m.add(soft_box(0.440, 0.300, 0.020, at=(-0.150, 0.380, z - 0.030), radius=0.012), "glass")
    wave = [(-0.345, 0.365), (-0.275, 0.365), (-0.235, 0.455), (-0.190, 0.275), (-0.140, 0.490), (-0.095, 0.365), (0.045, 0.365)]
    m.lamp(together([_line(a, b, 0.021, z - 0.028, z - 0.0165) for a, b in zip(wave, wave[1:])]), GLOW, 0.0, error=0.004)
    for k in range(2):
        m.add(drum(0.052, z - 0.036, z - 0.006, "z", 40, at=(0.225, 0.465 - k * 0.145, 0), edge=0.008), "zinc")
        m.fine(lambda k=k: box(0.010, 0.05, 0.02, at=(0.225, 0.480 - k * 0.145, z - 0.012)), "ink")
        m.add(soft_box(0.060, 0.045, 0.022, at=(0.330, 0.465 - k * 0.145, z - 0.030), radius=0.008), "sign")
    m.fine(lambda: [drum(0.014, z - 0.04, z - 0.012, "z", 20, at=(-0.33 + k * 0.062, 0.165, 0), edge=0.004) for k in range(10)], "zinc")
    for s in (-1, 1):
        m.add(tube(curve([(s * 0.437, 0.150, z - 0.060), (s * 0.437, 0.170, z - 0.020), (s * 0.437, 0.322, z - 0.0165), (s * 0.437, 0.474, z - 0.020), (s * 0.437, 0.494, z - 0.060)], 24), 0.0165, 14), "zinc")
        m.fine(lambda s=s: [soft_box(0.05, 0.020, 0.24, at=(s * (x - 0.036), 0.18 + k * 0.052, -0.04), radius=0.006) for k in range(6)], "ink")
        for sz in (-0.17, 0.08):
            m.add(soft_box(0.11, 0.05, 0.075, at=(s * 0.33, 0.025, sz), radius=0.014), "rubber")
    m.fine(lambda: [soft_box(0.50, 0.03, 0.014, at=(0, 0.59, -0.18 + k * 0.040), radius=0.005) for k in range(6)], "ink")
    m.add(soft_box(0.30, 0.016, 0.10, at=(0.20, 0.603, 0.02), radius=0.006), "zinc")
    m.add(soft_box(0.36, 0.20, 0.022, at=(-0.18, 0.32, 0.011 - z), radius=0.008), "iron")
    # Any of its sides can be the one that is seen: this one is alive too.
    m.lamp(together([soft_box(0.20, 0.034, 0.016, at=(0.24, 0.46 - k * 0.075, 0.021 - z), radius=0.006) for k in range(2)]), GLOW, 0.0, error=0.004)
    return m


@_of(CRATE)
def tote(only=()):
    """A box to carry things, with its lid or with what it had inside."""
    m, (x, _, z), y = _model("tote")
    outside = prism([(-x + 0.040, 0.0), (x - 0.040, 0.0), (x - 0.018, y - 0.06), (-x + 0.018, y - 0.06)], -z + 0.032, z - 0.032, "z", 0.02)
    ends = prism([(0.0, -z + 0.045), (y, -z + 0.018), (y, z - 0.018), (0.0, z - 0.045)], -1, 1, "x")
    inside = soft_box(x * 2 - 0.100, y, z * 2 - 0.120, at=(0, y / 2 + 0.130, 0), radius=0.03)
    m.add((outside & ends) - inside, "plastic")
    rim = soft_box(x * 2, 0.070, z * 2, at=(0, y - 0.035, 0), radius=0.020) - soft_box(x * 2 - 0.090, 0.2, z * 2 - 0.090, at=(0, y - 0.035, 0), radius=0.022)
    m.add(rim, "plastic")
    for s in (-1, 1):
        # Ribs, and the handles.
        for k in (-1, 0, 1):
            m.add(soft_box(0.030, 0.44, 0.045, at=(s * (x - 0.022), 0.330, k * 0.27), radius=0.010), "plastic")
        m.add(soft_box(0.26, 0.120, 0.034, at=(0, 0.455, s * (z - 0.022)), radius=0.016) - soft_box(0.17, 0.048, 0.2, at=(0, 0.462, s * z), radius=0.018), "iron")
        m.fine(lambda s=s: soft_box(0.012, 0.13, 0.17, at=(s * (x - 0.030), 0.33, 0.135), radius=0.004), "sign")
    # Cells, and a coil.
    m.part("inside", "", error=0.005, voxel=0.005, share=0.7)
    for k in range(3):
        m.add(drum(0.090, 0.135, 0.420 + k % 2 * 0.045, "y", 40, at=(-0.09 + k % 2 * 0.17, 0, -0.29 + k * 0.17), edge=0.012), "zinc" if k != 1 else "brass")
        m.add(drum(0.045, 0.40, 0.452 + k % 2 * 0.045, "y", 28, at=(-0.09 + k % 2 * 0.17, 0, -0.29 + k * 0.17), edge=0.008), "iron")
    m.add(soft_box(0.30, 0.26, 0.21, at=(0.02, 0.28, 0.27), radius=0.02), "iron")
    m.add(ring(0.075, 0.022, "y", at=(0.02, 0.425, 0.27), around=48, sides=10), "copper")
    _loose(m)
    lid = soft_box(x * 2 - 0.096, 0.046, z * 2 - 0.096, at=(0, y - 0.028, 0), radius=0.014)
    m.add(lid - soft_box(x * 2 - 0.20, 0.02, z * 2 - 0.25, at=(0, y - 0.003, 0), radius=0.008), "iron")
    for s in (-1, 1):
        m.add(soft_box(0.10, 0.024, 0.045, at=(0, y - 0.013, s * (z - 0.085)), radius=0.007), "zinc")
    return m


def _hoop(radius, y, thick=0.013, high=0.022):
    return lathe([(radius - 0.02, y - high), (radius - thick, y - high), (radius, y - high * 0.35), (radius, y + high * 0.35), (radius - thick, y + high), (radius - 0.02, y + high)], "y", 96)


@_of(BARREL)
def drum_white(only=()):
    """A plastic drum with a black lid that a ring of steel closes."""
    m, (r, _, _), y = _model("drum_white", error=0.0055)
    m.add(lathe([(0, 0), (r - 0.050, 0), (r - 0.022, 0.030), (r - 0.012, 0.10), (r - 0.012, 0.70), (r - 0.034, 0.755), (r - 0.034, 0.80), (0, 0.80)], "y", 96), "plastic")
    m.add([_hoop(r, 0.240), _hoop(r, 0.560)], "plastic")
    m.add(lathe([(0, 0.785), (r - 0.024, 0.785), (r - 0.018, 0.80), (r - 0.018, 0.842), (r - 0.034, 0.862), (r - 0.075, 0.862), (r - 0.090, 0.842), (0, 0.842)], "y", 96), "rubber")
    m.add(lathe([(r - 0.05, 0.792), (r - 0.012, 0.792), (r - 0.004, 0.802), (r - 0.004, 0.822), (r - 0.012, 0.832), (r - 0.05, 0.832)], "y", 96), "zinc")
    m.add(soft_box(0.085, 0.040, 0.032, at=(0, 0.812, r - 0.016), radius=0.008), "zinc")
    m.add(soft_box(0.23, 0.024, 0.058, at=(0, 0.860, 0), radius=0.010), "rubber")
    m.add(soft_box(0.058, 0.026, 0.23, at=(0, 0.858, 0), radius=0.010), "rubber")
    _loose(m)
    m.add(drum(0.052, 0.835, 0.886, "y", 32, at=(0.125, 0, 0.125), edge=0.010), "sign")
    m.add(drum(0.040, 0.835, 0.880, "y", 32, at=(-0.120, 0, -0.130), edge=0.010), "zinc")
    m.part("label", "", error=0.004, voxel=0.004)
    label = lathe([(r - 0.02, 0.315), (r - 0.009, 0.315), (r - 0.009, 0.485), (r - 0.02, 0.485)], "y", 96) & prism([(-0.15, 0.2), (0.15, 0.2), (0.15, 0.6), (-0.15, 0.6)], 0.0, 1.0)
    m.add(label, "sign")
    m.fine(lambda: prism([(-0.062, 0.348), (0.062, 0.348), (0.0, 0.456)], 0.1, r - 0.001, "z") & lathe([(0, 0), (r - 0.0065, 0), (r - 0.0065, 1), (0, 1)], "y", 96), "ink")
    return m


@_of(BARREL)
def drum_blue(only=()):
    """The drum of all oils: two hoops to roll it, steel rims and a sunken top."""
    m, (r, _, _), y = _model("drum_blue", error=0.0055)
    wall = r - 0.014
    m.add(lathe([(0, 0.020), (wall, 0.020), (wall, y - 0.025), (wall - 0.012, y - 0.025), (wall - 0.012, y - 0.052), (0, y - 0.052)], "y", 96), "paint")
    m.add([_hoop(r, 0.330, 0.014, 0.026), _hoop(r, 0.638, 0.014, 0.026)], "paint")
    for low, high in ((0.0, 0.038), (y - 0.038, y)):
        m.add(lathe([(r - 0.036, low + 0.004), (r - 0.012, low), (r - 0.003, low + 0.008), (r - 0.003, high - 0.008), (r - 0.012, high), (r - 0.036, high - 0.004)], "y", 96), "zinc")
    # A wide band, that is seen from far away.
    m.add(lathe([(wall - 0.01, 0.420), (wall + 0.0035, 0.420), (wall + 0.0035, 0.545), (wall - 0.01, 0.545)], "y", 96), "shell")
    m.fine(lambda: (strokes("VE-7", 0.062, 0.014, at=(0, 0.482), low=0.0, up=1.0) & lathe([(0, 0), (wall + 0.0055, 0), (wall + 0.0055, 1), (0, 1)], "y", 96)), "ink")
    m.fine(lambda: [lathe([(wall - 0.01, 0.10 + k * 0.045), (wall + 0.003, 0.108 + k * 0.045), (wall - 0.01, 0.116 + k * 0.045)], "y", 96) for k in range(4)], "paint")
    m.add(drum(0.050, y - 0.060, y - 0.026, "y", 32, at=(0.0, 0, 0.150), edge=0.008), "zinc")
    m.fine(lambda: box(0.05, 0.02, 0.014, at=(0, y - 0.026, 0.150)), "iron")
    _loose(m)
    # What it was emptied with.
    m.add(drum(0.036, y - 0.060, y - 0.008, "y", 28, at=(-0.07, 0, -0.130), edge=0.006), "sign")
    m.add(soft_box(0.17, 0.028, 0.045, at=(0.01, y - 0.018, -0.130), radius=0.008), "iron")
    return m


@_of(BARREL)
def drum_steel(only=()):
    """A keg under pressure, that one takes by its collar."""
    m, (r, _, _), y = _model("drum_steel", error=0.007)
    m.add(lathe([(0, 0.085), (0.13, 0.075), (0.21, 0.095), (r - 0.022, 0.150), (r - 0.008, 0.205), (r - 0.008, 0.62), (r - 0.022, 0.675), (0.21, 0.730), (0.13, 0.750), (0, 0.750)], "y", 96), "paint")
    m.add([_hoop(r, 0.215, 0.010, 0.030), _hoop(r, 0.610, 0.010, 0.030)], "zinc")
    m.add(lathe([(r - 0.03, 0.300), (r - 0.0045, 0.300), (r - 0.0045, 0.525), (r - 0.03, 0.525)], "y", 96), "paint")
    collar = lathe([(r - 0.062, 0.660), (r - 0.034, 0.660), (r - 0.026, y - 0.022), (r - 0.038, y), (r - 0.058, y), (r - 0.060, y - 0.022)], "y", 96)
    foot = lathe([(r - 0.060, 0.022), (r - 0.058, 0.0), (r - 0.038, 0.0), (r - 0.026, 0.022), (r - 0.034, 0.160), (r - 0.062, 0.160)], "y", 96)
    m.add(collar - [soft_box(0.17, 0.046, 0.8, at=(0, y - 0.060, 0), radius=0.020).turn("y", a) for a in (0, 90)], "iron")
    m.add(foot, "iron")
    m.add(lathe([(0, 0.74), (0.060, 0.74), (0.060, 0.768), (0.044, 0.780), (0.044, 0.806), (0, 0.806)], "y", 40), "brass")
    m.fine(lambda: strokes("70", 0.13, 0.026, at=(0, 0.412), low=0.0) & lathe([(0, 0), (r - 0.002, 0), (r - 0.002, 1), (0, 1)], "y", 96), "shell")
    _loose(m)
    m.add(drum(0.075, 0.776, 0.818, "y", 40, edge=0.012), "sign")
    return m


@_of(BARREL)
def gas_bottle(only=()):
    """Round, with a ring to stand on and another one that keeps its tap."""
    m, (r, _, _), y = _model("gas_bottle", error=0.006)
    t = np.linspace(0.0, np.pi / 2, 10)
    dome = [((r - 0.002) * np.cos(a), 0.40 + 0.185 * np.sin(a)) for a in t]
    base = [((r - 0.002) * np.cos(a), 0.225 - 0.175 * np.sin(a)) for a in t[::-1]]
    m.add(lathe(base + dome, "y", 96), "paint")
    m.add(lathe([(r - 0.03, 0.290), (r, 0.295), (r, 0.330), (r - 0.03, 0.335)], "y", 96), "zinc")
    m.add(lathe([(0.150, 0.004), (0.156, 0), (0.186, 0), (0.192, 0.006), (0.192, 0.135), (0.150, 0.135)], "y", 72), "iron")
    guard = lathe([(0.150, 0.52), (0.168, 0.52), (0.168, y - 0.018), (0.176, y - 0.010), (0.170, y), (0.146, y), (0.142, y - 0.012), (0.150, y - 0.022)], "y", 72)
    m.add(guard - [soft_box(0.17, 0.075, 0.5, at=(0, 0.678, 0.25), radius=0.022).turn("y", a) for a in (0, 120, 240)], "iron")
    m.add(drum(0.038, 0.55, 0.66, "y", 32, edge=0.006), "brass")
    m.add(drum(0.022, 0.0, 0.105, "z", 24, at=(0, 0.640, 0), edge=0.004), "brass")
    m.fine(lambda: strokes("G7", 0.10, 0.021, at=(0, 0.425), low=0.0) & lathe([(0, 0), (r + 0.0015, 0), (r + 0.0015, 0.40), *[(p + 0.002, q) for p, q in dome[1:-1]], (0, 0.59)], "y", 96), "shell")
    _loose(m, 0.006)
    m.add(ring(0.055, 0.014, "y", at=(0, 0.705, 0), around=40, sides=10), "sign")
    m.add([drum(0.016, 0.64, 0.722, "y", 20), rod((-0.05, 0.705, 0), (0.05, 0.705, 0), 0.010), rod((0, 0.705, -0.05), (0, 0.705, 0.05), 0.010)], "zinc")
    return m


@_of(CARGO)
def duct(only=()):
    """A length of the ventilation, with the mouth of another one at its side and a fan at its end."""
    m, (x, _, z), y = _model("duct", error=0.007)
    r, mid = y / 2, -x + y / 2
    pipe = lathe([(r - 0.045, -z + 0.02), (r - 0.026, -z + 0.02), (r - 0.026, z - 0.02), (r - 0.045, z - 0.02)], "z", 96, at=(mid, r, 0))
    branch = lathe([(0.150, 0.10), (0.175, 0.10), (0.175, x - mid - 0.02), (0.150, x - mid - 0.02)], "x", 80, at=(mid, r, 0.20))
    hole = drum(0.150, 0.10, 1.0, "x", 80, at=(mid, r, 0.20))
    m.add([pipe - hole, branch - drum(r - 0.040, -2, 2, "z", 96, at=(mid, r, 0))], "zinc")
    # Folds that go around it, as in the real ones.
    m.fine(lambda: [lathe([(r - 0.03, k - 0.011), (r - 0.018, k), (r - 0.03, k + 0.011)], "z", 96, at=(mid, r, 0)) - hole for k in np.arange(-0.62, 0.65, 0.124)], "zinc")
    for spot in (-z + 0.026, -0.06, z - 0.026):
        m.add(lathe([(r - 0.034, spot - 0.026), (r - 0.004, spot - 0.026), (r, spot - 0.020), (r, spot + 0.020), (r - 0.004, spot + 0.026), (r - 0.034, spot + 0.026)], "z", 96, at=(mid, r, 0)), "paint")
    m.add(lathe([(0.150, x - mid - 0.050), (0.212, x - mid - 0.050), (0.216, x - mid - 0.044), (0.216, x - mid - 0.006), (0.212, x - mid), (0.150, x - mid)], "x", 80, at=(mid, r, 0.20)), "paint")
    m.fine(lambda: [bolt((mid + p, r + q, s * z), (0, 0, s), 0.010) for p, q in around(12, r - 0.019) for s in (-1, 1)], "iron")
    m.fine(lambda: [bolt((x, r + p, 0.20 + q), (1, 0, 0), 0.011) for p, q in around(8, 0.186, 22)], "iron")
    m.part("fan", "", error=0.005, voxel=0.005, share=0.8)
    m.add(drum(0.075, z - 0.17, z - 0.055, "z", 40, at=(mid, r, 0), edge=0.012), "iron")
    for k in range(6):
        blade = soft_box(0.105, 0.185, 0.014, at=(0, 0.15, 0), radius=0.005).turn("y", 30).turn("z", k * 60.0)
        m.add(blade.move(mid, r, z - 0.115), "shell")
    m.add(drum(r - 0.035, -0.012, 0.012, "z", 72, at=(mid, r, z - 0.40)), "iron")
    _loose(m, 0.006)
    m.add([ring(q, 0.0085, "z", at=(mid, r, z - 0.030), around=72, sides=8) for q in (0.085, 0.160)], "zinc")
    m.add([rod((mid - 0.24 * c, r - 0.24 * s, z - 0.030), (mid + 0.24 * c, r + 0.24 * s, z - 0.030), 0.0095, 10) for c, s in ((0.707, 0.707), (0.707, -0.707))], "zinc")
    return m


@_of(CARGO)
def switchgear(only=()):
    """A cabinet of the electricity on its back: with its door, or with all that it kept."""
    m, (x, _, z), y = _model("switchgear", error=0.004)
    case = soft_box(x * 2 - 0.03, y - 0.02, z * 2 - 0.03, at=(0, y / 2 - 0.005, 0), radius=0.020)
    m.add(case - soft_box(x * 2 - 0.13, 0.30, z * 2 - 0.13, at=(0, y - 0.01, 0), radius=0.012), "paint")
    frame = soft_box(x * 2, 0.075, z * 2, at=(0, y - 0.0375, 0), radius=0.016) - soft_box(x * 2 - 0.11, 0.3, z * 2 - 0.11, at=(0, y, 0), radius=0.012)
    m.add(frame, "paint")
    m.add(soft_box(x * 2 - 0.01, 0.050, z * 2 - 0.01, at=(0, 0.025, 0), radius=0.012), "iron")
    for s in (-1, 1):
        m.fine(lambda s=s: [soft_box(0.022, 0.020, 0.34, at=(s * (x - 0.012), 0.13 + k * 0.042, j * 0.33), radius=0.006) for k in range(6) for j in (-1, 1)], "ink")
        m.fine(lambda s=s: soft_box(0.30, 0.13, 0.02, at=(-0.12, 0.25, s * (z - 0.012)), radius=0.006), "iron")
        m.add([drum(0.042, z - 0.05, z - 0.002, "z", 32, at=(0.13 + k * 0.115, 0.25, 0), edge=0.008).turn("y", 0 if s > 0 else 180) for k in (0, 1)], "zinc")
    m.part("inside", "", error=0.005, voxel=0.005)
    m.add(box(x * 2 - 0.14, 0.02, z * 2 - 0.14, at=(0, y - 0.155, 0)), "zinc")
    for j in range(3):
        at = -0.40 + j * 0.27
        m.add(soft_box(0.56, 0.085, 0.16, at=(-0.02, y - 0.110, at), radius=0.010), "iron")
        m.fine(lambda at=at: [soft_box(0.040, 0.03, 0.06, at=(-0.255 + k * 0.067, y - 0.066, at), radius=0.006) for k in range(8)], "shell" if j else "sign")
        m.add(tube(curve([(-0.27, y - 0.12, at + 0.05), (-0.345, y - 0.085, at + 0.10), (-0.345, y - 0.085, at + 0.17), (-0.27, y - 0.12, at + 0.22)], 20), 0.017, 10), ("copper", "sign", "copper")[j])
    m.add([soft_box(0.050, 0.05, 0.30, at=(-0.13 + k * 0.13, y - 0.105, 0.475), radius=0.008) for k in range(3)], "copper")
    m.lamp(soft_box(0.030, 0.016, 0.42, at=(0.305, y - 0.120, -0.13), radius=0.005), GLOW, 0.0, error=0.004)
    _loose(m, 0.004)
    door = soft_box(x * 2 - 0.118, 0.040, z * 2 - 0.118, at=(0, y - 0.034, 0), radius=0.010)
    m.add(door - soft_box(x * 2 - 0.22, 0.03, z * 2 - 0.22, at=(0, y - 0.006, 0), radius=0.008), "paint")
    m.add(soft_box(0.055, 0.032, 0.22, at=(0.250, y - 0.018, 0), radius=0.010), "zinc")
    m.add(prism([(0.0, 0.0), (0.0, 0.20), (0.173, 0.10)], y - 0.030, y - 0.010, "y", 0.012).move(-0.10, 0, -0.32), "sign")
    m.fine(lambda: prism([(0.030, 0.118), (0.090, 0.080), (0.082, 0.112), (0.145, 0.092), (0.080, 0.130), (0.088, 0.098)], y - 0.02, y - 0.007, "y").move(-0.10, 0, -0.32), "ink")
    m.fine(lambda: [soft_box(0.34, 0.03, 0.022, at=(0, y - 0.022, 0.36 + k * 0.045), radius=0.006) for k in range(5)], "ink")
    return m


@_of(CARGO)
def motor(only=()):
    """An electric motor with its fins, its shaft and its feet."""
    m, (x, _, z), y = _model("motor", error=0.005)
    r, cy = 0.215, 0.262
    m.add(drum(r - 0.012, -0.28, 0.25, "z", 72, at=(0, cy, 0)), "paint")
    # The fins are its shape, seen from anywhere.
    count = 20
    for k in range(count):
        a = 360.0 / count * k
        if abs((a + 90) % 360 - 180) > 28:
            m.add(soft_box(0.017, 0.050, 0.50, at=(0, r + 0.004, -0.015), radius=0.005).turn("z", a).move(0, cy, 0), "paint")
    m.add(lathe([(0, 0.24), (r + 0.030, 0.24), (r + 0.030, 0.295), (r - 0.02, 0.345), (0.11, 0.365), (0.09, 0.40), (0, 0.40)], "z", 72, at=(0, cy, 0)), "iron")
    m.add(drum(0.040, 0.35, z, "z", 36, at=(0, cy, 0), edge=0.006), "steel")
    m.add(soft_box(0.020, 0.018, 0.09, at=(0, cy + 0.038, z - 0.055), radius=0.004), "zinc")
    m.add(lathe([(0, -z), (r - 0.03, -z), (r + 0.018, -z + 0.035), (r + 0.026, -0.275), (r - 0.05, -0.275), (0, -0.30)], "z", 72, at=(0, cy, 0)), "iron")
    m.fine(lambda: [soft_box(0.030, 0.085, 0.05, at=(0, 0.125, -z), radius=0.010).turn("z", k * 30.0).move(0, cy, 0) for k in range(12)], "ink")
    m.fine(lambda: [bolt((p, cy + q, 0.29), (0, 0, 1), 0.016) for p, q in around(6, r + 0.006, 30)], "zinc")
    for s in (-1, 1):
        m.add(soft_box(0.120, 0.045, 0.46, at=(s * (x - 0.060), 0.0225, -0.02), radius=0.010), "iron")
        m.add(prism([(s * (x - 0.10), 0.02), (s * (x - 0.03), 0.02), (s * 0.17, 0.17), (s * 0.12, 0.10)], -0.22, 0.18, "z", 0.01), "iron")
        m.add([drum(0.026, 0.03, 0.066, "y", 6, at=(s * (x - 0.045), 0, k), edge=0.004) for k in (-0.18, 0.14)], "zinc")
    m.add(soft_box(0.21, 0.075, 0.22, at=(0, y - 0.0475, -0.05), radius=0.012), "zinc")
    m.fine(lambda: [bolt((p, y - 0.010, -0.05 + q), (0, 1, 0), 0.010) for p, q in _corners(0.085, 0.09)], "iron")
    m.add(tube(curve([(0.09, y - 0.055, -0.05), (0.17, y - 0.060, -0.05), (0.235, 0.40, -0.10), (0.262, 0.26, -0.20)], 20), 0.018, 12), "rubber")
    _loose(m)
    m.add(ring(0.045, 0.013, "x", at=(0, y - 0.060, 0.165), around=36, sides=10), "sign")
    return m


@_of(CAR)
def cabinet(only=()):
    """The largest: a machine that moved air, on its skids, with its fan, its tank and its motor."""
    m, (x, _, z), y = _model("cabinet", error=0.005)
    for s in (-1, 1):
        m.add(soft_box(0.110, 0.105, z * 2, at=(s * (x - 0.055), 0.0525, 0), radius=0.018), "iron")
        m.add([soft_box(0.05, 0.05, 0.20, at=(s * (x - 0.03), 0.054, k * 0.55), radius=0.01) for k in (-1, 1)], "sign")
    m.add([soft_box(x * 2 - 0.12, 0.070, 0.110, at=(0, 0.070, k), radius=0.012) for k in (-0.86, -0.10, 0.70)], "iron")
    # The housing, and the plates that close it.
    m.add(soft_box(x * 2 - 0.020, 0.090, 1.20, at=(0, 0.225, -z + 0.63), radius=0.020), "shell")
    fan = -z + 0.41
    well = drum(0.243, y - 0.17, y + 0.1, "y", 80, at=(0, 0, fan))
    m.add(soft_box(x * 2 - 0.040, 0.66, 1.18, at=(0, 0.455, -z + 0.63), radius=0.040) - well, "paint")
    m.add(soft_box(x * 2 - 0.10, 0.030, 1.02, at=(0, y - 0.022, -z + 0.63), radius=0.012) - well, "paint")
    m.add(lathe([(0.235, y - 0.03), (0.285, y - 0.03), (0.285, y - 0.008), (0.277, y), (0.243, y), (0.235, y - 0.008)], "y", 80, at=(0, 0, fan)), "iron")
    m.fine(lambda: [soft_box(0.05, 0.026, 0.52, at=(s * (x - 0.020), 0.36 + k * 0.056, -z + 0.44), radius=0.008) for k in range(6) for s in (-1, 1)], "ink")
    m.fine(lambda: [bolt((s * (x - 0.020), 0.36 + k * 0.32, -z + q), (s, 0, 0), 0.013) for s in (-1, 1) for k in (0, 1) for q in (0.10, 1.16)], "zinc")
    for s in (-1, 1):
        m.lamp(soft_box(0.012, 0.030, 0.26, at=(s * (x - 0.018), 0.62, -z + 0.98), radius=0.005), GLOW, 0.0, error=0.004)
    m.part("fan", "", error=0.005, voxel=0.005, share=0.8)
    m.add(drum(0.238, y - 0.20, y - 0.12, "y", 64, at=(0, 0, fan)), "ink")
    m.add(drum(0.062, y - 0.07, y - 0.012, "y", 36, at=(0, 0, fan), edge=0.012), "zinc")
    for k in range(5):
        m.add(soft_box(0.115, 0.013, 0.165, at=(0, 0, 0.145), radius=0.005).turn("z", 18).turn("y", k * 72.0).move(0, y - 0.040, fan), "shell")
    # Behind: the tank and what drives it.
    m.part("tank", "", error=0.0075, voxel=0.005)
    t = np.linspace(0.0, np.pi / 2, 9)
    tr, low, high = 0.225, 0.30, z - 0.10
    m.add(lathe([(tr * np.cos(a), low - 0.10 * np.sin(a)) for a in t[::-1]] + [(tr * np.cos(a), high + 0.09 * np.sin(a)) for a in t], "z", 80, at=(-0.225, 0.385, 0)), "zinc")
    m.add([lathe([(tr - 0.01, k - 0.028), (tr + 0.008, k - 0.028), (tr + 0.008, k + 0.028), (tr - 0.01, k + 0.028)], "z", 80, at=(-0.225, 0.385, 0)) for k in (0.42, 0.82)], "iron")
    m.add([soft_box(0.30, 0.10, 0.06, at=(-0.225, 0.145, k), radius=0.01) for k in (0.42, 0.82)], "iron")
    m.add(drum(0.165, 0.30, 0.80, "z", 64, at=(0.250, 0.310, 0), edge=0.03), "paint")
    m.add([lathe([(0.15, k - 0.012), (0.178, k - 0.012), (0.178, k + 0.012), (0.15, k + 0.012)], "z", 64, at=(0.250, 0.310, 0)) for k in np.arange(0.38, 0.75, 0.066)], "iron")
    m.add(drum(0.045, 0.78, 0.94, "z", 32, at=(0.250, 0.310, 0), edge=0.006), "steel")
    m.add(soft_box(0.26, 0.09, 0.42, at=(0.250, 0.135, 0.55), radius=0.012), "iron")
    m.add(tube(curve([(0.250, 0.46, 0.52), (0.250, 0.62, 0.52), (0.12, 0.70, 0.55), (-0.10, 0.70, 0.60), (-0.225, 0.57, 0.60)], 40), 0.045, 20), "copper")
    m.add(tube(curve([(0.05, 0.66, 0.12), (0.05, 0.70, 0.26), (0.05, 0.60, 0.40), (0.16, 0.45, 0.44)], 30), 0.026, 14), "rubber")
    return m


@_of(CAR)
def pipework(only=()):
    """Three pipes that came out of a wall together, with their clamps and a tap."""
    m, (x, _, z), y = _model("pipework", error=0.0075)
    big, small = 0.115, 0.075
    rows = ((-x + 0.165, big, "paint", 0.165), (-0.02, small, "zinc", 0.128), (0.262, big, "paint", 0.165))
    for at, r, coat, high in rows:
        m.add(lathe([(r - 0.022, -z + 0.01), (r, -z + 0.01), (r, z - 0.01), (r - 0.022, z - 0.01)], "z", 56, at=(at, high, 0)), coat)
        m.add([drum(r - 0.015, -0.01, 0.01, "z", 40, at=(at, high, s * (z - 0.16))) for s in (-1, 1)], "ink")
        for spot in (-z + 0.022, z - 0.022):
            m.add(lathe([(r - 0.02, spot - 0.022), (r + 0.048, spot - 0.022), (r + 0.050, spot + 0.0), (r + 0.048, spot + 0.022), (r - 0.02, spot + 0.022)], "z", 56, at=(at, high, 0)), "iron" if coat != "zinc" else "brass")
            m.fine(lambda at=at, r=r, high=high, spot=spot: [bolt((at + p, high + q, np.sign(spot) * z), (0, 0, np.sign(spot)), 0.011) for p, q in around(8, r + 0.026)], "zinc")
    m.add(lathe([(big - 0.01, -0.28), (big + 0.040, -0.28), (big + 0.040, -0.23), (big - 0.01, -0.23)], "z", 56, at=(0.262, 0.165, 0)), "iron")
    m.add(lathe([(big - 0.01, -0.22), (big + 0.040, -0.22), (big + 0.040, -0.17), (big - 0.01, -0.17)], "z", 56, at=(0.262, 0.165, 0)), "iron")
    for k in (-0.72, 0.42):
        m.add(soft_box(x * 2, 0.050, 0.095, at=(0, 0.025, k), radius=0.010), "iron")
        m.add([lathe([(r - 0.01, k - 0.028), (r + 0.014, k - 0.028), (r + 0.014, k + 0.028), (r - 0.01, k + 0.028)], "z", 56, at=(at, high, 0)) for at, r, _, high in rows], "zinc")
        m.add([soft_box(0.045, high - 0.01, 0.070, at=(at + s * (r + 0.02), high / 2, k), radius=0.008) for at, r, _, high in rows for s in (-1, 1)], "zinc")
    # From one to the other.
    m.add(tube(curve([(-x + 0.165, 0.20, -0.05), (-x + 0.165, 0.315, -0.05), (-0.17, 0.335, -0.05), (-0.02, 0.310, -0.05), (-0.02, 0.17, -0.05)], 40), 0.040, 20), "copper")
    m.add(drum(0.070, 0.0, 0.34, "y", 40, at=(0.262, 0, 0.02), edge=0.006), "brass")
    _loose(m, 0.006)
    m.add(ring(0.110, 0.016, "y", at=(0.262, y - 0.017, 0.02), around=56, sides=10), "sign")
    m.add([rod((0.262 - 0.1 * c, y - 0.020, 0.02 - 0.1 * s), (0.262 + 0.1 * c, y - 0.020, 0.02 + 0.1 * s), 0.011, 10) for c, s in ((1, 0), (0, 1))], "sign")
    m.add(drum(0.024, 0.32, y - 0.003, "y", 24, at=(0.262, 0, 0.02)), "steel")
    return m


@_of(SCRAP)
def robot_plate(only=()):
    """The shell of a robot: bent, with its frame at the back and a light that still has some power."""
    m, (x, _, z), y = _model("robot_plate", error=0.006)

    def arc(grow, cut=0.0):
        t = np.linspace(-1.0, 1.0, 15 if is_fine() else 11)
        top = [((x + grow) * np.sin(a * 1.30) / np.sin(1.30), y * 0.10 + (y * 0.90 + grow) * (np.cos(a * 1.30) - np.cos(1.30)) / (1.0 - np.cos(1.30))) for a in t]
        under = [(p * 0.86, q * 0.86 - 0.030) for p, q in top]
        return top + under[::-1]
    sides = prism([(-z, -0.16), (-z + 0.13, -x), (z - 0.22, -x), (z, -0.10), (z, 0.10), (z - 0.22, x), (-z + 0.13, x), (-z, 0.16)], -1, 1, "y", 0.02)
    shell = prism(arc(-0.007), -z, z, "z") & sides
    if is_fine():
        shell = shell - [box(1, 1, 0.012, at=(0, 0.60, k)) - prism(arc(-0.017), -z, z, "z") for k in (-0.17, 0.21)]
    m.add(shell, "shell")
    m.add(prism(arc(-0.0035), -0.14, 0.18, "z") & sides & box(0.23, 1, 1), "paint")
    m.add(prism(arc(-0.0035), -z + 0.05, -z + 0.085, "z") & sides, "paint")
    m.lamp(prism(arc(0.0), -0.09, 0.13, "z") & box(0.036, 0.1, 1, at=(0, y - 0.045, 0)), GLOW, 0.0, error=0.004)
    m.add([soft_box(0.30, 0.05, 0.050, at=(0, 0.150, k), radius=0.012) for k in (-0.24, 0.02, 0.26)], "iron")
    m.add(soft_box(0.09, 0.11, 0.62, at=(0, 0.185, 0.0), radius=0.02), "iron")
    m.add([drum(0.045, -0.07, 0.07, "x", 32, at=(0, 0.045, k), edge=0.008) for k in (-0.24, 0.26)], "steel")
    m.add([soft_box(0.05, 0.14, 0.05, at=(0, 0.11, k), radius=0.01) for k in (-0.24, 0.26)], "iron")
    m.fine(lambda: [bolt((s * 0.13, 0.286, k), (s * 0.45, 1, 0), 0.010) for s in (-1, 1) for k in (-0.27, 0.31)], "steel")
    return m


@_of(SCRAP)
def piston(only=()):
    """What moved the leg of a robot: a cylinder, its rod and an eye at each end."""
    m, (x, _, z), y = _model("piston", error=0.006)
    mid = y / 2
    m.add(lathe([(0, -0.335), (0.080, -0.335), (0.098, -0.315), (0.098, 0.135), (0.080, 0.155), (0, 0.155)], "z", 64, at=(0, mid, 0)), "shell")
    for low, high in ((-0.350, -0.270), (0.095, 0.185)):
        m.add(lathe([(0, low), (x - 0.014, low), (x - 0.002, low + 0.012), (x - 0.002, high - 0.012), (x - 0.014, high), (0, high)], "z", 64, at=(0, mid, 0)), "iron")
    m.add(lathe([(0.09, -0.150), (0.103, -0.150), (0.103, -0.020), (0.09, -0.020)], "z", 64, at=(0, mid, 0)), "paint")
    m.add(drum(0.046, 0.15, 0.43, "z", 40, at=(0, mid, 0)), "steel")
    m.add(drum(0.066, 0.18, 0.225, "z", 40, at=(0, mid, 0), edge=0.008), "brass")
    for spot in (-z + 0.088, z - 0.088):
        eye = drum(0.088, -0.050, 0.050, "x", 48, at=(0, mid, spot), edge=0.010)
        neck = soft_box(0.080, 0.095, 0.16, at=(0, mid, spot - np.sign(spot) * 0.10), radius=0.014)
        m.add((eye | neck) - drum(0.044, -1, 1, "x", 40, at=(0, mid, spot)), "iron")
        m.add(lathe([(0.026, -0.060), (0.050, -0.060), (0.050, 0.060), (0.026, 0.060)], "x", 40, at=(0, mid, spot)), "brass")
    m.add(tube(curve([(0.0, mid + 0.095, -0.30), (0.0, mid + 0.116, -0.22), (0.0, mid + 0.116, 0.04), (0.0, mid + 0.095, 0.12)], 24), 0.0095, 10), "copper")
    return m
