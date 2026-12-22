"""The reactor room: which pieces it has and where, and what lights it.

The play floor is at y = 0 and the room is a circle around the origin. The core stands
to the north (-Z), over a pit. Pieces of the Godot TPS demo keep the places that they had
around the room, but its core, which was in the middle, moves to CORE_Z."""
import numpy as np

from . import mesh
from .bake import Emitters
from .gltf import Part, scaling, translation, turn

FLOOR = "@floor"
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


def loose(props, names):
    """Pieces of the props file as if the first one stood at the origin, looking at +Z."""
    _, world = props.nodes[names[0]]
    frame = world.copy()
    frame[:3, :3] /= np.linalg.norm(frame[:3, :3], axis=0)
    back = np.linalg.inv(frame)
    parts = [part.transformed(back) for name in names for part in props.parts(name)]
    low = np.min([p.p.min(0) for p in parts], 0)
    high = np.max([p.p.max(0) for p in parts], 0)
    move = translation(-(low[0] + high[0]) / 2, -low[1], -(low[2] + high[2]) / 2)
    return [part.transformed(move) for part in parts]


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


def compose(core, props):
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
    parts += _floor() + _pit_edge(core) + _pit_deck(core)
    for names, x, y, z, degrees in COVER:
        parts += [part.transformed(translation(x, y, z) @ turn(degrees)) for part in loose(props, names)]
    return parts


def solids(_core, props):
    """A box around each piece of cover: its place and its size."""
    boxes = []
    for names, x, y, z, degrees in COVER:
        points = np.concatenate([part.p for part in loose(props, names)])
        low, high = points.min(0), points.max(0)
        boxes.append((translation(x, y, z) @ turn(degrees) @ translation(*(low + high) / 2), high - low))
    return boxes


def _sphere(center, radius, rings=10):
    lat = np.linspace(0, np.pi, rings + 1)
    lon = np.linspace(0, 2 * np.pi, rings * 2 + 1)
    p = np.stack([np.outer(np.sin(lat), np.cos(lon)), np.outer(np.cos(lat), np.ones_like(lon)),
                  np.outer(np.sin(lat), np.sin(lon))], 2) * radius + center
    a, b, c, d = p[:-1, :-1], p[1:, :-1], p[1:, 1:], p[:-1, 1:]
    quads = np.concatenate([np.stack([a, c, b], 2).reshape(-1, 3, 3), np.stack([a, d, c], 2).reshape(-1, 3, 3)])
    normal = np.cross(quads[:, 1] - quads[:, 0], quads[:, 2] - quads[:, 0])
    flip = (normal * (quads.mean(1) - center)).sum(1) < 0
    quads[flip] = quads[flip][:, ::-1]
    return quads


def _panel(center, half_x, half_z):
    """A lamp that looks down."""
    x, y, z = center
    a, b, c, d = ((x - half_x, y, z - half_z), (x + half_x, y, z - half_z), (x + half_x, y, z + half_z),
                  (x - half_x, y, z + half_z))
    return np.array([[a, b, c], [a, c, d]], float)


def emitters(parts, surfaces):
    """What lights the bake: the core, lamps out of sight and everything that glows."""
    result = Emitters()
    result.add(_sphere(np.array([0, CORE_HEIGHT, CORE_Z]), CORE_RADIUS), CORE_LIGHT, 40)
    # Work lamps over the floor: neutral light, so that the fight can be read.
    result.add(_panel((0, 24, 12), 10, 8), np.array([0.86, 0.95, 1.0]) * 7.5, 24)
    # Each side of the room has the blue of its column, against the orange of the core.
    for side in (-1, 1):
        result.add(_panel((side * 24, 19, -9), 4, 4), np.array([0.12, 0.72, 1.0]) * 26.0, 24)
        result.add(_panel((side * 22, 21, 12), 5, 6), np.array([0.40, 0.78, 1.0]) * 11.0, 16)
    # The far side, which only had the orange light of the core.
    result.add(_panel((0, 21, 27), 13, 2.5), np.array([0.30, 0.72, 1.0]) * 14.0, 24)
    corners, radiance = [], []
    for part in parts:
        surface = surfaces[part.material.replace(FLOOR, "")]
        if surface.emission:
            uv = part.uv[part.tris]
            light = np.mean([surface.sample("emission", uv.mean(1) + (uv[:, i] - uv.mean(1)) * 0.6)
                             for i in range(3)], 0) * surface.energy
        elif any(surface.glow):
            light = np.broadcast_to(np.array(surface.glow) ** 2.2 * surface.energy, (len(part.tris), 3))
        else:
            continue
        lit = light.sum(1) > 0.05
        corners.append(part.p[part.tris[lit]] + part.n[part.tris[lit]] * 0.03)
        radiance.append(light[lit] * surface.power)
    result.add(np.concatenate(corners), np.concatenate(radiance), 96)
    return result


def eyes():
    """Places from where the room can be seen: the camera of the game and the ones of the scenes."""
    rng = np.random.default_rng(3)
    result = []
    while len(result) < 110:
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



def core_seen_from(eye, directions, distances):
    """The sphere of the core, which is not in the model of the room."""
    path = np.array([0, CORE_HEIGHT, CORE_Z]) - eye
    along = directions @ path
    miss = np.sqrt(np.maximum(path @ path - along ** 2, 0.0))
    return ((miss < CORE_RADIUS) & (along > 0) & (along < distances))[:, None] * CORE_LIGHT
