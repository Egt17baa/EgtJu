"""The cargo deck: a long hall of the demo made straight, with its outer wall open to space.

The floor is at y = 0. The dock is at the south end (+Z) and the reactor at the north one.
The windows are to the east (+X), between the legs of the ribs; the cargo, to the west."""
import numpy as np

from . import mesh
from .bake import Emitters
from .gltf import scaling, translation, turn
from .pieces import (DISC, DISC_LIGHT, FLOOR, add_glowing, backing, beam, block, box_around, lighter, loose, panel, placed,
                     room_boxes, sheet, size_of, sky_light, standing, unbent, wall_light, window_light)

FLOOR_HALF = 30.0
PANORAMA_EYE = (3.0, 3.0, 0.0)
BAY = 19.0
HALF_LENGTH = BAY * 1.5
#: X of the walls and of the glass, and height of the ceiling.
WEST, EAST, CEILING = -13.4, 13.6, 14.2
#: The window goes straight up to the bend of the ribs, and then leans in.
SILL, BEND, WINDOW_TOP, LEAN_X = 0.95, 8.7, 12.7, 9.4
RIB_FLOOR = -6.85
RIBS = (-HALF_LENGTH, -BAY / 2, BAY / 2, HALF_LENGTH)

TRIM = (0.0, 0.885, 1.0, 0.915)
BLUE, GRAY, OCHRE = ("prop_container2.010",), ("prop_container3.015",), ("prop_container4topbottom.004",)
FRAME = ("prop_container4bare2.005",)
CRATE, TALL, GREEN = ("prop_cargobox5a.019",), ("prop_cargobox3.021",), ("prop_cargobox4.019", "prop_cargobox3lid.020")
#: Scale of the containers between the lanes: the camera sees over them.
SMALL = 0.6
MIDDLE = -6.0
#: The cargo: pieces, x, y, z and the turn in degrees. What stands on another one is not solid.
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


def _west(parts, back):
    """From the straightened hall, where the outside is at +Z, to the west wall."""
    _, high = size_of(parts)
    return placed(parts, translation(back + high[2], 0, 0) @ turn(-90))


def _rib(structure):
    parts = unbent_plain(structure, "hall_circ1125_column1.003")
    parts = placed(parts, translation(92.0, -RIB_FLOOR, 0) @ turn(-90))
    # What the demo left open, because nobody could see it: under the beam and behind the leg.
    parts.append(sheet("trim_misc_1", (-9.0, 11.35, -1.0), (18.0, 0, 0), (0, 0, 2.0), 4.0, TRIM))
    back = ((-3.25, 0.0), (-3.25, 1.6), (-4.85, 5.1), (-4.85, 6.6), (-4.2, 7.2))
    for (x0, y0), (x1, y1) in zip(back, back[1:]):
        parts.append(sheet("trim_misc_1", (x0 + 0.12, y0, -0.85), (0, 0, 1.7), (x1 - x0, y1 - y0, 0), 4.0, TRIM))
    # The hoses that went along the lower deck would cross the way.
    parts = [part.keep((part.centers()[:, 1] > 1.2) | (np.abs(part.centers()[:, 0] - 5.0) > 6.6)) for part in parts]
    # Without what is under the floor and behind the wall.
    return lighter([mesh.clip(mesh.clip(part, (0, 1, 0), -0.1), (1, 0, 0), WEST - 0.4) for part in parts], 0.45)


def unbent_plain(structure, name):
    """A flat piece that crosses the hall, only turned to be along Z."""
    parts = structure.parts(name)
    middle = np.mean([part.p.mean(0) for part in parts], 0)
    return placed(parts, turn(-np.degrees(np.arctan2(middle[0], middle[2]))))


def _walls(structure):
    parts = []
    low = [_west(standing_at(unbent(structure.parts(name), BAY)), WEST) for name in
           ("hall_circ1125_LowerDeckWall_0Base.007", "hall_circ1125_LowerDeckWall_2FlatWithPanels.000",
            "hall_circ1125_LowerDeckWall_0Base.007")]
    top = max(size_of(wall)[1][1] for wall in low)
    high = standing_at(unbent(structure.parts("hall_circ1125_upperdeckwall_0base.008"), BAY))
    high = [mesh.clip(part, (0, -1, 0), -(CEILING - top + 0.3)) for part in high]
    for index, z in enumerate((-BAY, 0.0, BAY)):
        parts += placed(low[index], translation(0, 0, z))
        parts += placed(_west(high, WEST), translation(0, top - 0.3, z))
    # The ends, behind the doors.
    end = standing_at(unbent(structure.parts("hall_circ1125_upperdeckwall_0base.008"), (EAST - WEST) / 2 + 0.5))
    _, reach = size_of(end)
    for side in (-1, 1):
        for half in (-1, 1):
            # Its outside, +Z, to the end of the hall.
            place = translation(0, 0, side * HALF_LENGTH) @ turn(0 if side > 0 else 180)
            parts += placed(end, place @ translation(half * (EAST - WEST) / 4, 0, 0.3 - reach[2]))
        parts += beam("trim_misc_1", (WEST, 13.6, side * (HALF_LENGTH - 0.5)), (EAST, 13.6, side * (HALF_LENGTH - 0.5)),
                      0.8, 1.2, 6.0, TRIM)
    return parts


def standing_at(parts):
    """On y = 0, without moving it to the sides."""
    return placed(parts, translation(0, -size_of(parts)[0][1], 0))


def _doors(structure):
    small = standing(unbent(structure.parts("00littledoorimposter.001"), 9.7))
    big = standing(placed(structure.parts("doorreactor_imposter.001"), turn(-90)))
    return (placed(small, translation(0, -0.05, HALF_LENGTH - 0.9))
            + placed(big, translation(0, -0.05, -HALF_LENGTH + 1.0) @ scaling(1.3)))


def _windows():
    """The frame: a sill, the uprights and the beams. The glass is only what is not there."""
    parts, ends = [], (-HALF_LENGTH, HALF_LENGTH)
    parts += block("tile_painted_gun_metal", (EAST - 0.35, 0, ends[0]), (EAST + 0.5, SILL - 0.12, ends[1]), 3.0)
    parts += beam("trim_misc_1", (EAST - 0.05, SILL - 0.06, ends[0]), (EAST - 0.05, SILL - 0.06, ends[1]), 0.9, 0.12, 5.0, TRIM)
    parts += beam("floor_light", (EAST - 0.4, SILL - 0.28, ends[0]), (EAST - 0.4, SILL - 0.28, ends[1]), 0.06, 0.06, 5.0)
    for x, y, size in ((EAST, BEND, 0.45), (LEAN_X, WINDOW_TOP, 0.6)):
        parts += beam("trim_misc_1", (x, y, ends[0]), (x, y, ends[1]), size, size, 4.0, TRIM)
    count = 4 * 3
    for i in range(count + 1):
        z = -HALF_LENGTH + 2 * HALF_LENGTH * i / count
        if i % 4 == 0:
            continue
        thick = 0.34 if i % 2 == 0 else 0.2
        for start, end in (((EAST, SILL, z), (EAST, BEND, z)), ((EAST, BEND, z), (LEAN_X, WINDOW_TOP, z))):
            parts += beam("trim_misc_1", start, end, thick, thick, 4.0, TRIM, up=(0, 0, 1))
    # The deck outside, under the windows.
    parts.append(sheet("tile_tech_panels", (EAST + 0.5, 0.2, ends[1]), (6, -1.2, 0), (0, 0, -2 * HALF_LENGTH), 6.0))
    return parts


def _ceiling():
    parts, ends = [], (HALF_LENGTH, -HALF_LENGTH)
    parts.append(sheet("tile_rivet_panels", (WEST - 0.5, CEILING, -HALF_LENGTH), (LEAN_X - WEST + 0.5, 0, 0),
                       (0, 0, 2 * HALF_LENGTH), 5.0))
    parts.append(sheet("tile_painted_gun_metal", (LEAN_X, CEILING, -HALF_LENGTH), (0, WINDOW_TOP - CEILING, 0),
                       (0, 0, 2 * HALF_LENGTH), 4.0))
    for z in np.arange(-HALF_LENGTH + BAY / 4, HALF_LENGTH, BAY / 2):
        for x in (-8.0, 2.0):
            for part in beam("trim_misc_1", (x, CEILING - 0.15, z - 3.2), (x, CEILING - 0.15, z + 3.2), 1.7, 0.3, 4.0, TRIM):
                parts.append(part)
            parts.append(sheet("flat_emitter_powerful_white", (x - 0.55, CEILING - 0.32, z - 2.9), (1.1, 0, 0), (0, 0, 5.8), 1.0))
    for x in (-10.8, -3.0, 6.6):
        parts += beam("tile_default_metal", (x, CEILING - 0.35, ends[0]), (x, CEILING - 0.35, ends[1]), 0.5, 0.5, 3.0)
    return parts


#: From the west: x where it starts, material, part of the texture and length of each panel.
FLOOR_BANDS = (
    (-14.0, "tile_simple_floor", None, 4.0), (-8.6, "trim_misc_1", TRIM, 6.0),
    (-8.3, "tile_scifi_floor_panel", (0.0, 0.0, 1.0, 0.5), 4.4), (-4.4, "trim_misc_1", TRIM, 6.0),
    (-4.1, "tile_simple_floor", None, 4.0), (-0.9, "trim_misc_1", TRIM, 6.0), (-0.6, "floor_light", None, 4.0),
    (-0.48, "trim_misc_1", TRIM, 6.0), (-0.18, "ROAD", None, 0.0), (9.0, "trim_misc_1", TRIM, 6.0),
    (9.3, "floor_light", None, 4.0), (9.42, "trim_misc_1", TRIM, 6.0), (9.72, "tile_scifi_floor_panel", (0.0, 0.0, 1.0, 0.5), 4.4),
    (13.7, None, None, 0.0),
)


def _floor(structure):
    parts = []
    for (x, material, box, metres), (end, *_rest) in zip(FLOOR_BANDS[:-1], FLOOR_BANDS[1:]):
        if material == "ROAD":
            road = [part for part in unbent(structure.parts("FLOORhall_Road3"), BAY) if part.material == "set_asphalt"]
            low, high = size_of(road)
            fit = (scaling((end - x) / (high[2] - low[2]), 0.0001, 1.0) @ turn(90)
                   @ translation(0, 0, -(low[2] + high[2]) / 2))
            for z in (-BAY, 0.0, BAY):
                for part in placed(road, translation((x + end) / 2, 0, z) @ fit):
                    part.n[:] = (0, 1, 0)
                    part.p[:, 1] = 0.0
                    part.material += FLOOR
                    parts.append(part)
            continue
        parts.append(sheet(material + FLOOR, (x, 0, -HALF_LENGTH), (0, 0, 2 * HALF_LENGTH), (end - x, 0, 0), metres, box))
    return parts


def compose(structure, props):
    parts = _walls(structure) + _doors(structure) + _windows() + _ceiling() + _floor(structure)
    rib = _rib(structure)
    for z in RIBS:
        if abs(z) == HALF_LENGTH:
            # Half in the wall, and without the leg in the middle.
            whole = [part.keep(~((part.centers()[:, 0] > -7) & (part.centers()[:, 0] < 4) & (part.centers()[:, 1] < 9.6)))
                     for part in rib]
            parts += placed(whole, translation(0, 0, z * (1 - 0.6 / HALF_LENGTH)))
        else:
            parts += placed(rib, translation(0, 0, z))
    parts += backing("tile_painted_gun_metal", (WEST - 1.2, -0.5, -HALF_LENGTH - 1.0), (EAST + 1.0, CEILING, HALF_LENGTH + 1.0),
                     ("west", "north", "south", "down"))
    cache = {}
    for names, x, y, z, degrees in COVER:
        if (names, x > MIDDLE) not in cache:
            cache[names, x > MIDDLE] = lighter(_cargo(props, names, x), 0.35)
        parts += placed(cache[names, x > MIDDLE], translation(x, y, z) @ turn(degrees))
    return [part for part in parts if len(part.tris)]


def _cargo(props, names, x):
    parts = loose(props, names)
    return placed(parts, scaling(SMALL)) if x > MIDDLE and names in (BLUE, OCHRE, FRAME) else parts


def solids(structure, props):
    boxes = [box_around(_cargo(props, names, x), translation(x, y, z) @ turn(degrees)) for names, x, y, z, degrees in COVER]
    for z in RIBS[1:3]:
        boxes.append((translation(-2.6, 3.0, z), np.array([2.0, 6.0, 2.2])))
    return boxes + room_boxes((-10.3, 0, -27.4), (13.4, 13.8, 27.4))


def emitters(parts, surfaces):
    lamps = Emitters()
    # The disc, far away: its light comes in with the shape of the windows.
    far = DISC * 160.0
    side = np.cross(DISC, (0, 1, 0))
    lamps.add(window_light(far - side * 9 - np.array([0, 3, 0]), side * 18, (0, 6, 0))[:, ::-1], DISC_LIGHT * 1500.0, 24)
    # The rest of the sky, on the glass.
    lamps.add(window_light((EAST - 0.4, SILL, -HALF_LENGTH), (0, 0, 2 * HALF_LENGTH), (0, BEND - SILL, 0))[:, ::-1],
              np.array([0.62, 0.8, 1.0]) * 1.3, 48)
    # Lamps out of sight, over the lanes.
    lamps.add(panel((-7.0, 13.2, 0), 2, 26), np.array([0.85, 0.95, 1.0]) * 4.4, 32)
    lamps.add(panel((3.0, 13.2, 0), 2, 26), np.array([0.85, 0.95, 1.0]) * 2.0, 32)
    # Over the door of the reactor, where everything leads to.
    lamps.add(panel((0.0, 9.0, -23.5), 5, 1.5), np.array([0.85, 0.95, 1.0]) * 3.0, 24)
    # On what the windows do not reach: the wall of the dock, and what is between the ribs and the west.
    lamps.add(wall_light((0, 6.5, 19.0), (0, 0, 1), 22, 7), np.array([0.85, 0.95, 1.0]) * 1.6, 24)
    lamps.add(wall_light((0, 6.5, -17.0), (0, 0, -1), 22, 7), np.array([0.85, 0.95, 1.0]) * 0.8, 24)
    lamps.add(wall_light((-5.0, 6.0, 0), (-1, 0, 0), 52, 6), np.array([0.85, 0.95, 1.0]) * 0.8, 32)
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
    return np.where(near, 1.0, 2.2)


def seen_outside(_eye, directions, distances):
    return sky_light(directions) * (distances > 1e8)[:, None]
