"""The third step of build.py, with the module of Blender: what the fine model has and the triangles of the game do not goes to
pictures. Each part is baked on its own, far from the others; then, all of them in their places, how much light gets to each point
between them, and how much of the light of its lamps falls on it.

    BLENDER_PYTHON tools/blender/bake.py WORK SIZE SAMPLES [PICTURE,PICTURE...]

With some names of PICTURES, only those: the others stay as they were."""
import json
import sys
import time
from pathlib import Path

import bpy
import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
from blender import surface  # noqa: E402

PICTURES = ("normal", "color", "made_of", "tint", "near", "far", "spill")
#: From one part to the next one, in metres. This and what follows, of a thing whose scale is 1: see Model.
APART = 4.0
#: How far over the triangles the rays start, and how far they go.
OVER, REACH = 0.009, 0.024
#: Blender looks at the middle of each point of a picture and nowhere else, so its borders would be stairs: those of what is painted
#: and of the relief are baked so many times larger, and made smaller.
SHARP = 3
#: In how many things the fine model is baked.
GROUPS = 6


def mesh_of(name, points, triangles, normals=None, uv=None):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(points.tolist(), [], triangles.tolist())
    if uv is not None:
        mesh.uv_layers.new(name="uv").data.foreach_set("uv", uv[triangles.ravel()].astype(np.float32).ravel())
    if normals is not None:
        mesh.shade_smooth()
        mesh.normals_split_custom_set(normals[triangles.ravel()].tolist())
    return mesh


def thing_of(mesh, at=(0.0, 0.0, 0.0)):
    thing = bpy.data.objects.new(mesh.name, mesh)
    thing.location = at
    bpy.context.scene.collection.objects.link(thing)
    return thing


def join_fine(places):
    """The solids of the fine model in a few things, at the place of their part: the engine starts again for each one. Those of one
    part go to different ones, for the wear of an edge looks only at its own thing."""
    groups = {}
    for thing in list(bpy.data.objects):
        title, _, k = thing.name.rpartition("/")
        if title not in places:
            continue
        thing.location = places[title]
        groups.setdefault(int(k) % GROUPS, []).append(thing)
    for things in groups.values():
        bpy.ops.object.select_all(action="DESELECT")
        for thing in things:
            thing.select_set(True)
        bpy.context.view_layer.objects.active = things[0]
        bpy.ops.object.join()
    return [things[0] for things in groups.values()]


def image_of(size):
    image = bpy.data.images.new("baked", size, size, float_buffer=True, alpha=False)
    image.colorspace_settings.name = "Non-Color"
    return image


def picture_material(image):
    """What the pictures are baked to: all the triangles of the game wear it meanwhile."""
    material = bpy.data.materials.new("baked")
    material.use_nodes = True
    node = material.node_tree.nodes.new("ShaderNodeTexImage")
    node.image = image
    material.node_tree.nodes.active = node
    return material, node


def read(image, smaller):
    size = image.size[0]
    values = np.empty(size * size * 4, np.float32)
    image.pixels.foreach_get(values)
    # The first row of a picture is that of the top.
    values = values.reshape(size, size, 4)[::-1, :, :3]
    return values.reshape(size // smaller, smaller, size // smaller, smaller, 3).mean((1, 3))


def lamp_material():
    material = bpy.data.materials.new("lamp")
    material.use_nodes = True
    nodes = material.node_tree.nodes
    nodes.clear()
    light, out = nodes.new("ShaderNodeEmission"), nodes.new("ShaderNodeOutputMaterial")
    material.node_tree.links.new(light.outputs[0], out.inputs[0])
    return material


def main():
    work, size, samples = Path(sys.argv[1]), int(sys.argv[2]), int(sys.argv[3])
    wanted = sys.argv[4].split(",") if len(sys.argv) > 4 else PICTURES
    began = time.time()
    listed = json.loads((work / "low.json").read_text())
    scale = surface.scale = listed[0]["scale"]
    apart = APART * scale
    bpy.ops.wm.open_mainfile(filepath=str(work / "fine.blend"))
    # The coats, as they are now: they may have changed since the model was made.
    for name in surface.COATS:
        if name in bpy.data.materials:
            surface.make(name)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.use_denoising = False
    world = scene.world = bpy.data.worlds.new("world")
    world.use_nodes = True
    plain_image, sharp_image = image_of(size), image_of(size * SHARP)
    material, node = picture_material(plain_image)
    lows, places = [], {}
    owners = [part for part in listed if not part["neon"]]
    for k, part in enumerate(owners):
        data = np.load(work / part["low"])
        at = (k * apart, 0.0, 0.0)
        mesh = mesh_of("low", data["points"], data["triangles"], data["normals"], data["uv"])
        mesh.materials.append(material)
        lows.append(thing_of(mesh, at))
        places["%s/%s" % (part["thing"], part["name"])] = at
    fine = join_fine(places)
    # The tangents that the pictures of the relief are for.
    for part, thing in zip(owners, lows):
        thing.data.calc_tangents(uvmap="uv")
        count = len(thing.data.loops)
        tangents, signs = np.empty(count * 3, np.float32), np.empty(count, np.float32)
        thing.data.loops.foreach_get("tangent", tangents)
        thing.data.loops.foreach_get("bitangent_sign", signs)
        np.save(work / (part["low"] + ".tangents.npy"), np.column_stack([tangents.reshape(-1, 3), signs]))
    bpy.ops.object.select_all(action="DESELECT")
    for thing in lows:
        thing.select_set(True)
    bpy.context.view_layer.objects.active = lows[0]
    bpy.ops.object.join()
    low = lows[0]
    bake = scene.render.bake
    bake.margin_type = "EXTEND"
    bake.use_selected_to_active, bake.cage_extrusion, bake.max_ray_distance = True, OVER * scale, REACH * scale

    def run(kind, title, count, sharp=1, **more):
        if title not in wanted:
            return
        image = node.image = plain_image if sharp == 1 else sharp_image
        bake.margin = max(size // 128, 4) * sharp
        scene.cycles.samples = count
        start = time.time()
        bpy.ops.object.bake(type=kind, **more)
        np.save(work / (title + ".npy"), read(image, sharp).astype(np.float16))
        print("%s: %.0f s" % (title, time.time() - start), file=sys.stderr, flush=True)
    for thing in fine:
        thing.select_set(True)
    surface.show("solid")
    run("NORMAL", "normal", 1, SHARP, normal_space="TANGENT")
    # What is painted on a face is seen from right over it; if not, a straight line that crosses several triangles is not straight.
    low.data.normals_split_custom_set(np.repeat(np.array([face.normal for face in low.data.polygons]), 3, axis=0).tolist())
    surface.show("color")
    run("EMIT", "color", 1, SHARP)
    surface.show("made_of")
    run("EMIT", "made_of", 1, SHARP)
    if any(coat.tint for name, coat in surface.COATS.items() if name in bpy.data.materials):
        surface.show("tint")
        run("EMIT", "tint", 1, SHARP)
        surface.show("made_of")
    # The shade of what is small, next to it.
    world.light_settings.distance = 0.06 * scale
    run("AO", "near", samples)
    for thing in fine:
        bpy.data.objects.remove(thing)
    # Now, each one in its place, and all that there is again on the other side or further on, only to be in the way.
    bpy.data.objects.remove(low)
    bpy.ops.object.select_all(action="DESELECT")
    bake.use_selected_to_active = False
    parts = []
    titles = sorted({part["thing"] for part in listed})
    for part in listed:
        places = dict(np.load(work / (part["low"] + ".places.npz")))
        # Each thing far from the others, and what a tear shows from what it is torn from: their places are not those that they have in the game.
        places["moves"] = places["moves"] + [(titles.index(part["thing"]) * 2 + part["torn"]) * apart * 3.0, 0.0, 0.0]
        parts.append((part, np.load(work / part["low"]), places))
    glow = lamp_material()
    groups = {}
    for part, data, places in parts:
        if part["neon"]:
            bright = part["glow"]
            for k in range(len(places["turns"])):
                points = data["points"] @ places["turns"][k].T + places["moves"][k]
                mesh = mesh_of("lamp", points, data["triangles"][:, ::places["flips"][k]])
                mesh.materials.append(glow)
                groups.setdefault("lamps", []).append((thing_of(mesh), bright))
            continue
        for k in range(len(places["turns"])):
            points = data["points"] @ places["turns"][k].T + places["moves"][k]
            normals = data["normals"] @ places["turns"][k].T
            mesh = mesh_of("seen" if k == 0 else "again", points, data["triangles"][:, ::places["flips"][k]], normals, data["uv"])
            mesh.materials.append(material)
            groups.setdefault("seen" if k == 0 else "again", []).append(thing_of(mesh))
    for thing in groups["seen"]:
        thing.select_set(True)
    bpy.context.view_layer.objects.active = groups["seen"][0]
    bpy.ops.object.join()
    if "again" in groups:
        plain = bpy.data.materials.new("plain")
        for thing in groups["again"]:
            thing.data.materials.clear()
            thing.data.materials.append(plain)
    world.light_settings.distance = 0.35 * scale
    run("AO", "far", samples)
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.0
    if "lamps" in groups:
        run("DIFFUSE", "spill", samples * 2, pass_filter={"DIRECT"})
    print("baked in %.0f s" % (time.time() - began))


if __name__ == "__main__":
    main()
