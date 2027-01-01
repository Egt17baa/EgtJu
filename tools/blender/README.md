# Models made with Blender

Scripts that model things in Python with Blender's module (`bpy`), bake their small detail to textures and save what the game
loads. There are no `.blend` files: the scripts are the source, and what they make in `assets/` is ours. Blender is only a tool:
nothing of it goes into the repository or into the game.

    export BLENDER_PYTHON=/path/to/venv/bin/python      # pip install bpy==5.3.1
    python3 tools/blender/build.py vega --size 1024 --samples 8      # a draft
    python3 tools/blender/build.py vega                              # the good one

The other Python needs numpy, scipy, pillow, embreex and xatlas. Godot has to be `godot` in the path.

| File | What it is for |
| --- | --- |
| `shapes.py` | The shapes: `loft`, `lathe`, `prism`, `box`, `tube`, `curve`, `ring`, `ball`, `bolt`... `Solid` has `-`, `&`, `\|`, `move`, `turn`, `mirror`. Over a *shell*, a function that gives a shape larger or smaller by some metres: `inlay` (something fitted into it), `gap` and `slab` (cuts between plates), `under` (what is seen at the bottom of them), `bolts` (screws where some lines meet it) and `strokes` (letters). |
| `model.py` | `Model`: parts, the bones that carry them, and their solids with their coats (`COATS`: white, blue, steel, copper, rubber...). |
| `surface.py` | The coats as materials: rounded edges, chips where it is used, dirt in the corners, uneven shine. |
| `look.py` | A quick picture of the fine model or of some of its parts, in seconds. |
| `sets.py` | What can be built, and where it goes. |
| `build.py` | All the steps, or from one of them on (`--from low`). It runs `model_step.py`, `bake.py` and `save.gd`. |
| `turntable.gd` | A sheet of the saved mesh from all around, with its levels of detail. |
| `things/` | The models: only these know about a robot, a crate or a door. |

## How to add a model

1. Write `things/NAME.py` with `build(only=())`, that returns a `Model`. `things/glove.py` is a short example without a skeleton,
   `things/vega.py` one with it, and `things/nexo.py` one that is small, takes 30 s to build and moves without bones: with
   `"limbs": True` in `sets.py` each part's `limb` gets to its shader in `CUSTOM0`, that turns it. Metres, y up, the front to +z, in the place where its bones or its origin want it.
   - `m.part(name, bone, ...)` starts a part. What is on both sides is modelled once, on +x, with `twin=True`; what repeats, with
     `copies=(again(...), ...)`. They share their textures.
   - `m.add(solid, coat)` is what both models have. `m.fine(lambda: ..., coat)`, only the baked one: screws, letters. In a shape
     that is for both, ask `is_fine()` before cutting what is under half a centimetre.
   - `m.lamp(solid, glow, order)` is a light: it is not baked, it is geometry with its own brightness and order in `UV2`.
2. Look at it with `look.py OUT.png NAME --only part --view back --at 0,1.4,0,0.8` until it is right. This is the fast loop.
3. Add it to `sets.py`. Things that are seen together can share one set of textures.
4. Its material (`.tres`) and shader: copy `vega.tres` and `src/game/vega.gdshader`. `albedo_map` has in its alpha how much light
   of its own lamps falls there; `orm_map` is shade, roughness and metal; `normal_map` is as Godot wants it.
5. `build.py NAME --size 1024 --samples 8`, then the turntable, then the game. The last one, with neither option.

## Times

With 4 cores that are also doing other things; the robot has 390 solids, 60 parts and 480 000 faces.

| Step | 1K, 8 samples | 2K, 16 samples |
| --- | --- | --- |
| `look.py` of a part | 10 to 30 s | |
| model (both at the same time) | 75 s | the same |
| low | 10 to 20 s | the same |
| bake | 100 s | 8 min |
| save | 12 s | 30 s |

Changing a coat or how it is worn: `--from bake --pictures color,made_of`. Changing only how many triangles a part has, or how
large it is in the textures: `--from low`.

## Budgets

- Triangles are set by `error`, how far the game's surface can be from the model: 0.9 mm for what the camera sees large, 1.5 mm
  usually, 2 or 3 mm for joints and what is half hidden. `build.py` prints what each part costs: look at it before baking.
- One mesh, one surface, one material: one draw. The shadow is another mesh, `SHADOW_DETAIL` of the triangles.
- One set of textures for each set: 1K for the robot, enemies and rooms, 512 for scrap. `test_reactor.gd` sets the most: 1536 a side
  (`MAX_TEXTURE`) and 229 MB for all of `assets/` (`MAX_ASSETS`), of which 1.5 MB are left. From the player's camera 2K looks the same. `share` gives a part
  more or less of them. `half` keeps a texture at half its size: shade, roughness and metal rarely need more.

- What a pixel costs, measured with the processor drawing: nearly all of it is reading the compressed `albedo_map`, that a phone does by
  itself. The normal map is not read in low quality (`wear_near` is 0).

## What is seen on a phone

The robot is 130 pixels high there. Judge from the camera of the game, at the size of the phone, and not only from near:

- Large shapes and few colors: a blue shoulder with a white number a hand high is seen; screws and lines of 3 mm are not.
- Light next to dark. White plates need dark joints or blue bands between them.
- One warm accent, at the joints. `EDGE` in the shaders draws the upper edges over a floor of the same color.
- Its lights over white turn all of it to their color. `SPILL` is low for that.

## Mistakes to avoid

- **Cycles starts again for each thing that is baked from.** With 390 of them it took more than ten minutes, and 16 s once they were
  joined in six: `join_fine()` in `bake.py`.
- **A gap that is also cut in the rough model is a ditch full of triangles.** What is under a gap goes through `under()`, so that the
  rough model is nearly flat there and the ditch is baked.
- **A lamp has to be 3 or 4 mm over what is around it.** The rough model has its corners rounded, and a lamp that is lower
  is buried in it: the eyes of the robot were.
- **What is on one side only leaves its shade on the other one too**, if it is over something with `twin`: the textures are the same.
- **Two solids of the same part must not have a face in the same place.** Make one of them end inside the other one.
- **A mirror turns triangles inside out.** `Solid.mirror()` and `twin` take care of it; a matrix by hand does not.
- **Ribs, springs and bellows** are a plain cylinder in the rough model, and ribs in the fine one.
- **Sharp edges between two islands of the textures are seen as lines.** The game's triangles are all smooth, and the baked normals
  make the edges: do not split them by angle.
- **White that is too white loses all its detail** under the lights of the rooms: not over 0.87.
- **Wear is for a few places.** Seen from the camera of the game, chips all over look like noise. `use` is how much each part has.
- What the rough and the fine model say has to be the same shape. If a part only exists in the fine one, and it sticks out more
  than 2 cm, it is not baked at all.
- **What is written on one side needs a part for each side.** With `twin` it is seen as in a mirror.
- **`RIM` is taken**: Godot's shaders have it, and a constant with that name does not compile. Look for `ERROR` in what the build prints.
