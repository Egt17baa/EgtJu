"""The generator of a place, that is fed with scrap: a wide mouth that leans back, as a hopper, held by two arms over a
base that is bolted to the floor. Around the mouth goes its gauge, of 24 marks, and behind it stands its tank, that fills
up too. It looks to -z and the floor is y = 0. See Generator and generator.gdshader."""
import numpy as np

from .heavy import around, bars, circle, hub, lit, panel, piston, sided
from .skins import Coat, SkinnedMachine, along, curve, rivets, seam, sink
from .solid import Solid, box, drum, facets, lathe, plate, soft_max

#: How far its mouth leans back, in degrees, and what it turns around: as in Generator and in its shader.
LEAN, PIVOT = 32.0, (0.0, 1.45, 0.0)
#: The orders of its lights. Those of the gauge go from 0 to 1: how much charge lights each one. Those of its throat, from
#: HEART at the lip to one more at the bottom. Then what comes back each time that it is restored: lines, and a screen.
HEART, LINES, SCREENS = 2.0, (4.5, 5.5, 6.5), (7.5, 8.5, 9.5)
#: What turns by itself.
ROTOR = 1
MARKS = 24
TANK = (0.0, 0.0, 0.745)
TANK_LOW, TANK_HIGH = 0.46, 1.36
COATS = {
    "white": Coat((0.86, 0.88, 0.9), 0.0, 0.42, 0.5, share=1.0),
    "amber": Coat((0.93, 0.56, 0.07), 0.0, 0.44, 0.55, share=1.0),
    "black": Coat((0.05, 0.055, 0.065), 0.0, 0.5, 0.4),
    "iron": Coat((0.16, 0.18, 0.22), 0.55, 0.46, 0.35, share=0.55),
    "gun": Coat((0.34, 0.36, 0.4), 0.9, 0.38, 0.2, 0.25),
    "steel": Coat((0.7, 0.72, 0.75), 0.95, 0.24, 0.0, 0.2, share=0.7),
    "brass": Coat((0.66, 0.42, 0.2), 0.9, 0.32, 0.0, 0.2),
    "rubber": Coat((0.045, 0.047, 0.055), 0.0, 0.76),
    "neon": Coat((0.03, 0.03, 0.03), 0.0, 0.4),
}


def build(coarse=1.0):
    m = SkinnedMachine(coarse, 0.004, coats=COATS)
    _base(m)
    _body(m)
    _arms(m)
    _mouth(m)
    _throat(m)
    _tank(m)
    _cables(m)
    return m


def _head(solid):
    """From the space of the mouth, that looks along -z around its own middle."""
    return solid.turn("x", LEAN).move(*PIVOT)


def _at(points):
    a = np.radians(LEAN)
    p = np.atleast_2d(np.asarray(points, float))
    return np.column_stack([p[:, 0], p[:, 1] * np.cos(a) - p[:, 2] * np.sin(a), p[:, 1] * np.sin(a) + p[:, 2] * np.cos(a)]) + PIVOT


def _turns(count, wide, off=0.0):
    """Around z, metres to the nearest of some rays, less half of their width."""
    def field(p):
        r = np.hypot(p[:, 0], p[:, 1])
        turn = np.arctan2(p[:, 1], p[:, 0]) / (2.0 * np.pi) * count - off
        return np.abs(turn - np.round(turn)) / count * 2.0 * np.pi * r - wide / 2.0
    return Solid(field, [-2, -2, -2], [2, 2, 2])


def _spun(profile, axis="z", at=(0.0, 0.0, 0.0), sides=48, head=False):
    """A strip turned around an axis, with a single face, the one on the right of the profile, of (height, radius):
    a line of light, that needs no inside."""
    turn = np.arange(sides) / sides * 2.0 * np.pi
    u, v, w = {"x": (1, 2, 0), "y": (2, 0, 1), "z": (0, 1, 2)}[axis]
    points = np.zeros((len(profile) * sides, 3))
    for i, (radius, high) in enumerate(profile):
        part = slice(i * sides, (i + 1) * sides)
        points[part, u], points[part, v], points[part, w] = np.cos(turn) * radius, np.sin(turn) * radius, high
    triangles = []
    for i in range(len(profile) - 1):
        for k in range(sides):
            a, b = i * sides + k, i * sides + (k + 1) % sides
            triangles += [[a, b, b + sides], [a, b + sides, a + sides]]
    points += at
    return _at(points) if head else points, np.array(triangles)[:, ::-1]


def _base(m):
    a = np.radians(np.arange(8) * 45.0 + 22.5)

    def octagon(radius, low, high, edge):
        return plate(np.column_stack([np.cos(a), np.sin(a)]) * radius, low, high, edge, axis="y")
    low = octagon(1.05, 0.0, 0.085, 0.012)
    m.add(low, "", "iron", error=0.005)
    top = octagon(0.97, 0.06, 0.155, 0.02)
    m.add(top, "", "gun", error=0.005, relief=rivets(seam(top, octagon(0.88, -1, 1, 0.0), 0.02), [(x, 0.155, z) for x, z in along(np.column_stack([np.cos(a), np.sin(a)]) * 0.92, 0.36)], 0.014))
    band = octagon(0.984, 0.098, 0.116, 0.0)
    m.add(band, "", "neon", glow=1.5, order=LINES[0], error=0.002)
    for turn in (45, -45):
        foot = box(0.3, 0.09, 0.24, 0.02, at=(0.98, 0.045, 0)).turn("y", turn)
        m.twins(foot, "", "white")
        c, s = np.cos(np.radians(turn)), np.sin(np.radians(turn))
        m.bolts(foot, [(1.08 * c + d * s, 0.3, -1.08 * s + d * c) for d in (0.065, -0.065)], (0, -1, 0), 0.026, "")


def _body(m):
    hull = facets([((0, 1, 0), (0, 1.05, 0)), ((0, -1, 0), (0, 0.12, 0)), ((0, 0.2, -1), (0, 0.6, -0.44)), ((0, 0.12, 1), (0, 0.6, 0.5))]
                  + sided(((1, 0.1, 0), (0.6, 0.6, 0)), ((1, 0, -1), (0.52, 0.6, -0.4)), ((1, 0, 1), (0.5, 0.6, 0.46))), 0.03, [-0.8, 0.1, -0.7], [0.8, 1.1, 0.7])
    m.add(hull, "", "iron", error=0.006, relief=seam(seam(hull, box(3, 0.5, 3, at=(0, 0.6, 0))), box(3, 3, 0.4)))
    # Its armour: a plate on each side, with what lets it breathe, and one at each corner of the front.
    side = box(1.0, 0.6, 0.58, 0.02, at=(0.6, 0.6, 0.03))
    vents = bars("z", 0.062, 0.03, box(1.0, 0.24, 0.4, at=(0.6, 0.68, 0.03)))
    panel(m, "twins", hull, side, 0.035, "", "white", "", [(0.7, y, z) for y in (0.35, 0.85) for z in (-0.21, 0.27)], carve=lambda s: sink(s, vents, 0.016, 0.004))
    # The desk under the mouth, with its three screens.
    desk = box(0.98, 0.36, 0.1, 0.022, at=(0, 0.6, -0.47)).turn("x", 11.3, (0, 0.6, -0.47))
    m.add(desk, "", "white", relief=seam(desk, box(0.88, 0.27, 1, 0.02, at=(0, 0.6, -0.47)).turn("x", 11.3, (0, 0.6, -0.47)), 0.014))
    for k, x in enumerate((0.28, 0.0, -0.28)):
        frame = box(0.25, 0.2, 0.05, 0.01, at=(x, 0.6, -0.512)).turn("x", 11.3, (0, 0.6, -0.47))
        m.add(frame, "", "black")
        m.add(box(0.215, 0.165, 0.02, 0.0, at=(x, 0.6, -0.532)).turn("x", 11.3, (0, 0.6, -0.47)), "", "neon", glow=1.0, order=SCREENS[k])
    kick = box(0.8, 0.13, 0.06, 0.015, at=(0, 0.26, -0.5))
    m.add(kick, "", "gun", relief=sink(kick, bars("x", 0.066, 0.032, box(0.68, 0.07, 1, at=(0, 0.26, -0.5)), 0.0), 0.014, 0.004))


def _arms(m):
    outline = [(0.12, -0.3), (0.12, 0.34), (0.5, 0.36), (1.18, 0.2), (1.5, 0.17), (1.62, 0.08), (1.62, -0.08), (1.5, -0.17), (1.15, -0.17), (0.5, -0.24)]
    arm = plate(outline, 0.885, 0.965, 0.014, 0.03, "x")
    m.twins(arm, "", "iron")
    cover = plate([(0.24, -0.2), (0.24, 0.25), (0.5, 0.27), (1.16, 0.12), (1.2, 0.0), (1.13, -0.1), (0.5, -0.15)], 0.95, 0.995, 0.014, 0.03, "x")
    slot = plate([(0.36, 0.012), (0.36, 0.05), (1.12, 0.012), (1.12, -0.026)], 0.0, 2.0, axis="x")
    m.twins(cover, "", "white", relief=rivets(seam(cover, slot.grow(0.03), 0.012), [(1.0, y, z) for y, z in ((0.3, -0.13), (0.3, 0.19), (0.52, 0.2), (0.55, -0.1), (1.08, -0.07))], 0.014))
    lit(m, "twins", cover, slot, "", "", 1.6, LINES[1])
    # What the mouth turns in.
    hub(m, "", "", (0, PIVOT[1], 0.0), 0.15, 0.8, 1.03, "amber", 6, "twins")
    m.raw(*_spun([(0.09, 1.022), (0.095, 1.036), (0.115, 1.036), (0.12, 1.022)], "x", (0, PIVOT[1], 0), 20), "", "neon", glow=1.6, order=LINES[1])
    # They are joined to the base.
    foot = box(0.2, 0.12, 0.66, 0.02, at=(0.89, 0.19, 0.03))
    m.twins(foot, "", "gun")
    tie = box(0.36, 0.1, 0.2, 0.015, at=(0.74, 0.36, 0.05))
    m.twins(tie, "", "gun")


def _mouth(m):
    """The lip, that says where to throw, the ring of the gauge and what covers it all."""
    lip = lathe([(0.63, -0.4), (0.655, -0.485), (0.69, -0.51), (0.76, -0.51), (0.785, -0.49), (0.785, -0.36), (0.65, -0.36)], "z", 0.008)
    # Arrows, that point inwards.
    arrows = Solid(lambda p: np.maximum(_turns(16, 0.0)(p) - (np.hypot(p[:, 0], p[:, 1]) - 0.668) * 0.62, np.hypot(p[:, 0], p[:, 1]) - 0.755), [-1, -1, -1], [1, 1, 1])
    m.add(_head(lip), "", "amber", relief=_head(lip), marks=[(_head(arrows), COATS["black"])], share=1.3, error=0.003)
    collar = lathe([(0.77, -0.47), (0.86, -0.47), (0.875, -0.455), (0.875, -0.31), (0.77, -0.31)], "z", 0.0)
    m.add(_head(collar), "", "black", error=0.004)
    # From the bottom to the top, by both sides.
    for k in range(MARKS // 2):
        middle = -90.0 + (k + 0.5) * 360.0 / MARKS
        half = 360.0 / MARKS * 0.5 - 1.7
        m.raw(*_mark(np.radians(middle - half), np.radians(middle + half)), "", "neon", glow=2.0, order=(k + 0.5) / (MARKS / 2))
    cowl = lathe([(0.78, -0.33), (0.86, -0.33), (0.89, -0.3), (0.89, -0.1), (0.79, 0.09), (0.57, 0.25), (0.3, 0.27), (0.3, 0.2), (0.7, 0.03), (0.78, -0.1)], "z", 0.012)
    fine = seam(seam(cowl, _turns(8, 0.0, 0.5).grow(0.003), 0.014), box(4, 4, 0.36, at=(0, 0, -0.28)), 0.014)
    slots = Solid(lambda p: np.maximum(_turns(48, 0.026)(p), np.maximum(np.abs(p[:, 2] + 0.0) - 0.055, 0.24 - np.abs(((np.arctan2(p[:, 1], p[:, 0]) / np.pi * 4.0) % 1.0) - 0.5) - 0.5)), cowl.low, cowl.high)
    dots = np.concatenate([circle(0.89, 8, "z", (0, 0, z), np.radians(t)) for z in (-0.26, -0.13) for t in (22.5 + 5, 22.5 - 5)])
    m.add(_head(cowl), "", "white", relief=_head(rivets(sink(fine, slots, 0.014, 0.004), dots, 0.013)), share=1.1, error=0.004)
    m.raw(*_spun([(0.77, 0.115), (0.79, 0.112), (0.822, 0.075), (0.83, 0.055)], head=True), "", "neon", glow=1.6, order=LINES[2], alone=True)
    # Four clamps hold the lip.
    for turn in (45, 135):
        clamp = box(0.11, 0.14, 0.26, 0.018, at=(0, 0.885, -0.3)).turn("z", -turn)
        m.twins(_head(clamp), "", "gun")
        c = np.array([np.sin(np.radians(turn)), np.cos(np.radians(turn))])
        m.bolts(_head(clamp), _at([[*(c * 1.2), z] for z in (-0.24, -0.36)]), _at([[-c[0], -c[1], 0]])[0] - PIVOT, 0.026, "")
    # And two bars, its weight.
    tip = _at([0.42, -0.72, -0.2])[0]
    piston(m, (0.42, 0.2, -0.62), tip, 0.055, ("", ""), "")


def _mark(low, high):
    """One of the marks of the gauge: a wedge over the collar, that is seen from the front, from the side and from behind."""
    turns = np.linspace(low, high, 4)
    profile = [(0.79, -0.485), (0.885, -0.485), (0.91, -0.46), (0.91, -0.35), (0.885, -0.34)]
    points = np.concatenate([_at([[r * np.cos(t), r * np.sin(t), z] for r, z in profile]) for t in turns])
    n, triangles = len(profile), []
    for i in range(len(turns) - 1):
        for k in range(n - 1):
            a, b = i * n + k, (i + 1) * n + k
            triangles += [[a, a + 1, b + 1], [a, b + 1, b]]
    last = (len(turns) - 1) * n
    for k in range(1, n - 1):
        triangles += [[0, k + 1, k], [last, last + k, last + k + 1]]
    triangles = np.array(triangles)
    c = points[triangles]
    out = np.cross(c[:, 1] - c[:, 0], c[:, 2] - c[:, 0])
    if (out * (c.mean(1) - points.mean(0))).sum() < 0.0:
        triangles = triangles[:, ::-1]
    return points, triangles


#: The wall of the throat: how far from its middle, by how deep.
def _wall(z):
    return np.interp(z, [-0.42, 0.04, 0.14], [0.655, 0.345, 0.27])


def _throat(m):
    funnel = lathe([(0.655, -0.42), (0.345, 0.04), (0.27, 0.14), (0.0, 0.14), (0.0, 0.2), (0.32, 0.2), (0.42, 0.05), (0.69, -0.35), (0.69, -0.42)], "z")
    ribs = Solid(lambda p: np.maximum(np.abs((p[:, 2] + 0.02) % 0.07 - 0.035) - 0.012, np.hypot(p[:, 0], p[:, 1]) - 0.62), funnel.low, funnel.high)
    m.add(_head(funnel), "", "iron", relief=_head(sink(seam(funnel, _turns(10, 0.0).grow(0.003), 0.012), ribs, 0.008, 0.004)), error=0.004)
    for depth, z in ((0.05, -0.36), (0.35, -0.215), (0.65, -0.08)):
        m.raw(*_spun([(_wall(z - 0.018) + 0.004, z - 0.018), (_wall(z) - 0.012, z), (_wall(z + 0.018) + 0.004, z + 0.018)], head=True), "", "neon", glow=2.0, order=HEART + depth, alone=True)
    m.add(_head(drum(0.25, 0.1, 0.13, 0.0, "z")), "", "neon", glow=2.2, order=HEART + 0.95, error=0.003)

    # What turns: five blades that go down the wall, and what they turn around.
    def blade(p):
        r = np.hypot(p[:, 0], p[:, 1])
        turn = np.arctan2(p[:, 1], p[:, 0]) / (2.0 * np.pi) * 5.0 - (p[:, 2] + 0.3) * 2.2
        across = np.abs(turn - np.round(turn)) / 5.0 * 2.0 * np.pi * r * 0.78 - 0.013
        wall = (_wall(p[:, 2]) - r) * 0.82
        tall = 0.075 + 0.05 * np.clip((p[:, 2] + 0.3) / 0.35, 0.0, 1.0)
        return soft_max(soft_max(across, wall - tall, 0.006), np.maximum(0.012 - wall, np.abs(p[:, 2] + 0.135) - 0.165), 0.0)
    blades = Solid(blade, [-0.62, -0.62, -0.31], [0.62, 0.62, 0.04])
    m.add(_head(blades), "", "steel", error=0.004, limb=ROTOR, share=0.6)
    spokes = Solid(lambda p: soft_max(np.minimum(np.maximum(_turns(5, 0.05)(p), np.hypot(p[:, 0], p[:, 1]) - 0.3), np.hypot(p[:, 0], p[:, 1]) - 0.085), np.abs(p[:, 2] - 0.05) - 0.022, 0.006), [-0.31, -0.31, 0.02], [0.31, 0.31, 0.08])
    m.add(_head(spokes), "", "gun", error=0.003, limb=ROTOR)
    m.add(_head(lathe([(0, -0.08), (0.03, -0.07), (0.075, 0.03), (0, 0.03)], "z", 0.004)), "", "amber", limb=ROTOR)


def _tank(m):
    x, _, z = TANK
    foot = lathe([(0, 0.12), (0.25, 0.12), (0.25, 0.3), (0.2, 0.37), (0.21, 0.39), (0.21, 0.45), (0.19, 0.47), (0, 0.47)], "y", 0.01).move(x, 0, z)
    m.add(foot, "", "gun", relief=seam(foot, box(3, 0.1, 3, at=(0, 0.2, 0)), 0.012))
    cap = lathe([(0, 1.35), (0.19, 1.35), (0.21, 1.37), (0.21, 1.45), (0.17, 1.51), (0.09, 1.54), (0, 1.54)], "y", 0.01).move(x, 0, z)
    m.add(cap, "", "white", relief=seam(cap, box(3, 0.06, 3, at=(0, 1.41, 0)), 0.012))
    m.add(drum(0.15, TANK_LOW, TANK_HIGH).move(x, 0, z), "", "neon", glow=1.5, order=lambda p: np.clip((p[:, 1] - TANK_LOW) / (TANK_HIGH - TANK_LOW), 0.004, 1.0), error=0.003)
    # Its cage, that divides it in five.
    for k in range(1, 5):
        y = TANK_LOW + (TANK_HIGH - TANK_LOW) * k / 5.0
        m.raw(*_spun([(0.148, y + 0.014), (0.17, y + 0.012), (0.17, y - 0.012), (0.148, y - 0.014)], "y", TANK, 20), "", "steel", alone=True)
    for turn in (45, 135, 225, 315):
        spot = np.array([np.cos(np.radians(turn)), 0, np.sin(np.radians(turn))]) * 0.176 + TANK
        m.rod([spot + [0, 0.42, 0], spot + [0, 1.38, 0]], 0.017, "", "steel", sides=6, alone=True)
    for y in (0.36, 1.0):
        m.add(box(0.3, 0.07, 0.3, 0.012, at=(0, y, 0.56 if y < 0.5 else 0.52)), "", "gun")


def _cables(m):
    socket = lathe([(0, 0), (0.17, 0), (0.17, 0.025), (0.125, 0.05), (0.115, 0.085), (0, 0.085)], "y", 0.006)
    m.twins(socket.move(1.3, 0, 1.12), "", "steel", relief=rivets(socket, circle(0.147, 6, "y", (0, 0.04, 0)), 0.012).move(1.3, 0, 1.12))
    m.rod(curve([(0.17, 0.26, 0.86), (0.36, 0.3, 1.02), (0.66, 0.06, 1.2), (0.98, 0.055, 1.24), (1.2, 0.12, 1.16), (1.3, 0.06, 1.12)], 14), 0.045, "", "rubber", sides=8, ribs=(0.008, 0.03))
    m.add(socket.move(0, 0, 1.62), "", "steel", relief=rivets(socket, circle(0.147, 6, "y", (0, 0.04, 0)), 0.012).move(0, 0, 1.62))
    m.rod(curve([(0.0, 0.24, 0.95), (0.02, 0.26, 1.1), (0.06, 0.09, 1.3), (0.02, 0.13, 1.5), (0.0, 0.06, 1.62)], 12), 0.062, "", "rubber", sides=9, ribs=(0.009, 0.036), alone=True)
    # From the tank to the mouth, and around its arms.
    tip = _at([0.16, 0.42, 0.2])[0]
    m.rod(curve([(0.09, 1.48, 0.76), (0.12, 1.68, 0.8), (0.16, 1.76, 0.68), tip], 10), 0.036, "", "rubber", sides=8, ribs=(0.007, 0.026))
    m.rod(curve([(0.62, 0.42, 0.3), (0.74, 0.62, 0.44), (0.74, 1.1, 0.42), _at([0.62, -0.05, 0.12])[0]], 10), 0.03, "", "amber", sides=7, ribs=(0.004, 0.024))
