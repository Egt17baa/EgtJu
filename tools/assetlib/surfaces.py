"""The materials of the sources: textures reduced to what a phone can hold, and Godot files."""
import re
from pathlib import Path

import numpy as np
from PIL import Image

Image.MAX_IMAGE_PIXELS = None
ROOM_SHADER = "res://src/levels/room.gdshader"
FLOOR_SHADER = "res://src/levels/room_floor.gdshader"
NEON_SHADER = "res://src/levels/neon.gdshader"
LEAVES_SHADER = "res://src/levels/leaves.gdshader"
FLAT = "flat"


class Surface:
    """One material. The texture entries are source paths or None; the rest, factors."""

    def __init__(self, name):
        self.name = name
        self.albedo = self.orm = self.normal = self.emission = None
        self.color = (1.0, 1.0, 1.0)
        self.glow = (0.0, 0.0, 0.0)
        self.metallic = 0.0
        self.roughness = 1.0
        self.normal_scale = 1.0
        self.energy = 1.0
        #: Changes the color of the texture, in the materials of the levels.
        self.tint = (1.0, 1.0, 1.0)
        #: How much of its color is lost, and how worn it is, in the materials of the levels.
        self.faded, self.used = 0.15, 1.0
        #: How many sizes smaller its textures are read from afar: see room.gdshaderinc.
        self.far_blur = 0.0
        #: How much of the room it mirrors: see there too.
        self.mirror = 1.0
        # How much light it gives in the bake, compared with how bright it looks.
        self.power = 1.0
        self._images = {}

    @property
    def is_flat(self):
        return self.albedo is None

    def image(self, kind, size=256):
        """Linear values between 0 and 1 of a small copy, for the light bake."""
        if (kind, size) not in self._images:
            image = Image.open(getattr(self, kind)).convert("RGB").resize((size, size), Image.BOX)
            values = np.asarray(image, float) / 255.0
            self._images[kind, size] = values ** 2.2 if kind != "orm" else values
        return self._images[kind, size]

    def mean_albedo(self):
        base = self.image("albedo").mean((0, 1)) if self.albedo else np.ones(3)
        return base * np.array(self.color) ** (1.0 if self.albedo else 2.2) * np.array(self.tint) ** 2.2

    def sample(self, kind, uv):
        pixels = self.image(kind)
        size = pixels.shape[0]
        ij = np.floor((uv % 1.0) * size).astype(int) % size
        return pixels[ij[:, 1], ij[:, 0]]


def read_tps_surfaces(root):
    """The StandardMaterial3D files of the Godot TPS demo."""
    root, result = Path(root), {}
    for path in sorted((root / "level/geometry/models").glob("*.tres")):
        text = path.read_text()
        body = text.split("[resource]")[-1]
        if "shader = " in body:
            continue
        files = {i: root / p for p, i in re.findall(r'path="res://([^"]+)" id="([^"]+)"', text)}
        surface = Surface(path.stem)
        for field, kind in (("albedo_texture", "albedo"), ("metallic_texture", "orm"), ("normal_texture", "normal"),
                            ("emission_texture", "emission")):
            found = re.search(r"^%s = ExtResource\(\"(.+?)\"\)" % field, body, re.M)
            if found:
                setattr(surface, kind, files[found[1]])
        for field, kind in (("metallic", "metallic"), ("roughness", "roughness"), ("normal_scale", "normal_scale"),
                            ("emission_energy_multiplier", "energy")):
            found = re.search(r"^%s = ([\d.e-]+)" % field, body, re.M)
            if found:
                setattr(surface, kind, float(found[1]))
        for field, kind in (("albedo_color", "color"), ("emission", "glow")):
            found = re.search(r"^%s = Color\((.+?)\)" % field, body, re.M)
            if found:
                setattr(surface, kind, tuple(float(v) for v in found[1].split(",")[:3]))
        result[surface.name] = surface
    return result


def read_megakit_surfaces(root):
    """The trim sheets of Quaternius' Modular SciFi MegaKit, with the names of its materials."""
    textures, result = Path(root) / "Textures", {}
    for name, sheet, color in (("MI_Trim_01", "Trim_01", ""), ("MI_Trim_02", "Trim_02", ""),
                               ("MI_Trim_03", "Trim_03", ""), ("MI_PaddedWall", "PaddedWall", "")):
        surface = Surface(name)
        surface.albedo = textures / f"T_{sheet}_BaseColor{color}.png"
        surface.orm = textures / f"T_{sheet}_ORM.png"
        surface.normal = textures / f"T_{sheet}_Normal.png"
        surface.metallic = 0.6
        result[name] = surface
    result["MI_Trim_01"].emission = textures / "T_Trim_01_Emissive.png"
    result["MI_PaddedWall"].emission = textures / "T_PaddingWall_Emissive.png"
    cables = Surface("MI_Trim_03_Cables")
    cables.albedo, cables.orm, cables.normal = (textures / f"T_Trim_03_{kind}.png" for kind in ("Cables", "ORM", "Normal"))
    result[cables.name] = cables
    for name, color, glow, energy, power in (("kit_black", (0.03, 0.03, 0.035), None, 1.0, 1.0),
                                             ("kit_light", (0.8, 0.8, 0.8), (1.0, 0.97, 0.9), 2.2, 4.0),
                                             ("kit_glass", (0.5, 0.6, 0.65), None, 1.0, 1.0),
                                             ("kit_screen", (0.02, 0.1, 0.12), (0.25, 0.85, 1.0), 1.6, 1.5)):
        flat = Surface(name)
        flat.color, flat.energy, flat.power, flat.roughness = color, energy, power, 0.4
        if glow:
            flat.glow = glow
        result[name] = flat
    return result


IMPORTERS = {".glb": ("scene", "PackedScene"), ".ogg": ("oggvorbisstr", "AudioStreamOggVorbis"),
             ".wav": ("wav", "AudioStreamWAV")}


def _import_file(path, lines):
    """Godot completes the rest of the file, with its uid, the first time that it imports it."""
    target = Path(str(path) + ".import")
    kept = re.search(r'^uid="[^"]+"$', target.read_text(), re.M) if target.exists() else None
    importer, kind = IMPORTERS.get(path.suffix, ("texture", "CompressedTexture2D"))
    head = ["[remap]", "", f'importer="{importer}"', f'type="{kind}"'] + ([kept[0]] if kept else [])
    target.write_text("\n".join(head + ["", "[params]", ""] + lines) + "\n")


def save_texture(source, target, size=1024, normal=False, gray=False, cooler=False):
    """A reduced PNG, set to be compressed for the graphics memory of each platform."""
    target.parent.mkdir(parents=True, exist_ok=True)
    image = Image.open(source).convert("L" if gray else "RGB")
    if max(image.size) > size:
        image = image.resize((size, size), Image.LANCZOS)
    if cooler:
        # What is red becomes teal, as dark as it was; grays stay.
        pixels = np.asarray(image).astype(float)
        red = np.clip(pixels[..., :1] - pixels[..., 1:].max(-1, keepdims=True), 0, None)
        image = Image.fromarray(np.clip(pixels + red * [-0.95, 0.45, 0.55], 0, 255).astype(np.uint8))
    image.save(target, optimize=True)
    texture_import(target, compressed=True, normal=normal)


def texture_import(path, compressed, normal=False, mipmaps=True, limit=1024):
    _import_file(path, [f"compress/mode={2 if compressed else 0}", f"compress/normal_map={1 if normal else 2}",
                        "compress/high_quality=false", f"mipmaps/generate={'true' if mipmaps else 'false'}",
                        f"process/size_limit={limit}", "detect_3d/compress_to=0"])


def music_import(path):
    """It goes round and round."""
    _import_file(path, ["loop=true", "loop_offset=0", "bpm=0", "beat_count=0", "bar_beats=4"])


def sound_import(path):
    """Compressed (QOA), and as it is."""
    _import_file(path, ["compress/mode=2", "edit/loop_mode=1", "edit/trim=false", "edit/normalize=false",
                        "force/mono=false"])


def model_import(path, materials, lods=True, animation_fps=30):
    """materials: the .tres file of each material name."""
    table = ",\n".join('"%s": {\n"use_external/enabled": true,\n"use_external/fallback_path": "%s",\n'
                       '"use_external/path": "%s"\n}' % (name, file, file) for name, file in sorted(materials.items()))
    _import_file(path, ["nodes/use_name_suffixes=false", "meshes/ensure_tangents=true",
                        f"meshes/generate_lods={'true' if lods else 'false'}",
                        f"meshes/create_shadow_meshes={'true' if lods else 'false'}", "meshes/light_baking=0",
                        f"animation/fps={animation_fps}", '_subresources={\n"materials": {\n' + table + "\n}\n}"])


def save_shape(part, target):
    """The triangles as something solid."""
    points = np.round(part.p[part.tris].reshape(-1), 2) + 0.0
    text = ", ".join(f"{value:g}" for value in points)
    target.write_text('[gd_resource type="ConcavePolygonShape3D" format=3]\n\n[resource]\n'
                      f"data = PackedVector3Array({text})\nbackface_collision = true\n")


def save_neon_material(target):
    """The lines of light of a level. Their colors are the ones of the shader."""
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text(_resource("ShaderMaterial", [("Shader", NEON_SHADER, "0")], [],
                                [f'resource_name = "{target.stem}"', 'shader = ExtResource("0")']))


def save_leaves_material(files, target):
    """What is cut out of its texture, and moves with the air."""
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text(_resource("ShaderMaterial", [("Shader", LEAVES_SHADER, "0"), ("Texture2D", files["albedo"], "1")], [],
                                [f'resource_name = "{target.stem}"', 'shader = ExtResource("0")', 'shader_parameter/albedo_map = ExtResource("1")']))


def _resource(kind, external, sub, lines):
    head = [f'[gd_resource type="{kind}" format=3]', ""]
    head += [f'[ext_resource type="{t}" path="{p}" id="{i}"]' for t, p, i in external]
    return "\n".join(head + [""] + sub + ["[resource]"] + lines) + "\n"


def save_room_material(surface, files, target, floor, paints=None):
    """A material of a level, lit by the bake. files: the res:// path of each texture. paints: the colors that its vertices choose from."""
    external = [("Shader", FLOOR_SHADER if floor else ROOM_SHADER, "0")]
    lines = [f'resource_name = "{target.stem}"', 'shader = ExtResource("0")']
    for index, (kind, path) in enumerate(sorted(files.items()), 1):
        external.append(("Texture2D", path, str(index)))
        lines.append(f'shader_parameter/{kind}_map = ExtResource("{index}")')
    lines += [f"shader_parameter/metallic = {surface.metallic}", f"shader_parameter/roughness = {surface.roughness}",
              f"shader_parameter/normal_scale = {surface.normal_scale}",
              "shader_parameter/tint = Color(%s, 1)" % ", ".join(str(v) for v in surface.tint),
              f"shader_parameter/emission_energy = {surface.energy if surface.emission else 0.0}",
              f"shader_parameter/faded = {surface.faded}", f"shader_parameter/used = {surface.used}"]
    if surface.far_blur:
        lines.append(f"shader_parameter/far_blur = {surface.far_blur}")
    if surface.mirror != 1.0:
        lines.append(f"shader_parameter/mirror = {surface.mirror}")
    if paints:
        lines.append("shader_parameter/paints = PackedVector3Array(%s)" % ", ".join(f"{value:g}" for color in paints for value in color))
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text(_resource("ShaderMaterial", external, [], lines))


def save_standard_material(surface, files, target):
    """A material for what moves, lit by the lights of the scene."""
    external, lines = [], [f'resource_name = "{target.stem}"']
    slots = {"albedo": "albedo_texture", "normal": "normal_texture", "emission": "emission_texture"}
    for index, (kind, path) in enumerate(sorted(files.items()), 1):
        external.append(("Texture2D", path, str(index)))
        if kind == "orm":
            for slot, channel in (("ao", None), ("roughness", 1), ("metallic", 2)):
                lines.append(f'{slot}_texture = ExtResource("{index}")')
                if channel:
                    lines.append(f"{slot}_texture_channel = {channel}")
            lines.append("ao_enabled = true")
        else:
            lines.append(f'{slots[kind]} = ExtResource("{index}")')
    if "normal" in files:
        lines += ["normal_enabled = true", f"normal_scale = {surface.normal_scale}"]
    if "albedo" not in files:
        lines.append("albedo_color = Color(%s, 1)" % ", ".join(str(v) for v in surface.color))
    if surface.emission or any(surface.glow):
        lines += ["emission_enabled = true", f"emission_energy_multiplier = {surface.energy}"]
        if any(surface.glow):
            lines.append("emission = Color(%s, 1)" % ", ".join(str(v) for v in surface.glow))
    lines += [f"metallic = {surface.metallic}", f"roughness = {surface.roughness}"]
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text(_resource("StandardMaterial3D", external, [], lines))
