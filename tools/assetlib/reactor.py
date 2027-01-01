"""The reactor room: which pieces it has and where, and what lights it.

The play floor is at y = 0 and the room is a circle around the origin. The core stands to the north (-Z), over a pit, between two
great magnets. Around, eighteen bays of twenty degrees with the ribs that hold the dome. All of it is modelled by
tools/blender (things/works.py, heart.py, stock.py and deck.py): see kits.py."""
import numpy as np

from .bake import Emitters
from .gltf import Part, scaling, translation, turn
from .kits import piece
from .pieces import (BACKING, FLOOR, THING, add_glowing, panel, ribbon, sheet, sphere, wall_light)
from .play import piece_sizes, pieces_of

CORE_Z = -19.0
CORE_HEIGHT = 12.54
CORE_RADIUS = 4.2
CORE = translation(0, CORE_HEIGHT, CORE_Z)
PIT_RADIUS = 17.3
PIT_FLOOR = -3.5
#: From the middle of the room to the walls, and to the joints between two of them, where the ribs are.
WALL_RADIUS = 31.0
RIB_RADIUS = WALL_RADIUS / np.cos(np.radians(10.0)) + 0.12
#: Half of the side of the square that the texture with the light of the floor covers.
FLOOR_HALF = 36.0
#: Where the surroundings are seen from, for the reflections.
PANORAMA_EYE = (0.0, 3.0, 6.0)
#: What each bay is, in degrees from the south, on both sides. The stations take the place of those at 60 and 80.
BAYS = {0: "radiator", 20: "control", 40: "tank", 60: "radiator", 80: "radiator", 100: "tank", 120: "radiator", 140: "control",
        160: "tank", 180: "radiator"}
#: The clamps that close on the core: in degrees from the south around it, and over its middle. src/levels/reactor_works.gd, that
#: moves their claws, has the same ones and in the same order.
CLAMPS = ((90.0, -38.0), (-90.0, -38.0), (105.0, 38.0), (-105.0, 38.0))
#: From the core to the joint of a boom with its turret, and to where it goes through the dome.
TURRET_FAR, DOME_FAR = 15.6, 13.7
#: How much thicker than they were modelled: what cannot be longer.
CLAW_THICK, BOOM_THICK = scaling(1.12, 1.0, 1.12), scaling(1.3, 1.0, 1.3)
#: The pumps of the pit, in two groups that take turns: in degrees from the south around the core, and how far from it.
PUMPS = {"pumps_a": (-62.0, -14.0, 38.0), "pumps_b": (-38.0, 14.0, 62.0)}
PUMP_FAR = 13.5
#: Where lamps out of sight light the walls, in degrees from the south, and how much. Next to the
#: core the machines are darker and have their back to it.
WASHED = ((20, 1.0), (40, 1.0), (60, 1.0), (80, 1.3), (100, 1.7), (120, 2.0), (140, 2.0), (160, 1.8))
WASH_LIGHT = np.array([0.26, 0.70, 1.0]) * 4.8
#: And lower, on the walls that face the core: with its light alone they would be plain orange.
CALMED = ((0, 1.0), (20, 1.0), (40, 1.0), (60, 0.5), (80, 0.4))
CALM_LIGHT = np.array([0.26, 0.72, 1.0]) * 4.8
CORE_PART, LAMPS_PART = 0.44, 0.17
CORE_LIGHT = np.array([1.0, 0.47, 0.10]) * 40.0

#: Of the channel of the lines of light of the floor.
FLOOR_CHANNEL = 0.17
#: The ones that go to the core, in degrees around it, and from where to where.
SPOKES = (4.6, 19.0, 36.0, 53.0)
SPOKES_FROM, SPOKES_TO = 18.3, 48.0
#: A plate of the floor: how far it goes along and away from the core.
PLATE = 5.18

#: Low cover: the piece, then x, y, z, the turn in degrees and the size of the box that stops who walks into it.
COVER = (
    ("vessel", -9.5, 0.0, 6.5, 62, (1.826, 1.802, 4.179)), ("vessel", 12.5, 0.0, 14.5, -35, (1.826, 1.802, 4.179)),
    ("crate", 8.6, 0.0, 3.4, 12, (1.665, 1.068, 2.912)), ("crate", 8.7, 0.826, 3.5, 5, (1.665, 1.068, 2.912)),
    ("box", 10.6, 0.0, 3.0, -8, (1.202, 0.917, 2.487)), ("crate", -5.6, 0.0, 12.8, -14, (1.665, 1.068, 2.912)),
    ("case", 4.8, 0.0, 9.4, 80, (1.084, 0.717, 2.029)), ("case", -13.6, 0.0, 16.6, 30, (1.084, 0.717, 2.029)),
    ("box", -13.2, 0.0, 18.8, 38, (1.219, 0.904, 2.509)),
    ("container", 21.0, 0.0, 22.0, 48, (2.502, 2.486, 4.801)), ("container", -21.5, 0.0, 21.0, -50, (2.502, 2.486, 5.002)),
    ("engine", 19.5, 0.0, -4.5, -70, (2.373, 1.86, 1.254)), ("engine", -19.5, 0.0, -4.5, 70, (2.373, 1.86, 1.254)),
    ("drum", 11.9, 0.0, 4.6, 0, (0.56, 0.90, 0.56)), ("drum", 12.5, 0.0, 3.6, 40, (0.56, 0.90, 0.56)),
    ("bottles", -15.4, 0.0, 17.6, 200, (0.516, 1.415, 0.551)),
    ("barrier", 3.0, 0.0, 26.5, 95, (2.885, 1.524, 0.478)), ("barrier", -3.0, 0.0, 26.5, 85, (2.885, 1.524, 0.478)),
    ("lamp", 17.5, 0.0, 24.6, 215, (1.469, 3.595, 1.274)), ("lamp", -17.5, 0.0, 24.6, 145, (1.469, 3.595, 1.274)),
)

#: Where the glove fits, at the edge of the pit (src/levels/reactor.gd knows it too).
PEDESTAL = translation(0, 0, 0.9)
#: The two stations at the sides, with their machines: how far from the center they start, half of their
#: width and the angle of their middle. They are taller than the camera, so they are solid.
ENTRANCES = ((19.0, 6.6), (24.0, 9.6))
ENTRANCE_ANGLE, ENTRANCE_END, ENTRANCE_HEIGHT = 64.5, 34.0, 6.0

#: What the game moves throws no shadow that is baked.
FROM_THE_START = ()
#: Small normals and second coordinates: see gltf.Writer.
PACKED = True
#: It has tanks with coils and flanges that are seen from near: see bake.even_out().
EVEN_LIGHT = True


def _floor():
    """Rings of plates around the core."""
    parts, radius = [], PIT_RADIUS
    while radius < WALL_RADIUS - CORE_Z + 1.0:
        count = int(round(2 * np.pi * (radius + PLATE / 2) / PLATE))
        steps = 4
        angles = np.linspace(-np.pi, np.pi, count * steps + 1)
        rings = [np.stack([np.sin(angles) * r, 0 * angles, np.cos(angles) * r], 1) for r in np.linspace(radius, radius + PLATE, 5)]
        for k, (inner, outer) in enumerate(zip(rings, rings[1:])):
            i = np.arange(count * steps)
            corners = np.stack([inner[i], outer[i], outer[i + 1], inner[i + 1]], 1)
            a = (i % steps) / steps
            u = np.stack([a, a, a + 1.0 / steps, a + 1.0 / steps], 1)
            v = np.broadcast_to(np.array([k, k + 1, k + 1, k]) / 4.0, u.shape)
            first = i[:, None] * 4
            part = Part("deck" + FLOOR, corners.reshape(-1, 3) + [0, 0, CORE_Z], np.tile([0.0, 1.0, 0.0], (4 * len(i), 1)),
                        np.stack([u, v], 2).reshape(-1, 2), np.concatenate([first + [0, 1, 2], first + [0, 2, 3]]))
            centers = part.centers()
            parts.append(part.keep(np.hypot(centers[:, 0], centers[:, 2]) < WALL_RADIUS + 0.8))
        radius += PLATE
    return parts


def _neon():
    """The lines of light of the floor: they go round the core and to it."""
    lines = []
    up, center = np.array([0.0, 1.0, 0.0]), np.array([0.0, 0.008, CORE_Z])
    inside = lambda points: np.hypot(points[:, 0], points[:, 2]) < WALL_RADIUS - 1.0
    for degrees in SPOKES:
        for side in (-1, 1):
            way = np.array([np.sin(np.radians(side * degrees)), 0.0, np.cos(np.radians(degrees))])
            points = center + np.outer(np.arange(SPOKES_FROM, SPOKES_TO, 1.0), way)
            points = points[inside(points)]
            lines.append(ribbon(points, np.tile(up, (len(points), 1)), FLOOR_CHANNEL))
    for ring in range(3):
        radius = PIT_RADIUS + PLATE * 2 * (ring + 1) - 0.34
        angles = np.radians(np.arange(-180.0, 180.5, 1.5))
        points = center + np.stack([np.sin(angles), 0 * angles, np.cos(angles)], 1) * radius
        keep = inside(points)
        for run in np.split(np.arange(len(points)), np.flatnonzero(np.diff(keep.astype(int))) + 1):
            if keep[run[0]] and len(run) > 2:
                lines.append(ribbon(points[run], np.tile(up, (len(run), 1)), FLOOR_CHANNEL * 1.25))
    return lines


def _backing():
    """A plain drum around everything: nothing is seen through the joints of the walls."""
    radius, low, high = 36.0, PIT_FLOOR - 0.8, 26.0
    corners = [turn(15.0 * i)[:3, :3] @ (0, 0, radius) for i in range(25)]
    return ([sheet("wall_back" + BACKING, corner + (0, low, 0), after - corner, (0, high - low, 0), 5.0) for corner, after in zip(corners[1:], corners)]
            + [sheet("wall_back" + BACKING, (-radius, low, radius), (2 * radius, 0, 0), (0, 0, -2 * radius), 5.0),
               sheet("wall_back" + BACKING, (-radius, high, -radius), (2 * radius, 0, 0), (0, 0, 2 * radius), 5.0)])


def both(degrees):
    """On both sides of the room, or once if it is in its middle."""
    return (degrees,) if degrees in (0, 180) else (degrees, -degrees)


def _walls():
    parts = []
    for way, title in BAYS.items():
        for degrees in both(way):
            place = turn(degrees) @ translation(0, 0, WALL_RADIUS) @ turn(180)
            parts += piece("works", title, place) + piece("works", "foot", place) + piece("works", "gallery", place)
            if way >= 120:
                # There is no floor in front of these, and they go down to that of the pit.
                parts += piece("works", "foot", place @ translation(0, PIT_FLOOR, 0) @ scaling(1, -PIT_FLOOR / 2.55, 1))
            parts += piece("works", "dome", turn(degrees))
    for k in range(18):
        degrees = 10.0 + 20.0 * k
        low = PIT_FLOOR if 120 <= min(degrees, 360 - degrees) else 0.0
        parts += piece("works", "rib", turn(degrees) @ translation(0, low, RIB_RADIUS) @ turn(180) @ scaling(1, (15.2 - low) / 15.2, 1))
        parts += piece("works", "keel", turn(degrees))
    return parts


def _pitch(degrees):
    """Rotation around x: from y towards z."""
    a = np.radians(degrees)
    m = np.eye(4)
    m[1, 1] = m[2, 2] = np.cos(a)
    m[2, 1], m[1, 2] = np.sin(a), -np.sin(a)
    return m


def _machine():
    """What holds the core, and what is in its pit."""
    parts = piece("heart", "magnet", CORE) + piece("heart", "magnet", CORE @ scaling(1, -1, 1)) + piece("heart", "base", CORE)
    for k, (degrees, over) in enumerate(CLAMPS):
        # Its pieces go down from the core: with no finger at the magnet.
        place = CORE @ turn(degrees) @ _pitch(-90.0 - over) @ turn(0.0 if over < 0.0 else 180.0)
        parts += piece("heart", "claw", place @ CLAW_THICK, THING + "claw_%d" % k) + piece("heart", "boom", place @ BOOM_THICK)
        joint = np.radians(over)
        title, far = ("turret", TURRET_FAR) if over < 0.0 else ("hanger", DOME_FAR)
        parts += piece("heart", title, CORE @ turn(degrees) @ translation(0, np.sin(joint) * far, np.cos(joint) * far) @ scaling(1.3, 1.25, 1.3))
    middle = translation(0, 0, CORE_Z)
    for k in range(12):
        parts += piece("heart", "pit", middle @ turn(30.0 * k))
    for k in range(36):
        place = middle @ turn(10.0 * k)
        if np.hypot(*(place @ (0, 0, PIT_RADIUS, 1))[[0, 2]]) < WALL_RADIUS:
            parts += piece("heart", "brink", place)
    parts += piece("heart", "ring", CORE, THING + "ring")
    for name, ways in PUMPS.items():
        for degrees in ways:
            place = middle @ turn(degrees) @ translation(0, 0, PUMP_FAR)
            parts += piece("heart", "cylinder", place) + piece("heart", "piston", place, THING + name)
    # The game takes it along the rail.
    place = middle @ translation(0, 0.9, 17.56) @ turn(180)
    return parts + piece("heart", "tender", place, THING + "tender") + piece("heart", "tender_head", place @ translation(0, 1.18, 0), THING + "tender_head")


def compose():
    parts = _walls() + _machine() + _floor() + _neon() + _backing()
    for side in (-1, 1):
        parts += piece("heart", "station", turn(side * ENTRANCE_ANGLE) @ translation(0, 0, ENTRANCE_END) @ turn(180))
    for title, x, y, z, degrees, _ in COVER:
        parts += piece("stock", title, translation(x, y, z) @ turn(degrees))
    return parts + piece("heart", "pedestal", PEDESTAL)


def solids():
    """A box around each piece of cover: its place and its size."""
    boxes = [(translation(x, y + size[1] / 2, z) @ turn(degrees), np.array(size)) for _, x, y, z, degrees, size in COVER]
    for side in (-1, 1):
        for start, half in ENTRANCES:
            place = turn(side * ENTRANCE_ANGLE) @ translation(0, ENTRANCE_HEIGHT / 2, (start + ENTRANCE_END) / 2)
            boxes.append((place, np.array([half * 2, ENTRANCE_HEIGHT, ENTRANCE_END - start])))
    boxes.append((translation(0, 0.57, 0.9), np.array([0.8, 1.14, 0.7])))
    return boxes


def emitters(parts, surfaces):
    """What lights the bake: the core, lamps out of sight and everything that glows."""
    result = Emitters()
    result.add(sphere(np.array([0, CORE_HEIGHT, CORE_Z]), CORE_RADIUS), CORE_LIGHT, 48)
    # One work lamp over the fight, smaller and stronger: it leaves the walls out, and its pool of light has an end.
    result.add(panel((0, 18.5, 11), 6, 5), np.array([0.80, 0.93, 1.0]) * 7.5, 32)
    # Each side of the room has the blue of its column, against the gold of the core.
    for side in (-1, 1):
        result.add(panel((side * 21, 16, -8), 3, 3), np.array([0.25, 0.68, 1.0]) * 12.0, 24)
        result.add(panel((side * 21, 16, 12), 3, 5), np.array([0.34, 0.60, 1.0]) * 8.0, 20)
    # The far side, which only had the light of the core.
    result.add(panel((0, 16.5, 25), 12, 2.0), np.array([0.25, 0.58, 1.0]) * 9.0, 24)
    # The walls, from above and between their pillars: light at their top, and calm behind the fight.
    for side in (-1, 1):
        for degrees, strength in WASHED:
            out = np.array([side * np.sin(np.radians(degrees)), 0.0, np.cos(np.radians(degrees))])
            result.add(wall_light(out * 23.0 + np.array([0, 13.0, 0]), out, 3.5, 4.0), WASH_LIGHT * strength, 12)
        for degrees, strength in CALMED if side > 0 else CALMED[1:]:
            out = np.array([side * np.sin(np.radians(degrees)), 0.0, np.cos(np.radians(degrees))])
            result.add(wall_light(out * 22.0 + np.array([0, 7.0, 0]), out, 5.0, 3.0), CALM_LIGHT * strength, 12)
    add_glowing(result, parts, surfaces)
    # White walls give back much of what they get: all the lamps are this much weaker, and the core not so much, for its gold.
    core, *others = result.groups
    dimmed = lambda group, part: (*group[:2], group[2] * part, *group[3:])
    result.groups = [dimmed(core, CORE_PART)] + [dimmed(group, LAMPS_PART) for group in others]
    return result


def can_walk(x, z):
    """src/levels/reactor.gd has the same limits."""
    return (np.hypot(x, z) < 27.3) & (np.hypot(x, z - CORE_Z) > 18.8)


def eyes():
    """Places from where the scenes of the story see the room."""
    rng = np.random.default_rng(3)
    result = []
    while len(result) < 50:
        x, z = rng.uniform(-28, 28, 2)
        if np.hypot(x, z) < 28 and np.hypot(x, z - CORE_Z) > 18.2:
            result.append((x, rng.choice([0.6, 1.8, 3.0, 3.6]), z))
    for x, z in ((-12, 0), (12, 0), (0, 10), (-18, 14), (18, 14), (0, 24), (-10, 20), (10, 20), (0, 0)):
        result += [(x, 9.0, z), (x, 14.0, z)]
    return np.array(result)


def left_out(part):
    """The coils and the flanges of the machines, that have their tanks behind, and the hoops of the tanks. The corners and the latches of
    the stock stay: under them it is black."""
    small, middle, large = piece_sizes(part, pieces_of(part)).T
    is_ring = (large > 0.5) & (large - middle < 0.1)
    return {"heart": is_ring & (small < 0.35) & (large < 3.5), "works": is_ring & (small < 0.25) & (large < 4.25),
            "stock": is_ring & (small < 0.25)}.get(part.material, np.zeros(len(part.tris), bool))


def edge_limit(points):
    """Shorter edges near the player, where the light is seen from up close."""
    near = (points[:, 1] < 5.0) & (np.hypot(points[:, 0], points[:, 2]) < 29.0)
    return np.where(near, 1.3, 2.6)


def seen_outside(eye, directions, distances):
    """What is not in the model of the room and the reflections show: the sphere of the core."""
    path = np.array([0, CORE_HEIGHT, CORE_Z]) - eye
    along = directions @ path
    miss = np.sqrt(np.maximum(path @ path - along ** 2, 0.0))
    return ((miss < CORE_RADIUS) & (along > 0) & (along < distances))[:, None] * CORE_LIGHT
