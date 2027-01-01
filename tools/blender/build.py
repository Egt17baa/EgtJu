#!/usr/bin/env python3
"""Models things with Blender and leaves in assets/ what the game loads: meshes with levels of detail and their textures.
How to add one, how long each step takes and what to avoid: README.md, next to this.

    python3 tools/blender/build.py SET [--size 1024] [--samples 16] [--from model|low|bake|save] [--to model|low|bake|save] [--pictures color,made_of] [--work DIR]

It needs numpy, scipy, pillow, embreex, meshoptimizer and xatlas, Godot, and the module bpy, that is run with BLENDER_PYTHON (the python that
has it). 1. model: the fine and the rough model (model_step.py). 2. low: the rough one, down to the triangles that it needs, with its
place in the textures. 3. bake: the pictures (bake.py). 4. save: all of it, as the game takes it (save.gd)."""
import argparse
import ctypes
import json
import os
import subprocess
import sys
import tempfile
import time
from pathlib import Path

import numpy as np
import xatlas
from meshoptimizer import simplifier
from embreex import mesh_construction, rtcore_scene
from PIL import Image
from scipy.ndimage import gaussian_filter
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial import cKDTree

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
sys.path.insert(0, str(HERE.parent))
from assetlib.surfaces import _import_file  # noqa: E402
from blender.sets import SETS  # noqa: E402

#: Edges of the game's triangles that turn more than this, in degrees, are cut. Less would cut the sides of a rough cylinder, and the
#: pictures of the relief cannot hide a larger one from far, where they are blurred. The levels of detail do as much: see save.gd.
CREASE = 50.0
STEPS = ("model", "low", "bake", "save")
#: How much two triangles of the same flat face can turn from each other, in degrees.
FLAT = 3.0
#: How much of their size, for a thing with levels of detail of its own, are the turn of a normal and the slide of a picture worth.
TURN, SLIDE = 0.3, 3.0
#: Of the 255 steps of each picture, one in so many is kept.
STEP = {"albedo": 2.0, "normal": 2.0, "orm": 4.0}
#: Of the triangles of what casts a shadow, how many are left in the mesh that is only for that.
SHADOW = 0.06
#: The parts of its triangles that are left in the first levels of detail. The simpler ones are of the engine.
LEVELS = (0.5, 0.35)
#: How much further than an error that is seen the engine is told that theirs is: as much as it says of its own, more or less.
HIDES = 10.0


def rotation(axis, degrees):
    """As in shapes.py, that cannot be loaded here."""
    c, s = np.cos(np.radians(degrees)), np.sin(np.radians(degrees))
    k = "xyz".index(axis)
    a, b = (k + 1) % 3, (k + 2) % 3
    matrix = np.eye(3)
    matrix[a, a], matrix[a, b], matrix[b, a], matrix[b, b] = c, -s, s, c
    return matrix


def places_of(part):
    """Each time that a part is there: how it is turned, whether that turns it inside out, how it is moved, and its bones, its limb,
    what is added to its order and its piece. The first one is itself."""
    result = []
    for copy in ({"rename": ("", ""), "move": (0, 0, 0), "turn": ("y", 0.0), "limb": 0, "order": 0.0, "piece": ""}, *part["copies"]):
        turn, move = rotation(*copy["turn"]), np.array(copy["move"], float)
        bones = [bone.replace(*copy["rename"]) if copy["rename"][0] else bone for bone in part["bones"]]
        limb = part["limb"] + copy["limb"]
        piece = copy["piece"] or part["piece"]
        result.append((turn, 1, move, bones, limb, copy["order"], piece))
        if part["twin"]:
            flip = np.diag([-1.0, 1.0, 1.0])
            result.append((flip @ turn, -1, flip @ move, [_other_side(bone) for bone in bones], limb, copy["order"], _other_side(piece)))
    return result


def _other_side(name):
    """Of a bone or a piece: hand.L, L-Hand and arm_l are at the left."""
    for left, right in ((".L", ".R"), ("_l", "_r")):
        if name.endswith(left):
            return name[:-2] + right
    return "R-" + name[2:] if name.startswith("L-") else name.replace(".L.", ".R.")


def blender(script, *args):
    python = os.environ.get("BLENDER_PYTHON")
    if not python:
        sys.exit("BLENDER_PYTHON has to be the python that has the module bpy")
    return subprocess.Popen([python, "-W", "ignore", str(HERE / script), *map(str, args)], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)


def wait(*running):
    for process in running:
        said = process.communicate()[0]
        lines = [line for line in said.splitlines() if " | " not in line and not line.startswith(("Fra:", "Saved", "Info"))]
        print("\n".join("  " + line for line in lines if line.strip()), flush=True)
        if process.returncode:
            sys.exit("a step of Blender failed")


def engine(step, work):
    subprocess.run(["godot", "--headless", "--path", str(ROOT), "-s", "res://tools/blender/save.gd", "--", "--step=" + step, "--work=" + str(work)],
                   check=True, timeout=300)


def make_low(work, size):
    """The triangles of the game, with their normals and their place in the textures."""
    parts = json.loads((work / "parts.json").read_text())
    for part in parts:
        data = np.load(work / part["file"])
        points, triangles = data["points"], data["triangles"]
        (work / "raw").mkdir(exist_ok=True)
        (work / "raw" / part["file"]).write_bytes(points.astype(np.float32).tobytes() + triangles.astype(np.int32).tobytes())
        part["points"], part["triangles"] = len(points), len(triangles)
        part["size"] = float(np.ptp(points, axis=0).max())
    (work / "simplify.json").write_text(json.dumps(parts))
    engine("simplify", work)
    soft = []
    for part in parts:
        data = np.load(work / part["file"])
        few = np.frombuffer((work / "raw" / (part["file"] + ".few")).read_bytes(), np.int32).reshape(-1, 3)
        used, back = np.unique(few, return_inverse=True)
        points, triangles, normals, source = soften(data["points"][used], back.reshape(-1, 3), CREASE)
        soft.append((points, triangles, normals, used[source]))
    before = sum(len(shape[1]) for shape in soft)
    uncover(parts, soft)
    print("%d of %d triangles are never seen" % (before - sum(len(shape[1]) for shape in soft), before))
    owners = [k for k, part in enumerate(parts) if not part["neon"]]
    source, corners, uv = unwrap([soft[k] for k in owners], [parts[k]["share"] for k in owners], size)
    starts = np.cumsum([0] + [len(soft[k][0]) for k in owners])
    faces = np.cumsum([0] + [len(soft[k][1]) for k in owners])
    totals = {}
    for k, part in enumerate(parts):
        data = np.load(work / part["file"])
        points, triangles, normals, origin = soft[k]
        where = np.full((len(points), 2), 0.5)
        if not part["neon"]:
            i = owners.index(k)
            tris = corners[faces[i]:faces[i + 1]]
            used, back = np.unique(tris, return_inverse=True)
            chosen = source[used] - starts[i]
            triangles, where = back.reshape(-1, 3), uv[used] * [1.0, -1.0] + [0.0, 1.0]
            points, normals, origin = points[chosen], normals[chosen], origin[chosen]
        part["low"] = part["file"].replace(".npz", ".low.npz")
        np.savez(work / part["low"], points=points, triangles=triangles, normals=normals, uv=where, order=data["order"][origin], weights=data["weights"][origin])
        places = places_of(part)
        np.savez(work / (part["low"] + ".places.npz"), turns=[p[0] for p in places], flips=[p[1] for p in places], moves=[p[2] for p in places])
        totals.setdefault(part["thing"] + ", torn" * part["torn"], []).append((len(triangles) * len(places), part["name"], len(places)))
    for thing, counts in totals.items():
        print("%s: %d triangles; %s" % (thing, sum(c[0] for c in counts), ", ".join("%s %d%s" % (name, count, " in %d" % many if many > 1 else "") for count, name, many in sorted(counts, reverse=True))))
    (work / "low.json").write_text(json.dumps(parts))


def uncover(parts, shapes, far=0.7, rays=48):
    """Takes away the triangles that nobody can ever see, because what moves with them, and breaks with them, is all around."""
    far *= parts[0]["scale"]
    around = {}
    for part, (points, triangles, _, _) in zip(parts, shapes):
        for turn, flip, move, bones, limb, _, piece in places_of(part):
            around.setdefault((part["thing"], tuple(bones), limb, piece, part["torn"]), []).append((points @ turn.T + move)[triangles[:, ::flip]])
    i = np.arange(rays) + 0.5
    up, turned = 1.0 - i / rays, i * 2.399963
    side = np.sqrt(1.0 - up * up)
    for k, (part, (points, triangles, normals, origin)) in enumerate(zip(parts, shapes)):
        scene = rtcore_scene.EmbreeScene()
        mine = np.concatenate(around[part["thing"], tuple(part["bones"]), part["limb"], part["piece"], part["torn"]])
        mesh_construction.TriangleMesh(scene, mine.astype(np.float32))
        corners = points[triangles]
        out = np.cross(corners[:, 1] - corners[:, 0], corners[:, 2] - corners[:, 0])
        out /= np.linalg.norm(out, axis=1, keepdims=True) + 1e-20
        u = np.cross(np.where(np.abs(out[:, :1]) > 0.9, [[0.0, 1.0, 0.0]], [[1.0, 0.0, 0.0]]), out)
        u /= np.linalg.norm(u, axis=1, keepdims=True) + 1e-20
        v = np.cross(out, u)
        ways = (side * np.cos(turned))[None, :, None] * u[:, None] + (side * np.sin(turned))[None, :, None] * v[:, None] + up[None, :, None] * out[:, None]
        seen = np.zeros(len(triangles), bool)
        for near in np.vstack([np.full((1, 3), 1.0 / 3.0), np.eye(3) * 0.85 + 0.05, 0.475 - np.eye(3) * 0.425]):
            spots = np.einsum("k,nkj->nj", near, corners) + out * 0.002
            found = scene.run(np.repeat(spots, rays, 0).astype(np.float32), ways.reshape(-1, 3).astype(np.float32), output=True)
            seen |= ((found["primID"] < 0) | (found["tfar"] > far)).reshape(-1, rays).any(1)
        used, back = np.unique(triangles[seen], return_inverse=True)
        shapes[k] = points[used], back.reshape(-1, 3), normals[used], origin[used]


def soften(points, triangles, crease):
    """The normals of the game's triangles. Each face counts for its size, so what is flat looks flat, only the narrow edges between faces bend
    the light, and the rays that bake what is on a face go straight to it. Edges that turn more than the crease, in degrees, are cut.
    Returns new points, triangles, normals and which point each one was."""
    c = points[triangles]
    cross = np.cross(c[:, 1] - c[:, 0], c[:, 2] - c[:, 0])
    area = np.linalg.norm(cross, axis=1)
    good = area > 1e-12
    triangles, c, area, unit = triangles[good], c[good], area[good], cross[good] / area[good, None]
    count = len(triangles)
    # Each edge: whose it is, and that triangle's corners at its lower and at its higher point.
    edges = np.concatenate([triangles[:, [k, (k + 1) % 3]] for k in range(3)])
    corners = np.concatenate([np.arange(count)[:, None] * 3 + [k, (k + 1) % 3] for k in range(3)])
    turned = edges[:, 0] > edges[:, 1]
    edges[turned], corners[turned] = edges[turned, ::-1], corners[turned, ::-1]
    order = np.lexsort(edges.T)
    edges, corners = edges[order], corners[order]
    shared = (edges[1:] == edges[:-1]).all(1)
    a, b = corners[:-1][shared], corners[1:][shared]
    along = (unit[a[:, 0] // 3] * unit[b[:, 0] // 3]).sum(1)
    # Those that share an edge and hardly turn from one to the next are one face.
    face = _joined(a[:, 0] // 3, b[:, 0] // 3, along > np.cos(np.radians(FLAT)), count)
    large = np.bincount(face, area)[face]
    # And the corners that meet there are one point.
    bends = np.repeat(along > np.cos(np.radians(crease)), 2)
    point = _joined(a.ravel(), b.ravel(), bends, count * 3)
    normals = np.zeros((point.max() + 1, 3))
    for k in range(3):
        u, v = c[:, (k + 1) % 3] - c[:, k], c[:, (k + 2) % 3] - c[:, k]
        cosine = (u * v).sum(1) / (np.linalg.norm(u, axis=1) * np.linalg.norm(v, axis=1) + 1e-20)
        np.add.at(normals, point[k::3], unit * (np.arccos(np.clip(cosine, -1.0, 1.0)) * large)[:, None])
    normals /= np.linalg.norm(normals, axis=1, keepdims=True) + 1e-20
    source = np.empty(len(normals), int)
    source[point] = triangles.ravel()
    return points[source], point.reshape(-1, 3), normals, source


def _joined(a, b, which, count):
    """Of that many things, which group each one is in, once those pairs of them are together."""
    return connected_components(coo_matrix((np.ones(which.sum()), (a[which], b[which])), (count, count)), False)[1]


def unwrap(shapes, shares, size):
    """The place of each one in a square of that size: which point of all of them each corner is, the triangles and where they are."""
    points = np.concatenate([shape[0] * share for shape, share in zip(shapes, shares)])
    normals = np.concatenate([shape[2] for shape in shapes])
    starts = np.cumsum([0] + [len(shape[0]) for shape in shapes])
    triangles = np.concatenate([shape[1] + start for shape, start in zip(shapes, starts)])
    options = xatlas.ChartOptions()
    options.max_cost, options.max_iterations = 5.0, 3
    options.normal_deviation_weight, options.roundness_weight, options.straightness_weight = 1.2, 0.02, 3.0
    low, high, best = size / 80.0, size * 4.0, None
    for _ in range(13):
        pack = xatlas.PackOptions()
        pack.resolution, pack.padding, pack.bilinear = size, max(size // 512, 2), True
        pack.texels_per_unit = (low * high) ** 0.5
        atlas = xatlas.Atlas()
        atlas.add_mesh(points.astype(np.float32), triangles.astype(np.uint32), normals.astype(np.float32))
        atlas.generate(options, pack)
        if atlas.atlas_count == 1 and atlas.width <= size and atlas.height <= size:
            low, best = pack.texels_per_unit, (atlas[0], atlas.width, atlas.height, atlas.chart_count, np.max(atlas.utilization))
        else:
            high = pack.texels_per_unit
    (source, corners, uv), width, height, charts, used = best
    print("textures: %d islands, %.0f points by the metre, %.2f used" % (charts, low, used))
    return source.astype(int), corners.astype(int), uv * [width / size, height / size]


def _srgb(c):
    c = np.clip(c, 0.0, 1.0)
    return np.where(c <= 0.0031308, c * 12.92, 1.055 * c ** (1.0 / 2.4) - 0.055)


def picture(path, values, texture):
    """Saved, and imported as that kind of texture."""
    path = Path(path)
    # Steps that no phone keeps only make the files larger.
    steps = np.round(np.clip(values, 0.0, 1.0) * 255.0 / STEP[texture]) * STEP[texture]
    Image.fromarray(np.minimum(steps, 255.0).astype(np.uint8)).save(path, compress_level=9)
    kind, quality = {"albedo": (2, "true"), "orm": (2, "false"), "normal": (1, "false")}[texture]
    _import_file(path, ["compress/mode=2", "compress/normal_map=%d" % kind, "compress/high_quality=" + quality, "mipmaps/generate=true",
                        "process/size_limit=2048", "process/fix_alpha_border=false", "detect_3d/compress_to=0"])


def make_pictures(work, chosen):
    """color with, in its alpha, the light of the lamps that falls there, or what the game gives its color to; and shade, roughness and metal; and relief."""
    baked = {title: np.load(work / (title + ".npy")).astype(float) for title in ("normal", "color", "made_of", "near", "far", "spill", "tint") if (work / (title + ".npy")).exists()}
    size = len(baked["color"])
    # Few rays are enough for what is large, once it is blurred a little.
    near, far = (gaussian_filter(baked[title][:, :, 0], size / 1024.0 * blur) for title, blur in (("near", 0.45), ("far", 0.9)))
    shade = np.clip(near, 0.0, 1.0) * np.clip(far, 0.0, 1.0) ** 0.6
    spill = np.zeros((size, size))
    if "spill" in baked:
        spill = gaussian_filter(baked["spill"][:, :, 0], size / 1024.0)
        spill = np.clip(spill / chosen.get("spill_most", 0.6), 0.0, 1.0) ** 0.5
    # What the game colors, instead of the light.
    if "tint" in baked:
        spill = np.clip(baked["tint"][:, :, 0], 0.0, 1.0)
    path = str(ROOT / chosen["textures"])
    picture(path + "_albedo.png", np.dstack([_srgb(baked["color"]), spill]), "albedo")
    made_of = np.dstack([shade, baked["made_of"][:, :, 1], baked["made_of"][:, :, 2]])
    relief = baked["normal"] * 2.0 - 1.0
    relief /= np.linalg.norm(relief, axis=2, keepdims=True) + 1e-9
    for title, values in (("orm", made_of), ("normal", relief * 0.5 + 0.5)):
        half = chosen.get("half", ())
        if title in half:
            values = values.reshape(size // 2, 2, size // 2, 2, 3).mean((1, 3))
        picture(path + "_%s.png" % title, values, title)


def make_meshes(work, chosen):
    parts = json.loads((work / "low.json").read_text())
    listed = []
    for thing, target in chosen["things"].items():
        mine = [part for part in parts if part["thing"] == thing and not part["torn"]]
        torn = [part for part in parts if part["thing"] == thing and part["torn"]]
        # What casts a shadow goes first: see shadow_of().
        mine.sort(key=lambda part: not part["casts"])
        names = sorted({bone for part in mine for place in places_of(part) for bone in place[3]})
        lamps = []
        columns, triangles, pieces, count, casting = [], [], [], 0, 0
        for part in mine + torn:
            data = np.load(work / part["low"])
            if part["neon"]:
                for turn, _, move, _, _, order, _ in places_of(part):
                    lamps.append(np.column_stack([data["points"] @ turn.T + move, data["order"] + order]))
        near = cKDTree(np.concatenate(lamps)[:, :3]) if lamps else None
        orders = np.concatenate(lamps)[:, 3] if lamps else None
        for part in mine + torn:
            data = np.load(work / part["low"])
            points, tris, normals = data["points"], data["triangles"], data["normals"]
            tangents = _by_point(np.load(work / (part["low"] + ".tangents.npy")), tris, len(points)) if not part["neon"] else _any_tangent(normals)
            for turn, flip, move, bones, limb, more, piece in places_of(part):
                at = points @ turn.T + move
                order = data["order"] + more
                if part["glow"] == 0.0 and near is not None:
                    # The light that falls on it goes out with the lamp that is nearest.
                    order = orders[near.query(at)[1]]
                # What is only seen once it is broken hangs from nothing.
                held, strength = _strongest(data["weights"], [names.index(bone) if bone in names else 0 for bone in bones])
                columns.append((at, normals @ turn.T, np.column_stack([tangents[:, :3] @ turn.T, tangents[:, 3] * flip]), data["uv"] * [1.0, -1.0] + [0.0, 1.0],
                                np.column_stack([np.full(len(at), part["glow"]), order]), np.column_stack([at, np.full(len(at), limb)]), held, strength))
                triangles.append(tris[:, ::flip] + count)
                pieces += [piece] * len(tris)
                count += len(at)
            if part["casts"] and not part["torn"]:
                casting = sum(len(t) for t in triangles)
            if not part["torn"]:
                whole, whole_count = sum(len(t) for t in triangles), count
        merged = [np.concatenate(column) for column in zip(*columns)]
        if target.get("limbs") == "box":
            # From -1 to 1 along each side of its box.
            low, high = merged[0].min(0), merged[0].max(0)
            merged[5][:, :3] = (merged[0] - low) / (high - low) * 2.0 - 1.0
        # The engine draws the ones that go around clockwise.
        order = np.concatenate(triangles)[:, ::-1]
        if "pieces" in target:
            target = {**target, "pieces": {**target["pieces"], "list": break_up(work, thing, merged[:5], order, np.array(pieces), target["pieces"])}}
        merged, order, count = [column[:whole_count] for column in merged], order[:whole], whole_count
        with open(work / (thing + ".mesh"), "wb") as file:
            for column in merged[:5]:
                file.write(column.astype(np.float32).tobytes())
            file.write(merged[5].astype(np.float16).tobytes() + merged[6].astype(np.int32).tobytes() + merged[7].astype(np.float32).tobytes())
            file.write(order.astype(np.int32).tobytes())
            levels = []
            # One that is saved apart for when it is far is all that there is.
            for share in target.get("levels", (target["far"],) if "far" in target else LEVELS):
                lamps, most = merged[4][:, 0] > 0.5, int(len(order) * share)
                shines = lamps[order[:, 0]]
                # It would be hardly more than lamps.
                if most < shines.sum() * 2:
                    break
                some, error = fewer(merged[0], merged[1], merged[3], lamps, order, most)
                if levels and len(some) > levels[-1]["triangles"] * 0.9:
                    break
                file.write(some.astype(np.int32).tobytes())
                levels.append({"triangles": len(some), "error": error * target.get("hides", HIDES)})
            casts = shadow_of(merged[0], merged[6], order[:casting]) if "shadow" in target else order[:0]
            file.write(casts.astype(np.int32).tobytes())
        target = {**target, "levels": levels}
        listed.append({"file": thing + ".mesh", "points": count, "triangles": len(order), "casting": len(casts), "bones": names if target.keys() & {"skeleton", "skin", "binds"} else [], **target})
    (work / "meshes.json").write_text(json.dumps(listed))


def fewer(points, normals, uv, lamps, triangles, most):
    """That many triangles at most of the same points, and how far they are from the original. Those that the engine would leave do not
    look at where the textures are: what is painted bends, and can be seen from close. lamps: the points of what shines, that is all kept."""
    shines = lamps[triangles[:, 0]]
    # Where only the light is cut it goes on: save.gd gives each level normals of its own.
    _, first, back = np.unique(np.column_stack([np.round(points, 5), np.round(uv, 5)]), axis=0, return_index=True, return_inverse=True)
    back = back.ravel()
    normals = np.column_stack([np.bincount(back, axis) for axis in normals.T])[back]
    normals = normals / (np.linalg.norm(normals, axis=1, keepdims=True) + 1e-9)
    worth = _worth(points, uv, triangles)
    some, error = simplified(points, np.column_stack([normals, uv]), first[back][triangles[~shines]], most - shines.sum(), worth)
    return np.concatenate([some, triangles[shines]]), error


def _worth(points, uv, triangles):
    """What a step of each of the three numbers of a normal, and of the two of a place in the textures, is worth: see simplified()."""
    corners, places = points[triangles], uv[triangles]
    area = np.linalg.norm(np.cross(corners[:, 1] - corners[:, 0], corners[:, 2] - corners[:, 0]), axis=1).sum()
    a, b = places[:, 1] - places[:, 0], places[:, 2] - places[:, 0]
    metres = np.sqrt(area / max(np.abs(a[:, 0] * b[:, 1] - a[:, 1] * b[:, 0]).sum(), 1e-12))
    size = np.ptp(points, axis=0).max()
    return [TURN / size] * 3 + [SLIDE * metres / size] * 2


def simplified(points, others, triangles, most, weights):
    """That many triangles at most, and how far they are from what they were. others: of each point, what should change little too."""
    call = simplifier.lib.meshopt_simplifyWithAttributes
    # The module forgets to say of what kind they are.
    number, place, real = ctypes.c_size_t, ctypes.c_void_p, ctypes.c_float
    call.argtypes = [place, place, number, place, number, number, place, number, place, number, place, number, real, ctypes.c_uint, place]
    call.restype = number
    # Only the points that they use: another one at the same place would be taken for a seam, that does not move.
    used, corners = np.unique(triangles, return_inverse=True)
    left, error = np.zeros(triangles.size, np.uint32), np.zeros(1, np.float32)
    count = simplifier.simplify_with_attributes(left, corners.astype(np.uint32).ravel(), points[used].astype(np.float32), others[used].astype(np.float32),
                                                np.array(weights, np.float32), target_index_count=int(most) * 3, target_error=1.0, result_error=error)
    return used[left[:count]].reshape(-1, 3), float(error[0]) * np.ptp(points[used], axis=0).max()


def shadow_of(points, held, triangles):
    """The same, far simpler and without anything that a shadow does not need: of each place that one bone holds, a single point."""
    used = np.unique(triangles)
    _, first, back = np.unique(np.column_stack([np.round(points[used], 4), held[used, :1]]), axis=0, return_index=True, return_inverse=True)
    place = np.zeros(len(points), int)
    place[used] = used[first][back.ravel()]
    whole = place[triangles]
    whole = whole[(whole[:, 0] != whole[:, 1]) & (whole[:, 1] != whole[:, 2]) & (whole[:, 2] != whole[:, 0])]
    return simplified(points, np.zeros((len(points), 1)), whole, len(triangles) * SHADOW, [0.0])[0]


def break_up(work, thing, columns, triangles, pieces, wanted):
    """What it breaks into, each one around its own middle, with the same textures and fewer triangles."""
    listed = []
    names = sorted(set(pieces) - {""})
    large = [name for name in names if name not in wanted.get("whole", ())]
    share = wanted["triangles"] / np.isin(pieces, large).sum()
    for name in names:
        mine = triangles[pieces == name]
        if name in large:
            mine, _ = fewer(columns[0], columns[1], columns[3], columns[4][:, 0] > 0.5, mine, int(len(mine) * share))
        used, back = np.unique(mine, return_inverse=True)
        points = columns[0][used]
        middle = (points.min(0) + points.max(0)) / 2.0
        file = "%s.%s.piece" % (thing, name)
        with open(work / file, "wb") as out:
            for column in (points - middle, *(column[used] for column in columns[1:])):
                out.write(column.astype(np.float32).tobytes())
            out.write(back.reshape(-1, 3).astype(np.int32).tobytes())
        listed.append({"name": "%s_%s" % (thing, name), "file": file, "points": len(points), "triangles": len(mine), "middle": middle.tolist()})
    return listed


def _by_point(loops, triangles, count):
    """A tangent for each point: xatlas has already split those that would have two."""
    total = np.zeros((count, 4))
    np.add.at(total, triangles.ravel(), loops)
    total[:, :3] /= np.linalg.norm(total[:, :3], axis=1, keepdims=True) + 1e-20
    total[:, 3] = np.where(total[:, 3] < 0.0, -1.0, 1.0)
    return total


def _any_tangent(normals):
    side = np.cross(normals, np.where(np.abs(normals[:, 1:2]) > 0.9, [[1.0, 0.0, 0.0]], [[0.0, 1.0, 0.0]]))
    return np.column_stack([side / (np.linalg.norm(side, axis=1, keepdims=True) + 1e-20), np.ones(len(side))])


def _strongest(weights, bones):
    """The four bones that hold each point the most, and how much."""
    count = weights.shape[1]
    held, strength = np.zeros((len(weights), 4), int), np.zeros((len(weights), 4))
    best = np.argsort(-weights, axis=1)[:, :4]
    held[:, :min(count, 4)] = np.array(bones)[best]
    strength[:, :min(count, 4)] = np.take_along_axis(weights, best, 1)
    return held, strength / strength.sum(1, keepdims=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("set", choices=SETS)
    parser.add_argument("--size", type=int, default=0)
    parser.add_argument("--samples", type=int, default=16)
    parser.add_argument("--from", dest="first", choices=STEPS, default="model")
    parser.add_argument("--to", dest="last", choices=STEPS, default="save")
    parser.add_argument("--pictures", default="", help="of the bake, only these ones: see bake.py")
    parser.add_argument("--work", default=os.path.join(tempfile.gettempdir(), "vortice_blender"))
    options = parser.parse_args()
    chosen = SETS[options.set]
    size = options.size or chosen["size"]
    work = Path(options.work) / options.set
    work.mkdir(parents=True, exist_ok=True)
    for step in STEPS[STEPS.index(options.first):STEPS.index(options.last) + 1]:
        began = time.time()
        if step == "model":
            things = ",".join(chosen["things"])
            wait(blender("model_step.py", "fine", work, things), blender("model_step.py", "rough", work, things))
        elif step == "low":
            make_low(work, size)
        elif step == "bake":
            wait(blender("bake.py", work, size, options.samples, *filter(None, [options.pictures])))
        else:
            make_pictures(work, chosen)
            make_meshes(work, chosen)
            # Its material needs the textures, that have just changed.
            subprocess.run(["godot", "--headless", "--path", str(ROOT), "--import"], check=True, stdout=subprocess.DEVNULL, timeout=600)
            engine("save", work)
        print("%s: %.0f s" % (step, time.time() - began), flush=True)


if __name__ == "__main__":
    main()
