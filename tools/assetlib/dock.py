"""The maintenance dock: a small white workshop, where a robot slept next to its window.

The floor is at y = 0. The bed of the robot is to the south (+Z), the door to the cargo deck
to the north, the window to the east and a rover that nobody finished repairing to the west.
The walls are pieces of the MegaKit, bigger than they were: SCALE."""
import numpy as np

from .bake import Emitters
from .gltf import scaling, translation, turn
from .pieces import (DISC, DISC_LIGHT, FLOOR, add_glowing, backing, beam, box_around, kit, lighter, loose, panel, placed,
                     room_boxes, sheet, sky_light, standing, unbent, window_light)

FLOOR_HALF = 12.0
PANORAMA_EYE = (1.0, 2.2, 0.0)
SCALE = 1.25
TILE = 4 * SCALE
HALF_X, HALF_Z = TILE * 2, TILE * 1.5
WALL_TOP, CEILING = 3 * SCALE, 5 * SCALE
#: Of the panes of the window pieces.
GLASS = (1.05 * SCALE, 3.0 * SCALE)
TRIM = (0.0, 0.885, 1.0, 0.915)

WEST, SOUTH, NORTH, EAST = 0, 90, -90, 180
#: The walls: side, place along it (0 is its middle), lower piece and upper one.
WALLS = (
    (WEST, -1, "WallAstra_Straight", "TopCables_Straight"), (WEST, 0, "WallAstra_Straight_Divided", "TopCables_Straight"),
    (WEST, 1, "WallAstra_Straight_Broken", "TopCables_Straight_Hanging"),
    (EAST, -1, "WallWindow_Straight", "TopAstra_Straight"), (EAST, 0, "WallWindow_Straight", "TopAstra_Straight"),
    (EAST, 1, "WallWindow_Straight", "TopAstra_Straight"),
    (SOUTH, -1.5, "WallBand_Straight", "TopPlastic_Straight"), (SOUTH, -0.5, "WallAstra_Straight_Flat", "TopPlastic_Straight"),
    (SOUTH, 0.5, "WallAstra_Straight_Flat", "TopPlastic_Straight"), (SOUTH, 1.5, "WallBand_Straight", "TopPlastic_Straight"),
    (NORTH, -1.5, "WallAstra_Straight", "TopAstra_Straight"), (NORTH, 1.5, "WallAstra_Straight", "TopAstra_Straight"),
    (NORTH, -0.5, None, "TopAstra_Straight"), (NORTH, 0.5, None, "TopAstra_Straight"),
)
ROVER = ("scificar_body.001", "scificar_bodydoor.001", "scificar_dump.001", "scificar_dumpdoor.001")
CRATE, TALL, GREEN = ("prop_cargobox5a.019",), ("prop_cargobox3.021",), ("prop_cargobox4.019", "prop_cargobox3lid.020")
#: What stands on the floor: pieces, x, y, z and the turn in degrees.
COVER = (
    (ROVER, -7.3, 0.0, -1.9, 0),
    (CRATE, 5.8, 0.0, -4.9, 8), (TALL, 7.9, 0.0, -4.6, 0),
    (GREEN, 5.7, 0.83, -4.9, 95),
    (("prop_gastriple.009",), -9.1, 0.0, 4.4, 90), (("prop_barrel3.013",), -8.9, 0.0, 6.2, 0),
    (("prop_barrel2.006",), -8.1, 0.0, 6.7, 0),
    (("prop_tripodlight.002",), -3.9, 0.0, -5.6, 60),
    (("prop_barrelcart.002",), 8.8, 0.0, 6.4, 200),
)
#: The same, with pieces of the MegaKit. The ones that lie flat are not solid.
KIT_COVER = (("Prop_Computer", 3.1, 0.0, 6.5, 180), ("Prop_Chest", -4.6, 0.0, 6.6, 180),
             ("Prop_Cable_3", 1.4, 0.0, 5.6, 60), ("Prop_Cable_1", -2.4, 0.0, 6.2, 20))
FLAT_COVER = ("Prop_Cable_3", "Prop_Cable_1")
#: The floor, seen from above: a row for each line of tiles, from the north.
PLATES = {"P": "Platform_CenterPlate", "M": "Platform_Metal2", "D": "Platform_DarkPlates", "S": "Platform_Simple2"}
PLAN = ("DMPM", "DMPM", "DMPM")


class Kit:
    """The pieces of the MegaKit that have been read already."""

    def __init__(self, root):
        self.root, self.known = root, {}

    def __call__(self, name):
        if name not in self.known:
            self.known[name] = kit(self.root, name)
        return self.known[name]


def _walls(pieces):
    parts = []
    for side, along, low, high in WALLS:
        depth = HALF_X if side in (WEST, EAST) else HALF_Z
        place = turn(side) @ translation(2 * SCALE - depth, 0, along * TILE) @ scaling(SCALE, SCALE, SCALE)
        for name in (low, high):
            if name:
                parts += placed(pieces(name), place)
    for x in (-1, 1):
        for z in (-1, 1):
            corner = translation(x * (HALF_X - 0.15), 0, z * (HALF_Z - 0.15)) @ turn(-45 * x * z + (0 if x < 0 else 180))
            parts += placed(pieces("Column_Simple"), corner @ scaling(SCALE, SCALE, SCALE))
    # The pieces do not meet: a post on each joint, and something behind them.
    for x in (-TILE, TILE):
        for side in (-1, 1):
            at = (x, 0.0, side * (HALF_Z - 0.25))
            parts += beam("trim_misc_1", at, (x, WALL_TOP + 0.3, at[2]), 0.7, 0.8, 4.0, TRIM, up=(0, 0, 1))
    parts += backing("tile_painted_gun_metal", (-HALF_X - 1.0, -0.3, -HALF_Z - 1.0), (HALF_X + 0.6, CEILING, HALF_Z + 1.0),
                     ("west", "north", "south", "down"))
    # The window has no glass: the outside is right there.
    return [part for part in parts if not (part.material == "kit_glass" and part.p[:, 0].min() > HALF_X - 1.0)]


def _bed(pieces):
    """Where the robot slept: a padded niche between two columns, with its light on."""
    z = HALF_Z - 0.35
    parts = [sheet("MI_PaddedWall", (1.7, 0.1, z), (-3.4, 0, 0), (0, 3.4, 0), 3.4)]
    for x in (-1.95, 1.95):
        parts += placed(pieces("Column_Astra"), translation(x, 0, z) @ turn(90) @ scaling(1.2))
    parts += beam("trim_misc_1", (-2.4, 3.6, z - 0.1), (2.4, 3.6, z - 0.1), 0.9, 0.35, 4.0, TRIM)
    parts += beam("floor_light", (-1.6, 3.4, z - 0.45), (1.6, 3.4, z - 0.45), 0.12, 0.08, 4.0)
    parts += placed(pieces("Platform_Round1"), translation(0, -0.13, 5.4) @ scaling(0.55, 0.9, 0.55))
    return parts


def _door(structure):
    door = standing(unbent(structure.parts("00littledoorimposter.001"), 9.7))
    # Between the door and the walls.
    fill = [sheet("tile_painted_gun_metal", (-TILE, 0, -HALF_Z + 0.35), (TILE * 2, 0, 0), (0, WALL_TOP + 0.4, 0), 3.0)]
    return fill + placed(door, translation(0, -0.05, -HALF_Z + 0.25) @ turn(180) @ scaling(1.02, 0.94, 1.0))


def _ceiling():
    parts = [sheet("tile_rivet_panels", (-HALF_X, CEILING, -HALF_Z), (2 * HALF_X, 0, 0), (0, 0, 2 * HALF_Z), 5.0)]
    for x in (-TILE, 0.0, TILE):
        parts += beam("trim_misc_1", (x, CEILING - 0.2, -HALF_Z), (x, CEILING - 0.2, HALF_Z), 0.5, 0.4, 5.0, TRIM)
    for x in (-1.5, -0.5, 0.5, 1.5):
        for z in (-0.75, 0.75):
            at = np.array([x * TILE, CEILING - 0.12, z * TILE * 0.92])
            parts += beam("trim_misc_1", at - (0, 0, 2.5), at + (0, 0, 2.5), 1.5, 0.24, 4.0, TRIM)
            parts.append(sheet("kit_light", at + (-0.3, -0.13, -2.2), (0.6, 0, 0), (0, 0, 4.4), 1.0))
    return parts


def _floor(pieces):
    parts = []
    for row, line in enumerate(PLAN):
        for column, letter in enumerate(line):
            place = translation((column - 1.5) * TILE, 0, (row - 1) * TILE) @ scaling(SCALE)
            for part in placed(pieces(PLATES[letter]), place):
                part.p[:, 1] = 0.0
                part.material += FLOOR
                parts.append(part.keep(np.abs(part.n[part.tris[:, 0], 1]) > 0.5))
    return parts


def _cover(props, names):
    """The rover is smaller than it was: the camera sees over it."""
    parts = loose(props, names)
    return placed(parts, scaling(0.76)) if names == ROVER else parts


def compose(structure, props, kit_root):
    pieces = Kit(kit_root)
    parts = _walls(pieces) + _bed(pieces) + _door(structure) + _ceiling() + _floor(pieces)
    for names, x, y, z, degrees in COVER:
        parts += placed(lighter(_cover(props, names), 0.55 if names == ROVER else 0.25),
                        translation(x, y, z) @ turn(degrees))
    for name, x, y, z, degrees in KIT_COVER:
        parts += placed(standing(pieces(name)), translation(x, y, z) @ turn(degrees))
    return [part for part in parts if len(part.tris)]


def solids(_structure, props, kit_root):
    boxes = [box_around(_cover(props, names), translation(x, y, z) @ turn(degrees)) for names, x, y, z, degrees in COVER]
    return boxes + [box_around(standing(kit(kit_root, name)), translation(x, y, z) @ turn(degrees))
                    for name, x, y, z, degrees in KIT_COVER if name not in FLAT_COVER] + room_boxes((-9.4, 0, -6.9), (9.6, 5.7, 6.7))


def emitters(parts, surfaces):
    lamps = Emitters()
    far = DISC * 160.0
    side = np.cross(DISC, (0, 1, 0))
    lamps.add(window_light(far - side * 9 - np.array([0, 3, 0]), side * 18, (0, 6, 0))[:, ::-1], DISC_LIGHT * 1700.0, 24)
    lamps.add(window_light((HALF_X - 0.6, GLASS[0], -HALF_Z), (0, 0, 2 * HALF_Z), (0, GLASS[1] - GLASS[0], 0))[:, ::-1],
              np.array([0.62, 0.8, 1.0]) * 1.6, 32)
    lamps.add(panel((0, CEILING - 0.45, 0), HALF_X * 0.8, HALF_Z * 0.8), np.array([1.0, 0.98, 0.94]) * 0.7, 32)
    add_glowing(lamps, parts, surfaces)
    return lamps


def can_walk(x, z):
    """src/levels/dock.gd has the same limits."""
    return (np.abs(x) < 8.0) & (np.abs(z) < 5.6)


def eyes():
    """Places from where the scenes of the story see the room."""
    rng = np.random.default_rng(3)
    return np.array([(rng.uniform(-9, 9), rng.choice([0.6, 1.8, 3.0]), rng.uniform(-6.6, 6.6)) for _ in range(40)])


def edge_limit(points):
    return np.full(len(points), 0.8)


def seen_outside(_eye, directions, distances):
    return sky_light(directions) * (distances > 1e8)[:, None]
