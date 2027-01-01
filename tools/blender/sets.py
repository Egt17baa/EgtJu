"""What build.py can make: things that share their textures, that are one picture of each kind for all of them.

textures: where they go, without the end of their names (_albedo.png, _orm.png and _normal.png). size: of each side. half: those
that are kept at half of it. Of each thing, whose model is things/NAME.py:
- mesh, where it is saved, and material;
- shadow: a mesh that is only for its shadow;
- skin, whose binds are the bones that its parts name, or skeleton, a scene that has it, or binds, their names in order, or none;
- keeps_lamps, if all its levels of detail have all its lights, because they tell something;
- levels: the parts of its triangles that are left in its first levels of detail, if they are not those of LEVELS, in build.py;
- hides: HIDES of build.py, if it is another one for it: with less, its simpler levels come from nearer;
- pieces, what it breaks into: a MeshLibrary with one for each name that its parts say (see Part), in which triangles are left, more or
  less, but for those of whole, that keep all of theirs;
- limbs, if its shader moves some of its parts: then CUSTOM0 is where each point is in the model, and which limb it is of.
  If it is "box", that place goes from -1 to 1 along each side of what holds it all;
- item, if its mesh is not saved alone but with that name in a MeshLibrary, that is what mesh says;
- far: how many of its triangles are left, from 0 to 1, in one more mesh for when it is far, that is called the same and _far.
  For what is drawn with a MultiMesh, that has no levels of detail: then the first one has none."""

#: From afar, these need more triangles than the boxes to have a clean outline.
ROUND = ("drum_white", "drum_blue", "drum_steel", "gas_bottle", "duct")


def _scrap(size, *names):
    """Pieces of things/scrap.py, that share their textures and their library."""
    path = "assets/vortice/props/scrap_" + size
    return {"textures": path, "size": 1024, "half": ("orm",), "things": {
        "scrap." + name: {"mesh": "res://%s.res" % path, "item": name, "material": "res://%s.tres" % path, "far": 0.62 if name in ROUND else 0.4, "keeps_lamps": True, "limbs": "box"} for name in names}}


CHARACTERS = "res://assets/vortice/characters/"
RED_ROBOT = "res://assets/godot_tps_demo/red_robot.glb"


#: Of the Guardian, that makes its skeleton by itself: its bones, in the order of Guardian.bone_names().
BONES = ["hips", "chest", "head", "arm_l", "arm_r", "leg_l", "leg_r", "cannon_l", "cannon_r", "plate_l", "plate_r", "pack_l", "pack_r",
         *("petal_%d" % i for i in range(7)), "ring", "hatch_l", "hatch_r", "grip_l", "grip_r"]


def enemy(name, size, pieces, **more):
    """One that fights, with textures of its own. pieces: how many triangles there are in all that it breaks into."""
    return {
        "textures": "assets/vortice/characters/" + name,
        "size": size,
        "half": ("orm",),
        "things": {name: {"mesh": CHARACTERS + name + ".res", "material": CHARACTERS + name + ".tres", "shadow": CHARACTERS + name + "_shadow.res",
                          "keeps_lamps": True, "limbs": True,
                          "pieces": {"mesh": CHARACTERS + name + "_pieces.res", "material": CHARACTERS + name + "_wreck.tres", "triangles": pieces}, **more}},
    }


SETS = {
    "generator": {
        "textures": "assets/vortice/props/generator",
        "size": 1024,
        "half": ("orm",),
        "things": {"generator": {"mesh": "res://assets/vortice/props/generator.res", "material": "res://assets/vortice/props/generator.tres",
                                 "shadow": "res://assets/vortice/props/generator_shadow.res", "keeps_lamps": True, "limbs": True}},
    },
    "loads": {"textures": "assets/vortice/props/loads", "size": 1024, "half": ("orm",), "things": {
        "loads." + name: {"mesh": "res://assets/vortice/props/%s.res" % name, "material": "res://assets/vortice/props/loads.tres"}
        for name in ("container", "engine", "stand", "speaker", "door")}},
    "scrap_small": _scrap("small", "toolbox", "instrument", "tote", "drum_white", "drum_blue", "drum_steel", "gas_bottle", "robot_plate", "piston"),
    "scrap_large": _scrap("large", "duct", "switchgear", "motor", "cabinet", "pipework"),
    "vega": {
        "textures": "assets/vortice/characters/vega",
        "size": 1024,
        "half": ("orm",),
        "things": {
            "vega": {"mesh": "res://assets/vortice/characters/vega.res", "material": "res://assets/vortice/characters/vega.tres",
                     "shadow": "res://assets/vortice/characters/vega_shadow.res", "skin": "res://assets/godot_tps_demo/characters/vega_skin.res",
                     "keeps_lamps": True},
            "glove": {"mesh": "res://assets/vortice/characters/gauntlet.res", "material": "res://assets/vortice/characters/gauntlet.tres", "limbs": True},
        },
    },
    "nexo": {
        "textures": "assets/vortice/characters/nexo",
        "size": 512,
        "half": ("orm",),
        "things": {
            "nexo": {"mesh": "res://assets/vortice/characters/nexo.res", "material": "res://assets/vortice/characters/nexo.tres",
                     "keeps_lamps": True, "limbs": True},
        },
    },
    **{name: enemy(name, size, triangles, **more) for name, size, triangles, more in (
        ("sentinel", 1024, 10400, {"skeleton": RED_ROBOT}),
        ("drone", 768, 3600, {"levels": (0.66, 0.46), "hides": 7.5}),
        ("hunter", 736, 3800, {}),
        ("sniper", 768, 2700, {"levels": (0.6, 0.45)}),
        ("escort", 768, 6500, {"skeleton": RED_ROBOT}),
        ("miniboss", 1024, 11000, {"skeleton": RED_ROBOT}),
        ("guardian", 1024, 5000, {"binds": BONES}),
    )},
}
