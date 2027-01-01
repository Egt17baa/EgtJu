"""The ships of the hangar. Each one stands on y = 0, over the origin, and looks at -Z; its boxes are in assetlib/hangar.py.

The paint of each one is apart, as plates just over its hull, so that the same ship can have several."""
import numpy as np

from .. import shapes as sh
from ..model import again
from ..room_model import Piece, bands, bolts, cube, grid, hull, panels, side, slant

#: The pieces of this set, in the order in which they are made.
PIECES = ("courier", "livery_azure", "livery_honey", "canopy", "nacelle", "band_azure", "band_honey", "hauler", "pod", "steps", "stand")
_ROUND = ((-9, 1.6, -9), (9, 1.6, -9), (-9, 1.6, 9), (9, 1.6, 9), (0, 1.6, -14), (0, 1.6, 14), (-14, 4, 0), (14, 4, 0), (-7, 9, -7), (7, 9, -7), (-7, 9, 7), (7, 9, 7))
_UNDER = ((-9, 1.6, -12), (9, 1.6, -12), (-9, 1.6, 12), (9, 1.6, 12), (0, 1.2, 0), (-2, 1.2, 4), (2, 1.2, -4), (0, 2, -18), (0, 2, 18), (-18, 2, 0), (18, 2, 0),
          (-12, 7, -12), (12, 7, -12), (-12, 7, 12), (12, 7, 12))
SEEN = {"courier": _ROUND, "livery_azure": _ROUND, "livery_honey": _ROUND, "canopy": (*_ROUND, (-3, 2.2, -2), (3, 2.2, -2)), "hauler": _UNDER, "pod": _UNDER, "steps": _ROUND}
CYAN, WHITE, WARM, AMBER = 0, 1, 2, 3

#: Of the courier: z, and its right side from the top to the belly: x and y of each corner.
_BODY = ((-6.95, (0.10, 1.47), (0.20, 1.43), (0.26, 1.34), (0.26, 1.29), (0.12, 1.19)), (-6.2, (0.26, 1.74), (0.50, 1.62), (0.64, 1.42), (0.64, 1.28), (0.34, 1.08)),
         (-4.8, (0.46, 2.08), (0.88, 1.90), (1.12, 1.54), (1.12, 1.28), (0.68, 0.98)), (-3.0, (0.62, 2.42), (1.18, 2.14), (1.50, 1.62), (1.50, 1.32), (0.98, 0.90)),
         (-0.6, (0.76, 2.78), (1.42, 2.38), (1.80, 1.70), (1.80, 1.38), (1.22, 0.86)), (1.6, (0.84, 2.90), (1.52, 2.48), (1.92, 1.74), (1.92, 1.42), (1.30, 0.86)),
         (3.8, (0.80, 2.78), (1.42, 2.40), (1.80, 1.78), (1.80, 1.46), (1.18, 0.98)), (5.3, (0.64, 2.50), (1.14, 2.20), (1.42, 1.78), (1.42, 1.50), (0.92, 1.18)),
         (5.9, (0.52, 2.30), (0.92, 2.06), (1.12, 1.76), (1.12, 1.48), (0.74, 1.28)))


def _ring(values, count):
    """A smooth closed line through the corners of both sides. values: x and y of those of the right one, from the top."""
    right = values.reshape(-1, 2)
    p = np.concatenate([right, (right * [-1.0, 1.0])[::-1]])
    result = []
    for t in np.arange(count) / count * len(p):
        i, f = int(t), t % 1.0
        a, b, c, d = (p[(i + k) % len(p)] for k in (-1, 0, 1, 2))
        result.append(0.5 * (2 * b + (c - a) * 0.8 * f + (2 * a * 0.8 - (6 - 0.8 * 1) * b + (6 - 0.8 * 2) * c - 0.8 * d) * f * f
                             + (-0.8 * a + (4 - 0.8) * b + (0.8 - 4) * c + 0.8 * d) * f ** 3))
    return np.array(result)[::-1]


def _loft(stations, grow=0.0, rings=22, count=40, low=None, high=None):
    """A hull through some stations, this much larger. low, high: only what there is of it between two heights along z."""
    at = np.array([s[0] for s in stations])
    values = np.array([np.ravel(s[1:]) for s in stations])
    zs = np.linspace(at[0] if low is None else low, at[-1] if high is None else high, rings)
    made = []
    for z, row in zip(zs, sh._smooth(at, values, zs)):
        line = _ring(row, count)
        if grow:
            line = sh.offset(line, grow)
        made.append(np.column_stack([line, np.full(len(line), z)]))
    return sh.from_faces(*sh._skin(np.array(made)))


def _wing(root, tip, more=0.0):
    """Between two sections: x, y, where its edge starts and ends in z, and how thick it is."""
    rings = []
    for x, y, front, back, thick in (root, tip):
        long, t = back - front, thick / 2 + more
        rings.append([(x, y, front - more), (x, y + t * 0.75, front + long * 0.07), (x, y + t, front + long * 0.22), (x, y + t, front + long * 0.70), (x, y + t * 0.3, back + more),
                      (x, y - t * 0.3, back + more), (x, y - t, front + long * 0.70), (x, y - t, front + long * 0.22), (x, y - t * 0.75, front + long * 0.07)])
    from ..room_model import outwards
    return outwards(sh.from_faces(*sh._skin(np.array(rings))))


def _between(a, b, t):
    return tuple(np.array(a) + (np.array(b) - np.array(a)) * t)


_ROOT, _TIP = (1.5, 1.62, -0.9, 4.1, 0.42), (5.5, 1.42, 2.5, 4.7, 0.17)


def _band(z0, z1, over=0.02, deep=0.06, keep=None):
    """A plate of paint around the hull, from a z to another."""
    made = _loft(_BODY, over, 4 if z1 - z0 > 0.5 else 2, 40, z0, z1)
    if sh.is_fine():
        made = made - _loft(_BODY, -deep, 8, 40, z0 - 0.3 if z0 > -6.5 else -6.9, z1 + 0.3)
    return made & keep if keep else made


def courier(_only=()):
    """A fast ship for two, 13 metres long, with a wing on each side. Its engines, its canopy and its paint are apart."""
    m = Piece()
    m.part("hull", share=1.0)
    body = _loft(_BODY)
    cuts = []
    if sh.is_fine():
        # The lines between its plates.
        thin = _loft(_BODY, -0.03, 24, 40, -6.9, 5.85)
        for z in (-5.3, -3.95, -1.9, 0.35, 2.3, 4.4):
            cuts.append(sh.box(5, 4, 0.035, at=(0, 1.8, z)) - thin)
        cuts.append(sh.box(0.035, 1, 6.0, at=(0, 3.1, 2.6)) - thin)
        for s in (-1, 1):
            cuts.append(sh.box(0.035, 1, 6.0, at=(s * 0.98, 2.9, 2.9)) - thin)
    m.add(body - cuts if cuts else body, "white")
    m.add(_loft(_BODY, -0.07, 10, 40, -6.8, 5.99), "slate")
    # Its keel, dark, that hides what goes under.
    m.add(_loft(_BODY, 0.015, 14, 40, -5.9, 5.4) & sh.box(4, 0.4, 12, at=(0, 0.93, -0.4)), "slate")
    m.part("side", twin=True, share=1.0)
    m.fine(lambda: [cube(0.5, 0.85, 2.72 - 0.05 * k, 2.86 - 0.05 * k, z, z + 0.1, 0) for k, z in enumerate((1.0, 1.25, 1.5))], "gun")
    # The mouth beside the cockpit.
    mouth = hull([(1.34, 1.08, -1.55), (2.04, 1.28, -1.2), (2.04, 1.94, -1.2), (1.34, 2.1, -1.55), (1.34, 1.02, 1.5), (1.86, 1.24, 1.5), (1.86, 1.96, 1.5), (1.34, 2.12, 1.5)])
    m.add(mouth, "white")
    m.add(hull([(1.52, 1.2, -1.58), (1.95, 1.38, -1.27), (1.95, 1.82, -1.27), (1.52, 1.92, -1.58), (1.52, 1.2, -1.2), (1.95, 1.38, -1.2), (1.95, 1.82, -1.2), (1.52, 1.92, -1.2)]), "ink")
    m.fine(lambda: [hull([(1.56 + d, 1.3 + 0.13 * k, -1.60 + d * 0.77), (1.9, 1.3 + 0.13 * k, -1.33), (1.9, 1.34 + 0.13 * k, -1.33), (1.56 + d, 1.34 + 0.13 * k, -1.60 + d * 0.77)] +
                         [(1.56 + d, 1.3 + 0.13 * k, -1.5), (1.9, 1.3 + 0.13 * k, -1.2), (1.9, 1.34 + 0.13 * k, -1.2), (1.56 + d, 1.34 + 0.13 * k, -1.5)]) for k in range(4) for d in (0.0,)], "gun")
    m.part("wing", twin=True, share=1.05)
    wing = _wing(_ROOT, _TIP)
    if sh.is_fine():
        inner = _wing(_ROOT, _TIP, -0.022)
        wing = wing - [sh.box(0.03, 1, 6, at=(x, 1.5, 2)) - inner for x in (2.9, 4.2)] - [sh.box(3.6, 1, 0.03, at=(3.5, 1.5, 3.5)).turn("y", -4, (3.5, 1.5, 3.5)) - inner]
    m.add(wing, "white")
    # The small fin of its end, and what holds the engine.
    fin = _wing((0.0, 0.0, 0.0, 2.4, 0.17), (1.65, 0.0, 1.5, 2.7, 0.09)).turn("z", 76).move(5.42, 1.40, 2.35)
    m.add(fin, "white")
    m.add(cube(1.45, 2.2, 1.66, 2.3, 1.7, 4.7, 0.08), "slate")
    m.part("legs", twin=True, share=0.9)
    _leg(m, 1.55, 3.4, 1.25, 0.34)
    m.part("nose_leg", share=0.8)
    _leg(m, 0.0, -4.2, 1.2, 0.3)
    m.add(sh.rod((0, 1.36, -6.8), (0, 1.40, -8.1), 0.035, 8), "steel")
    # The spine, between the cockpit and the tail.
    m.part("spine", share=0.9)
    spine = ((0.1, (0.10, 2.94), (0.24, 2.9), (0.38, 2.7), (0.38, 2.5), (0.2, 2.4)), (1.2, (0.12, 3.12), (0.28, 3.04), (0.46, 2.78), (0.46, 2.5), (0.2, 2.4)),
             (3.4, (0.10, 3.08), (0.26, 3.0), (0.44, 2.72), (0.44, 2.5), (0.2, 2.4)), (5.3, (0.06, 2.72), (0.16, 2.66), (0.3, 2.4), (0.3, 2.3), (0.2, 2.2)))
    m.add(_loft(spine, 0, 12, 24), "slate")
    # A line of light along each side.
    m.part("light", twin=True)
    at = np.array([s[0] for s in _BODY])
    mid = np.array([[s[3][0], (s[3][1] + s[4][1]) / 2] for s in _BODY])
    zs = np.linspace(-5.9, -1.75, 7)
    line = sh._smooth(at, mid, zs)
    m.glow([hull([(x0 - 0.05, y0 - 0.035, z0), (x0 + 0.03, y0 - 0.035, z0), (x0 + 0.03, y0 + 0.035, z0), (x0 - 0.05, y0 + 0.035, z0),
                  (x1 - 0.05, y1 - 0.035, z1), (x1 + 0.03, y1 - 0.035, z1), (x1 + 0.03, y1 + 0.035, z1), (x1 - 0.05, y1 + 0.035, z1)])
            for (x0, y0), (x1, y1), z0, z1 in zip(line, line[1:], zs, zs[1:])], CYAN)
    # Its tail: two small throats to turn, and a lamp.
    m.add([sh.lathe([(0.1, 5.8), (0.27, 5.8), (0.33, 6.12), (0.27, 6.12), (0.2, 5.95), (0.1, 5.95)], axis="z", around=20, at=(0.46, 1.78, 0))], "copper")
    m.glow(cube(0, 0.5, 1.37, 1.43, 5.95, 6.01, 0), AMBER)
    return m


def _leg(m, x, z, top, foot):
    """A strut with its pad."""
    m.add(sh.rod((x, top, z), (x, 0.55, z), 0.15, 14), "slate")
    m.add(sh.rod((x, 0.6, z), (x, 0.15, z), 0.095, 12), "steel")
    m.add(sh.rod((x, top * 0.95, z + 0.75), (x, 0.5, z + 0.05), 0.065, 8), "gun")
    m.add(hull([(x - foot, 0, z - foot * 1.3), (x + foot, 0, z - foot * 1.3), (x + foot, 0, z + foot * 1.3), (x - foot, 0, z + foot * 1.3),
                (x - foot * 0.5, 0.24, z - foot * 0.7), (x + foot * 0.5, 0.24, z - foot * 0.7), (x + foot * 0.5, 0.24, z + foot * 0.7), (x - foot * 0.5, 0.24, z + foot * 0.7)]), "rubber")


def _livery(coat):
    m = Piece()
    m.part("hull", share=0.9)
    m.add(_band(-6.85, -5.45), coat)
    m.add(_band(2.45, 4.25, keep=sh.box(6, 2.2, 9, at=(0, 2.9, 0))), coat)
    m.add(_band(2.15, 2.3, keep=sh.box(6, 2.2, 9, at=(0, 2.9, 0))), coat)
    m.part("wing", twin=True, share=0.9)
    m.add(_wing(_between(_ROOT, _TIP, 0.70), _between(_ROOT, _TIP, 1.004), 0.018), coat)
    m.add(_wing(_between(_ROOT, _TIP, 0.62), _between(_ROOT, _TIP, 0.655), 0.018), coat)
    a, b = (0.0, 0.0, 0.0, 2.4, 0.17), (1.65, 0.0, 1.5, 2.7, 0.09)
    m.add(_wing(_between(a, b, 0.55), _between(a, b, 1.01), 0.015).turn("z", 76).move(5.42, 1.40, 2.35), coat)
    return m


def livery_azure(_only=()):
    return _livery("azure")


def livery_honey(_only=()):
    return _livery("honey")


def canopy(_only=()):
    """The glass of its cockpit. src/levels/hangar.gd turns it to open."""
    m = Piece()
    m.part("glass", share=1.0)
    stations = tuple((z, (half * 0.25, high), (half * 0.62, low + (high - low) * 0.84), (half * 0.9, low + (high - low) * 0.45), (half, low - 0.12), (half * 0.5, low - 0.13))
                     for z, half, low, high in ((-5.0, 0.28, 1.96, 2.04), (-4.2, 0.60, 2.08, 2.52), (-3.0, 0.76, 2.30, 2.98), (-1.8, 0.78, 2.48, 3.10), (-0.7, 0.70, 2.64, 3.0), (0.25, 0.50, 2.72, 2.84)))
    m.add(_loft(stations, 0, 14, 28), "glass")
    for z0, z1 in ((-3.08, -2.94), (-0.85, -0.66)):
        m.add(_loft(stations, 0.035, 2, 28, z0, z1), "slate")
    m.add(_loft(stations, 0.02, 14, 28, -4.95, 0.22) & sh.box(3, 0.24, 7, at=(0, 2.0, -2.4)).turn("x", -8.5, (0, 2.0, -4.6)), "slate")
    return m


_R, _L = 0.80, 5.6


def nacelle(_only=()):
    """An engine along z: it takes the air at 0 and throws it 5.6 metres behind."""
    m = Piece()
    r, l = _R, _L
    turned = lambda p, n=36: sh.lathe(p, axis="z", around=n)
    m.part("cover", share=1.05)
    m.add(turned([(r * 0.80, 0.16), (r * 0.86, 0.02), (r * 0.94, 0.02), (r, 0.22), (r, l * 0.335), (r * 0.8, l * 0.335)]), "white")
    m.add(turned([(r * 0.6, l * 0.33), (r * 0.965, l * 0.33), (r * 0.965, l * 0.47), (r * 0.6, l * 0.47)]), "slate")
    m.add(turned([(r * 0.8, l * 0.465), (r, l * 0.465), (r, l * 0.67), (r * 0.93, l * 0.715), (r * 0.8, l * 0.715)]), "white")
    m.fine(lambda: [turned([(r * 0.98, z), (r * 1.008, z), (r * 1.008, z + 0.04), (r * 0.98, z + 0.04)]) for z in (0.62, 1.3, l * 0.6)], "slate")
    m.fine(lambda: [cube(x - 0.1, x + 0.1, y - 0.1, y + 0.1, l * 0.5, l * 0.57, 0.02) for x, y in sh.around(4, r * 0.95, 45)], "gun")
    # Its throat, without its covers.
    m.part("throat", share=1.1)
    m.add(turned([(r * 0.5, l * 0.71), (r * 0.9, l * 0.71), (r * 0.9, l * 0.80), (r * 0.5, l * 0.80)]), "gun")
    m.add([turned([(r * 0.6, l * t), (r * 0.935, l * t), (r * 0.935, l * t + 0.13), (r * 0.6, l * t + 0.13)]) for t in (0.735, 0.775)], "copper")
    m.add(turned([(r * 0.55, l * 0.79), (r * 0.80, l * 0.80), (r * 0.76, l * 0.86), (r * 0.9, l), (r * 0.80, l), (r * 0.62, l * 0.89), (r * 0.5, l * 0.88)]), "slate")
    m.fine(lambda: [turned([(r * 0.86, l * 0.965), (r * 0.91, l * 0.965), (r * 0.91, l * 0.985), (r * 0.86, l * 0.985)])], "copper")
    # The fan of its mouth.
    m.part("mouth", share=1.0)
    m.add(turned([(0, 0.55), (r * 0.84, 0.55), (r * 0.84, 0.62), (0, 0.62)]), "ink")
    m.add(turned([(0, -0.02), (r * 0.08, 0.02), (r * 0.2, 0.22), (r * 0.26, 0.56), (0, 0.56)], 20), "honey")
    blades = []
    for a in np.arange(10) * np.pi / 5:
        c, s = np.cos(a), np.sin(a)
        at = lambda rr, t, z: (c * rr - s * t, s * rr + c * t, z)
        blades.append(hull([at(r * 0.2, -0.1, 0.3), at(r * 0.82, -0.17, 0.22), at(r * 0.82, 0.19, 0.46), at(r * 0.2, 0.09, 0.44), at(r * 0.2, -0.1, 0.34), at(r * 0.82, -0.17, 0.26), at(r * 0.82, 0.19, 0.50), at(r * 0.2, 0.09, 0.48)]))
    m.add(blades, "steel")
    return m


def _of_nacelle(coat):
    m = Piece()
    m.part("band", share=0.8)
    m.add([sh.lathe([(_R * 0.9, _L * a), (_R * 1.02, _L * a), (_R * 1.02, _L * b), (_R * 0.9, _L * b)], axis="z", around=36) for a, b in ((0.345, 0.41), (0.425, 0.455))], coat)
    return m


def band_azure(_only=()):
    return _of_nacelle("azure")


def band_honey(_only=()):
    return _of_nacelle("honey")


#: The belly of the hauler: everybody passes under it. And its feet.
BELLY, FEET, FOOT = 4.4, ((4.3, -4.6), (4.3, 4.9)), 0.75


def hauler(_only=()):
    """The one that brings the cargo: a body like a house on four legs, so high that one goes under it. Its engines are apart."""
    m = Piece()
    b = BELLY
    section = lambda w, top, low, c: [(0, low), (w - c * 0.8, low), (w, low + c * 0.7), (w, top - c), (w - c, top), (0, top)]
    m.part("body", twin=True, share=0.85)
    # Its ribs are seen, and between them there are plates.
    m.add(sh.prism(section(3.14, b + 3.58, b + 0.1, 1.0), -4.9, 6.6, "z"), "slate")
    for z0, z1, coat in ((-4.8, -3.05, "white"), (-2.85, -1.55, "honey"), (-1.35, 0.55, "white"), (0.75, 2.65, "white"), (2.85, 4.15, "honey"), (4.35, 6.1, "white")):
        m.add(sh.prism(section(3.3, b + 3.72, b + 0.02, 1.05), z0, z1, "z") - sh.prism(section(3.1, b + 3.5, b + 0.3, 1.0) + [(-1, b + 3.5), (-1, b + 0.3)], z0 - 1, z1 + 1, "z")
              if sh.is_fine() else sh.prism(section(3.3, b + 3.72, b + 0.02, 1.05), z0, z1, "z"), coat)
    m.fine(lambda: bolts([(3.3, y, z) for y in (b + 1.0, b + 2.5) for z in (-4.6, -3.25, -2.7, -1.7, -1.2, 0.4, 0.9, 2.5, 3.0, 4.0, 4.5, 5.95)], (1, 0, 0), 0.06), "gun")
    m.fine(lambda: [cube(3.27, 3.33, b + 1.2, b + 2.3, z, z + 0.08, 0) for z in np.arange(-1.0, 0.3, 0.22)], "slate")
    m.glow([cube(3.28, 3.33, b + 1.68, b + 1.78, z0, z1, 0) for z0, z1 in ((-4.7, -3.1), (0.85, 2.55), (4.45, 6.0))], CYAN)
    # The back: the door of the cargo, and two lamps.
    m.part("back", twin=True, share=0.9)
    m.add(cube(0, 2.25, b + 0.5, b + 3.0, 6.55, 6.78, 0.05), "honey")
    m.add([cube(0, 2.05, b + 0.65 + 0.58 * k, b + 1.13 + 0.58 * k, 6.7, 6.86, 0.03) for k in range(4)], "slate")
    m.glow(cube(2.45, 2.85, b + 2.2, b + 2.9, 6.55, 6.66, 0), AMBER)
    # Its cabin, that looks down.
    m.part("cabin", twin=True, share=1.1)
    rows = ((-8.75, 0.95, 1.3, 1.55, 0.9, 0.4), (-8.15, 1.4, 1.95, 2.0, 1.35, 0.22), (-7.0, 1.6, 2.4, 3.1, 2.3, 0.08), (-4.7, 1.65, 2.5, 3.3, 2.6, 0.05))
    for (z0, t0, w0, h0, s0, l0), (z1, t1, w1, h1, s1, l1) in zip(rows, rows[1:]):
        m.add(_half([(z0, t0, w0, b + h0, b + s0, b + l0), (z1, t1, w1, b + h1, b + s1, b + l1)]), "white")
    (z0, t0, _, h0, _, _), (z1, t1, _, h1, _, _) = rows[1], rows[2]
    lean = lambda x, t, over: (x, b + h0 + (h1 - h0) * t + over, z0 + (z1 - z0) * t - over)
    m.add(hull([lean(0.07, 0.08, 0.0), lean(t0 - 0.08, 0.08, 0.0), lean(t1 - 0.14, 0.92, 0.0), lean(0.07, 0.92, 0.0),
                lean(0.07, 0.08, 0.06), lean(t0 - 0.08, 0.08, 0.06), lean(t1 - 0.14, 0.92, 0.06), lean(0.07, 0.92, 0.06)]), "glass")
    m.add(hull([(0.0, b + 1.62, -8.55), (1.02, b + 1.62, -8.62), (1.34, b + 1.98, -8.2), (0.0, b + 1.98, -8.2), (0.0, b + 1.72, -8.74), (1.0, b + 1.72, -8.74), (1.36, b + 2.06, -8.28), (0.0, b + 2.06, -8.28)]), "honey")
# The window of its side, flat on it.
    beside = lambda t, y, over: (rows[1][2] + (rows[2][2] - rows[1][2]) * t + over, b + y, z0 + (z1 - z0) * t)
    m.add(hull([beside(t, y, over) for over in (-0.05, 0.03) for t, y in ((0.12, 0.98), (0.9, 1.1), (0.9, 2.05), (0.12, 1.28))]), "glass")
    m.glow(cube(0.3, 0.86, b + 0.72, b + 0.96, -8.82, -8.7, 0), WHITE)
    # On its back: tanks, and what feeds them.
    m.part("tanks", twin=True, share=0.85)
    m.add(sh.lathe([(0, -1.7), (0.5, -1.6), (0.72, -1.2), (0.72, 1.7), (0.5, 2.1), (0, 2.2)], axis="z", around=24, at=(1.05, b + 4.05, 0.0)), "pearl")
    m.add([sh.lathe([(0.6, z), (0.77, z), (0.77, z + 0.2), (0.6, z + 0.2)], axis="z", around=24, at=(1.05, b + 4.05, 0.0)) for z in (-0.9, 1.2)], "honey")
    m.add(cube(0, 1.9, b + 3.6, b + 4.3, 3.3, 5.9, 0.15), "slate")
    m.fine(lambda: [cube(0.2, 1.7, b + 4.25, b + 4.34, z, z + 0.16, 0.02) for z in (3.6, 4.0, 4.4, 4.8, 5.2)], "gun")
    # Its belly is seen by all that go under it: a frame, lamps for who works there and a hatch.
    m.part("belly", twin=True, share=1.15)
    m.add(cube(1.72, 2.1, b - 0.16, b + 0.1, -4.7, 6.0, 0.03), "honey")
    m.add([cube(0, 1.75, b - 0.1, b + 0.1, z - 0.3, z + 0.3, 0.02) for z in (-3.9, -0.9, 2.1, 5.2)], "slate")
    m.glow([cube(0.1, 1.4, b - 0.12, b - 0.07, z - 0.14, z + 0.14, 0) for z in (-3.9, -0.9, 2.1, 5.2)], WARM)
    m.add(cube(0, 1.5, b - 0.03, b + 0.05, 2.7, 4.6, 0.02), "azure")
    m.fine(lambda: [cube(0.1, 1.4, b - 0.05, b, z, z + 0.06, 0) for z in (3.0, 3.6, 4.2)], "slate")
    m.add([sh.tube([(x, b - 0.05, -3.5), (x, b - 0.05, 1.7)], 0.075, 10) for x in (0.35, 0.62)], "copper")
    return m


def _half(stations):
    """Half of a body without its inner side: z, half of its top, half of its width, and the heights of its top, its shoulder and its floor."""
    rings = [[(0, low, z), (w * 0.72, low, z), (w, low + min(0.6, 0.5 * (shoulder - low)), z), (w, shoulder, z), (t, top, z), (0, top, z)]
             for z, t, w, top, shoulder, low in stations]
    from ..room_model import outwards
    return outwards(sh.from_faces(*sh._skin(np.array(rings, float))))


def pod(_only=()):
    """Of the hauler: one of its legs, with the engine that looks down and the arm to the body, which is towards -x. Its foot is at the origin."""
    m = Piece()
    b = BELLY
    m.part("arm", share=0.9)
    m.add(side([(-0.8, b + 1.3), (-0.5, b + 0.95), (0.5, b + 0.95), (0.8, b + 1.3), (0.8, b + 1.9), (0.5, b + 2.25), (-0.5, b + 2.25), (-0.8, b + 1.9)], -1.35, 0.9), "white")
    m.add(side([(-0.86, b + 1.35), (-0.55, b + 0.9), (0.55, b + 0.9), (0.86, b + 1.35), (0.86, b + 1.85), (0.55, b + 2.31), (-0.55, b + 2.31), (-0.86, b + 1.85)], -0.95, -0.6), "honey")
    m.part("leg", share=1.0)
    m.add(cube(-0.38, 0.38, 2.6, b + 1.2, -0.38, 0.38, 0.06), "slate")
    m.add(cube(-0.5, 0.5, 2.25, 2.7, -0.5, 0.5, 0.05), "azure")
    m.add(cube(-0.3, 0.3, 1.2, 2.3, -0.3, 0.3, 0.05), "slate")
    m.add(cube(-0.2, 0.2, 0.3, 1.3, -0.2, 0.2, 0.03), "steel")
    m.add([sh.rod((0, 2.45, s * 0.48), (0, 0.5, s * 0.5), 0.075, 10) for s in (-1, 1)], "steel")
    f = FOOT
    m.add(hull([(-f, 0, -f), (f, 0, -f), (f, 0, f), (-f, 0, f), (-f, 0.2, -f), (f, 0.2, -f), (f, 0.2, f), (-f, 0.2, f)]), "rubber")
    m.add(hull([(-f, 0.2, -f), (f, 0.2, -f), (f, 0.2, f), (-f, 0.2, f), (-f * 0.5, 0.55, -f * 0.5), (f * 0.5, 0.55, -f * 0.5), (f * 0.5, 0.55, f * 0.5), (-f * 0.5, 0.55, f * 0.5)]), "white")
    m.glow([cube(-0.06, 0.06, 2.8, 3.9, s * 0.38 - 0.02, s * 0.38 + 0.02, 0) for s in (-1, 1)], CYAN)
    return m


def steps(_only=()):
    """A stair on wheels, that goes up towards -z."""
    m = Piece()
    m.part("steps", share=1.0)
    m.add([cube(-0.52, 0.52, 0.28 * i + 0.2, 0.28 * i + 0.30, 1.2 - 0.42 * i, 1.68 - 0.42 * i, 0.02) for i in range(6)], "slate")
    m.add(cube(-0.6, 0.6, 1.90, 2.02, -1.9, -0.85, 0.02), "slate")
    m.part("side", twin=True)
    x = 0.58
    m.add(side([(1.85, 0.12), (1.85, 0.34), (-0.8, 2.02), (-1.95, 2.02), (-1.95, 1.84), (-0.9, 1.84), (1.5, 0.12)], x - 0.05, x + 0.05), "white")
    m.add([cube(x - 0.05, x + 0.05, 0.12, 1.9, -1.9, -1.78, 0), cube(x - 0.05, x + 0.05, 0.1, 0.22, -1.9, 1.8, 0)], "white")
    m.add(sh.tube([(x, 0.25, 1.6), (x, 1.2, 1.55), (x, 2.9, -0.95), (x, 2.9, -1.85)], 0.04, 8), "steel")
    m.add([cube(x - 0.03, x + 0.03, y, 2.9 - d, z - 0.03, z + 0.03, 0) for y, d, z in ((2.0, 0, -1.8), (2.0, 0.0, -1.0), (1.1, 0.85, 0.3))], "steel")
    m.add([sh.drum(0.17, x + 0.02, x + 0.13, axis="x", around=16, at=(0, 0.17, z)) for z in (-1.6, 1.5)], "rubber")
    return m


def stand(_only=()):
    """What carries an engine that is out of its ship, on wheels: its axis is 1.55 metres high."""
    m = Piece()
    m.part("stand", twin=True)
    for z in (-1.7, 1.5):
        m.add(slant([(0, 0.25), (1.05, 0.25), (1.05, 0.5), (0.82, 1.2), (0.62, 1.05), (0.42, 0.85), (0, 0.72)], z - 0.17, z + 0.17), "slate")
        m.add(sh.drum(0.23, 0.86, 1.08, axis="x", around=18, at=(0, 0.23, z)), "rubber")
        m.add(sh.drum(0.12, 0.9, 1.1, axis="x", around=14, at=(0, 0.23, z)), "azure")
    m.add(cube(0.5, 0.68, 0.28, 0.48, -2.3, 2.2, 0.02), "azure")
    return m
