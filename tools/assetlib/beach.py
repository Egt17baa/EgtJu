"""The rock that the station is bolted to: ground of a moon under the open sky, with the black hole ahead.

The floor is at y = 0. North is -Z, and there is the hole. To the west, over a chasm, is the wall of the reactor with its
airlock; loose slabs lead from it to the rock, on one side, and back, on the other. The ground is made by code over
textures of Poly Haven, and its stones are theirs too (see ground.py); the station is made as the hangar is."""
import numpy as np

from . import ground, hangar, mesh, station
from .bake import Emitters
from .gltf import scaling, translation, turn
from .outlines import faces, lathe, loft, prism, slab, tube
from .pieces import DISC_LIGHT, FLOOR, THING, add_glowing, box_around, panel, placed
from .ships import DARK, LAMP, NEON, STEEL, WHITE, tipped

FLOOR_HALF = 64.0
PANORAMA_EYE = (0.0, 3.0, 0.0)
SAND, CRAG, AMBER = "regolith", "crag", "hull_amber"
AMBER_PAINT, STEEL_PAINT, YELLOW, BLUE = "paint_amber", "chair_tube", "paint_yellow", "hull_blue"
METRES = 7.0
#: Where the black hole is seen from here. src/levels/beach.gd paints it there.
HOLE = np.array([0.03, 0.25, -0.97]) / np.linalg.norm([0.03, 0.25, -0.97])
#: From where its disc lights the ground: higher than it is, so that shadows are long but not endless.
KEY = np.array([0.36, 0.62, -0.70]) / np.linalg.norm([0.36, 0.62, -0.70])

#: Corners of what can be walked, x and z. rock: the great one, with the field to the south, the ring of chairs to the
#: north and the last slab of the way out to the north-west. deck: before the airlock, where one leaves and comes back.
AREAS = {
    "rock": ((-25, -17), (-26.5, -4), (-26, 10), (-23, 20), (-13, 23), (0, 24.5), (13, 23.5), (23, 20), (27, 9), (27.5, -5), (25, -17),
             (16, -23.5), (10.5, -29), (9.5, -36), (11.5, -42), (13.5, -49), (11.5, -56), (5, -60.5), (-4, -61), (-11, -57.5), (-15, -52.5),
             (-21, -50.5), (-26.5, -47.5), (-27, -42), (-22, -38.8), (-14, -39), (-10.5, -35), (-10.5, -28.5), (-16, -23)),
    "deck": ((-58.6, -10.5), (-55, -11.6), (-52, -9), (-51, -4), (-51.2, 2), (-52.4, 7.5), (-55.5, 9.6), (-58.6, 9), (-58.6, 3), (-58.6, -4)),
    "out_2": ((-58, -30), (-59.4, -25.5), (-56.5, -21.6), (-51.5, -21), (-48.6, -24.5), (-49.4, -29), (-53.5, -31.6)),
    "out_3": ((-45, -46), (-45.8, -41), (-42.5, -37), (-37.5, -37.4), (-34.8, -41.5), (-36, -46), (-40, -47.8)),
    "ledge_1": ((-24.5, 45.5), (-25.4, 40), (-22.4, 35), (-16.5, 33.2), (-11, 35.4), (-8.4, 41), (-10.2, 47), (-16, 50.2), (-21.5, 49)),
    "ledge_2": ((-48, 55.5), (-48.8, 50), (-45, 45), (-39, 43.4), (-33.5, 46), (-31.4, 52), (-33.8, 57.6), (-40, 60.4), (-45, 59.2)),
    "back_3": ((-62.6, 43), (-62.4, 38), (-59, 34.4), (-55, 34.6), (-52.6, 38.4), (-53, 43), (-56.4, 46), (-60.4, 45.8)),
}
#: How far from the edge nobody goes on.
LIMIT = 0.9
#: The rest of the rock, to the east and to the south, where nobody walks.
LAND = ((8, -10), (22, -30), (35, -46), (38, -64), (54, -90), (90, -112), (150, -100), (172, 0), (150, 110), (80, 150), (10, 140),
        (-24, 112), (-30, 84), (-8, 68), (-1, 52), (-3, 36), (-6, 10))
#: The ring of chairs: its middle and its radius.
RING, RING_RADIUS = (0.0, -48.5), 6.0
#: Dents of the ground: x, z and radius. The ones on the floor are only painted, and the rest are dug.
PAINTED = ((-12.5, 5.5, 3.4), (8.5, 12.0, 4.6), (13.0, -9.5, 2.2), (-6.0, -13.0, 1.6), (-18.0, -8.0, 1.9), (2.0, 1.5, 1.2), (3.6, -30.0, 2.4), (-4.6, -35.5, 1.3),
           (19.0, 3.0, 1.5), (-14.0, 40.0, 2.3), (-41.0, 53.5, 2.8), (-20.0, 17.5, 1.4), (7.5, -20.5, 1.1), (-17.5, -46.0, 1.7))
DUG = ((48.0, 16.0, 11.0), (30.0, 54.0, 9.0), (62.0, -34.0, 14.0), (36.0, -14.0, 4.0), (14.0, 40.0, 5.0), (90.0, 40.0, 20.0))
#: The wall of the reactor: its middle and its radius, and the ring of the station over everything.
DRUM, DRUM_RADIUS, HALO_HEIGHT = (-88.0, -1.0), station.RADIUS, station.HALO_HEIGHT
#: The front of the airlock.
LOCK_X, LOCK_Z = -59.0, -1.0
#: The bolts that hold the station: x, z, the turn, and the height of the wall that each cable goes to.
BOLTS = ((-21.4, 13.0, 20, 46.0), (24.6, 14.6, 50, 58.0), (41.0, 27.0, 0, 62.0), (-20.0, 96.0, 0, 44.0))
#: Stones to hide behind: which one, x, z, how long it is, its turn and how much of its height is under the ground.
COVER = (("moon_rock_02", -22.6, -11.0, 4.6, 40, 0.18), ("moon_rock_06", 23.4, 6.0, 4.4, 200, 0.16), ("moon_rock_03", 23.0, -13.0, 4.6, 120, 0.12),
         ("moon_rock_01", -6.0, 20.8, 5.0, 12, 0.10), ("moon_rock_04", 8.0, 21.6, 3.6, 300, 0.10), ("moon_rock_05", -23.2, 3.4, 2.6, 80, 0.12),
         ("moon_rock_03", -12.0, -20.4, 3.4, 230, 0.14), ("moon_rock_04", 14.2, -19.8, 4.0, 60, 0.12), ("moon_rock_05", 7.6, -31.0, 2.4, 10, 0.12),
         ("moon_rock_06", 10.4, -51.5, 2.8, 140, 0.16), ("moon_rock_01", -10.8, 46.4, 3.4, 60, 0.12), ("moon_rock_03", -22.8, 41.0, 2.4, 0, 0.14),
         ("moon_rock_02", -36.0, 57.6, 3.0, 25, 0.2), ("moon_rock_04", -46.6, 52.0, 2.8, 160, 0.12))
#: Three groups of high stones, on both sides of the fight and behind it: they leave the hole in sight. Which one, x, z, its
#: height, its width and its turn.
TALL = (("moon_rock_05", -20.4, -6.4, 6.6, 3.8, 30), ("moon_rock_02", -23.0, -2.8, 4.4, 3.2, 110), ("moon_rock_06", -18.3, -9.4, 2.9, 3.0, 250),
        ("moon_rock_02", 20.6, -1.4, 7.4, 4.2, 200), ("moon_rock_05", 23.4, -5.0, 4.9, 3.4, 320), ("moon_rock_06", 18.6, 2.0, 2.6, 2.8, 70),
        ("moon_rock_05", 13.0, 17.6, 5.4, 3.4, 150), ("moon_rock_02", 16.4, 16.4, 3.4, 2.8, 20))
#: Stones that never fell: x, y, z and size. They hang over the chasm and before the hole.
ADRIFT = ((-34, 7, -78, 9), (24, 15, -96, 13), (-62, 20, -70, 7), (44, 8, -84, 6), (-16, 3, -84, 5), (-40, -9, -60, 8), (-44, -12, -14, 7), (-38, -14, 14, 10),
          (-30, 27, -104, 6), (70, 34, -120, 16), (-52, -18, 24, 9), (6, -8, -78, 7), (20, 30, -140, 9), (-74, 9, -96, 11), (-26, -10, -22, 5), (-34, 2.5, -28, 1.6),
          (-31, -3, 30, 2.2), (-48, 3.5, -36, 1.2), (-46, 5, 26, 1.4), (-68, 6, 56, 4), (-52, 14, 82, 9))


def outline(name, step=1.1):
    """The edge of a slab, as it is seen."""
    return ground.smooth(AREAS[name], step, 0.85, 40 + sorted(AREAS).index(name))


def walk(name):
    """How far one goes on it."""
    ring = ground.smooth(AREAS[name], 2.6)
    return ring - ground.outwards(ring) * LIMIT


def _step(low, high, x):
    t = np.clip((x - low) / (high - low), 0, 1)
    return t * t * (3 - 2 * t)


# --- The ground ------------------------------------------------------------------------------------------------------

def _land_height(points):
    """The dunes and the hills around the rock, that begin where one can walk no more."""
    points = np.asarray(points, float)
    far = np.maximum(ground.away(points, outline("rock")), 0)
    flat = np.c_[points, np.zeros(len(points))]
    height = _step(0.0, 7.0, far) * 0.7 + _step(2.0, 14.0, far) * (ground.rough(flat, 15.0, 3, 3) * 1.1 + 0.5)
    crest = ground.rough(flat, 46.0, 4, 8, ridged=True)
    height += _step(12.0, 70.0, far) * (7.0 + 17.0 * np.clip(crest + 0.25, 0, 1.2))
    for x, z, radius in DUG:
        r = np.hypot(points[:, 0] - x, points[:, 1] - z) / radius
        height += radius * (0.16 * np.exp(-((r - 1.0) / 0.28) ** 2) - 0.24 * np.clip(1 - r * r, 0, 1))
    return height


def _apart(part, name):
    """What the slab that falls takes with it."""
    x, y, z = part.centers().T
    falls = (np.hypot(x + 40.3, z + 42.2) < 8.4) & (y < 1.4) & (x < -33.0)
    rest, piece = part.keep(~falls), part.keep(falls)
    piece.material += THING + name
    return [rest, piece]


def _slabs(rng):
    """The ground that is walked, and what holds each piece of it."""
    parts = []
    for index, name in enumerate(sorted(AREAS)):
        ring = outline(name)
        parts.append(ground.sheet_of(SAND + FLOOR, ring, lambda p: np.full(len(p), 2.6), rng))
        if name == "rock":
            levels = ((0, 0, 0, 0), (0.35, 0, -0.25, 0.1), (1.2, 0, 0.1, 0.5), (2.8, 0, 0.3, 1.0), (5.5, 0, 0.6, 1.5), (9.5, 0, 1.2, 2.0),
                      (15, 0, 2.0, 2.4), (22, 0, 3.5, 2.6), (31, 0, 5.5, 2.6), (42, 0, 8.0, 2.6))
        else:
            # A splinter that hangs there, thinner and thinner.
            deep = np.ptp(ring, 0).max()
            levels = ((0, 0, 0, 0), (0.35, 0, -0.25, 0.1), (1.1, 0.02, 0, 0.4), (2.4, 0.08, 0, 0.7), (deep * 0.35, 0.22, 0, 1.0), (deep * 0.6, 0.42, 0, 1.2),
                      (deep * 0.9, 0.64, 0, 1.2), (deep * 1.25, 0.85, 0, 0.8), (deep * 1.5, 1.0, 0, 0.3))
        parts.append(ground.cliff(CRAG, ring, levels, 60 + 7 * index))
    return parts


def _land(rng):
    rock, edge = outline("rock"), ground.smooth(LAND, 2.4, 1.2, 77)
    near, border = rock[ground.inside(rock, edge)], edge[ground.away(edge, rock) > 0.5]

    def spacing(points):
        return 1.7 + np.maximum(ground.away(points, rock), 0) * 0.075

    free = ground.scatter(edge.min(0), edge.max(0), spacing, rng)
    free = free[(ground.away(free, edge) < -1.0) & (ground.away(free, rock) > 0.9)]
    land = ground.joined(SAND, np.r_[near, border, free], lambda c: ground.inside(c, edge) & ~ground.inside(c, rock), _land_height)
    levels = ((0, 0, 0, 0), (0.5, 0, -0.3, 0.2), (2, 0, 0.2, 0.9), (5, 0, 0.8, 1.8), (10, 0, 1.8, 2.4), (18, 0, 3.0, 3.0), (30, 0, 6.0, 3.0), (46, 0, 10, 3.0))
    return [land, ground.cliff(CRAG, edge, levels, 31, top=_land_height(edge))]


def _stone(library, name, size, matrix, triangles):
    simple = mesh.reduced([library[name]], triangles)[0]
    return ground.relaid(ground.softened(ground.whole(simple)).transformed(matrix @ scaling(size)), 4.0)


def _cover_place(library, name, x, z, size, degrees, sunk):
    return translation(x, -library[name].p[:, 1].max() * size * sunk, z) @ turn(degrees)


def _tall_place(library, name, x, z, tall, wide, degrees):
    low, high = library[name].p.min(0), library[name].p.max(0)
    size = np.array([wide / (high[0] - low[0]), tall / 0.9 / high[1], wide / (high[2] - low[2])])
    return translation(x, -tall * 0.1, z) @ turn(degrees), size


def _stones(library, rng):
    parts = []
    for name, *rest in TALL:
        place, size = _tall_place(library, name, *rest)
        parts.append(ground.relaid(ground.softened(ground.whole(mesh.reduced([library[name]], 1500)[0]).transformed(place @ np.diag([*size, 1.0]))), 4.0))
    parts += [_stone(library, name, size, _cover_place(library, name, x, z, size, degrees, sunk), 1100) for name, x, z, size, degrees, sunk in COVER]
    names, edge, rock = sorted(library), ground.smooth(LAND, 2.4), outline("rock")
    # Along the edges, where nobody walks: large ones towards the land, and small ones over the chasm.
    for area in AREAS:
        ring = outline(area, 0.8)
        for at, way in zip(ring, ground.outwards(ring)):
            is_land = area == "rock" and ground.away([at], edge)[0] < -1.5
            if rng.random() > (0.62 if is_land else 0.3):
                continue
            size = rng.uniform(0.5, 1.0) + (rng.uniform(0, 2.6) if is_land and rng.random() < 0.45 else 0)
            place = at + way * (rng.uniform(0.2, 3.6) + size * 0.4 if is_land else rng.uniform(-0.38, -0.1))
            y = _land_height([place])[0] if is_land else 0.0
            matrix = translation(place[0], y - size * 0.14, place[1]) @ turn(rng.uniform(0, 360)) @ tipped(rng.uniform(-14, 14), 0)
            parts.append(_stone(library, names[rng.integers(6)], size, matrix, 420 if size > 1.6 else 110))
    # Over the land, as far as it is seen.
    for at in rng.uniform((10, -90), (120, 110), (70, 2)):
        if ground.away([at], edge)[0] > -2 or ground.away([at], rock)[0] < 5:
            continue
        size = rng.uniform(1.0, 3.0) + (rng.uniform(2, 7) if rng.random() < 0.3 else 0)
        matrix = translation(at[0], _land_height([at])[0] - size * 0.15, at[1]) @ turn(rng.uniform(0, 360)) @ tipped(rng.uniform(-20, 20), 2)
        parts.append(_stone(library, names[rng.integers(6)], size, matrix, 260))
    for x, y, z, size in ADRIFT:
        matrix = translation(x, y, z) @ turn(rng.uniform(0, 360)) @ tipped(rng.uniform(-50, 50), 0) @ tipped(rng.uniform(-50, 50), 2) @ translation(0, -size * 0.3, 0)
        parts.append(_stone(library, names[rng.integers(6)], size, matrix, 900 if size > 4 else 300))
    return parts


# --- The station -----------------------------------------------------------------------------------------------------

def _drum():
    """The half of it that is seen from here: see station.py."""
    place, parts = translation(DRUM[0], 0, DRUM[1]), []
    for side, y, made in station.drum(range(-4, 5), (-12.0, *station.ROWS)):
        made = placed(made, place)
        parts += [_without_lock(part) for part in made] if side == 0 and y == 0.0 else made
    parts += placed(station.caps(range(-5, 6)), place)
    # What goes down into the dark.
    angles = np.radians((np.arange(-5, 6) - 0.5) * station.STEP)
    rings = [[(DRUM[0] + r * np.cos(a), y, DRUM[1] + r * np.sin(a)) for y, r in ((-46, DRUM_RADIUS - 5), (-16, DRUM_RADIUS - 1), (-12, DRUM_RADIUS + 0.6))] for a in angles]
    parts += loft(rings, [DARK, DARK, None], METRES)
    # On its top, what hears and what is heard. The large one turns: src/levels/beach.gd.
    parts += placed(station.antenna(translation(4.0, station.TOP + 13.6, 10.0) @ scaling(2.0), "drum"), place)
    for x, z, size in ((9.0, -8.0, 1.5), (13.0, -2.0, 1.0), (2.0, -3.0, 2.0)):
        parts += placed(station.piece("mast"), place @ translation(x, station.TOP + 9.0, z) @ scaling(size))
    for side, y in ((-3, 15.0), (3, 15.0), (2, 41.0)):
        parts += placed(station.piece("port"), place @ station.on_side(side, y + 3.0))
    return parts


def _at_lock(part, wide, high):
    x, y, z = part.centers().T
    return (np.abs(z - LOCK_Z) < wide) & (y < high) & (y > -1.0) & (x > DRUM[0])


def _without_lock(part):
    """The wall with the hole of the airlock, whose edges are behind its frame."""
    near = _at_lock(part, 9.0, 12.0)
    if not near.any():
        return part
    fine = mesh.split(part.keep(near), lambda p: np.full(len(p), 0.5))
    return mesh.merge([part.keep(~near), fine.keep(~_at_lock(fine, 4.1, 5.0))])[0]


def _halo():
    """The ring where people lived, far over the head."""
    parts = station.ring(range(-7, 8))
    for degrees in (-56.25, -11.25, 33.75, 56.25):
        parts += station.spoke(degrees)
    return placed(parts, translation(DRUM[0], 0, DRUM[1]))


def _gate():
    """The one of the airlock, for machines, seen from +Z."""
    half, high, front = 3.5, 4.5, hangar.DEPTH
    arch = [(-half, 0), (-half, high - 1.0), (-half + 1.0, high), (half - 1.0, high), (half, high - 1.0), (half, 0)]
    wide, top = 4.55, hangar.GALLERY - 0.25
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


def _lock():
    """The airlock."""
    top, front = hangar.GALLERY - 0.25, hangar.DEPTH
    parts = []
    for part in _gate():
        # The two leaves are there to be moved.
        x, _y, z = part.centers().T
        leaves = (z > 0.5) & (z < 0.95) & (np.abs(x) < 3.51) & (part.material != NEON)
        for mask, name in ((~leaves, ""), (leaves & (x < 0), THING + "leaf_a"), (leaves & (x > 0), THING + "leaf_b")):
            piece = part.keep(mask)
            piece.material += name
            parts.append(piece)
    # The chamber behind them.
    room = [(-3.6, 0), (-3.6, 3.7), (-2.6, 4.6), (2.6, 4.6), (3.6, 3.7), (3.6, 0)]
    for (x0, y0), (x1, y1) in zip(room, room[1:]):
        parts.append(faces(WHITE, [[(x0, y0, 0.55), (x0, y0, -5.0), (x1, y1, -5.0), (x1, y1, 0.55)]], METRES))
    parts.append(faces(DARK, [[(-3.6, 0.0, 0.8), (3.6, 0.0, 0.8), (3.6, 0.0, -5.0), (-3.6, 0.0, -5.0)]], METRES))
    parts.append(faces(WHITE, [[(-3.6, 0, -5.0), (3.6, 0, -5.0), (3.6, 4.6, -5.0), (-3.6, 4.6, -5.0)]], METRES))
    parts += prism(DARK, [(-1.5, 0), (1.5, 0), (1.5, 2.5), (1.0, 3.0), (-1.0, 3.0), (-1.5, 2.5)], (0, 0, -5.0), (1, 0, 0), (0, 1, 0), (0, 0, 0.18), METRES)
    # What is seen of the leaves from within: panels, and the marks at their joint.
    for side in (-1, 1):
        inner = []
        for low, high in ((0.45, 1.75), (2.15, 3.55)):
            c = 0.25
            inner += prism(DARK, [(side * x, y) for x, y in ((0.85, low), (3.0, low), (3.0, high - c), (3.0 - c, high), (0.85, high))], (0, 0, 0.55), (1, 0, 0), (0, 1, 0), (0, 0, -0.09), METRES)
        inner += slab("paint_amber", (min(side * 0.98, side * 1.12), 1.80, 0.36), (max(side * 0.98, side * 1.12), 2.10, 0.55), METRES, 0.03)
        inner += slab("chair_tube", (min(side * 1.2, side * 2.9), 1.88, 0.42), (max(side * 1.2, side * 2.9), 1.98, 0.50), METRES)
        for i in range(8):
            y = 0.1 + i * 0.52
            quad = [(side * 0.08, y, 0.54), (side * 0.60, y + 0.3, 0.54), (side * 0.60, y + 0.56, 0.54), (side * 0.08, y + 0.26, 0.54)]
            inner.append(faces("paint_yellow", [quad[::-1] if side > 0 else quad], METRES))
        for part in inner:
            part.material += THING + ("leaf_a" if side < 0 else "leaf_b")
        parts += inner
        # Along the walls: a line of light, a rail, and the lockers of what one takes out there.
        x = side * 3.56
        parts += hangar._bar(NEON, (x, 2.62, 0.4), (x, 2.62, -4.8), 0.05) + hangar._bar(DARK, (x + side * 0.03, 2.62, 0.45), (x + side * 0.03, 2.62, -4.9), 0.16)
        parts.append(tube(AMBER, [(side * 3.35, 1.05, 0.2), (side * 3.35, 1.05, -4.6)], 0.035, 8))
        for z in (0.1, -2.2, -4.5):
            parts += hangar._bar(DARK, (side * 3.6, 1.05, z), (side * 3.35, 1.05, z), 0.06)
        for z in (-1.4, -2.9, -4.4):
            parts += slab(DARK, (min(side * 3.42, side * 3.6), 1.35, z), (max(side * 3.42, side * 3.6), 2.35, z + 1.1), METRES, 0.05)
    for z in (-3.4, -1.2):
        parts.append(faces("work_lamp", [[(-1.6, 4.58, z), (1.6, 4.58, z), (1.6, 4.58, z + 0.4), (-1.6, 4.58, z + 0.4)]], 1.0))
    parts += prism(DARK, [(-5.0, 0), (5.0, 0), (4.4, 0.9), (-4.4, 0.9)], (0, top, -1.5), (1, 0, 0), (0, 1, 0), (0, 0, front + 1.9), METRES)
    parts.append(faces("work_lamp", [[(-2.2, top - 0.02, front + 0.12), (2.2, top - 0.02, front + 0.12), (2.2, top - 0.02, front + 0.36), (-2.2, top - 0.02, front + 0.36)]], 1.0))
    for x in (-4.95, 4.95):
        parts += slab(DARK, (x - 0.4, 0, -1.0), (x + 0.4, 5.6, front + 0.25), METRES, 0.15)
        parts += slab(AMBER, (x - 0.45, 1.0, front - 0.2), (x + 0.45, 1.5, front + 0.32), METRES, 0.08)
    return placed(parts, translation(LOCK_X - front, 0, LOCK_Z) @ turn(90))


def _shape(material, sides, radius, low, tall):
    """An upright piece with so many sides."""
    angles = (np.arange(sides) + 0.5) * 2 * np.pi / sides
    return prism(material, np.stack([np.cos(angles), np.sin(angles)], 1) * radius, (0, low, 0), (1, 0, 0), (0, 0, -1), (0, tall, 0), METRES)


def _bolts():
    """What holds the station to the rock: great bolts, each one with its cable."""
    # The steel neck starts inside of what is under it: a loose piece of less than 1.9 m is a detail, that Low leaves out,
    # and the grip would be left in the air.
    bolt = _shape(DARK, 8, 2.5, -0.9, 1.25) + _shape(AMBER, 6, 1.75, 0.35, 1.25) + _shape(DARK, 8, 1.2, 1.6, 0.35) + _shape(STEEL, 8, 0.95, 1.3, 1.95)
    bolt += placed([lathe(NEON, [(1.24, -0.05), (1.24, 0.05)], 16, METRES)], translation(0, 1.78, 0) @ tipped(-90, 0))
    bolt += prism(DARK, [(-0.75, 0), (0.75, 0), (0.45, 1.5), (-0.45, 1.5)], (0, 3.2, -0.3), (1, 0, 0), (0, 1, 0), (0, 0, 0.6), METRES)
    for a in np.arange(8) * np.pi / 4:
        bolt += placed(_shape(STEEL, 6, 0.2, 0, 0.16), translation(np.cos(a) * 2.05, 0.35, np.sin(a) * 2.05))
    parts = []
    for x, z, degrees, high in BOLTS:
        y = 0.0 if ground.inside([(x, z)], outline("rock"))[0] else _land_height([(x, z)])[0]
        parts += placed(bolt, translation(x, y, z) @ turn(degrees))
        # The cable, that hangs a little.
        way = np.array([x - DRUM[0], z - DRUM[1]]) / np.hypot(x - DRUM[0], z - DRUM[1])
        a, b = np.array([x, y + 4.3, z]), np.array([DRUM[0] + way[0] * DRUM_RADIUS, high, DRUM[1] + way[1] * DRUM_RADIUS])
        t = np.linspace(0, 1, 15)[:, None]
        parts.append(tube(DARK, a + (b - a) * t - np.array([0, 1, 0]) * (t * (1 - t) * 14), 0.24, 7))
        # Where it holds the wall.
        grip = translation(*b) @ turn(np.degrees(np.arctan2(way[0], way[1])))
        parts += placed(slab(DARK, (-1.5, -1.5, -5.0), (1.5, 1.5, 0.3), METRES, 0.3) + slab(AMBER, (-0.9, -0.9, 0.2), (0.9, 0.9, 0.8), METRES, 0.2), grip)
    return parts


#: The footbridges that people had, now broken: where each one started and where it went, x and z, and how much is left at each side.
BRIDGES = (((-54.2, -11.0), (-53.6, -21.4), 2.6, 1.7), ((-49.6, -28.4), (-44.6, -38.0), 1.6, 3.0), ((-35.4, -40.0), (-26.8, -42.0), 2.7, 1.8))


def _bridges():
    parts, rail = [], "paint_amber"
    for start, end, first, last in BRIDGES:
        a, b = np.array(start, float), np.array(end, float)
        way = (b - a) / np.linalg.norm(b - a)
        for at, ahead, left, more in ((a, way, first, 0.35), (b, -way, last, 0.7)):
            stub = []
            for side in (-0.8, 0.8):
                reach = left + more * np.sign(side)
                stub += hangar._bar(DARK, (side, -0.12, -1.2), (side, -0.16, reach), 0.2)
                stub += hangar._bar(rail, (side, 0.0, -0.9), (side, 1.05, -0.9), 0.1) + hangar._bar(rail, (side, 0.0, 0.6), (side, 1.02, 0.7), 0.1)
                stub += hangar._bar(rail, (side, 1.05, -1.0), (side * 1.1, 0.85, reach * 0.8), 0.09)
                stub += hangar._bar(STEEL, (side, -0.16, reach), (side * 1.25, -0.75, reach + 0.7), 0.12)
            for z in np.arange(-1.0, left - 0.1, 0.42):
                stub += slab(STEEL, (-0.8, -0.05, z), (0.8, 0.035, z + 0.34), METRES)
            parts += placed(stub, translation(at[0], 0, at[1]) @ turn(np.degrees(np.arctan2(ahead[0], ahead[1]))))
    return parts


# --- What people left ------------------------------------------------------------------------------------------------

#: Plain colors of the small things.
OWN = {"cord": ("paint_white", dict(color=(0.80, 0.72, 0.56), roughness=0.9)), "cloth_white": ("paint_white", dict(color=(0.90, 0.88, 0.84), roughness=0.9)),
       "cloth_blue": ("paint_white", dict(color=(0.13, 0.36, 0.72), roughness=0.9)), "cloth_green": ("paint_white", dict(color=(0.20, 0.52, 0.34), roughness=0.9)),
       "cloth_yellow": ("paint_white", dict(color=(0.95, 0.68, 0.16), roughness=0.9)), "chair_tube": ("paint_white", dict(color=(0.62, 0.65, 0.70), metallic=0.6, roughness=0.4)),
       "print": ("regolith", dict(tint=(0.232, 0.191, 0.182))),
       "brass": ("paint_white", dict(color=(0.90, 0.64, 0.24), metallic=0.7, roughness=0.35)), "paint_red": ("paint_white", dict(color=(0.70, 0.10, 0.08), roughness=0.5)),
       "plate": ("paint_white", dict(color=(0.80, 0.83, 0.87), metallic=0.35, roughness=0.45))}
CLOTHS = ("cloth_blue", "cloth_yellow", "cloth_white", "cloth_green")
#: The ring is open towards the way there, by so many degrees, and the recorder is on the chair where the rope ends.
CHAIRS, GAP, RECORDER = 40, 34.0, 1
#: Where the rope goes, x and z, from stake to stake. It is whole, from the airlock to the chairs; what is between the
#: marks goes away with the slab that falls.
ROPE = ((-58.4, -6.6), (-57.7, -10.5), (-57.6, -22.8), (-58.4, -26.6), (-57.0, -29.9), (-53.6, -31.0), (-45.2, -42.4), (-44.4, -45.4), (-40.4, -47.2), (-36.6, -45.6),
        (-26.4, -45.9), (-23.4, -48.6), (-19.4, -50.6), (-14.8, -52.2))
FALLING_ROPE = (5, 10)


def chair_places():
    """Of each chair: x, z and its turn, so that whoever sits there looks to the middle."""
    # Angles from the west, where the ring is open.
    angles = np.radians(180.0 + GAP / 2 + (np.arange(CHAIRS) + 0.5) * (360.0 - GAP) / CHAIRS)
    return [(RING[0] + RING_RADIUS * np.cos(a), RING[1] + RING_RADIUS * np.sin(a), 90.0 - np.degrees(a)) for a in angles]


def _chair(cloth):
    """A folding chair, screwed to the ground, that looks at -Z."""
    parts = []
    for x in (-0.23, 0.23):
        parts += hangar._bar("chair_tube", (x, 0.0, -0.22), (x, 0.90, 0.24), 0.032) + hangar._bar("chair_tube", (x * 0.88, 0.0, 0.24), (x * 0.88, 0.46, -0.20), 0.032)
    for y, z in ((0.03, -0.205), (0.03, 0.225), (0.45, -0.19)):
        parts += hangar._bar("chair_tube", (-0.24, y, z), (0.24, y, z), 0.028)
    parts += slab(cloth, (-0.22, 0.445, -0.22), (0.22, 0.475, 0.17), METRES)
    parts += prism(cloth, [(0.62, 0.0), (0.90, 0.0), (0.90, 0.03), (0.62, 0.03)], (-0.23, 0, 0), (0, 0.98, 0.22), (0, -0.4, 1), (0.46, 0, 0), METRES)
    for z in (-0.205, 0.225):
        parts += slab("rubber", (-0.045, 0.0, z - 0.045), (0.045, 0.042, z + 0.045), METRES)
    return parts


def _stone_heap(library, rng):
    """The stones that hold the plate, one over the other."""
    parts, names = [], sorted(library)
    for ring, (count, radius, y, size) in enumerate(((9, 0.92, 0.0, 0.62), (7, 0.55, 0.24, 0.56), (4, 0.26, 0.50, 0.50), (1, 0.0, 0.76, 0.46))):
        for k in range(count):
            a = (k + 0.5 * ring) * 2 * np.pi / count + rng.uniform(-0.15, 0.15)
            matrix = translation(RING[0] + radius * np.cos(a), y, RING[1] - 0.15 + radius * np.sin(a)) @ turn(rng.uniform(0, 360)) @ tipped(rng.uniform(-18, 18), 0)
            part = _stone(library, names[rng.integers(6)], size * rng.uniform(0.85, 1.15), matrix, 130)
            parts.append(part)
    return parts


#: The plate leans on the stones, and looks to the south. Its middle, its size and how much it leans back.
PLATE, PLATE_SIZE, PLATE_LEAN = (0.0, 0.62, -47.62), (1.36, 0.64), 24.0


def _plate():
    wide, tall = PLATE_SIZE
    x, y, c = wide / 2, tall / 2, 0.06
    outline_ = [(-x + c, -y), (x - c, -y), (x, -y + c), (x, y - c), (x - c, y), (-x + c, y), (-x, y - c), (-x, -y + c)]
    parts = prism("plate", outline_, (0, 0, -0.03), (1, 0, 0), (0, 1, 0), (0, 0, 0.03), METRES)
    for u in (-x + 0.06, x - 0.06):
        for v in (-y + 0.06, y - 0.06):
            parts += placed(_shape("brass", 6, 0.018, 0, 0.012), translation(u, v, 0) @ tipped(90, 0))
    return placed(parts, _on_plate())


def _on_plate():
    return translation(*PLATE) @ tipped(-PLATE_LEAN, 0)


def token():
    """The piece of metal that says that someone is here: round, with its hole. It looks at +Z."""
    return [lathe("brass", [(0.0, 0.0), (0.075, 0.0), (0.085, 0.004), (0.085, 0.012), (0.075, 0.016), (0.0, 0.016)], 16, METRES),
            lathe("rubber", [(0.012, 0.0), (0.012, 0.0165), (0.0, 0.0165)], 8, METRES).transformed(translation(0, 0.058, 0))]


#: Where the token hangs, on the plate: the middle of it, from the middle of the plate.
TOKEN = (0.575, -0.205, 0.012)


def _token_on_plate():
    cord = tube("cord", [(0.0, 0.058, 0.018), (0.012, 0.2, 0.012), (0.006, 0.52, 0.006), (0.0, 0.545, -0.03)], 0.006, 5)
    return placed(token() + [cord], _on_plate() @ translation(*TOKEN))


def _recorder():
    """An old tape recorder, on the seat of its chair."""
    parts = slab(AMBER_PAINT, (-0.17, 0.0, -0.11), (0.17, 0.075, 0.11), METRES, 0.012) + slab("cloth_white", (-0.15, 0.075, -0.09), (0.15, 0.083, 0.035), METRES)
    for x in (-0.075, 0.075):
        parts += placed(_shape("rubber", 12, 0.052, 0, 0.014), translation(x, 0.083, -0.028)) + placed(_shape("cloth_white", 6, 0.017, 0, 0.02), translation(x, 0.083, -0.028))
    for k in range(5):
        parts += slab("cloth_white" if k else "paint_red", (-0.13 + k * 0.05, 0.075, 0.055), (-0.095 + k * 0.05, 0.092, 0.085), METRES)
    parts.append(tube("chair_tube", [(-0.14, 0.05, 0.11), (-0.12, 0.04, 0.17), (0.12, 0.04, 0.17), (0.14, 0.05, 0.11)], 0.009, 6))
    x, z, degrees = chair_places()[RECORDER]
    return placed(parts, translation(x, 0.475, z) @ turn(degrees + 180.0))


def _rope():
    """The rope with its pennants, whole and without what falls, and that."""
    x, z, _ = chair_places()[RECORDER]
    middle = np.array(RING)
    out = (np.array([x, z]) - middle) / np.linalg.norm(np.array([x, z]) - middle)
    # It ends at the back of the chair of the recorder.
    stakes = [np.array([a, 0.0, b]) for a, b in ROPE] + [np.array([*(np.array([x, z]) + out * 0.24), 0.0])[[0, 2, 1]]]
    whole, falls, flags = [], [], 0
    for i, at in enumerate(stakes[:-1]):
        kept = falls if FALLING_ROPE[0] < i < FALLING_ROPE[1] else whole
        kept += placed(_shape(STEEL_PAINT, 6, 0.035, -0.1, 1.22) + _shape("paint_amber", 6, 0.045, 1.06, 0.09) + _shape(STEEL_PAINT, 6, 0.09, 0.0, 0.03), translation(*at))
    for i, (a, b) in enumerate(zip(stakes, stakes[1:])):
        kept = falls if FALLING_ROPE[0] <= i < FALLING_ROPE[1] else whole
        high = np.array([1.08, 1.08 if i < len(stakes) - 2 else 0.86])
        length = np.linalg.norm(b - a)
        t = np.linspace(0, 1, max(int(length / 0.7), 3) + 1)[:, None]
        # With so little weight, it hardly hangs.
        points = a + (b - a) * t + np.array([0, 1, 0]) * (high[0] + (high[1] - high[0]) * t - 4 * t * (1 - t) * length * 0.026)
        kept.append(tube("cord", points, 0.016, 5))
        way = (b - a) / length
        for s in np.arange(0.5, length - 0.35, 0.72):
            k = np.searchsorted(t[:, 0] * length, s)
            f = (s / length - t[k - 1]) / (t[k] - t[k - 1])
            top = points[k - 1] + (points[k] - points[k - 1]) * f
            corners = np.array([top - way * 0.15, top + (0, -0.40, 0) + np.cross(way, (0, 1, 0)) * 0.05 * np.sin(s * 9.0), top + way * 0.15])
            cloth, flags = CLOTHS[flags % 4], flags + 1
            kept += [faces(cloth, [corners], 1.0), faces(cloth, [corners[::-1]], 1.0)]
    return whole, falls


#: The ways that forty people walked, beside the rope: on each piece of ground, and to the middle of the ring.
WAYS = (((-57.4, -1.2), (-56.0, -4.6), (-55.2, -10.4)), ((-54.8, -21.8), (-55.4, -26.0), (-52.6, -30.4)), ((-44.0, -39.2), (-41.0, -43.4), (-36.0, -43.0)),
        ((-26.0, -43.6), (-20.6, -46.6), (-14.0, -49.2), (-7.4, -48.9), (-2.4, -48.7)))
#: Of them, the one of the piece that falls.
FALLING_WAY = 2


def _print(at, way, side):
    """A shoe on the dust: its sole and its heel, x and z."""
    way = np.asarray(way, float) / np.linalg.norm(way)
    right = np.array([-way[1], way[0]]) * side
    shape = lambda corners: [tuple(at + way * u + right * v) for u, v in corners]
    return (shape([(-0.02, -0.042), (0.09, -0.060), (0.165, -0.034), (0.18, 0.010), (0.12, 0.052), (-0.02, 0.040)]),
            shape([(-0.135, -0.030), (-0.05, -0.038), (-0.05, 0.036), (-0.135, 0.030), (-0.155, 0.014), (-0.155, -0.014)]))


def _prints(rng):
    """The steps of all of them, and of those the ones on the piece that falls."""
    whole, falls = [], []

    def go(points, kept, wander):
        """Somebody goes along some points."""
        points = np.array(points) + rng.normal(0, wander, (len(points), 2))
        side = 1
        for a, b in zip(points, points[1:]):
            way = (b - a) / np.linalg.norm(b - a)
            for s in np.arange(rng.uniform(0, 0.5), np.linalg.norm(b - a), 0.62):
                side = -side
                right = np.array([-way[1], way[0]])
                kept.extend(_print(a + way * (s + rng.uniform(-0.05, 0.05)) + right * side * 0.12, way + right * rng.uniform(-0.12, 0.2) * side, side))

    for index, way in enumerate(WAYS):
        for k in range(6):
            go(way if k % 4 else way[::-1], falls if index == FALLING_WAY else whole, 0.42)
    middle = np.array(RING)
    for x, z, _ in chair_places():
        # Each one stood before its chair, and then went away.
        out = (np.array([x, z]) - middle) / np.linalg.norm(np.array([x, z]) - middle)
        side = np.array([-out[1], out[0]])
        for foot in (-1, 1):
            whole.extend(_print(np.array([x, z]) - out * rng.uniform(0.50, 0.62) + side * foot * 0.13, -out + side * foot * 0.15, -foot))
        if rng.random() < 0.6:
            go([np.array([x, z]) - out * 0.7, middle + out * rng.uniform(1.5, 1.9)], whole, 0.12)
    for radius in (RING_RADIUS - 1.0, RING_RADIUS + 0.9, RING_RADIUS + 1.25, 2.0):
        angles = np.radians(np.arange(200, 520, 24) + rng.uniform(0, 20))
        go([middle + radius * np.array([np.cos(a), np.sin(a)]) for a in angles], whole, 0.10)
    result = []
    for shapes in (whole, falls):
        part = hangar._flat("print" + FLOOR, np.array(shapes))
        part.p[:, 1] = 0.007
        part.uv[:] = part.p[:, [0, 2]] / METRES
        result.append([part])
    return result


def _set_aside(library, rng):
    """The small stones that they took from where they were going to walk and sit."""
    parts, names = [], sorted(library)
    places = [at + rng.normal(0, 0.12, 2) for a, b in zip(WAYS[3][:-1], WAYS[3][1:-1]) for side in (-1, 1)
              for t in np.arange(0.06, 1.0, 0.17) for at in [np.array(a) + (np.array(b) - a) * t + np.array([(b[1] - a[1]), -(b[0] - a[0])]) / np.hypot(b[0] - a[0], b[1] - a[1]) * side * 1.5]]
    places += [np.array([-7.6, -45.2]) + rng.normal(0, 0.45, 2) for _ in range(9)]
    for at in places:
        size = rng.uniform(0.22, 0.46)
        parts.append(_stone(library, names[rng.integers(6)], size, translation(at[0], -size * 0.08, at[1]) @ turn(rng.uniform(0, 360)), 60))
    return parts


def _story(library, rng):
    """What only the story shows, each thing with its name."""
    whole, falls = _rope()
    prints = _prints(rng)
    chairs = [part for k, (x, z, degrees) in enumerate(chair_places()) for part in placed(_chair(CLOTHS[(k * 7 + k // 9) % 4]), translation(x, 0, z) @ turn(degrees))]
    things = {"chairs": chairs, "stones": _stone_heap(library, rng) + _set_aside(library, rng), "prints": prints[0], "prints_fall": prints[1], "plate": _plate(), "tag": _token_on_plate(), "recorder": _recorder(),
              "rope": whole, "rope_falls": falls}
    result = []
    for name, parts in things.items():
        for part in parts:
            part.material += THING + name
            result.append(part)
    return result


# --- The level -------------------------------------------------------------------------------------------------------

#: Of the things that have a name: the ones that throw their shadow on the light of the floor, and those that do in the story.
FROM_THE_START = ("leaf_a", "leaf_b", "falls")
IN_THE_STORY = FROM_THE_START + ("chairs", "stones", "plate", "recorder", "rope", "prints")


def compose(library):
    rng = np.random.default_rng(23)
    near = [piece for part in _slabs(rng) + _stones(library, rng) + _bridges() for piece in _apart(part, "falls")]
    return [part for part in near + _story(library, rng) + _land(rng) + _drum() + _halo() + _lock() + _bolts() if len(part.tris)]


def solids(library):
    boxes = []
    for name, x, z, size, degrees, sunk in COVER:
        place, part = _cover_place(library, name, x, z, size, degrees, sunk), library[name].transformed(scaling(size))
        # As wide as it is up to the head of the player.
        low = part.keep((part.p[part.tris][:, :, 1] < 2.4 - place[1, 3]).any(1))
        boxes.append(box_around([low], place))
    for name, *rest in TALL:
        place, size = _tall_place(library, name, *rest)
        part = library[name].transformed(np.diag([*size, 1.0]))
        matrix, wide = box_around([part.keep((part.p[part.tris][:, :, 1] < 2.4 - place[1, 3]).any(1))], place)
        # As high as it is: what shoots from above does not see through it.
        matrix[1, 3], wide = rest[2] / 2, np.array([wide[0] * 0.9, rest[2], wide[2] * 0.9])
        boxes.append((matrix, wide))
    for x, z, degrees, _high in BOLTS[:2]:
        boxes.append((translation(x, 2.2, z) @ turn(degrees), np.array([4.6, 5.4, 4.6])))
    return boxes


def marks():
    """The outlines that src/levels/beach.gd closes, as points of the model."""
    return {f"edge_{name}_{i:03d}": (x, 0.0, z) for name in AREAS for i, (x, z) in enumerate(walk(name))}


def emitters(parts, surfaces):
    lamps = Emitters()
    # The disc: its light is almost as hard as the one of a sun.
    far, side = KEY * 400.0, np.cross(KEY, (0, 1, 0))
    side /= np.linalg.norm(side)
    up = np.cross(side, KEY)
    a, b, c, d = (far + side * u * 26 + up * v * 11 for u, v in ((-1, -1), (1, -1), (1, 1), (-1, 1)))
    sun = np.array([[a, b, c], [a, c, d]])
    if np.cross(b - a, c - a) @ KEY > 0:
        sun = sun[:, ::-1]
    lamps.add(sun, DISC_LIGHT ** 0.75 * 330.0, 32)
    # The sky, violet, and what the station throws from the west.
    lamps.add(panel((20, 190, 0), 330, 330), np.array([0.52, 0.42, 0.86]) * 0.62, 32)
    for z in (-34, 34):
        lamps.add(np.array([[(-58, 6, z + 20), (-58, 6, z - 20), (-58, 34, z - 20)], [(-58, 6, z + 20), (-58, 34, z - 20), (-58, 34, z + 20)]], float),
                  np.array([0.55, 0.78, 1.0]) * 0.5, 16)
    # In the airlock: its two lamps have to be enough by themselves.
    lamps.add(panel((LOCK_X - hangar.DEPTH - 2.2, 4.5, LOCK_Z), 1.6, 1.4), np.array([1.0, 0.94, 0.84]) * 5.0, 24)
    add_glowing(lamps, parts, surfaces)
    return lamps


def _craters(points):
    """How the painted ones are lit, around 1."""
    light, sun = np.ones(len(points)), KEY[[0, 2]] / KEY[1]
    for x, z, radius in PAINTED:
        way = points[:, [0, 2]] - (x, z)
        far = np.linalg.norm(way, axis=1)
        r = far / radius
        # How much the ground goes up, going out: it does up to the rim, and then down.
        slope = 0.5 * np.exp(-((r - 0.72) / 0.24) ** 2) - 0.36 * np.exp(-((r - 1.2) / 0.2) ** 2)
        light -= slope * (way @ sun) / (far + 1e-6) * 0.72 + 0.12 * np.exp(-(r / 0.7) ** 2)
    return light


def _from_path(points):
    best = np.full(len(points), np.inf)
    for a, b in ((a, b) for way in WAYS for a, b in zip(np.array(way), np.array(way)[1:])):
        t = np.clip((points - a) @ (b - a) / ((b - a) @ (b - a)), 0, 1)
        best = np.minimum(best, np.linalg.norm(points - a - t[:, None] * (b - a), axis=1))
    return best


def floor_tone(points):
    """What the light of the floor is multiplied by: the large marks of the ground, that no texture could have without repeating."""
    flat = points * (1, 0, 1)
    fine = ground.rough(flat, 3.2, 3, 24)
    light = 1.0 + 0.30 * ground.rough(flat, 17.0, 3, 21) + 0.13 * fine
    # Stains of dark dust, as those of the moon.
    dark = _step(0.02, 0.38, ground.rough(flat, 14.0, 3, 41) + 0.10 * fine)
    pink = np.clip(0.5 + 0.9 * ground.rough(flat, 23.0, 2, 27), 0, 1)[:, None]
    # Joints of the rock, that come through the dust here and there.
    crack = np.abs(ground.rough(flat + 0.6 * fine[:, None], 13.0, 2, 33))
    light *= 1.0 - 0.5 * np.exp(-(crack / 0.012) ** 2) * _step(0.1, 0.5, ground.rough(flat, 19.0, 2, 36))
    light *= _craters(points)
    # Where forty people walked and sat, it is darker.
    light *= 1.0 - 0.36 * np.exp(-(_from_path(points[:, [0, 2]]) / 0.9) ** 2) * (0.8 + 0.6 * fine)
    ring = np.hypot(points[:, 0] - RING[0], points[:, 2] - RING[1])
    light *= 1.0 - 0.14 * (1 - _step(6.8, 8.4, ring)) * (0.8 + 0.4 * fine)
    # Most of all where they had their feet, and around the stones.
    light *= 1.0 - 0.20 * np.exp(-((ring - RING_RADIUS + 0.55) / 0.45) ** 2) - 0.16 * np.exp(-((ring - 2.0) / 0.7) ** 2)
    light = light[:, None] * (1 - dark[:, None] * (1 - np.array([0.58, 0.57, 0.68])))
    return light * (np.array([1.10, 1.0, 0.86]) * (1 - pink) + np.array([0.98, 0.93, 1.06]) * pink)


def tone(points, normals, materials):
    """The same for the rest: dust lies on what looks up, and what is deep goes to violet."""
    crag, sand = (materials == CRAG)[:, None], (materials == SAND)[:, None]
    result = 1 + crag * _step(0.45, 0.85, normals[:, 1:2]) * (np.array([1.30, 1.16, 0.98]) - 1)
    result = result * (1 + 0.16 * ground.rough(points * (1, 0, 1), 17.0, 3, 21)[:, None] * sand)
    return result * (1 + crag * _step(2.0, 34.0, -points[:, 1:2]) * (np.array([0.62, 0.55, 0.95]) - 1))


def can_walk(x, z):
    points = np.stack([x, z], 1)
    return np.any([ground.inside(points, walk(name)) for name in AREAS], 0)


def eyes():
    rng = np.random.default_rng(3)
    result = []
    for name in AREAS:
        ring = walk(name)
        points = rng.uniform(ring.min(0), ring.max(0), (400, 2))
        points = points[ground.inside(points, ring)][:70 if name == "rock" else 14]
        result += [(x, rng.choice([0.6, 1.8, 3.2, 5.5]), z) for x, z in points]
    # In the air, from one slab to the next one, and from above.
    result += [(-57, y, z) for z in (13, 19, 25, 31) for y in (4, 9, 14)] + [(-30, 6, 47), (-21, 6, 29), (-31, 5, -42), (-47, 5, -34), (-56, 5, -16)]
    return np.array(result + [(0, 12, 20), (0, 12, -20), (0, 10, -40)], float)


#: A material with less triangles is one draw call, wherever one looks.
FEW = 5000
#: See import_assets.py.
EYES = 3000


def edge_limit(points):
    x, y, z = points.T
    near = (np.abs(x) < 34) & (z > -66) & (z < 34) | (x > -66) & (x < -4) & (np.abs(z) < 64)
    return np.where(np.abs(y) < 0.001, 6.0, np.where(y > 12.0, 9.0, np.where(near & (y > -5.0), 1.7, np.where(near, 3.4, 6.0))))


def left_out(part):
    """What the low quality does without: the beams of the ring over the head."""
    centers = part.centers()
    far = np.hypot(*(centers[:, [0, 2]] - DRUM).T)
    return (part.material == station.SET) & (np.abs(centers[:, 1] - HALO_HEIGHT) < 2.6) & (far < station.HALO - 9) & (far > DRUM_RADIUS + 3)


def seen_outside(_eye, directions, distances):
    facing = directions @ HOLE
    sky = np.array([0.12, 0.09, 0.24]) + np.clip(facing, 0, 1)[:, None] ** 5 * np.array([0.7, 0.42, 0.25])
    disc = (np.abs(directions[:, 1] - HOLE[1]) < 0.06) & (facing > 0.8)
    return (sky + disc[:, None] * DISC_LIGHT * 9.0) * (distances > 1e8)[:, None]
