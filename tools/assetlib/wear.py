"""The wear of the surfaces: one texture that repeats, made from surfaces by ambientCG."""
import numpy as np
from PIL import Image
from scipy import ndimage

SIZE = 1024
#: Everything that is used, by Lennart Demes, and the SHA-256 of each zip.
SOURCES = ("Fingerprints002", "PaintedMetal001", "PaintedMetal002", "PaintedMetal006", "Scratches002",
           "SurfaceImperfections003", "SurfaceImperfections015")
#: In pixels: how far from the edge of a chip its field still says something.
REACH = 40.0


def _gray(folder, kind):
    return np.asarray(Image.open(folder / f"{kind}.jpg").convert("L").resize((SIZE, SIZE), Image.LANCZOS), float) / 255.0


def _spread(values, low=1.0, high=99.0):
    a, b = np.percentile(values, (low, high))
    return np.clip((values - a) / (b - a), 0, 1)


def _around(mask):
    """The distance to the closest point of the mask, on a surface that repeats."""
    return ndimage.distance_transform_edt(~np.tile(mask, (3, 3)))[SIZE:2 * SIZE, SIZE:2 * SIZE]


def build(folders):
    """Two pictures. The first one, in its channels: scratches; how rough, around the middle; chips, that
    grow as its threshold comes down from 1 to 0; and drips, upright. The second one is the relief."""
    scratches = np.maximum(_spread(_gray(folders["PaintedMetal001"], "Opacity"), 60, 99.7),
                           _spread(_gray(folders["Scratches002"], "Opacity"), 60, 99.7) * 0.75)
    prints, dirt = _gray(folders["Fingerprints002"], "Opacity"), _gray(folders["SurfaceImperfections015"], "Opacity")
    rough = _spread((_spread(prints) - 0.5) * 0.45 + (_spread(dirt) - 0.5), 2, 98)
    rough += 0.5 - rough.mean()
    chipped = (_gray(folders["PaintedMetal006"], "Displacement") < 0.31) | (_gray(folders["PaintedMetal002"], "Opacity") > 0.55)
    chipped = ndimage.binary_opening(chipped, iterations=1)
    field = 0.5 + np.clip(_around(~chipped) - _around(chipped), -REACH, REACH) / REACH / 2
    # So that the edge is ragged wherever the threshold is.
    grain = _spread(dirt) - 0.5
    chips = np.clip(field + grain * 0.22, 0, 1)
    drips = _spread(_gray(folders["SurfaceImperfections003"], "Opacity"), 5, 99)
    wear = np.stack([scratches, rough, chips, drips], 2)

    height = -scratches * 0.7 - np.clip((chips - 0.5) * 9.0, 0, 1) * 1.6 + rough * 0.35
    height = ndimage.gaussian_filter(height, 0.6, mode="wrap")
    slope_x = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) / 2
    slope_y = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) / 2
    # Green looks up, as in the other textures.
    normal = np.stack([-slope_x * 1.6, slope_y * 1.6, np.ones_like(height)], 2)
    normal /= np.linalg.norm(normal, axis=2, keepdims=True)
    return (Image.fromarray(np.round(np.clip(wear, 0, 1) * 255).astype(np.uint8), "RGBA"),
            Image.fromarray(np.round(np.clip(normal * 0.5 + 0.5, 0, 1) * 255).astype(np.uint8)))
