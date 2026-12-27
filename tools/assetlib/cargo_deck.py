"""The cargo deck: a long nave with its outer wall open to space.

The floor is at y = 0. The dock is at the south end (+Z) and the reactor at the north one, behind a great door that is
closed and that has a reader for tags beside it. The windows are to the east (+X), whole from one rib to the next; the
cargo, to the west. The hall and its containers are made by code (see rooms.py, outlines.py and paint.py)."""
import numpy as np

from . import dock, mesh
from .bake import Emitters
from .gltf import scaling, translation, turn
from .hangar import Ground
from .outlines import lathe, slab, tube
from .paint import HULL_METRES
from .pieces import (DISC, DISC_LIGHT, NEON, add_glowing, backing, box_around, lighter, loose, panel, placed, room_boxes, sheet, size_of,
                     sky_light, wall_light, window_light)
from .rooms import circle, corners, down, facing, line, lid, moulding, plate, rounded, swept, wall

FLOOR_HALF = 30.0
PANORAMA_EYE = (3.0, 3.0, 0.0)
BAY = 19.0
HALF_LENGTH = BAY * 1.5
#: X of the walls and of the glass, and height of the ceiling.
WEST, EAST, CEILING = -13.4, 13.6, 14.2
#: The window goes straight up to the bend of the ribs, and then leans in.
SILL, BEND, WINDOW_TOP, LEAN_X = 0.95, 8.7, 12.7, 9.4
RIBS = (-BAY / 2, BAY / 2)
#: Where the pillars stand, and how high they go before they open in two.
PILLAR_X, FORK = -2.6, 6.0
#: The shelves over the cargo: height of their floor and of their top.
GALLERY, GALLERY_TOP = 6.9, 11.3

IVORY, PETROL, INK, DARK, JOINT = "deck_ivory", "deck_petrol", "deck_ink", "deck_dark", "deck_joint"
YELLOW, TEAL, SKY, CREAM, TIN = "deck_yellow", "deck_teal", "deck_sky", "deck_cream", "deck_tin"
LAMP, WARM, AZURE, GOLD = "deck_lamp", "deck_warm_lamp", "deck_azure", "deck_gold"
FLOOR_PLATE, LANE, GRATE, MARK = "deck_plate", "deck_lane", "deck_grate", "deck_mark"
M = HULL_METRES * 1.4

RESTYLED = {
    "deck_plate": dict(tint=(0.42, 0.52, 0.66), mirror=1.0), "deck_lane": dict(tint=(0.30, 0.38, 0.51), roughness=0.95),
    "deck_grate": dict(tint=(0.36, 0.44, 0.53)), "mid_cargo_box": dict(faded=0.1, used=0.5, tint=(0.95, 1.05, 1.1)),
    NEON: dict(glow=(0.10, 0.55, 1.0), energy=1.2),
}
OWN = {
    **dock.OWN,
    IVORY: ("shell_white", dict(tint=(0.90, 0.85, 0.76), used=0.15)),
    PETROL: ("hull_blue", dict(tint=(0.13, 0.35, 0.43), used=0.25, far_blur=0.0)),
    INK: ("hull_dark", dict(tint=(0.20, 0.28, 0.38), used=0.35, far_blur=0.0)),
    DARK: ("paint_white", dict(color=(0.10, 0.13, 0.17), roughness=0.55)),
    JOINT: ("rubber", dict(color=(0.055, 0.07, 0.09), roughness=0.7)),
    YELLOW: ("coat", dict(tint=(0.93, 0.69, 0.07))),
    TEAL: ("coat", dict(tint=(0.04, 0.42, 0.44))),
    SKY: ("coat", dict(tint=(0.10, 0.30, 0.66))),
    CREAM: ("coat", dict(tint=(0.84, 0.80, 0.72))),
    TIN: ("paint_white", dict(color=(0.58, 0.64, 0.70), roughness=0.3, metallic=1.0)),
    MARK: ("paint_white", dict(color=(0.46, 0.55, 0.64), roughness=0.5)),
    LAMP: ("slope_lamp", dict(glow=(0.92, 0.97, 1.0), energy=1.9, power=3.4)),
    WARM: ("work_lamp", dict(glow=(1.0, 0.78, 0.48), energy=1.9, power=5.0)),
    AZURE: ("slope_lamp", dict(glow=(0.10, 0.55, 1.0), energy=1.8, power=1.0)),
    GOLD: ("slope_lamp", dict(glow=(1.0, 0.66, 0.20), energy=2.4, power=5.0)),
}

#: The edges of what is painted and gets knocked: the same paint, a little lighter and chipped down to the metal.
WORN = {paint: paint + "_worn" for paint in (YELLOW, TEAL, SKY, CREAM)}
for _paint, _worn in WORN.items():
    OWN[_worn] = ("coat", dict(tint=tuple(0.82 * v + 0.14 for v in OWN[_paint][1]["tint"]), normal_scale=1.6, used=1.7))

BLUE, GRAY, OCHRE = ("prop_container2.010",), ("prop_container3.015",), ("prop_container4topbottom.004",)
FRAME = ("prop_container4bare2.005",)
CRATE, TALL, GREEN = ("prop_cargobox5a.019",), ("prop_cargobox3.021",), ("prop_cargobox4.019", "prop_cargobox3lid.020")
#: Scale of the containers between the lanes: the camera sees over them.
SMALL = 0.6
MIDDLE = -6.0
#: The cargo: pieces, x, y, z and the turn in degrees. What stands on another one is not solid. The containers are those of
#: the demo only in their measures: see _container().
COVER = (
    # Along the wall, stacked.
    (BLUE, -11.3, 0, -23.6, 0), (GRAY, -11.3, 0, -16.2, 0), (OCHRE, -11.3, 3.1, -19.6, 0),
    (OCHRE, -11.3, 0, -5.6, 0), (BLUE, -11.3, 0, 4.0, 0), (GRAY, -11.3, 3.1, 3.6, 0),
    (GRAY, -11.3, 0, 16.4, 0), (BLUE, -11.3, 0, 23.4, 0), (OCHRE, -11.3, 3.1, 21.4, 0),
    # Between the two lanes.
    (OCHRE, -2.8, 0, -19.0, 0), (FRAME, -2.8, 0, 0.6, 0), (BLUE, -2.8, 0, 19.0, 0),
    # Low, in front of the windows.
    (CRATE, 5.6, 0, 11.6, 8), (CRATE, 5.6, 0.83, 11.7, 2), (TALL, 7.6, 0, 11.9, 0),
    (GREEN, 3.6, 0, 2.6, 80), (CRATE, 8.2, 0, -3.4, 95), (GREEN, 8.0, 0.83, -3.5, 80),
    (CRATE, 3.2, 0, -9.0, -12), (TALL, 5.0, 0, -9.4, 10), (CRATE, 7.4, 0, -18.6, 30),
    (("prop_cargolift.002",), 2.4, 0, -17.6, 160),
    (("prop_barrel3.013",), 5.7, 0, 10.0, 0), (("prop_barrel2.006",), 9.6, 0, -5.4, 0),
    (("prop_barrel3.013",), 9.0, 0, -6.0, 0),
    (("prop_floodlight.006",), -9.6, 0, 10.4, 100), (("prop_floodlight.006",), -9.6, 0, -11.4, 80),
)
#: What each container is painted with, and its band.
PAINTS = {BLUE: (TEAL, CREAM), GRAY: (CREAM, SKY), OCHRE: (YELLOW, DARK)}

#: The door to the reactor: half of its width, its height, its cut corners and the middle of its lock.
GATE, GATE_HIGH, GATE_CUT, LOCK_Y = 4.7, 7.9, 1.8, 3.7
#: Of its frame: how much each step goes in, and how deep it is.
GATE_IN, GATE_DEEP = 0.8, 2.4
#: The reader for the tags, on the wall to the right of the door. src/levels/cargo_deck.gd has the same place.
READER_X = 6.75

UP = np.array([[1.0, 0, 0, 0], [0, 0, 1, 0], [0, -1, 0, 0], [0, 0, 0, 1]])
WEST_WALL = lambda z: translation(WEST, 0, z) @ turn(90)
SOUTH_WALL = translation(0, 0, HALF_LENGTH - 0.3) @ turn(180)
NORTH_WALL = translation(0, 0, -HALF_LENGTH + 0.3)
#: What was made looking at +Z looks down from the ceiling.
CEILING_DOWN = np.array([[1.0, 0, 0, 0], [0, 0, -1, CEILING], [0, 1, 0, 0], [0, 0, 0, 1]])


def _curved(points, radius, steps=5):
    """A way through some corners (x, y), rounded, and which way its right side is at each point."""
    points = np.asarray(points, float)
    result = [points[0]]
    for before, at, after in zip(points, points[1:], points[2:]):
        a, b = (before - at) / np.linalg.norm(before - at), (after - at) / np.linalg.norm(after - at)
        half = np.arccos(np.clip(a @ b, -1, 1)) / 2
        cut = radius / np.tan(half)
        middle = at + (a + b) / np.linalg.norm(a + b) * radius / np.sin(half)
        start, end = at + a * cut - middle, at + b * cut - middle
        for t in np.linspace(0, 1, steps):
            way = start * np.sin((1 - t) * (np.pi / 2 - half) * 2) + end * np.sin(t * (np.pi / 2 - half) * 2)
            result.append(middle + way / np.linalg.norm(way) * radius)
    result = np.array([*result, points[-1]])
    step = np.gradient(result, axis=0)
    step /= np.linalg.norm(step, axis=1, keepdims=True)
    return result, np.stack([step[:, 1], -step[:, 0]], 1)


def _deep(points, z):
    return np.c_[points, np.full(len(points), z)]


def _arch(z):
    """A rib: from the floor to the west, over the hall and down between two windows."""
    path, inside = _curved([(WEST + 0.2, 0.0), (WEST + 0.2, 10.4), (-10.0, 13.6), (LEAN_X - 0.3, 13.6), (EAST - 0.1, BEND + 0.1), (EAST - 0.1, 0.0)], 1.2)
    section = [(-0.5, -0.95), (0.25, -0.95), (0.42, -0.78), (0.42, -0.36), (0.20, -0.24), (0.20, 0.24), (0.42, 0.36), (0.42, 0.78), (0.25, 0.95), (-0.5, 0.95)]
    at, in3 = _deep(path, z), _deep(inside, 0.0)
    parts = swept([IVORY] * 3 + [DARK] * 3 + [IVORY] * 3, at, in3, section, M)
    parts.append(line(at + in3 * 0.215, in3, 0.17))
    for x0, x1 in ((WEST, WEST + 0.75), (EAST - 0.65, EAST + 0.4)):
        parts += _knocked(slab(YELLOW, (x0, 0.0, z - 1.05), (x1, 0.55, z + 1.05), M, 0.08))
        parts += slab(DARK, (x0, 0.55, z - 1.0), (x1 - 0.04, 0.70, z + 1.0), M, 0.05)
    return parts


def _pillar(z):
    """In the middle of the hall: a trunk that opens in two arms, with a seam of light in it."""
    box = rounded(-1.0, -1.1, 1.0, 1.1, 0.3, 3)
    parts = placed(moulding([CREAM, IVORY, IVORY, DARK, WORN[YELLOW], YELLOW, DARK], box,
                            [(-0.30, FORK), (0.0, FORK - 0.3), (0.0, FORK - 1.0), (-0.14, FORK - 1.3), (-0.14, 1.12), (0.0, 0.98), (0.0, 0.14), (-0.05, 0.0)], M, first=CREAM), UP)
    # Dark stripes on its guard, that lean.
    for side in (-1, 1):
        for x in (-0.55, 0.0, 0.55):
            quad = np.array([(x - 0.22, 0.2), (x + 0.02, 0.2), (x + 0.22, 0.9), (x - 0.02, 0.9)])
            parts += placed([lid(DARK, _deep(quad, 1.108), M)], turn(0 if side > 0 else 180))
        # Too narrow for a line of neon, whose glow is a metre wide to each side.
        for x in (-0.42, 0.42):
            parts += slab(AZURE, (x - 0.022, 1.35, side * 0.965 - 0.01), (x + 0.022, FORK - 1.5, side * 0.965 + 0.01), M)
    section = [(0.55, -0.45), (0.55, 0.45), (0.28, 0.80), (-0.28, 0.80), (-0.55, 0.45), (-0.55, -0.45), (-0.28, -0.80), (0.28, -0.80), (0.55, -0.45)]
    for side in (-1, 1):
        path, inside = _curved([(side * 0.12, FORK - 1.2), (side * 0.45, FORK + 0.6), (side * 5.6, CEILING - 0.3)], 3.2, 6)
        at, in3 = _deep(path, 0.0), _deep(inside, 0.0)
        parts += swept([IVORY, CREAM, IVORY, CREAM, IVORY, CREAM, IVORY, CREAM], at, in3, section, M)
        for front in (-1, 1):
            parts.append(line((at + (0, 0, front * 0.815))[1:], (0, 0, front), 0.17))
        # A collar where it meets the ceiling.
        parts += slab(DARK, (side * 5.4 - 1.2, CEILING - 0.95, -1.15), (side * 5.4 + 1.2, CEILING, 1.15), M)
    return placed(parts, translation(PILLAR_X, 0, z))


def _knocked(parts):
    """The same pieces, that are still upright, with their cut edges worn."""
    result = []
    for part in parts:
        a, b, c = (part.p[part.tris[:, m]] for m in range(3))
        out = np.cross(b - a, c - a)
        cut = np.abs(out).max(1) < 0.97 * np.linalg.norm(out, axis=1)
        if part.material not in WORN or not cut.any():
            result.append(part)
            continue
        edge = part.keep(cut)
        edge.material = WORN[part.material]
        result += [edge] + ([part.keep(~cut)] if not cut.all() else [])
    return result


def _container(low, high, paint, band, doors=True, waves=7):
    """A clean container that fills a box: a frame, walls with waves, a band around it and doors at both ends."""
    low, high = np.asarray(low, float), np.asarray(high, float)
    size = high - low
    t = 0.055 * size[1]
    # What is knocked is its frame, not its waves.
    parts, clean = [], []
    for x in (low[0], high[0] - 1.6 * t):
        for z in (low[2], high[2] - 1.6 * t):
            parts += slab(DARK, (x, low[1], z), (x + 1.6 * t, high[1], z + 1.6 * t), M)
    for y in (low[1] + 0.3 * t, high[1] - 1.5 * t):
        parts += slab(paint, (low[0] + 0.25 * t, y, low[2] + 0.25 * t), (high[0] - 0.25 * t, y + 1.2 * t, high[2] - 0.25 * t), M, 0.2 * t)
    # Ribs across its roof.
    if waves > 3:
        for z in np.linspace(low[2] + 4 * t, high[2] - 4 * t, 9):
            clean += slab(paint, (low[0] + 2 * t, high[1] - 0.35 * t, z - 0.8 * t), (high[0] - 2 * t, high[1], z + 0.8 * t), M, 0.2 * t)
    y0, y1 = low[1] + 1.5 * t, high[1] - 1.5 * t
    z0, z1 = low[2] + 1.6 * t, high[2] - 1.6 * t
    # Its sides, by waves, and the band in the middle, that is flat.
    middle, half = (z0 + z1) / 2, size[2] * 0.085
    for side, x in ((-1, low[0]), (1, high[0])):
        flat = translation(x - side * 0.5 * t, 0, 0) @ turn(90 * side)
        for a, b in ((-z1, -middle - half), (-middle + half, -z0)):
            a, b = (a, b) if side > 0 else (-b, -a)
            step = (b - a) / waves
            for k in range(waves):
                u = a + step * k
                clean += placed(plate(paint, rounded(u + 0.10 * step, y0 + 0.4 * t, u + 0.90 * step, y1 - 0.4 * t, 0.0), -1.4 * t, 0.0, M, 0.5 * t), flat)
            parts += placed([lid(DARK, _deep(np.array([(a, y0), (b, y0), (b, y1), (a, y1)]), -1.2 * t), M)], flat)
        a, b = sorted((-side * (middle - half), -side * (middle + half)))
        parts += placed(plate(band, rounded(a, y0, b, y1, 0.0), -1.4 * t, 0.1 * t, M, 0.3 * t), flat)
        # Which one it is: a figure for each paint, that needs no words.
        clean += placed(_figure(paint, band, (a + b) / 2, (y0 + y1) / 2, half * 0.62, 0.1 * t), flat)
    for side, z in ((-1, low[2]), (1, high[2])):
        flat = translation(0, 0, z - side * 0.5 * t) @ turn(0 if side > 0 else 180)
        x0, x1 = low[0] + 1.6 * t, high[0] - 1.6 * t
        if side < 0:
            x0, x1 = -x1, -x0
        parts += placed([lid(DARK, _deep(np.array([(x0, y0), (x1, y0), (x1, y1), (x0, y1)]), -0.8 * t), M)], flat)
        if doors:
            middle_x = (x0 + x1) / 2
            for a, b in ((x0 + 0.2 * t, middle_x - 0.12 * t), (middle_x + 0.12 * t, x1 - 0.2 * t)):
                parts += placed(plate(paint, rounded(a, y0 + 0.2 * t, b, y1 - 0.2 * t, 0.6 * t, 2), -t, 0.0, M, 0.4 * t), flat)
                bar = a + (b - a) * (0.72 if a == x0 + 0.2 * t else 0.28)
                parts += placed(slab(TIN, (bar - 0.25 * t, y0, 0.0), (bar + 0.25 * t, y1, 0.45 * t), M), flat)
                parts += placed(plate(band, rounded(bar - 1.3 * t, (y0 + y1) / 2 - 0.9 * t, bar + 1.3 * t, (y0 + y1) / 2 + 0.9 * t, 0.4 * t, 2), 0.0, 0.55 * t, M, 0.1 * t), flat)
    return (_knocked(parts) if waves > 3 else parts) + clean


def _figure(paint, band, x, y, size, z):
    ink = paint if band != DARK else YELLOW
    if paint == TEAL:
        return moulding(ink, circle(x, y, size * 0.75, 20), [(-size * 0.28, z + 0.012), (0.0, z + 0.012)], M)
    if paint == YELLOW:
        points = np.array([(-0.9, -0.7), (0.9, -0.7), (0.0, 0.9)]) * size + (x, y)
        return moulding(ink, corners(points), [(-size * 0.24, z + 0.012), (0.0, z + 0.012)], M)
    points = [np.array([(-0.8, h - 0.15), (0.8, h - 0.15), (0.8, h + 0.15), (-0.8, h + 0.15)]) * size + (x, y) for h in (-0.6, 0.0, 0.6)]
    return [lid(ink, _deep(p, z + 0.012), M) for p in points]


def _frame(low, high):
    """A container with no walls: its tanks are seen."""
    low, high = np.asarray(low, float), np.asarray(high, float)
    t = 0.05 * (high[1] - low[1])
    parts = []
    for y in (low[1], high[1] - 2 * t):
        for x in (low[0], high[0] - 2 * t):
            parts += slab(YELLOW, (x, y, low[2]), (x + 2 * t, y + 2 * t, high[2]), M, 0.3 * t)
        for z in (low[2], (low[2] + high[2]) / 2 - t, high[2] - 2 * t):
            parts += slab(YELLOW, (low[0], y, z), (high[0], y + 2 * t, z + 2 * t), M, 0.3 * t)
    for x in (low[0], high[0] - 2 * t):
        for z in (low[2], (low[2] + high[2]) / 2 - t, high[2] - 2 * t):
            parts += slab(YELLOW, (x, low[1], z), (x + 2 * t, high[1], z + 2 * t), M, 0.3 * t)
    parts = _knocked(parts)
    r = (high[0] - low[0]) * 0.36
    long = (high[2] - low[2]) / 2 - 4 * t
    for z in (low[2] + 3 * t, (low[2] + high[2]) / 2 + t):
        profile = [(0.01, 0.0), (r * 0.6, 0.0), (r, r * 0.3), (r, long - r * 0.3), (r * 0.6, long), (0.01, long)]
        middle = translation((low[0] + high[0]) / 2, (low[1] + high[1]) / 2, z)
        parts += placed([lathe(CREAM, profile, 20, M)] + [lathe(DARK, [(r * 1.02, long * a), (r * 1.02, long * b)], 20, M) for a, b in ((0.24, 0.32), (0.68, 0.76))]
                        + [lathe(AZURE, [(r * 1.015, long * 0.47), (r * 1.015, long * 0.53)], 20, M)], middle)
    return parts


def _bay(z, kind):
    """A stretch of the west wall. Seen from the hall, x goes to the north."""
    parts, half, deep = [], BAY / 2, 3.0
    for side in (-1, 1):
        middle = side * 4.35
        hole = _cut(middle - 3.75, GALLERY, middle + 3.75, GALLERY_TOP, 0.7)
        parts.append(wall(PETROL, min(0.0, side * half), 0.0, max(0.0, side * half), CEILING, hole, 0.0, M))
        parts += moulding([INK, YELLOW, YELLOW, YELLOW], hole, [(0.0, -deep), (0.0, 0.0), (0.04, 0.12), (0.22, 0.12), (0.28, 0.0)], M)
        parts.append(lid(INK, _deep(hole.moved(0.0), -deep), M))
        # Its lamps, and what is kept there.
        for x in (-1.9, 1.9):
            parts += [down(LAMP, middle + x - 1.4, middle + x + 1.4, GALLERY_TOP - 0.01, -1.9, -1.4)]
        rng = np.random.default_rng((5, kind, side + 1))
        x = middle - 3.3
        for k in range(3):
            paint = (TEAL, CREAM, YELLOW, SKY)[(kind * 2 + k + (side > 0)) % 4]
            wide, high = rng.uniform(1.7, 2.1), rng.uniform(1.5, 1.9)
            parts += _container((x, GALLERY + 0.02, -2.6), (x + wide, GALLERY + 0.02 + high, -0.9), paint, CREAM if paint != CREAM else SKY, waves=3)
            if (k + kind) % 3 == 1:
                parts += _container((x + 0.2, GALLERY + 0.02 + high, -2.4), (x + wide - 0.25, GALLERY + 0.02 + high + 1.1, -1.1), (SKY, TEAL, CREAM)[(k + kind) % 3], DARK, waves=3)
            x += wide + rng.uniform(0.25, 0.5)
    # A way along them, with its rail.
    parts += slab(CREAM, (-half, GALLERY - 0.42, 0.0), (half, GALLERY - 0.10, 1.15), M, 0.08)
    parts += slab(DARK, (-half, GALLERY - 0.62, 0.0), (half, GALLERY - 0.42, 0.9), M)
    parts.append(tube(YELLOW, [(-half, GALLERY + 0.95, 1.05), (half, GALLERY + 0.95, 1.05)], 0.05, 8))
    parts.append(tube(TIN, [(-half, GALLERY + 0.45, 1.05), (half, GALLERY + 0.45, 1.05)], 0.03, 6))
    for x in np.linspace(-half + 1.2, half - 1.2, 8):
        parts += slab(TIN, (x - 0.035, GALLERY - 0.10, 1.01), (x + 0.035, GALLERY + 0.95, 1.08), M)
    # The wall behind the cargo: large plates, with a line of cream over them.
    for k in range(3):
        x = -5.7 + 5.7 * k
        parts += plate(PETROL, _cut(x - 2.65, 0.75, x + 2.65, 5.2, 0.4), 0.0, 0.14, M, 0.06, INK)
    parts += slab(CREAM, (-half, 5.5, 0.0), (half, 5.8, 0.10), M)
    parts += slab(DARK, (-half, 0.0, 0.0), (half, 0.5, 0.2), M, 0.05)
    # Pipes over the shelves.
    for y, r, material in ((12.1, 0.16, TIN), (12.5, 0.10, YELLOW)):
        parts.append(tube(material, [(-half, y, 0.3), (half, y, 0.3)], r, 10))
        for x in (-6.0, 0.0, 6.0):
            parts.append(tube(DARK, [(x - 0.1, y, 0.3), (x + 0.1, y, 0.3)], r + 0.04, 10))
    return placed(parts, WEST_WALL(z))


def _cut(x0, y0, x1, y1, cut):
    """A rectangle without its corners."""
    return corners([(x0 + cut, y0), (x1 - cut, y0), (x1, y0 + cut), (x1, y1 - cut), (x1 - cut, y1), (x0 + cut, y1), (x0, y1 - cut), (x0, y0 + cut)])


def _windows():
    """The frame: a sill and two beams. The glass is only what is not there."""
    parts, ends = [], (-HALF_LENGTH, HALF_LENGTH)
    parts += slab(PETROL, (EAST - 0.26, 0.0, ends[0]), (EAST + 0.5, SILL - 0.16, ends[1]), M)
    parts += slab(CREAM, (EAST - 0.42, SILL - 0.16, ends[0]), (EAST + 0.5, SILL, ends[1]), M, 0.05)
    parts += slab(DARK, (EAST - 0.36, 0.0, ends[0]), (EAST - 0.26, 0.16, ends[1]), M)
    # Thin light under its edge.
    parts.append(sheet(AZURE, (EAST - 0.27, SILL - 0.25, ends[1]), (0, 0, ends[0] - ends[1]), (0, 0.05, 0), 1.0))
    parts += slab(IVORY, (EAST - 0.12, BEND - 0.18, ends[0]), (EAST + 0.42, BEND + 0.18, ends[1]), M, 0.06)
    parts += slab(IVORY, (LEAN_X - 0.45, WINDOW_TOP - 0.15, ends[0]), (LEAN_X + 0.45, WINDOW_TOP + 0.35, ends[1]), M)
    parts.append(tube(TIN, [(EAST - 0.55, 1.12, ends[0]), (EAST - 0.55, 1.12, ends[1])], 0.04, 8))
    for z in np.arange(-26.0, 27.0, 2.6):
        parts.append(tube(TIN, [(EAST - 0.2, SILL, z), (EAST - 0.55, 1.12, z)], 0.028, 6))
    # The corners of each window, at its foot and at its bend.
    for middle in (-BAY, 0.0, BAY):
        for side in (-1, 1):
            z = middle + side * (BAY / 2 - 0.9)
            for y, up in ((SILL, 1), (BEND - 0.18, -1)):
                points = [(0.0, 0.0), (-side * 1.0, 0.0), (0.0, up * 1.0)]
                parts += placed(plate(CREAM, corners(points[::-side * up]), -0.35, 0.0, M, 0.03), translation(EAST + 0.05, y, z) @ turn(-90))
    # The deck outside, under the windows.
    parts.append(sheet(IVORY, (EAST + 0.5, 0.2, ends[1]), (6, -1.2, 0), (0, 0, -2 * HALF_LENGTH), M))
    return parts


def _ceiling():
    flat, x0, x1 = [], WEST - 0.4, LEAN_X + 0.2
    fold = PILLAR_X
    for middle in (-BAY, 0.0, BAY):
        for a, b, low, high in ((x0, fold, -11.6, -5.2), (fold, x1, 0.4, 6.8)):
            hole = _cut(low, middle - 7.4, high, middle + 7.4, 1.2)
            flat.append(wall(PETROL, a, middle - BAY / 2, b, middle + BAY / 2, hole, 0.0, M))
            flat += moulding([DARK, IVORY, IVORY, IVORY], hole, [(0.0, -0.7), (0.0, 0.0), (0.05, 0.14), (0.35, 0.14), (0.42, 0.0)], M)
            flat.append(lid(INK, _deep(hole.moved(0.0), -0.70), M))
            # Two long lamps in each one.
            for x in (low + 1.35, high - 1.35):
                flat += moulding([DARK, DARK], rounded(x - 0.36, middle - 5.9, x + 0.36, middle + 5.9, 0.12, 2), [(0.0, -0.52), (0.08, -0.52), (0.08, -0.70)], M, first=LAMP)
    parts = placed(flat, CEILING_DOWN)
    # From the ceiling to the top of the windows.
    parts.append(sheet(PETROL, (x1, CEILING, -HALF_LENGTH), (0, WINDOW_TOP - CEILING, 0), (0, 0, 2 * HALF_LENGTH), M))
    # The crane: its two rails, its bridge, and a container that nobody took down.
    for x in (-10.9, 7.3):
        parts += slab(DARK, (x - 0.22, 12.55, -HALF_LENGTH), (x + 0.22, 12.70, HALF_LENGTH), M)
        parts += slab(DARK, (x - 0.07, 12.70, -HALF_LENGTH), (x + 0.07, 13.3, HALF_LENGTH), M)
    z = -2.6
    for side in (-1, 1):
        parts += _knocked(slab(YELLOW, (-11.3, 11.55, z + side * 1.0 - 0.28), (7.7, 12.45, z + side * 1.0 + 0.28), M, 0.08))
        face = translation(-1.8, 0, z + side * 1.285) @ turn(0 if side > 0 else 180)
        for start in (-8.9, 6.7):
            for k in range(3):
                quad = np.array([(0.0, 11.62), (0.34, 11.62), (0.80, 12.36), (0.46, 12.36)]) + (start + 0.62 * k, 0.0)
                parts += placed([lid(DARK, _deep(quad, 0.0), M)], face)
    hook = -7.0
    for x in (-11.0, 7.4):
        parts += slab(DARK, (x - 0.4, 11.4, z - 1.7), (x + 0.4, 12.55, z + 1.7), M, 0.08)
    parts += slab(CREAM, (hook - 1.1, 12.45, z - 1.5), (hook + 1.1, 13.25, z + 1.5), M, 0.12)
    parts += slab(DARK, (hook - 0.9, 10.55, z - 2.0), (hook + 0.9, 10.80, z + 2.0), M, 0.05)
    for x in (-0.6, 0.6):
        for off in (-0.55, 0.55):
            parts.append(tube(JOINT, [(hook + x, 12.5, z + off), (hook + x, 10.75, z + off)], 0.035, 6))
    low, high = np.array([-1.05, 0.0, -2.1]), np.array([1.05, 2.1, 2.1])
    parts += placed(_container(low, high, SKY, CREAM), translation(hook, 8.42, z))
    return parts


def _ends():
    """The door to the dock, to the south, the same that is seen from there, and what is over both doors."""
    parts, hole = dock.door()
    x0, x1 = WEST - 0.4, EAST + 0.6
    south = parts + [wall(PETROL, -x1, -0.7, -x0, CEILING, hole, 0.0, M)]
    for side in (-1, 1):
        south += plate(PETROL, _cut(side * 8.1 - 2.6, 0.75, side * 8.1 + 2.6, 5.2, 0.4), 0.0, 0.14, M, 0.06, INK)
    south += slab(CREAM, (-x1, 5.5, 0.0), (-x0, 5.8, 0.10), M)
    # A long lamp, and three windows of nothing but light behind bars.
    south += plate(DARK, _cut(-3.4, 6.5, 3.4, 7.1, 0.2), 0.0, 0.14, M, 0.04)
    south += plate(LAMP, _cut(-3.2, 6.66, 3.2, 6.94, 0.1), 0.14, 0.16, M, 0.01)
    south += _slits(8.6, 11.2, LAMP)
    return _within(placed(south, SOUTH_WALL) + placed(_gate(), NORTH_WALL))


def _within(parts):
    """Without what goes beyond where the windows lean in."""
    a, b = np.array([EAST + 0.5, BEND]), np.array([LEAN_X + 0.45, WINDOW_TOP + 0.35])
    out = np.array([b[1] - a[1], a[0] - b[0]])
    return [mesh.clip(part, (-out[0], -out[1], 0.0), -out @ a) for part in parts]


def _slits(y0, y1, lamp):
    parts = []
    for k in range(-3, 4):
        x = k * 2.7
        hole = _cut(x - 0.85, y0, x + 0.85, y1, 0.3)
        parts += moulding([CREAM, CREAM, DARK], hole, [(0.0, 0.02), (0.05, 0.16), (0.20, 0.16), (0.24, 0.0)], M, first=lamp)
        for j in range(1, 4):
            parts += slab(DARK, (x - 0.85, y0 + (y1 - y0) * j / 4 - 0.05, 0.02), (x + 0.85, y0 + (y1 - y0) * j / 4 + 0.05, 0.10), M)
    return parts


def _gate():
    """The way to the reactor: a great door of plates that lock into each other, with the gold of the core behind it."""
    x0, x1 = WEST - 0.4, EAST + 0.6
    # Its hole goes under the floor, so that its steps do not cross it.
    hole = corners([(-GATE, -1.5), (GATE, -1.5), (GATE, GATE_HIGH - GATE_CUT), (GATE - GATE_CUT, GATE_HIGH), (-GATE + GATE_CUT, GATE_HIGH), (-GATE, GATE_HIGH - GATE_CUT)])
    parts = [wall(PETROL, x0, -1.6, x1, CEILING, hole, 0.0, M)]
    i, d = GATE_IN, GATE_DEEP
    parts += moulding([DARK, INK, GOLD, INK, YELLOW, DARK, DARK, IVORY, IVORY, IVORY, IVORY], hole,
                      [(-i, -d), (-i, -1.45), (-i * 0.90, -1.40), (-i * 0.86, -1.40), (-i * 0.5, -1.25), (-i * 0.5, -0.85), (-i * 0.25, -0.75), (0.0, -0.55),
                       (0.0, 0.30), (0.15, 0.45), (0.85, 0.45), (1.0, 0.0)], M)
    ring = np.roll(hole.moved(0.5)[::2], -1, 0)
    ring[[0, -1], 1] = 1.05
    parts.append(line(_deep(ring, 0.462), (0, 0, 1), 0.18))
    # Its feet, where whatever goes by would hit it.
    for side in (-1, 1):
        a, b = sorted((side * (GATE + 0.02), side * (GATE + 1.02)))
        parts += _knocked(slab(YELLOW, (a, 0.0, 0.0), (b, 0.85, 0.56), M, 0.06))
        parts += slab(DARK, (a + 0.04, 0.85, 0.0), (b - 0.04, 1.02, 0.52), M, 0.04)
    # Behind the plates it is dark, and only the joints let the light by.
    parts.append(lid(JOINT, _deep(hole.moved(-i), -d), M))
    half, top, cut = GATE - i, GATE_HIGH - i, GATE_CUT - i * 0.42
    z = -d + 0.42
    rows = ((0.0, 2.15, -0.55), (2.21, 5.15, 0.0), (5.21, top, 0.55))
    for low, high, seam in rows:
        for side in (-1, 1):
            a, b = (seam + 0.035, half) if side > 0 else (-half, seam - 0.035)
            outline = [(a, low), (b, low), (b, high), (a, high)]
            if high == top:
                outline = [(a, low), (b, low), (b, top - cut), (b - cut, top), (a, top)] if side > 0 else [(a, low), (b, low), (b, top), (a + cut, top), (a, top - cut)]
            parts += plate(INK, corners(outline), -d + 0.02, z, M, 0.05, DARK)
            # A second plate over each one, and its bolts.
            inner = corners(outline).moved(-0.32)[1::2]
            parts += plate(PETROL if low else INK, corners(inner), z, z + 0.13, M, 0.05, CREAM if low else DARK)
            for x, y in (inner[0], inner[1], inner[-1]):
                parts += placed([lathe(TIN, [(0.085, 0.10), (0.085, 0.17), (0.05, 0.20), (0.01, 0.20)], 10, M)],
                                translation(x + 0.2 * np.sign((inner[:, 0].min() + inner[:, 0].max()) / 2 - x), y + (0.2 if y < inner[:, 1].mean() else -0.2), z))
        # The light in the joint.
        parts += slab(GOLD, (seam - 0.03, low, -d + 0.02), (seam + 0.03, high, z - 0.10), M)
    for y, reach in ((2.18, half), (5.18, half)):
        parts += slab(GOLD, (-reach, y - 0.028, -d + 0.02), (reach, y + 0.028, z - 0.10), M)
    # A guard with stripes along its foot.
    parts += _knocked(slab(YELLOW, (-half, 0.0, z), (half, 0.62, z + 0.20), M, 0.03))
    for k in range(13):
        x = -half + 0.05 + 0.60 * k
        parts.append(lid(DARK, _deep(np.array([(x, 0.03), (x + 0.28, 0.03), (x + 0.56, 0.59), (x + 0.28, 0.59)]), z + 0.206), M))
    parts += _lock(z)
    # Two lamps inside of the frame, that fall on it.
    parts.append(down(WARM, -2.2, 2.2, top + 0.02, -1.35, -1.0))
    parts += slab(CREAM, (x0, 9.05, 0.0), (x1, 9.35, 0.10), M)
    parts += _slits(9.9, 11.9, WARM)
    parts += _reader()
    for side in (-1, 1):
        if side < 0:
            parts += plate(PETROL, _cut(-9.6 - 2.4, 0.75, -9.6 + 2.4, 5.2, 0.4), 0.0, 0.14, M, 0.06, INK)
        parts += plate(PETROL, _cut(side * 9.4 - 2.6, 5.9, side * 9.4 + 2.6, 8.6, 0.4), 0.0, 0.14, M, 0.06, INK)
        for k in range(3):
            # What feeds it, that comes down from the ceiling.
            x = side * (6.35 + 0.30 * k)
            parts.append(tube((DARK, YELLOW, TIN)[k], [(x, CEILING, 0.18), (x, 7.4 + 0.3 * k, 0.18), (x - side * 0.5, 6.7 + 0.3 * k, 0.18), (side * 5.5, 6.7 + 0.3 * k - (x - side * 0.5 - side * 5.5) * side * 0.6, 0.18)], 0.10, 8))
    return parts


def _lock(z):
    """In the middle of the door: a wheel as tall as a robot, and the bars that go from it into the frame."""
    parts = []
    for degrees in (0, 38, 90, 142, 180, 218, 322):
        a = np.radians(degrees)
        way = np.array([np.cos(a), np.sin(a), 0.0])
        far = min((GATE - GATE_IN - 0.15) / max(abs(way[0]), 1e-6), ((GATE_HIGH - GATE_IN - LOCK_Y) if way[1] > 0 else LOCK_Y - 0.6) / max(abs(way[1]), 1e-6)) - 0.1
        far = min(far, 3.75)
        start = np.array([0.0, LOCK_Y, z + 0.36])
        parts.append(tube(TIN, [start + way * 1.4, start + way * far], 0.17, 12))
        parts.append(tube(DARK, [start + way * (far - 0.75), start + way * (far - 0.05)], 0.28, 12))
        parts.append(tube(YELLOW, [start + way * (far - 0.52), start + way * (far - 0.36)], 0.295, 12))
    wheel = [lathe(IVORY, [(1.32, 0.52), (1.42, 0.66), (1.78, 0.66), (1.92, 0.50), (1.92, 0.0)], 48, M),
             lathe(GOLD, [(1.24, 0.50), (1.32, 0.50)], 48, M),
             lathe(DARK, [(0.52, 0.42), (1.20, 0.42), (1.24, 0.50)], 48, M),
             lathe(CREAM, [(0.01, 0.62), (0.34, 0.62), (0.44, 0.52), (0.44, 0.42)], 32, M), lathe(GOLD, [(0.44, 0.425), (0.52, 0.425)], 32, M)]
    parts += placed([_out(p) for p in wheel], translation(0, LOCK_Y, z))
    # The leaves of its iris, and the grips around it.
    for k in range(6):
        a = 60.0 * k
        blade = np.array([(0.60, -0.24), (1.14, -0.46), (1.20, 0.34), (0.66, 0.26)])
        parts += placed(plate(TIN, corners(blade), 0.42, 0.50, M, 0.03), translation(0, LOCK_Y, z) @ _spun(a))
        parts += placed(slab(DARK, (1.46, -0.16, 0.60), (1.74, 0.16, 0.74), M, 0.03), translation(0, LOCK_Y, z) @ _spun(a + 30.0))
    return parts


def _out(part):
    """What lathe() made, with its faces towards the outside whichever way its profile went."""
    flat = np.abs(part.n[:, 2]) > 0.3
    part.n[flat & (part.n[:, 2] < 0)] *= -1
    out = (part.n[:, :2] * part.p[:, :2]).sum(1) < -1e-6
    part.n[out & ~flat] *= -1
    return facing(part)


def _spun(degrees):
    a = np.radians(degrees)
    m = np.eye(4)
    m[:2, :2] = [[np.cos(a), -np.sin(a)], [np.sin(a), np.cos(a)]]
    return m


def _reader():
    """Where a tag is shown to the door: its slot is lit, and over it there is the drawing of a tag. It has no words."""
    x = READER_X
    parts = plate(IVORY, _cut(x - 0.85, 0.0, x + 0.85, 3.45, 0.25), 0.0, 0.50, M, 0.08)
    parts += plate(DARK, _cut(x - 0.62, 1.95, x + 0.62, 3.2, 0.14), 0.50, 0.54, M, 0.02)
    # The tag: a plate with a round corner cut, its hole, and three marks.
    tag = rounded(x - 0.26, 2.12, x + 0.26, 2.98, 0.10, 4)
    parts += moulding(AZURE, tag, [(-0.05, 0.555), (0.0, 0.555)], M)
    parts += moulding(AZURE, circle(x, 2.82, 0.07, 16), [(-0.025, 0.555), (0.0, 0.555)], M)
    for k, wide in enumerate((0.15, 0.09, 0.12)):
        parts += slab(AZURE, (x - 0.15, 2.52 - 0.12 * k, 0.54), (x - 0.15 + 2 * wide, 2.57 - 0.12 * k, 0.556), M)
    # The table that comes out of it, with the slot.
    parts += slab(CREAM, (x - 0.62, 0.92, 0.45), (x + 0.62, 1.22, 1.05), M, 0.06)
    parts += slab(DARK, (x - 0.45, 1.215, 0.62), (x + 0.45, 1.235, 0.92), M)
    parts += slab(GOLD, (x - 0.36, 1.23, 0.72), (x + 0.36, 1.245, 0.82), M)
    parts += plate(DARK, _cut(x - 0.45, 1.36, x + 0.45, 1.72, 0.08), 0.50, 0.54, M, 0.02)
    parts += plate(GOLD, rounded(x - 0.33, 1.49, x + 0.33, 1.59, 0.05, 3), 0.54, 0.55, M, 0.004)
    # Its lamp, and what joins it to the door.
    parts += slab(CREAM, (x - 0.75, 3.45, 0.0), (x + 0.75, 3.62, 0.95), M, 0.05)
    parts.append(down(WARM, x - 0.55, x + 0.55, 3.445, 0.60, 0.85))
    for k in range(2):
        parts.append(tube((YELLOW, DARK)[k], [(x - 0.8, 0.55 + 0.24 * k, 0.16), (GATE + 0.9, 0.55 + 0.24 * k, 0.16)], 0.08, 8))
    return parts


#: Where the lines of light of the floor go, from the dock to the door.
LINES = (((-0.75, HALF_LENGTH - 0.4), (-0.75, -19.6), (-3.0, -23.6), (-3.0, -HALF_LENGTH - 1.2)),
         ((9.6, HALF_LENGTH - 0.4), (9.6, -17.4), (3.0, -23.6), (3.0, -HALF_LENGTH - 1.2)))


def _floor():
    ground = Ground((WEST - 0.4, -HALF_LENGTH - 2.6), (EAST + 0.5, HALF_LENGTH + 0.8))
    end = HALF_LENGTH
    ground.lay([(-0.75, -19.6), (9.6, -17.4), (9.6, end), (-0.75, end)], LANE)
    ground.lay([(-3.0, -end - 2.6), (3.0, -end - 2.6), (3.0, -23.6), (-3.0, -23.6)], LANE)
    ground.lay([(-3.0, -23.6), (3.0, -23.6), (9.6, -17.4), (-0.75, -19.6)], LANE)
    # Next to the windows, a walk of grating.
    ground.lay([(10.6, -end), (EAST + 0.5, -end), (EAST + 0.5, end), (10.6, end)], GRATE)
    ground.strip([(10.5, -end), (10.5, end)], 0.12, MARK)
    # Arrows to the door, and the middle of the lane.
    for z in (16.5, 7.0, -2.5, -12.0):
        for off in (0.0, 0.85):
            for side in (-1, 1):
                ground.lay(np.array([(4.4, z - 1.0 + off), (4.4 + side * 1.35, z + off), (4.4 + side * 1.35, z + 0.36 + off), (4.4, z - 0.64 + off)])[::side], MARK)
        ground.strip([(4.4, z + 3.0), (4.4, z + 5.0)], 0.16, MARK)
    # The corners of where each container stands.
    for names, x, y, z, _turn in COVER:
        if y > 0 or names not in (*PAINTS, FRAME):
            continue
        scale = SMALL if x > MIDDLE else 1.0
        half = np.array([1.56, 3.13]) * scale + 0.3
        for sx in (-1, 1):
            for sz in (-1, 1):
                if x + sx * half[0] < WEST + 0.3:
                    continue
                at = np.array([x + sx * half[0], z + sz * half[1]])
                ground.strip([at, at - (0, sz * 0.9)], 0.12, "deck_mark_yellow")
                ground.strip([at - (sx * 0.06, 0), at - (sx * 0.9, 0)], 0.12, "deck_mark_yellow")
    # Before both doors.
    for z in (-26.4, 27.3):
        ground.lay([(-4.4, z - 0.35), (4.4, z - 0.35), (4.4, z + 0.35), (-4.4, z + 0.35)], "deck_channel")
        for k in range(11):
            x = -4.3 + 0.8 * k
            ground.lay([(x, z - 0.27), (x + 0.36, z - 0.27), (x + 0.60, z + 0.27), (x + 0.24, z + 0.27)], "deck_mark_yellow")
    parts = ground.parts()
    for way in LINES:
        parts.append(line([(x, 0.008, z) for x, z in way], (0, 1, 0), 0.15))
    return parts


OWN["deck_mark_yellow"] = ("paint_white", dict(color=(0.70, 0.54, 0.10), roughness=0.5))


def compose(structure, props):
    parts = _windows() + _ceiling() + _ends() + _floor()
    for index, z in enumerate((-BAY, 0.0, BAY)):
        parts += _bay(z, index)
    for z in RIBS:
        parts += _arch(z) + _pillar(z)
    for z in (-HALF_LENGTH + 0.9, HALF_LENGTH - 0.9):
        parts += _arch(z)
    parts += _within(backing("tile_painted_gun_metal", (WEST - 3.6, -0.5, -HALF_LENGTH - 3.2), (EAST + 1.0, CEILING + 0.9, HALF_LENGTH + 1.4),
                             ("west", "north", "south", "down")))
    parts.append(sheet("tile_painted_gun_metal@backing", (WEST - 3.6, CEILING + 0.9, -HALF_LENGTH - 3.2), (LEAN_X - WEST + 4.2, 0, 0), (0, 0, 2 * HALF_LENGTH + 4.6), 5.0))
    cache = {}
    for names, x, y, z, degrees in COVER:
        if (names, x > MIDDLE) not in cache:
            low, high = size_of(_cargo(props, names, x))
            if names in PAINTS:
                cache[names, x > MIDDLE] = _container(low, high, *PAINTS[names])
            elif names == FRAME:
                cache[names, x > MIDDLE] = _frame(low, high)
            else:
                cache[names, x > MIDDLE] = lighter(_cargo(props, names, x), 0.35)
        parts += placed(cache[names, x > MIDDLE], translation(x, y, z) @ turn(degrees))
    return [part for part in parts if len(part.tris)]


def _cargo(props, names, x):
    parts = loose(props, names)
    return placed(parts, scaling(SMALL)) if x > MIDDLE and names in (BLUE, OCHRE, FRAME) else parts


def solids(_structure, props):
    boxes = [box_around(_cargo(props, names, x), translation(x, y, z) @ turn(degrees)) for names, x, y, z, degrees in COVER]
    for z in RIBS:
        boxes.append((translation(PILLAR_X, FORK / 2, z), np.array([2.0, FORK, 2.2])))
    return boxes + room_boxes((-10.3, 0, -27.4), (13.4, 13.8, 27.4))


def emitters(parts, surfaces):
    lamps = Emitters()
    # The disc, far away: its light comes in with the shape of the windows.
    far = DISC * 160.0
    side = np.cross(DISC, (0, 1, 0))
    lamps.add(window_light(far - side * 9 - np.array([0, 3, 0]), side * 18, (0, 6, 0))[:, ::-1], DISC_LIGHT * 1250.0, 24)
    # The rest of the sky, on the glass.
    lamps.add(window_light((EAST - 0.4, SILL, -HALF_LENGTH), (0, 0, 2 * HALF_LENGTH), (0, BEND - SILL, 0))[:, ::-1],
              np.array([0.62, 0.8, 1.0]) * 1.1, 48)
    # Lamps out of sight, over the lanes.
    lamps.add(panel((-7.0, 13.2, 0), 2, 26), np.array([0.92, 0.97, 1.0]) * 4.0, 32)
    lamps.add(panel((3.0, 13.2, 0), 2, 26), np.array([0.92, 0.97, 1.0]) * 2.4, 32)
    # On what the windows do not reach: the wall of the dock, and what is between the ribs and the west.
    lamps.add(wall_light((0, 6.5, 19.0), (0, 0, 1), 22, 7), np.array([0.92, 0.97, 1.0]) * 1.6, 24)
    lamps.add(wall_light((-5.0, 6.0, 0), (-1, 0, 0), 52, 6), np.array([0.92, 0.97, 1.0]) * 0.9, 32)
    # The gold of the reactor: on its door, and out of it over the floor.
    lamps.add(wall_light((0, 5.5, -22.5), (0, 0, -1), 12, 5), np.array([1.0, 0.80, 0.52]) * 2.2, 24)
    lamps.add(wall_light((0, 3.4, -28.0), (0, 0, 1), 7, 5), np.array([1.0, 0.66, 0.26]) * 2.4, 24)
    add_glowing(lamps, parts, surfaces)
    return lamps


def can_walk(x, z):
    """src/levels/cargo_deck.gd has the same limits."""
    return (x > -8.2) & (x < 11.7) & (np.abs(z) < 25.4)


def eyes():
    """Places from where the scenes of the story see the room."""
    rng = np.random.default_rng(3)
    result = [(rng.uniform(-9, 12.5), rng.choice([0.6, 1.8, 3.0]), rng.uniform(-27, 27)) for _ in range(40)]
    result += [(x, y, z) for x in (-6, 2, 9) for y in (6.0, 10.0) for z in (-24, -8, 8, 24)]
    return np.array(result)


def edge_limit(points):
    near = (points[:, 1] < 5.0) & (points[:, 0] < 13.0) & (points[:, 0] > -11.0)
    return np.where(near, 1.1, 2.4)


def seen_outside(_eye, directions, distances):
    return sky_light(directions) * (distances > 1e8)[:, None]
