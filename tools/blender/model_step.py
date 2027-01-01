"""The first step of build.py, with the module of Blender: models the things of a set. Twice at the same time, in two
processes: "fine" saves what is baked, in a .blend; "rough", the triangles that the ones of the game come from.

    BLENDER_PYTHON tools/blender/model_step.py fine|rough WORK THING[,THING...]"""
import importlib
import json
import sys
import time
from pathlib import Path

import bpy
import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
from blender import shapes, surface  # noqa: E402


def build(thing, only=()):
    """thing: the name of its file, or that and, after a point, of the function that makes it."""
    file, _, piece = thing.partition(".")
    return getattr(importlib.import_module("blender.things." + file), piece or "build")(only)


def arrays(mesh):
    """Its points and its triangles."""
    mesh.calc_loop_triangles()
    points = np.empty(len(mesh.vertices) * 3, np.float32)
    mesh.vertices.foreach_get("co", points)
    triangles = np.empty(len(mesh.loop_triangles) * 3, np.int32)
    mesh.loop_triangles.foreach_get("vertices", triangles)
    return points.reshape(-1, 3), triangles.reshape(-1, 3)


def melt(part):
    """All its solids in a single skin, without what is inside, and with the edges a little round."""
    whole = shapes.together([solid for solid, _ in part.solids])
    remesh = whole.thing.modifiers.new("remesh", "REMESH")
    remesh.mode, remesh.voxel_size, remesh.adaptivity = "VOXEL", part.voxel, 0.0
    smooth = whole.thing.modifiers.new("smooth", "SMOOTH")
    smooth.factor, smooth.iterations = 0.5, 3
    return bpy.data.meshes.new_from_object(whole.thing.evaluated_get(bpy.context.evaluated_depsgraph_get()))


def weights_of(part, points):
    """{bone: how much of each point it has}"""
    if not callable(part.bone):
        return {part.bone: np.ones(len(points))}
    return {bone: np.broadcast_to(level, len(points)) for bone, level in part.bone(points).items()}


def flatten(things):
    """Large faces count for more in the normals: a plate with a round edge is flat up to it. If not, its relief would bend it all, and
    it would look like a cushion."""
    for thing in things:
        modifier = thing.modifiers.new("flat", "WEIGHTED_NORMAL")
        modifier.mode, modifier.weight, modifier.keep_sharp = "FACE_AREA_WITH_ANGLE", 100, True
    seen = bpy.context.evaluated_depsgraph_get()
    flat = [bpy.data.meshes.new_from_object(thing.evaluated_get(seen)) for thing in things]
    for thing, mesh in zip(things, flat):
        thing.modifiers.clear()
        thing.data = mesh


def main():
    which, work, things = sys.argv[1], Path(sys.argv[2]), sys.argv[3].split(",")
    shapes.fine = which == "fine"
    began = time.time()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    made = {thing: build(thing) for thing in things}
    scale = surface.scale = max(model.scale for model in made.values())
    if which == "fine":
        kept = set()
        for thing, model in made.items():
            for part in model.parts.values():
                for k, (solid, coat) in enumerate(part.solids):
                    if not part.is_neon:
                        surface.dress(solid, coat, part.use)
                        solid.thing.name = "%s/%s/%d" % (thing, part.name, k)
                        kept.add(solid.thing)
        for one in list(bpy.data.objects):
            if one not in kept:
                bpy.data.objects.remove(one)
        flatten(kept)
        bpy.data.orphans_purge(do_recursive=True)
        print("fine: %d solids, %d faces" % (len(kept), sum(len(one.data.polygons) for one in kept)))
        bpy.ops.wm.save_as_mainfile(filepath=str(work / "fine.blend"), check_existing=False)
    else:
        listed = []
        for thing, model in made.items():
            for part in model.parts.values():
                if not part.solids:
                    raise RuntimeError("%s of %s: it only has fine detail, that needs something under it" % (part.name, thing))
                if part.is_neon:
                    points, triangles = arrays(shapes.together([solid for solid, _ in part.solids]).thing.data)
                else:
                    points, triangles = arrays(melt(part) if part.voxel else shapes.together([solid for solid, _ in part.solids]).thing.data)
                points = points.astype(float)
                weights = weights_of(part, points)
                order = part.order(points) if callable(part.order) else np.full(len(points), float(part.order))
                file = "%s.%s.npz" % (thing, part.name)
                np.savez(work / file, points=points, triangles=triangles, order=order, weights=np.column_stack(list(weights.values())))
                listed.append({"thing": thing, "name": part.name, "file": file, "bones": list(weights), "twin": part.twin, "copies": part.copies, "error": part.error,
                               "share": part.share, "glow": part.glow, "limb": part.limb, "casts": part.casts, "neon": part.is_neon, "piece": part.piece, "torn": part.torn, "scale": scale})
        (work / "parts.json").write_text(json.dumps(listed))
        print("rough: %d parts" % len(listed))
    print("%s: %.0f s" % (which, time.time() - began))


if __name__ == "__main__":
    main()
