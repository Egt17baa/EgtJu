#!/usr/bin/env python3
"""Rebuilds assets/ from its sources: takes only what the game uses, and makes it lighter.

    python3 -m pip install numpy pillow scipy embreex fast-simplification meshoptimizer
    git clone https://github.com/godotengine/tps-demo       (at the commit in TPS_COMMIT)
    # and https://quaternius.com/packs/modularscifimegakit.html, unzipped
    python3 tools/import_assets.py --tps PATH --megakit PATH [--only props|characters|audio|LEVEL] [--draft]
    python3 tools/import_assets.py --only debris|wear --downloads PATH
    python3 tools/import_assets.py --only finish --tps PATH       (only the finish of the character's textures)
    python3 tools/import_assets.py --only beach --tps PATH --megakit PATH --downloads PATH

The last two take their sources from the network, from polyhaven.com and ambientcg.com, unless they are
already in the folder of downloads, and check that they are still the same.

It needs ffmpeg too, for the audio.
It writes the models, the reduced textures, the materials, the light baked for each level
and the .import files; Godot does the rest when it opens the project. --draft bakes a
rough light in much less time."""
import argparse
import copy
import shutil
import subprocess
import sys
import time
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from assetlib import (audio, bake, beach, cargo_deck, dock, fetch, finish, gltf, ground, hangar, kits, mesh, outside, paint, play, plaza, reactor,  # noqa: E402
                      scans, surfaces, village, wear, yard)
from assetlib.pieces import BACKING, FLOOR, NEON, THING, loose, tint_of, untinted  # noqa: E402

TPS_URL = "https://github.com/godotengine/tps-demo"
TPS_COMMIT = "a82f15448e9b015440d3bbdf5e10801b260c4e9f"
TPS_SOURCE = f"""Models, textures, animations and sounds of the Godot TPS demo, by Juan Linietsky and Fernando Miguel
Calabró, and its music, by Christian Fernando Perucchi. All of them are under the Creative Commons Attribution
3.0 license (https://creativecommons.org/licenses/by/3.0/).
From {TPS_URL}, commit {TPS_COMMIT}.
Many original Substance Painter materials used to create them were kindly provided by GameTextures.com.

They are not as the authors published them. For Vórtice, tools/import_assets.py picked some pieces, placed them
in another way, simplified, cut and merged them, changed some colors and finishes, reduced the textures, left out the
animations that are not used and computed a new light for the rooms, which is in their vertices and in
floor_light.png, floor_flow.png and surroundings.hdr. Of the red robot, the enemies that walk use its joints and how they
move. What moves the player, in the folder characters, is the joints and the hands that tools/build_characters.py took out
of the robot of the player. No code of the demo is included.

audio/menu_music.ogg is menu/menu_intro_music.ogg as it was published. The other .ogg files are parts of it (menu_*)
and of level/level_music.ogg (level_*), cut on the bar so that they can be repeated, a little quieter and encoded
again. The .wav files are sounds of the door, the red robot and the player: cut, in mono, without what is under
45 Hz and with another volume. The game plays some of them at other speeds and through filters.
"""
KIT_SOURCE = """Pieces and textures of the Modular SciFi MegaKit (standard version) by Quaternius, dedicated to the public domain under
CC0 1.0 (https://creativecommons.org/publicdomain/zero/1.0/).
From https://quaternius.com/packs/modularscifimegakit.html
SHA-256 of the zip: 4ca9acbc7a13e7baa48e24c4853b779889b7ab21587004c36668826e705c8a10

tools/import_assets.py reduced them for Vórtice.
"""
ROOT = Path(__file__).resolve().parent.parent
TPS_OUT = ROOT / "assets/godot_tps_demo"
KIT_OUT = ROOT / "assets/quaternius"
HAVEN_OUT = ROOT / "assets/polyhaven"
SCAN_OUT = ROOT / "assets/ambientcg"
#: What is made by the code of the game.
OWN_OUT = ROOT / "assets/vortice"
DOWNLOADED = "24 December 2026"
HAVEN_SOURCE = """Models and textures of Poly Haven, dedicated to the public domain under CC0 1.0
(https://creativecommons.org/publicdomain/zero/1.0/). See https://polyhaven.com/license
From https://polyhaven.com, the glTF files with textures of 1K, on {date}.

They are not as the authors published them. For Vórtice, tools/import_assets.py picked and joined some pieces,
left them with fewer triangles, erased their labels, numbers and marks, changed their colors and put their
textures together in seven of 1024.

What was taken. The SHA-256 is that of the list of the files, sorted by name, each with its SHA-256, as
sha256sum writes it.

"""
SCAN_SOURCE = """Textures of ambientCG, by Lennart Demes, dedicated to the public domain under CC0 1.0
(https://creativecommons.org/publicdomain/zero/1.0/). See https://docs.ambientcg.com/license/
From https://ambientcg.com, the packages 1K-JPG, on {date}.

wear.png and wear_normal.png are made out of them for Vórtice by tools/import_assets.py: scratches, dirt,
chips of paint and drips, one in each channel, and their relief.

What was taken, with the SHA-256 of each zip:

"""
GROUND_SOURCE = """
For the ground of the rock, on 27 December 2026. Its two textures are regolith and crag, in the folder textures: gray and without
their large stains, to be colored by the game. The stones have fewer triangles and wear crag instead of their own textures.

"""
CC0 = """CC0 1.0 Universal (CC0 1.0) Public Domain Dedication

The person who associated a work with this deed has dedicated the work to the public domain by waiving all of his
or her rights to the work worldwide under copyright law, including all related and neighboring rights, to the
extent allowed by law. You can copy, modify, distribute and perform the work, even for commercial purposes, all
without asking permission.

The full text is at https://creativecommons.org/publicdomain/zero/1.0/legalcode
"""
#: SHA-256 of what was downloaded, by its name at the source.
SUMS = {
    "metal_toolbox": "e87a2425164ee2dfc2c0df117f168a711dca22f2a6fe54f7b914a6b887820b89",
    "vintage_spacecraft_instrument": "71957eba4f6fcd1382f666b8af27f77a2f4b991ed1288ebc9d0ace14c61a6df1",
    "industrial_pastic_container": "a7e0941a28125dc123f96d56813b642179f00497ceefd988f34fce42f01e7acf",
    "Barrel_01": "684b643da406f2022374bcfd9059829cdb19c935eb831a4132ff0f12d49ed332",
    "Barrel_02": "8eb27813c2f1d79a71ee9b1daa77d5e64086c8177601d58d1586e7d3d507745a",
    "barrel_03": "0355ba8103a391828a381e857dc231e729419aae604008e3e2ce05c8f3621065",
    "small_lpg_tank": "116c5e67f78a41d16d5877bebcb011e7d6b6bc5ae558fdbb4b0c2e1719c7c516",
    "utility_box_01": "40d1222351b96d0b58452ab26d72d87a17e055db30fa0a30862e323f93c3468f",
    "utility_box_02": "febf90489384c7d3a4f449aebf7ec1bf9b508a6849aa5984dad6a14c2a20945d",
    "portable_generator": "2f5655cd78d6d501469922a41f159a9db9cdafdb5f903a4a0f03c81059a76b57",
    "modular_airduct_circular_01": "44a35bc83524e4d9c4c7b470d05469e40d8ac849d818ba62660f03e5e3efe7cc",
    "modular_industrial_pipes_01": "b8f0e8adb216623f7c6b2c1f6ee6ea24ff48c34b7a46613802b84a3c22965164",
    "Fingerprints002": "7fe5718d9cf635479e3220aed0bcedc2c1cbd71a40f20ae0c206b24d8b081497",
    "PaintedMetal001": "3e766388832357cdb472102368ef4a237c7ce38a540eec7eb415869c7825d0db",
    "PaintedMetal002": "9ab8bf4f8b9246e075804f582ad2da9d6a10188f78e749bd0d078e1c17e39154",
    "PaintedMetal006": "2d142c777379f913d2b819dd33fb8b6999f5ec06dff9aeb1d0557c26c836554d",
    "Scratches002": "4b20f9a08798c00fc01787c176a28de06896a77c5cf2ad7f3093a4fd18ab1091",
    "SurfaceImperfections003": "9b3e0a617c6514da0bb3fd41e3be0a46a4261badad1d5b6d66e8a8594777df5d",
    "moon_dusted_05": "b1abc5539b9491fc86ad0edbf168cb03ba73c8f0a3e1dfba2a63af76f460f3ee",
    "rock_face_03": "d0c613f21f74c604d7e95141aa6c7d30db08534c146c05f8225edc2398eaca25",
    "moon_rock_01": "a9fadbf7826d843ea41f19a90195f0ad4c000e95024743ae344a5c54f5160885",
    "moon_rock_02": "64d4f0bdeb947b366c05bd57989445416257f8f57ac6f03cfb8622d85058c2d2",
    "moon_rock_03": "0f4fc904d8e93f225c18300e5d9fc3fdd058644c21fdd9cf3bd35d171665d37c",
    "moon_rock_04": "9149b8ba11a108ff15c84b0b15ca371c1b0443043610ce06cbecd790258240d9",
    "moon_rock_05": "f17b4c0751be779ea0d6a5bffce221e1da1c6fd6ed0bc2c80a62324163a5c955",
    "moon_rock_06": "f64c3ccba06cbc610e14e74ee453d494d7179b1d4e7bb2f894079f033fce4f7b",
    "SurfaceImperfections015": "c5e80884a2dbfa155b86aded24444dac186215f477161d1fde1ca305308f6a74",
}

PLAYER_ANIMATIONS = ("Idle-cycle", "Idlecombat-cycle", "running_nogun-cycle", "running_gun-cycle", "walking_nogun-cycle",
                     "strafe_left-cycle", "strafe_right-cycle", "strafe_front-cycle", "strafe_back-cycle",
                     "Cannon_Charge", "Cannon_Charge-cycle", "flinch1", "flinch2", "flinch_heavy",
                     "jump_1_up", "jump_3_midair-cycle", "jump_4_falling-cycle", "jump_5_hardlanding",
                     "AIM-Center", "AIM-Down", "AIM-Up", "lean_left-cycle", "lean_right-cycle")
ROBOT_ANIMATIONS = ("Idle-cycle", "Idle-Eyes", "Walk-cycle", "TurnLeft-cycle", "TurnRight-cycle", "Damage_heavy",
                    "Damage_take1", "Damage_take2", "Cannon_Fire_Recoil", "Cannon-D", "Cannon-L", "Cannon-N",
                    "Cannon-R", "Cannon-U")
#: What can be lifted and is a piece of a robot: the name in props.glb, and the file and the node of the
#: demo. The rest of the debris comes from tools/assetlib/scans.py.
PROPS = {"robot_plate": ("enemies/red_robot/parts/part_shield.glb", "EvilRoboShield")}
#: Triangles left in it, and in its other version, "_far", for what is far from the camera.
PROP_TRIANGLES, FAR_TRIANGLES = 260, 110
PALETTE_SIZE = 32


def palette_size(names):
    """Colours in the palette of a level: twice as many for the ones that need more."""
    return PALETTE_SIZE if len(names) <= PALETTE_SIZE else PALETTE_SIZE * 2
#: Places of the camera of the game from where what can be seen is decided.
EYES = 500
#: Textures whose red becomes teal.
COOLER = (("tile_tech_panels_color", "albedo"), ("container2", "albedo"), ("MI_Trim_01", "emission"))
#: Of things that are small, plain or seen from afar: half of the size is enough for how they shine.
PLAIN = ("scifi_car", "container2", "container3", "container4", "mid_cargo_box", "door", "door_reactor", "column",
         "train_texture", "trim_misc_2", "trim_emission_lights", "reactor_emitter", "reactor_cylinder", "tile_rivet_panels",
         "tile_tech_panels_color", "set_asphalt", "tile_painted_gun_metal", "tile_default_metal", "trim_misc_1",
         "tile_tech_panels", "MI_Trim_02", "MI_Trim_03")
#: Their small pieces close the big ones: without them, a hole would be seen.
WHOLE = ("reactor_cylinder",)
#: The levels, and the models of the demo that each one is made of.
LEVELS = {"reactor": (reactor, ("core", "props", "megakit")), "cargo_deck": (cargo_deck, ("structure", "props")),
          "dock": (dock, ("structure", "props", "megakit")),
          "outside": (outside, ("structure", "props")), "hangar": (hangar, ("props",)),
          "plaza": (plaza, ()), "yard": (yard, ()), "beach": (beach, ("stones",))}


def log(text):
    print(f"[{time.process_time():6.1f}s] {text}", flush=True)


def res(path):
    return "res://" + str(path.relative_to(ROOT))


class Library:
    """The materials of all the sources, and which files each one needs."""

    def __init__(self, tps, megakit):
        self.tps, self.megakit = tps, megakit
        self.all = surfaces.read_tps_surfaces(tps)
        self.all.update(surfaces.read_megakit_surfaces(megakit))
        light = surfaces.Surface("floor_light")
        light.color, light.glow, light.energy, light.power = (0.3, 0.5, 0.55), (0.2, 0.85, 1.0), 1.7, 1.5
        self.all["floor_light"] = light
        solar = surfaces.Surface("solar_panel")
        for kind in ("albedo", "orm", "normal"):
            setattr(solar, kind, getattr(self.all["tile_tech_panels"], kind))
        solar.tint, solar.metallic, solar.roughness = (0.22, 0.5, 1.25), 0.3, 0.45
        self.all["solar_panel"] = solar
        neon = surfaces.Surface(NEON)
        # Of the whole channel, of which the tube is a third.
        neon.color, neon.glow, neon.energy, neon.power = (0.05, 0.06, 0.08), (0.1, 0.78, 1.0), 1.4, 1.2
        self.all[NEON] = neon
        self.all.update(paint.surfaces(OWN_OUT / "textures"))
        self.all.update(ground.surfaces(HAVEN_OUT / "textures"))
        self.all.update(village.surfaces(OWN_OUT / "textures"))
        self.all.update(kits.surfaces(OWN_OUT / "places"))
        self._adjust()

    def _adjust(self):
        """What changes from the demo, so that it reads well with this light."""
        tune = {"flat_emitter_blue": dict(energy=3.0, power=16.0), "flat_emitter_orange": dict(energy=1.8, power=2.0),
                "flat_emitter_white": dict(energy=2.4, power=2.0),
                "flat_emitter_powerful_white": dict(energy=2.6, power=9.0),
                "trim_emission_lights": dict(energy=1.8, power=4.0), "reactor_cylinder": dict(energy=2.6, power=2.5),
                "tile_steel": dict(metallic=0.75, roughness=0.42, color=(0.62, 0.64, 0.68)),
                "tile_anti_slip_metal": dict(metallic=0.6),
                "flat_emitter_red": dict(glow=(1.0, 0.08, 0.03), energy=1.5),
                "door_reactor": dict(energy=2.0), "MI_Trim_01": dict(energy=1.5),
                # The walls of the demo are olive; less yellow, the orange of the core stands out.
                "tile_painted_gun_metal": dict(tint=(0.84, 0.95, 1.0)), "trim_misc_1": dict(tint=(0.88, 0.96, 1.0)),
                "trim_misc_2": dict(tint=(0.88, 0.96, 1.0)), "tile_tech_panels": dict(tint=(0.86, 0.95, 1.0)),
                "tile_default_metal": dict(tint=(0.86, 0.95, 1.0)),
                "tile_simple_floor": dict(tint=(0.57, 0.63, 0.71), metallic=0.55, roughness=0.8),
                "tile_scifi_floor_panel": dict(tint=(0.75, 0.86, 1.0)),
                "MI_Trim_02": dict(tint=(0.72, 0.93, 0.95)),
                # Flat colors, the ones of a toy: here they have been used for years.
                "mid_cargo_box": dict(faded=0.5, used=1.8),
                "container2": dict(faded=0.3, used=1.4), "container3": dict(faded=0.3, used=1.4),
                "container4": dict(faded=0.3, used=1.4), "tile_tech_panels_color": dict(faded=0.35),
                "set_asphalt": dict(tint=(1.32, 1.6, 2.1)),
                "trim_pipes": dict(color=(0.16, 0.15, 0.17), metallic=0.4, roughness=0.45),
                "tile_black_plastic": dict(color=(0.12, 0.125, 0.16), roughness=0.4),
                "tile_glass": dict(energy=1.0, metallic=0.2, color=(0.35, 0.45, 0.5))}
        for name, values in tune.items():
            for field, value in values.items():
                setattr(self.all[name], field, value)

    def restyled(self, layout):
        """The same, with what a level changes in the materials that all share, and with its own ones."""
        result = copy.copy(self)
        result.all = dict(self.all)
        changes = {name: (name, values) for name, values in getattr(layout, "RESTYLED", {}).items()}
        for name, (base, values) in (changes | getattr(layout, "OWN", {})).items():
            result.all[name] = copy.copy(self.all[base])
            for field, value in values.items():
                setattr(result.all[name], field, value)
        return result

    def out(self, surface):
        if surface.name in paint.SHEET_OF or surface.name in village.MATERIALS:
            return OWN_OUT
        return KIT_OUT if surface.name.startswith("MI_") else TPS_OUT

    def textures(self, surface, size=1024):
        """Writes the textures of a material and returns their res:// paths."""
        files = {}
        if surface.name in ground.MATERIALS:
            return {kind: res(getattr(surface, kind)) for kind in ground.KINDS}
        if surface.name in kits.SETS:
            return {kind: res(getattr(surface, kind)) for kind in ("albedo", "orm", "normal")}
        for kind in ("albedo", "orm", "normal", "emission"):
            source = getattr(surface, kind)
            if source is None:
                continue
            target = self.out(surface) / "textures" / (source.stem.lower() + (".webp" if source.suffix == ".webp" else ".png"))
            if not target.exists():
                surfaces.save_texture(source, target, size // 2 if kind == "orm" and surface.name in PLAIN else size, normal=kind == "normal",
                                      cooler=(surface.name, kind) in COOLER)
            files[kind] = res(target)
        return files


def save_palette(names, library, folder):
    wide = palette_size(names)
    rows = {"albedo": np.zeros((4, wide, 3)), "orm": np.ones((4, wide, 3)), "emission": np.zeros((4, wide, 3))}
    for index, name in enumerate(names):
        surface = library.all[name.replace(FLOOR, "")]
        rows["albedo"][:, index] = surface.color
        rows["orm"][:, index] = (1.0, surface.roughness, surface.metallic)
        # Up to an energy of 4, in the square root to keep the dim ones.
        rows["emission"][:, index] = np.array(surface.glow) * min(surface.energy / 4.0, 1.0) ** (1 / 2.2)
    files = {}
    for kind, pixels in rows.items():
        path = folder / f"palette_{kind}.png"
        Image.fromarray(np.round(np.clip(pixels, 0, 1) * 255).astype(np.uint8)).save(path)
        surfaces.texture_import(path, compressed=False, mipmaps=False)
        files[kind] = res(path)
    flat = surfaces.Surface("flat")
    flat.metallic, flat.energy, flat.emission = 1.0, 4.0, True
    return flat, files


def build_level(name, layout, library, sources, draft):
    folder = TPS_OUT / name
    folder.mkdir(parents=True, exist_ok=True)
    rng = np.random.default_rng(11)
    library = library.restyled(layout)
    parts = mesh.merge(layout.compose(*sources))
    log(f"{name}: {sum(len(p.tris) for p in parts)} triangles")
    # What the game moves hides nothing, and is always there; and the leaves. If it is there from the start, it throws
    # its shadow. All the things are, in a layout that says nothing about it.
    loose_ones = lambda part: part.material.startswith(village.LEAVES) or THING in part.material
    stays = getattr(layout, "FROM_THE_START", {thing_of(p) for p in parts})
    comes = getattr(layout, "IN_THE_STORY", ())
    corners = np.concatenate([p.p[p.tris] for p in parts if not loose_ones(p)])
    solids, eyes = layout.solids(*sources), layout.eyes()
    feet = play.places(layout, solids, 6000, rng)
    if len(feet):
        shoulder, back = play.views(feet, rng)
        blocker = play.camera_blockers([p for p in parts if not p.material.startswith(NEON) and not loose_ones(p)], solids, shoulder, back)
        surfaces.save_shape(blocker, folder / "blocker.tres")
        log(f"{name}: {len(blocker.tris)} triangles stop the camera")
        cameras = play.camera_eyes(bake.Tracer(np.concatenate([blocker.p[blocker.tris], play.box_triangles(solids)])), shoulder, back)
        eyes = np.concatenate([eyes, cameras[:EYES]])
    seen = bake.visible_triangles(corners, eyes, rng, samples=2 if draft else 5)
    kept, start = [], 0
    for part in parts:
        if loose_ones(part):
            kept.append(part if part.material.startswith(village.LEAVES) else mesh.weld(mesh.split(part, layout.edge_limit)))
            continue
        mask = seen[start:start + len(part.tris)]
        start += len(part.tris)
        if getattr(layout, "KEEPS_FLOOR", False) and part.material.endswith(FLOOR):
            kept.append(mesh.weld(part))
            continue
        if part.material.endswith(BACKING):
            # Seen only through the narrowest joints, which no sample may have found.
            part.material = part.material.replace(BACKING, "")
            kept.append(part)
            continue
        if mask.any():
            kept.append(mesh.weld(mesh.split(part.keep(mask), layout.edge_limit)))
    parts = mesh.merge([p for p in kept if len(p.tris)])
    log(f"{name}: {seen.sum()} can be seen, {sum(len(p.tris) for p in parts)} once split for the light")

    # Vertices in the same place and facing the same way share the light.
    points = np.concatenate([p.p for p in parts])
    normals = np.concatenate([p.n for p in parts])
    tris = np.concatenate([p.tris + o for p, o in zip(parts, np.cumsum([0] + [len(p.p) for p in parts[:-1]]))])
    _, first, where = np.unique(np.concatenate([np.round(points, 2), np.round(normals, 1)], 1) + 0.0, axis=0,
                                return_index=True, return_inverse=True)
    where = where.reshape(-1)
    plain = lambda material: library.all[plain_name(material)]
    albedo = np.concatenate([np.tile(np.clip(plain(p.material).mean_albedo() * tint_of(p.material) * 1.5 + 0.03, 0, 0.8), (len(p.tris), 1))
                             for p in parts])
    lengths = [len(p.tris) for p in parts]
    absent = lambda shown: np.repeat([thing_of(p) not in (*shown, "") for p in parts], lengths)
    shades, thin = points[tris], np.repeat([p.material.startswith(village.LEAVES) for p in parts], lengths)
    # Between the leaves some light goes through.
    shades[thin] = shades[thin].mean(1, keepdims=True) + (shades[thin] - shades[thin].mean(1, keepdims=True)) * 0.84
    thin = thin if thin.any() else None
    lights = []
    # Some places have two lights, and go from one to the other.
    for day in (False, True) if getattr(layout, "HAS_DAY", False) else (None,):
        state, suffix = () if day is None else (day,), "_day" if day else ""
        lamps = layout.emitters([p for p in parts if thing_of(p) in (*stays, "")], {plain_name(p.material): plain(p.material) for p in parts}, *state)
        light, flow, tracer, look_up = bake.bake(shades, points[first], normals[first], where[tris], albedo, lamps,
                                                 bounces=2 if draft else 4, samples=48 if draft else 144, log=log, absent=absent(stays), thin=thin)
        save_floor(folder, layout, tracer, look_up, lamps, draft, suffix=suffix)
        if comes:
            # The same floor as the story has it, and what is only there with the shadows of its own.
            other = bake.Tracer(bake.without(shades, absent(comes)), thin)
            if hasattr(layout, "story_lamps"):
                layout.story_lamps(lamps)
            save_floor(folder, layout, other, look_up, lamps, draft, "story_", suffix)
            own = np.unique(where[tris[np.repeat([thing_of(p) in comes and thing_of(p) not in stays for p in parts], lengths)]])
            light[own], flow[own] = bake.light_again(other, points[first][own], normals[first][own], look_up, lamps, 48 if draft else 144)
            log(f"{name}: light of what the story has")
        save_panorama(folder, layout, parts, plain, tracer, look_up, state, suffix)
        light, flow = light[where], flow[where]
        if hasattr(layout, "tone"):
            light = light * layout.tone(points, normals, np.repeat([plain_name(p.material) for p in parts], [len(p.p) for p in parts]))
        if day is None:
            light = light * np.concatenate([np.tile(tint_of(p.material), (len(p.p), 1)) for p in parts])
        length = np.linalg.norm(flow, axis=1)
        lights.append((bake.encode_light(light, length), bake.encode_direction(flow / (length[:, None] + 1e-9))))
    baked = {"color": lights[0][0], "uv2": lights[0][1]}
    if len(lights) > 1:
        own = [tuple(tint_of(p.material)) for p in parts]
        paints = [(1.0, 1.0, 1.0), *sorted({*own} - {(1.0, 1.0, 1.0)})]
        if len(paints) > bake.PAINTS:
            sys.exit(f"{name}: {len(paints)} colors, and there is only room for {bake.PAINTS}")
        # With two lights, the color is not in them but on its own: in the shade, the light that is added everywhere would take it away.
        baked["uv3"] = bake.pack(*lights[1], np.repeat([paints.index(color) for color in own], [len(p.p) for p in parts]))
    else:
        paints = None
    extras, start = {}, 0
    for part in parts:
        extras[part.material] = part, {kind: values[start:start + len(part.p)] for kind, values in baked.items()}
        start += len(part.p)
    save_room(name, folder, extras, library, solids, getattr(layout, "left_out", None), layout.marks() if hasattr(layout, "marks") else None,
              getattr(layout, "PACKED", False), paints, getattr(layout, "FEW", 2500))


def thing_of(part):
    """The name of the thing that a part belongs to, if it does."""
    return part.material.partition(THING)[2]


def plain_name(material):
    """Of a material, without what is said behind about the part that has it."""
    return material.split("@")[0]


def save_room(name, folder, extras, library, solids, left_out=None, marks=None, packed=False, paints=None, few=2500):
    """The model, by material and by quarter of the room, so that what is behind is not drawn.
    left_out: says which triangles of a part the low quality does without, besides the small things.
    marks: points that the game reads, by name. packed: see gltf.Writer. paints: see bake.pack().
    few: with less triangles than these, a material is not divided."""
    names = sorted({untinted(m).split(THING)[0] for m in extras if library.all[plain_name(m)].is_flat and m != NEON})
    flat, flat_files = save_palette(names, library, folder)
    has_two = any("uv3" in light for _, light in extras.values())
    writer, groups, things, materials = gltf.Writer(small=has_two or packed), {}, {}, {}
    for material, (part, light) in extras.items():
        material, _, thing = untinted(material).partition(THING)
        if material in names:
            uv = np.tile([(names.index(material) + 0.5) / palette_size(names), 0.5], (len(part.p), 1))
            part, material = gltf.Part("", part.p, part.n, uv, part.tris), "flat" + (FLOOR if material.endswith(FLOOR) else "")
        (things.setdefault(thing, {}) if thing else groups).setdefault(material, []).append((part, light))

    def joined(material, pieces):
        whole = mesh.merge([gltf.Part(material, p.p, p.n, p.uv, p.tris) for p, _ in pieces])[0]
        return whole, {kind: np.concatenate([light[kind] for _, light in pieces]) for kind in pieces[0][1]}

    for material in sorted({*groups, *(material for own in things.values() for material in own)}):
        base = material.replace(FLOOR, "")
        surface, files = (flat, flat_files) if base == "flat" else (library.all[base], None)
        clean = material.replace(FLOOR, "_floor").lower()
        target = folder / "materials" / f"{clean}.tres"
        if material == NEON:
            surfaces.save_neon_material(target)
        elif material == village.LEAVES:
            surfaces.save_leaves_material(library.textures(surface), target)
        else:
            files = files or library.textures(surface)
            is_floor = material.endswith(FLOOR)
            surfaces.save_room_material(surface, files, target, is_floor, None if is_floor else paints)
        materials[clean] = res(target)
        if material not in groups:
            continue
        whole, light = joined(material, groups[material])
        centers = whole.centers()
        small = play.is_detail(whole) & (not material.endswith(FLOOR)) & (not base.startswith("flat")) \
            & (base not in (*WHOLE, NEON, village.LEAVES))
        if left_out is not None:
            small |= left_out(whole)
        quarter = (centers[:, 0] > 0) * 1 + (centers[:, 2] > 0) * 2
        # Few triangles are not worth more draw calls.
        if len(whole.tris) < few:
            quarter[:] = 0
        sizes = np.bincount(quarter, minlength=4)
        quarter[sizes[quarter] < 100] = sizes.argmax()
        quarter[small if small.sum() > 300 else small & False] = 9
        for index in np.unique(quarter):
            used, tris = np.unique(whole.tris[quarter == index], return_inverse=True)
            piece = gltf.Part(clean, whole.p[used], whole.n[used], whole.uv[used], tris.reshape(-1, 3))
            writer.add_mesh(f"{clean}_detail" if index == 9 else f"{clean}_{index}", [(piece, {kind: values[used] for kind, values in light.items()})])
    for thing, own in sorted(things.items()):
        writer.add_mesh(thing, [joined(material.replace(FLOOR, "_floor").lower(), pieces) for material, pieces in sorted(own.items())])
    calls = len(writer.json["nodes"])
    for index, (place, size) in enumerate(solids):
        writer.add_box(f"solid_{index}", place, size)
    for title, at in (marks or {}).items():
        writer.add_box(title, gltf.translation(*at), (1.0, 1.0, 1.0))
    path = folder / f"{name}.glb"
    writer.save(path)
    surfaces.model_import(path, materials, lods=False)
    log(f"{name}: {path.stat().st_size / 1e6:.1f} MB, {calls} draw calls")


def save_floor(folder, layout, tracer, look_up, lamps, draft, prefix="", suffix=""):
    """The light of the floor, seen from above, with more detail than its vertices allow."""
    size, coarse = (512, 128) if draft else (1024, 256)

    def grid(count):
        steps = (np.arange(count) + 0.5) / count * 2 * layout.FLOOR_HALF - layout.FLOOR_HALF
        x, z = np.meshgrid(steps, steps)
        points = np.stack([x.ravel(), np.full(count * count, 0.02), z.ravel()], 1)
        return points, np.tile([0.0, 1.0, 0.0], (count * count, 1))

    points, up = grid(size)
    points_seen = points
    direct, flow = bake.direct_light(tracer, points, up, lamps, np.random.default_rng(7))
    points, up = grid(coarse)
    bounced, bounced_flow, inside = bake.bounced_light(tracer, points, up, look_up, 64 if draft else 256)
    bounced, bounced_flow = bake.fill_grid(bounced, bounced_flow, inside > 0.3, coarse)
    grow = lambda values: np.stack([np.asarray(Image.fromarray(values[:, i].reshape(coarse, coarse).astype(np.float32))
                                               .resize((size, size), Image.BICUBIC)).ravel() for i in range(3)], 1)
    light = np.clip(direct + grow(bounced), 0, None)
    if hasattr(layout, "floor_tone"):
        light = light * layout.floor_tone(points_seen)
    # Where people walk, and where nobody does: a floor of one stone has no other way to say it.
    worn = getattr(layout, "worn", None)
    flow = (flow + grow(bounced_flow)) / np.maximum(light.sum(1, keepdims=True), 1e-6)
    pixels = bake.encode_light(light * worn(points_seen) if worn else light, np.linalg.norm(flow, axis=1))[:, :3].astype(np.uint8).reshape(size, size, 3)
    Image.fromarray(pixels).save(folder / f"{prefix}floor_light{suffix}.png", optimize=True)
    # The floor looks up: x and z are enough, and their length says how one-sided the light is.
    slope = np.round((flow * 0.5 + 0.5) * 255).clip(0, 255).astype(np.uint8).reshape(size, size, 3)
    Image.fromarray(slope).resize((coarse, coarse), Image.BOX).save(folder / f"{prefix}floor_flow{suffix}.png", optimize=True)
    for name in ("floor_light", "floor_flow"):
        surfaces.texture_import(folder / f"{prefix}{name}{suffix}.png", compressed=False)
    log("light of the floor")


def save_panorama(folder, layout, parts, plain, tracer, look_up, state=(), suffix=""):
    """What surrounds the center of the room: it lights what moves, and the metals reflect it. state: if it is by day,
    in a place with two lights."""
    height, width = 256, 512
    v, u = np.mgrid[0:height, 0:width]
    pitch = np.pi / 2 - (v.ravel() + 0.5) / height * np.pi
    yaw = (u.ravel() + 0.5) / width * 2 * np.pi
    directions = np.stack([-np.sin(yaw) * np.cos(pitch), np.sin(pitch), np.cos(yaw) * np.cos(pitch)], 1)
    eye = np.array(layout.PANORAMA_EYE, float)
    found = tracer.hit(np.tile(eye, (len(directions), 1)), directions)
    triangle, hits = found["primID"], np.flatnonzero(found["primID"] >= 0)
    colors = np.zeros((len(directions), 3))
    colors[hits] = look_up(triangle[hits], found["u"][hits], found["v"][hits])
    owner = np.repeat(np.arange(len(parts)), [len(p.tris) for p in parts])
    uv = np.concatenate([p.uv[p.tris] for p in parts])[triangle[hits]]
    bary = np.stack([1 - found["u"] - found["v"], found["u"], found["v"]], 1)[hits]
    uv = (uv * bary[:, :, None]).sum(1)
    for index, part in enumerate(parts):
        mine, surface = owner[triangle[hits]] == index, plain(part.material)
        if any(state):
            # The lamps are out.
            continue
        if surface.emission:
            colors[hits[mine]] += surface.sample("emission", uv[mine]) * surface.energy * 1.5
        elif any(surface.glow):
            colors[hits[mine]] += np.array(surface.glow) ** 2.2 * surface.energy * 1.5
    colors += layout.seen_outside(eye, directions, np.where(triangle >= 0, found["tfar"], 1e9), *state)
    bake.write_hdr(folder / f"surroundings{suffix}.hdr", colors.reshape(height, width, 3))
    surfaces.texture_import(folder / f"surroundings{suffix}.hdr", compressed=False)
    log("surroundings")


def build_props(library):
    library.all["EvilRobo"] = robot_surface(library.tps)
    models, wanted = {}, {}
    for name, (path, node) in PROPS.items():
        models[name] = models[f"{name}_far"] = loose(gltf.Source(library.tps / path), (node,))
        wanted[name], wanted[f"{name}_far"] = PROP_TRIANGLES, FAR_TRIANGLES
    save_loose("props", models, library, wanted)


def build_debris(downloads):
    """Real things, scanned or modelled after them, by the artists of Poly Haven."""
    sources, sums = scans.read(downloads / "polyhaven", SUMS)
    writer, names = gltf.Writer(), set()
    for name, parts in scans.models(sources, log).items():
        writer.add_mesh(name, [(part, None) for part in parts])
        names |= {part.material for part in parts}
    materials = {}
    for (name, kind), pixels in scans.atlases(downloads / "polyhaven", sources).items():
        path = HAVEN_OUT / "textures" / f"{name}_{kind}.jpg"
        path.parent.mkdir(parents=True, exist_ok=True)
        Image.fromarray(pixels).save(path, quality=92, subsampling=0, optimize=True)
        surfaces.texture_import(path, compressed=True, normal=kind == "normal", limit=scans.ATLAS)
    for name in sorted(names):
        surface = surfaces.Surface(name)
        surface.metallic = 1.0
        target = HAVEN_OUT / "materials" / f"{name}.tres"
        files = {kind: res(HAVEN_OUT / "textures" / f"{name}_{kind}.jpg") for kind in scans.KINDS}
        surfaces.save_standard_material(surface, files, target)
        materials[name] = res(target)
    path = HAVEN_OUT / "debris.glb"
    writer.save(path)
    surfaces.model_import(path, materials, lods=False)
    log(f"debris: {path.stat().st_size / 1e6:.1f} MB")
    save_haven_source()


def save_haven_source():
    def rows(titles, authors):
        return "\n".join(f"- {titles[name]}, by {authors[name]}\n  https://polyhaven.com/a/{name}\n  SHA-256: {SUMS[name]}" for name in titles) + "\n"

    scanned = {name: scans.SOURCES[name]["author"] for name in scans.SOURCES if "/" not in name}
    (HAVEN_OUT / "SOURCE.txt").write_text(HAVEN_SOURCE.format(date=DOWNLOADED) + rows({name: scans.TITLES[name] for name in scanned}, scanned)
                                          + GROUND_SOURCE + rows(ground.TITLES, ground.AUTHORS))
    (HAVEN_OUT / "LICENSE").write_text(CC0)


def read_stones(downloads):
    """The ground and the stones of Poly Haven: writes the textures, and returns the shapes."""
    for name in ground.TITLES:
        fetch.polyhaven(downloads, name, SUMS[name])
    ground.textures(downloads, HAVEN_OUT / "textures")
    save_haven_source()
    return ground.stones(downloads)


def build_wear(downloads):
    """Scratches, dirt and chipped paint for everything, from the surfaces of ambientCG."""
    folders, rows = {}, []
    for name in wear.SOURCES:
        folders[name], found = fetch.ambientcg(downloads / "ambientcg", name, SUMS.get(name))
        rows.append(f"- {name}\n  https://ambientcg.com/a/{name}\n  SHA-256: {found}")
    SCAN_OUT.mkdir(parents=True, exist_ok=True)
    for name, picture in zip(("wear", "wear_normal"), wear.build(folders)):
        picture.save(SCAN_OUT / f"{name}.png", optimize=True)
        surfaces.texture_import(SCAN_OUT / f"{name}.png", compressed=True, normal=name == "wear_normal")
    (SCAN_OUT / "SOURCE.txt").write_text(SCAN_SOURCE.format(date=DOWNLOADED) + "\n".join(rows) + "\n")
    (SCAN_OUT / "LICENSE").write_text(CC0)
    log("wear")


def save_loose(title, models, library, wanted):
    """A model with a mesh for each thing that the game moves. wanted: the most triangles of each one."""
    writer, used = gltf.Writer(), set()
    for name, pieces in models.items():
        whole = mesh.merge(pieces)
        parts = mesh.reduced(whole, wanted.get(name))
        log(f"{name}: {mesh.triangles(whole)} triangles, now {mesh.triangles(parts)}")
        writer.add_mesh(name, [(mesh.weld(part), None) for part in parts])
        used |= {part.material for part in parts}
    path = TPS_OUT / f"{title}.glb"
    writer.save(path)
    surfaces.model_import(path, {name: standard(library, name) for name in used})
    log(f"{title}: {path.stat().st_size / 1e6:.1f} MB")


def robot_surface(tps):
    return character_surface("EvilRobo", tps / "enemies/red_robot/textures", "red_robot")


def character_surface(material, textures, prefix):
    surface = surfaces.Surface(material)
    for kind in ("albedo", "orm", "normal"):
        setattr(surface, kind, textures / f"{prefix}_{kind}.png")
    surface.emission = next(textures.glob(f"{prefix}_emissi*.png"))
    surface.metallic, surface.energy = 0.5, 3.0
    return surface


def finish_player(tps):
    """Over the textures of the character, a finer finish: see assetlib/finish.py."""
    pictures = finish.character(tps / "player/textures", "player_robot",
                                SCAN_OUT / "wear.png", SCAN_OUT / "wear_normal.png")
    for kind, picture in pictures.items():
        picture.save(TPS_OUT / "textures" / f"player_robot_{kind}.png", optimize=True)


def standard(library, name):
    surface = library.all[name]
    target = library.out(surface) / "materials" / f"{name.lower()}.tres"
    surfaces.save_standard_material(surface, library.textures(surface), target)
    return res(target)


def build_characters(library):
    tps = library.tps
    for name, model, textures, prefix, material, animations in (
            ("player", "player/model/player.glb", "player/textures", "player_robot", "playerobot", PLAYER_ANIMATIONS),
            ("red_robot", "enemies/red_robot/model/red_robot.glb", "enemies/red_robot/textures", "red_robot",
             "EvilRobo", ROBOT_ANIMATIONS)):
        library.all[material] = character_surface(material, tps / textures, prefix)
        if name == "player":
            # Its metals are all metal: see finish_player.
            library.all[material].metallic = 1.0
        materials = {material: standard(library, material)}
        plain = surfaces.Surface("robotemitter" if name == "player" else "ShadelessBlack")
        plain.color, plain.roughness = ((0.2, 0.39, 0.64), 0.1) if name == "player" else ((0.0, 0.0, 0.0), 0.6)
        if name == "player":
            plain.glow, plain.energy = (0.1, 0.65, 1.0), 2.5
        library.all[plain.name] = plain
        materials[plain.name] = standard(library, plain.name)
        path = TPS_OUT / f"{name}.glb"
        gltf.filter_animations(tps / model, path, animations)
        surfaces.model_import(path, materials)
        log(f"{name}: {path.stat().st_size / 1e6:.1f} MB")
    finish_player(tps)


def sources_of(name, tps, megakit, downloads):
    if LEVELS[name][1] == ("stones",):
        return [read_stones(downloads / "polyhaven")]
    return [megakit if model == "megakit" else gltf.Source(tps / "level/geometry/models" / f"{model}.glb")
            for model in LEVELS[name][1]]


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--tps", type=Path)
    parser.add_argument("--megakit", type=Path, help="the folder with Textures and glTF")
    parser.add_argument("--downloads", type=Path, help="a folder for what comes from polyhaven.com and ambientcg.com")
    parser.add_argument("--only", choices=("props", "characters", "finish", "audio", "debris", "wear", *LEVELS))
    parser.add_argument("--draft", action="store_true")
    options = parser.parse_args()
    for name, build in (("debris", build_debris), ("wear", build_wear)):
        if options.only in (None, name):
            if options.downloads is None:
                parser.error("--downloads is needed")
            build(options.downloads)
    if options.only in ("debris", "wear"):
        return
    if options.only == "finish":
        if options.tps is None:
            parser.error("--tps is needed")
        finish_player(options.tps)
        return
    if options.only in (None, "beach") and options.downloads is None:
        parser.error("--downloads is needed")
    if options.tps is None or options.megakit is None:
        parser.error("--tps and --megakit are needed")
    commit = subprocess.run(["git", "-C", options.tps, "rev-parse", "HEAD"], capture_output=True, text=True).stdout.strip()
    if commit != TPS_COMMIT:
        sys.exit(f"import_assets.py: {options.tps} is at '{commit}', not at {TPS_COMMIT}")
    library = Library(options.tps, options.megakit)
    for folder, license_file, source in ((TPS_OUT, options.tps / "LICENSE.md", TPS_SOURCE),
                                         (KIT_OUT, options.megakit / "License_Standard.txt", KIT_SOURCE)):
        folder.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(license_file, folder / "LICENSE")
        (folder / "SOURCE.txt").write_text(source)
    if options.only in (None, "characters"):
        build_characters(library)
    if options.only in (None, "props"):
        build_props(library)
    if options.only in (None, "audio"):
        audio.build(options.tps, TPS_OUT / "audio", log)
    if options.only in (None, "reactor"):
        for name in ("core_inner_noise", "core_inner_noise2"):
            surfaces.save_texture(options.tps / "level/textures/structure/Core" / f"{name}.png",
                                  TPS_OUT / "textures" / f"{name}.png", size=512, gray=True)
    for name, (layout, _) in LEVELS.items():
        if options.only in (None, name):
            sources = sources_of(name, options.tps, options.megakit, options.downloads)
            build_level(name, layout, library, sources, options.draft)
            if name == "outside":
                save_loose("vessels", outside.vessels(), library, {})


if __name__ == "__main__":
    main()
