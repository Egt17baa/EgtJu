"""What moves by itself in the gravity yard: a fish made of plates and light, and a rock that drifts outside.

Run with Blender's Python (pip install bpy==5.3.1), from the root of the repository:

    python tools/blender/yard_life.py assets/vortice/places/yard_life.glb

As hangar_crew.py, whose pieces it uses: one draw each, with the paint in the corners and an alpha of 0 for a light. Only our own
geometry."""
import math
import random
import sys
from pathlib import Path

import bpy  # First: it brings the other two.
import bmesh
from mathutils import Vector, noise

sys.path.insert(0, str(Path(__file__).resolve().parent))
from hangar_crew import CYAN, DARK, Thing  # noqa: E402

PEARL, CORAL, GILT = (0.80, 0.82, 0.84, 1.0), (0.85, 0.24, 0.10, 1.0), (0.75, 0.48, 0.14, 1.0)
GLOW = (0.30, 0.85, 1.0, 0.0)


def _rings(thing, colour_of, rings):
    """A skin through rings of points, from one end to the other. colour_of: of the face that starts at (ring, corner)."""
    made = [[thing.mesh.verts.new(p) for p in ring] for ring in rings]
    size = len(rings[0])
    for i in range(len(rings) - 1):
        for k in range(size):
            quad = [made[i][k], made[i][(k + 1) % size], made[i + 1][(k + 1) % size], made[i + 1][k]]
            face = thing.mesh.faces.new(quad)
            face.smooth = True
            for loop in face.loops:
                loop[thing.paint] = colour_of(i, k)
                loop[thing.parts].uv = (0.0, 0.0)


def _fin(thing, colour, points, thick=0.018):
    """A thin plate, given by its corners (y, z), on the middle of the fish."""
    for side in (1, -1):
        verts = [thing.mesh.verts.new((side * thick, y, z)) for y, z in points]
        face = thing.mesh.faces.new(verts if side > 0 else verts[::-1])
        for loop in face.loops:
            loop[thing.paint] = colour
            loop[thing.parts].uv = (0.0, 0.0)


def fish():
    """It looks to +z, 1.7 m long: overlapping plates, a line of light along each side and long fins."""
    f = Thing("fish")
    stations = [(0.80, 0.02, 0.02), (0.74, 0.09, 0.10), (0.56, 0.17, 0.20), (0.34, 0.215, 0.26), (0.32, 0.19, 0.235), (0.06, 0.20, 0.25),
                (0.04, 0.175, 0.225), (-0.20, 0.155, 0.20), (-0.22, 0.13, 0.175), (-0.44, 0.085, 0.13), (-0.62, 0.03, 0.075), (-0.66, 0.012, 0.05)]
    sides = 14
    rings = [[(w * math.cos(a), h * math.sin(a), z) for a in (2 * math.pi * (k + 0.5) / sides for k in range(sides))] for z, w, h in stations]

    def colour(i, k):
        a = 2 * math.pi * (k + 1) / sides
        if abs(math.sin(a)) < 0.12 and 1 < i < 9:
            return GLOW
        if i in (3, 5, 7):
            return DARK
        return (CORAL if math.sin(a) > 0.35 and i not in (0, 5, 6) else PEARL)

    _rings(f, colour, rings)
    _fin(f, CORAL, [(0.22, 0.30), (0.46, -0.02), (0.40, -0.10), (0.17, -0.20)])
    _fin(f, GLOW, [(0.46, -0.02), (0.49, -0.06), (0.43, -0.13), (0.40, -0.10)], 0.012)
    _fin(f, CORAL, [(0.04, -0.60), (0.40, -1.02), (0.30, -0.98), (0.02, -0.80), (-0.02, -0.80), (-0.30, -0.98), (-0.40, -1.02), (-0.04, -0.60)][:4])
    _fin(f, CORAL, [(-0.02, -0.80), (-0.30, -0.98), (-0.40, -1.02), (-0.04, -0.60)])
    _fin(f, CORAL, [(0.04, -0.60), (0.02, -0.80), (-0.02, -0.80), (-0.04, -0.60)])
    for up in (1, -1):
        _fin(f, GLOW, [(up * 0.40, -1.02), (up * 0.45, -1.07), (up * 0.33, -1.03), (up * 0.30, -0.98)][::up], 0.012)
    # The two fins of the sides, open as wings.
    for side in (1, -1):
        for colour_of, points in ((PEARL, [(0.17, -0.04, 0.34), (0.62, -0.02, 0.02), (0.54, -0.03, -0.08), (0.17, -0.06, 0.12)]),
                                  (GLOW, [(0.62, -0.02, 0.02), (0.67, -0.02, -0.03), (0.58, -0.03, -0.12), (0.54, -0.03, -0.08)])):
            for lift in (0.012, -0.012):
                verts = [f.mesh.verts.new((side * x, y + lift, z)) for x, y, z in points]
                face = f.mesh.faces.new(verts if (side > 0) == (lift > 0) else verts[::-1])
                for loop in face.loops:
                    loop[f.paint] = colour_of
                    loop[f.parts].uv = (0.0, 0.0)
        f.box(DARK, (side * 0.115 - 0.02, 0.03, 0.60), (side * 0.115 + 0.02, 0.10, 0.67), 0.0)
        f.box(CYAN, (side * 0.135 - 0.02, 0.045, 0.615), (side * 0.135 + 0.02, 0.085, 0.655), 0.0)
    f.box(GILT, (-0.03, -0.20, 0.42), (0.03, -0.17, 0.56), 0.0)
    return f


def rock():
    """Of the ring of rubble around the station, with flat faces where it broke."""
    r = Thing("rock")
    made = bmesh.new()
    bmesh.ops.create_icosphere(made, subdivisions=3, radius=1.0)
    dice = random.Random(3)
    cuts = [(Vector((dice.gauss(0, 1), dice.gauss(0, 1), dice.gauss(0, 1))).normalized(), dice.uniform(0.62, 0.9)) for _ in range(11)]
    for v in made.verts:
        p = v.co.copy()
        for way, far in cuts:
            over = p.dot(way) - far
            if over > 0:
                p -= way * over
        v.co = p * (1.0 + 0.10 * noise.noise(p * 2.3)) * Vector((1.25, 0.85, 1.0))
    r._ready(made, (0.30, 0.27, 0.33, 1.0), 0.0)
    return r


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for make in (fish, rock):
        thing = make().save()
        print(thing.name, sum(len(p.vertices) - 2 for p in thing.data.polygons), "triangles")
    bpy.ops.export_scene.gltf(filepath=sys.argv[-1], export_format="GLB", export_yup=True, export_vertex_color="ACTIVE",
                              export_materials="NONE", export_animations=False, export_normals=True, export_all_vertex_colors=True)


main()
