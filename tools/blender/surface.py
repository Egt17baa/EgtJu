"""The coats as materials of Cycles: rounded edges, that lose their paint where hands and floors reach them, dirt in the
corners and an uneven shine. What they give is baked, or looked at directly: see show()."""
import bpy

from .model import COATS

#: How large what is small is: see Model.
scale = 1.0
#: Of the lamps, in a quick look.
neon = (0.1, 0.78, 1.0)


def _linear(color):
    return [c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in color]


class _Graph:
    """A few nodes, written as sums."""

    def __init__(self, material):
        self.tree = material.node_tree
        self.tree.nodes.clear()

    def node(self, kind, values=None, **fields):
        node = self.tree.nodes.new(kind)
        for name, value in fields.items():
            setattr(node, name, value)
        for name, value in (values or {}).items():
            self.set(node.inputs[name], value)
        return node

    def set(self, socket, value):
        if isinstance(value, bpy.types.NodeSocket):
            self.tree.links.new(value, socket)
        elif isinstance(value, (list, tuple)) and len(value) == 3 and socket.type == "RGBA":
            socket.default_value = [*value, 1.0]
        else:
            socket.default_value = value

    def sum(self, what, *values):
        return self.node("ShaderNodeMath", dict(enumerate(values)), operation=what).outputs[0]

    def step(self, value, low, high, to_low=0.0, to_high=1.0):
        return self.node("ShaderNodeMapRange", {"Value": value, "From Min": low, "From Max": high, "To Min": to_low, "To Max": to_high},
                         interpolation_type="SMOOTHSTEP").outputs[0]

    def noise(self, fine, detail=3.0, at=None):
        return self.node("ShaderNodeTexNoise", {"Vector": at or self.spot, "Scale": fine / scale, "Detail": detail}).outputs["Fac"]

    def mix(self, amount, a, b):
        node = self.node("ShaderNodeMix", data_type="RGBA")
        self.set(node.inputs[0], amount)
        self.set(node.inputs[6], a)
        self.set(node.inputs[7], b)
        return node.outputs[2]


def make(name):
    """The material of a coat, new or again as it is now. It has two outputs more than the usual: what is baked of its color, and
    of what it is made of."""
    coat = COATS.get(name)
    material = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    material.use_nodes = True
    g = _Graph(material)
    out = g.node("ShaderNodeOutputMaterial")
    if coat is None:
        # A light.
        lamp = g.node("ShaderNodeEmission", {"Color": neon, "Strength": 2.5})
        g.tree.links.new(lamp.outputs[0], out.inputs[0])
        return material
    g.spot = g.node("ShaderNodeTexCoord").outputs["Object"]
    use = g.node("ShaderNodeAttribute", attribute_type="GEOMETRY", attribute_name="use").outputs["Fac"]
    normal = g.node("ShaderNodeBevel", {"Radius": coat.edge * scale}, samples=8).outputs[0] if coat.edge else None
    if coat.grain:
        grain = g.node("ShaderNodeBump", {"Height": g.noise(420.0, 2.0), "Strength": coat.grain * 0.35, "Distance": 0.0012 * scale})
        if normal:
            g.set(grain.inputs["Normal"], normal)
        normal = grain.outputs[0]
    # What sticks out, seen from inside, and what is sunk, from outside.
    out_edge = g.node("ShaderNodeAmbientOcclusion", {"Distance": coat.rim[0] * scale}, samples=8, inside=True, only_local=True).outputs["AO"]
    out_edge = g.step(out_edge, 0.92, 0.55)
    sunk = g.step(g.node("ShaderNodeAmbientOcclusion", {"Distance": 0.018 * scale}, samples=8).outputs["AO"], 0.85, 0.25)
    patches, spots = g.noise(9.0, 2.0), g.noise(95.0, 4.0)
    worn = g.sum("MULTIPLY", g.sum("MULTIPLY", use, coat.chips), g.step(patches, 0.40, 0.68))
    chip = g.step(g.sum("ADD", g.sum("MULTIPLY", out_edge, 0.40), g.sum("ADD", spots, g.sum("MULTIPLY", worn, 0.42))), 1.02, 1.09)
    chip = g.sum("MULTIPLY", chip, 1.0 if coat.chips else 0.0)
    # Long scratches of the use, that are only a shine.
    stretched = g.node("ShaderNodeMapping", {"Vector": g.spot, "Scale": (16.0 / scale, 130.0 / scale, 16.0 / scale), "Rotation": (0.5, 0.3, 0.6)}).outputs[0]
    scratch = g.step(g.noise(3.0, 5.0, stretched), 0.64, 0.72)
    paint = _linear(coat.color)
    light, dark = [min(c * 1.05, 1.0) for c in paint], [c * 0.965 for c in paint]
    color = g.mix(g.step(patches, 0.3, 0.7), dark, light)
    if not coat.metallic > 0.8:
        color = g.mix(g.sum("MULTIPLY", out_edge, coat.rim[1]), color, [min(c * 1.25 + 0.03, 1.0) for c in paint])
    color = g.mix(chip, color, _linear(coat.under))
    color = g.mix(g.sum("MULTIPLY", sunk, 0.26), color, [c * 0.25 for c in paint])
    # The dust of the floor gets up to here.
    height = g.node("ShaderNodeSeparateXYZ", {"Vector": g.spot}).outputs[1]
    dust = g.sum("MULTIPLY", g.step(height, 0.17, 0.0), g.sum("MULTIPLY", g.step(g.noise(24.0, 5.0), 0.42, 0.72), g.sum("MULTIPLY", use, 0.07)))
    color = g.mix(dust, color, _linear((0.42, 0.41, 0.40)))
    rough = g.sum("ADD", coat.roughness, g.sum("MULTIPLY", g.sum("SUBTRACT", g.noise(17.0, 4.0), 0.5), coat.smudge * 0.7))
    rough = g.sum("ADD", rough, g.sum("ADD", g.sum("MULTIPLY", sunk, 0.15), g.sum("ADD", g.sum("MULTIPLY", dust, 0.6), g.sum("MULTIPLY", scratch, 0.07))))
    rough = g.sum("ADD", g.sum("MULTIPLY", rough, g.sum("SUBTRACT", 1.0, chip)), g.sum("MULTIPLY", chip, 0.36))
    rough = g.sum("MAXIMUM", rough, 0.06)
    metal = g.sum("ADD", g.sum("MULTIPLY", coat.metallic, g.sum("SUBTRACT", 1.0, chip)), g.sum("MULTIPLY", chip, 0.85))
    solid = g.node("ShaderNodeBsdfPrincipled", {"Base Color": color, "Roughness": rough, "Metallic": metal})
    if normal:
        g.set(solid.inputs["Normal"], normal)
    made_of = g.node("ShaderNodeCombineXYZ", {0: 1.0, 1: rough, 2: metal}).outputs[0]
    looks = {"solid": solid, "color": g.node("ShaderNodeEmission", {"Color": color}), "made_of": g.node("ShaderNodeEmission", {"Color": made_of})}
    for title, node in looks.items():
        node.name = title
    g.tree.links.new(solid.outputs[0], out.inputs[0])
    return material


def show(title):
    """Which of its looks all the materials have: solid, color or made_of."""
    for material in bpy.data.materials:
        if material.use_nodes and title in material.node_tree.nodes:
            nodes = material.node_tree.nodes
            out = next(n for n in nodes if n.bl_idname == "ShaderNodeOutputMaterial")
            material.node_tree.links.new(nodes[title].outputs[0], out.inputs[0])


def dress(solid, coat, use=1.0):
    """Gives a solid its material, and smooths what is not an edge."""
    material = bpy.data.materials.get(coat) or make(coat)
    mesh = solid.thing.data
    mesh.materials.clear()
    mesh.materials.append(material)
    mesh.polygons.foreach_set("material_index", [0] * len(mesh.polygons))
    mesh.shade_smooth()
    mesh.set_sharp_from_angle(angle=0.55)
    mesh.attributes.new("use", "FLOAT", "FACE").data.foreach_set("value", [use] * len(mesh.polygons))
