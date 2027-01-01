"""What stands on the floors of the places and can be a cover: modelled by tools/blender (things/freight.py and stock.py), each one
as large as the box that stops who walks into it."""
import numpy as np

from .gltf import scaling, translation, turn
from .kits import piece

#: Its set and its piece, and its box.
GOODS = {"teal": ("freight", "box_teal", (3.128, 3.108, 6.252)), "white": ("freight", "box_white", (3.128, 3.108, 6.001)),
         "honey": ("freight", "box_honey", (3.069, 3.117, 6.105)), "crate": ("stock", "crate", (1.665, 1.068, 2.912)),
         "box": ("stock", "box", (1.202, 0.917, 2.487)), "case": ("stock", "case", (1.084, 0.717, 2.029)),
         "vessel": ("stock", "vessel", (1.826, 1.802, 4.179)), "lift": ("freight", "lift", (1.451, 1.69, 4.422)),
         "cart": ("freight", "cart", (1.214, 1.689, 0.898)), "drum": ("stock", "drum", (0.56, 0.90, 0.56)),
         "barrier": ("stock", "barrier", (2.885, 1.524, 0.478)), "lamp": ("stock", "lamp", (1.469, 3.595, 1.274))}


def goods(what, size=1.0, tag=""):
    """One of the GOODS, as large as its box."""
    from_set, title, box = GOODS[what]
    fit = scaling(box[0] / 3.10, box[1] / 3.10, box[2] / 6.00) if from_set == "freight" and title.startswith("box_") else np.eye(4)
    return piece(from_set, title, scaling(size) @ fit, tag)


def box(what, x, y, z, degrees, size=1.0):
    """The solid one that is around it, in its place."""
    sides = np.array(GOODS[what][2]) * size
    return translation(x, y + sides[1] / 2, z) @ turn(degrees), sides
