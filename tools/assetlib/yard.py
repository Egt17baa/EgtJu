"""The gravity yard: a garden court under a dome of glass, with eight sides, where things rise and fall.

The floor is at y = 0, the middle of the yard at the origin and the black hole behind the great window at the north (-Z).
Two galleries, to the east and the west, and four islands that float are stood on: whatever lifts takes one up there. In the
middle, up in the air, the Heart: three rings that src/levels/yard.gd turns. Its shapes are made by tools/blender/yard.py."""
import os
import subprocess
import tempfile
from pathlib import Path

import numpy as np

from . import pieces
from .bake import Emitters
from .gltf import Part, translation, turn
from .hangar import Ground, _cut, _flat
from .outlines import faces, laid
from .pieces import DISC_LIGHT, FLOOR, NEON, THING, add_glowing, panel, placed, sky_light, wall_light, window_light
from .plants import Leaves, tree
from .rooms import line, swept

FLOOR_HALF = 25.0
PANORAMA_EYE = (0.0, 3.0, 4.0)
#: Where the black hole is seen from here. src/levels/yard.gd paints it there.
HOLE = np.array([0.0, 0.27, -0.96]) / np.linalg.norm([0.0, 0.27, -0.96])
#: From the middle to each of its eight walls, and to where one can walk. How high the walls are, and the ring of the roof.
WALL, REACH, HIGH, TOP, RING = 22.4, 21.0, 9.6, 16.8, 5.2
CORNER = WALL / np.cos(np.pi / 8)
#: The walls, from the north and to the west: glass, a plain one, the ones behind the galleries and the one with the gate.
SIDES = ("glass", "glass", "wall_high", "wall_plain", "wall_gate", "wall_plain", "wall_high", "glass")
#: The galleries: x of their edge, half of their length, how high they are, and how far back what holds them is.
EDGE, HALF, GALLERY, THICK, BACK = 15.6, 8.2, 4.2, 0.45, 1.2
#: The islands: x, z, the height of their top, half of their side and their shape.
ISLANDS = ((7.4, 9.2, 5.2, 2.9, "island_low"), (-7.4, 9.2, 5.2, 2.9, "island_low"),
           (8.8, -11.6, 6.2, 2.7, "island_high"), (-8.8, -11.6, 6.2, 2.7, "island_high"))
BASINS = ((13.6, -13.6), (-13.6, -13.6))
HEART_Y = 9.0
#: The height of the walk of the robots, over the walls.
WALK = 6.6

IVORY, WHITE, PETROL, INK, GOLD, STEEL = "yard_ivory", "yard_white", "yard_petrol", "yard_ink", "yard_gold", "yard_steel"
VIOLET, AZURE, WARM, HOME = "yard_violet", "yard_azure", "yard_warm", "yard_home"
PAVING, TILE, LANE, MARK = "slabs_pale", "deck_plate", "deck_lane", "yard_mark"
FROM_THE_START = {"ring_a", "ring_b", "ring_c", "core"}

RESTYLED = {
    "deck_plate": dict(tint=(0.72, 0.79, 0.84), metallic=0.35, mirror=0.6), "deck_lane": dict(tint=(0.36, 0.46, 0.60)),
    "turf": dict(tint=(0.92, 1.08, 0.78)), "slabs_pale": dict(tint=(0.92, 0.91, 0.88)), "planks": dict(tint=(1.12, 0.92, 0.72)),
    "water": dict(color=(0.05, 0.42, 0.50)),
}
OWN = {
    IVORY: ("shell_white", dict(tint=(0.92, 0.89, 0.82), used=0.12)),
    WHITE: ("hull_white", dict(tint=(0.95, 0.96, 0.98), metallic=0.2, used=0.2, far_blur=0.0)),
    PETROL: ("coat", dict(tint=(0.07, 0.34, 0.42), used=0.3)),
    INK: ("paint_white", dict(color=(0.06, 0.08, 0.12), roughness=0.5)),
    GOLD: ("paint_white", dict(color=(0.90, 0.62, 0.24), roughness=0.3, metallic=0.75)),
    STEEL: ("paint_white", dict(color=(0.55, 0.60, 0.68), roughness=0.3, metallic=0.9)),
    MARK: ("paint_white", dict(color=(0.93, 0.72, 0.30), roughness=0.45)),
    VIOLET: ("slope_lamp", dict(color=(0.5, 0.4, 0.8), glow=(0.66, 0.46, 1.0), energy=2.6, power=3.0)),
    AZURE: ("slope_lamp", dict(glow=(0.14, 0.72, 1.0), energy=2.0, power=1.6)),
    WARM: ("work_lamp", dict(glow=(1.0, 0.78, 0.48), energy=2.2, power=7.0)),
    HOME: ("slope_lamp", dict(color=(0.7, 0.6, 0.45), glow=(1.0, 0.80, 0.52), energy=1.1, power=1.2)),
}
#: Side of what a square of each texture covers.
METRES = {"planks": 2.4, "turf": 3.0, "slabs_pale": 6.0, "deck_plate": 6.0, "deck_lane": 6.0, IVORY: 9.8, WHITE: 7.0, PETROL: 2.0}

_shapes = None


def shapes():
    """What tools/blender/yard.py makes: YARD_SHAPES is where it is, or else it is made with BLENDER_PYTHON."""
    global _shapes
    if _shapes is None:
        path = Path(os.environ.get("YARD_SHAPES", Path(tempfile.gettempdir()) / "yard_shapes.npz"))
        script = Path(__file__).resolve().parent.parent / "blender/yard.py"
        if not path.exists() or path.stat().st_mtime < script.stat().st_mtime:
            subprocess.run([os.environ.get("BLENDER_PYTHON", "python3"), str(script), str(path)], check=True)
        data = np.load(path)
        _shapes = {}
        for key in data.files:
            if key.endswith("/p"):
                name, material, _ = key.split("/")
                _shapes.setdefault(name, []).append((material, data[key].astype(float), data[key[:-1] + "n"].astype(float)))
    return _shapes


def shape(name, matrix, thing=""):
    """One of them, there, with its textures laid as they fall where it ends up."""
    parts = []
    for material, p, n in shapes()[name]:
        part = Part(material, p, n, np.zeros((len(p), 2)), np.arange(len(p)).reshape(-1, 3)).transformed(matrix)
        a, b, c = (part.p[part.tris[:, i]] for i in range(3))
        cross = np.cross(b - a, c - a)
        axis = np.repeat(np.abs(cross).argmax(1), 3)
        order, metres = part.tris.ravel(), METRES.get(material, 1.0)
        uv = np.zeros((len(p), 2))
        for k, (along, across) in enumerate(((2, 1), (0, 2), (0, 1))):
            of = order[axis == k]
            uv[of] = np.stack([part.p[of, along], -part.p[of, across]], 1) / metres
        part.uv = uv
        if thing:
            part.material += THING + thing
        parts.append(part)
    return parts


def side(k):
    """Of what looks to +Z and stands on z = 0, to the wall k."""
    return turn(45.0 * k) @ translation(0, 0, -WALL)


def rib(u):
    """How far from the middle and how high a rib is: u from 0, over the wall, to 1, at the ring of the roof."""
    a = np.asarray(u) * np.pi / 2
    return RING + 0.2 + (CORNER - RING - 0.2) * np.cos(a), HIGH + (TOP - HIGH) * np.sin(a)


def _ribs():
    parts = []
    for k in range(8):
        a = np.radians(45.0 * k + 22.5)
        out = np.array([np.sin(a), 0, np.cos(a)])
        r, y = rib(np.linspace(0, 1, 18))
        path = np.concatenate([[out * CORNER + [0, h, 0] for h in (0.0, 3.2, 6.4)], out * r[:, None] + np.outer(y, [0, 1, 0])])
        step = np.gradient(path, axis=0)
        step /= np.linalg.norm(step, axis=1, keepdims=True)
        across = np.array([out[2], 0, -out[0]])
        inward = np.cross(step, across)
        inward *= np.sign((inward * -out).sum(1) + inward[:, 1] * -0.2)[:, None]
        profile = [(-0.5, -0.62), (0.30, -0.62), (0.44, -0.48), (0.44, -0.20), (0.36, -0.16), (0.36, 0.16), (0.44, 0.20), (0.44, 0.48), (0.30, 0.62), (-0.5, 0.62)]
        parts += swept([IVORY, IVORY, IVORY, INK, INK, INK, IVORY, IVORY, IVORY], path, inward, profile, METRES[IVORY])
        parts.append(line(path[1:] + inward[1:] * 0.385, inward[1:], 0.14))
        # A foot.
        foot = turn(np.degrees(a) + 180) @ translation(0, 0, -CORNER)
        parts += placed(_box(PETROL, (-0.78, 0, -0.4), (0.78, 0.9, 0.62), 0.08), foot) + placed(_box(GOLD, (-0.72, 0.9, -0.4), (0.72, 1.0, 0.56), 0.03), foot)
    return parts


def _box(material, low, high, bevel):
    from .outlines import slab
    return slab(material, low, high, METRES.get(material, 1.0), bevel)


def _roof():
    """Between the ribs: over the walls, plates with a line of lamps each; over them and over the glass, only thin bars."""
    parts = []
    for k in range(8):
        a, b = np.radians(45.0 * k + 180 - 22.5), np.radians(45.0 * k + 180 + 22.5)
        ends = [np.array([np.sin(t), 0, np.cos(t)]) for t in (a, b)]
        at = lambda u, t, inward=0.0: (ends[0] * (1 - t) + ends[1] * t) * (rib(u)[0] - inward) + np.array([0, rib(u)[1] - inward * 0.5, 0])
        if SIDES[k] != "glass":
            levels = (0.0, 0.14, 0.28, 0.42)
            for low, high in zip(levels, levels[1:]):
                quad = np.array([at(low + 0.008, 0.0), at(low + 0.008, 1.0), at(high - 0.008, 1.0), at(high - 0.008, 0.0)])
                parts.append(_facing_in(IVORY if low != 0.14 else WHITE, quad))
                quad = np.array([at(high - 0.008, 0.0, -0.12), at(high - 0.008, 1.0, -0.12), at(high + 0.012, 1.0, -0.12), at(high + 0.012, 0.0, -0.12)])
                parts.append(_facing_in(INK, quad))
            for t in (0.22, 0.5, 0.78):
                quad = np.array([at(0.16, t - 0.09, 0.06), at(0.16, t + 0.09, 0.06), at(0.185, t + 0.09, 0.06), at(0.185, t - 0.09, 0.06)])
                parts.append(_facing_in(WARM, quad))
        for u in ((0.33, 0.62) if SIDES[k] == "glass" else (0.62,)):
            parts += pieces.beam(WHITE, at(u, 0.0), at(u, 1.0), 0.22, 0.30, 7.0)
    return parts + shape("oculus", translation(0, TOP, 0))


def _facing_in(material, quad):
    part = faces(material, [quad], METRES.get(material, 1.0))
    if (part.n[0] * (np.array([0, 4.0, 0]) - quad.mean(0))).sum() < 0:
        part = faces(material, [quad[::-1]], METRES.get(material, 1.0))
    return part


def _floor():
    ground = Ground((-25.0, -25.0), (25.0, 25.0))
    way = lambda degrees, r: (np.sin(np.radians(degrees)) * r, np.cos(np.radians(degrees)) * r)
    # A walk around, by the walls.
    for k in range(8):
        a, b = 45.0 * k - 22.5, 45.0 * k + 22.5
        far = lambda r: r / np.cos(np.pi / 8)
        ground.lay([way(a, far(18.4)), way(b, far(18.4)), way(b, far(24.9)), way(a, far(24.9))][::-1], LANE)
        ground.light([way(a, far(18.4)), way(b, far(18.4))], 0.12)
    # Four lawns with their edge, paths between them and, in the middle, the floor that weighs, under the Heart.
    lawn = lambda k: "turf" if k % 20 not in (0, 1, 2, 3, 16, 17, 18, 19) else None
    edge = lambda k: "stone_edge" if lawn(k) else None
    _rings(ground, 80, ((12.6, edge), (12.3, lawn), (6.8, edge), (6.5, PAVING), (4.75, MARK), (4.55, "deck_channel"), (4.42, NEON), (4.24, "deck_channel"),
                        (4.10, LANE), (2.30, MARK), (2.12, LANE), (0.95, MARK), (0.72, "deck_channel")))
    for k in range(4):
        ground.light([way(90.0 * k, 5.6), way(90.0 * k, 18.0)], 0.12)
    for k in range(8):
        ground.strip([way(45.0 * k + 22.5, 2.6), way(45.0 * k + 22.5, 3.8)], 0.42, MARK)
    # What each fountain stands on, and the arrival.
    for x, z in BASINS:
        ground.pad(x, z, ((2.6, PAVING), (2.25, "deck_channel"), (2.10, PAVING)))
    parts = ground.parts()
    for part in parts:
        metres = METRES.get(part.material.replace(FLOOR, ""), 0.0)
        if metres and not part.material.startswith(NEON):
            part.uv = part.p[:, [0, 2]] / metres
    return parts


def _rings(ground, sides, rings):
    """As Ground.pad() in the middle, but what each ring is made of can change around it: a function of its side, from the south;
    None leaves what there was."""
    radius = rings[0][0]
    angles = np.arange(sides + 1) / sides * 2 * np.pi
    way = np.stack([np.sin(angles), np.cos(angles)], 1)
    kept = []
    for part in ground.pieces:
        inside, around = _cut(part, np.array([(-1, -1), (1, -1), (1, 1), (-1, 1)]) * radius)
        kept += around
    outer = way / np.abs(way).max(1, keepdims=True) * radius
    circles = [(outer, TILE)] + [(way * r, material) for r, material in rings] + [(way * 0.0, None)]
    for (a, _), (b, _), material in zip(circles, circles[1:], [TILE] + [material for _, material in rings]):
        quads = np.stack([a[1:], b[1:], b[:-1], a[:-1]], 1)
        names = np.array([(material(k) if callable(material) else material) or TILE for k in range(sides)])
        for name in np.unique(names):
            kept.append(_flat(str(name), quads[names == name]))
    ground.pieces = kept


def _garden():
    """What grows: on the islands, in the planters of the galleries, in the niches and down the walls."""
    leaves, parts = Leaves(7), []
    rng = leaves.rng
    trees = ("blossom", "lemon", "broad", "blossom")
    for i, (x, z, top, half, _) in enumerate(ISLANDS):
        # Its tree, away from where one arrives, and small: the camera of who stands there is as high as it.
        sx, sz = np.sign(x), np.sign(z)
        at = (x + sx * half * 0.55, top - 0.05, z + sz * half * 0.55)
        parts += tree(leaves, at, trees[i], 2.7, (1.3, 0.95, 1.3), 112, 0.95, 4, 0.13, 0.15)
        for j in range(26):
            a = rng.uniform(0, 6.28)
            r = half * rng.uniform(0.45, 0.80)
            px, pz = np.cos(a) * r, np.sin(a) * r
            if (px * sx + pz * sz) > half * 0.1:
                leaves.tuft(("daisy", "grass", "poppy", "marigold", "grass")[j % 5], (x + px, top - 0.04, z + pz), rng.uniform(0.34, 0.5))
        # What hangs from its edge.
        for k in range(4):
            out = np.array([np.sin(k * np.pi / 2), 0, np.cos(k * np.pi / 2)])
            along = np.array([out[2], 0, -out[0]])
            leaves.climber("ivy", np.array([x, top - 1.5, z]) + out * half - along * half * 0.5, along * half, (0, 1.5, 0), out, 9, 0.6, 0.12)
    for way in (1, -1):
        x = way * (WALL - 0.80)
        leaves.bed(("lavender", "daisy", "marigold", "grass", "poppy"), (x - 0.55, GALLERY + 0.60, -7.0), (1.1, 0, 0), (0, 0, 14.0), 110, 0.62, 0.25)
        for z in (-5.6, 0.0, 5.6):
            parts += tree(leaves, (x, GALLERY + 0.6, z), ("lemon", "blossom", "olive")[int(z / 5.6) + 1], 2.5, (1.15, 0.95, 1.5), 74, 0.95, 3, 0.10, 0.1)
        # Over the edge, and in the niches under it.
        for z in (-6.1, -2.05, 2.05, 6.1):
            niche = way * (EDGE + BACK + 0.40)
            for j in range(9):
                leaves.tuft(("fern", "broad", "fern")[j % 3], (niche, 0.80, z + (j - 4) * 0.30), rng.uniform(0.6, 0.85), 0.2)
        for z in (-7.4, 7.4):
            leaves.climber("ivy", (way * (EDGE - 0.02), GALLERY - 1.7, z - 0.7), (0, 0, 1.4), (0, 1.7, 0), np.array([-way, 0, 0]), 20, 0.6, 0.14)
    for k, kind in enumerate(SIDES):
        if kind == "glass":
            continue
        own = Leaves(20 + k)
        xs = {"wall_plain": (-5.6, 0.0, 5.6), "wall_gate": (-6.5, 6.5), "wall_high": ()}[kind]
        for x in xs:
            for j in range(16):
                own.tuft(("fern", "lavender", "broad", "bell")[j % 4], (x + rng.uniform(-1.7, 1.7), 0.72, rng.uniform(-0.15, 0.28)), rng.uniform(0.7, 1.1), 0.25)
        # Down from the walk of the robots.
        for x in ((-7.6, -2.8, 2.8, 7.6) if kind != "wall_high" else (-7.4, 7.4)):
            own.climber("ivy", (x - 0.8, WALK - 2.3, 1.26), (1.6, 0, 0), (0, 2.4, 0), np.array([0, 0, 1.0]), 26, 0.62, 0.16)
        parts += placed([own.part()], side(k))
    for x, z in BASINS:
        for j in range(22):
            a = j / 22 * 2 * np.pi
            leaves.tuft(("fern", "grass", "bell")[j % 3], (x + np.cos(a) * 1.92, 0.0, z + np.sin(a) * 1.92), rng.uniform(0.40, 0.55), 0.06)
    return parts + [leaves.part()]


def compose():
    parts = _floor() + _ribs() + _roof() + _garden()
    for k, kind in enumerate(SIDES):
        parts += shape(kind, side(k))
    for way in (1, -1):
        parts += shape("gallery", translation(way * EDGE, 0, 0) @ turn(-90.0 * way))
    for x, z, top, _, name in ISLANDS:
        parts += shape(name, translation(x, top, z))
    for x, z in BASINS:
        parts += shape("basin", translation(x, 0, z))
    for name in ("ring_a", "ring_b", "ring_c", "core"):
        parts += shape(name, translation(0, HEART_Y, 0), name)
    return [part for part in parts if len(part.tris)]


def solids():
    boxes = []
    for way in (1, -1):
        boxes.append((translation(way * (EDGE + BACK + 0.04 + WALL) / 2, (GALLERY - THICK) / 2, 0), np.array([WALL - EDGE - BACK - 0.04, GALLERY - THICK, 2 * HALF])))
        boxes.append((translation(way * (EDGE + WALL) / 2, GALLERY - THICK / 2, 0), np.array([WALL - EDGE, THICK, 2 * HALF])))
        boxes.append((translation(way * (WALL - 0.80), GALLERY + 0.31, 0), np.array([1.5, 0.62, 2 * HALF - 1.6])))
        # The walk of the robots, up to the roof: for the camera of who is on the gallery.
        boxes.append((translation(way * (WALL - 0.65), (WALK - 0.3 + HIGH + 1.0) / 2, 0), np.array([1.4, HIGH + 1.3 - WALK, 2 * HALF])))
    for x, z, top, half, _ in ISLANDS:
        for wide, deep in ((half - 0.04, half * 0.72), (half * 0.72, half - 0.04)):
            boxes.append((translation(x, top - 0.43, z), np.array([2 * wide, 0.86, 2 * deep])))
    for x, z in BASINS:
        # With what grows around it.
        for wide, deep in ((4.56, 2.96), (2.96, 4.56), (3.94, 3.94)):
            boxes.append((translation(x, 0.35, z), np.array([wide, 0.7, deep])))
    for k in range(8):
        boxes.append((side(k) @ translation(0, HIGH / 2, -1.0), np.array([22.0, HIGH, 2.0])))
    return boxes


def emitters(parts, surfaces):
    lamps = Emitters()
    # The disc, far away.
    far = HOLE * 200.0
    lamps.add(window_light(far + [-26, -6, 0], (52, 0, 0), (0, 12, 0)), DISC_LIGHT * 300.0, 24)
    # The sky through the glass, which lights all the yard: of the three windows, and of the roof.
    for k, kind in enumerate(SIDES):
        if kind == "glass":
            corners = window_light((-8.4, 1.0, 0.6), (16.8, 0, 0), (0, 8.2, 0))
            place = side(k)
            lamps.add(corners @ place[:3, :3].T + place[:3, 3], np.array([0.62, 0.84, 1.0]) * 1.6, 24)
    lamps.add(panel((0, 15.4, 0), 8.0, 8.0), np.array([0.90, 0.96, 1.0]) * 3.4, 48)
    # Under the islands and the galleries, where that does not get.
    for x, z, top, half, _ in ISLANDS:
        lamps.add(panel((x, top - 1.8, z), half * 0.7, half * 0.7), np.array([0.72, 0.90, 1.0]) * 1.3, 12)
    # On the walls that look to the north.
    for k, kind in enumerate(SIDES):
        if kind != "glass":
            place = side(k)
            corners = wall_light((0, 5.0, 11.0), (0, 0, -1), 14, 7)
            lamps.add(corners @ place[:3, :3].T + place[:3, 3], np.array([1.0, 0.94, 0.84]) * 0.7, 16)
    add_glowing(lamps, parts, surfaces)
    return lamps


def tone(points, normals, materials):
    """What the light is multiplied by: the pale walls have all the light of the great window on them, so they were the brightest thing when one
    looks away from it. Less towards the south, and a little less at their feet, where the eyes are."""
    pale = np.isin(materials, (IVORY, WHITE)) & (np.hypot(points[:, 0], points[:, 2]) > EDGE)
    south = np.clip((points[:, 2] + 4.0) / 18.0, 0, 1)
    low = np.clip(1.0 - points[:, 1] / HIGH, 0, 1)
    return (1.0 - pale * south * (0.24 + 0.10 * low))[:, None] * np.ones(3)


def can_walk(x, z):
    """src/levels/yard.gd has the same limits."""
    angles = np.radians(45.0 * np.arange(8))
    return (np.outer(x, np.sin(angles)) + np.outer(z, np.cos(angles))).max(1) < REACH


#: See import_assets.py.
EYES = 3000


def eyes():
    rng = np.random.default_rng(3)
    result = []
    while len(result) < 60:
        x, z = rng.uniform(-20, 20, 2)
        if can_walk(np.array([x]), np.array([z]))[0]:
            result.append((x, rng.choice([0.6, 1.8, 3.0, 5.4, 8.0]), z))
    for way in (1, -1):
        result += [(way * x, y, z) for x in (12.0, 16.5, 19.5) for y in (6.0, 7.4) for z in (-7, 0, 7)]
    result += [(x * 0.8, top + 2.6, z * 0.8) for x, z, top, _, _ in ISLANDS]
    result += [(x, y, z) for x in (-9, 0, 9) for y in (11.0, 4.0) for z in (-9, 0, 9)]
    return np.array(result, float)


def edge_limit(points):
    ground = np.abs(points[:, 1]) < 0.001
    return np.where(ground, 6.0, np.where(points[:, 1] < 6.5, 1.3, 2.4))


def left_out(part):
    """What the low quality does without: the rail of the robots and the frames of the windows over it."""
    centers = part.centers()
    return (centers[:, 1] > WALK + 0.05) & (centers[:, 1] < HIGH - 0.4) & (np.hypot(centers[:, 0], centers[:, 2]) > 19.0) & (part.material in (GOLD, PETROL))


def seen_outside(_eye, directions, distances):
    clouds = np.clip(directions[:, 1] * 0.5 + 0.5, 0, 1)[:, None] * np.array([0.10, 0.26, 0.42])
    return (sky_light(directions, HOLE) * 0.5 + clouds) * (distances > 1e8)[:, None]
