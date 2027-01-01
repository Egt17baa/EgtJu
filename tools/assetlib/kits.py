"""The pieces that tools/blender/room.py models for the rooms: where they are, and what they are made of."""
import json
from functools import lru_cache
from pathlib import Path

import numpy as np

from .gltf import Part
from .surfaces import Surface

MADE = Path(__file__).resolve().parent.parent / "blender/made"
#: The sets that have been made. Each one has its own textures, and its material is called as it is.
SETS = tuple(sorted(path.stem for path in MADE.glob("*.npz")))
#: Those of the places where the sun, the dust or nine years of people show more.
WORN = ("street", "cabin", "hull", "vessels")
#: The lights of the pieces, in the order of their numbers: color, energy and how much they light the bake.
LAMPS = (("lamp_cyan", (0.16, 0.80, 1.0), 2.1, 2.0), ("lamp_white", (0.88, 0.95, 1.0), 2.4, 3.0),
         ("lamp_warm", (1.0, 0.92, 0.80), 1.7, 4.0), ("lamp_amber", (1.0, 0.55, 0.16), 1.8, 1.5),
         ("lamp_mint", (0.10, 0.92, 0.78), 1.8, 1.5))


def surfaces(textures):
    """The materials of the pieces. textures: the folder of theirs."""
    result = {}
    for name in SETS:
        surface = Surface(name)
        for kind in ("albedo", "orm", "normal"):
            setattr(surface, kind, Path(textures) / ("%s_%s.png" % (name, kind)))
        surface.metallic, surface.faded, surface.used, surface.mirror = 1.0, 0.0, 0.25 if name in WORN else 0.1, 0.7
        result[name] = surface
    for name, glow, energy, power in LAMPS:
        lamp = Surface(name)
        lamp.color, lamp.glow, lamp.energy, lamp.power, lamp.roughness = (0.05, 0.06, 0.08), glow, energy, power, 0.4
        result[name] = lamp
    back = Surface("wall_back")
    back.color = (0.10, 0.14, 0.20)
    result[back.name] = back
    return result


@lru_cache(None)
def _load(name):
    data = np.load(MADE / (name + ".npz"))
    result = {}
    for k, (piece, lamp) in enumerate(json.loads(str(data["index"]))):
        normals = data["%d_n" % k].astype(float) / 127.0
        part = Part(LAMPS[lamp][0] if lamp >= 0 else name, data["%d_p" % k].astype(float), normals, data["%d_uv" % k].astype(float) / 65535.0,
                    data["%d_tris" % k].astype(np.int64))
        result.setdefault(piece, []).append(part)
    return result


def piece(name, title, matrix=None, tag=""):
    """One of the pieces of a set, in a place. tag: what is said behind its materials: see pieces.py."""
    parts = _load(name)[title]
    parts = [part.transformed(np.eye(4) if matrix is None else matrix) for part in parts]
    for part in parts:
        part.material += tag
    return parts
