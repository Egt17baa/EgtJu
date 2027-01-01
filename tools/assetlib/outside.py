"""What the endings show out of the levels: a cabin with a window, at the origin, and the
station seen from space, much smaller than it is, at STATION."""
import numpy as np

from . import beach, ground, kits, station
from .bake import Emitters
from .furniture import OWN, SHELL, cushion, seat, speaker
from .gltf import scaling, translation, turn
from .pieces import (DISC, DISC_LIGHT, FLOOR, THING, add_glowing, beam, block, lighter, loose, panel, placed, room_boxes, sheet, size_of,
                     sky_light, window_light)

FLOOR_HALF = 6.0
PANORAMA_EYE = (0.5, 1.6, 0.0)
#: The cabin, from wall to wall. Its window is to the east.
HALF_X, HALF_Z, CEILING = 4.0, 2.0, 3.0
STATION = np.array([0.0, 0.0, 300.0])
RING_RADIUS = 24.0
#: A plain stretch of trim_misc_1.
TRIM = (0.0, 0.885, 1.0, 0.915)


def _cabin():
    """Its pieces are those of tools/blender/things/cabin.py."""
    parts = []
    piece = lambda title, matrix, tag="": kits.piece("cabin", title, matrix, tag)
    for side, depth, along, title in ((90, HALF_X, 0, "aft"), (-90, HALF_X, 0, "window"), (0, HALF_Z, -2, "lockers"), (0, HALF_Z, 2, "padded"),
                                      (180, HALF_Z, -2, "padded"), (180, HALF_Z, 2, "padded")):
        parts += piece(title, turn(side) @ translation(along, 0, -depth))
    for x in (-2, 2):
        parts += piece("floor", translation(x, 0, 0), FLOOR) + piece("ceiling", translation(x, CEILING, 0))
    parts += piece("console", translation(-0.6, 0, -1.55)) + piece("chest", translation(-2.9, 0, 1.5) @ turn(180))
    return parts


#: The seat beside whoever leaves, and its turn: src/levels/outside.gd says who goes in it.
SEAT, SEAT_TURN = (0.95, 0.0, -0.90), -112.0


def _seat():
    """The free one, as those of the ship of the hangar, and the loudspeaker that may go in it."""
    place = translation(*SEAT) @ turn(SEAT_TURN)
    foot = cushion(SHELL, (-0.12, -0.42, -0.14), (0.12, -0.08, 0.14), 0.03) + cushion(SHELL, (-0.28, -0.44, -0.30), (0.28, -0.36, 0.30), 0.03)
    friend = placed(speaker(), place @ translation(0, 0.70, 0.10))
    for part in friend:
        part.material += THING + "speaker_seat"
    return placed(seat() + foot, place @ translation(0, 0.42, 0)) + friend


#: The model of the station is so many times smaller than it is.
SCALE = 0.3
#: How much less than in the station the lamps of the cabin give.
CABIN_LAMPS = 0.28
#: The lamps here are those of the station, and weaker than the ones of the rock itself.
RESTYLED = {"regolith": dict(tint=(0.92, 0.68, 0.54)), "crag": dict(tint=(1.0, 0.80, 0.72))}
#: Nobody comes near it: what repeats has to be large.
FAR_METRES = 34.0


def _station(props):
    """All of it: see station.py. Here the middle of its ring is the origin."""
    parts = [part for _side, _y, made in station.drum(rows=(-12.0, *station.ROWS)) for part in made] + station.caps() + station.keel(-12.0) + station.ring()
    for k in range(4):
        parts += station.spoke(22.5 + 11.25 + 90.0 * k)
    # A second drum on the first one, with half its size, and what is on its top.
    small = translation(0, station.TOP + 8.0, 0) @ scaling(0.5)
    parts += placed([part for _side, _y, made in station.drum(rows=(0.0, 12.0, 26.4, 38.4), collars=(24.0, 50.4), pillars=False, works=False) for part in made]
                    + station.caps(y=52.8), small)
    parts += station.wings(station.HALO_HEIGHT + 56.0, 20.0) + station.wings(station.HALO_HEIGHT - 42.0, 20.0)
    top = station.TOP + 8.0 + 26.4
    for x, z, size in ((0.0, 0.0, 1.5), (4.0, 2.5, 1.0)):
        parts += placed(station.piece("mast"), translation(x, top + 5.0, z) @ scaling(size))
    for k, (degrees, size) in enumerate(ANTENNAS):
        parts += station.antenna(antenna_place(degrees, size), "%d" % k)
    # Where ships come, and the containers that one left.
    for side, y in ((2, 27.0), (6, 27.0), (10, 27.0), (14, 27.0), (4, 79.0), (12, 79.0)):
        parts += station.piece("port", station.on_side(side, y + 5.0) @ scaling(1.3))
    parts = placed(parts, scaling(SCALE) @ translation(0, -station.HALO_HEIGHT, 0))
    for i, name in enumerate(("prop_container2.010", "prop_container4topbottom.004", "prop_container3.015")):
        box = lighter(loose(props, (name,)), 0.7)
        parts += placed(box, turn(150 + i * 14) @ translation(0, 1.7, RING_RADIUS))
    return placed(parts, translation(*STATION))


#: The antennas that src/levels/outside.gd turns: where they are around the top of the drum, and their size.
ANTENNAS = ((40.0, 2.0), (165.0, 1.6), (290.0, 2.4))


def antenna_place(degrees, size):
    """On the top of the drum, in its own metres."""
    return turn(degrees) @ translation(0, station.TOP + 2.0, 19.5) @ scaling(size)


def _rock():
    """What the station is bolted to, as beach.py has it, but only its shape: the ground, what holds it and the bolts."""
    parts = []
    land = ground.smooth(beach.LAND, 7.0, 2.0, 77)
    levels = ((0, 0, 0, 0), (2, 0, -0.5, 1.2), (8, 0.02, 0, 4.0), (17, 0.05, 0, 6.0), (28, 0.11, 0, 7.0), (41, 0.20, 0, 8.0), (55, 0.31, 0, 8.0), (70, 0.44, 0, 8.0), (86, 0.58, 0, 8.0), (103, 0.73, 0, 7.0),
              (120, 0.87, 0, 5.0), (136, 1.0, 0, 1.0))
    rng = np.random.default_rng(5)
    free = ground.scatter(land.min(0), land.max(0), lambda p: np.full(len(p), 10.0), rng)
    free = free[ground.away(free, land) < -4.0]
    parts.append(ground.joined(beach.SAND, np.r_[land, free], lambda c: ground.inside(c, land), beach._land_height))
    parts.append(ground.cliff(beach.CRAG, land, levels, 31, 0.25, FAR_METRES, beach._land_height(land)))
    for index, name in enumerate(sorted(beach.AREAS)):
        ring = beach.outline(name, 5.0)
        deep = np.ptp(ring, 0).max() * (0.9 if name == "rock" else 1.2)
        parts.append(ground.sheet_of(beach.SAND, ring, lambda p: np.full(len(p), 9.0), rng))
        parts.append(ground.cliff(beach.CRAG, ring, ((0, 0, 0, 0), (deep * 0.12, 0.03, 0, 1.4), (deep * 0.35, 0.18, 0, 2.2), (deep * 0.7, 0.55, 0, 2.0), (deep, 1.0, 0, 0.5)),
                                  60 + 7 * index, 0.25, FAR_METRES))
    for x, z, _turn, high in beach.BOLTS:
        foot, way = np.array([x, 0.0, z]), np.array([beach.DRUM[0] - x, 0.0, beach.DRUM[1] - z])
        wall = np.array([beach.DRUM[0], high, beach.DRUM[1]]) - way / np.linalg.norm(way) * beach.DRUM_RADIUS
        base = foot + (0, float(beach._land_height([(x, z)])[0]), 0)
        parts += beam("trim_misc_1", base + (0, 8.0, 0), wall, 1.6, 1.6, 5.0, TRIM, up=(0, 0, 1))
        parts += block("tile_painted_gun_metal", base - (4.0, 2.0, 4.0), base + (4.0, 8.0, 4.0), 5.0)
        parts += block("kit_light", base + (-4.2, 5.6, -4.2), base + (4.2, 6.4, 4.2), 5.0)
    return placed(parts, _rock_place())


def _rock_place():
    # The black hole is on the same side of it in both places.
    degrees = np.degrees(np.arctan2(-DISC[0], -DISC[2]) - np.arctan2(-beach.HOLE[0], -beach.HOLE[2]))
    return translation(*(STATION - (0, beach.HALO_HEIGHT * SCALE, 0))) @ turn(degrees) @ scaling(SCALE) @ translation(-beach.DRUM[0], 0, -beach.DRUM[1])


def compose(_structure, props):
    return [part for part in _cabin() + _station(props) + _rock() + _seat() if len(part.tris)]


def left_out(part):
    """What the low quality does without: the loose slabs around the rock."""
    centers = part.centers()
    local = (np.c_[centers, np.ones(len(centers))] @ np.linalg.inv(_rock_place()).T)[:, [0, 2]]
    rings = [beach.outline(name, 5.0) for name in beach.AREAS if name != "rock"]
    around = np.any([ground.inside(local, ring.mean(0) + (ring - ring.mean(0)) * 1.3) for ring in rings], 0)
    return around & np.isin(part.material, (beach.SAND, beach.CRAG)) & (centers[:, 2] > 150.0)


def vessels():
    """What flies around, by name: they look at -Z, with their middle at the origin. See tools/blender/things/craft.py."""
    return {name: kits.piece("craft", name, turn(180)) for name in ("ship", "capsule")}


def solids(_structure, _props):
    return room_boxes((-HALF_X, 0, -HALF_Z), (HALF_X, CEILING, HALF_Z))


def emitters(parts, surfaces):
    lamps = Emitters()
    far = DISC * 900.0
    side = np.cross(DISC, (0, 1, 0))
    lamps.add(window_light(far - side * 60 - np.array([0, 20, 0]), side * 120, (0, 40, 0))[:, ::-1], DISC_LIGHT * 1100.0, 24)
    lamps.add(window_light((HALF_X - 0.4, 1.1, -HALF_Z), (0, 0, 2 * HALF_Z), (0, 1.9, 0))[:, ::-1],
              np.array([0.62, 0.8, 1.0]) * 0.7, 24)
    lamps.add(panel((0, CEILING - 0.2, 0), 3.4, 1.4), np.array([1.0, 0.95, 0.86]) * 0.45, 24)
    # The stars and the clouds, from the other side of the station.
    lamps.add(panel(STATION - DISC * 200 + (0, 160, 0), 90, 90), np.array([0.45, 0.65, 1.0]) * 8.0, 24)
    add_glowing(lamps, parts, surfaces)
    # The lamps of the cabin are close to walls that are very light: they give less than those of the station.
    for group in lamps.groups[-1:]:
        corners, _normals, radiance = group[:3]
        radiance[np.linalg.norm(corners.mean(1), axis=1) < 20.0] *= CABIN_LAMPS
    return lamps


#: Its shadow falls on the seat, which has the same color without it.
FROM_THE_START = ("speaker_seat",)


def can_walk(x, _z):
    """Nobody plays here."""
    return np.zeros(len(x), bool)


def eyes():
    rng = np.random.default_rng(3)
    inside = np.array([(rng.uniform(-3.4, 3.2), rng.uniform(0.6, 2.6), rng.uniform(-1.6, 1.6)) for _ in range(50)])
    around = rng.normal(size=(60, 3))
    around[:, 1] = around[:, 1] * 0.7 + 0.2
    return np.concatenate([inside, STATION + around / np.linalg.norm(around, axis=1, keepdims=True) * 95.0])


def edge_limit(points):
    return np.where(np.linalg.norm(points - STATION, axis=1) < 100.0, 7.0, 0.6)


def seen_outside(_eye, directions, distances):
    return sky_light(directions) * (distances > 1e8)[:, None]
