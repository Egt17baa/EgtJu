"""The sheet of leaves and flowers that plants are made of (tools/assetlib/village.py): sixteen sprigs, four by four, grown here leaf by
leaf and seen from the front. Each one fills its square, and its foot is in the middle of the lower edge.

Run with Blender's Python (pip install bpy==5.3.1), from the root of the repository:

    python tools/blender/leaves.py OUT_FOLDER [--only lemon,ivy] [--samples 64] [--size 1024]

It leaves a picture for each sprig there, with its alpha; village.leaves() puts them together, so that what is around each leaf has its
color. Only our own geometry."""
import argparse
import math
from pathlib import Path

import bpy
import numpy as np

UP = np.array([0.0, 1.0, 0.0])
SEE = np.array([0.0, 0.0, 1.0])
#: Half of the width of a leaf along its length: pointed, or round.
LANCE = ((0.0, 0.04), (0.15, 0.55), (0.38, 1.0), (0.62, 0.86), (0.84, 0.42), (1.0, 0.0))
OVAL = ((0.0, 0.10), (0.14, 0.72), (0.40, 1.0), (0.66, 0.92), (0.88, 0.5), (1.0, 0.0))
BLADE = ((0.0, 0.9), (0.25, 1.0), (0.5, 0.86), (0.75, 0.55), (0.92, 0.22), (1.0, 0.0))
PETAL = ((0.0, 0.25), (0.25, 0.62), (0.55, 0.98), (0.80, 0.94), (0.95, 0.5), (1.0, 0.0))
SPEAR = ((0.0, 0.10), (0.12, 0.85), (0.24, 1.0), (0.50, 0.66), (0.78, 0.28), (1.0, 0.0))


def unit(v):
    v = np.asarray(v, float)
    return v / (np.linalg.norm(v) + 1e-9)


class Sprig:
    """Leaves that share a mesh, with the color of each one in its corners."""

    def __init__(self, seed):
        self.rng = np.random.default_rng(seed)
        self.points, self.faces, self.colors, self.count = [], [], [], 0

    def leaf(self, base, way, face, long, wide, color, shape=LANCE, droop=0.25, fold=0.35, vein=0.25):
        """way: where it grows to; face: where its upper side looks. droop: how much its tip falls back; fold: along its middle.
        vein: how much lighter its middle is."""
        way = unit(way)
        face = np.asarray(face, float)
        face = unit(face - way * (face @ way))
        side = np.cross(way, face)
        rows = []
        for t, w in shape:
            middle = np.asarray(base) + way * long * t * (1 - 0.18 * droop * t) - face * long * droop * t * t
            half = wide / 2 * w
            lift = face * half * fold
            rows += [middle - side * half + lift, middle - side * half * 0.06, middle + side * half * 0.06, middle + side * half + lift]
        n = len(shape)
        faces = [(4 * i + k, 4 * i + k + 1, 4 * i + k + 5, 4 * i + k + 4) for i in range(n - 1) for k in range(3)]
        color = np.asarray(color, float)
        pale = np.clip(color * (1 + vein) + vein * 0.06, 0, 1)
        self._keep(rows, faces, np.repeat([[color * (0.86 + 0.24 * t), pale, pale, color * (0.86 + 0.24 * t)] for t, _ in shape], 1, axis=0).reshape(-1, 3))

    def stem(self, points, radius, color):
        """Three sides are enough."""
        points = np.asarray(points, float)
        ways = np.gradient(points, axis=0)
        rows = []
        for i, (at, way) in enumerate(zip(points, ways)):
            side = unit(np.cross(way, SEE))
            out = unit(np.cross(side, way))
            r = radius * (1 - 0.5 * i / (len(points) - 1))
            rows += [at - side * r, at + out * r, at + side * r]
        faces = [(3 * i + k, 3 * i + k + 1, 3 * i + k + 4, 3 * i + k + 3) for i in range(len(points) - 1) for k in range(2)]
        self._keep(rows, faces, np.tile(color, (len(rows), 1)))

    def dot(self, at, radius, color, face=SEE):
        """The heart of a flower: half a ball."""
        face = unit(face)
        side = unit(np.cross(face, UP + 0.01))
        up = np.cross(side, face)
        rows = []
        for deep in (0.0, 0.5, 0.85, 1.0):
            r = math.sqrt(1 - deep * deep) * radius
            rows += [np.asarray(at) + (side * math.cos(a) + up * math.sin(a)) * r + face * deep * radius * 0.7 for a in np.arange(10) * math.pi / 5]
        faces = [(10 * i + k, 10 * i + (k + 1) % 10, 10 * i + 10 + (k + 1) % 10, 10 * i + 10 + k) for i in range(3) for k in range(10)]
        self._keep(rows, faces, np.tile(color, (len(rows), 1)))

    def _keep(self, rows, faces, colors):
        self.points.append(np.array(rows))
        self.faces += [tuple(v + self.count for v in face) for face in faces]
        self.colors.append(np.array(colors))
        self.count += len(rows)

    def tone(self, color, much=0.16):
        """That color, as it is in one leaf and not in the next one: lighter, and a bit to the yellow."""
        k, warm = self.rng.normal(0, much), self.rng.normal(0, much * 0.45)
        return np.clip(np.asarray(color) * (1 + k) * [1 + warm, 1, 1 - warm], 0.01, 1)

    def way(self, angle, out=0.0):
        """From the vertical, to the right, and towards who looks."""
        return unit([math.sin(angle), math.cos(angle), out])

    def twig(self, base, angle, long, bend=0.2, out=0.0, radius=0.004, color=(0.24, 0.19, 0.09), count=7):
        """A line that bends. Gives its points and the way at each one."""
        t = np.linspace(0, 1, count)
        turned = angle + bend * t
        steps = np.stack([np.sin(turned), np.cos(turned), np.full(count, out) * (1 - t)], 1) * long / (count - 1)
        points = np.asarray(base, float) + np.concatenate([[[0, 0, 0]], np.cumsum(steps[:-1], 0)])
        self.stem(points, radius, color)
        return points, steps / (np.linalg.norm(steps, axis=1, keepdims=True) + 1e-9)

    def spray(self, color, long, wide, each, twigs=7, shape=LANCE, spread=1.15, side=2, droop=0.35):
        """Twigs that open from the foot, with their leaves at both sides, and smaller twigs out of them."""
        rng = self.rng
        for angle in np.linspace(-spread, spread, twigs):
            angle += rng.normal(0, 0.06)
            reach = 0.93 - 0.30 * abs(angle / spread) ** 1.5
            points, ways = self.twig((0.5 + 0.05 * angle, 0.01, rng.normal(0, 0.03)), angle * 0.75, reach * rng.uniform(0.92, 1.0), angle * 0.35, rng.normal(0, 0.25), 0.005)
            lines = [(points, ways, each, 0.12)]
            for k in range(side * 2):
                i = 2 + k % 4
                turn = math.atan2(ways[i][0], ways[i][1]) + (1 if k % 2 else -1) * rng.uniform(0.5, 0.85)
                lines.append((*self.twig(points[i], turn, reach * rng.uniform(0.22, 0.36), rng.normal(0, 0.2), rng.normal(0.1, 0.35), 0.003, count=5), each // 2, 0.15))
            for line, along, count, first in lines:
                for j in range(count):
                    t = first + (1 - first) * (j + rng.uniform(0.2, 0.8)) / count
                    f = t * (len(line) - 1)
                    i = min(int(f), len(line) - 2)
                    at = line[i] + (line[i + 1] - line[i]) * (f - i)
                    turn = math.atan2(along[i][0], along[i][1]) + (1 if j % 2 else -1) * rng.uniform(0.35, 1.05) * (1.15 - 0.6 * t)
                    deep = at[2]
                    shade = np.clip(0.60 + 0.42 * at[1] + deep * 1.4, 0.45, 1.1)
                    self.leaf(at, self.way(turn, rng.normal(0.25, 0.4)), SEE + rng.normal(0, 0.55, 3) + UP * 0.5, long * rng.uniform(0.72, 1.15), wide * rng.uniform(0.85, 1.15),
                              self.tone(color) * shade, shape, droop * rng.uniform(0.3, 1.6))

    def heads(self, count, low=0.45, high=0.93):
        """Where the flowers are: apart from each other."""
        spots = []
        for _ in range(4000):
            at = np.array([self.rng.uniform(0.09, 0.91), self.rng.uniform(low, high)])
            if all(np.hypot(*(at - other)) > 0.62 / math.sqrt(count) for other in spots):
                spots.append(at)
            if len(spots) == count:
                break
        return sorted(spots, key=lambda at: -at[1])

    def blades(self, count, long, wide, color, lean=0.25):
        rng = self.rng
        for _ in range(count):
            x = rng.uniform(0.04, 0.96)
            z = rng.uniform(-0.12, 0.12)
            turn = (x - 0.5) * 0.55 + rng.normal(0, lean)
            self.leaf((x, 0.0, z), self.way(turn, rng.normal(0, 0.2)), SEE + rng.normal(0, 0.6, 3), long * rng.uniform(0.55, 1.1), wide * rng.uniform(0.7, 1.2),
                      self.tone(color, 0.2) * (0.78 + 1.6 * (z + 0.12)), BLADE, rng.uniform(0.0, 0.7), 0.3, 0.1)

    def flower(self, at, radius, petals, color, heart, wide, size, cup=0.15, rows=1):
        face = unit(SEE + self.rng.normal(0, 0.38, 3) + UP * 0.35)
        side = unit(np.cross(face, UP))
        up = np.cross(side, face)
        own, start = self.tone(color, 0.06), self.rng.uniform(0, 6)
        for row in range(rows):
            for i in range(petals):
                a = start + (i + row * 0.5) * 2 * math.pi / petals
                way = side * math.cos(a) + up * math.sin(a) + face * (cup + row * 0.35)
                self.leaf(np.asarray(at) + face * row * 0.004, way, face, radius * (1 - 0.25 * row) * self.rng.uniform(0.92, 1.06), wide * radius, self.tone(own, 0.05) * (1 + 0.1 * row), PETAL, 0.28, 0.12, 0.06)
        self.dot(np.asarray(at) + face * 0.006, size * radius, heart, face)


def lemon(s):
    s.spray((0.15, 0.38, 0.07), 0.150, 0.072, 15, 8)


def broad(s):
    s.spray((0.22, 0.47, 0.08), 0.140, 0.088, 16, 8, OVAL)


def olive(s):
    s.spray((0.33, 0.45, 0.25), 0.125, 0.032, 27, 8, LANCE, side=2)


def herb(s):
    s.spray((0.28, 0.53, 0.12), 0.125, 0.084, 11, 10, OVAL, 1.35, 1)


def ivy(s):
    rng = s.rng
    for _ in range(9):
        s.twig((rng.uniform(0.25, 0.75), 0.98, -0.05), math.pi + rng.normal(0, 0.45), rng.uniform(0.6, 0.95), rng.normal(0, 0.5), 0.0, 0.004, (0.20, 0.17, 0.08))
    for i in range(330):
        at = np.array([rng.uniform(0.10, 0.90), rng.uniform(0.12, 0.93), i / 330 * 0.16])
        if abs(at[0] - 0.5) > 0.36 + 0.08 * math.sin(at[1] * 17):
            continue
        tone = s.tone((0.10, 0.30, 0.09), 0.2) * (0.55 + 0.62 * i / 330)
        turn, face, size = math.pi + rng.normal(0, 0.5), SEE + rng.normal(0, 0.45, 3) + UP * 0.3, rng.uniform(0.8, 1.2)
        # Three points, and two small ones behind.
        for k, long in ((-1.95, 0.042), (1.95, 0.042), (-1.0, 0.066), (1.0, 0.066), (0.0, 0.092)):
            s.leaf(at, s.way(turn + k), face, long * size, 0.052 * size, tone, SPEAR, 0.25, 0.15, 0.45)


def blossom(s):
    """Three leaves like paper around each small flower."""
    rng = s.rng
    s.spray((0.17, 0.38, 0.10), 0.115, 0.060, 5, 7, OVAL, side=1)
    for i in range(190):
        a, r = rng.uniform(0, 2 * math.pi), math.sqrt(rng.uniform(0, 1)) * 0.42
        at = np.array([0.5 + math.cos(a) * r, 0.53 + math.sin(a) * r * 0.98, 0.03 + i / 190 * 0.16 - r * 0.1])
        own = s.tone((0.86, 0.10, 0.36), 0.10) * (0.66 + 0.44 * i / 190)
        face = unit(SEE + rng.normal(0, 0.5, 3) + UP * 0.35)
        side = unit(np.cross(face, UP))
        up, start = np.cross(side, face), rng.uniform(0, 6)
        for k in range(3):
            b = start + k * 2.094
            s.leaf(at, side * math.cos(b) + up * math.sin(b) + face * 0.55, face, 0.066 * rng.uniform(0.85, 1.15), 0.064, s.tone(own, 0.05), OVAL, 0.1, 0.25, 0.10)
        s.dot(at + face * 0.02, 0.0065, (0.95, 0.90, 0.62), face)


def cypress(s):
    rng = s.rng
    for i in range(900):
        t = rng.uniform(0, 1)
        half = 0.27 * math.sin(math.pi * min(t * 0.72 + 0.20, 1.0)) ** 0.8 + 0.015
        x, z = rng.normal(0, 0.5), rng.uniform(-0.1, 0.1)
        x = np.clip(x, -1, 1)
        at = np.array([0.5 + x * half, 0.02 + t * 0.86, z])
        for _ in range(2):
            s.leaf(at, s.way(x * 0.45 + rng.normal(0, 0.28), rng.normal(0.1, 0.4)), SEE + rng.normal(0, 0.5, 3), rng.uniform(0.05, 0.095), 0.021, s.tone((0.09, 0.26, 0.09), 0.2) * (0.72 + 2.6 * (z + 0.1)), LANCE, 0.0, 0.4, 0.05)


def fern(s):
    rng = s.rng
    for j, angle in enumerate([-1.2, 1.15, -0.85, 0.8, -0.5, 0.48, -0.2, 0.18, 0.0]):
        points, ways = s.twig((0.5 + angle * 0.03, 0.01, j * 0.012 - 0.05), angle * 0.55, 0.98 - 0.16 * abs(angle), angle * 1.0, 0.1, 0.004, (0.25, 0.38, 0.12), 12)
        for i in range(34):
            t = 0.08 + 0.92 * i / 34
            f = t * 11
            k = min(int(f), 10)
            at = points[k] + (points[k + 1] - points[k]) * (f - k)
            turn = math.atan2(ways[k][0], ways[k][1])
            long = 0.135 * math.sin(math.pi * min(t * 0.8 + 0.18, 1.0)) ** 0.9 * (1.05 - 0.55 * t)
            for side in (-1, 1):
                s.leaf(at, s.way(turn + side * (1.25 - 0.35 * t), 0.15), SEE + UP * 0.3 + rng.normal(0, 0.15, 3), long, 0.026, s.tone((0.24, 0.52, 0.10), 0.09) * (0.72 + 0.05 * j), LANCE, 0.3, 0.3, 0.1)


def _meadow(s, count, radius, petals, color, heart, wide, size, **more):
    s.blades(90, 0.46, 0.024, (0.19, 0.42, 0.10))
    for k, (x, y) in enumerate(s.heads(count)):
        z = 0.14 + 0.004 * k
        foot = 0.5 + (x - 0.5) * 0.8
        t = np.linspace(0, 1, 6)[:, None]
        s.stem(np.array([foot, 0.0, 0.0]) * (1 - t) + np.array([x, y, z - 0.01]) * t + np.array([0.03, 0, 0]) * np.sin(t * np.pi) * s.rng.normal(0, 1), 0.0060, (0.20, 0.38, 0.11))
        s.leaf(((foot + x) / 2, y * 0.5, 0.08), s.way(s.rng.choice([-1, 1]) * 0.8, 0.3), SEE + UP * 0.4, 0.11, 0.022, s.tone((0.20, 0.44, 0.11)), LANCE, 0.4)
        s.flower((x, y, z), radius * s.rng.uniform(0.82, 1.1), petals, color, heart, wide, size, **more)
    s.blades(40, 0.28, 0.022, (0.24, 0.50, 0.12), 0.35)


def daisy(s):
    _meadow(s, 14, 0.094, 15, (0.93, 0.93, 0.90), (0.95, 0.58, 0.05), 0.34, 0.27)


def poppy(s):
    _meadow(s, 13, 0.094, 5, (0.40, 0.26, 0.90), (0.95, 0.88, 0.50), 1.05, 0.17, cup=0.35)


def marigold(s):
    _meadow(s, 13, 0.092, 12, (0.98, 0.66, 0.05), (0.72, 0.30, 0.03), 0.48, 0.20, rows=2)


def bell(s):
    _meadow(s, 15, 0.090, 6, (0.94, 0.36, 0.58), (0.98, 0.86, 0.55), 0.80, 0.14, cup=0.3)


def lavender(s):
    rng = s.rng
    s.blades(70, 0.40, 0.013, (0.36, 0.47, 0.28), 0.3)
    for x, y in s.heads(24, 0.55, 0.95):
        z = rng.uniform(0.0, 0.15)
        low, top = np.array([0.5 + (x - 0.5) * 0.62, 0.0, z]), np.array([x, y, z])
        s.stem([low, low * 0.5 + top * 0.5 + [rng.normal(0, 0.015), 0, 0], top], 0.0035, (0.32, 0.44, 0.24))
        way = unit(top - low)
        for i in range(15):
            at = top - way * 0.30 * i / 15
            for k in range(6):
                a = k * 1.047 + i * 0.6
                out = np.array([math.cos(a), 0.0, math.sin(a)])
                s.leaf(at + out * 0.004, out + way * 0.9, out * -0.3 + way + SEE * 0.4, 0.044 * (0.55 + 0.6 * math.sin(math.pi * (i + 1.5) / 17)), 0.026, s.tone((0.42, 0.26, 0.80), 0.16), OVAL, 0.1, 0.3, 0.12)


def grass(s):
    s.blades(190, 0.86, 0.024, (0.26, 0.50, 0.10), 0.20)


def petals(s):
    """Fallen ones, seen from above, and a few leaves."""
    rng = s.rng
    for i in range(64):
        at = np.array([*rng.uniform(0.05, 0.95, 2), 0.0])
        if i % 6:
            s.leaf(at, s.way(rng.uniform(0, 6.28)), SEE + rng.normal(0, 0.3, 3), 0.046, 0.040, s.tone((0.88, 0.20, 0.42), 0.12), OVAL, 0.2, 0.3, 0.06)
        else:
            s.leaf(at, s.way(rng.uniform(0, 6.28)), SEE + rng.normal(0, 0.3, 3), 0.062, 0.026, s.tone((0.34, 0.40, 0.12), 0.2), LANCE, 0.2, 0.3)


def round(s):
    """Of a clipped bush: small leaves everywhere."""
    rng = s.rng
    for i in range(760):
        a, r = rng.uniform(0, 2 * math.pi), math.sqrt(rng.uniform(0, 1)) * 0.45
        z = i / 760 * 0.2 - r * 0.2
        at = np.array([0.5 + math.cos(a) * r, 0.5 + math.sin(a) * r, z])
        s.leaf(at, unit([math.cos(a) * 0.5 + rng.normal(0, 0.6), math.sin(a) * 0.5 + rng.normal(0.25, 0.6), 0.5]), SEE + rng.normal(0, 0.5, 3) + UP * 0.4, rng.uniform(0.06, 0.085), 0.048, s.tone((0.16, 0.38, 0.09), 0.16) * (0.5 + 0.62 * i / 760), OVAL, 0.3)


KINDS = {"lemon": lemon, "broad": broad, "olive": olive, "ivy": ivy, "blossom": blossom, "cypress": cypress, "fern": fern, "herb": herb, "daisy": daisy,
         "lavender": lavender, "poppy": poppy, "marigold": marigold, "grass": grass, "petals": petals, "bell": bell, "round": round}


def material():
    made = bpy.data.materials.new("leaf")
    made.use_nodes = True
    tree = made.node_tree
    tree.nodes.clear()
    new = tree.nodes.new
    paint, out = new("ShaderNodeVertexColor"), new("ShaderNodeOutputMaterial")
    paint.layer_name = "Color"
    solid, through, mixed = new("ShaderNodeBsdfPrincipled"), new("ShaderNodeBsdfTranslucent"), new("ShaderNodeMixShader")
    solid.inputs["Roughness"].default_value = 0.45
    solid.inputs["Specular IOR Level"].default_value = 0.35
    mixed.inputs[0].default_value = 0.28
    tree.links.new(paint.outputs[0], solid.inputs["Base Color"])
    tree.links.new(paint.outputs[0], through.inputs[0])
    tree.links.new(solid.outputs[0], mixed.inputs[1])
    tree.links.new(through.outputs[0], mixed.inputs[2])
    tree.links.new(mixed.outputs[0], out.inputs[0])
    return made


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("out")
    parser.add_argument("--only", default="")
    parser.add_argument("--samples", type=int, default=64)
    parser.add_argument("--size", type=int, default=1024)
    options = parser.parse_args()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene, leaf = bpy.context.scene, material()
    scene.render.engine, scene.cycles.samples, scene.cycles.use_denoising = "CYCLES", options.samples, False
    scene.render.resolution_x = scene.render.resolution_y = options.size
    scene.render.film_transparent = True
    scene.render.image_settings.color_mode = "RGBA"
    scene.view_settings.view_transform = "Standard"
    world = bpy.data.worlds.new("sky")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (1.0, 1.0, 1.0, 1)
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.62
    scene.world = world
    # From over the shoulder of who looks. Blender has its own axes, but here only the picture matters: x right, y up, z to the eye.
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy, sun.data.angle = 1.9, 0.5
    sun.rotation_euler = (-0.75, -0.45, 0.0)
    scene.collection.objects.link(sun)
    lens = bpy.data.cameras.new("eye")
    lens.type, lens.ortho_scale = "ORTHO", 1.0
    eye = bpy.data.objects.new("eye", lens)
    eye.location = (0.5, 0.5, 3.0)
    scene.collection.objects.link(eye)
    scene.camera = eye
    Path(options.out).mkdir(parents=True, exist_ok=True)
    for i, (name, grow) in enumerate(KINDS.items()):
        if options.only and name not in options.only.split(","):
            continue
        sprig = Sprig(40 + i)
        grow(sprig)
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(np.concatenate(sprig.points).tolist(), [], sprig.faces)
        mesh.color_attributes.new("Color", "FLOAT_COLOR", "POINT").data.foreach_set("color", np.c_[np.concatenate(sprig.colors) , np.ones(sprig.count)].ravel())
        mesh.materials.append(leaf)
        mesh.shade_smooth()
        thing = bpy.data.objects.new(name, mesh)
        scene.collection.objects.link(thing)
        scene.render.filepath = str(Path(options.out) / (name + ".png"))
        bpy.ops.render.render(write_still=True)
        bpy.data.objects.remove(thing)
        print(name, sprig.count, flush=True)


if __name__ == "__main__":
    main()
