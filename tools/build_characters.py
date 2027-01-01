#!/usr/bin/env python3
"""Models the characters that are made for the game and saves them in assets/vortice/characters.

    python3 -m pip install numpy embreex pillow scipy xatlas
    python3 tools/build_characters.py [--only generator] [--draft] [--work DIR]

Only the generator is left: everybody else is made with Blender, see tools/blender. It is solids
(tools/assetlib/solid.py) that generator.py describes. Here they become triangles; tools/build_characters.gd takes away those
that are not needed; and here again each vertex gets its normal. How much light reaches it and its small detail go to
textures: see skins.py. --draft is faster, and rougher."""
import argparse
import json
import os
import subprocess
import sys
import tempfile
from pathlib import Path

import numpy as np
from embreex import mesh_construction, rtcore_scene

sys.path.insert(0, str(Path(__file__).resolve().parent))
from assetlib import generator, machine, skins  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
#: Of each side of the textures of a machine that has them.
SKIN_SIZE = 1024
MATERIALS = "res://assets/vortice/characters/"
#: What builds each one, the skeleton that moves it, its material and whether it has a mesh for its shadow.
MACHINES = {
    "generator": (generator.build, "", "generator.tres", True),
}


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


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--only", default=",".join(MACHINES))
    parser.add_argument("--draft", action="store_true")
    parser.add_argument("--work", default=os.path.join(tempfile.gettempdir(), "vortice_characters"))
    options = parser.parse_args()
    work = Path(options.work)
    work.mkdir(parents=True, exist_ok=True)
    listed = []
    for name in options.only.split(","):
        build, skeleton, material, has_shadow = MACHINES[name]
        made = build(1.7 if options.draft else 1.0)
        simplify(made.parts, work)
        has_skin = isinstance(made, skins.SkinnedMachine)
        if has_skin:
            columns, triangles, names, casting = skins.finish(made, SKIN_SIZE, scene_of, str(ROOT / "assets/vortice/characters" / name))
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
                       "has_skin": has_skin, "casting": casting})
    if any(machine["has_skin"] for machine in listed):
        # Its material needs the textures, that have just changed.
        subprocess.run(["godot", "--headless", "--path", str(ROOT), "--import"], check=True)
    (work / "machines.json").write_text(json.dumps(listed))
    engine("save", work)


if __name__ == "__main__":
    main()
