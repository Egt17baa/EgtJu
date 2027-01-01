#!/usr/bin/env python3
"""Models the pieces of the rooms with Blender. They are large and of plain shapes, and the light of their room is baked later in their
corners (tools/import_assets.py): so they are not saved as meshes of the game, but as pieces that the layout of the room places
(assetlib/kits.py), all of a set with the same textures.

    python3 tools/blender/room.py SET [--size 1024] [--samples 8] [--from model|low|bake|save] [--pictures color,made_of] [--work DIR]

As build.py, but for three things. The pieces are modelled in metres and made ten times smaller, as if they were a model of the room:
what the coats and the bake measure in millimetres are centimetres here. Their triangles are those of the rough model, as they are,
so each one has to be worth it; the faces that nobody sees go. And their edges are split where they are sharp, or the light of a
wall would turn around its corners. What a set has is in things/SET.py: PIECES, each one a function that returns its Model."""
import argparse
import json
import os
import re
import sys
import tempfile
import time
from pathlib import Path

import numpy as np
from embreex import mesh_construction, rtcore_scene

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
sys.path.insert(0, str(HERE.parent))
from blender import build  # noqa: E402

#: How far from each other the parts are unwrapped.
APART = 10.0
#: A room is modelled this small.
SCALE = 0.1
#: Of its edges, in degrees: from here on they are sharp.
CREASE = 38.0
#: Where the pieces are saved, with their textures in assets/.
MADE, TEXTURES = HERE / "made", "assets/vortice/places/"


def pieces_of(name):
    """The names in PIECES, without loading what only Blender has."""
    text = (HERE / "things" / (name + ".py")).read_text()
    found = re.search(r"^PIECES = \((.*?)\)", text, re.M | re.S)
    return re.findall(r'"(\w+)"', found[1])


def seen_from(name):
    """What its SEEN says, and the places with a name of their own that it uses."""
    text = (HERE / "things" / (name + ".py")).read_text()
    scope = {}
    for line in re.findall(r"^(?:_[A-Z]+|SEEN) = .*(?:\n .*)*", text, re.M):
        exec(line, scope)  # It is code of our own, that only has numbers.
    return scope.get("SEEN", {})


def look_at(parts, shapes, eyes):
    """Leaves only the triangles that are seen from some places. eyes: of each piece, in metres."""
    for piece, spots in eyes.items():
        mine = [k for k, part in enumerate(parts) if part["thing"].partition(".")[2] == piece]
        scene = rtcore_scene.EmbreeScene()
        around = [(shapes[k][0] @ turn.T + move)[shapes[k][1][:, ::flip]] for k in mine for turn, flip, move, *_ in build.places_of(parts[k])]
        mesh_construction.TriangleMesh(scene, np.concatenate(around).astype(np.float32))
        for k in mine:
            points, triangles, normals, origin = shapes[k]
            seen = np.zeros(len(triangles), bool)
            for turn, flip, move, *_ in build.places_of(parts[k]):
                corners = (points @ turn.T + move)[triangles[:, ::flip]]
                out = np.cross(corners[:, 1] - corners[:, 0], corners[:, 2] - corners[:, 0])
                out /= np.linalg.norm(out, axis=1, keepdims=True) + 1e-20
                for near in np.vstack([np.full((1, 3), 1.0 / 3.0), np.eye(3) * 0.9 + 0.1 / 3.0, (1.0 - np.eye(3)) * 0.45 + np.eye(3) * 0.1]):
                    at = np.einsum("k,nkj->nj", near, corners) + out * 0.001
                    for eye in np.array(spots, float) * SCALE:
                        way = eye - at
                        facing = (way * out).sum(1) > 0
                        far = np.linalg.norm(way, axis=1)
                        found = scene.run(at.astype(np.float32), (way / far[:, None]).astype(np.float32), output=True)
                        seen |= facing & ((found["primID"] < 0) | (found["tfar"] > far))
            used, back = np.unique(triangles[seen], return_inverse=True)
            shapes[k] = points[used], back.reshape(-1, 3), normals[used], origin[used]


def make_low(work, size, name):
    parts = json.loads((work / "parts.json").read_text())
    shapes = []
    for part in parts:
        data = np.load(work / part["file"])
        points, triangles = data["points"], data["triangles"]
        # The same point, in each of the pieces that touch.
        _, first, where = np.unique(np.round(points, 6), axis=0, return_index=True, return_inverse=True)
        points, triangles, normals, source = build.soften(points[first], where.reshape(-1)[triangles], CREASE)
        shapes.append((points, triangles, normals, first[source]))
    before = sum(len(shape[1]) for shape in shapes)
    build.uncover(parts, shapes, far=0.5)
    look_at(parts, shapes, seen_from(name))
    print("%d of %d triangles are never seen" % (before - sum(len(shape[1]) for shape in shapes), before))
    owners = [k for k, part in enumerate(parts) if not part["neon"]]
    # A tile is already laid: its picture is all of it, seen from above.
    laid = [k for k in owners if part_is_tile(parts[k])]
    if laid:
        spread = {k: (shapes[k][0][:, [0, 2]] - shapes[k][0][:, [0, 2]].min(0)) / np.ptp(shapes[k][0][:, [0, 2]], axis=0) for k in laid}
    else:
        # Each part away from the others: two that are alike and in the same place would get the same place in the textures too.
        apart = [(shapes[k][0] + [APART * i, 0.0, 0.0], *shapes[k][1:]) for i, k in enumerate(owners)]
        source, corners, uv = build.unwrap(apart, [parts[k]["share"] for k in owners], size)
        starts, faces = np.cumsum([0] + [len(shapes[k][0]) for k in owners]), np.cumsum([0] + [len(shapes[k][1]) for k in owners])
    totals = {}
    for k, part in enumerate(parts):
        points, triangles, normals, origin = shapes[k]
        data = np.load(work / part["file"])
        where = np.full((len(points), 2), 0.5)
        if k in laid:
            where = spread[k] * [1.0, -1.0] + [0.0, 1.0]
        elif not part["neon"]:
            i = owners.index(k)
            used, back = np.unique(corners[faces[i]:faces[i + 1]], return_inverse=True)
            chosen = source[used] - starts[i]
            triangles, where = back.reshape(-1, 3), uv[used] * [1.0, -1.0] + [0.0, 1.0]
            points, normals, origin = points[chosen], normals[chosen], origin[chosen]
        part["low"] = part["file"].replace(".npz", ".low.npz")
        np.savez(work / part["low"], points=points, triangles=triangles, normals=normals, uv=where, order=data["order"][origin], weights=data["weights"][origin])
        places = build.places_of(part)
        np.savez(work / (part["low"] + ".places.npz"), turns=[p[0] for p in places], flips=[p[1] for p in places], moves=[p[2] for p in places])
        totals[part["thing"]] = totals.get(part["thing"], 0) + len(triangles) * len(places)
    print("triangles: " + ", ".join("%s %d" % (thing.partition(".")[2], count) for thing, count in sorted(totals.items(), key=lambda one: -one[1])))
    (work / "low.json").write_text(json.dumps(parts))


def part_is_tile(part):
    return part["name"].endswith("_tile")


def save_pieces(work, name):
    """All the pieces of the set in a file: for each one, its triangles whole, with its copies, by material: the lamps apart."""
    made, listed = {}, []
    for part in json.loads((work / "low.json").read_text()):
        data, places = np.load(work / part["low"]), np.load(work / (part["low"] + ".places.npz"))
        count = len(data["points"])
        points, normals, tris = [], [], []
        for k, (turn, flip, move) in enumerate(zip(places["turns"], places["flips"], places["moves"])):
            points.append((data["points"] @ turn.T + move) / SCALE)
            normals.append(data["normals"] @ turn.T)
            tris.append(data["triangles"][:, ::flip] + k * count)
        key = "%d" % len(listed)
        made[key + "_p"] = np.concatenate(points).astype(np.float32)
        made[key + "_n"] = np.round(np.concatenate(normals) * 127.0).astype(np.int8)
        made[key + "_uv"] = np.round(np.clip(np.tile(data["uv"], (len(points), 1)) * [1.0, -1.0] + [0.0, 1.0], 0.0, 1.0) * 65535.0).astype(np.uint16)
        made[key + "_tris"] = np.concatenate(tris).astype(np.uint16 if count * len(points) < 65536 else np.uint32)
        # The order of a lamp is which one of the lamps of the set it is.
        listed.append([part["thing"].partition(".")[2], int(round(float(data["order"][0]))) if part["neon"] else -1])
    MADE.mkdir(exist_ok=True)
    np.savez_compressed(MADE / (name + ".npz"), index=json.dumps(listed), **made)
    print("%s: %.2f MB" % (name, (MADE / (name + ".npz")).stat().st_size / 1e6))


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("set")
    parser.add_argument("--size", type=int, default=1024)
    parser.add_argument("--samples", type=int, default=8)
    parser.add_argument("--from", dest="first", choices=build.STEPS, default="model")
    parser.add_argument("--pictures", default="", help="of the bake, only these ones: see bake.py")
    parser.add_argument("--work", default=os.path.join(tempfile.gettempdir(), "vortice_blender"))
    options = parser.parse_args()
    work = Path(options.work) / options.set
    work.mkdir(parents=True, exist_ok=True)
    for step in build.STEPS[build.STEPS.index(options.first):]:
        began = time.time()
        if step == "model":
            things = ",".join("%s.%s" % (options.set, piece) for piece in pieces_of(options.set))
            build.wait(build.blender("model_step.py", "fine", work, things), build.blender("model_step.py", "rough", work, things))
        elif step == "low":
            make_low(work, options.size, options.set)
        elif step == "bake":
            build.wait(build.blender("bake.py", work, options.size, options.samples, *filter(None, [options.pictures])))
        else:
            (ROOT / TEXTURES).mkdir(parents=True, exist_ok=True)
            build.make_pictures(work, {"textures": TEXTURES + options.set, "half": ("orm",)})
            save_pieces(work, options.set)
        print("%s: %.0f s" % (step, time.time() - began), flush=True)


if __name__ == "__main__":
    main()
