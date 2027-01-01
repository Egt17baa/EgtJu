"""What is alive on the rock that the station is bolted to, and around the station: the lamps that people left there, and the pods that look
after the hull.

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

WHITE = (0.74, 0.76, 0.78, 1.0)
NAVY = (0.03, 0.08, 0.20, 1.0)
AMBER = (0.90, 0.42, 0.05, 1.0)
LAMP = (1.0, 0.86, 0.62, 0.0)
EYE = (0.30, 0.85, 1.0, 0.0)
DARK = (0.04, 0.05, 0.07, 1.0)
STONE = (0.62, 0.58, 0.52, 1.0)
#: u of each part. The same in src/levels/beach_life.gdshader.
STAKE, STRING, HULL = 0.0, 0.25, 0.5
#: How long a string is, and how high it is tied.
SPAN, HOOK = 3.0, 1.03


def lamp():
    """What people left where they came up on Sundays: a lamp on a stake, 1.34 high here and larger there, and the string of lights that goes from it to the next one,
    SPAN away towards +x. v: of the string, how far along it."""
    p = Alive("lamp")
    p.part = STAKE
    p.turned([(0.17, -0.02), (0.17, 0.05), (0.10, 0.10), (0.0, 0.10)], STONE, 8)
    p.turned([(0.024, 0.08), (0.020, 1.06)], NAVY, 6)
    p.turned([(0.0, 1.05), (0.075, 1.06), (0.075, 1.085), (0.0, 1.09)], NAVY, 8)
    p.turned([(0.045, 1.085), (0.085, 1.13), (0.088, 1.19), (0.055, 1.25)], LAMP, 8)
    p.turned([(0.125, 1.235), (0.110, 1.262), (0.030, 1.315), (0.0, 1.335)], NAVY, 8)
    p.turned([(0.0, 1.232), (0.125, 1.235)], NAVY, 8)
    p.part = STRING
    steps = 14
    hangs = lambda t: HOOK - 0.30 * 4.0 * t * (1.0 - t)
    rows = [[(SPAN * t, hangs(t) + math.cos(b) * 0.013, math.sin(b) * 0.013) for b in (0.0, 2.09, 4.19)] for t in (k / steps for k in range(steps + 1))]
    p.skin(rows, DARK, True, [k / steps for k in range(steps + 1)])
    for k in range(8):
        t = (k + 0.5) / 8
        y = hangs(t)
        p.turned([(0.0, y - 0.150), (0.056, y - 0.090), (0.020, y - 0.035)], LAMP, 6, (SPAN * t, 0, 0), v=[t] * 3)
        p.turned([(0.022, y - 0.040), (0.016, y + 0.005)], DARK, 5, (SPAN * t, 0, 0), v=[t] * 2)
    return p


def pod():
    """What mends the hull: a round body with one eye, two arms, its jets and its lamps. 2.40 long. Nobody fits in it, so it has no window."""
    p = Alive("pod")
    p.part = HULL
    p.turned([(0.0, -0.85), (0.45, -0.80), (0.72, -0.35), (0.76, 0.15), (0.60, 0.62), (0.42, 0.80)], [NAVY, WHITE, WHITE, AMBER, WHITE], 16, axis="z")
    p.turned([(0.42, 0.80), (0.30, 0.92), (0.0, 0.98)], DARK, 16, axis="z")
    p.turned([(0.13, 0.955), (0.10, 1.0), (0.0, 1.01)], EYE, 10, (0, 0.06, 0), axis="z")
    for side in (-1, 1):
        p.box(NAVY, (min(side * 0.72, side * 1.02), -0.20, -0.75), (max(side * 0.72, side * 1.02), 0.20, 0.15), 0.06)
        p.box(LAMP, (side * 0.50 - 0.09, 0.46, 0.50), (side * 0.50 + 0.09, 0.60, 0.68), 0.02)
        p.bar(WHITE, (side * 0.45, -0.50, 0.35), (side * 0.60, -0.62, 0.95), 0.06, 6)
        p.bar(AMBER, (side * 0.60, -0.62, 0.95), (side * 0.25, -0.45, 1.40), 0.05, 6)
        p.turned([(0.0, -0.98), (0.13, -0.96), (0.10, -0.78)], DARK, 8, (side * 0.87, 0, 0), axis="z")
    return p


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for make in (lamp, pod):
        made = make().save()
        print(made.name, sum(len(p.vertices) - 2 for p in made.data.polygons), "triangles")
    bpy.ops.export_scene.gltf(filepath=sys.argv[-1], export_format="GLB", export_yup=True, export_vertex_color="ACTIVE",
                              export_materials="NONE", export_animations=False, export_normals=True, export_all_vertex_colors=True)


if __name__ == "__main__":
    main()
