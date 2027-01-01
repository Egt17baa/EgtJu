"""Where the player can be in a level and what the camera of the game does there: which
triangles it can see and which ones it must not go through. The same measures as in
src/game/camera_rig.gd and src/game/player.gd."""
import re
from pathlib import Path

import numpy as np

from . import mesh
from .gltf import Part
from .pieces import FLOOR

#: Read from there, so that no room is made for a camera of before.
SOURCES = Path(__file__).resolve().parents[2] / "src"
CAMERA = (SOURCES / "game/camera_rig.gd").read_text()
HEIGHT, SHOULDER, DISTANCE, PROBE = (float(re.search(rf"^const {name}: float = ([\d.]+)$", CAMERA, re.M)[1])
                                     for name in ("HEIGHT", "SHOULDER", "DISTANCE", "PROBE_RADIUS"))
PITCH = np.radians((-50.0, 25.0))
BODY = 0.4
#: What is lower than this passes under the shoulder.
UNDER_SHOULDER = HEIGHT - PROBE - 0.05
#: The camera goes through what is thinner than this: a cable hides nothing.
THIN = 0.5
REGION = 0.9
#: Of the places from where something is looked at, how many have to be behind it.
MOSTLY = 0.95
#: What does not reach this height would only trip the scrap.
ON_THE_FLOOR = 0.5
#: Triangles: the physics goes through them for everything that moves.
MOST_BLOCKERS = 4000


def inside_boxes(points, boxes, margin=0.0):
    result = np.zeros(len(points), bool)
    for place, size in boxes:
        local = (np.c_[points, np.ones(len(points))] @ np.linalg.inv(place).T)[:, :3]
        result |= (np.abs(local) < np.asarray(size) / 2 + margin).all(1)
    return result


def box_triangles(boxes):
    """The sides of some solid boxes."""
    corners = np.array([[x, y, z] for x in (-0.5, 0.5) for y in (-0.5, 0.5) for z in (-0.5, 0.5)])
    sides = np.array([(0, 1, 3, 2), (4, 5, 7, 6), (0, 1, 5, 4), (2, 3, 7, 6), (0, 2, 6, 4), (1, 3, 7, 5)])
    tris = np.concatenate([sides[:, [0, 1, 2]], sides[:, [0, 2, 3]]])
    return np.concatenate([(np.c_[corners * size, np.ones(8)] @ place.T)[:, :3][tris] for place, size in boxes])


def places(layout, boxes, count, rng):
    """Random points of the floor where the player fits. The tall boxes keep them further
    away, as src/levels/level.gd does."""
    points = np.zeros((count * 8, 3))
    points[:, 0], points[:, 2] = rng.uniform(-layout.FLOOR_HALF, layout.FLOOR_HALF, (2, len(points)))
    points[:, 1] = 0.5
    tall = [box for box in boxes if box[0][1, 3] + box[1][1] / 2 > UNDER_SHOULDER and box[0][1, 3] - box[1][1] / 2 < 1.8]
    free = layout.can_walk(points[:, 0], points[:, 2]) & ~inside_boxes(points, boxes, BODY) & ~inside_boxes(points, tall, 1.6)
    return points[free][:count] * (1, 0, 1)


def columns(name):
    """Of a level, where nothing weighs: x, z, radius and how high it holds the player, as src/game/gravity_zone.gd does."""
    path, zone = SOURCES / f"levels/{name}.gd", (SOURCES / "game/gravity_zone.gd").read_text()
    head, adrift = (float(re.search(rf"^const {what}: float = ([\d.]+)$", zone, re.M)[1]) for what in ("HEAD", "ADRIFT"))
    found = re.findall(r'"kind": GravityField\.Kind\.(LIFT|ZERO), "at": Vector3\(([-\d.]+), [-\d.]+, ([-\d.]+)\), "radius": ([\d.]+), "height": ([\d.]+)',
                       path.read_text() if path.exists() else "")
    return [(float(x), float(z), float(radius), float(height) - head if kind == "LIFT" else adrift) for kind, x, z, radius, height in found]


def places_up(name, boxes, count, rng):
    """Random points of the columns of a level, as many in each one: half of them where it holds the player, the rest on the way."""
    points = [np.zeros((0, 3))]
    for x, z, radius, hold in columns(name):
        turn, far = rng.uniform(-np.pi, np.pi, count), radius * np.sqrt(rng.random(count))
        points.append(np.stack([x + far * np.cos(turn), hold * np.where(np.arange(count) % 2, rng.random(count), 1.0), z + far * np.sin(turn)], 1))
    points = np.concatenate(points)
    return points[~inside_boxes(points + (0, 0.9, 0), boxes, BODY)]


def views(feet, rng):
    """For each place, a random view: the point over the shoulder and where the camera goes from it."""
    yaw, pitch = rng.uniform(-np.pi, np.pi, len(feet)), rng.uniform(*PITCH, len(feet))
    shoulder = feet + np.stack([np.cos(yaw) * SHOULDER, np.full(len(feet), HEIGHT), -np.sin(yaw) * SHOULDER], 1)
    back = np.stack([np.sin(yaw) * np.cos(pitch), -np.sin(pitch), np.cos(yaw) * np.cos(pitch)], 1)
    return shoulder, back


def camera_eyes(tracer, shoulder, back):
    """Where the camera ends up: before the first thing in its way."""
    found = tracer.hit(shoulder, back)
    reach = np.where(found["primID"] >= 0, np.maximum(found["tfar"] - PROBE, 0.0), DISTANCE)
    return shoulder + back * np.minimum(reach, DISTANCE)[:, None]


def pieces_of(part):
    """The number of the loose piece that each triangle belongs to."""
    _, where = np.unique(np.round(part.p, 2), axis=0, return_inverse=True)
    tris = where.reshape(-1)[part.tris]
    from scipy.sparse import coo_matrix
    from scipy.sparse.csgraph import connected_components
    pairs = np.concatenate([tris[:, :2], tris[:, 1:]])
    size = tris.max() + 1
    _, label = connected_components(coo_matrix((np.ones(len(pairs)), (pairs[:, 0], pairs[:, 1])), (size, size)), False)
    return label[tris[:, 0]]


def piece_sizes(part, label):
    """The three sides of the box of the loose piece of each triangle, from small to large."""
    corners = part.p[part.tris]
    count = label.max() + 1
    low, high = np.full((count, 3), np.inf), np.full((count, 3), -np.inf)
    np.minimum.at(low, label, corners.min(1))
    np.maximum.at(high, label, corners.max(1))
    return np.sort(high - low, axis=1)[label]


def is_detail(part):
    """The triangles of small loose things, which can be left out without leaving a hole."""
    sizes = piece_sizes(part, pieces_of(part))
    return (sizes[:, 2] < 1.9) & (sizes[:, 0] > 0.06)


def is_trim(part):
    """Those of them that are narrow too: not the plates that close something, such as the side of a small container."""
    return is_detail(part) & (piece_sizes(part, pieces_of(part))[:, 1] < 0.5)


def camera_blockers(parts, boxes, shoulder, back):
    """What the camera must not go through, near the places where it can be: the triangles
    of everything that is not thin nor cover, made simpler."""
    from scipy.spatial import cKDTree
    steps = np.linspace(0, 1, 7)
    along = lambda chosen: cKDTree(np.concatenate([shoulder[chosen] + back[chosen] * DISTANCE * t for t in steps]))
    region = along(slice(None))
    # A box does not stop what is already in it, as the shoulder can be up in a column: there, what is seen has to. Only the far side
    # of it, as nobody sees the back of anything: in the nose of a ship the camera still sees the player, and behind it, the ship.
    starts = inside_boxes(shoulder, boxes, PROBE)
    within = along(starts) if starts.any() else None
    kept = []
    for part in parts:
        if part.material.endswith(FLOOR):
            continue
        sizes = piece_sizes(part, pieces_of(part))
        part = part.keep(sizes[:, 1] > THIN)
        if len(part.tris) == 0:
            continue
        near = mesh.split(Part("blocker", part.p, part.n, part.uv, part.tris), lambda p: np.full(len(p), 1.5))
        centers = near.centers()
        high = near.p[near.tris][:, :, 1].max(1) > ON_THE_FLOOR
        needed = ~inside_boxes(centers, boxes, 0.05)
        if within is not None:
            corners = near.p[near.tris]
            normals = np.cross(corners[:, 1] - corners[:, 0], corners[:, 2] - corners[:, 0])
            away = (centers * normals).sum(1)[:, None] > normals @ shoulder[starts].T
            needed |= (within.query(centers)[0] < REGION) & (away.mean(1) > MOSTLY)
        kept.append(near.keep(high & (region.query(centers)[0] < REGION) & needed))
    whole = mesh.merge([part for part in kept if len(part.tris)])[0]
    return mesh.simplify(whole, max(0.6, 1.0 - MOST_BLOCKERS / len(whole.tris)), 5)
