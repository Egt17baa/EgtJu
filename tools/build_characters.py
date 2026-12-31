#!/usr/bin/env python3
"""Models the characters that are made for the game and saves them in assets/vortice/characters.

    python3 -m pip install numpy embreex pillow scipy xatlas
    python3 tools/build_characters.py [--only vega,gauntlet,...] [--draft] [--work DIR]

They are solids (tools/assetlib/solid.py) that vega.py, gauntlet.py, sentinel.py, drone.py, hunter.py, sniper.py, escort.py,
miniboss.py, guardian.py and generator.py describe. Here they become triangles; tools/build_characters.gd takes away those that are not
needed; and here again each vertex gets its normal and how much light reaches it, which is what a phone has no time to find
out. Of the enemies all of that, and their small detail, go to textures instead: see skins.py. --draft is faster, and rougher."""
import argparse
import json
import os
import subprocess
import sys
import tempfile
from dataclasses import replace
from pathlib import Path

import numpy as np
from embreex import mesh_construction, rtcore_scene
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from assetlib import drone, escort, gauntlet, generator, guardian, hunter, machine, miniboss, sentinel, skins, sniper, vega  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
#: Of what breaks: how far each piece can be from what it was, in metres, and the triangles of the least part that is kept.
PIECE_ERROR, PIECE_LEAST = 0.012, 8
#: Of each side of the textures of a machine that has them.
SKIN_SIZE = 1024
#: The same, of those that need less, and of those that are far larger: of these, what they are made of and their relief are
#: enough at the usual one.
SKIN_SIZES = {"drone": 768, "hunter": 832, "sniper": 768, "escort": 832, "miniboss": 1536, "guardian": 1536}
MATERIALS = "res://assets/vortice/characters/"
#: What builds each one, the skeleton that moves it, its material and whether it has a mesh for its shadow.
MACHINES = {
    "vega": (vega.build, "vega", "vega.tres", True),
    "sentinel": (sentinel.build, "sentinel", "sentinel.tres", True),
    "gauntlet": (gauntlet.build, "", "gauntlet.tres", False),
    "drone": (drone.build, "", "drone.tres", True),
    "hunter": (hunter.build, "", "hunter.tres", True),
    "sniper": (sniper.build, "", "sniper.tres", True),
    "escort": (escort.build, "sentinel", "escort.tres", True),
    "miniboss": (miniboss.build, "sentinel", "miniboss.tres", True),
    "guardian": (guardian.build, "guardian", "guardian.tres", True),
    "generator": (generator.build, "", "generator.tres", True),
}
#: Those whose pieces, once broken, are in a file of their own, NAME_pieces.res, and wear the color of their coats.
TORN = ("drone", "hunter", "sniper", "escort")
#: From the space of those that have no skeleton to that of the pieces, where all of them are parts of a robot that stands on
#: the floor and looks to +z: the way back from Drone.wreck_of().
LIFT, TURN = np.array([0.0, 0.5, 0.0]), np.array([-2.0, 2.0, -2.0])
#: Those whose pieces, when they break, are their own metal with their own textures: how many triangles they all have.
SKINNED_PIECES = {"miniboss": 24000, "guardian": 6000}
#: Those that keep all of them: what they are is in their relief.
WHOLE_PIECES = {"miniboss": ("shield_l", "shield_r")}


def engine(step, work):
    subprocess.run(["godot", "--headless", "--path", str(ROOT), "-s", "res://tools/build_characters.gd", "--",
                    "--step=" + step, "--work=" + str(work)], check=True)


def simplify(parts, work):
    """Leaves in every part only the triangles that it needs. What has not changed is not done again."""
    listed = []
    parts = [part for part in parts if not getattr(part, "is_ready", False)]
    for part in parts:
        if (work / (part.key() + ".few")).exists():
            continue
        with open(work / part.key(), "wb") as file:
            file.write(part.points.astype(np.float32).tobytes() + part.triangles.astype(np.int32).tobytes())
        size = np.ptp(part.points, axis=0).max()
        listed.append({"file": part.key(), "points": len(part.points), "triangles": len(part.triangles), "error": part.error / size})
    if listed:
        (work / "parts.json").write_text(json.dumps(listed))
        engine("simplify", work)
    for part in parts:
        few = np.frombuffer((work / (part.key() + ".few")).read_bytes(), np.int32).reshape(-1, 3)
        used, back = np.unique(few, return_inverse=True)
        part.points, part.triangles, part.order = part.points[used], back.reshape(-1, 3), part.order[used]


def scene_of(triangles):
    scene = rtcore_scene.EmbreeScene()
    mesh_construction.TriangleMesh(scene, triangles.astype(np.float32))
    return scene


def finish(parts):
    """All the parts in one: points, normals, colors, uv, uv2, places, bones and triangles."""
    scene = scene_of(np.concatenate([p.points[p.triangles] for p in parts]))

    def light(points, normals):
        return machine.shade(points, normals, scene)
    names = sorted({p.bone for p in parts})
    columns, triangles, count = [], [], 0
    for part in parts:
        points, tris, normals, source = machine.soften(part.points, part.triangles)
        order = part.order[source]
        if part.glow == 0.0 and part.paint != "rubber":
            points, tris, normals, order = machine.refine(points, tris, normals, order, light, max(30.0 * part.error, 0.03))
        color, metallic, roughness = machine.PAINTS[part.paint]
        n = len(points)
        columns.append((points, normals, np.column_stack([np.tile(color, (n, 1)), light(points, normals)]), np.tile([metallic, roughness], (n, 1)),
                        np.column_stack([np.full(n, part.glow), order]), np.column_stack([points, np.full(n, part.limb)]), np.full(n, names.index(part.bone))))
        triangles.append(tris + count)
        count += n
    # The engine draws the ones that go around clockwise.
    return [np.concatenate(c) for c in zip(*columns)], np.concatenate(triangles)[:, ::-1], names


def stood(part):
    return replace(part, points=(part.points + LIFT) * TURN, copies=tuple(np.array(by) * TURN for by in part.copies))


def color_of(part, coats):
    """Of a vertex of a piece, by the coat of its part. Its alpha tells it from those that have a texture: see enemy.gdshader."""
    return [*(coats["glass"] if part.glow > 0.0 else coats[part.paint]).color, 0.0]


def break_up(parts, work, step, color=lambda part: [0.0, 0.0, sentinel.WRECK_COATS[part.paint] / 4.0, 1.0]):
    """The pieces of a robot when it breaks: far simpler, as they fly, and without textures. color: that of the vertices of a
    part. Those of the sentinel have a few plain coats, told by their blue."""
    listed = []
    parts = [p for p in parts if p.stamp != "bolt"]
    for part in parts:
        part.error = PIECE_ERROR
    simplify(parts, work)
    parts = [replace(p, points=p.points * flip + by, triangles=p.triangles[:, ::int(flip[0])], bone=bone, piece=piece)
             for p in parts for bone, piece, flip, by in p.everywhere()]
    for name in sorted({p.piece for p in parts}):
        columns, triangles, count = [], [], 0
        for part in [p for p in parts if p.piece == name and len(p.triangles) >= PIECE_LEAST]:
            points, tris, normals, _ = machine.soften(part.points, part.triangles)
            columns.append((points, normals, np.tile(color(part), (len(points), 1))))
            triangles.append(tris + count)
            count += len(points)
        points, normals, colors = (np.concatenate(c) for c in zip(*columns))
        triangles = np.concatenate(triangles)[:, ::-1]
        middle = (points.min(0) + points.max(0)) / 2.0
        with open(work / ("piece_" + name), "wb") as file:
            for column in (points - middle, normals, colors):
                file.write(column.astype(np.float32).tobytes())
            file.write(triangles.astype(np.int32).tobytes())
        listed.append({"name": name, "file": "piece_" + name, "points": len(points), "triangles": len(triangles), "middle": middle.tolist()})
    (work / "pieces.json").write_text(json.dumps(listed))
    engine(step, work)


def come_apart(name, made, columns, triangles, work):
    """The pieces of a machine with textures when it breaks: the same triangles, that the engine makes fewer."""
    pieces = np.repeat([piece for piece, _ in made.spans], [count for _, count in made.spans])
    listed = []
    share = SKINNED_PIECES[name] / np.count_nonzero(pieces[triangles[:, 0]] != "")
    for piece in sorted(set(pieces) - {""}):
        tris = triangles[pieces[triangles[:, 0]] == piece]
        used, back = np.unique(tris, return_inverse=True)
        points, normals, tangents, uv, uv2 = (column[used] for column in columns[:5])
        middle = (points.min(0) + points.max(0)) / 2.0
        file = "piece_%s_%s" % (name, piece)
        with open(work / file, "wb") as out:
            for column in (points - middle, normals, tangents, uv, uv2):
                out.write(column.astype(np.float32).tobytes())
            out.write(back.reshape(-1, 3).astype(np.int32).tobytes())
        listed.append({"name": "%s_%s" % (name, piece), "file": file, "points": len(points), "triangles": len(tris), "most": len(tris) if piece in WHOLE_PIECES.get(name, ()) else int(len(tris) * share), "middle": middle.tolist()})
    (work / "own_pieces.json").write_text(json.dumps({"name": name, "material": MATERIALS + name + "_wreck.tres", "pieces": listed}))
    engine("own_pieces", work)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--only", default=",".join(MACHINES))
    parser.add_argument("--draft", action="store_true")
    parser.add_argument("--work", default=os.path.join(tempfile.gettempdir(), "vortice_characters"))
    options = parser.parse_args()
    work = Path(options.work)
    work.mkdir(parents=True, exist_ok=True)
    listed, broken = [], []
    for name in options.only.split(","):
        build, skeleton, material, has_shadow = MACHINES[name]
        made = build(1.7 if options.draft else 1.0)
        simplify(made.parts, work)
        has_skin = isinstance(made, skins.SkinnedMachine)
        if has_skin:
            columns, triangles, names, casting = skins.finish(made, SKIN_SIZES.get(name, SKIN_SIZE), scene_of, str(ROOT / "assets/vortice/characters" / name))
            if SKIN_SIZES.get(name, 0) > SKIN_SIZE:
                for title in ("orm", "normal"):
                    path = ROOT / "assets/vortice/characters" / ("%s_%s.png" % (name, title))
                    smaller = np.asarray(Image.open(path).resize((SKIN_SIZE, SKIN_SIZE), Image.BOX), float) / 255.0
                    # As in skins.py: no phone keeps more steps than these.
                    smaller = np.round(smaller * 63.0) / 63.0 if title == "orm" else smaller
                    Image.fromarray(np.round(smaller * 255.0).astype(np.uint8)).save(path, optimize=True)
            if name in SKINNED_PIECES:
                broken.append((name, made, columns, triangles))
        else:
            columns, triangles, names = finish(made.parts)
            casting = len(triangles)
        with open(work / name, "wb") as file:
            for column in columns[:-2]:
                file.write(column.astype(np.float32).tobytes())
            # Where it was at rest: to the millimetre is enough.
            file.write(columns[-2].astype(np.float16).tobytes())
            file.write(columns[-1].astype(np.int32).tobytes() + triangles.astype(np.int32).tobytes())
        listed.append({"name": name, "file": name, "points": len(columns[0]), "triangles": len(triangles), "skeleton": skeleton,
                       "bones": names if skeleton else [], "material": MATERIALS + material, "shadow": has_shadow,
                       "has_skin": has_skin, "casting": casting, "keeps_lamps": name in TORN,
                       "binds": guardian.BONES if skeleton == "guardian" else []})
    if any(machine["has_skin"] for machine in listed):
        # Its material needs the textures, that have just changed.
        subprocess.run(["godot", "--headless", "--path", str(ROOT), "--import"], check=True)
    (work / "machines.json").write_text(json.dumps(listed))
    engine("save", work)
    for one in broken:
        come_apart(*one, work)
    if "sentinel" in options.only.split(","):
        break_up(sentinel.build(1.7 if options.draft else 1.0).parts, work, "tear:sentinel")
    for name in [name for name in options.only.split(",") if name in TORN]:
        build, skeleton, _, _ = MACHINES[name]
        # What flies and lies on the floor needs no more than a draft.
        made = build(1.7)
        break_up(made.parts if skeleton else [stood(part) for part in made.parts], work, "tear:" + name, lambda part, coats=made.coats: color_of(part, coats))
    if "vega" in options.only.split(","):
        (work / "kept.json").write_text(json.dumps([bone.replace("*", side) for bone in vega.KEPT for side in "LR"]))
        engine("core", work)


if __name__ == "__main__":
    main()
