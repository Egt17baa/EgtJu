"""What lives on the rock that the station is bolted to, and around the station: the plants that shine, the medusas that cross the void, and the
pods that look after the hull.

Run with Blender's Python (pip install bpy==5.3.1), from the root of the repository:

    python tools/blender/beach_life.py assets/vortice/places/beach_life.glb

Made as plaza_life.py says: the color in the corners, with an alpha of 0 where it is a light; u is the part and v how far along it. Metres, y
up, the front to +z."""
import math
import sys
from pathlib import Path

import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent))
from plaza_life import Alive  # noqa: E402

STALK = (0.10, 0.24, 0.25, 1.0)
LEAF = (0.07, 0.34, 0.33, 1.0)
LEAF_TIP = (0.42, 0.28, 0.62, 1.0)
PETAL = (0.72, 0.30, 0.62, 1.0)
HEART = (1.0, 0.70, 0.34, 0.0)
SKIN = (0.50, 0.42, 0.80, 1.0)
SKIN_LOW = (0.86, 0.46, 0.66, 1.0)
VEIN = (0.45, 0.85, 1.0, 0.0)
WHITE = (0.74, 0.76, 0.78, 1.0)
NAVY = (0.03, 0.08, 0.20, 1.0)
AMBER = (0.90, 0.42, 0.05, 1.0)
LAMP = (1.0, 0.86, 0.62, 0.0)
DARK = (0.04, 0.05, 0.07, 1.0)
#: u of each part. The same in src/levels/beach_life.gdshader.
LEAVES, PETALS, BELL, RIBBON = 0.0, 0.25, 0.5, 0.75


def plant():
    """A tuft of thick leaves with five stalks, each one with its flower around a light: 1.10 high. v: how far it is from the ground; the
    petals have there, over 1, how far from their flower they are."""
    p = Alive("plant")
    p.part = LEAVES
    for k in range(9):
        a = k * 2.4
        tall, out = 0.34 + 0.16 * math.sin(k * 1.9), 0.20 + 0.10 * math.cos(k * 2.7)
        ca, sa = math.cos(a), math.sin(a)
        rows, far = [], [0.0, 0.18, 0.34, 0.5]
        for t, wide in ((0.0, 0.05), (0.4, 0.075), (0.75, 0.05), (1.0, 0.004)):
            r, y = 0.03 + out * t * t, tall * (t - 0.18 * t * t)
            rows.append([(ca * r + sa * wide, y + 0.018, sa * r - ca * wide), (ca * (r - 0.022), y, sa * (r - 0.022)), (ca * r - sa * wide, y + 0.018, sa * r + ca * wide)])
        p.skin(rows, [LEAF, LEAF, LEAF_TIP], False, far)
        p.skin([row[::-1] for row in rows], [LEAF, LEAF, LEAF_TIP], False, far)
    for k, (a, out, tall) in enumerate(((0.4, 0.10, 1.05), (1.9, 0.22, 0.78), (3.1, 0.17, 0.92), (4.4, 0.25, 0.62), (5.4, 0.15, 0.84))):
        p.part = LEAVES
        top = (math.cos(a) * out, tall, math.sin(a) * out)
        bends = [tuple(c * t * (t if i != 1 else 1) for i, c in enumerate(top)) for t in (0.0, 0.5, 1.0)]
        rows = [[(x + math.cos(-b) * r, y, z + math.sin(-b) * r) for b in (0, 2.09, 4.19)] for (x, y, z), r in zip(bends, (0.018, 0.013, 0.010))]
        p.skin(rows, STALK, True, [0.0, tall * 0.5, tall])
        p.turned([(0.0, tall - 0.01), (0.034, tall + 0.025), (0.026, tall + 0.075), (0.0, tall + 0.095)], HEART, 6, (top[0], 0, top[2]), v=[tall] * 4)
        p.part = PETALS
        for i in range(6):
            b = i * math.pi / 3 + k
            p.leaf(PETAL, (top[0] + math.cos(b) * 0.02, tall + 0.005, top[2] + math.sin(b) * 0.02), (math.cos(b), 0.75, math.sin(b)), (-math.sin(b), 0, math.cos(b)), 0.15, 0.075, tall)
    return p


def medusa():
    """A bell 2.00 wide, with eight veins of light, and six ribbons 3.40 long. v: of the bell, how near its hem; of a ribbon, how far along."""
    m = Alive("medusa")
    m.part = BELL
    rows = [(0.01, 0.62), (0.34, 0.57), (0.66, 0.40), (0.90, 0.12), (1.0, -0.18), (0.93, -0.25)]
    m.turned(rows[::-1], [SKIN_LOW, SKIN_LOW, SKIN, SKIN, SKIN], 24, v=[1.0, 0.94, 0.7, 0.42, 0.18, 0.0])
    m.turned([(0.93, -0.25), (0.80, 0.05), (0.45, 0.28), (0.01, 0.36)][::-1], SKIN_LOW, 24, v=[1.0, 0.7, 0.35, 0.0][::-1])
    for k in range(8):
        a = k * math.pi / 4
        ca, sa = math.cos(a), math.sin(a)
        line = [((r + 0.012) * ca, y + 0.012, (r + 0.012) * sa) for r, y in rows[1:5]]
        m.skin([[(x + sa * w, y, z - ca * w), (x - sa * w, y, z + ca * w)] for (x, y, z), w in zip(line, (0.006, 0.016, 0.018, 0.010))], VEIN, False, [0.18, 0.42, 0.7, 0.94])
    m.part = RIBBON
    for k in range(6):
        a = k * math.pi / 3 + 0.2
        ca, sa, long = math.cos(a), math.sin(a), 3.4 if k % 2 else 2.5
        rows = [[(ca * r + sa * w, 0.05 - long * t, sa * r - ca * w), (ca * r - sa * w, 0.05 - long * t, sa * r + ca * w)]
                for t, r, w in ((0.0, 0.42, 0.10), (0.2, 0.46, 0.13), (0.4, 0.44, 0.10), (0.6, 0.38, 0.08), (0.8, 0.34, 0.05), (1.0, 0.30, 0.01))]
        far = [0.0, 0.2, 0.4, 0.6, 0.8, 1.0]
        m.skin(rows, [SKIN_LOW, SKIN_LOW, SKIN, SKIN, VEIN], False, far)
        m.skin([row[::-1] for row in rows], [SKIN_LOW, SKIN_LOW, SKIN, SKIN, VEIN], False, far)
    return m


def pod():
    """Who mends the hull: a round cabin with its window, two arms, its jets and its lamps. 2.40 long."""
    p = Alive("pod")
    p.part = LEAVES
    p.turned([(0.0, -0.85), (0.45, -0.80), (0.72, -0.35), (0.76, 0.15), (0.60, 0.62), (0.42, 0.80)], [NAVY, WHITE, WHITE, AMBER, WHITE], 16, axis="z")
    p.turned([(0.42, 0.80), (0.30, 0.92), (0.0, 0.98)], (0.06, 0.24, 0.40, 1.0), 16, axis="z")
    for side in (-1, 1):
        p.box(NAVY, (min(side * 0.72, side * 1.02), -0.20, -0.75), (max(side * 0.72, side * 1.02), 0.20, 0.15), 0.06)
        p.box(LAMP, (side * 0.50 - 0.09, 0.46, 0.50), (side * 0.50 + 0.09, 0.60, 0.68), 0.02)
        p.bar(WHITE, (side * 0.45, -0.50, 0.35), (side * 0.60, -0.62, 0.95), 0.06, 6)
        p.bar(AMBER, (side * 0.60, -0.62, 0.95), (side * 0.25, -0.45, 1.40), 0.05, 6)
        p.turned([(0.0, -0.98), (0.13, -0.96), (0.10, -0.78)], DARK, 8, (side * 0.87, 0, 0), axis="z")
    return p


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for make in (plant, medusa, pod):
        made = make().save()
        print(made.name, sum(len(p.vertices) - 2 for p in made.data.polygons), "triangles")
    bpy.ops.export_scene.gltf(filepath=sys.argv[-1], export_format="GLB", export_yup=True, export_vertex_color="ACTIVE",
                              export_materials="NONE", export_animations=False, export_normals=True, export_all_vertex_colors=True)


if __name__ == "__main__":
    main()
