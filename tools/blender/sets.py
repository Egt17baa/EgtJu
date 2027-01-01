"""What build.py can make: things that share their textures, that are one picture of each kind for all of them.

textures: where they go, without the end of their names (_albedo.png, _orm.png and _normal.png). size: of each side. half: those
that are kept at half of it. Of each thing, whose model is things/NAME.py:
- mesh, where it is saved, and material;
- shadow: a mesh that is only for its shadow;
- skin, whose binds are the bones that its parts name, or skeleton, a scene that has it, or neither;
- keeps_lamps, if all its levels of detail have all its lights, because they tell something;
- limbs, if its shader moves some of its parts: then CUSTOM0 is where each point is in the model, and which limb it is of."""

SETS = {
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
}
