"""What works by itself in the hangar: a service robot, the box that it carries, a crane and its trolley with a load.

Run with Blender's Python (pip install bpy==5.3.1), from the root of the repository:

    python tools/blender/hangar_crew.py assets/vortice/places/hangar_crew.glb

Two meshes, so that they are two draws: the robot with its box, and the crane with its trolley. The colour of the paint is in
the corners, and an alpha of 0 there is a light; u says which part it is, for src/levels/crew.gdshader to move it. Metres, y up, the front to
+z in the game. Only our own geometry.
"""
import sys

import bpy  # First: it brings the other two.
import bmesh
from mathutils import Vector

WHITE = (0.62, 0.66, 0.70, 1.0)
AMBER = (0.60, 0.30, 0.05, 1.0)
DARK = (0.045, 0.055, 0.075, 1.0)
STEEL = (0.22, 0.25, 0.29, 1.0)
TEAL = (0.05, 0.22, 0.27, 1.0)
CYAN = (0.05, 0.75, 1.0, 0.0)
LAMP = (1.0, 0.42, 0.04, 0.0)


# u of each part.
BODY, BOX, TROLLEY = 0.0, 0.5, 1.0


class Thing:
    """A mesh made of pieces with a colour each. y up here; it is turned as it is saved."""

    def __init__(self, name):
        self.name, self.mesh = name, bmesh.new()
        self.paint = self.mesh.loops.layers.color.new("Color")
        self.parts = self.mesh.loops.layers.uv.new("Part")
        self.part = BODY
        self.offset = Vector((0, 0, 0))

    def box(self, colour, low, high, bevel=0.03):
        made = bmesh.new()
        bmesh.ops.create_cube(made, size=1.0)
        for v in made.verts:
            v.co = [low[i] + (v.co[i] + 0.5) * (high[i] - low[i]) for i in range(3)]
        self._ready(made, colour, bevel)

    def _ready(self, made, colour, bevel):
        if bevel > 0.0:
            edges = [e for e in made.edges if len(e.link_faces) == 2 and e.calc_face_angle(0.0) > 0.5]
            bmesh.ops.bevel(made, geom=edges, offset=bevel, segments=1, affect="EDGES", profile=0.5)
        bmesh.ops.recalc_face_normals(made, faces=made.faces)
        made.verts.ensure_lookup_table()
        made.verts.index_update()
        new = [self.mesh.verts.new(v.co + self.offset) for v in made.verts]
        for face in made.faces:
            copy = self.mesh.faces.new([new[v.index] for v in face.verts])
            for loop in copy.loops:
                loop[self.paint] = colour
                loop[self.parts].uv = (self.part, 0.0)
        made.free()

    def bar(self, colour, start, end, radius, sides=8, bevel=0.0):
        """A cylinder from a point to another."""
        a, b = Vector(start), Vector(end)
        made = bmesh.new()
        bmesh.ops.create_cone(made, cap_ends=True, segments=sides, radius1=radius, radius2=radius, depth=(b - a).length)
        turn = Vector((0, 0, 1)).rotation_difference(b - a).to_matrix().to_4x4()
        turn.translation = (a + b) / 2
        bmesh.ops.transform(made, matrix=turn, verts=made.verts)
        self._ready(made, colour, bevel)

    def save(self):
        mesh = bpy.data.meshes.new(self.name)
        # Blender has z up.
        for v in self.mesh.verts:
            v.co = (v.co[0], -v.co[2], v.co[1])
        self.mesh.to_mesh(mesh)
        thing = bpy.data.objects.new(self.name, mesh)
        bpy.context.scene.collection.objects.link(thing)
        return thing


def robot():
    """It rolls on two tracks, holds its box ahead in two arms and looks with one wide eye."""
    r = Thing("robot")
    for side in (-1, 1):
        r.box(DARK, (side * 0.40 - 0.13, 0.0, -0.48), (side * 0.40 + 0.13, 0.30, 0.48), 0.09)
        r.box(STEEL, (side * 0.545 - 0.02, 0.09, -0.32), (side * 0.545 + 0.02, 0.21, 0.32), 0.02)
        r.bar(AMBER, (side * 0.47, 0.92, 0.02), (side * 0.50, 0.66, 0.38), 0.065)
        r.bar(STEEL, (side * 0.50, 0.66, 0.38), (side * 0.42, 0.60, 0.74), 0.05)
        r.box(AMBER, (side * 0.40 - 0.05, 0.50, 0.68), (side * 0.40 + 0.05, 0.70, 0.92), 0.02)
        r.bar(STEEL, (side * 0.44, 0.92, 0.0), (side * 0.30, 0.92, 0.0), 0.11, 10, 0.02)
    r.box(STEEL, (-0.30, 0.16, -0.36), (0.30, 0.34, 0.36), 0.04)
    r.box(WHITE, (-0.36, 0.36, -0.34), (0.36, 1.06, 0.26), 0.10)
    r.box(AMBER, (-0.365, 0.52, -0.30), (0.365, 0.60, 0.22), 0.0)
    r.box(DARK, (-0.24, 0.62, -0.42), (0.24, 0.98, -0.32), 0.03)
    r.bar(DARK, (0, 1.04, -0.02), (0, 1.16, -0.02), 0.12, 10)
    r.box(WHITE, (-0.27, 1.14, -0.24), (0.27, 1.46, 0.20), 0.09)
    r.box(DARK, (-0.23, 1.20, 0.14), (0.23, 1.40, 0.225), 0.04)
    r.box(CYAN, (-0.17, 1.26, 0.215), (0.17, 1.34, 0.24), 0.01)
    r.bar(STEEL, (0.18, 1.44, -0.12), (0.18, 1.72, -0.12), 0.014, 5)
    r.box(LAMP, (0.145, 1.70, -0.155), (0.215, 1.77, -0.085), 0.01)
    r.part, r.offset = BOX, Vector((0.0, 0.62, 0.92))
    cargo(r)
    return r


def cargo(b):
    """Around the point where it is held: HELD in the shader."""
    b.box(TEAL, (-0.34, -0.26, -0.26), (0.34, 0.26, 0.26), 0.04)
    for x in (-0.24, 0.24):
        b.box(STEEL, (x - 0.035, -0.275, -0.275), (x + 0.035, 0.275, 0.275), 0.0)
    b.box(AMBER, (-0.10, 0.02, -0.268), (0.10, 0.14, 0.268), 0.0)


def crane():
    """A bridge from a rail to the other, as the ones of the place, a bit lighter."""
    c = Thing("crane")
    for z in (-0.7, 0.7):
        for y in (-0.55, 0.55):
            c.box(AMBER, (-24.1, y - 0.09, z - 0.09), (24.1, y + 0.09, z + 0.09), 0.0)
        steps = 24
        for i in range(steps):
            a, b = -24 + 48 * i / steps, -24 + 48 * (i + 1) / steps
            c.bar(AMBER, (a, -0.5 if i % 2 else 0.5, z), (b, 0.5 if i % 2 else -0.5, z), 0.05, 4)
    for side in (-1, 1):
        c.box(DARK, (side * 24.3 - 0.5, -0.75, -1.35), (side * 24.3 + 0.5, 0.5, 1.35), 0.08)
        c.box(LAMP, (side * 22.6 - 0.09, 0.62, -0.09), (side * 22.6 + 0.09, 0.86, 0.09), 0.03)
    c.part = TROLLEY
    trolley(c)
    return c


def trolley(t):
    """It rolls along the bridge, and what it carries hangs from it."""
    t.box(DARK, (-1.0, 0.60, -1.1), (1.0, 1.05, 1.1), 0.08)
    t.box(AMBER, (-0.55, -0.95, -0.45), (0.55, 0.62, 0.45), 0.08)
    low = -1.7
    for x in (-0.8, 0.8):
        for z in (-1.4, 1.4):
            t.bar(DARK, (0.0, low + 1.2, 0.0), (x, low, z), 0.03, 4)
    for x in (-0.12, 0.12):
        t.bar(DARK, (x, -0.9, 0), (x, low + 1.2, 0), 0.035, 5)
    t.box(AMBER, (-0.3, low + 1.05, -0.3), (0.3, low + 1.5, 0.3), 0.05)
    t.box(TEAL, (-1.05, low - 2.05, -1.95), (1.05, low, 1.95), 0.05)
    for z in (-1.7, -0.85, 0.0, 0.85, 1.7):
        t.box(STEEL, (-1.10, low - 2.08, z - 0.06), (1.10, low + 0.03, z + 0.06), 0.0)
    t.box(CYAN, (-1.115, low - 0.42, -0.55), (1.115, low - 0.34, 0.55), 0.0)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for make in (robot, crane):
        thing = make().save()
        print(thing.name, sum(len(p.vertices) - 2 for p in thing.data.polygons), "triangles")
    bpy.ops.export_scene.gltf(filepath=sys.argv[-1], export_format="GLB", export_yup=True, export_vertex_color="ACTIVE",
                              export_materials="NONE", export_animations=False, export_normals=True, export_all_vertex_colors=True)


if __name__ == "__main__":
    main()
