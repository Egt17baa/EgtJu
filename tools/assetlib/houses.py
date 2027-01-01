"""The houses of the plaza: modules of the station that people have painted, planted and made theirs.

Each one stands on y = 0 and looks at +Z, with its front on z = 0 and its door in x = 0 unless told otherwise."""
import numpy as np

from . import kits
from .gltf import scaling, translation
from .outlines import faces, loft, prism, slab, tube
from .pieces import placed, tinted
from .plants import Leaves, pot
from .village import MATERIALS, STUCCO_METRES, TIMBER_METRES

METRES = STUCCO_METRES
FRAME, DARK, EDGE, LINE, BULB, BRASS, WARM, SOFT = ("metal_white", "metal_dark", "stone_edge", "eave_line", "bulb", "metal_brass", "window_warm",
                                                    "window_soft")
#: Of the windows with nobody behind.
DIM, CURTAIN = "window_dim", "curtain"
#: And of the only one where somebody has left the light on: the glass and its curtains.
HOME = "home_warm", "home_soft"
DOOR_WIDE, DOOR_HIGH, FLOOR_HIGH = 1.7, 2.7, 3.3
#: The pieces that Blender models for them: tools/blender/things/street.py.
STREET = "street"


def piece(title, matrix=None, color=None, tag=""):
    """One of them. color: of what is plain in it, the name of one of the materials of village.py."""
    parts = kits.piece(STREET, title, matrix, tag)
    if color is None:
        return parts
    # Its texture is not all white.
    return tinted(parts, np.array(MATERIALS[color][1]["color"]) ** 2.2 / 0.84 ** 2.2)


def quad(material, x0, y0, x1, y1, z, metres=METRES):
    """An upright rectangle that looks at +Z."""
    return faces(material, [[(x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z)]], metres)


def wall(material, x0, x1, y0, y1, holes, z=0.0, metres=METRES, most=2.4):
    """A front with openings: (x0, y0, x1, y1) of each one."""
    def cuts(a, b, inner):
        marks = sorted({a, b, *(v for v in inner if a < v < b)})
        return np.concatenate([np.linspace(p, q, max(int(np.ceil((q - p) / most)), 1), endpoint=False) for p, q in zip(marks, marks[1:])] + [[b]])
    xs, ys = cuts(x0, x1, [v for h in holes for v in (h[0], h[2])]), cuts(y0, y1, [v for h in holes for v in (h[1], h[3])])
    cells = []
    for a, b in zip(xs, xs[1:]):
        for c, d in zip(ys, ys[1:]):
            x, y = (a + b) / 2, (c + d) / 2
            if not any(h[0] < x < h[2] and h[1] < y < h[3] for h in holes):
                cells.append([(a, c, z), (b, c, z), (b, d, z), (a, d, z)])
    return faces(material, cells, metres)


def reveal(material, x0, y0, x1, y1, z, deep, sill=True):
    """The thickness of the wall around an opening."""
    back = z - deep
    sides = [[(x0, y0, z), (x0, y1, z), (x0, y1, back), (x0, y0, back)], [(x1, y0, z), (x1, y0, back), (x1, y1, back), (x1, y1, z)],
             [(x0, y1, z), (x1, y1, z), (x1, y1, back), (x0, y1, back)]]
    if sill:
        sides.append([(x0, y0, z), (x0, y0, back), (x1, y0, back), (x1, y0, z)])
    return faces(material, [side[::-1] for side in sides], METRES)


def window(x0, y0, x1, y1, z=0.0, lit=DIM, lamp="", curtain=True):
    """A window, and what is behind: the light of the room. lamp: somebody's light over it, as something of its own with that behind
    its materials."""
    wide, high, back = x1 - x0, y1 - y0, z - 0.26
    title, size = ("tall", (1.24, 2.18)) if high > 2.0 else ("upper", (1.24, 1.45)) if wide < 1.5 else ("window", (2.1, 1.5))
    parts = piece(title, translation((x0 + x1) / 2, y0, z) @ scaling(wide / size[0], high / size[1], 1.0))
    parts.append(quad(lit, x0, y0, x1, y1, back))
    if lamp:
        side = min(wide * 0.2, 0.4)
        parts += [quad(HOME[0] + lamp, x0 + side, y0, x1 - side, y1 - 0.24, back + 0.01), quad(HOME[1] + lamp, x0, y1 - 0.24, x1, y1, back + 0.052)]
        parts += [quad(HOME[1] + lamp, a, y0, b, y1 - 0.24, back + 0.045) for a, b in ((x0, x0 + side), (x1 - side, x1))]
    return parts


def round_window(x, y, radius, z=0.0, lit=DIM, sides=20):
    """Like the ones of a ship."""
    a = np.arange(sides + 1) / sides * 2 * np.pi
    ring = lambda r, h: np.c_[x + np.cos(a) * r, y + np.sin(a) * r, np.full(sides + 1, h)]
    parts = [faces(lit, [ring(radius, z + 0.04)[:-1]], METRES)]
    outline = [(radius, 0.04), (radius, 0.16), (radius + 0.13, 0.16), (radius + 0.17, 0.0)]
    for (r0, h0), (r1, h1) in zip(outline, outline[1:]):
        p, q = ring(r0, z + h0), ring(r1, z + h1)
        parts.append(faces(FRAME, [[p[i], q[i], q[i + 1], p[i + 1]] for i in range(sides)], METRES))
    for turned in (0, 1):
        half = (0.02, radius) if turned else (radius, 0.02)
        parts += slab(DARK, (x - half[0], y - half[1], z + 0.05), (x + half[0], y + half[1], z + 0.09), METRES)
    return parts


#: The strokes of a figure 1 wide and 1.8 high, from corner to corner, and which ones each figure has.
STROKES = {"a": ((0, 1.56), (1, 1.8)), "g": ((0, 0.78), (1, 1.02)), "d": ((0, 0), (1, 0.24)), "f": ((0, 0.9), (0.24, 1.8)), "e": ((0, 0), (0.24, 0.9)),
           "b": ((0.76, 0.9), (1, 1.8)), "c": ((0.76, 0), (1, 0.9))}
FIGURES = ("abcdef", "bc", "abged", "abgcd", "fgbc", "afgcd", "afgedc", "abc", "abcdefg", "abcfgd")


def digits(text, x, y, z, size, material=DARK):
    """A number on a wall that looks at +Z, around x and from y upwards."""
    quads, left = [], x - (len(text) * 1.35 - 0.35) * size / 2
    for i, figure in enumerate(text):
        for key in FIGURES[int(figure)]:
            (a, b), (c, d) = STROKES[key]
            quads.append([(left + (i * 1.35 + u) * size, y + v * size, z) for u, v in ((a, b), (c, b), (c, d), (a, d))])
    return faces(material, quads, METRES)


def door(x, color, z=0.0, number=None, lamp=1, mat="cloth_teal", leaf="", tag=""):
    """leaf: what is said behind the materials of the leaf that opens, so that it is something of its own.
    tag: the same for its number."""
    half, high, deep = DOOR_WIDE / 2, DOOR_HIGH, 0.34
    parts = piece("frame", translation(x, 0, z))
    # The line of light, in the groove of its frame.
    a, b, front = 0.145, 0.205, z + 0.062
    for side in (-1, 1):
        p, q = sorted((x + side * (half + a), x + side * (half + b)))
        parts.append(quad(LINE, p, 0, q, high + b, front))
    parts.append(quad(LINE, x - half - a, high + a, x + half + a, high + b, front))
    parts += piece("door", translation(x, 0, z - deep), color, leaf)
    parts += slab(mat, (x - 0.6, 0.0, z + 0.44), (x + 0.6, 0.03, z + 1.14), METRES)
    if lamp:
        at = x + lamp * (half + 0.62)
        parts += piece("lantern", translation(at, 2.3, z))
        parts += slab(BULB, (at - 0.07, 2.16, z + 0.18), (at + 0.07, 2.38, z + 0.32), METRES, 0.03)
    if number is not None:
        at = x - (lamp or 1) * (half + 0.62)
        parts += slab(FRAME + tag, (at - 0.27, 1.70, z), (at + 0.27, 2.12, z + 0.04), METRES)
        parts.append(digits(number, at, 1.77, z + 0.045, 0.15, DARK + tag))
    return parts


def awning(x0, x1, y, out, colors, z=0.0, drop=0.55):
    """Striped cloth over a window or a shop."""
    count = max(int(round((x1 - x0) / 0.36)), 2)
    wide, parts = (x1 - x0) / count, []
    for i in range(count):
        parts += piece("awning", translation(x0 + (i + 0.5) * wide, y, z) @ scaling(wide / 0.36, drop / 0.5, out / 1.1), colors[i % len(colors)])
    for x in (x0 + 0.05, x1 - 0.05):
        parts.append(tube(DARK, [(x, y - drop - 0.05, z), (x, y - drop, z + out - 0.03)], 0.02, 5))
    return parts


def flower_box(leaves, x0, x1, y, kinds, z=0.0, material="planks"):
    """Under a window."""
    parts = slab(material, (x0, y - 0.3, z + 0.02), (x1, y, z + 0.36), TIMBER_METRES)
    count = int((x1 - x0) * 5)
    for i in range(count):
        leaves.tuft(kinds[i % len(kinds)], (x0 + (x1 - x0) * (i + 0.5) / count, y - 0.06, z + 0.2), leaves.rng.uniform(0.34, 0.46), 0.15)
    return parts


def balcony(leaves, x0, x1, y, out=1.15, kinds=("ivy",), z=0.0, plants=10):
    """With a rail and something that hangs from it."""
    parts = slab(FRAME, (x0, y - 0.22, z), (x1, y, z + out), METRES, 0.04)
    parts.append(faces(LINE, [[(x0 + 0.15, y - 0.225, z + out - 0.16), (x0 + 0.15, y - 0.225, z + out - 0.24), (x1 - 0.15, y - 0.225, z + out - 0.24),
                               (x1 - 0.15, y - 0.225, z + out - 0.16)]], METRES))
    count = max(int(round((x1 - x0) / 1.05)), 1)
    step = (x1 - x0 - 0.1) / count
    for i in range(count):
        parts += piece("rail", translation(x0 + 0.05 + step * (i + 0.5), y, z + out - 0.06) @ scaling(step, 1.0, 1.0))
    for side, x in ((-1, x0 + 0.06), (1, x1 - 0.06)):
        # The sides, with nothing that hangs from them.
        parts.append(tube(DARK, [(x, y + 1.0, z), (x, y + 1.0, z + out - 0.05)], 0.03, 5))
        for t in np.linspace(0.12, 0.88, 6):
            parts.append(tube(DARK, [(x, y, z + (out - 0.05) * t), (x, y + 1.0, z + (out - 0.05) * t)], 0.012, 3))
    for i in range(count * 5):
        at = x0 + 0.1 + (x1 - x0 - 0.2) * (i + 0.5) / (count * 5)
        leaves.tuft(("bell", "marigold", "herb", "poppy", "daisy")[i % 5], (at, y + 0.84, z + out + 0.09), leaves.rng.uniform(0.36, 0.5), 0.1)
    for i in range(plants // 2):
        # Some of it hangs over the edge of its pot.
        at = x0 + (x1 - x0) * (i + 0.5) / (plants // 2)
        leaves.climber(kinds[i % len(kinds)], (at - 0.3, y + 0.2, z + out + 0.16), (0.6, 0, 0), (0, 0.6, 0), np.array([0, 0, 1.0]), 2, 0.5, 0.1)
    return parts


def body(color, wide, high, deep, holes, plinth=EDGE, base=0.42, side_color=None):
    """The box of a house: its front with openings, its sides, its base and the frame of the station that holds it."""
    half = wide / 2
    parts = [wall(color, -half, half, base, high, holes)]
    gaps = [h for h in holes if h[1] < base]
    parts.append(wall(plinth, -half, half, 0, base, gaps, 0.07))
    for side in (-1, 1):
        x = side * half
        quads = [(x, 0, 0), (x, 0, -deep), (x, high, -deep), (x, high, 0)]
        parts.append(faces(side_color or color, [quads if side > 0 else quads[::-1]], METRES))
        # The posts of the frame, with their edges cut.
        a, b = sorted((x - side * 0.34, x + side * 0.1))
        parts += slab(FRAME, (a, 0, -0.25), (b, high + 0.12, 0.17), METRES, 0.07)
        parts += slab(DARK, (a - 0.03, 0, -0.25), (b + 0.03, 0.3, 0.21), METRES, 0.05)
    x_gaps = [-half + 0.34] + [v for h in sorted(gaps) for v in (h[0], h[2])] + [half - 0.34]
    for a, b in zip(x_gaps[::2], x_gaps[1::2]):
        parts.append(faces(plinth, [[(a, base, 0.07), (b, base, 0.07), (b, base, 0), (a, base, 0)]], METRES))
    return parts


def cornice(wide, y, out=0.3, line=True):
    """The edge under a roof, with its line of light in a groove."""
    half = wide / 2 + 0.14
    outline = [(0, -0.2), (out * 0.55, -0.2), (out, 0.02), (out, 0.10), (out - 0.05, 0.11), (out - 0.05, 0.17), (out, 0.18), (out, 0.28), (0, 0.28)]
    material = [FRAME, FRAME, FRAME, FRAME, LINE if line else FRAME, FRAME, FRAME, FRAME, FRAME]
    return prism(material, outline, (-half, y, 0), (0, 0, 1), (0, 1, 0), (2 * half, 0, 0), METRES)


def flat_roof(leaves, wide, y, deep, rng, planted=True, things=("tank",)):
    parts, half = cornice(wide, y), wide / 2
    top = y + 0.28
    parts += slab(FRAME, (-half, y, -deep), (half, top, 0.0), METRES)
    if planted:
        for i in range(int(wide * 2.4)):
            x = -half + wide * (i + 0.5) / int(wide * 2.4)
            leaves.tuft(("fern", "herb", "blossom", "grass", "round")[rng.integers(5)], (x, top - 0.05, rng.uniform(-0.5, -0.15)), rng.uniform(0.55, 0.95))
    parts += piece("vent", translation(half - 0.9, top, -0.9))
    for i, thing in enumerate(things):
        x = -half + wide * (i + 0.5) / len(things)
        if thing == "tank":
            a = np.arange(13) / 12 * 2 * np.pi
            ring = lambda r, h: np.c_[x + np.cos(a) * r, np.full(13, top + h), -1.9 + np.sin(a) * r]
            for (r0, h0), (r1, h1) in zip([(0.01, 0.35), (0.75, 0.35), (0.75, 1.7), (0.2, 2.0)], [(0.75, 0.35), (0.75, 1.7), (0.2, 2.0), (0.01, 2.0)]):
                p, q = ring(r0, h0), ring(r1, h1)
                parts.append(faces("glaze", [[p[k + 1], p[k], q[k], q[k + 1]] for k in range(12)], METRES))
            for k in range(4):
                parts += slab(DARK, (x + (-0.6 if k % 2 else 0.5), top, -2.4 + (k // 2) * 0.9), (x + (-0.5 if k % 2 else 0.6), top + 0.4, -2.3 + (k // 2) * 0.9), METRES)
        elif thing == "sun":
            for k in range(3):
                parts += piece("sun", translation(x - 1.05 + k * 1.05, top, -1.3))
        elif thing == "line":
            # Where clothes dry: they are in src/levels/plaza_life.gd.
            for side in (-1, 1):
                parts.append(tube(DARK, [(x + side * 1.7, top, -1.0), (x + side * 1.7, top + 1.75, -1.0)], 0.03, 5))
            parts.append(tube(EDGE, [(x - 1.7, top + 1.7, -1.0), (x, top + 1.6, -1.0), (x + 1.7, top + 1.7, -1.0)], 0.012, 4))
    return parts


def barrel_roof(wide, y, deep, color, lit=True, high=None):
    """Half a cylinder of white metal, with ribs, and a window that fills its front."""
    half = wide / 2
    high = high or half * 0.62
    a = np.linspace(0, np.pi, 14)
    arch = lambda k: np.c_[np.cos(a) * half * k, y + np.sin(a) * high * k]
    outer, parts = arch(1.0), cornice(wide, y, 0.22, False)
    skin = [[(*outer[i], 0.0), (*outer[i], -deep), (*outer[i + 1], -deep), (*outer[i + 1], 0.0)] for i in range(13)]
    parts.append(faces(color, skin, METRES))
    # The front: a rim, a line of light and the window.
    for (k0, z0), (k1, z1), material in (((1.0, 0.0), (1.06, 0.0), FRAME), ((1.06, 0.0), (1.06, 0.34), FRAME), ((1.06, 0.34), (0.97, 0.34), FRAME),
                                         ((0.97, 0.34), (0.955, 0.30), DARK), ((0.955, 0.30), (0.935, 0.30), LINE), ((0.935, 0.30), (0.92, 0.34), DARK),
                                         ((0.92, 0.34), (0.86, 0.34), FRAME), ((0.86, 0.34), (0.86, 0.0), FRAME)):
        p, q = arch(k0), arch(k1)
        quads = [[(*q[i], z1), (*p[i], z0), (*p[i + 1], z0), (*q[i + 1], z1)] for i in range(13)]
        parts.append(_outward(material, quads, (0, y, 0.12), k0 >= 1.0 or z0 != 0.34 or k1 != 0.86))
    # Its two feet, seen from below.
    parts.append(faces(FRAME, [[(side * half * a_, y, z) for a_, z in ((0.86, 0.0), (1.06, 0.0), (1.06, 0.34), (0.86, 0.34))][::side] for side in (1, -1)], METRES))
    inner = arch(0.86)
    foot = half * 0.86 * np.sqrt(1 - (0.27 / (high * 0.86)) ** 2)
    parts.append(faces(WARM if lit else DIM, [[(foot, y + 0.27, 0.0)] + [(*p, 0.0) for p in inner if p[1] > y + 0.28] + [(-foot, y + 0.27, 0.0)]], METRES))
    for t in (np.pi * 0.25, np.pi * 0.5, np.pi * 0.75):
        parts.append(tube(DARK, [(0, y + 0.3, 0.05), (np.cos(t) * half * 0.87, y + np.sin(t) * high * 0.87, 0.05)], 0.045, 5))
    ring = np.array([(np.cos(t) * half * 0.42, y + 0.28 + np.sin(t) * high * 0.42, 0.05) for t in np.linspace(0, np.pi, 11)])
    parts.append(tube(DARK, ring, 0.04, 5))
    for z in (-1.6, -3.4):
        p, q = arch(1.0), arch(1.05)
        parts.append(faces(FRAME, [[(*q[i], z + 0.3), (*q[i], z), (*q[i + 1], z), (*q[i + 1], z + 0.3)] for i in range(13)], METRES))
        parts.append(faces(FRAME, [[(*p[i], z + 0.3), (*q[i], z + 0.3), (*q[i + 1], z + 0.3), (*p[i + 1], z + 0.3)] for i in range(13)], METRES))
    return parts


def _outward(material, quads, center, away):
    """Turns each face so that it looks towards +Z or, if it does not, away from a center or to it."""
    result = []
    for one in quads:
        one = np.asarray(one, float)
        normal = np.cross(one[1] - one[0], one[2] - one[0]) + np.cross(one[2] - one[0], one[3] - one[0])
        if abs(normal[2]) > 1e-6 * np.linalg.norm(normal) + 1e-9:
            good = normal[2] > 0
        else:
            good = ((one.mean(0) - center) @ normal > 0) == away
        result.append(one if good else one[::-1])
    return faces(material, result, METRES)


def gable_roof(wide, y, deep, color, rise=2.0):
    """Two slopes of long tiles, and a round window between them."""
    half, over = wide / 2 + 0.35, 0.45
    parts = [faces(WALL_OF_GABLE[color], [[(-wide / 2, y, 0), (wide / 2, y, 0), (0, y + rise * wide / 2 / half, 0)]], METRES)]
    parts += round_window(0, y + rise * 0.36, min(rise * 0.24, 0.55))
    for side in (-1, 1):
        a, b = np.array([side * half, y - 0.06, 0]), np.array([0, y + rise, 0])
        up = (b - a) / np.linalg.norm(b - a)
        out = np.array([-up[1], up[0], 0]) * (1 if up[0] < 0 else -1) * -1
        out = out if out[1] > 0 else -out
        count = int(np.linalg.norm(b - a) / 0.42)
        for i in range(count):
            p, q = a + (b - a) * i / count, a + (b - a) * (i + 1.12) / count
            lift, low = out * 0.13, out * 0.05
            tile = [p + lift, q + low, q, p]
            ring = lambda z: np.array([v + [0, 0, z] for v in tile])
            parts += loft([ring(over), ring(-deep)], color, METRES, (color, None))
        ends = [a - out * 0.02, b - out * 0.02, b - out * 0.2, a - out * 0.2]
        parts += loft([np.array([v + [0, 0, over - 0.08] for v in ends]), np.array([v + [0, 0, over - 0.16] for v in ends])], FRAME, METRES, (FRAME, FRAME))
    parts += slab(FRAME, (-0.14, y + rise - 0.02, -deep), (0.14, y + rise + 0.17, over + 0.02), METRES, 0.05)
    return parts


#: The wall under each kind of tile.
WALL_OF_GABLE = {"glaze": "stucco_white", "door_blue": "stucco_butter", "clay": "stucco_white"}


def bench(wide=1.75):
    return piece("bench", translation(0, 0, 0.06) @ scaling(wide / 1.75, 1.0, 1.0))


def pots(leaves, places, rng):
    """Flower pots with something in each one: x, z, size and kind."""
    parts = []
    for x, z, size, kind in places:
        material = ("clay", "glaze", "china", "clay")[rng.integers(4)]
        parts += pot((x, 0, z), size, size * 0.85, material)
        if kind == "round":
            leaves.crown("round", (x, size * 0.85 + size * 0.55, z), (size * 0.72,) * 3, 22, size * 0.75)
        else:
            for _ in range(3):
                leaves.tuft(kind, (x + rng.uniform(-0.1, 0.1) * size, size * 0.76, z + rng.uniform(-0.1, 0.1) * size), size * rng.uniform(1.1, 1.5), 0.15)
    return parts


def house(kind, wide, high, deep, color, accent, cloth, seed, number=None, door_at=0.0, floors=1, leaf="", ivy=None, shop=False, lamp=1, plants=True, tag="", lamp_tag=""):
    """A whole house. kind: of its roof. high: of its walls. ivy: which side of the front a climber covers, -1 or 1."""
    rng, leaves = np.random.default_rng(seed), Leaves(seed)
    half, holes, parts = wide / 2, [], []
    gate = (door_at - DOOR_WIDE / 2, 0.0, door_at + DOOR_WIDE / 2, DOOR_HIGH)
    holes.append(gate)
    sides = []
    for a, b in ((-half + 0.75, gate[0] - 1.05), (gate[2] + 1.05, half - 0.75)):
        if b - a > 1.1:
            size = min(b - a, 3.0 if shop else 2.1)
            middle = (a + b) / 2
            sides.append((middle - size / 2, 0.95, middle + size / 2, 2.45))
    holes += sides
    uppers = []
    if floors > 1:
        count = max(int(wide / 2.7), 2)
        for i in range(count):
            x = -half + 0.5 + (wide - 1.0) * (i + 0.5) / count
            tall = kind != "barrel" and abs(x - door_at) < wide / count * 0.55
            uppers.append((x - 0.62, FLOOR_HIGH + (0.12 if tall else 0.85), x + 0.62, FLOOR_HIGH + 2.3, tall))
        holes += [u[:4] for u in uppers]
    parts += body(color, wide, high, deep, holes)
    parts += door(door_at, accent, 0.0, number, lamp, cloth[0], leaf, tag)
    for i, (x0, y0, x1, y1) in enumerate(sides):
        parts += window(x0, y0, x1, y1, lamp=lamp_tag)
        if shop and i == 0 or not shop and rng.random() < 0.45:
            parts += awning(x0 - 0.2, x1 + 0.2, y1 + 0.42, 1.05, cloth)
        if plants:
            parts += flower_box(leaves, x0 - 0.05, x1 + 0.05, y0 - 0.08, (("bell", "marigold"), ("daisy", "lavender"), ("poppy", "daisy"))[rng.integers(3)])
        # Shutters, folded on the wall.
        if not shop:
            for at in (x0 - 0.42, x1 + 0.42):
                parts += piece("shutter", translation(at, y0, 0.0) @ scaling(1.0, (y1 - y0) / 1.5, 1.0), accent)
    if floors > 1:
        # A band of planks between the two floors.
        parts.append(quad("planks", -half + 0.34, FLOOR_HIGH - 0.32, half - 0.34, FLOOR_HIGH - 0.02, 0.05, TIMBER_METRES))
        parts.append(faces("planks", [[(-half + 0.34, FLOOR_HIGH - 0.02, 0.05), (half - 0.34, FLOOR_HIGH - 0.02, 0.05), (half - 0.34, FLOOR_HIGH - 0.02, 0),
                                       (-half + 0.34, FLOOR_HIGH - 0.02, 0)]], TIMBER_METRES))
        dark = rng.integers(len(uppers))
        for i, (x0, y0, x1, y1, _tall) in enumerate(uppers):
            parts += window(x0, y0, x1, y1, lit="pane" if i == dark else DIM)
            if not _tall:
                for at in (x0 - 0.40, x1 + 0.40):
                    parts += piece("shutter", translation(at, y0, 0.0) @ scaling(0.92, (y1 - y0) / 1.5, 1.0), accent)
        tall = [u for u in uppers if u[4]]
        if tall:
            parts += balcony(leaves, tall[0][0] - 0.7, tall[-1][2] + 0.7, FLOOR_HIGH, kinds=("ivy", "blossom"), plants=8)
    if ivy:
        a, b = (-half + 0.1, 0.36 * wide) if ivy < 0 else (half - 0.1 - 0.36 * wide, 0.36 * wide)
        base = lambda u, v: (u if ivy < 0 else 1 - u) < 0.95 - 0.72 * v ** 1.6 + 0.12 * np.sin(v * 19)
        clear = lambda u, v: not any(h[0] - 0.1 < a + u * b < h[2] + 0.1 and h[1] - 0.15 < v * high < h[3] + 0.1 for h in holes)
        leaves.climber("ivy" if seed % 2 else "blossom", (a, 0.15, 0.0), (b, 0, 0), (0, high * 0.98, 0), np.array([0, 0, 1.0]), int(high * 15), 0.62, 0.2,
                       lambda u, v: base(u, v) and clear(u, v))
    if kind == "flat":
        parts += flat_roof(leaves, wide, high, deep, rng, plants, (("tank", "line"), ("sun",), ("line",), ("sun", "tank"))[seed % 4])
    elif kind == "barrel":
        parts += barrel_roof(wide, high, deep, "metal_white", False)
    else:
        parts += gable_roof(wide, high, deep, kind)
    # What there is by the door.
    line = [(gate[0] - 0.75, 0.55, 0.52, "round"), (gate[2] + 0.75, 0.55, 0.52, "round")]
    if rng.random() < 0.7:
        line.append((gate[2] + 1.35, 0.5, 0.36, "daisy"))
    if rng.random() < 0.7:
        line.append((gate[0] - 1.4, 0.48, 0.4, "lavender"))
    if plants:
        parts += pots(leaves, line, rng)
    if len(sides) == 2 and not shop:
        at = sides[rng.integers(2)]
        parts += placed(bench(), translation((at[0] + at[2]) / 2, 0, 0.55))
    # What a house needs: where its water comes down, its letters and its air.
    side = -1 if lamp > 0 else 1
    for y in np.arange(0.3, high - 1.0, 3.0):
        parts += piece("pipe", translation(side * (half - 0.12), y, 0.17) @ scaling(1.0, min(3.0, high - 0.2 - y) / 3.0, 1.0))
    if plants:
        parts += piece("box", translation(door_at - lamp * (DOOR_WIDE / 2 + 0.62), 1.02, 0.0), accent)
        parts += piece("bin", translation(side * (half - 0.25), 0, 0.62))
    if floors > 1 and kind != "flat":
        parts += piece("unit", translation(half - 0.95, high - 0.85, 0.0))
    if leaves.p:
        parts.append(leaves.part())
    return parts

