"""What is seen from very near in more than one place: the seats of the ships, and the loudspeaker that travels in one."""
import numpy as np

from .gltf import Part, translation
from .outlines import faces, lathe, slab, tube
from .pieces import placed
from .ships import NEON, RUBBER, tipped

SHELL, CLOTH, CASE, GRILLE, METAL = "seat_shell", "seat_cloth", "speaker_case", "speaker_grille", "plain_steel"
#: Plain colors, for the layouts that use them: the plates of a hull are too large for this, and these are all drawn at once.
OWN = {SHELL: ("paint_white", dict(color=(0.13, 0.17, 0.25), roughness=0.42)),
       CLOTH: ("paint_white", dict(color=(0.80, 0.40, 0.09), roughness=0.88)),
       CASE: ("paint_white", dict(color=(0.80, 0.83, 0.87), roughness=0.46)),
       METAL: ("paint_white", dict(color=(0.55, 0.59, 0.65), metallic=0.6, roughness=0.36)),
       GRILLE: ("paint_white", dict(color=(0.07, 0.085, 0.12), roughness=0.7))}


def cushion(material, low, high, radius, steps=1):
    """A box with all its edges round, and the normals of that shape."""
    low, high = np.asarray(low, float), np.asarray(high, float)
    inner, middle = (high - low) / 2 - radius, (low + high) / 2
    angles = np.linspace(0, np.pi / 4, steps + 1)
    # Along a side of the cube: the corner of before, and the one of after. Between the two it is flat.
    turns = np.r_[-np.tan(angles[::-1]), np.tan(angles)]
    ends = np.r_[-np.ones(steps + 1), np.ones(steps + 1)]
    count, p, n, tris = len(turns), [], [], []
    for axis in range(3):
        for side in (-1, 1):
            a, b = np.meshgrid(np.arange(count), np.arange(count), indexing="ij")
            a, b = a.reshape(-1), b.reshape(-1)
            u, v = (axis + 1) % 3, (axis + 2) % 3
            way, corner = np.zeros((len(a), 3)), np.zeros((len(a), 3))
            way[:, axis], way[:, u], way[:, v] = side, turns[a], turns[b]
            corner[:, axis], corner[:, u], corner[:, v] = side, ends[a], ends[b]
            way /= np.linalg.norm(way, axis=1, keepdims=True)
            first = sum(len(q) for q in p)
            i, j = (grid.reshape(-1) for grid in np.meshgrid(np.arange(count - 1), np.arange(count - 1), indexing="ij"))
            q = first + i * count + j
            quads = np.concatenate([np.stack([q, q + count, q + count + 1], 1), np.stack([q, q + count + 1, q + 1], 1)])
            tris.append(quads if side > 0 else quads[:, ::-1])
            p.append(middle + corner * inner + way * radius)
            n.append(way)
    p = np.concatenate(p)
    return [Part(material, p, np.concatenate(n), p[:, [0, 1]] / 2.0, np.concatenate(tris))]


def seat():
    """It looks at -Z, with its back leaning on +Z. The place to sit is 0.27 over the origin."""
    parts = cushion(SHELL, (-0.31, -0.10, -0.38), (0.31, 0.12, 0.30), 0.06) + cushion(SHELL, (-0.20, -0.14, -0.22), (0.20, -0.04, 0.20), 0.04)
    # Three rolls to sit on, and what holds the legs at each side.
    for z0, z1, high in ((-0.41, -0.18, 0.27), (-0.19, 0.03, 0.27), (0.02, 0.24, 0.28)):
        parts += cushion(CLOTH, (-0.22, 0.08, z0), (0.22, high, z1), 0.05)
    for side in (-1, 1):
        a, b = sorted((side * 0.21, side * 0.33))
        parts += cushion(SHELL, (a, 0.04, -0.36), (b, 0.33, 0.24), 0.045)
        parts += cushion(CLOTH, (a + 0.012, 0.29, -0.33), (b - 0.012, 0.355, 0.14), 0.03)
    back = cushion(SHELL, (-0.31, 0.0, 0.05), (0.31, 0.86, 0.17), 0.05)
    for y0, y1, wide in ((0.02, 0.25, 0.20), (0.24, 0.47, 0.20), (0.46, 0.70, 0.21)):
        back += cushion(CLOTH, (-wide, y0, -0.055), (wide, y1, 0.09), 0.05)
    for side in (-1, 1):
        a, b = sorted((side * 0.20, side * 0.31))
        back += cushion(SHELL, (a, 0.10, -0.10), (b, 0.76, 0.12), 0.045)
        back.append(tube(METAL, [(side * 0.09, 0.80, 0.10), (side * 0.09, 0.93, 0.10)], 0.014, 6))
        # Its belts, open.
        x = side * 0.115
        back.append(faces("paint_white", [[(x - 0.022, 0.70, -0.060), (x - 0.022, 0.20, -0.064), (x + 0.022, 0.20, -0.064), (x + 0.022, 0.70, -0.060)][::-1]], 2.0))
        back += slab(METAL, (x - 0.032, 0.18, -0.076), (x + 0.032, 0.245, -0.055), 2.0, 0.008)
    back += cushion(SHELL, (-0.17, 0.87, 0.04), (0.17, 1.08, 0.14), 0.045) + cushion(CLOTH, (-0.15, 0.89, -0.05), (0.15, 1.06, 0.09), 0.05)
    return parts + placed(back, translation(0, 0.26, 0.20) @ tipped(12, 0))


def speaker():
    """A loudspeaker of the wall, half a metre high, that looks at -Z. Its back is at z = 0, and it stands on y = 0."""
    parts = cushion(CASE, (-0.26, 0.0, -0.31), (0.26, 0.56, 0.0), 0.045, 2) + cushion(GRILLE, (-0.21, 0.05, -0.328), (0.21, 0.51, -0.26), 0.02)
    for y, radius in ((0.21, 0.135), (0.43, 0.055)):
        cone = [(radius * 1.12, -0.06), (radius * 1.12, 0.0), (radius, 0.0), (radius * 0.86, -0.006), (radius * 0.35, -0.045), (0.01, -0.03)]
        parts += placed([lathe(METAL, cone, 18, 2.0)], translation(0, y, -0.365) @ np.diag([-1.0, 1.0, -1.0, 1.0]))
    parts += cushion(CLOTH, (-0.20, 0.545, -0.25), (0.20, 0.595, -0.06), 0.02)
    parts += slab(NEON, (0.10, 0.42, -0.342), (0.17, 0.44, -0.31), 1.0)
    for x in (-0.225, 0.225):
        for y in (0.04, 0.52):
            parts += placed([lathe(METAL, [(0.014, 0.0), (0.014, 0.008), (0.001, 0.010)], 8, 2.0)], translation(x, y, -0.309) @ np.diag([-1.0, 1.0, -1.0, 1.0]))
    # What is left of its cable.
    parts.append(tube(RUBBER, [(0.0, 0.3, 0.0), (0.03, 0.27, 0.09), (0.10, 0.12, 0.12), (0.13, 0.02, 0.06)], 0.018, 6))
    return parts
