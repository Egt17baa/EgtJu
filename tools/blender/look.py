"""A quick look at the fine model, without the game: the pose is the one in which it is modelled.

    BLENDER_PYTHON tools/blender/look.py OUT.png THING [--only head,pack] [--view back|front|side|top|under|behind] [--at x,y,z,size] [--rough]

Several things, with commas, are put side by side along x, --apart metres from each other. --tint R,G,B: see Coat.tint."""
import argparse
import sys
import time
from pathlib import Path

import bpy
import numpy as np
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
from blender import shapes, surface  # noqa: E402
from blender.model_step import build  # noqa: E402

VIEWS = {"back": (0.45, 0.35, -1.0), "front": (0.5, 0.3, 1.0), "side": (1.0, 0.2, 0.1), "top": (0.2, 1.0, -0.4), "under": (0.4, -0.6, -0.8), "behind": (0.0, 0.12, -1.0)}


def places_of(part):
    """How it is turned and moved, each time that it is there."""
    result = [(np.eye(3), (0.0, 0.0, 0.0))] + [(shapes.rotation(*copy["turn"]), copy["move"]) for copy in part.copies]
    flip = np.diag([-1.0, 1.0, 1.0])
    return result + [(flip @ turn, flip @ np.array(move)) for turn, move in result] if part.twin else result


def camera(at, to, size):
    lens = bpy.data.cameras.new("eye")
    lens.type, lens.ortho_scale = "ORTHO", size
    eye = bpy.data.objects.new("eye", lens)
    bpy.context.scene.collection.objects.link(eye)
    forward = (Vector(to) - Vector(at)).normalized()
    right = forward.cross(Vector((0, 1, 0))).normalized()
    eye.matrix_world = Matrix.Translation(at) @ Matrix((right, right.cross(forward), -forward)).transposed().to_4x4()
    bpy.context.scene.camera = eye


def lamp(way, size, power, color):
    light = bpy.data.lights.new("lamp", "AREA")
    light.size, light.energy, light.color = size * surface.scale, power * surface.scale ** 2, color
    thing = bpy.data.objects.new("lamp", light)
    bpy.context.scene.collection.objects.link(thing)
    at = (Vector(way) + Vector((0, 1, 0))) * surface.scale
    thing.matrix_world = Matrix.Translation(at) @ (Vector((0, surface.scale, 0)) - at).to_track_quat("-Z", "Y").to_matrix().to_4x4()


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("out")
    parser.add_argument("thing")
    parser.add_argument("--only", default="")
    parser.add_argument("--view", default="back")
    parser.add_argument("--at", default="0,1.05,0,2.3")
    parser.add_argument("--samples", type=int, default=24)
    parser.add_argument("--size", default="1000x1000")
    parser.add_argument("--rough", action="store_true")
    parser.add_argument("--piece", help="only this one of those that it breaks into, or with nothing, all of them, with what their tears show")
    parser.add_argument("--light", default="0.1,0.78,1.0", help="the color of its lights")
    parser.add_argument("--apart", type=float, default=1.5)
    parser.add_argument("--tint", default="")
    options = parser.parse_args()
    began = time.time()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    shapes.fine = not options.rough
    if options.tint:
        surface.preview = tuple(map(float, options.tint.split(",")))
    surface.neon = tuple(map(float, options.light.split(",")))
    models = [build(thing, options.only.split(",") if options.only else ()) for thing in options.thing.split(",")]
    surface.scale = models[0].scale
    made = [(k, part) for k, model in enumerate(models) for part in model.parts.values()]
    shown = set()
    for k, part in made:
        if part.torn and options.piece is None or options.piece and part.piece != options.piece:
            continue
        aside = Vector(((k - (len(models) - 1) / 2.0) * options.apart, 0.0, 0.0))
        for solid, coat in part.solids:
            surface.dress(solid, coat, part.use)
            shown.add(solid.thing)
            for turn, move in places_of(part)[1:]:
                copy = solid.thing.copy()
                copy.matrix_world = Matrix(turn.tolist()).to_4x4()
                copy.location = Vector(move) + aside
                bpy.context.scene.collection.objects.link(copy)
                shown.add(copy)
            solid.thing.location = aside
    for thing in list(bpy.data.objects):
        if thing not in shown:
            bpy.data.objects.remove(thing)
    print("built in %.0f s, %d faces" % (time.time() - began, sum(len(t.data.polygons) for t in shown)))
    scene = bpy.context.scene
    scene.render.engine, scene.cycles.samples, scene.cycles.use_denoising = "CYCLES", options.samples, False
    world = scene.world = bpy.data.worlds.new("world")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.20, 0.26, 0.36, 1.0)
    lamp((-2.5, 3.0, -2.0), 1.6, 190.0, (1.0, 0.97, 0.92))
    lamp((3.0, 1.0, -2.5), 1.0, 90.0, (0.55, 0.8, 1.0))
    lamp((1.5, 2.5, 3.0), 1.6, 190.0, (1.0, 0.97, 0.94))
    x, y, z, size = map(float, options.at.split(","))
    way = Vector(VIEWS[options.view]).normalized()
    camera(Vector((x, y, z)) + way * 5.0 * surface.scale, (x, y, z), size)
    scene.view_settings.view_transform = "AgX"
    scene.render.resolution_x, scene.render.resolution_y = map(int, options.size.split("x"))
    scene.render.filepath = options.out
    bpy.ops.render.render(write_still=True)
    print("done in %.0f s" % (time.time() - began))


if __name__ == "__main__":
    main()
