"""The shapes of the gravity yard: its Heart, the islands that float, the galleries, the walls between the ribs and the basins.

Run with Blender's Python (pip install bpy==5.3.1); tools/assetlib/yard.py does it when it needs them:

    python tools/blender/yard.py OUT.npz

Each shape goes to the file as triangles with rounded edges, one group for each material of tools/assetlib/yard.py, which
places them and has their light baked with the rest of the room. Metres, y up. Walls look to +z, and stand on z = 0.
Only our own geometry."""
import math
import sys
from pathlib import Path

import bpy
import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import shapes  # noqa: E402
from shapes import box, drum, lathe, loft, prism, ring, rounded, tube  # noqa: E402

IVORY, WHITE, PETROL, INK, GOLD = "yard_ivory", "yard_white", "yard_petrol", "yard_ink", "yard_gold"
PLANKS, TURF, SOIL, WATER, STEEL = "planks", "turf", "soil", "water", "yard_steel"
VIOLET, AZURE, WARM, HOME = "yard_violet", "yard_azure", "yard_warm", "yard_home"

#: Of each side of the octagon, from rib to rib, and of its wall.
SIDE, HIGH = 18.56, 9.6


class Shape:
    """Solids with a material each. bevel: how much their edges are cut, in metres; steps: in how many faces."""

    def __init__(self):
        self.parts = {}

    def add(self, material, solid, bevel=0.03, steps=2, smooth=38.0):
        thing = solid.thing
        if bevel > 0.0:
            cut = thing.modifiers.new("edges", "BEVEL")
            cut.width, cut.segments, cut.limit_method, cut.angle_limit = bevel, steps, "ANGLE", math.radians(32)
            cut.use_clamp_overlap = True
        graph = bpy.context.evaluated_depsgraph_get()
        mesh = bpy.data.meshes.new_from_object(thing.evaluated_get(graph))
        for face in mesh.polygons:
            face.use_smooth = True
        mesh.set_sharp_from_angle(angle=math.radians(smooth))
        whole = bpy.data.objects.new("whole", mesh)
        bpy.context.scene.collection.objects.link(whole)
        if bevel > 0.0:
            # The flat faces keep their own way, and only their edges turn.
            weigh = whole.modifiers.new("weigh", "WEIGHTED_NORMAL")
            weigh.keep_sharp, weigh.weight = True, 100
            graph = bpy.context.evaluated_depsgraph_get()
            mesh = bpy.data.meshes.new_from_object(whole.evaluated_get(graph))
        mesh.calc_loop_triangles()
        count = len(mesh.loop_triangles)
        loops, corners = np.empty(count * 3, np.int32), np.empty(count * 3, np.int32)
        mesh.loop_triangles.foreach_get("loops", loops)
        mesh.loop_triangles.foreach_get("vertices", corners)
        points = np.empty(len(mesh.vertices) * 3, np.float32)
        mesh.vertices.foreach_get("co", points)
        normals = np.empty(len(mesh.loops) * 3, np.float32)
        mesh.corner_normals.foreach_get("vector", normals)
        p, n = points.reshape(-1, 3)[corners], normals.reshape(-1, 3)[loops]
        old = self.parts.get(material)
        self.parts[material] = (p, n) if old is None else (np.concatenate([old[0], p]), np.concatenate([old[1], n]))

    def around(self, material, make, count, start=0.0, **how):
        """The same solid, turned that many times about y."""
        for k in range(count):
            self.add(material, make().turn("y", start + 360.0 * k / count), **how)


def section(radius, thick, wide, corner):
    """A closed profile for lathe(): a rounded box at that radius."""
    return rounded([(radius - thick / 2, -wide / 2), (radius + thick / 2, -wide / 2), (radius + thick / 2, wide / 2), (radius - thick / 2, wide / 2)], corner,
                   4 if min(thick, wide) > 0.2 else 2)


def heart_ring(radius, wide, clamps):
    """One of the rings of the Heart, around y: white, with a channel of light inside, and clamps that hold it."""
    s = Shape()
    s.add(WHITE, lathe(section(radius, 0.30, wide, 0.09), "y", 72), 0.0)
    s.add(INK, lathe(section(radius - 0.14, 0.10, wide * 0.56, 0.03), "y", 72), 0.0)
    s.add(VIOLET, lathe(section(radius - 0.175, 0.06, wide * 0.24, 0.02), "y", 72), 0.0)
    for up in (-1, 1):
        s.add(GOLD, lathe(section(radius + 0.03, 0.30, 0.05, 0.02), "y", 72).move(0, up * wide * 0.33, 0), 0.0)
    s.around(PETROL, lambda: box(0.44, wide + 0.16, 0.42, (0, 0, radius), 0.0), clamps, bevel=0.05)
    s.around(GOLD, lambda: drum(0.10, 0.0, 0.06, "z", 14, (0, 0, radius + 0.20)), clamps, bevel=0.015)
    # The two shafts it turns on, that reach the next ring.
    s.around(STEEL, lambda: drum(0.13, 0.0, 0.62, "z", 16, (0, 0, radius + 0.1)), 2, 90.0, bevel=0.02)
    return s


def heart_core():
    s = Shape()
    # A crystal of eight sides, and what holds it.
    s.add(VIOLET, lathe([(0.0, -1.05), (0.52, -0.25), (0.60, 0.10), (0.34, 0.72), (0.0, 1.05)], "y", 8), 0.03, smooth=10.0)
    for up in (-1, 1):
        s.add(GOLD, lathe(section(0.62 if up < 0 else 0.50, 0.09, 0.10, 0.03), "y", 40).move(0, up * 0.32, 0), 0.0)
    for k in range(4):
        s.add(WHITE, tube(shapes.curve([(0.20, -1.25, 0), (0.70, -0.75, 0), (0.80, 0.0, 0), (0.62, 0.7, 0), (0.16, 1.25, 0)], 18), 0.055, 10).turn("y", 45 + 90 * k), 0.0)
    for up in (-1, 1):
        s.add(PETROL, drum(0.24, -0.10, 0.10, "y", 24, (0, up * 1.28, 0), 0.03), 0.0)
    return s


def island(half):
    """A garden that floats: a rim to stand by, earth, and under it the hull with what holds it up. Its top is y = 0."""
    s = Shape()
    corner = half * 0.42
    around = lambda out: [(-half - out, -half - out), (half + out, -half - out), (half + out, half + out), (-half - out, half + out)]
    ringed = lambda out, inner, low, high: prism(around(out), low, high, "y", corner + out) - prism(around(inner), low - 1, high + 1, "y", corner + inner)
    s.add(IVORY, ringed(0.0, -0.42, -0.46, 0.0), 0.05)
    s.add(TURF, prism(around(-0.40), -0.30, -0.035, "y", corner - 0.40), 0.0)
    s.add(INK, ringed(-0.05, -0.30, -0.60, -0.44), 0.0)
    s.add(AZURE, ringed(-0.02, -0.20, -0.555, -0.495), 0.0)
    s.add(PETROL, ringed(0.02, -0.5, -0.86, -0.60), 0.04)
    k = half
    hull = loft("y", [(-1.62, (0, 0), (k * 0.20,) * 4, 2.6), (-1.40, (0, 0), (k * 0.34,) * 4, 2.8), (-1.10, (0, 0), (k * 0.72,) * 4, 3.4),
                      (-0.84, (0, 0), (k * 0.95,) * 4, 4.2), (-0.70, (0, 0), (k * 0.95,) * 4, 4.2)], 0.0, 56, 14, (0.0, 0.0))
    s.add(WHITE, hull, 0.0, smooth=50.0)
    # Ribs along the hull, and the ring that pushes.
    fin = [(k * 0.24, -1.72), (k * 0.42, -1.50), (k * 0.80, -1.20), (k * 0.99, -0.92), (k * 0.99, -0.72), (k * 0.70, -0.72), (k * 0.24, -1.30)]
    s.around(PETROL, lambda: prism([(y, r) for r, y in fin], -0.07, 0.07, "x"), 8, 22.5, bevel=0.025)
    s.add(GOLD, lathe(section(k * 0.27, 0.12, 0.16, 0.04), "y", 48).move(0, -1.62, 0), 0.0)
    s.add(AZURE, drum(k * 0.22, -1.70, -1.60, "y", 40), 0.0)
    return s


#: Of the galleries: how long, how deep up to the wall, how thick what is stood on, and how far its base is behind its edge.
GALLERY_LONG, GALLERY_DEEP, GALLERY_HIGH, GALLERY_THICK, GALLERY_BACK = 16.4, 6.8, 4.2, 0.45, 1.2


def gallery():
    """It looks to +z: its edge is at z = 0, and the wall behind it at -GALLERY_DEEP. Its middle is x = 0."""
    s = Shape()
    half, top, low = GALLERY_LONG / 2, GALLERY_HIGH, GALLERY_HIGH - GALLERY_THICK
    # What is stood on: boards, with a white edge around, and a line of light under it.
    s.add(PLANKS, box(2 * half - 0.9, 0.10, GALLERY_DEEP - 0.6, (0, top - 0.055, -GALLERY_DEEP / 2 - 0.2)), 0.0)
    edge = [(0.0, low + 0.06), (0.0, top - 0.10), (-0.10, top), (-0.50, top), (-0.50, low), (-0.06, low)]
    s.add(IVORY, prism([(y, z) for z, y in edge], -half, half, "x"), 0.02)
    for side in (-1, 1):
        s.add(IVORY, box(0.46, GALLERY_THICK, GALLERY_DEEP - 0.45, (side * (half - 0.23), top - GALLERY_THICK / 2, -GALLERY_DEEP / 2 - 0.225)), 0.05)
    s.add(INK, box(2 * half - 0.6, 0.20, 0.08, (0, top - 0.23, 0.0)), 0.0)
    s.add(AZURE, box(2 * half - 0.8, 0.07, 0.08, (0, top - 0.23, 0.02)), 0.0)
    s.add(PETROL, box(2 * half - 0.8, 0.12, GALLERY_DEEP - 0.6, (0, low + 0.04, -GALLERY_DEEP / 2 - 0.1)), 0.0)
    # Its base, that stands back: niches between pillars.
    z = -GALLERY_BACK
    count, wide = 4, (2 * half - 1.0) / 4
    wall = box(2 * half, low, 0.5, (0, low / 2, z - 0.25))
    for k in range(count):
        x = (k - (count - 1) / 2) * wide
        w, h = wide * 0.36, 2.95
        arch = lambda out: prism(rounded([(x - w - out, 0.32 - out), (x + w + out, 0.32 - out), (x + w + out, h + out), (x - w - out, h + out)], 0.62 + out, 7), z - 0.9, z + 0.3, "z")
        wall = wall - arch(0.0)
        s.add(GOLD, (arch(0.10) & box(9, 9, 0.12, (x, 2, z))) - arch(0.0), 0.02)
        # At the back of each one, a light of its own over a bed of ferns.
        s.add(PETROL, box(2 * w + 0.4, h + 0.3, 0.1, (x, h / 2 + 0.2, z - 0.86)), 0.0)
        s.add(WARM, box(2 * w - 0.9, 0.10, 0.10, (x, h - 0.16, z - 0.42)), 0.02)
        s.add(IVORY, box(2 * w, 0.62, 0.46, (x, 0.50, z - 0.40)), 0.05)
        s.add(SOIL, box(2 * w - 0.16, 0.06, 0.32, (x, 0.81, z - 0.40)), 0.0)
    s.add(IVORY, wall, 0.03)
    s.add(PETROL, box(2 * half + 0.02, 0.30, 0.56, (0, 0.15, z - 0.24)), 0.04)
    # Brackets under the edge.
    bracket = [(z + 0.02, 1.9), (z + 0.16, 1.9), (z + 0.34, 2.7), (-0.42, low - 0.10), (-0.14, low - 0.04), (-0.14, low + 0.02), (z + 0.02, low + 0.02)]
    for k in range(count + 1):
        x = (k - count / 2) * wide
        s.add(PETROL, prism([(y, d) for d, y in bracket], x - 0.13, x + 0.13, "x"), 0.035)
        s.add(GOLD, box(0.34, 0.16, 0.06, (x, 1.98, z + 0.17)), 0.02)
    # The two ends, closed.
    for side in (-1, 1):
        s.add(IVORY, box(0.5, low, GALLERY_DEEP - GALLERY_BACK, (side * (half - 0.25), low / 2, -(GALLERY_DEEP + GALLERY_BACK) / 2)), 0.05)
        s.add(PETROL, box(0.56, 0.30, GALLERY_DEEP - GALLERY_BACK, (side * (half - 0.25), 0.15, -(GALLERY_DEEP + GALLERY_BACK) / 2 + 0.03)), 0.04)
    # Its planter, against the wall.
    s.add(IVORY, box(2 * half - 1.6, 0.62, 1.5, (0, top + 0.31, -GALLERY_DEEP + 0.80)), 0.07)
    s.add(GOLD, box(2 * half - 1.56, 0.06, 1.54, (0, top + 0.12, -GALLERY_DEEP + 0.80)), 0.0)
    s.add(SOIL, box(2 * half - 1.9, 0.05, 1.2, (0, top + 0.62, -GALLERY_DEEP + 0.80)), 0.0)
    return s


WALK = 6.6


def wall(kind):
    """What is between two ribs: a storey of niches, a walk with its rail, and windows over it. kind: "plain", "high" for the
    one behind a gallery, or "gate"."""
    s = Shape()
    half = SIDE / 2 - 0.5
    body = box(2 * half + 1.6, HIGH, 0.6, (0, HIGH / 2, -0.3))
    arch = lambda x, w, low, high, out=0.0, deep=0.5: prism(rounded([(x - w - out, low - out), (x + w + out, low - out), (x + w + out, high + out), (x - w - out, high + out)],
                                                                    min(w * 0.55, (high - low) * 0.45) + out, 8), -deep, 0.4, "z")
    holes = []
    if kind == "plain":
        holes += [(x, 2.15, 0.55, 5.0, "niche") for x in (-5.6, 0.0, 5.6)]
    elif kind == "gate":
        holes += [(x, 1.7, 0.55, 5.0, "niche") for x in (-6.5, 6.5)] + [(0.0, 3.1, -0.6, 5.3, "door")]
    else:
        holes += [(x, 1.75, 4.95, 6.15, "slit") for x in (-5.4, 0.0, 5.4)]
    holes += [(x, 1.65, 7.55, 9.05, "home") for x in (-6.3, -2.1, 2.1, 6.3)]
    for x, w, low, high, what in holes:
        body = body - arch(x, w, low, high)
        s.add(GOLD if what in ("niche", "door") else PETROL, (arch(x, w, low, high, 0.13, 0.05) & box(30, 20, 0.16, (0, 4, 0.02))) - arch(x, w, low, high), 0.025)
        if what == "home":
            s.add(HOME, box(2 * w, high - low, 0.04, (x, (low + high) / 2, -0.44)), 0.0)
            for dx in (-w / 3, w / 3):
                s.add(PETROL, box(0.07, high - low, 0.10, (x + dx, (low + high) / 2, -0.38)), 0.0)
        elif what == "slit":
            s.add(PETROL, box(2 * w, high - low, 0.04, (x, (low + high) / 2, -0.46)), 0.0)
            s.add(WARM, box(2 * w - 0.8, 0.09, 0.08, (x, high - 0.18, -0.34)), 0.02)
        elif what == "niche":
            s.add(PETROL, box(2 * w, high - low, 0.04, (x, (low + high) / 2, -0.46)), 0.0)
            s.add(AZURE, box(0.07, 2.4, 0.07, (x - w + 0.22, 2.9, -0.36)), 0.02)
            s.add(AZURE, box(0.07, 2.4, 0.07, (x + w - 0.22, 2.9, -0.36)), 0.02)
            s.add(IVORY, box(2 * w + 0.3, 0.72, 0.85, (x, 0.36, 0.02)), 0.06)
            s.add(SOIL, box(2 * w + 0.02, 0.05, 0.6, (x, 0.72, 0.02)), 0.0)
        else:
            # Two leaves that close on a round lock.
            for side in (-1, 1):
                leaf = arch(0.0, w - 0.06, -0.6, high - 0.06, 0.0, 0.40) & box(w, 12, 0.18, (side * (w / 2 + 0.02), 4, -0.30))
                s.add(WHITE, leaf, 0.03)
                for y in (1.0, 4.2):
                    s.add(PETROL, box(w * 0.62, 0.5, 0.08, (side * w * 0.48, y, -0.20)), 0.03)
            s.add(GOLD, lathe(section(0.86, 0.22, 0.26, 0.06), "z", 48, (0, 2.6, -0.16)), 0.0)
            s.add(PETROL, drum(0.76, -0.24, -0.08, "z", 40, (0, 2.6, 0), 0.04), 0.0)
            s.add(AZURE, lathe(section(0.46, 0.09, 0.10, 0.03), "z", 40, (0, 2.6, -0.07)), 0.0)
            s.add(AZURE, box(0.07, 1.4, 0.05, (0, 0.85, -0.20)), 0.0)
            s.add(AZURE, box(0.07, 1.2, 0.05, (0, 4.3, -0.20)), 0.0)
    s.add(IVORY, body, 0.03)
    if kind != "high":
        s.add(PETROL, box(2 * half + 1.6, 0.34, 0.5, (0, 0.17, -0.15)), 0.04) if kind == "plain" else [
            s.add(PETROL, box(half - 3.1 + 0.8, 0.34, 0.5, (side * (half + 0.8 + 3.1) / 2, 0.17, -0.15)), 0.04) for side in (-1, 1)]
    # The walk of the robots, with its rail.
    s.add(WHITE, box(2 * half + 1.4, 0.24, 1.45, (0, WALK - 0.12, 0.55)), 0.05)
    s.add(INK, box(2 * half + 1.0, 0.10, 0.06, (0, WALK - 0.13, 1.27)), 0.0)
    s.add(WARM, box(2 * half + 0.8, 0.05, 0.06, (0, WALK - 0.13, 1.285)), 0.0)
    s.add(GOLD, tube([(-half - 0.6, WALK + 0.86, 1.18), (half + 0.6, WALK + 0.86, 1.18)], 0.045, 8), 0.0)
    for x in np.linspace(-half - 0.4, half + 0.4, 9):
        s.add(PETROL, box(0.07, 0.86, 0.07, (x, WALK + 0.43, 1.18)), 0.0)
    for x in np.linspace(-half + 0.4, half - 0.4, 5):
        s.add(PETROL, prism([(WALK - 0.24, 0.0), (WALK - 0.24, 1.1), (WALK - 0.42, 1.1), (WALK - 1.15, 0.12), (WALK - 1.15, 0.0)], x - 0.10, x + 0.10, "x"), 0.03)
    # The cornice where the roof begins.
    s.add(WHITE, prism([(HIGH - 0.35, -0.1), (HIGH - 0.35, 0.22), (HIGH - 0.1, 0.5), (HIGH + 0.2, 0.5), (HIGH + 0.2, -0.1)], -half - 0.8, half + 0.8, "x"), 0.04)
    s.add(AZURE, box(2 * half, 0.06, 0.05, (0, HIGH + 0.05, 0.50)), 0.0)
    return s


def glass():
    """The frame of a great window: a low sill, two mullions and one bar across."""
    s = Shape()
    half = SIDE / 2 - 0.5
    s.add(IVORY, prism([(0.0, -0.4), (0.0, 0.42), (0.62, 0.42), (0.85, 0.16), (0.85, -0.4)], -half - 0.8, half + 0.8, "x"), 0.05)
    s.add(PETROL, box(2 * half + 1.6, 0.26, 0.9, (0, 0.13, 0.01)), 0.04)
    s.add(AZURE, box(2 * half, 0.06, 0.05, (0, 0.44, 0.42)), 0.0)
    for x in (-3.0, 3.0):
        s.add(WHITE, box(0.22, HIGH - 0.8, 0.34, (x, HIGH / 2 + 0.4, -0.05)), 0.05)
        s.add(GOLD, box(0.30, 0.16, 0.40, (x, 1.0, -0.05)), 0.03)
    s.add(WHITE, box(2 * half + 1.0, 0.18, 0.26, (0, 6.6, -0.05)), 0.04)
    s.add(WHITE, prism([(HIGH - 0.30, -0.3), (HIGH - 0.30, 0.22), (HIGH - 0.05, 0.42), (HIGH + 0.2, 0.42), (HIGH + 0.2, -0.3)], -half - 0.8, half + 0.8, "x"), 0.04)
    s.add(AZURE, box(2 * half, 0.06, 0.05, (0, HIGH + 0.05, 0.42)), 0.0)
    return s


def basin():
    """Its water goes up."""
    s = Shape()
    s.add(IVORY, lathe([(0.9, 0.0), (1.42, 0.0), (1.62, 0.34), (1.70, 0.62), (1.62, 0.70), (1.30, 0.70), (1.22, 0.60), (1.10, 0.30)], "y", 56), 0.025)
    s.add(GOLD, lathe(section(1.635, 0.10, 0.07, 0.02), "y", 56).move(0, 0.42, 0), 0.0)
    s.add(WATER, drum(1.25, 0.40, 0.56, "y", 48), 0.0)
    s.add(PETROL, drum(0.50, 0.0, 0.66, "y", 32, edge=0.05), 0.0)
    s.add(AZURE, lathe(section(0.34, 0.10, 0.08, 0.02), "y", 32).move(0, 0.68, 0), 0.0)
    return s


def oculus():
    """The ring where all the ribs meet, around y = 0."""
    s = Shape()
    s.add(WHITE, lathe(section(5.2, 0.7, 0.9, 0.16), "y", 64), 0.0)
    s.add(PETROL, lathe(section(4.84, 0.12, 0.66, 0.03), "y", 64), 0.0)
    s.add(WARM, lathe(section(4.95, 0.26, 0.05, 0.02), "y", 64).move(0, -0.45, 0), 0.0)
    s.add(GOLD, lathe(section(5.5, 0.14, 0.12, 0.04), "y", 64).move(0, -0.30, 0), 0.0)
    return s


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    made = {"ring_a": heart_ring(3.15, 0.62, 8), "ring_b": heart_ring(2.45, 0.54, 6), "ring_c": heart_ring(1.80, 0.46, 6), "core": heart_core(),
            "island_low": island(2.9), "island_high": island(2.7), "gallery": gallery(), "wall_plain": wall("plain"), "wall_high": wall("high"),
            "wall_gate": wall("gate"), "glass": glass(), "basin": basin(), "oculus": oculus()}
    out = {}
    for name, shape in made.items():
        print(name, {material: len(p) // 3 for material, (p, _) in shape.parts.items()}, sum(len(p) for p, _ in shape.parts.values()) // 3)
        for material, (p, n) in shape.parts.items():
            out["%s/%s/p" % (name, material)], out["%s/%s/n" % (name, material)] = p.astype(np.float32), n.astype(np.float32)
    np.savez_compressed(sys.argv[-1], **out)


if __name__ == "__main__":
    main()
