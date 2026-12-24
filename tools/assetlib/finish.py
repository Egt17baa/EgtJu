"""A finer finish for the textures of the character: paint that shines and is worn at its edges down to the metal,
joints of bare metal, fine scratches and a fine relief. The model and its textures stay as large as they were."""
import numpy as np
from PIL import Image
from scipy import ndimage

SIZE = 1024
#: The worn metal under the paint and that of the joints, in sRGB.
BARE = np.array([0.50, 0.52, 0.56])
JOINT = np.array([0.36, 0.37, 0.40])


def _read(path, repeats=1):
    image = Image.open(path).convert("RGB")
    pixels = np.asarray(image.resize((SIZE // repeats,) * 2, Image.LANCZOS), float) / 255
    return np.tile(pixels, (repeats, repeats, 1))


def _picture(pixels):
    return Image.fromarray(np.round(np.clip(pixels, 0, 1) * 255).astype(np.uint8))


def _toward(pixels, target, part):
    return pixels + (target - pixels) * part[..., None]


def character(source, prefix, wear, wear_normal):
    """By kind, the new albedo, ORM and normal. source: the folder of the textures as they came; wear and
    wear_normal: the files of assetlib/wear.py."""
    albedo, orm, normal = (_read(source / f"{prefix}_{kind}.png") for kind in ("albedo", "orm", "normal"))
    wear, bumps = _read(wear, 2), _read(wear_normal, 4)
    scratches, rough, chips = wear[..., 0], wear[..., 1] - 0.5, wear[..., 2]
    light = albedo @ [0.2126, 0.7152, 0.0722]
    metal = np.clip((orm[..., 2] - 0.2) / 0.3, 0, 1)
    paint = np.clip((light - 0.4) / 0.2, 0, 1) * (1 - metal)
    rubber = np.clip((0.3 - light) / 0.1, 0, 1) * (1 - metal)
    slope = np.hypot(normal[..., 0] * 2 - 1, normal[..., 1] * 2 - 1)
    edge = ndimage.gaussian_filter(np.clip(slope * 2.4 - 0.35, 0, 1), 0.7)
    worn = np.clip((edge * (0.5 + chips) - 0.4) * 3, 0, 1) * paint

    albedo = _toward(albedo, albedo * (1.02 + rough[..., None] * 0.05), paint)
    albedo = _toward(albedo, albedo * 0.88, scratches * paint)
    orm[..., 1] += (np.clip(0.23 + rough * 0.18 + scratches * 0.2, 0.14, 0.5) - orm[..., 1]) * paint
    orm[..., 2] *= 1 - paint
    joint = np.clip(JOINT * (0.75 + light[..., None] * 0.9) * (1.0 + rough[..., None] * 0.3 + scratches[..., None] * 0.4), 0, 1)
    albedo = _toward(albedo, np.maximum(albedo, joint), metal)
    orm[..., 1] += (np.clip(0.34 + rough * 0.45 - scratches * 0.15, 0.2, 0.7) - orm[..., 1]) * metal
    orm[..., 2] += (0.9 - orm[..., 2]) * metal
    orm[..., 1] += (np.clip(0.68 + rough * 0.3, 0.5, 0.85) - orm[..., 1]) * rubber
    albedo = _toward(albedo, BARE * (1.0 + rough[..., None] * 0.4), worn)
    orm[..., 1] += (0.3 - orm[..., 1]) * worn
    orm[..., 2] += (0.9 - orm[..., 2]) * worn

    xy = (normal[..., :2] * 2 - 1) + (bumps[..., :2] * 2 - 1) * 0.3
    xy /= np.maximum(np.hypot(xy[..., 0], xy[..., 1]) / 0.98, 1)[..., None]
    z = np.sqrt(np.clip(1 - (xy ** 2).sum(2), 0, 1))
    normal = np.concatenate([xy, z[..., None]], 2) * 0.5 + 0.5
    return {"albedo": _picture(albedo), "orm": _picture(orm), "normal": _picture(normal)}
