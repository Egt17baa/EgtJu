# Models made with Blender

Scripts that model things in Python with Blender's module (`bpy`), bake their small detail to textures and save what the game
loads. There are no `.blend` files: the scripts are the source, and what they make in `assets/` is ours. Blender is only a tool:
nothing of it goes into the repository or into the game.

    export BLENDER_PYTHON=/path/to/venv/bin/python      # pip install bpy==5.3.1
    python3 tools/blender/build.py vega --size 1024 --samples 8      # a draft
    python3 tools/blender/build.py vega                              # the good one

The other Python needs numpy, scipy, pillow, embreex, meshoptimizer and xatlas. Godot has to be `godot` in the path.

| File | What it is for |
| --- | --- |
| `shapes.py` | The shapes: `loft`, `lathe`, `prism`, `box`, `tube`, `curve`, `ring`, `ball`, `bolt`... `Solid` has `-`, `&`, `\|`, `move`, `turn`, `mirror`. Over a *shell*, a function that gives a shape larger or smaller by some metres: `inlay` (something fitted into it), `gap` and `slab` (cuts between plates), `under` (what is seen at the bottom of them), `bolts` (screws where some lines meet it) and `strokes` (letters). `facets` is what is left between some planes, `plate` a prism with its edges cut. |
| `model.py` | `Model`: parts, the bones that carry them, and their solids with their coats (`COATS`: white, blue, steel, copper, rubber...). `Model(scale, coarse)`: how many times larger than a robot it is, for its screws, its edges and what the light reaches; and how much further the game's surface can be from it. |
| `surface.py` | The coats as materials: rounded edges, chips where it is used, dirt in the corners, uneven shine. |
| `look.py` | A quick picture of the fine model or of some of its parts, in seconds. |
| `sets.py` | What can be built, and where it goes. |
| `build.py` | All the steps, or from one of them on (`--from low`). It runs `model_step.py`, `bake.py` and `save.gd`. |
| `room.py`, `room_model.py` | The pieces that the rooms are built with: see below. What they make is in `made/` and in `assets/vortice/places`. |
| `turntable.gd` | A sheet of the saved mesh from all around, with its levels of detail. |
| `things/` | The models: only these know about a robot, a crate or a door. |
| `things/machinery.py` | What the enemies share: armour over a shell (`pad`), hoses, coils, pistons, hubs, stripes of danger, and what is seen where one is torn (`tears`). |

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
   Several small models can be in one file, a function for each: `scrap.toolbox` is `toolbox()` in `things/scrap.py`.
   `look.py OUT.png scrap.toolbox,scrap.tote --apart 1.5` puts them side by side.
3. Add it to `sets.py`. Things that are seen together can share one set of textures.
4. Its material (`.tres`) and shader: copy `vega.tres` and `src/game/vega.gdshader`. `albedo_map` has in its alpha how much light
   of its own lamps falls there; `orm_map` is shade, roughness and metal; `normal_map` is as Godot wants it.
   A coat with `tint` takes its color from the shader: then the alpha is how much of it, and only then. See `debris.gdshader`.
5. `build.py NAME --size 1024 --samples 8`, then the turntable, then the game. The last one, with neither option.

## What breaks

An enemy is also the pieces it falls apart into. Each part says of which one it is (`piece="wing_l"`), and those with `torn=True`
only exist in them: the edges of the metal, the cables and the bolts that `tears()` puts where two pieces were joined. The pieces wear
the same textures; `pieces` in `sets.py` says where they are saved, with `torn.gdshader`, and in how many triangles. Many of them lie
on the floor at once, with no levels of detail.

A limb is what its shader moves by itself, or tells from the rest (`limb=`, in the fourth value of `CUSTOM0`). The orders of its lights
are in each shader: see `plated.gdshaderinc`.

## The pieces of a room

The reactor, the dock, the hangar and the cargo deck are not one model: they are pieces, modelled in metres, that the layout of the room
places as many times as it needs (`kits.piece()`, in `tools/assetlib/reactor.py`), and its light is baked in their corners by
`tools/import_assets.py`.

1. `things/SET.py` has `PIECES`, and a function for each one that returns a `Piece` of `room_model.py`. All of a set share their
   textures. Their triangles are those of the rough model: no melting, no levels of detail. `SEEN` says from where they are seen, if they
   are always against a wall, so that their backs cost nothing.
2. `look.py OUT.png SET.piece,SET.other --apart 3 --view front`, until they are right.
3. `python3 tools/blender/room.py SET --size 1024 --samples 3`, and then the room: `tools/import_assets.py --only reactor --draft`. The good
   ones, without `--draft` and with 8 samples or more.
4. `res://tools/room_shots.tscn` shows it from the camera of the player, with what each view costs. Judge it there, not in Blender.

What the game moves is a piece with `THING + "name"`: it is a node of its own in the model of the room, for the script of that room.

The light of a room is in the corners of its triangles, and three things show it:

- **Two plates in the same place** shade each other, and both come out black. Where two walls meet, one of them ends.
- **A corner inside a coil or a flange** sees no light, and what is in the open between two of them is made from it. Something turned needs
  its lines beside each coil and halfway, never under it.
- Between coils that are close, a lamp is seen from one corner and not from the next one: the paint looks dirty. `EVEN_LIGHT = True` in the
  layout of the room evens it out (`bake.even_out()`).

## The plaza, the outside of the station and the beach

Their pieces are `things/street.py`, `hull.py`, `cabin.py` and `vessels.py`, made in the same way. Besides:

- **A piece can be of any color**: its coat is `plain`, and `houses.piece(title, matrix, color)` or `tinted()` says which. In a place with two
  lights the color is not in the light of its vertices but chosen from up to 16 (`bake.pack()`), or the shade would leave it grey.
- **`leaves.py OUT`** grows a picture of each plant. With `LEAVES_GROWN=OUT`, and without `assets/vortice/textures/leaves_albedo.webp`,
  the next bake of a place puts them in the sheet, each one as light and as green as `village.py` says.
- **`plaza_life.py` and `beach_life.py`** make what moves there: a mesh for each thing, whose `UV.x` says which part turns, for a shader.
  Nothing grows nor lives on the rock: the story has no life out there, no air, and not one chair but those of the ring. See `beach_life.gd`.
- **A lit window is a `pane()`**, two triangles in front of the rough model: what is behind it gets lost in the levels below.

## Times

With 4 cores that are also doing other things; the robot has 390 solids, 60 parts and 480 000 faces.

| Step | 1K, 8 samples | 2K, 16 samples |
| --- | --- | --- |
| `look.py` of a part | 10 to 30 s | |
| model (both at the same time) | 75 s | the same |
| low | 10 to 20 s | the same |
| bake | 100 s | 8 min |
| save | 12 s | 30 s |

An enemy, at 1K with 8 samples: 40 s, 15 s, 1 to 3 min and 13 s.

Changing a coat or how it is worn: `--from bake --pictures color,made_of`. Changing only how many triangles a part has, or how
large it is in the textures: `--from low`. `--to low` stops there: to see what each part costs.

## Budgets

- Triangles are set by `error`, how far the game's surface can be from the model: 0.9 mm for what the camera sees large, 1.5 mm
  usually, 2 or 3 mm for joints and what is half hidden. `build.py` prints what each part costs: look at it before baking.
- One mesh, one surface, one material: one draw. The shadow is another mesh, `SHADOW` of the triangles.
- What is drawn with a MultiMesh has no levels of detail: `item` saves it in a `MeshLibrary` with its name, and `far` one more, with
  that part of its triangles, to be drawn from afar. `limbs: "box"` gives its shader the place of each point in its box, for dents.
- One set of textures for each set: 1K for the robot, enemies and rooms, 512 for scrap. `test_reactor.gd` sets the most: 1536 a side
  (`MAX_TEXTURE`) and 260 MB for all of `assets/` (`MAX_ASSETS`). From the player's camera 2K looks the same. `share` gives a part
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
- **A part with only `fine` solids has nothing to be baked on.** `model_step.py` says so.
- **Two solids of the same part must not have a face in the same place.** Make one of them end inside the other one.
- **A mirror turns triangles inside out.** `Solid.mirror()` and `twin` take care of it; a matrix by hand does not.
- **Ribs, springs and bellows** are a plain cylinder in the rough model, and ribs in the fine one.
- **The levels of detail of the engine do not look at the textures**: a straight stripe of paint comes out torn from five metres
  on. The first ones are made in `build.py` (`LEVELS`), where sliding the picture or turning a normal counts as much as moving a point; only
  the simpler ones are of the engine.
- **`process/fix_alpha_border` has to be off for `albedo_map`.** Its alpha is light, not what is seen through: where there was none the engine
  thought that nobody would see the color, and smeared the nearest one over it.
- **Blender only looks at the middle of each point of a picture**, whatever the samples: borders of paint were stairs. What is painted and the
  relief are baked `SHARP` times larger and made smaller, with one sample.
- **Flat faces have to be flat without the textures.** Those of the relief are blurred from far, and are for the triangles of the
  first level of detail only: with normals that are smooth around a corner, a box looks like a cushion as soon as it goes away.
  So large faces count for more in the normals, both of the game's triangles and of what is baked on them (`flatten()`), corners of more than 50 degrees are cut, and each level of detail has its own normals
  (`CREASE` in `build.py` and `save.gd`, which have to agree). After a change there, or with a set baked before it: `--from low`.
- **Cut corners are seen as lines if they are where it should be smooth**: give the rough model a round edge there.
- **White that is too white loses all its detail** under the lights of the rooms: not over 0.87.
- **Wear is for a few places.** Seen from the camera of the game, chips all over look like noise. `use` is how much each part has.
- What the rough and the fine model say has to be the same shape. If a part only exists in the fine one, and it sticks out more
  than 2 cm, it is not baked at all.
- **What is written on one side needs a part for each side.** With `twin` it is seen as in a mirror.
- **`RIM` is taken**: Godot's shaders have it, and a constant with that name does not compile. Look for `ERROR` in what the build prints.
