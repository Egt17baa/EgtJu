"""The station from outside, as large as it is: its drum, whose axis is the one of y, and the ring where people lived, at HALO_HEIGHT. The beach
has it before one's eyes, and the endings see all of it from afar: each one places what it shows. Its pieces are those of
tools/blender/things/hull.py."""
import numpy as np

from . import kits
from .gltf import scaling, translation, turn
from .pieces import THING, placed

SET = "hull"
#: Of the drum: how far its walls are, how high a row of them is, and how high its collars are.
RADIUS, ROW, COLLAR = 26.0, 12.0, 2.4
SIDES = 16
STEP = 360.0 / SIDES
HALO, HALO_HEIGHT, STRETCHES = 80.0, 66.0, 36
#: The lower edge of each row, and of each collar.
ROWS = (0.0, 12.0, 26.4, 38.4, 50.4, 64.8, 76.8, 91.2)
COLLARS = (24.0, 62.4, 88.8, 103.2)
TOP = 105.6
#: Of each row, what there is in each of eight sides: armour, decks with windows, and works.
#: Who lived there had windows all around: a few rows are alight, and the rest is hull.
KINDS = ("papppapw", "pwpppwpp", "dddddddd", "ppwpppwp", "pwppppap", "dddddddd", "ppwpppwp", "dddddddd")
NAMES = {"p": "plates", "d": "decks", "w": "works", "a": "plates"}


def piece(title, matrix=None, tag=""):
    return kits.piece(SET, title, matrix, tag)


def on_side(side, y=0.0, out=0.0):
    """The place of something on one of the sides of the drum: 0 looks to the east, and they go on towards the south."""
    return turn(90.0 - side * STEP) @ translation(0, y, RADIUS + out)


def drum(sides=range(SIDES), rows=ROWS, collars=COLLARS, pillars=True, works=True):
    """Yields each piece with its side and its height, so that who wants can change it."""
    for row, y in enumerate(rows):
        for side in sides:
            kind = KINDS[ROWS.index(y) if y in ROWS else row % 8][side % 8]
            kind = "p" if kind == "w" and not works else kind
            yield side, y, piece(NAMES[kind], on_side(side, y))
        if pillars:
            for side in sides:
                corner = turn(90.0 - (side + 0.5) * STEP) @ translation(0, y, RADIUS / np.cos(np.pi / SIDES) - 0.35)
                yield side, y, piece("pillar", corner)
    for y in collars:
        for side in sides:
            yield side, y, piece("collar", on_side(side, y))


def keel(y=0.0, sides=range(SIDES)):
    """What the drum ends in, under y: its top, upside down, and a port that looks down."""
    flip, down = np.diag([-1.0, -1.0, 1.0, 1.0]), np.array([[1.0, 0, 0, 0], [0, 0, -1.0, 0], [0, 1.0, 0, 0], [0, 0, 0, 1.0]])
    return ([part for side in sides for part in piece("cap", on_side(side, y) @ flip)] + [part for side in sides for part in piece("collar", on_side(side, y - 1.2))]
            + piece("port", translation(0, y - 13.5, 0) @ down @ scaling(2.7)))


def caps(sides=range(SIDES), y=TOP):
    return [part for side in sides for part in piece("cap", on_side(side, y))]


def at_ring(degrees, u=0.0, y=0.0):
    """A place on the ring: u is out of its middle."""
    return translation(0, HALO_HEIGHT + y, 0) @ turn(90.0 - degrees) @ translation(0, 0, HALO + u)


def ring(stretches=range(STRETCHES)):
    parts, step = [], 360.0 / STRETCHES
    for k in stretches:
        parts += piece("ring", at_ring(k * step)) + piece("joint", at_ring((k + 0.5) * step))
    return parts


def spoke(degrees):
    """From the drum to the ring: open beams, with the tube where one went along."""
    inner, outer = RADIUS - 1.0, HALO - 8.0
    count = 5
    each = (outer - inner) / count
    parts = []
    for k in range(count):
        place = at_ring(degrees, inner + (k + 0.5) * each - HALO) @ turn(90)
        parts += piece("truss", place @ np.diag([each / 6.0, 1.0, 1.0, 1.0]))
    return parts


def wings(y, degrees, first=34.0, count=4):
    """A boom on each side of the drum, with its solar wings."""
    parts = []
    for side in (0.0, 180.0):
        place = turn(degrees + side) @ translation(0, y, 0)
        long = first + count * 17.0
        for k in range(int(np.ceil((long - RADIUS) / 17.0))):
            at = place @ translation(RADIUS - 1 + 8.5 + k * 17.0, 0, 0)
            parts += piece("truss", at @ np.diag([17.0 / 6.0, 0.5, 0.5, 1.0]))
        for k in range(count):
            for half in (0.0, 180.0):
                parts += piece("solar", place @ translation(first + 8.5 + k * 17.0, 0, 0) @ turn(half))
    return parts


def antenna(matrix, name=""):
    """The large one: its fork and its bowl. name: what the game calls its two parts, if it turns them: "fork_NAME" and "dish_NAME"."""
    tag = lambda kind: THING + "%s_%s" % (kind, name) if name else ""
    return piece("stand", matrix, tag("fork")) + piece("dish", matrix @ translation(0, 4.2, 0), tag("dish"))


def scaled(parts, by):
    return placed(parts, scaling(by))
