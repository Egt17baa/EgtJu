"""The reactor room: which pieces it has and where, and what lights it.

The play floor is at y = 0 and the room is a circle around the origin. The core stands
to the north (-Z), over a pit. Pieces of the Godot TPS demo keep the places that they had
around the room, but its core, which was in the middle, moves to CORE_Z."""
import numpy as np

from . import mesh
from .bake import Emitters
from .gltf import Part, scaling, translation, turn
from .pieces import BACKING, FLOOR, add_glowing, block, box_around, kit, loose, panel, placed, sheet, sphere, standing, wall_light

CORE_Z = -19.0
#: The arms and their sphere are bigger than in the demo, from this height.
CORE_SCALE = 1.4
CORE_BASE = 4.0
CORE_HEIGHT = CORE_BASE + (10.1 - CORE_BASE) * CORE_SCALE
CORE_RADIUS = 3.0 * CORE_SCALE
#: Height of the lower deck of the demo, and the turn that puts its core in front.
ROOM = translation(0, 12.4, 0) @ turn(-13)
CORE = translation(0, 12.4, CORE_Z) @ turn(-13)
ARMS = (translation(0, CORE_BASE, CORE_Z) @ scaling(CORE_SCALE, CORE_SCALE, CORE_SCALE)
        @ translation(0, 12.4 - CORE_BASE, 0) @ turn(-13))
PIT_RADIUS = 16.7
WALL_RADIUS = 34.0
#: Half of the side of the square that the texture with the light of the floor covers.
FLOOR_HALF = 36.0
#: Where the surroundings are seen from, for the reflections.
PANORAMA_EYE = (0.0, 3.0, 6.0)
#: Where lamps out of sight light the walls, in degrees from the south, and how much. Next to the
#: core the machines are darker and have their back to it.
WASHED = ((20, 1.0), (42, 1.0), (64, 1.0), (86, 1.3), (108, 2.0), (130, 2.2), (150, 2.0))
WASH_LIGHT = np.array([0.55, 0.85, 1.0]) * 3.0
CORE_LIGHT = np.array([1.0, 0.40, 0.08]) * 30.0

ARM_PIECES = ("Reactor_emitter_", "reactor_smallemitter", "reactor_120_UpperEmitterCeilingHousing")
CORE_PIECES = ("REACTOR_CENTER", "core_120_innercore", "FLOOR_core_120",
               "FLOOR_reactor15_lowerDeckHall", "FLOOR_Reactor_LowerDeckHall", "Reactor_2_5_UpperHexagon",
               "Reactor_greeblemachine")
ROOM_PIECES = ("reactor_120_exteriorwall", "reactor_120_DECO", "reactor_20_largepillar", "doorreactor_imposter",
               "FLOOR_120_ReactorEntrancePlatform", "reactor_120_entranceplatform_decopipes", "prop_reactorcylinder",
               "reactor_120_Ceiling", "reactor_120_ObservationDeckPillar", "reactor_ReactorPillar")
#: Pieces with more detail than anybody will see from the floor.
LIGHTER = {"Reactor_emitter_lower": 0.45, "Reactor_emitter_upper": 0.4, "prop_reactorcylinder": 0.72,
           "reactor_120_entranceplatform_decopipes": 0.5, "Reactor_greeblemachine": 0.3}
#: The balcony to the north and the pillar to the south, in the way of the core and of the player.
LEFT_OUT = ("FLOOR_120_ReactorEntrancePlatform.002", "reactor_120_entranceplatform_decopipes.003",
            "prop_reactorcylinderextended.001", "prop_reactorcylinder.003", "reactor_ReactorPillar.001")

#: From the pit outwards: width, material, part of the texture (u0, v0, u1, v1) and length of each panel.
FLOOR_BANDS = (
    (0.30, "trim_misc_1", (0.0, 0.885, 1.0, 0.915), 6.0),
    (3.60, "MI_Trim_01", (0.0, 0.512, 1.0, 0.925), 8.6),
    (0.30, "trim_misc_1", (0.0, 0.885, 1.0, 0.915), 6.0),
    (1.10, "tile_scifi_floor_panel", (0.0, 0.0, 1.0, 0.5), 2.2),
    (0.30, "trim_misc_1", (0.0, 0.885, 1.0, 0.915), 6.0),
    (4.20, "tile_simple_floor", (0.0, 0.0, 1.0, 1.0), 4.2),
    (0.22, "trim_misc_1", (0.0, 0.885, 1.0, 0.905), 6.0),
    (0.12, "floor_light", None, 6.0),
    (0.22, "trim_misc_1", (0.0, 0.885, 1.0, 0.905), 6.0),
)

#: Low cover: the pieces of the props file, then x, y, z and the turn in degrees.
COVER = (
    (("prop_reactorcylinder.006",), -9.5, 0.0, 6.5, 62),
    (("prop_reactorcylinder.006",), 12.5, 0.0, 14.5, -35),
    (("prop_cargobox5a.019",), 8.6, 0.0, 3.4, 12), (("prop_cargobox5a.019",), 8.7, 0.83, 3.5, 5),
    (("prop_cargobox3.021",), 10.6, 0.0, 3.0, -8),
    (("prop_cargobox5a.019",), -5.6, 0.0, 12.8, -14), (("prop_cargobox4.019", "prop_cargobox3lid.020"), 4.8, 0.0, 9.4, 80),
    (("prop_cargobox4.019", "prop_cargobox3lid.020"), -13.6, 0.0, 16.6, 30),
    (("prop_cargobox2.009", "prop_cargobox2door1.010", "prop_cargobox2door2.013"), -13.2, 0.0, 18.8, 38),
    (("prop_container3.015",), 21.0, 0.0, 22.0, 48), (("prop_container2.010",), -21.5, 0.0, 21.0, -50),
    (("Reactor_greeblemachine.003",), 19.5, 0.0, -4.5, -70), (("Reactor_greeblemachine.003",), -19.5, 0.0, -4.5, 70),
    (("prop_barrel2.006",), 11.9, 0.0, 4.6, 0), (("prop_barrel3.013",), 12.5, 0.0, 3.6, 40),
    (("prop_gastriple.009",), -15.4, 0.0, 17.6, 200),
    (("prop_barrier.006",), 3.0, 0.0, 26.5, 95), (("prop_barrier.006",), -3.0, 0.0, 26.5, 85),
    (("prop_floodlight.006",), 17.5, 0.0, 24.6, 215), (("prop_floodlight.006",), -17.5, 0.0, 24.6, 145),
)


#: Where the glove fits, at the edge of the pit (src/levels/reactor.gd knows it too).
PEDESTAL = translation(0, 0.7, 0.9)
#: The two entrances, with their machines: how far from the center they start, half of their
#: width and the angle of their middle. They are taller than the camera, so they are solid.
ENTRANCES = ((19.0, 6.6), (24.0, 9.6))
ENTRANCE_ANGLE, ENTRANCE_END, ENTRANCE_HEIGHT = 64.5, 34.0, 6.0


def _floor():
    parts, radius = [], PIT_RADIUS + 0.6
    while radius < WALL_RADIUS - CORE_Z:
        for width, material, box, length in FLOOR_BANDS:
            count = max(int(round(2 * np.pi * (radius + width / 2) / length)), 3)
            steps = max(int(np.ceil(length / 1.2)), 1)
            angles = np.linspace(-np.pi, np.pi, count * steps + 1)
            inner = np.stack([np.sin(angles) * radius, 0 * angles, np.cos(angles) * radius], 1)
            outer = np.stack([np.sin(angles) * (radius + width), 0 * angles, np.cos(angles) * (radius + width)], 1)
            i = np.arange(count * steps)
            corners = np.stack([inner[i], outer[i], outer[i + 1], inner[i + 1]], 1)
            u0, v0, u1, v1 = box or (0, 0, 1, 1)
            a, b = (i % steps) / steps, (i % steps + 1) / steps
            u = u0 + (u1 - u0) * np.stack([a, a, b, b], 1)
            v = np.broadcast_to([v0, v1, v1, v0], u.shape)
            first = i[:, None] * 4
            part = Part(material + FLOOR, corners.reshape(-1, 3) + [0, 0, CORE_Z], np.tile([0.0, 1.0, 0.0], (4 * len(i), 1)),
                        np.stack([u, v], 2).reshape(-1, 2),
                        np.concatenate([first + [0, 1, 2], first + [0, 2, 3]]))
            centers = part.centers()
            parts.append(part.keep(np.hypot(centers[:, 0], centers[:, 2]) < WALL_RADIUS))
            radius += width
    return parts


def _backing(parts):
    """A plain drum around everything: nothing is seen through the joints of the walls."""
    points = np.concatenate([part.p for part in parts])
    radius = np.hypot(points[:, 0], points[:, 2]).max() / np.cos(np.radians(7.5)) + 0.5
    bottom, top = points[:, 1].min() - 0.5, points[:, 1].max() + 0.5
    material = "tile_painted_gun_metal" + BACKING
    corners = [turn(15.0 * i)[:3, :3] @ (0, 0, radius) for i in range(25)]
    return ([sheet(material, corner + (0, bottom, 0), after - corner, (0, top - bottom, 0), 5.0)
             for corner, after in zip(corners[1:], corners)]
            + [sheet(material, (-radius, bottom, radius), (2 * radius, 0, 0), (0, 0, -2 * radius), 5.0),
               sheet(material, (-radius, top, -radius), (2 * radius, 0, 0), (0, 0, 2 * radius), 5.0)])


def _pit_edge(core):
    """The border of the pit and, around it, the parapet that the demo had further away."""
    parts, center = [], turn(-73)
    raw = [p.transformed(translation(0, 12.4, 0) @ center) for p in core.parts("FLOOR_reactorcore_outerrim_A.001")]
    for part in raw:
        radius = np.hypot(part.p[:, 0], part.p[:, 2])[part.tris]
        height = part.p[:, 1][part.tris]
        border = part.keep(radius.max(1) < 17.45)
        rail = part.keep((radius.min(1) > 26.2) & (height.max(1) > 0.02))
        rail = mesh.bend(rail, -9.4, 27.0 / 17.6)
        for piece, step, turns in ((border, 60, range(6)), (rail, 60 * 27.0 / 17.6, range(-1, 2))):
            if len(piece.tris):
                parts += [piece.transformed(translation(0, 0, CORE_Z) @ turn(step * i)) for i in turns]
    return parts


def _pit_deck(core):
    """The stretches of the lower deck that the demo left open for its lifts."""
    angles = {}
    for name in core.nodes:
        if name.startswith("FLOOR_reactor15_lowerDeckHall"):
            center = np.mean([p.p.mean(0) for p in core.parts(name)], 0)
            angles[name] = np.degrees(np.arctan2(center[0], center[2]))
    first, start = next(iter(angles.items()))
    taken = {int(round((angle - start) / 15.0)) % 24 for angle in angles.values()}
    return [part.transformed(CORE @ turn(15.0 * slot)) for slot in range(24) if slot not in taken
            for part in core.parts(first)]


def _cover(props, names):
    """The big ones are smaller than they were: the camera sees over them."""
    parts = loose(props, names)
    scale = {"prop_container": 0.8, "prop_reactorcy": 0.86}.get(names[0][:14], 1.0)
    return placed(parts, scaling(scale))


def compose(core, props, kit_root):
    parts, lighter = [], {}
    for name in core.nodes:
        if name.startswith(LEFT_OUT):
            continue
        if name.startswith(ARM_PIECES):
            place = ARMS
        elif name.startswith(CORE_PIECES):
            place = CORE
        elif name.startswith(ROOM_PIECES):
            place = ROOM
        else:
            continue
        reduction = next((r for prefix, r in LIGHTER.items() if name.startswith(prefix)), 0.0)
        index, world = core.nodes[name]
        if index not in lighter:
            # Before placing it: many places share the piece.
            lighter[index] = [mesh.simplify(part, reduction) if reduction and len(part.tris) > 150 else part
                              for part in core.parts(name, in_place=False)]
        for part in (piece.transformed(world) for piece in lighter[index]):
            if name.startswith("reactor_120_ObservationDeckPillar"):
                # Without the beams that went to the core.
                radius = np.hypot(part.p[:, 0], part.p[:, 2])[part.tris]
                part = part.keep(radius.min(1) > 27.0)
            if len(part.tris) == 0:
                continue
            parts.append(part.transformed(place))
    parts += _backing(parts)
    parts += _floor() + _pit_edge(core) + _pit_deck(core)
    for names, x, y, z, degrees in COVER:
        parts += [part.transformed(translation(x, y, z) @ turn(degrees)) for part in _cover(props, names)]
    return (parts + placed(standing(kit(kit_root, "Prop_ItemHolder")), PEDESTAL)
            + block("tile_painted_gun_metal", (-0.32, 0, 0.58), (0.32, 0.7, 1.22), 2.0))


def solids(_core, props, _kit_root):
    """A box around each piece of cover: its place and its size."""
    boxes = []
    for names, x, y, z, degrees in COVER:
        boxes.append(box_around(_cover(props, names), translation(x, y, z) @ turn(degrees)))
    for side in (-1, 1):
        for start, half in ENTRANCES:
            place = turn(side * ENTRANCE_ANGLE) @ translation(0, ENTRANCE_HEIGHT / 2, (start + ENTRANCE_END) / 2)
            boxes.append((place, np.array([half * 2, ENTRANCE_HEIGHT, ENTRANCE_END - start])))
    boxes.append((translation(0, 0.57, 0.9), np.array([0.8, 1.14, 0.7])))
    return boxes


def emitters(parts, surfaces):
    """What lights the bake: the core, lamps out of sight and everything that glows."""
    result = Emitters()
    result.add(sphere(np.array([0, CORE_HEIGHT, CORE_Z]), CORE_RADIUS), CORE_LIGHT, 40)
    # Work lamps over the floor: neutral light, so that the fight can be read.
    result.add(panel((0, 24, 12), 10, 8), np.array([0.86, 0.95, 1.0]) * 7.5, 24)
    # Each side of the room has the blue of its column, against the orange of the core.
    for side in (-1, 1):
        result.add(panel((side * 24, 19, -9), 4, 4), np.array([0.12, 0.72, 1.0]) * 26.0, 24)
        result.add(panel((side * 22, 21, 12), 5, 6), np.array([0.40, 0.78, 1.0]) * 11.0, 16)
    # The far side, which only had the orange light of the core.
    result.add(panel((0, 21, 27), 13, 2.5), np.array([0.30, 0.72, 1.0]) * 14.0, 24)
    # The walls of both sides, which only had what fell from above, and the machines before them.
    for side in (-1, 1):
        for degrees, strength in WASHED:
            out = np.array([side * np.sin(np.radians(degrees)), 0.0, np.cos(np.radians(degrees))])
            result.add(wall_light(out * 21.0 + np.array([0, 9.0, 0]), out, 7.0, 9.0), WASH_LIGHT * strength, 12)
    add_glowing(result, parts, surfaces)
    return result


def can_walk(x, z):
    """src/levels/reactor.gd has the same limits."""
    return (np.hypot(x, z) < 27.3) & (np.hypot(x, z - CORE_Z) > 18.8)


def eyes():
    """Places from where the scenes of the story see the room."""
    rng = np.random.default_rng(3)
    result = []
    while len(result) < 50:
        x, z = rng.uniform(-30, 30, 2)
        if np.hypot(x, z) < 30 and np.hypot(x, z - CORE_Z) > 17.5:
            result.append((x, rng.choice([0.6, 1.8, 3.0, 3.6]), z))
    for x, z in ((-12, 0), (12, 0), (0, 10), (-18, 14), (18, 14), (0, 24), (-10, 20), (10, 20), (0, 0)):
        result += [(x, 9.0, z), (x, 16.0, z)]
    return np.array(result)


def edge_limit(points):
    """Shorter edges near the player, where the light is seen from up close."""
    near = (points[:, 1] < 5.0) & (np.hypot(points[:, 0], points[:, 2]) < 31.0)
    return np.where(near, 1.1, 2.4)


def seen_outside(eye, directions, distances):
    """What is not in the model of the room and the reflections show: the sphere of the core."""
    path = np.array([0, CORE_HEIGHT, CORE_Z]) - eye
    along = directions @ path
    miss = np.sqrt(np.maximum(path @ path - along ** 2, 0.0))
    return ((miss < CORE_RADIUS) & (along > 0) & (along < distances))[:, None] * CORE_LIGHT
