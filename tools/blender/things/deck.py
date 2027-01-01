"""The floor of the reactor: a square of plates that is repeated, 5.18 metres on each side. Its u goes around the core, and its v away
from it. All of it is a picture: the triangles are those of the floor of the room."""
import numpy as np

from .. import shapes as sh
from ..room_model import Piece, cube

#: The pieces of this set.
PIECES = ("plates",)
SIDE = 5.18


def plates(_only=()):
    m = Piece()
    m.part("plates_tile")
    if not sh.is_fine():
        m.add(sh.from_faces([(0, 0, 0), (0, 0, SIDE), (SIDE, 0, SIDE), (SIDE, 0, 0)], [(0, 1, 2, 3)]), "slate")
        return m
    made = []
    add = lambda solid, coat: made.append((solid, coat))
    plate = lambda x0, x1, z0, z1, coat, top=0.0, round=0.02, gap=0.02: add(cube(x0 + gap, x1 - gap, -0.12, top, z0 + gap, z1 - gap, round), coat)
    add(cube(-0.5, SIDE + 0.5, -0.5, -0.11, -0.5, SIDE + 0.5, 0), "gun")
    # The channel: two pipes under a grating.
    add(sh.tube([(-0.5, -0.17, 0.2), (SIDE + 0.5, -0.17, 0.2)], 0.09, 20), "azure")
    add(sh.tube([(-0.5, -0.17, 0.45), (SIDE + 0.5, -0.17, 0.45)], 0.07, 20), "copper")
    for x in np.arange(0.0, SIDE - 0.01, SIDE / 40):
        add(cube(x + 0.045, x + 0.085, -0.07, -0.005, 0.02, 0.64, 0.006), "steel")
    for z in (0.0, 0.62):
        add(cube(-0.5, SIDE + 0.5, -0.12, 0.004, z - 0.03, z + 0.05, 0.01), "floor_light")
    # Two rows of large plates: the joints of one are not those of the other.
    for k in range(2):
        x = k * SIDE / 2
        plate(x, x + SIDE / 2, 0.68, 2.62, "floor")
        plate(x + 0.22, x + SIDE / 2 - 0.22, 0.90, 2.40, "floor_light" if k == 0 else "floor", 0.008, 0.01)
    plate(-0.65, 1.3, 2.62, 4.5, "floor")
    plate(1.3, 3.25, 2.62, 4.5, "floor_light")
    plate(3.25, 4.53, 2.62, 4.5, "floor")
    # The pads that do not slip.
    for x0, x1, z0, z1 in ((SIDE / 2 + 0.3, SIDE - 0.3, 0.98, 2.32), (-0.4, 1.08, 2.85, 4.27)):
        for i, x in enumerate(np.arange(x0 + 0.08, x1 - 0.02, 0.15)):
            for j, z in enumerate(np.arange(z0 + 0.06, z1 - 0.02, 0.15)):
                add(cube(x - 0.05, x + 0.05, -0.01, 0.014, z - 0.014, z + 0.014, 0.008).turn("y", 45 if (i + j) % 2 else -45, (x, 0, z)), "gun")
    # A hatch with its handles.
    plate(3.45, 4.33, 2.85, 4.27, "floor_light", 0.012, 0.03)
    for z in (3.05, 4.05):
        add(cube(3.72, 4.06, -0.02, 0.016, z - 0.05, z + 0.05, 0.02), "rubber")
        add(sh.tube([(3.74, 0.02, z), (4.04, 0.02, z)], 0.014, 12), "steel")
    add(cube(3.6, 4.18, 0.0, 0.0145, 3.48, 3.62, 0.005), "azure")
    # The border: a row of small plates, where the line of light goes.
    for k in range(6):
        x = k * SIDE / 6
        plate(x, x + SIDE / 6, 4.5, SIDE, "floor_dark")
    for x, z in [(a, b) for a in (0.1, SIDE / 2 - 0.1, SIDE / 2 + 0.1, SIDE - 0.1) for b in (0.79, 2.51)] + [(a, b) for a in (1.42, 3.13, 3.35, 4.43, 4.63, 1.2) for b in (2.73, 4.39)]:
        add(sh.bolt((x, -0.006, z), (0, 1, 0), 0.032), "steel")
    # What goes over an end comes in by the other one.
    for solid, coat in made:
        m.add(solid, coat)
        low, high = solid.bounds()
        if high[0] - low[0] < SIDE - 0.1:
            for move in (-SIDE, SIDE):
                if low[0] + move < SIDE + 0.5 and high[0] + move > -0.5:
                    m.add(solid.move(move), coat)
        if coat == "floor_dark":
            m.add(solid.move(0, 0, -SIDE), coat)
    return m
