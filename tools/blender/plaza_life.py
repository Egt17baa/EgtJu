"""What lives in the plaza: the robots that look after its garden, its doves, the balloon that waters it, the clothes that dry and the
water of its fountain.

Run with Blender's Python (pip install bpy==5.3.1), from the root of the repository:

    python tools/blender/plaza_life.py assets/vortice/places/plaza_life.glb

Each one is a mesh, so that all there are of it are a draw. The color of the paint is in the corners, and an alpha of 0 there is a light; u says
which part it is and v how far along it, for src/levels/plaza_life.gdshader to move it. Metres, y up, the front to +z in the game. Only our
own geometry."""
import math
import sys
from pathlib import Path

import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from hangar_crew import Thing  # noqa: E402

CLAY = (0.52, 0.17, 0.075, 1.0)
CLAY_LIGHT = (0.66, 0.27, 0.13, 1.0)
WHITE = (0.74, 0.76, 0.76, 1.0)
TEAL = (0.03, 0.27, 0.27, 1.0)
DARK = (0.045, 0.055, 0.07, 1.0)
STEEL = (0.30, 0.33, 0.36, 1.0)
SOIL = (0.05, 0.030, 0.018, 1.0)
GREEN = (0.06, 0.24, 0.035, 1.0)
LIGHT_GREEN = (0.15, 0.40, 0.05, 1.0)
YELLOW = (0.90, 0.55, 0.03, 1.0)
ROSE = (0.78, 0.12, 0.26, 1.0)
MINT = (0.20, 1.0, 0.70, 0.0)
WARM = (1.0, 0.72, 0.36, 0.0)
#: u of each part. The same in the shader.
STILL, HIDES, WING, CLOTH, ARM = 0.0, 0.25, 0.5, 0.75, 1.0


class Alive(Thing):
    """A thing with what turns around an axis, leaves and sheets."""

    def skin(self, rows, colour, closed=True, v=None):
        """Between rings of points. colour: one, or one for each stretch."""
        made = [[self.mesh.verts.new(Vector(p) + self.offset) for p in row] for row in rows]
        count = len(rows[0])
        for i in range(len(rows) - 1):
            ink = colour[i] if isinstance(colour, list) else colour
            for k in range(count if closed else count - 1):
                n = (k + 1) % count
                corners = [(made[i][k], i), (made[i][n], i), (made[i + 1][n], i + 1), (made[i + 1][k], i + 1)]
                face = self.mesh.faces.new([c for c, _ in corners])
                face.smooth = True
                for loop, (_, row) in zip(face.loops, corners):
                    loop[self.paint] = ink
                    loop[self.parts].uv = (self.part, v[row] if v else 0.0)

    def turned(self, profile, colour, sides=12, at=(0, 0, 0), axis="y", squash=(1, 1), v=None):
        """profile: (radius, along) from below. axis: y or z. v: of each ring."""
        rows = []
        for r, y in profile:
            ring = [(math.cos(-a) * max(r, 1e-4) * squash[0], y, math.sin(-a) * max(r, 1e-4) * squash[1]) for a in [k * 2 * math.pi / sides for k in range(sides)]]
            rows.append([(x + at[0], h + at[1], z + at[2]) if axis == "y" else (x + at[0], -z + at[1], h + at[2]) for x, h, z in ring])
        self.skin(rows, colour, True, v)

    def leaf(self, colour, base, way, side, long, wide, v=0.0):
        """A pointed one, seen from both sides."""
        base, way, side = Vector(base) + self.offset, Vector(way).normalized(), Vector(side).normalized()
        points = [base, base + way * long * 0.45 + side * wide / 2, base + way * long, base + way * long * 0.45 - side * wide / 2]
        for order in ((0, 1, 2, 3), (3, 2, 1, 0)):
            face = self.mesh.faces.new([self.mesh.verts.new(points[i]) for i in order])
            for loop in face.loops:
                loop[self.paint] = colour
                loop[self.parts].uv = (self.part, v)


def gardener():
    """A flowerpot that rolls on a ball. In it, a head with two eyes and a flower on top, and two arms with a watering can: they all go down
    into the pot when there is something to fear, and then it is a plant like the others."""
    g = Alive("gardener")
    g.turned([(0.0, 0.0), (0.11, 0.03), (0.15, 0.11), (0.13, 0.19), (0.0, 0.2)], DARK, 10)
    g.turned([(0.10, 0.17), (0.20, 0.17), (0.215, 0.24), (0.285, 0.52)], [STEEL, CLAY, CLAY], 14)
    g.turned([(0.285, 0.52), (0.32, 0.52), (0.33, 0.62), (0.285, 0.63), (0.27, 0.57)], [CLAY, CLAY_LIGHT, CLAY_LIGHT, CLAY], 14)
    g.turned([(0.262, 0.335), (0.266, 0.38)], TEAL, 14)
    g.turned([(0.272, 0.575), (0.0, 0.59)], SOIL, 14)
    for k in range(7):
        # What grows around it: it stays when it hides.
        a = k * 2 * math.pi / 7 + 0.3
        out = (math.cos(a), 0.55, math.sin(a))
        g.leaf(GREEN if k % 2 else LIGHT_GREEN, (math.cos(a) * 0.17, 0.57, math.sin(a) * 0.17), out, (-math.sin(a), 0.0, math.cos(a)), 0.21, 0.10)
    g.part = HIDES
    g.turned([(0.045, 0.52), (0.04, 0.72)], STEEL, 8)
    g.turned([(0.0, 0.70), (0.13, 0.715), (0.19, 0.78), (0.195, 0.87), (0.15, 0.95), (0.06, 0.985), (0.0, 0.99)], WHITE, 14)
    g.box(DARK, (-0.125, 0.79, 0.12), (0.125, 0.90, 0.19), 0.03)
    for x in (-0.06, 0.06):
        g.box(MINT, (x - 0.022, 0.82, 0.185), (x + 0.022, 0.875, 0.2), 0.008)
    g.bar(GREEN, (0, 0.97, 0), (0.02, 1.13, -0.01), 0.010, 5)
    for k in range(7):
        a = k * 2 * math.pi / 7
        g.leaf(YELLOW, (0.02 + math.cos(a) * 0.015, 1.135, -0.01 + math.sin(a) * 0.015), (math.cos(a), 0.35, math.sin(a)), (-math.sin(a), 0, math.cos(a)), 0.095, 0.060)
    g.turned([(0.03, 1.13), (0.022, 1.155), (0.0, 1.165)], CLAY_LIGHT, 7, (0.02, 0, -0.01))
    g.part = ARM
    for side in (-1, 1):
        g.bar(STEEL, (side * 0.10, 0.63, 0.06), (side * 0.27, 0.70, 0.20), 0.022, 6)
        g.bar(WHITE, (side * 0.27, 0.70, 0.20), (side * 0.10, 0.66, 0.40), 0.026, 6)
    # The can, and the rose of its spout.
    g.turned([(0.0, 0.52), (0.085, 0.52), (0.08, 0.68), (0.06, 0.69), (0.0, 0.67)], TEAL, 10, (0, 0, 0.42))
    g.bar(TEAL, (0, 0.55, 0.49), (0, 0.70, 0.66), 0.014, 5)
    g.bar(STEEL, (0, 0.69, 0.65), (0, 0.72, 0.69), 0.032, 7)
    return g


def dove():
    """0.34 from its beak to its tail. Its wings are open; v is how far a point of them is from the body."""
    d = Alive("dove")
    body = (0.80, 0.80, 0.78, 1.0)
    d.turned([(0.0, -0.13), (0.035, -0.10), (0.055, -0.02), (0.05, 0.05), (0.028, 0.10), (0.0, 0.12)], body, 8, axis="z", squash=(0.9, 1.0))
    d.turned([(0.0, 0.085), (0.03, 0.095), (0.034, 0.125), (0.02, 0.15), (0.0, 0.16)], body, 8, (0, 0.035, 0), axis="z")
    d.leaf((0.85, 0.35, 0.10, 1.0), (0, 0.035, 0.15), (0, -0.15, 1), (1, 0, 0), 0.035, 0.016)
    for x in (-1, 1):
        d.box(DARK, (x * 0.027 - 0.004, 0.045, 0.125), (x * 0.027 + 0.004, 0.055, 0.135), 0.0)
    for x in (-0.35, 0.0, 0.35):
        d.leaf((0.60, 0.64, 0.68, 1.0), (0, 0.0, -0.10), (x, 0.05, -1), (1, 0, 0.2), 0.13, 0.05)
    d.part = WING
    for side in (-1, 1):
        rows = [[(side * x, 0.02 + y, z0), (side * x, 0.02 + y, z1)] for x, y, z0, z1 in ((0.03, 0.0, -0.06, 0.055), (0.12, 0.012, -0.075, 0.06), (0.21, 0.010, -0.085, 0.03), (0.30, 0.0, -0.075, -0.045))]
        far = [0.0, 0.33, 0.68, 1.0]
        inks = [body, (0.72, 0.74, 0.76, 1.0), (0.50, 0.54, 0.60, 1.0)]
        for order in (1, -1):
            d.skin([row[::order] for row in rows], inks, False, far)
    return d


def balloon():
    """What makes the rain: a long white balloon with its fins, and under it a garden in a boat with a pipe full of holes at each side. 8.4 long."""
    b = Alive("balloon")
    rows = [(0.02, -4.2), (0.55, -3.9), (1.02, -3.0), (1.32, -1.6), (1.42, 0.0), (1.34, 1.5), (1.05, 2.8), (0.62, 3.7), (0.02, 4.15)]
    stripe = [WHITE, TEAL, WHITE, WHITE, WHITE, WHITE, CLAY_LIGHT, WHITE]
    b.turned(rows, stripe, 20, axis="z", squash=(1.0, 0.92))
    b.turned([(1.44, -0.12), (1.47, 0.0), (1.44, 0.12)], YELLOW, 20, axis="z", squash=(1.0, 0.92))
    for a in (90, 210, 330):
        x, y = math.cos(math.radians(a)), math.sin(math.radians(a))
        for thick in (0.03, -0.03):
            p = [(x * r - y * thick, y * r + x * thick, z) for r, z in ((0.55, -2.9), (1.75, -3.9), (1.75, -4.6), (0.25, -4.15))]
            b.skin([[p[0], p[1]], [p[3], p[2]]] if thick > 0 else [[p[1], p[0]], [p[2], p[3]]], TEAL, False)
    low = -2.15
    for z in (-1.1, 1.1):
        for x in (-0.5, 0.5):
            b.bar(DARK, (x, low + 0.5, z), (x * 1.5, -1.0, z * 1.3), 0.022, 4)
    # The boat.
    outline = lambda y, k: [(math.cos(-a) * 0.62 * k, y, math.sin(-a) * 1.75 * k) for a in [i * 2 * math.pi / 16 for i in range(16)]]
    b.skin([outline(low, 0.02), outline(low, 0.70), outline(low + 0.42, 0.98), outline(low + 0.52, 1.02), outline(low + 0.52, 0.92), outline(low + 0.44, 0.9), outline(low + 0.46, 0.02)],
           [CLAY, CLAY, CLAY_LIGHT, CLAY_LIGHT, CLAY, SOIL])
    for i in range(46):
        a, r = i * 2.4, math.sqrt((i + 0.5) / 46)
        x, z = math.cos(a) * r * 0.58, math.sin(a) * r * 1.65
        out = (math.cos(a) * 0.55 * r, 1.0, math.sin(a) * 0.55 * r)
        ink = (GREEN, LIGHT_GREEN, ROSE, GREEN, YELLOW, LIGHT_GREEN)[i % 6]
        b.leaf(ink, (x, low + 0.44, z), out, (math.sin(a * 3), 0, math.cos(a * 3)), 0.42 if ink in (GREEN, LIGHT_GREEN) else 0.52, 0.2)
        if r > 0.9:
            # Some of it hangs.
            b.leaf(LIGHT_GREEN, (x * 1.07, low + 0.50, z * 1.07), (math.cos(a) * 0.25, -1.0, math.sin(a) * 0.25), (-math.sin(a), 0, math.cos(a)), 0.62, 0.17)
    for side in (-1, 1):
        b.bar(STEEL, (side * 0.95, low + 0.12, -1.5), (side * 0.95, low + 0.12, 1.5), 0.04, 6)
        for z in (-0.9, 0.9):
            b.bar(STEEL, (side * 0.5, low + 0.2, z), (side * 0.95, low + 0.12, z), 0.025, 5)
        b.box(WARM, (side * 0.50 - 0.06, low + 0.24, 1.35), (side * 0.50 + 0.06, low + 0.36, 1.47), 0.02)
    # Two fans push it, without haste.
    for side in (-1, 1):
        b.turned([(0.20, -0.16), (0.24, -0.08), (0.24, 0.10), (0.20, 0.16)], DARK, 10, (side * 1.15, low + 0.75, -1.55), axis="z")
        b.bar(STEEL, (side * 0.55, low + 0.5, -1.45), (side * 1.0, low + 0.72, -1.55), 0.03, 5)
        b.box(STEEL, (side * 1.15 - 0.19, low + 0.73, -1.57), (side * 1.15 + 0.19, low + 0.77, -1.53), 0.0)
    return b


def clothes():
    """A line of them, 3.40 long, that hangs from y = 0. v: how far each point is from the line."""
    c = Alive("clothes")
    c.part = CLOTH
    inks = ((0.80, 0.78, 0.72, 1.0), (0.05, 0.17, 0.55, 1.0), (0.90, 0.52, 0.07, 1.0), (0.78, 0.15, 0.25, 1.0), (0.80, 0.80, 0.78, 1.0), (0.03, 0.30, 0.30, 1.0))
    left = -1.62
    for ink, wide, high, sleeves in zip(inks, (0.66, 0.44, 0.60, 0.42, 0.52, 0.36), (0.92, 0.62, 0.55, 0.60, 0.82, 0.50), (False, True, False, True, False, False)):
        sag = lambda x: -0.09 * (1 - (x / 1.7) ** 2)
        rows = [[(x, sag(x) - high * t, 0.0) for x in (left, left + wide / 3, left + wide * 2 / 3, left + wide)] for t in (0.0, 0.3, 0.65, 1.0)]
        for order in (1, -1):
            c.skin([row[::order] for row in rows], ink, False, [0.0, 0.3, 0.65, 1.0])
        if sleeves:
            for side, x in ((-1, left), (1, left + wide)):
                c.leaf(ink, (x - side * 0.03, sag(x) - 0.07, 0.0), (side * 0.7, -0.8, 0), (0.8, side * 0.7, 0), 0.24, 0.16, 0.25)
        left += wide + 0.055
    return c


def water():
    """What runs in the fountain: the jet, and the two sheets that fall from a bowl to the next one; and in the channel that takes it to the
    lemon tree. v: how far it has gone; u: 0 for what falls, 0.5 for the rings where it lands, 0.75 for the
    stones that it wets, where v goes from wet to dry, and 1 for the channel."""
    w = Alive("water")
    ink = (1.0, 1.0, 1.0, 1.0)
    w.turned([(0.02, 2.0), (0.035, 2.16), (0.10, 2.27), (0.19, 2.22), (0.27, 2.02), (0.31, 1.78)], ink, 16, v=[0.0, 0.12, 0.25, 0.42, 0.68, 1.0])
    w.turned([(0.41, 1.80), (0.47, 1.77), (0.53, 1.62), (0.57, 1.40), (0.60, 1.16)], ink, 28, v=[0.0, 0.12, 0.36, 0.66, 1.0])
    w.turned([(0.89, 1.20), (0.96, 1.17), (1.04, 0.98), (1.09, 0.70), (1.12, 0.37)], ink, 28, v=[0.0, 0.12, 0.36, 0.66, 1.0])
    w.part = 0.5
    for y, r0, r1 in ((1.16, 0.36, 0.82), (0.37, 0.75, 1.50)):
        w.turned([(r1, y), (r0, y)], ink, 28, v=[1.0, 0.0])
    w.part = 0.75
    w.turned([(2.9, 0.010), (1.72, 0.010)], ink, 28, v=[1.0, 0.0])
    # From FOUNTAIN to LEMON, in tools/assetlib/plaza.py.
    w.part = 1.0
    x, z = -13.0, 14.0
    far = math.hypot(x, z)
    x, z = x / far, z / far
    w.skin([[(x * d - z * side, 0.012, z * d + x * side) for side in (0.21, -0.21)] for d in (4.62, far - 3.4)], ink, False, v=[0.0, 1.0])
    return w


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for make in (gardener, dove, balloon, clothes, water):
        thing = make()
        made = thing.save()
        print(made.name, sum(len(p.vertices) - 2 for p in made.data.polygons), "triangles")
    bpy.ops.export_scene.gltf(filepath=sys.argv[-1], export_format="GLB", export_yup=True, export_vertex_color="ACTIVE",
                              export_materials="NONE", export_animations=False, export_normals=True, export_all_vertex_colors=True)


if __name__ == "__main__":
    main()
