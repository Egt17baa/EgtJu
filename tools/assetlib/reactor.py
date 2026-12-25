"""The reactor room: which pieces it has and where, and what lights it.

The play floor is at y = 0 and the room is a circle around the origin. The core stands
to the north (-Z), over a pit. Pieces of the Godot TPS demo keep the places that they had
around the room, but its core, which was in the middle, moves to CORE_Z."""
import numpy as np

from . import mesh
from .bake import Emitters, Tracer
from .gltf import Part, scaling, translation, turn
from .pieces import (BACKING, FLOOR, add_glowing, block, box_around, kit, loose, panel, placed, ribbon, sheet, sphere,
                     standing, wall_light)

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
WASH_LIGHT = np.array([0.28, 0.74, 1.0]) * 13.0
#: And lower, on the walls that face the core: with its light alone they would be plain orange.
CALMED = ((0, 1.0), (21, 1.0), (42, 1.0), (63, 0.4), (84, 0.3))
CALM_LIGHT = np.array([0.30, 0.76, 1.0]) * 14.0
CORE_LIGHT = np.array([1.0, 0.47, 0.10]) * 40.0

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

#: What changes here from the finish of the same materials in the other levels: cleaner paint, that shines more.
RESTYLED = {
    "tile_painted_gun_metal": dict(tint=(0.70, 0.84, 1.0), used=0.35, roughness=0.72, mirror=0.7),
    # What is on the walls mirrors less: they face the core, and its gold in patches looked like rust.
    "trim_misc_1": dict(tint=(0.74, 0.86, 1.0), used=0.4, faded=0.7, mirror=0.4),
    "trim_misc_2": dict(tint=(0.74, 0.86, 1.0), used=0.4, mirror=0.5),
    "tile_tech_panels": dict(tint=(0.70, 0.82, 1.0), used=0.25), "tile_default_metal": dict(tint=(0.74, 0.86, 1.0), used=0.3, mirror=0.4),
    # The great panels of the walls, painted blue: their own texture is a very dark gray.
    "tile_tech_panels_color": dict(tint=(0.62, 1.05, 1.45), used=0.15, faded=0.1, metallic=0.0, mirror=0.35),
    "reactor_emitter": dict(used=0.4),
    "reactor_cylinder": dict(used=0.4, faded=0.05), "tile_rivet_panels": dict(tint=(0.74, 0.86, 1.0), used=0.2, faded=0.7, mirror=0.4),
    "MI_Trim_02": dict(tint=(0.66, 0.86, 1.0), used=0.4),
}
#: Materials of this room alone: which one they come from, and what changes.
OWN = {
    "deck_plate": ("tile_simple_floor", dict(tint=(0.47, 0.50, 0.55), metallic=0.35, roughness=0.6, used=0.5)),
    "deck_dark": ("tile_simple_floor", dict(tint=(0.30, 0.33, 0.38), metallic=0.3, roughness=0.5, used=0.4)),
    "deck_trim": ("trim_misc_1", dict(tint=(0.42, 0.50, 0.62), used=0.5)),
}

#: From the pit outwards: width, material, part of the texture (u0, v0, u1, v1) and length of each panel.
FLOOR_BANDS = (
    (0.30, "deck_trim", (0.0, 0.885, 1.0, 0.915), 6.0),
    (3.60, "deck_dark", (0.0, 0.0, 1.0, 1.0), 3.6),
    (0.30, "deck_trim", (0.0, 0.885, 1.0, 0.915), 6.0),
    (1.10, "deck_plate", (0.0, 0.0, 1.0, 0.3), 4.2),
    (0.30, "deck_trim", (0.0, 0.885, 1.0, 0.915), 6.0),
    (4.20, "deck_plate", (0.0, 0.0, 1.0, 1.0), 4.2),
    (0.20, "deck_trim", (0.0, 0.885, 1.0, 0.905), 6.0),
    (0.16, "deck_dark", (0.0, 0.0, 1.0, 0.04), 3.6),
    (0.20, "deck_trim", (0.0, 0.885, 1.0, 0.905), 6.0),
)
BANDS_WIDTH = sum(band[0] for band in FLOOR_BANDS)

#: Of the channel of the lines of light, on the walls and on the floor.
WALL_CHANNEL, FLOOR_CHANNEL, COLLAR_CHANNEL = 0.30, 0.17, 0.24
#: Where the pillars of the walls are, in degrees from the south, on both sides,
#: and how far their lines are from their middle.
PILLARS = (0.0, 22.0, 42.0, 78.0, 97.5, 142.0, 162.0)
PILLAR_HALF = 3.1
#: Where the arms that hold the core point from it, and how far from its middle they wear a collar of light.
ARM_WAYS = ((0.74, -0.52, 0.43), (-0.74, -0.52, 0.43), (0.0, -0.52, -0.86), (0.0, 0.46, 0.89), (0.77, 0.46, -0.45),
            (-0.77, 0.46, -0.45))
COLLARS = (4.75, 6.8)
#: The ones on the floor that go to the core, in degrees around it, and from where to where.
SPOKES = (4.6, 19.0, 36.0, 53.0)
SPOKES_FROM, SPOKES_TO = 18.3, 48.0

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


def _neon(parts):
    """The lines of light: they frame the walls, and on the floor they go round the core and to it."""
    tracer = Tracer(np.concatenate([part.p[part.tris] for part in parts]))
    lines = []

    def wall(degrees, heights):
        angle, heights = np.broadcast_arrays(np.radians(degrees), np.asarray(heights, float))
        out = np.stack([np.sin(angle), 0 * angle, np.cos(angle)], 1)
        found = tracer.hit(out * 29.5 + np.outer(heights, [0, 1, 0]), out)
        far = np.where(found["primID"] >= 0, 29.5 + found["tfar"], 99.0)
        return out * (far - 0.04)[:, None] + np.outer(heights, [0, 1, 0]), -out, far

    # Up both edges of each pillar.
    heights = np.linspace(6.7, 15.7, 10)
    for middle in PILLARS:
        for side in {1, -1} if middle else {1}:
            for edge in (-1, 1):
                p, n, far = wall(side * middle + edge * PILLAR_HALF, heights)
                if np.ptp(far) < 0.8:
                    lines.append(ribbon(p, n, WALL_CHANNEL))
    # Along the top of the low wall, where nothing is in front of it.
    degrees = np.arange(-180.0, 180.0, 0.5)
    p, n, far = wall(degrees, np.full(len(degrees), 5.05))
    good = np.abs(far - np.median(far)) < 0.25
    for run in np.split(np.arange(len(degrees)), np.flatnonzero(np.diff(good.astype(int))) + 1):
        if good[run[0]] and len(run) > 6:
            lines.append(ribbon(p[run], n[run], WALL_CHANNEL * 0.8))

    # Around the arms, close to what they hold.
    turns = np.linspace(0.0, 2 * np.pi, 25)
    for way in ARM_WAYS:
        way = np.array(way) / np.linalg.norm(way)
        side = np.cross(way, (0.0, 1.0, 0.0))
        side /= np.linalg.norm(side)
        out = np.outer(np.cos(turns), side) + np.outer(np.sin(turns), np.cross(way, side))
        for far in COLLARS:
            middle = np.array([0.0, CORE_HEIGHT, CORE_Z]) + way * far
            found = tracer.hit(middle + out * 3.0, -out)
            radius = np.percentile(3.0 - found["tfar"][found["primID"] >= 0], 80) + 0.04
            lines.append(ribbon(middle + out * radius, out, COLLAR_CHANNEL))

    up, center = np.array([0.0, 1.0, 0.0]), np.array([0.0, 0.008, CORE_Z])
    inside = lambda points: np.hypot(points[:, 0], points[:, 2]) < 32.0
    for degrees in SPOKES:
        for side in (-1, 1):
            way = np.array([np.sin(np.radians(side * degrees)), 0.0, np.cos(np.radians(degrees))])
            points = center + np.outer(np.arange(SPOKES_FROM, SPOKES_TO, 1.0), way)
            points = points[inside(points)]
            lines.append(ribbon(points, np.tile(up, (len(points), 1)), FLOOR_CHANNEL))
    for ring in range(3):
        radius = PIT_RADIUS + 0.6 + BANDS_WIDTH * (ring + 1) - 0.28
        angles = np.radians(np.arange(-180.0, 180.5, 1.5))
        points = center + np.stack([np.sin(angles), 0 * angles, np.cos(angles)], 1) * radius
        keep = inside(points)
        for run in np.split(np.arange(len(points)), np.flatnonzero(np.diff(keep.astype(int))) + 1):
            if keep[run[0]] and len(run) > 2:
                lines.append(ribbon(points[run], np.tile(up, (len(run), 1)), FLOOR_CHANNEL * 1.25))
    return lines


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
            + block("tile_painted_gun_metal", (-0.32, 0, 0.58), (0.32, 0.7, 1.22), 2.0) + _neon(parts))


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
    result.add(sphere(np.array([0, CORE_HEIGHT, CORE_Z]), CORE_RADIUS), CORE_LIGHT, 48)
    # One work lamp over the fight, smaller and stronger: it leaves the walls out, and its pool of light has an end.
    result.add(panel((0, 23, 11), 6, 5), np.array([0.80, 0.93, 1.0]) * 24.0, 32)
    # Each side of the room has the blue of its column, against the gold of the core.
    for side in (-1, 1):
        result.add(panel((side * 24, 19, -9), 3, 3), np.array([0.16, 0.64, 1.0]) * 34.0, 24)
        result.add(panel((side * 24, 20, 13), 3, 5), np.array([0.24, 0.52, 1.0]) * 24.0, 20)
    # The far side, which only had the light of the core.
    result.add(panel((0, 21, 28), 12, 2.0), np.array([0.12, 0.46, 1.0]) * 26.0, 24)
    # The walls, from above and between their pillars: light at their top, and calm behind the fight.
    for side in (-1, 1):
        for degrees, strength in WASHED:
            out = np.array([side * np.sin(np.radians(degrees)), 0.0, np.cos(np.radians(degrees))])
            result.add(wall_light(out * 25.0 + np.array([0, 13.0, 0]), out, 3.5, 4.0), WASH_LIGHT * strength, 12)
        for degrees, strength in CALMED if side > 0 else CALMED[1:]:
            out = np.array([side * np.sin(np.radians(degrees)), 0.0, np.cos(np.radians(degrees))])
            result.add(wall_light(out * 24.0 + np.array([0, 7.0, 0]), out, 5.0, 3.0), CALM_LIGHT * strength, 12)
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
