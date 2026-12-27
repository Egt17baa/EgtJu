"""What the endings show out of the levels: a cabin with a window, at the origin, and the
station seen from space, much smaller than it is, at STATION."""
import numpy as np

from . import beach, dock, ground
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
RING_RADIUS, RING_PIECES = 24.0, 36
#: What was up looks at +Z.
TIP_AHEAD = np.array([[1, 0, 0, 0], [0, 0, -1, 0], [0, 1, 0, 0], [0, 0, 0, 1.0]])
TRIM = dock.TRIM


def _cabin(kit_root):
    pieces, parts = dock.Kit(kit_root), []
    for side, depth, along, name in ((180, HALF_X, 0, "WallWindow_Straight"), (0, HALF_X, 0, "WallAstra_Straight_Divided"),
                                     (90, HALF_Z, -0.5, "WallAstra_Straight"), (90, HALF_Z, 0.5, "WallBand_Straight"),
                                     (-90, HALF_Z, -0.5, "WallBand_Straight"), (-90, HALF_Z, 0.5, "WallAstra_Straight_Flat")):
        parts += placed(pieces(name), turn(side) @ translation(2 - depth, 0, along * 4))
    parts = [part for part in parts if not (part.material == "kit_glass" and part.p[:, 0].min() > HALF_X - 1.0)]
    # Where two different panels meet there is a gap.
    for z in (-HALF_Z - 0.05, HALF_Z + 0.05):
        parts += beam("trim_misc_1", (0, 0, z), (0, CEILING, z), 0.5, 0.6, 4.0, TRIM, up=(1, 0, 0))
    for x in (-HALF_X + 0.1, HALF_X - 0.1):
        for z in (-HALF_Z + 0.1, HALF_Z - 0.1):
            parts += beam("trim_misc_1", (x, 0, z), (x, CEILING, z), 0.7, 0.7, 4.0, TRIM, up=(1, 0, 0))
    for x in (-2, 2):
        for part in placed(pieces("Platform_Metal2"), translation(x, 0, 0)):
            part.p[:, 1] = 0.0
            part.material += FLOOR
            parts.append(part)
    parts.append(sheet("tile_rivet_panels", (-HALF_X - 0.3, CEILING, -HALF_Z - 0.3), (2 * HALF_X + 0.6, 0, 0),
                       (0, 0, 2 * HALF_Z + 0.6), 3.0))
    for z in (-1.0, 1.0):
        parts += beam("trim_misc_1", (-3.6, CEILING - 0.06, z), (3.6, CEILING - 0.06, z), 0.6, 0.12, 4.0, TRIM)
        parts.append(sheet("kit_light", (-3.4, CEILING - 0.13, z - 0.12), (6.8, 0, 0), (0, 0, 0.24), 1.0))
    parts += placed(pieces("Prop_Computer"), translation(-1.2, 0, -1.55))
    parts += placed(pieces("Prop_Chest"), translation(-2.9, 0, 1.5) @ turn(180))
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


def _station(structure, props):
    parts = []
    tower = lighter(loose(structure, ("Circle.008",)), 0.3)
    parts += placed(tower, translation(0, -26.6, 0) @ scaling(1.55))
    parts += placed(tower, translation(0, 26.6, 0) @ np.diag([1.0, -1.0, -1.0, 1.0]) @ scaling(1.55))
    # The light behind its windows.
    parts += beam("kit_light", (0, -17, 0), (0, 17, 0), 7.0, 7.0, 5.0, up=(1, 0, 0))
    angles = np.arange(RING_PIECES + 1) / RING_PIECES * 2 * np.pi
    ring = np.stack([np.cos(angles), 0 * angles, np.sin(angles)], 1) * RING_RADIUS
    for i, (start, end) in enumerate(zip(ring, ring[1:])):
        out = (start + end) / np.linalg.norm(start + end)
        parts += beam("tile_tech_panels_color" if i % 3 else "tile_tech_panels", start, end, 5.0, 3.4, 5.0)
        parts += beam("trim_misc_1", start - out * 2.9, start + out * 2.9, 0.7, 4.1, 5.0, TRIM)
        if i % 6 != 5:
            for y in (-0.55, 0.55):
                parts += beam("kit_light", start + (end - start) * 0.18 + out * 2.52 + (0, y, 0),
                              start + (end - start) * 0.82 + out * 2.52 + (0, y, 0), 0.1, 0.34, 1.0)
    for i in range(4):
        way = np.array([np.cos(i * np.pi / 2 + 0.4), 0, np.sin(i * np.pi / 2 + 0.4)])
        parts += beam("tile_painted_gun_metal", way * 5, way * (RING_RADIUS - 2), 2.2, 2.2, 3.0)
        parts += beam("floor_light", way * 6 + (0, 1.15, 0), way * (RING_RADIUS - 3) + (0, 1.15, 0), 0.25, 0.1, 3.0)
    # The solar panels, over and under the ring.
    for y in (-15.0, 15.0):
        for side in (-1, 1):
            parts += beam("trim_misc_1", (side * 5, y, 0), (side * 47, y, 0), 0.7, 0.7, 5.0, TRIM)
            for k in range(4):
                x = side * (14.0 + k * 10.0)
                parts += block("solar_panel", (x - 4.6, y - 0.12, -6.5), (x + 4.6, y + 0.12, 6.5), 4.6)
                parts += beam("trim_misc_1", (x - 4.8, y, -6.7), (x - 4.8, y, 6.7), 0.3, 0.4, 5.0, TRIM)
    # The docks: containers under the ring.
    for i, name in enumerate(("prop_container2.010", "prop_container4topbottom.004", "prop_container3.015")):
        box = lighter(loose(props, (name,)), 0.7)
        for k in range(2):
            angle = 150 + i * 14 + k * 180
            parts += placed(box, turn(angle) @ translation(0, 1.7, RING_RADIUS))
    return placed(parts, translation(*STATION))


#: The model of the station is so many times smaller than it is.
SCALE = 0.3
#: The lamps here are those of the station, and weaker than the ones of the rock itself.
RESTYLED = {"regolith": dict(tint=(0.92, 0.68, 0.54)), "crag": dict(tint=(1.0, 0.80, 0.72))}
#: Nobody comes near it: what repeats has to be large.
FAR_METRES = 34.0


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


def compose(structure, props, kit_root):
    return [part for part in _cabin(kit_root) + _station(structure, props) + _rock() + _seat() if len(part.tris)]


def left_out(part):
    """What the low quality does without: the loose slabs around the rock."""
    centers = part.centers()
    local = (np.c_[centers, np.ones(len(centers))] @ np.linalg.inv(_rock_place()).T)[:, [0, 2]]
    rings = [beach.outline(name, 5.0) for name in beach.AREAS if name != "rock"]
    around = np.any([ground.inside(local, ring.mean(0) + (ring - ring.mean(0)) * 1.3) for ring in rings], 0)
    return around & np.isin(part.material, (beach.SAND, beach.CRAG)) & (centers[:, 2] > 150.0)


def vessels(structure, props):
    """What flies around, by name: they look at -Z, with their middle at the origin."""
    ship = loose(props, ("Scifitrain_locomotive.001", "Scifitrain_locomotive_glass.001"))
    low, high = size_of(ship)
    along = turn(90) if high[0] - low[0] > high[2] - low[2] else np.eye(4)
    ship = placed(lighter(ship, 0.55), along @ translation(0, -high[1] / 2, 0))
    capsule = placed(lighter(loose(structure, ("Circle.008",)), 0.45), turn(180) @ TIP_AHEAD @ scaling(0.36) @ translation(0, -8.5, 0))
    return {"ship": ship, "capsule": capsule}


def solids(_structure, _props, _kit_root):
    return room_boxes((-HALF_X, 0, -HALF_Z), (HALF_X, CEILING, HALF_Z))


def emitters(parts, surfaces):
    lamps = Emitters()
    far = DISC * 900.0
    side = np.cross(DISC, (0, 1, 0))
    lamps.add(window_light(far - side * 60 - np.array([0, 20, 0]), side * 120, (0, 40, 0))[:, ::-1], DISC_LIGHT * 1100.0, 24)
    lamps.add(window_light((HALF_X - 0.4, 1.1, -HALF_Z), (0, 0, 2 * HALF_Z), (0, 1.9, 0))[:, ::-1],
              np.array([0.62, 0.8, 1.0]) * 1.1, 24)
    lamps.add(panel((0, CEILING - 0.2, 0), 3.4, 1.4), np.array([1.0, 0.95, 0.86]) * 1.75, 24)
    # The stars and the clouds, from the other side of the station.
    lamps.add(panel(STATION - DISC * 200 + (0, 160, 0), 90, 90), np.array([0.45, 0.65, 1.0]) * 8.0, 24)
    add_glowing(lamps, parts, surfaces)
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
    return np.where(np.linalg.norm(points - STATION, axis=1) < 100.0, np.where(points[:, 1] < -14.0, 5.0, 2.4), 0.6)


def seen_outside(_eye, directions, distances):
    return sky_light(directions) * (distances > 1e8)[:, None]
