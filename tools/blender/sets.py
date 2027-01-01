"""What build.py can make: things that share their textures, that are one picture of each kind for all of them.

textures: where they go, without the end of their names (_albedo.png, _orm.png and _normal.png). size: of each side. half: those
that are kept at half of it. Of each thing, whose model is things/NAME.py:
- mesh, where it is saved, and material;
- shadow: a mesh that is only for its shadow;
- skin, whose binds are the bones that its parts name, or skeleton, a scene that has it, or neither;
- keeps_lamps, if all its levels of detail have all its lights, because they tell something;
- limbs, if its shader moves some of its parts: then CUSTOM0 is where each point is in the model, and which limb it is of.
  If it is "box", that place goes from -1 to 1 along each side of what holds it all;
- item, if its mesh is not saved alone but with that name in a MeshLibrary, that is what mesh says;
- far: how many of its triangles are left, from 0 to 1, in one more mesh for when it is far, that is called the same and _far.
  For what is drawn with a MultiMesh, that has no levels of detail: then the first one has none."""

def _scrap(size, *names):
    """Pieces of things/scrap.py, that share their textures and their library."""
    path = "assets/vortice/props/scrap_" + size
    return {"textures": path, "size": 1024, "half": ("orm",), "things": {
        "scrap." + name: {"mesh": "res://%s.res" % path, "item": name, "material": "res://%s.tres" % path, "far": 0.4, "keeps_lamps": True, "limbs": "box"} for name in names}}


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
}
