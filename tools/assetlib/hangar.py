"""The hangar: the great hall where the ships came in, the largest place of the station.

The floor is at y = 0. The hall goes from north to south (Z), and to the north (-Z) it is open to space, with only a
field that keeps the air: from there, the way of the ships goes on between gates of light, towards the black hole.
Its walls and its ships are made by code (see outlines.py, ships.py and paint.py); the boxes that stand around are of the demo."""
import numpy as np

from . import mesh, ships
from .bake import Emitters
from .furniture import CASE, CLOTH, METAL, OWN as FURNITURE, SHELL, seat, speaker
from .gltf import Part, scaling, translation, turn
from .pieces import (DISC_LIGHT, FLOOR, THING, add_glowing, backing, box_around, lighter, loose, panel, placed, room_boxes, sheet, sky_light, wall_light,
                     window_light)
from .ships import DARK, LAMP, NEON, RUBBER, STEEL, WHITE, tipped
from .outlines import faces, lathe, loft, prism, slab, tube

FLOOR_HALF = 36.0
PANORAMA_EYE = (0.0, 3.0, 6.0)
#: Where the black hole is seen from here. src/levels/hangar.gd paints it there.
HOLE = np.array([-0.03, 0.088, -0.995]) / np.linalg.norm([-0.03, 0.088, -0.995])
#: The hall: half of its width, its two ends, and its outline from the floor to the middle of the ceiling.
WALL, NORTH, SOUTH, CEILING = 29.0, -34.0, 33.0, 21.0
BEND, FLAT = 12.0, 20.0
OUTLINE = ((WALL, 0.0), (WALL, BEND), (FLAT, CEILING), (-FLAT, CEILING), (-WALL, BEND), (-WALL, 0.0))
BAY = 11.0
RIBS = tuple(np.arange(6) * BAY - 22.0)
#: The small things of metal that hang from the board.
OWN = {"token": ("paint_white", dict(color=(0.95, 0.68, 0.26), metallic=0.6, roughness=0.35)),
       "token_hook": ("paint_white", dict(color=(0.75, 0.80, 0.86), metallic=0.6, roughness=0.35)), "board_blue": ("paint_white", dict(color=(0.07, 0.24, 0.62), roughness=0.6)), **FURNITURE}
#: How far the walls, with their doors, get into the hall, and the height of the galleries over them.
DEPTH, GALLERY = 2.5, 5.7
BLUE, AMBER, YELLOW, DECK, LANE = "hull_blue", "hull_amber", "paint_yellow", "deck_plate", "deck_lane"
PAINT, MARK, WORK, CRANE = "paint_white", "deck_paint", "work_lamp", "paint_amber"
#: Side of what a square of the sheets of paint.py covers.
METRES, DECK_METRES = 7.0, 6.0

#: The landing pads: x, z, radius, number and the turn of what stands on it.
PADS = ((-14.6, -13.0, 8.2, 1, 229.0), (14.0, -7.5, 8.8, 2, 159.0), (-14.8, 12.5, 7.6, 3, -36.0))
#: What each stretch of the walls has, from north to south.
WEST_BAYS = ("tech", "door", "tech", "tech", "door", "tech")
EAST_BAYS = ("door", "tech", "tech", "door", "tech", "door")

TEAL_BOX, GRAY_BOX, OCHRE_BOX = ("prop_container2.010",), ("prop_container3.015",), ("prop_container4topbottom.004",)
CRATE, TALL, GREEN = ("prop_cargobox5a.019",), ("prop_cargobox3.021",), ("prop_cargobox4.019", "prop_cargobox3lid.020")
LIFT, CART, TANK = ("prop_cargolift.002",), ("prop_barrelcart.002",), ("prop_reactorcylinder.006",)
FLOOD, BARRIER, BARREL = ("prop_floodlight.006",), ("prop_barrier.006",), ("prop_barrel3.013",)
#: Pieces, x, y, z, the turn in degrees and the scale. What stands on another one is not solid.
COVER = (
    # The yard of containers, to the south-east.
    (TEAL_BOX, 23.2, 0, 27.6, 90, 1.0), (GRAY_BOX, 23.2, 0, 25.4, 90, 1.0), (OCHRE_BOX, 23.0, 3.1, 26.6, 90, 1.0),
    (OCHRE_BOX, 14.0, 0, 25.6, 0, 0.66), (TEAL_BOX, 10.6, 0, 15.4, 62, 0.66),
    # Against the walls.
    (GRAY_BOX, 23.9, 0, 9.6, 0, 1.0), (TEAL_BOX, 23.9, 0, -21.6, 0, 1.0), (GRAY_BOX, -23.9, 0, 27.0, 0, 1.0), (TEAL_BOX, -23.9, 0, 0.6, 0, 1.0),
    (OCHRE_BOX, -23.9, 0, -28.6, 0, 1.0), (TANK, -11.0, 0, 25.0, 75, 0.86), (TANK, 15.4, 0, -24.0, 100, 0.86),
    # Low, along the lane.
    (CRATE, 6.6, 0, 6.4, 12, 1.0), (CRATE, 6.7, 0.83, 6.5, 5, 1.0), (TALL, 8.4, 0, 5.6, -8, 1.0),
    (GREEN, -5.8, 0, 1.0, 74, 1.0), (CRATE, -6.8, 0, -0.8, 100, 1.0), (GREEN, 5.4, 0, -20.0, 30, 1.0), (CRATE, 7.2, 0, -21.4, -20, 1.0),
    (CRATE, -5.0, 0, -24.6, 14, 1.0), (LIFT, 7.2, 0, 20.6, 150, 1.0), (CART, -6.6, 0, 19.6, 30, 1.0),
    (BARREL, 8.2, 0, 7.6, 0, 1.0), (BARREL, -7.8, 0, 0.5, 0, 1.0), (BARREL, 5.6, 0, -22.0, 0, 1.0),
    (BARRIER, -3.4, 0, -28.6, 96, 1.0), (BARRIER, 3.4, 0, -28.6, 84, 1.0),
    (FLOOD, -24.0, 0, 19.4, 118, 1.0), (FLOOD, 24.0, 0, -14.4, 250, 1.0),
)
#: The engine that is out of the third ship, on its stand: x, z and its turn.
ENGINE = (-22.8, 9.6, 4.0)
#: The container that can be moved: its piece, its size, and x, z and turn.
CONTAINER = (GRAY_BOX, 0.66, 18.4, 12.4, 90.0)
#: Where the first officer kept the count: x of its front and z of its middle, on the wall of the east.
BOARD, BOARD_SIZE, HOOKS = (26.2, 16.5), (3.2, 2.2), 41
#: The line that nobody crosses with the glove, and the circle in the middle of it.
LINE, LINE_CIRCLE = -14.0, 1.5
#: What opens the mouth: x and z.
LEVER = (0.0, -29.8)
#: The loudspeaker: where it hangs, on a rib of the west.
SPEAKER = (-27.0, 2.75, 11.0)
#: The cockpit of the third ship, in its own space: half its width, its two ends, and the heights of its floor and its edge.
PIT = (0.50, -4.15, -0.75, 1.30, 2.0)
#: Where the canopy turns to open, in the same space: y and z.
HINGE = (2.62, 0.2)
#: The steps to the cockpit of the first one: x, z and their turn.
STEPS = (-7.9, -11.3, 49.0)
#: The cranes: z of each one, x of its hook and what hangs from it.
CRANES = ((15.5, -17.6, 9.4), (-2.0, 10.5, 12.5))


def _offset(outline, inward, closed=False):
    """The corners of an outline moved to its inner side."""
    points = np.asarray(outline, float)
    ways = np.diff(points, axis=0, append=points[:1] if closed else points[-1:] * 2 - points[-2:-1])
    ways /= np.linalg.norm(ways, axis=1, keepdims=True)
    before = np.roll(ways, 1, 0)
    if not closed:
        before[0] = ways[0]
    inside = np.stack([-ways[:, 1], ways[:, 0]], 1), np.stack([-before[:, 1], before[:, 0]], 1)
    middle = inside[0] + inside[1]
    return points + middle * (2 * inward / (middle ** 2).sum(1))[:, None]


def _arch(profile, materials, outline=OUTLINE, center=(0, 0, 0), closed=False):
    """A section that follows an outline. profile: how far in and which z. materials: of the side that starts at each corner."""
    rings = []
    for inward, z in profile:
        points = _offset(outline, inward, closed)
        rings.append(np.c_[points, np.full(len(points), z)] + center)
    rings = np.array(rings).transpose(1, 0, 2)
    if closed:
        rings = np.concatenate([rings, rings[:1]])
    return loft(rings, materials, METRES, (None, None) if closed else (DARK, DARK))


def _channel(inward, half=0.17):
    """Of an arch: a dark channel on its inner face, with its line of light."""
    return [(inward, -half), (inward - 0.11, -half * 0.8), (inward - 0.11, -0.055), (inward - 0.11, 0.055), (inward - 0.11, half * 0.8), (inward, half)]


def _ribs():
    parts = []
    half, deep = 0.95, 1.5
    line = _channel(deep)
    profile = [(-0.4, -half), (deep - 0.55, -half), (deep, -half * 0.5), *line, (deep, half * 0.5), (deep - 0.55, half), (-0.4, half)]
    materials = [WHITE, WHITE, DARK, DARK, DARK, NEON, DARK, DARK, DARK, WHITE, WHITE, None]
    rib = _arch(profile, materials)
    # Its feet, and a joint where it bends.
    for side in (-1, 1):
        rib += placed(prism(DARK, [(-1.35, 0), (1.35, 0), (1.35, 1.1), (0.95, 1.9), (-0.95, 1.9), (-1.35, 1.1)], (0, 0, 0), (0, 0, 1),
                            (0, 1, 0), (2.15, 0, 0), METRES), translation(side * WALL, 0, 0) @ turn(0 if side < 0 else 180))
        for z in (-1.0, 1.0):
            rib += placed(slab(AMBER, (0, 0.25, z - 0.18), (2.2, 0.85, z + 0.18), METRES), translation(side * WALL, 0, 0) @ turn(0 if side < 0 else 180))
        rib += placed(prism(DARK, [(-1.15, -1.0), (1.15, -1.0), (1.15, 1.0), (-1.15, 1.0)], (0, 0, 0), (0, 0, 1), (0, 1, 0), (1.62, 0, 0), METRES),
                      translation(side * WALL, BEND, 0) @ turn(0 if side < 0 else 180) @ tipped(-20.5, 2))
    return [part for z in RIBS for part in placed(rib, translation(0, 0, z))]


def _portal():
    """The frame of the opening, with two lines of light around it."""
    south, north = NORTH + 1.1, NORTH - 3.4
    face = [(-0.5, south), (1.0, south), (1.10, south - 0.10), (1.20, south - 0.10), (1.30, south - 0.10), (1.40, south),
            (2.7, south), (3.5, south - 0.8), (3.5, south - 1.5), (3.4, south - 1.55), (3.4, south - 1.62), (3.4, south - 1.72),
            (3.4, south - 1.79), (3.5, south - 1.84), (3.5, north + 0.8), (2.7, north), (-0.5, north)]
    materials = [WHITE, DARK, DARK, NEON, DARK, WHITE, WHITE, DARK, DARK, DARK, NEON, DARK, DARK, DARK, WHITE, WHITE, None]
    # The strips next to the light are narrow: the third one of each channel is the light.
    parts = _arch(face, materials)
    # Marks of danger on its feet: here one falls.
    for side in (-1, 1):
        for i in range(6):
            y = 0.35 + i * 0.62
            stripe = [(side * (WALL - 2.55), y), (side * (WALL - 1.55), y + 0.62), (side * (WALL - 1.55), y + 0.93), (side * (WALL - 2.55), y + 0.31)]
            quad = [(x, height, south + 0.012) for x, height in stripe]
            parts.append(faces(YELLOW, [quad if side > 0 else quad[::-1]], METRES))
    return parts


def _digit(number):
    """A number as straight strokes, 1 wide and 1.8 high, from its lower left corner."""
    w, h, t = 1.0, 1.8, 0.24
    strokes = {"a": ((0.12, h - t), (w - 0.12, h - t), (w, h - 0.12), (w - 0.12, h), (0.12, h), (0, h - 0.12)),
               "d": ((0.12, 0), (w - 0.12, 0), (w, 0.12), (w - 0.12, t), (0.12, t), (0, 0.12)),
               "g": ((0.1, h / 2 - t / 2), (w - 0.1, h / 2 - t / 2), (w - 0.1, h / 2 + t / 2), (0.1, h / 2 + t / 2)),
               "f": ((0, h / 2 + 0.06), (t, h / 2 + 0.06), (t, h - 0.16), (0, h - 0.16)), "e": ((0, 0.16), (t, 0.16), (t, h / 2 - 0.06), (0, h / 2 - 0.06)),
               "b": ((w - t, h / 2 + 0.06), (w, h / 2 + 0.06), (w, h - 0.16), (w - t, h - 0.16)),
               "c": ((w - t, 0.16), (w, 0.16), (w, h / 2 - 0.06), (w - t, h / 2 - 0.06))}
    return [np.array(strokes[key]) for key in {0: "abcdef", 1: "bc", 2: "abged", 3: "abgcd", 4: "fgbc", 5: "afgcd", 6: "afgedc", 7: "abc", 8: "abcdefg", 9: "abcdfg"}[number]]


def _sign(number, x, y, z, size, material=PAINT):
    """Two figures on a wall that looks at +Z."""
    quads = []
    for figure, left in ((0, -1.3), (number, 0.3)):
        for stroke in _digit(figure):
            quads.append([(x + (left + u) * size, y + v * size, z) for u, v in stroke])
    return faces(material, quads, METRES)


def _door():
    """A gate for machines, seen from +Z: the enemies come through these."""
    half, high, front = 3.5, 4.5, DEPTH
    arch = [(-half, 0), (-half, high - 1.0), (-half + 1.0, high), (half - 1.0, high), (half, high - 1.0), (half, 0)]
    wide, top = 4.55, GALLERY - 0.25
    parts = []
    # The wall around the arch.
    for a, b, c, d in (((-wide, 0), (-half, 0), (-half, high - 1.0), (-wide, high - 1.0)), ((half, 0), (wide, 0), (wide, high - 1.0), (half, high - 1.0)),
                       ((-wide, high - 1.0), (-half, high - 1.0), (-half + 1.0, high), (-wide, high)),
                       ((half, high - 1.0), (wide, high - 1.0), (wide, high), (half - 1.0, high)), ((-wide, high), (wide, high), (wide, top), (-wide, top))):
        parts.append(faces(WHITE, [[(x, y, front) for x, y in (a, b, c, d)]], METRES))
    for (x0, y0), (x1, y1) in zip(arch, arch[1:]):
        parts.append(faces(DARK, [[(x0, y0, front), (x0, y0, 0.6), (x1, y1, 0.6), (x1, y1, front)]], METRES))
        # The line of light around it, set into the edge.
        way = np.array([x1 - x0, y1 - y0]) / np.hypot(x1 - x0, y1 - y0)
        out = np.array([-way[1], way[0]])
        for near, far, material in ((0.0, 0.10, DARK), (0.10, 0.20, NEON), (0.20, 0.30, DARK)):
            quad = [(x0, y0) + out * near, (x1, y1) + out * near, (x1, y1) + out * far, (x0, y0) + out * far]
            parts.append(faces(material, [[(x, y, front + 0.012) for x, y in quad]], METRES))
    # Its two leaves, with marks of yellow and black at the joint.
    for side in (-1, 1):
        leaf = [(0.06, 0), (half, 0), (half, high - 1.0), (half - 1.0, high), (0.06, high)]
        parts += prism(BLUE, [(side * x, y) for x, y in leaf], (0, 0, 0.55), (1, 0, 0), (0, 1, 0), (0, 0, 0.25), METRES)
        parts += prism(DARK, [(side * x, y) for x, y in ((0.75, 0.5), (2.9, 0.5), (2.9, 1.9), (0.75, 1.9))], (0, 0, 0.8), (1, 0, 0), (0, 1, 0), (0, 0, 0.1), METRES)
        parts += prism(DARK, [(side * x, y) for x, y in ((0.75, 2.3), (2.9, 2.3), (2.9, 3.0), (2.2, 3.7), (0.75, 3.7))], (0, 0, 0.8), (1, 0, 0), (0, 1, 0), (0, 0, 0.1), METRES)
        for i in range(8):
            y = 0.1 + i * 0.56
            quad = [(side * 0.08, y, 0.815), (side * 0.55, y + 0.3, 0.815), (side * 0.55, y + 0.58, 0.815), (side * 0.08, y + 0.28, 0.815)]
            if y + 0.58 < high:
                parts.append(faces(YELLOW, [quad if side > 0 else quad[::-1]], METRES))
    parts.append(faces(LAMP, [[(-1.6, high + 0.42, front + 0.02), (1.6, high + 0.42, front + 0.02), (1.6, high + 0.6, front + 0.02), (-1.6, high + 0.6, front + 0.02)]], 1.0))
    for side in (-1, 1):
        # Back to the wall.
        quad = [(side * wide, 0, front), (side * wide, 0, 0), (side * wide, top, 0), (side * wide, top, front)]
        parts.append(faces(WHITE, [quad if side > 0 else quad[::-1]], METRES))
    return parts


def _machines(kind):
    """A stretch of wall with an alcove full of machines, that looks at +Z."""
    wide, top, half, low, high, back = 4.55, GALLERY - 0.25, 3.85, 0.55, 4.55, 0.7
    parts, front = [], DEPTH
    hole = [(-half, low + 0.7), (-half + 0.7, low), (half - 0.7, low), (half, low + 0.7), (half, high - 0.7), (half - 0.7, high), (-half + 0.7, high),
            (-half, high - 0.7)]
    rim = [(-wide, low + 0.7), (-half + 0.7, 0), (half - 0.7, 0), (wide, low + 0.7), (wide, high - 0.7), (half - 0.7, top), (-half + 0.7, top), (-wide, high - 0.7)]
    for i in range(8):
        (ax, ay), (bx, by), (cx, cy), (dx, dy) = hole[i], hole[(i + 1) % 8], rim[(i + 1) % 8], rim[i]
        parts.append(faces(WHITE, [[(dx, dy, front), (cx, cy, front), (bx, by, front), (ax, ay, front)]], METRES))
        parts.append(faces(DARK, [[(ax, ay, front), (bx, by, front), (bx, by, back), (ax, ay, back)]], METRES))
    for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
        i = {(-1, -1): 0, (1, -1): 2, (1, 1): 4, (-1, 1): 6}[x, y]
        corner = (x * wide, 0 if y < 0 else top, front)
        parts.append(faces(WHITE, [[(*rim[i], front), corner, (*rim[i + 1], front)]], METRES))
    parts.append(faces(DARK, [[(x, y, back) for x, y in hole]], METRES))
    # A line of light under its upper edge, and a warm lamp inside.
    parts.append(faces(NEON, [[(-half + 0.8, high + 0.22, front + 0.012), (half - 0.8, high + 0.22, front + 0.012),
                               (half - 0.8, high + 0.30, front + 0.012), (-half + 0.8, high + 0.30, front + 0.012)]], 1.0))
    parts.append(faces(WORK, [[(-2.6, high - 0.01, 1.35), (2.6, high - 0.01, 1.35), (2.6, high - 0.01, 1.6), (-2.6, high - 0.01, 1.6)]], 1.0))
    for side in (-1, 1):
        quad = [(side * wide, 0, front), (side * wide, 0, 0), (side * wide, top, 0), (side * wide, top, front)]
        parts.append(faces(WHITE, [quad if side > 0 else quad[::-1]], METRES))
    if kind == 0:
        # Tanks on their feet, joined by a pipe.
        for x in (-2.55, -1.0, 0.55):
            tank = [(0.05, 0), (0.42, 0.10), (0.60, 0.36), (0.60, 0.62), (0.63, 0.62), (0.63, 0.78), (0.60, 0.78), (0.60, 2.3), (0.63, 2.3), (0.63, 2.46),
                    (0.60, 2.46), (0.60, 2.72), (0.42, 3.0), (0.05, 3.1)]
            parts += placed([lathe(STEEL, tank, 14, METRES)], translation(x, 0.8, 1.55) @ tipped(-90, 0))
            parts += placed([lathe(AMBER, [(0.615, 1.25), (0.615, 1.62)], 14, METRES)], translation(x, 0.8, 1.55) @ tipped(-90, 0))
        parts.append(tube(BLUE, [(-2.55, 3.8, 1.55), (-2.55, 4.15, 1.55), (1.5, 4.15, 1.55), (1.5, 1.2, 1.55), (2.0, 1.2, 1.55)], 0.11, 8))
    else:
        # Pipes that come through, with their joints.
        for y, radius, material in ((1.25, 0.30, STEEL), (2.0, 0.2, AMBER), (2.6, 0.2, STEEL), (3.35, 0.32, DARK)):
            parts.append(tube(material, [(-half, y, 1.35), (1.3, y, 1.35)], radius, 10))
            for x in (-2.9, -0.9, 1.0):
                parts.append(tube(DARK, [(x - 0.12, y, 1.35), (x + 0.12, y, 1.35)], radius + 0.06, 10))
    # Beside them, a cabinet with its screens.
    parts += slab(WHITE, (1.75, low, back), (3.55, 3.9, 1.95), METRES, 0.1)
    parts.append(faces("kit_screen", [[(2.0, 2.35, 1.965), (3.3, 2.35, 1.965), (3.3, 3.15, 1.965), (2.0, 3.15, 1.965)]], 1.0))
    parts += slab(DARK, (1.95, 1.75, 1.9), (3.35, 2.1, 2.25), METRES, 0.06)
    for i in range(3):
        parts += slab(DARK, (2.0, 0.85 + 0.22 * i, 1.9), (3.3, 0.95 + 0.22 * i, 1.985), METRES)
    return parts


def _bay(low, number=None):
    """A stretch of wall between two ribs, that looks at +Z from the plane of the wall: its lower part, the gallery,
    the wall over it and the slope with its lamps. number: of its door, if it has one."""
    half = BAY / 2
    parts = list(low)
    # The gallery and its rail.
    parts += prism(DARK, [(0, -0.35), (DEPTH - 0.1, -0.35), (DEPTH + 0.35, -0.05), (DEPTH + 0.35, 0.18), (0, 0.18)], (-half, GALLERY, 0), (0, 0, 1), (0, 1, 0),
                   (BAY, 0, 0), METRES, caps=False)
    parts.append(faces(NEON, [[(-half + 1.0, GALLERY + 0.02, DEPTH + 0.36), (half - 1.0, GALLERY + 0.02, DEPTH + 0.36), (half - 1.0, GALLERY + 0.10, DEPTH + 0.36),
                               (-half + 1.0, GALLERY + 0.10, DEPTH + 0.36)]], 1.0))
    parts.append(faces(LAMP, [[(-3.6, GALLERY - 0.36, 1.5), (3.6, GALLERY - 0.36, 1.5), (3.6, GALLERY - 0.36, 1.75), (-3.6, GALLERY - 0.36, 1.75)]], 1.0))
    for height in (0.62, 1.15):
        parts.append(tube(STEEL, [(-half + 0.9, GALLERY + height, DEPTH + 0.2), (half - 0.9, GALLERY + height, DEPTH + 0.2)], 0.035, 6))
    for x in np.linspace(-half + 1.0, half - 1.0, 6):
        parts += slab(STEEL, (x - 0.035, GALLERY + 0.15, DEPTH + 0.16), (x + 0.035, GALLERY + 1.15, DEPTH + 0.24), METRES)
    # The wall over it: white panels around a dark one, with its number.
    low_y, high_y = GALLERY + 0.18, BEND
    parts.append(sheet(WHITE, (-half, low_y, 0), (BAY, 0, 0), (0, high_y - low_y, 0), METRES))
    parts += prism(DARK, [(-3.7, 0), (3.7, 0), (3.7, 3.0), (3.0, 3.7), (-3.0, 3.7), (-3.7, 3.0)], (0, low_y + 1.5, 0), (1, 0, 0), (0, 1, 0), (0, 0, 0.22), METRES)
    if number is not None:
        parts += prism(BLUE, [(-3.4, 0.3), (-0.6, 0.3), (0.4, 3.4), (-2.9, 3.4), (-3.4, 2.9)], (0, low_y + 1.5, 0.22), (1, 0, 0), (0, 1, 0), (0, 0, 0.06), METRES)
        parts.append(_sign(number, 1.9, low_y + 2.2, 0.232, 1.15))
    else:
        # The air comes in through these.
        for i in range(6):
            y = low_y + 1.95 + i * 0.5
            parts += prism(STEEL, [(0, 0), (0.34, -0.16), (0.40, -0.10), (0.06, 0.20), (0, 0.20)], (-3.2, y, 0.2), (0, 0, 1), (0, 1, 0), (6.4, 0, 0), METRES)
    parts += slab(WHITE, (-half, high_y - 0.9, 0), (half, high_y - 0.35, 0.5), METRES, 0.15)
    # The slope: two long lamps in frames.
    foot, top = np.array([0.0, BEND, 0.0]), np.array([0.0, CEILING, WALL - FLAT])
    up = (top - foot) / np.linalg.norm(top - foot)
    out = np.array([0.0, -up[2], up[1]])
    parts.append(sheet(WHITE, foot + (-half, 0, 0), (BAY, 0, 0), top - foot, METRES))
    for at in (3.6, 8.4):
        base = foot + up * at
        frame = [(-3.9, -0.62), (-3.5, -1.02), (3.5, -1.02), (3.9, -0.62), (3.9, 0.62), (3.5, 1.02), (-3.5, 1.02), (-3.9, 0.62)]
        parts += prism(DARK, frame, base, (1, 0, 0), up, out * 0.28, METRES)
        light = [base + out * 0.29 + np.array([x, 0, 0]) + up * v for x, v in ((-3.3, -0.22), (3.3, -0.22), (3.3, 0.22), (-3.3, 0.22))]
        parts.append(faces("slope_lamp", [light], 1.0))
    return parts


def _walls():
    door, machines, parts, doors, count = _door(), [_machines(0), _machines(1)], [], 0, 0
    for side, bays in ((-1, WEST_BAYS), (1, EAST_BAYS)):
        for i, kind in enumerate(bays):
            if kind == "door":
                doors += 1
                bay = _bay(door, doors)
            else:
                count += 1
                bay = _bay(machines[count % 2])
            parts += placed(bay, translation(side * WALL, 0, RIBS[0] - BAY / 2 + i * BAY) @ turn(-90 * side))
    return parts


def _south():
    """The gate that leads into the station, behind the start, and the control room over it."""
    parts, half, high = [], 7.5, 7.6
    machine = _machines(0)
    place = translation(0, 0, SOUTH) @ turn(180)
    for x in (-13.6, 13.6):
        parts += placed(machine, translation(x, 0, 0))
    for side in (-1, 1):
        parts += slab(WHITE, (side * 24.0 - 5.8, 0, 0), (side * 24.0 + 5.8, GALLERY - 0.25, DEPTH), METRES)
    # What closes them, over their heads.
    parts += slab(DARK, (-WALL, GALLERY - 0.35, 0), (-9.0, GALLERY + 0.18, DEPTH + 0.3), METRES, 0.1)
    parts += slab(DARK, (9.0, GALLERY - 0.35, 0), (WALL, GALLERY + 0.18, DEPTH + 0.3), METRES, 0.1)
    parts.append(sheet(WHITE, (-WALL, 5.3, 0.5), (2 * WALL, 0, 0), (0, CEILING - 5.3, 0), METRES))
    arch = [(-half, 0), (-half, high - 1.6), (-half + 1.6, high), (half - 1.6, high), (half, high - 1.6), (half, 0)]
    for inner, outer, material, front in ((0.0, 0.5, DARK, 2.3), (0.5, 0.62, NEON, 2.3), (0.62, 1.5, WHITE, 2.3)):
        a, b = _offset(arch, inner), _offset(arch, outer)
        for i in range(5):
            quad = [(*a[i], front), (*a[i + 1], front), (*b[i + 1], front), (*b[i], front)]
            parts.append(faces(material, [quad], METRES))
    outer = _offset(arch, 1.5)
    for i in range(5):
        parts.append(faces(WHITE, [[(*outer[i], 2.3), (*outer[i + 1], 2.3), (*outer[i + 1], 0.0), (*outer[i], 0.0)]], METRES))
        parts.append(faces(DARK, [[(*arch[i], 2.3), (*arch[i], 1.0), (*arch[i + 1], 1.0), (*arch[i + 1], 2.3)]], METRES))
    # Its leaf, in long pieces that go up.
    for i in range(5):
        y0, y1 = i * high / 5, (i + 1) * high / 5 - 0.07
        cut = max(0.0, y1 - (high - 1.6))
        start = max(0.0, y0 - (high - 1.6))
        parts += prism(BLUE if i in (1, 2) else DARK, [(-half + start, y0), (half - start, y0), (half - cut, y1), (-half + cut, y1)], (0, 0, 0.9), (1, 0, 0), (0, 1, 0), (0, 0, 0.3), METRES)
    parts.append(_sign(0, 0.0, 1.9, 1.215, 1.5))
    for i in range(20):
        x = -7.2 + i * 0.75
        parts.append(faces(YELLOW, [[(x, 0.35, 1.212), (x + 0.36, 0.35, 1.212), (x + 0.72, 1.1, 1.212), (x + 0.36, 1.1, 1.212)]], METRES))
    # The control room: a long window with its lights on.
    y0, y1, wide = 10.6, 14.4, 11.0
    parts += _arch([(0, 0.5), (0, 2.9), (-0.5, 3.1), (-0.5, 0.5)], [DARK, WHITE, WHITE, None],
                   [(-wide, y0), (-wide - 0.6, y1), (wide + 0.6, y1), (wide, y0)][::-1], closed=True)
    parts.append(sheet("booth", (-wide - 0.6, y0, 0.52), (2 * wide + 1.2, 0, 0), (0, y1 - y0, 0), 1.0))
    for x in np.linspace(-wide, wide, 9)[1:-1]:
        parts += slab(DARK, (x - 0.09, y0, 2.5), (x + 0.09, y1, 2.7), METRES)
    for x in np.linspace(-9.6, 9.6, 8):
        parts += slab(DARK, (x - 0.9, y0, 1.2), (x + 0.9, y0 + 1.05, 1.9), METRES)
        parts.append(faces("kit_screen", [[(x - 0.7, y0 + 1.15, 1.5), (x + 0.7, y0 + 1.15, 1.5), (x + 0.7, y0 + 1.8, 1.4), (x - 0.7, y0 + 1.8, 1.4)]], 1.0))
    for x in (-20.0, 20.0):
        parts += placed([part for part in prism(DARK, [(-4.2, -3.2), (4.2, -3.2), (4.2, 2.2), (3.2, 3.2), (-3.2, 3.2), (-4.2, 2.2)], (0, 0, 0), (1, 0, 0), (0, 1, 0),
                                                (0, 0, 0.25), METRES)], translation(x, 11.6, 0.5))
        for y in (9.6, 11.6, 13.6):
            parts.append(faces("slope_lamp", [[(x - 3.0, y - 0.3, 0.77), (x + 3.0, y - 0.3, 0.77), (x + 3.0, y + 0.3, 0.77), (x - 3.0, y + 0.3, 0.77)]], 1.0))
    parts += slab(DARK, (-WALL, 8.6, 0.4), (WALL, 9.1, 0.9), METRES, 0.1)
    return placed(parts, place)


def _girder(material, start, end, high, wide, step):
    """An open beam: four bars and the ones that cross them, along X or Z."""
    start, end = np.asarray(start, float), np.asarray(end, float)
    way = (end - start) / np.linalg.norm(end - start)
    side = np.cross(way, (0, 1, 0))
    parts, count = [], max(int(round(np.linalg.norm(end - start) / step)), 1)
    corners = [side * (s * wide / 2) + np.array([0, u * high / 2, 0]) for s, u in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    for corner in corners:
        parts += _bar(material, start + corner, end + corner, 0.22)
    for i in range(count):
        a, b = start + (end - start) * i / count, start + (end - start) * (i + 1) / count
        for s in (0, 1):
            low, top = corners[s], corners[3 - s]
            parts += _bar(material, *((a + low, b + top) if i % 2 == 0 else (a + top, b + low)), 0.13)
    return parts


def _bar(material, start, end, size):
    start, end = np.asarray(start, float), np.asarray(end, float)
    way = end - start
    side = np.cross(way, (0, 1, 0) if abs(way[1]) < 0.95 * np.linalg.norm(way) else (1, 0, 0))
    side /= np.linalg.norm(side)
    up = np.cross(side, way) / np.linalg.norm(way)
    h = size / 2
    return prism(material, [(-h, -h), (h, -h), (h, h), (-h, h)], start, side, up, way, METRES, caps=False)


def _ceiling():
    parts, long = [], SOUTH - NORTH
    parts.append(sheet(DARK, (-FLAT, CEILING, NORTH), (2 * FLAT, 0, 0), (0, 0, long), METRES))
    for i in range(6):
        z = RIBS[0] - BAY / 2 + i * BAY
        for x in (-13.6, 0.0, 13.6):
            half = 3.6 if x else 4.6
            parts += prism(WHITE, [(-half, 0), (-half + 0.6, -0.55), (half - 0.6, -0.55), (half, 0)], (x, CEILING, z - 3.9), (1, 0, 0), (0, 1, 0), (0, 0, 7.8), METRES)
            parts.append(sheet("slope_lamp", (x - 0.3, CEILING - 0.56, z - 3.3), (0.6, 0, 0), (0, 0, 6.6), 1.0))
    for x in (-6.9, 6.9):
        parts += _girder(STEEL, (x, CEILING - 1.3, NORTH + 0.5), (x, CEILING - 1.3, SOUTH - 0.5), 1.5, 1.0, 2.75)
        parts.append(tube(DARK, [(x * 1.35, CEILING - 0.5, NORTH + 0.5), (x * 1.35, CEILING - 0.5, SOUTH - 0.5)], 0.28, 10))
    # The rails of the cranes.
    for side in (-1, 1):
        parts += _bar(DARK, (side * 24.4, 14.0, NORTH + 0.6), (side * 24.4, 14.0, SOUTH - 0.6), 0.55)
        for z in RIBS:
            parts += _bar(DARK, (side * 24.4, 14.0, z), (side * 26.8, 14.0, z), 0.5)
    return parts


def _cranes():
    parts = []
    for z, hook, low in CRANES:
        for off in (-0.85, 0.85):
            parts += _girder(CRANE, (-24.2, 15.0, z + off), (24.2, 15.0, z + off), 1.25, 0.3, 2.4)
        for side in (-1, 1):
            parts += slab(DARK, (side * 24.4 - 0.55, 14.2, z - 1.6), (side * 24.4 + 0.55, 15.5, z + 1.6), METRES, 0.15)
        parts += slab(DARK, (hook - 1.3, 14.9, z - 1.4), (hook + 1.3, 16.3, z + 1.4), METRES, 0.2)
        parts += slab(CRANE, (hook - 0.75, 13.9, z - 0.7), (hook + 0.75, 14.95, z + 0.7), METRES, 0.15)
        for off in (-0.3, 0.3):
            parts.append(tube(DARK, [(hook + off, 14.0, z), (hook + off * 0.6, low + 0.9, z)], 0.035, 5))
        parts += slab(CRANE, (hook - 0.42, low + 0.35, z - 0.3), (hook + 0.42, low + 1.0, z + 0.3), METRES, 0.1)
        parts.append(tube(STEEL, [(hook, low + 0.4, z), (hook + 0.2, low + 0.12, z), (hook + 0.08, low - 0.12, z), (hook - 0.16, low - 0.06, z)], 0.07, 6))
    return parts


# --- The floor -------------------------------------------------------------------------------------------------------

def _cut(part, polygon):
    """What of a flat part is inside of a convex polygon (x, z) and what is not."""
    polygon = np.asarray(polygon, float)
    middle, rest = polygon.mean(0), []
    for a, b in zip(polygon, np.roll(polygon, -1, 0)):
        if len(part.tris) == 0:
            break
        way = b - a
        normal = np.array([-way[1], 0.0, way[0]]) / np.hypot(*way)
        offset = normal[0] * a[0] + normal[2] * a[1]
        if normal[0] * middle[0] + normal[2] * middle[1] < offset:
            normal, offset = -normal, -offset
        out = mesh.clip(part, -normal, -offset)
        rest.append(out.keep(_wide(out)))
        part = mesh.clip(part, normal, offset)
        part = part.keep(_wide(part))
    return part, [piece for piece in rest if len(piece.tris)]


def _wide(part):
    return mesh.areas_and_normals(part)[0] > 1e-7


def _flat(material, polygons):
    """Polygons of the floor, given by their corners (x, z)."""
    count, size = polygons.shape[:2]
    p = np.stack([polygons[..., 0], 0 * polygons[..., 0], polygons[..., 1]], 2).reshape(-1, 3)
    first = np.arange(count)[:, None] * size
    part = Part(material, p, np.tile([0.0, 1.0, 0.0], (len(p), 1)), np.zeros((len(p), 2)),
                np.concatenate([first + [0, i, i + 1] for i in range(1, size - 1)]))
    facing = mesh.areas_and_normals(part)[1][:, 1]
    part.tris[facing < 0] = part.tris[facing < 0][:, ::-1]
    return part.keep(_wide(part))


class Ground:
    """A floor made of pieces that do not overlap: whatever is laid on it takes the place of what was there."""

    def __init__(self, low, high):
        self.pieces = [sheet(DECK, (low[0], 0, low[1]), (0, 0, high[1] - low[1]), (high[0] - low[0], 0, 0), DECK_METRES)]

    def lay(self, polygon, material):
        polygon = np.asarray(polygon, float)
        low, high = polygon.min(0), polygon.max(0)
        box = [(low[0], low[1]), (high[0], low[1]), (high[0], high[1]), (low[0], high[1])]
        pieces = []
        for part in self.pieces:
            x, z = part.p[:, 0], part.p[:, 2]
            if x.max() <= low[0] or x.min() >= high[0] or z.max() <= low[1] or z.min() >= high[1]:
                pieces.append(part)
                continue
            # First its square: the cuts of a round one would go all over the floor.
            near, rest = _cut(part, box)
            inside, around = _cut(near, polygon) if len(near.tris) else (near, [])
            pieces += rest + around
            if len(inside.tris):
                inside.material = material
                pieces.append(inside)
        self.pieces = pieces

    def strip(self, points, width, material):
        """A line of that width through some points (x, z)."""
        for a, b in zip(points, points[1:]):
            a, b = np.asarray(a, float), np.asarray(b, float)
            way = (b - a) / np.hypot(*(b - a))
            side = np.array([-way[1], way[0]]) * width / 2
            self.lay([a - side, b - side, b + side, a + side], material)

    def light(self, points, width=0.13):
        """A line of light in its dark channel."""
        self.strip(points, width * 2.9, "deck_channel")
        self.strip(points, width, NEON)

    def pad(self, x, z, rings, sides=56):
        """Circles one inside of another, in the square around them. rings: radius and material, from the largest."""
        radius = rings[0][0]
        box = np.array([(-1, -1), (1, -1), (1, 1), (-1, 1)]) * radius + (x, z)
        angles = np.arange(sides + 1) / sides * 2 * np.pi
        way = np.stack([np.cos(angles), np.sin(angles)], 1)
        pieces = []
        for part in self.pieces:
            inside, around = _cut(part, box)
            pieces += around
            if len(inside.tris):
                ground = inside.material
        circles = [(way / np.abs(way).max(1, keepdims=True) * radius, ground)] + [(way * r, material) for r, material in rings]
        for (outer, _), (inner, _), material in zip(circles, circles[1:], [ground] + [material for _, material in rings]):
            quads = np.stack([outer[:-1], inner[:-1], inner[1:], outer[1:]], 1) + (x, z)
            pieces.append(_flat(material, quads))
        last, material = circles[-1]
        pieces.append(_flat(material, np.stack([last[1:], last[:-1], np.zeros((sides, 2))], 1) + (x, z)))
        self.pieces = pieces

    def parts(self):
        for part in self.pieces:
            part.material += FLOOR
            part.p[:, 1] = 0.0
            part.n[:] = (0, 1, 0)
            part.uv[:] = part.p[:, [0, 2]] / DECK_METRES
        return self.pieces


def _floor():
    ground = Ground((-WALL, NORTH - 3.4), (WALL, SOUTH))
    # The lane of the ships, from the gate to the opening.
    ground.lay([(-4.6, NORTH), (4.6, NORTH), (4.6, SOUTH), (-4.6, SOUTH)], LANE)
    # A walk of grating before the walls.
    for side in (-1, 1):
        x = side * 25.1
        ground.lay([(x - 0.75, NORTH), (x + 0.75, NORTH), (x + 0.75, SOUTH), (x - 0.75, SOUTH)], "deck_grate")
        ground.strip([(side * 24.2, NORTH), (side * 24.2, SOUTH)], 0.16, YELLOW)
    for x, z, radius, _number, _turn in PADS:
        ground.pad(x, z, ((radius, MARK), (radius - 0.3, "deck_channel"), (radius - 0.42, NEON), (radius - 0.60, "deck_channel"),
                          (radius - 0.72, LANE), (radius * 0.56, YELLOW), (radius * 0.56 - 0.2, LANE)))
    for x, z, radius, number, _turn in PADS:
        side = np.sign(x)
        # The way to it.
        for off in (-1.9, 1.9):
            ground.strip([(side * 4.6, z + off), (x - side * np.sqrt(radius ** 2 - off ** 2), z + off)], 0.16, YELLOW)
        # Marks around it, one for each eighth.
        for k in range(8):
            a = np.radians(k * 45 + 22.5)
            way = np.array([np.cos(a), np.sin(a)])
            middle = np.array([x, z])
            ground.strip([middle + way * (radius - 1.9), middle + way * (radius - 1.05)], 0.34, MARK)
        # Its number, read from the lane.
        for figure, left in ((0, -1.3), (number, 0.3)):
            for stroke in _digit(figure):
                u, v = (stroke[:, 0] + left) * 1.0, stroke[:, 1] - 0.9
                ground.lay(np.stack([x - side * (radius * 0.75 + v), z - side * u], 1), MARK)
    # The lights of the lane, and the arrows that lead out.
    for side in (-1, 1):
        ground.light([(side * 4.6, NORTH), (side * 4.6, SOUTH - 2.6)], 0.16)
    for z in np.arange(NORTH + 6.0, SOUTH - 5.0, 5.5):
        for side in (-1, 1):
            ground.lay([(0, z), (side * 1.5, z + 1.1), (side * 1.5, z + 1.75), (0, z + 0.65)][::side], MARK)
            ground.lay([(side * 1.72, z + 1.26), (side * 2.0, z + 1.47), (side * 2.0, z + 2.12), (side * 1.72, z + 1.91)], NEON)
    # Here one falls.
    ground.lay([(-WALL, NORTH + 1.0), (WALL, NORTH + 1.0), (WALL, NORTH + 2.1), (-WALL, NORTH + 2.1)], "deck_channel")
    for x in np.arange(-25.6, 25.4, 1.3):
        ground.lay([(x, NORTH + 2.1), (x + 0.65, NORTH + 2.1), (x + 1.3, NORTH + 1.0), (x + 0.65, NORTH + 1.0)], YELLOW)
    ground.light([(-25.4, NORTH + 0.55), (25.4, NORTH + 0.55)], 0.16)
    return ground.parts()


# --- What stands on it -----------------------------------------------------------------------------------------------

def _steps():
    """A stair on wheels, that goes up towards -Z."""
    parts = []
    for i in range(6):
        parts += slab(DARK, (-0.5, 0.28 * i + 0.22, 1.2 - 0.42 * i), (0.5, 0.28 * i + 0.30, 1.66 - 0.42 * i), METRES)
    parts += slab(DARK, (-0.55, 1.92, -1.9), (0.55, 2.02, -0.9), METRES)
    for x in (-0.55, 0.55):
        parts += _bar(CRANE, (x, 0.2, 1.75), (x, 1.95, -0.9), 0.12) + _bar(CRANE, (x, 1.95, -0.85), (x, 1.95, -1.95), 0.12)
        parts += _bar(CRANE, (x, 0.12, -1.8), (x, 1.95, -1.8), 0.1) + _bar(CRANE, (x, 0.12, -1.8), (x, 0.2, 1.75), 0.1)
        parts.append(tube(STEEL, [(x, 0.25, 1.6), (x, 1.2, 1.55), (x, 2.95, -0.95), (x, 2.95, -1.8), (x, 2.0, -1.85)], 0.035, 6))
        for z in (-1.6, 1.5):
            parts += placed([lathe(RUBBER, [(0.01, -0.06), (0.17, -0.06), (0.17, 0.06), (0.01, 0.06)], 12, METRES)], translation(x * 1.15, 0.17, z) @ turn(90))
    return parts


def _engine():
    """An engine out of its ship, on a stand with wheels. It is off."""
    parts = placed(ships.nacelle(AMBER, 0.80, 5.6, DARK, DARK), translation(0, 1.55, -2.8))
    for z in (-1.7, 1.5):
        parts += prism(DARK, [(-1.05, 0.2), (1.05, 0.2), (0.75, 1.15), (0.45, 0.88), (-0.45, 0.88), (-0.75, 1.15)], (0, 0, z - 0.16), (1, 0, 0), (0, 1, 0), (0, 0, 0.32), METRES)
        for x in (-0.95, 0.95):
            parts += placed([lathe(RUBBER, [(0.01, -0.09), (0.21, -0.09), (0.21, 0.09), (0.01, 0.09)], 12, METRES)], translation(x, 0.21, z) @ turn(90))
    for x in (-0.6, 0.6):
        parts += _bar(AMBER, (x, 0.35, -2.2), (x, 0.35, 2.1), 0.16)
    return parts


def _hoses():
    """From the walls to the ships, along the floor."""
    parts = []
    for points in (((-25.6, -8.5), (-23.4, -9.1), (-21.2, -11.6), (-18.8, -11.0)), ((-25.6, 14.4), (-23.2, 15.4), (-20.4, 17.2), (-17.8, 15.6)),
                   ((25.6, -8.2), (22.8, -8.4), (20.4, -6.4), (18.2, -7.8))):
        points = np.array(points)
        steps = np.linspace(0, len(points) - 1, 22)
        # A curve through them.
        curve = []
        for step in steps:
            i = min(int(step), len(points) - 2)
            t = step - i
            a, b, c, d = points[max(i - 1, 0)], points[i], points[i + 1], points[min(i + 2, len(points) - 1)]
            curve.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
        curve = np.array(curve)
        for off, material in ((0.0, RUBBER), (0.24, AMBER)):
            parts.append(tube(material, np.c_[curve[:, 0], np.full(len(curve), 0.085), curve[:, 1] + off], 0.085, 6))
    return parts


def _ships():
    parts = []
    last, canopy = _last_ship()
    for (x, z, _radius, _number, degrees), ship in zip(PADS, (_thing("ship_1", ships.courier(BLUE)), ships.hauler(AMBER), last)):
        parts += placed(ship, translation(x, 0, z) @ turn(degrees))
    parts += placed(_thing("canopy", canopy) + _thing("cockpit", _cockpit()) + _mounted(), _at_last_ship())
    parts += _thing("speaker_seat", placed(speaker(), _at_last_ship() @ translation(0, 1.87, -1.26)))
    parts += _thing("engine", placed(_engine(), translation(ENGINE[0], 0, ENGINE[1]) @ turn(ENGINE[2])))
    return parts + _thing("ship_1", placed(_steps(), translation(STEPS[0], 0, STEPS[1]) @ turn(STEPS[2])))


# --- What the story moves, shows or hides ----------------------------------------------------------------------------

def _thing(name, parts):
    """Those parts as a node of their own, with that name."""
    for part in parts:
        part.material += THING + name
    return parts


def _at_last_ship():
    x, z, _radius, _number, degrees = PADS[2]
    return translation(x, 0, z) @ turn(degrees)


def _last_ship():
    """The one of the third pad, for the one who is missing: with its cockpit open, and apart from it, its canopy."""
    ship, canopy = ships.courier(AMBER, engines=(-1,), whole=False)
    half, front, back, _, low = PIT
    # Its back has a hole there.
    kept = []
    for part in ship:
        rest, inside = [], part
        for normal, offset in (((1, 0, 0), -half), ((-1, 0, 0), -half), ((0, 0, 1), front), ((0, 0, -1), -back), ((0, 1, 0), low)):
            normal = np.array(normal, float)
            if len(inside.tris) == 0:
                break
            out = mesh.clip(inside, -normal, -offset)
            rest.append(out.keep(_wide(out)))
            inside = mesh.clip(inside, normal, offset)
            inside = inside.keep(_wide(inside))
        kept += [part] if len(inside.tris) == 0 else [piece for piece in rest if len(piece.tris)]
    return kept, canopy


def _cockpit():
    """Two seats, one behind the other, in a tub with its edge."""
    half, front, back, floor, _ = PIT
    parts = []
    # Its walls, that look inwards, up to the hull: their upper edge follows it.
    edge = lambda z: float(np.interp(z, (-4.8, -3.0, -0.6), (1.99, 2.35, 2.70)))
    for side in (-1, 1):
        quad = [(side * half, floor, front), (side * half, floor, back), (side * half, edge(back), back), (side * half, edge(front), front)]
        parts.append(faces(DARK, [quad if side > 0 else quad[::-1]], METRES))
        parts.append(tube(CRANE, [(side * half, edge(front) + 0.03, front), (side * half, edge(back) + 0.03, back)], 0.045, 8))
        parts += _bar(NEON, (side * (half - 0.012), edge(front) - 0.14, front + 0.25), (side * (half - 0.012), edge(back) - 0.14, back - 0.2), 0.024)
    for z, turned in ((front, False), (back, True)):
        quad = [(-half, floor, z), (half, floor, z), (half, edge(z), z), (-half, edge(z), z)]
        parts.append(faces(DARK, [quad[::-1] if turned else quad], METRES))
        parts.append(tube(CRANE, [(-half, edge(z) + 0.03, z), (half, edge(z) + 0.03, z)], 0.045, 8))
    parts.append(sheet(DARK, (-half, floor, front), (0, 0, back - front), (2 * half, 0, 0), METRES))
    # The panel of who flies it.
    parts += prism(DARK, [(0, 0), (0.42, 0), (0.42, 0.42), (0, 0.72)], (-half + 0.01, 1.62, front + 0.02), (0, 0, 1), (0, 1, 0), (2 * half - 0.02, 0, 0), METRES)
    parts.append(faces("kit_screen", [[(-0.36, 2.095, front + 0.425), (0.36, 2.095, front + 0.425), (0.36, 2.30, front + 0.10), (-0.36, 2.30, front + 0.10)]], 1.0))
    for z, high in ((-2.72, 0.0), (-1.36, 0.14)):
        parts += placed(seat(), translation(0, floor + 0.12 + high, z))
    return parts


def _mounted():
    """The engine in its place, and what is lit of it."""
    place = translation(2.46, 2.02, 1.1)
    fire = [lathe(ships.EXHAUST, [(0.80 * 0.6, 5.6 * 0.895), (0.016, 5.6 * 0.875)], 20, METRES), lathe(NEON, [(0.80 * 0.965, 5.6 * 0.714), (0.80 * 0.965, 5.6 * 0.729)], 20, METRES)]
    return _thing("engine_on", placed(ships.nacelle(AMBER, 0.80, 5.6, DARK, DARK), place)) + _thing("engine_fire", placed(fire, place))


def _speaker_on_wall():
    x, y, z = SPEAKER
    parts = placed(speaker(), translation(x, y, z) @ turn(-90 - 12))
    return _thing("speaker", parts)


def _speaker_arm():
    """What holds it to the wall, and stays there."""
    x, y, z = SPEAKER
    return _bar(DARK, (x - 0.6, y + 0.12, z), (x - 0.02, y + 0.12, z), 0.12) + slab(DARK, (x - 0.62, y - 0.1, z - 0.24), (x - 0.48, y + 0.42, z + 0.24), METRES, 0.03)


def _small_number(number, size):
    """Its figures as flat strokes, with their middle at the origin."""
    figures = [int(c) for c in str(number)]
    quads, left = [], -(len(figures) * 1.3 - 0.3) / 2
    for k, figure in enumerate(figures):
        for stroke in _digit(figure):
            quads.append([((left + k * 1.3 + u) * size / 1.8, (v - 0.9) * size / 1.8, 0.0) for u, v in stroke])
    return quads


def token():
    """The piece of metal that says that someone is here: round, with its hole over its middle. It looks at +Z."""
    return [lathe("token", [(0.0, 0.0), (0.075, 0.0), (0.085, 0.004), (0.085, 0.012), (0.075, 0.016), (0.0, 0.016)], 14, METRES)]


def _board():
    """All who lived here, one hook for each. It looks at +Z, with its middle over the origin."""
    wide, tall = BOARD_SIZE
    low, parts = 0.95, []
    for x in (-wide / 2 + 0.25, wide / 2 - 0.25):
        parts += slab(SHELL, (x - 0.07, 0.0, -0.22), (x + 0.07, low + tall + 0.35, -0.08), METRES) + slab(SHELL, (x - 0.18, 0.0, -0.3), (x + 0.18, 0.05, 0.06), METRES)
    parts += slab(CASE, (-wide / 2, low, -0.10), (wide / 2, low + tall, 0.0), METRES, 0.05)
    inner = [(-wide / 2 + 0.08, low + 0.08), (wide / 2 - 0.08, low + tall - 0.36)]
    parts += slab("board_blue", (inner[0][0], inner[0][1], -0.02), (inner[1][0], inner[1][1], 0.012), METRES)
    parts += slab(CLOTH, (inner[0][0], low + tall - 0.32, -0.02), (inner[1][0], low + tall - 0.07, 0.014), METRES)
    hooks = [(-1.305 + 0.29 * (k % 10), low + 1.63 - 0.335 * (k // 10)) for k in range(40)] + [(0.13, low + 0.29)]
    numbers = []
    for k, (x, y) in enumerate(hooks):
        last = k == HOOKS - 1
        size = 1.7 if last else 1.0
        parts += _bar("token_hook", (x, y, 0.0), (x, y + 0.004, 0.05 * size), 0.014 * size) + _bar("token_hook", (x, y, 0.045 * size), (x, y + 0.03 * size, 0.05 * size), 0.012 * size)
        for quad in _small_number(k + 1, 0.12 if last else 0.066):
            numbers.append([(x + u - (0.27 if last else 0.0), y + v + (-0.045 if last else 0.062), 0.0145) for u, v, _ in quad])
        if not last:
            parts += placed(token(), translation(x, y - 0.052, 0.016 + 0.004 * (k % 3)) @ tipped((k * 37 % 11 - 5) * 1.2, 2))
    parts.append(faces(PAINT, numbers, 1.0))
    # The frame of the one that has nothing on it.
    x, y = hooks[-1]
    for a, b in (((-0.41, -0.17), (0.15, -0.17)), ((0.15, -0.17), (0.15, 0.08)), ((0.15, 0.08), (-0.41, 0.08)), ((-0.41, 0.08), (-0.41, -0.17))):
        parts += _bar(YELLOW, (x + a[0], y + a[1], 0.014), (x + b[0], y + b[1], 0.014), 0.014)
    # Its own lamp, on two arms.
    top = low + tall
    for x in (-1.0, 1.0):
        parts.append(tube(SHELL, [(x, top - 0.02, -0.05), (x, top + 0.28, 0.12), (x, top + 0.30, 0.42)], 0.028, 6))
    parts += slab(SHELL, (-1.35, top + 0.27, 0.36), (1.35, top + 0.36, 0.56), METRES, 0.03)
    parts.append(faces(WORK, [[(-1.28, top + 0.268, 0.41), (1.28, top + 0.268, 0.41), (1.28, top + 0.268, 0.51), (-1.28, top + 0.268, 0.51)]], 1.0))
    return parts


def _board_place():
    return translation(BOARD[0], 0, BOARD[1]) @ turn(-90)


def _line():
    """From wall to wall, broken in the middle by its circle, with its figure. Just over the floor."""
    quads, y = [], 0.012
    reach = 24.1
    for side in (-1, 1):
        a, b = side * (LINE_CIRCLE - 0.03), side * reach
        quads.append([(min(a, b), LINE - 0.22), (min(a, b), LINE + 0.22), (max(a, b), LINE + 0.22), (max(a, b), LINE - 0.22)])
    angles = np.linspace(0, 2 * np.pi, 41)
    ring = np.stack([np.cos(angles), np.sin(angles)], 1)
    middle = np.array([0.0, LINE])
    for a, b in zip(ring, ring[1:]):
        quads.append([middle + a * LINE_CIRCLE, middle + a * (LINE_CIRCLE - 0.22), middle + b * (LINE_CIRCLE - 0.22), middle + b * LINE_CIRCLE])
    for stroke in _digit(7):
        quads.append([(u * 1.0 - 0.5, LINE + 0.9 - v) for u, v in stroke])
    parts = []
    for material, height, size in (("deck_channel", 0.006, 0.09), (YELLOW, y, 0.0)):
        if size:
            shapes = [[(x0 - s * 0, z0) for x0, z0 in [(-reach, LINE - 0.31), (-reach, LINE + 0.31), (reach, LINE + 0.31), (reach, LINE - 0.31)] for s in (0,)]]
            shapes += [[middle, middle + b * (LINE_CIRCLE + size), middle + a * (LINE_CIRCLE + size)] for a, b in zip(ring, ring[1:])]
        else:
            shapes = quads
        for sides in {len(s) for s in shapes}:
            part = _flat(material + FLOOR, np.array([s for s in shapes if len(s) == sides], float))
            part.p[:, 1], part.uv[:] = height, part.p[:, [0, 2]] / DECK_METRES
            parts.append(part)
    return parts


def _lever():
    """What opens the mouth for the ships: a post with a long handle, that looks at +Z."""
    parts = slab(SHELL, (-0.55, 0.0, -0.35), (0.55, 0.14, 0.35), METRES, 0.05) + slab(CASE, (-0.40, 0.14, -0.24), (0.40, 0.98, 0.20), METRES, 0.08)
    parts += prism(SHELL, [(-0.24, 0.98), (0.20, 0.98), (0.10, 1.16), (-0.24, 1.30)], (-0.40, 0, 0), (0, 0, 1), (0, 1, 0), (0.80, 0, 0), METRES)
    parts += _bar(NEON, (-0.30, 0.86, 0.205), (0.30, 0.86, 0.205), 0.03)
    for i in range(5):
        x = -0.36 + i * 0.16
        parts.append(faces(YELLOW, [[(x, 0.22, 0.203), (x + 0.08, 0.22, 0.203), (x + 0.16, 0.42, 0.203), (x + 0.08, 0.42, 0.203)][::1]], METRES))
    for x in (-0.20, 0.20):
        parts += _bar(METAL, (x, 1.10, -0.02), (x, 1.78, -0.30), 0.06)
    parts.append(tube(CRANE, [(-0.30, 1.78, -0.30), (0.30, 1.78, -0.30)], 0.055, 10))
    return parts


def _of_the_story():
    parts = _thing("board", placed(_board(), _board_place())) + _thing("line", _line()) + _thing("lever", placed(_lever(), translation(LEVER[0], 0, LEVER[1])))
    return parts + _speaker_on_wall()


#: Of the things that have a name: the ones that throw their shadow on the light of the floor, and those that do in the story.
FROM_THE_START = ("ship_1", "container", "engine", "canopy", "speaker")
IN_THE_STORY = ("board", "cockpit", "engine_on", "speaker", "lever")


def story_lamps(lamps):
    """What is lit only then: the lamp of the board."""
    x, z = BOARD
    lamps.add(panel((x - 0.42, BOARD_SIZE[1] + 1.20, z), 0.12, 2.4), np.array([1.0, 0.86, 0.62]) * 26.0, 32)


def _cargo(props, names, size):
    parts = [part for part in loose(props, names)]
    for part in parts:
        if part.material == "flat_emitter_powerful_white":
            part.material = WORK
    return placed(parts, scaling(size))


# --- Outside ---------------------------------------------------------------------------------------------------------

def _outside():
    """The end of the floor, and the way of the ships: gates of light in line with the black hole."""
    parts = []
    edge = NORTH - 3.4
    parts += prism(DARK, [(-WALL, 0), (WALL, 0), (17.0, -9.0), (-17.0, -9.0)], (0, -0.02, edge), (1, 0, 0), (0, 0, 1), (0, -1.6, 0), METRES)
    for side in (-1, 1):
        parts += _bar(NEON, (side * (WALL - 0.4), 0.02, edge - 0.4), (side * 16.8, 0.02, edge - 8.8), 0.16)
    away = HOLE / -HOLE[2]
    start = np.array([0.0, 7.0, NORTH])
    gate = [(18.0, -11.5), (23.0, -6.5), (23.0, 6.5), (16.5, 13.0), (-16.5, 13.0), (-23.0, 6.5), (-23.0, -6.5), (-18.0, -11.5)]
    centers = [start + away * far for far in (44.0, 104.0)]
    line = _channel(1.0, 0.5)
    profile = [(-0.6, -0.9), (0.6, -0.9), (1.0, -0.6), *[(d, z * 1.0) for d, z in line], (1.0, 0.6), (0.6, 0.9), (-0.6, 0.9)]
    materials = [WHITE, WHITE, DARK, NEON, NEON, NEON, NEON, NEON, DARK, WHITE, WHITE, DARK]
    for center in centers:
        parts += _arch(profile, materials, gate, center, closed=True)
        # Seen from the hall: a line on the side that looks at it.
        near, far = _offset(gate, 0.12, True), _offset(gate, 0.45, True)
        parts.append(faces(NEON, [[(*far[i - 1], 0.92), (*near[i - 1], 0.92), (*near[i], 0.92), (*far[i], 0.92)] for i in range(len(gate))], 1.0))
        parts[-1].p += center
    corners = [np.array([side * 19.5, -10.2, 0.0]) for side in (-1, 1)]
    for corner in corners:
        ends = [np.array([np.sign(corner[0]) * 14.0, -0.9, edge - 7.5])] + [center + corner for center in centers]
        for a, b in zip(ends, ends[1:]):
            parts += _bar(WHITE, a, b, 1.1)
            for t in np.arange(0.5, np.linalg.norm(b - a), 5.0) / np.linalg.norm(b - a):
                at = a + (b - a) * t
                parts += slab(LAMP, at + (-0.22, 0.6, -0.22), at + (0.22, 1.0, 0.22), 1.0)
    return parts


# --- The level -------------------------------------------------------------------------------------------------------

def compose(props):
    parts = _ribs() + _portal() + _walls() + _south() + _ceiling() + _cranes() + _floor() + _ships() + _hoses() + _outside() + _speaker_arm() + _of_the_story()
    parts += backing("tile_painted_gun_metal", (-WALL - 3.0, -0.6, NORTH - 0.5), (WALL + 3.0, CEILING + 2.0, SOUTH + 2.0), ("west", "east", "south", "down"))
    parts.append(sheet("tile_painted_gun_metal@backing", (-WALL - 3.0, CEILING + 2.0, NORTH - 0.5), (2 * WALL + 6.0, 0, 0), (0, 0, SOUTH - NORTH + 2.5), 5.0))
    cache = {}
    for names, x, y, z, degrees, size in COVER:
        if (names, size) not in cache:
            cache[names, size] = lighter(_cargo(props, names, size), 0.4)
        parts += placed(cache[names, size], translation(x, y, z) @ turn(degrees))
    names, size, x, z, degrees = CONTAINER
    parts += _thing("container", placed(lighter(_cargo(props, names, size), 0.4), translation(x, 0, z) @ turn(degrees)))
    return [part for part in parts if len(part.tris)]


#: Boxes of the ships, from corner to corner, in their own space.
COURIER_BOXES = (((-1.7, 0, -2.4), (1.7, 3.1, 5.9)), ((-1.15, 0, -6.4), (1.15, 2.7, -2.4)), ((-0.4, 0, -8.15), (0.4, 1.9, -6.4)),
                 ((1.7, 0, 0.0), (5.6, 2.85, 6.8)), ((-5.6, 0, 0.0), (-1.7, 2.85, 6.8)))


def _boxes_at(boxes, x, z, degrees):
    place = translation(x, 0, z) @ turn(degrees)
    return [(place @ translation(*(np.add(low, high) / 2)), np.subtract(high, low, dtype=float)) for low, high in boxes]


def solids(props):
    boxes = [box_around(_cargo(props, names, size), translation(x, y, z) @ turn(degrees)) for names, x, y, z, degrees, size in COVER]
    # What the story moves is not here: src/levels/hangar.gd has its boxes.
    feet = [((x - ships.FOOT, 0, z - ships.FOOT), (x + ships.FOOT, ships.BELLY, z + ships.FOOT)) for x, z in ships.FEET]
    # Its body and its engines, up to the ceiling, so that nothing stays on top.
    low = ships.BELLY - 0.15
    body = [((-3.4, low, -8.7), (3.4, 20.0, 6.9))]
    body += [((min(np.sign(x) * 3.4, np.sign(x) * 6.9), low, z - 1.25), (max(np.sign(x) * 3.4, np.sign(x) * 6.9), 20.0, z + 1.25)) for x, z in ships.FEET]
    for (x, z, _radius, _number, degrees), ship in zip(PADS[1:], (feet + body, COURIER_BOXES)):
        boxes += _boxes_at(ship, x, z, degrees)
    return boxes + room_boxes((-26.0, 0, NORTH + 0.3), (26.0, 20.3, SOUTH - 2.6))


def emitters(parts, surfaces):
    lamps = Emitters()
    # The disc, far away: its light comes in through the opening.
    far = HOLE * 260.0
    side = np.cross(HOLE, (0, 1, 0))
    lamps.add(window_light(far - side * 34 - np.array([0, 5, 0]), side * 68, (0, 10, 0))[:, ::-1], DISC_LIGHT * 190.0, 24)
    # The rest of the sky, in the opening.
    lamps.add(window_light((-24.0, 0.5, NORTH - 1.0), (48.0, 0, 0), (0, 15.0, 0)), np.array([0.55, 0.75, 1.0]) * 0.55, 32)
    # Lamps out of sight, under the ceiling: cool and even.
    for x in (-14.0, 0.0, 14.0):
        lamps.add(panel((x, 18.6, -0.5), 2.2, 30), np.array([0.86, 0.95, 1.0]) * 1.2, 32)
    # The gate behind the start, which has nothing before it.
    lamps.add(wall_light((0, 7.5, SOUTH - 14.0), (0, 0, 1), 40, 6), np.array([0.86, 0.95, 1.0]) * 0.5, 24)
    # Under the hauler, where the light of above does not get.
    x, z = PADS[1][:2]
    lamps.add(panel((x, ships.BELLY - 0.3, z), 2.4, 3.5), np.array([1.0, 0.86, 0.66]) * 1.1, 24)
    # The way of the ships, from both sides.
    for side in (-1, 1):
        lamps.add(wall_light((side * 60.0, 25.0, -110.0), (-side, 0, 0), 120, 30), np.array([0.5, 0.7, 1.0]) * 1.6, 24)
    add_glowing(lamps, parts, surfaces)
    return lamps


def can_walk(x, z):
    """src/levels/hangar.gd has the same limits."""
    return (np.abs(x) < 24.8) & (z > -30.6) & (z < 28.9)


def eyes():
    rng = np.random.default_rng(3)
    result = [(rng.uniform(-21, 21), rng.choice([0.6, 1.8, 3.0, 5.0]), rng.uniform(-31, 28)) for _ in range(60)]
    result += [(x, y, z) for x in (-15, 0, 15) for y in (8.0, 14.0) for z in (-28, -8, 8, 26)]
    return np.array(result)


def edge_limit(points):
    ground = np.abs(points[:, 1]) < 0.001
    near = (points[:, 1] < 6.0) & (points[:, 2] > NORTH)
    return np.where(ground, 6.0, np.where(near, 1.3, np.where(points[:, 2] > NORTH - 4.0, 2.6, 7.0)))


def left_out(part):
    """What the low quality does without: the rails, the beams and the bars of steel over the galleries."""
    return (part.centers()[:, 1] > GALLERY + 0.2) & (part.material == STEEL)


def seen_outside(_eye, directions, distances):
    return sky_light(directions, HOLE) * 0.3 * (distances > 1e8)[:, None]
