"""Just enough glTF: reads static meshes and writes GLB files, with numpy only."""
import json
import struct
from pathlib import Path

import numpy as np

COMPONENTS = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
WIDTHS = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


class Part:
    """Triangles that share a material. p, n and uv have a row per vertex; tris, one per triangle."""

    def __init__(self, material, p, n, uv, tris):
        self.material, self.p, self.n, self.uv, self.tris = material, p, n, uv, tris

    def transformed(self, matrix):
        linear = matrix[:3, :3]
        normals = self.n @ np.linalg.inv(linear)
        normals /= np.linalg.norm(normals, axis=1, keepdims=True) + 1e-12
        tris = self.tris[:, ::-1] if np.linalg.det(linear) < 0 else self.tris
        return Part(self.material, self.p @ linear.T + matrix[:3, 3], normals, self.uv, tris)

    def keep(self, mask):
        """Only the triangles in the mask, without the vertices that are left alone."""
        used, tris = np.unique(self.tris[mask], return_inverse=True)
        return Part(self.material, self.p[used], self.n[used], self.uv[used], tris.reshape(-1, 3))

    def centers(self):
        return self.p[self.tris].mean(1)


def translation(x, y, z):
    m = np.eye(4)
    m[:3, 3] = (x, y, z)
    return m


def turn(degrees):
    """Rotation around the vertical axis, counterclockwise from above, as in Godot."""
    a = np.radians(degrees)
    m = np.eye(4)
    m[0, 0] = m[2, 2] = np.cos(a)
    m[0, 2], m[2, 0] = np.sin(a), -np.sin(a)
    return m


def scaling(x, y=None, z=None):
    return np.diag([x, x if y is None else y, x if z is None else z, 1.0])


def _node_matrix(node):
    if "matrix" in node:
        return np.array(node["matrix"], float).reshape(4, 4).T
    x, y, z, w = node.get("rotation", (0, 0, 0, 1))
    m = np.eye(4)
    m[:3, :3] = np.array([
        [1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
        [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
        [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)],
    ]) * np.array(node.get("scale", (1, 1, 1)))
    m[:3, 3] = node.get("translation", (0, 0, 0))
    return m


class Source:
    """A .glb or .gltf file. nodes gives, by name, the mesh and the world matrix."""

    def __init__(self, path):
        data = Path(path).read_bytes()
        if data[:4] == b"glTF":
            size = struct.unpack_from("<I", data, 12)[0]
            self.json, self.bin = json.loads(data[20:20 + size]), data[20 + size + 8:]
        else:
            self.json = json.loads(data)
            self.bin = (Path(path).parent / self.json["buffers"][0]["uri"]).read_bytes()
        self.nodes = {}
        for root in self.json["scenes"][self.json.get("scene", 0)]["nodes"]:
            self._walk(root, np.eye(4))

    def _walk(self, index, parent):
        node = self.json["nodes"][index]
        world = parent @ _node_matrix(node)
        if "mesh" in node:
            self.nodes[node["name"]] = (node["mesh"], world)
        for child in node.get("children", []):
            self._walk(child, world)

    def _read(self, index):
        accessor = self.json["accessors"][index]
        view = self.json["bufferViews"][accessor["bufferView"]]
        width, dtype = WIDTHS[accessor["type"]], np.dtype(COMPONENTS[accessor["componentType"]])
        offset = view.get("byteOffset", 0) + accessor.get("byteOffset", 0)
        stride = view.get("byteStride", dtype.itemsize * width)
        return np.ndarray((accessor["count"], width), dtype, self.bin, offset, (stride, dtype.itemsize)).copy()

    def parts(self, name, in_place=True):
        """The parts of a node, where the scene has it or, if not in_place, in its own space."""
        mesh, world = self.nodes[name]
        result = []
        for primitive in self.json["meshes"][mesh]["primitives"]:
            attributes = primitive["attributes"]
            p = self._read(attributes["POSITION"]).astype(float)
            uv = self._read(attributes["TEXCOORD_0"]).astype(float) if "TEXCOORD_0" in attributes else np.zeros((len(p), 2))
            material = self.json["materials"][primitive["material"]]["name"] if "material" in primitive else ""
            part = Part(material, p, self._read(attributes["NORMAL"]).astype(float), uv,
                        self._read(primitive["indices"]).astype(np.int64).reshape(-1, 3))
            result.append(part.transformed(world) if in_place else part)
        return result


class Writer:
    """Builds a GLB with a node per mesh. Materials are only names: Godot replaces them."""

    def __init__(self, small=False):
        """small: normals of a byte, second coordinates and corners of two. A quarter less, and nothing that shows."""
        self.small = small
        self.json = {"asset": {"version": "2.0", "generator": "tools/import_assets.py"}, "scene": 0,
                     "scenes": [{"nodes": []}], "nodes": [], "meshes": [], "materials": [],
                     "accessors": [], "bufferViews": [], "buffers": [{}]}
        self.bin = bytearray()

    def _accessor(self, array, kind, component, normalized=False, target=34962):
        self.bin += b"\0" * (-len(self.bin) % 4)
        self.json["bufferViews"].append({"buffer": 0, "byteOffset": len(self.bin), "byteLength": array.nbytes, "target": target})
        self.bin += array.tobytes()
        if array.nbytes // len(array) % 4 and target == 34962:
            raise ValueError("each vertex takes four bytes or more")
        accessor = {"bufferView": len(self.json["bufferViews"]) - 1, "componentType": component,
                    "count": len(array), "type": kind}
        if normalized:
            accessor["normalized"] = True
        self.json["accessors"].append(accessor)
        return len(self.json["accessors"]) - 1

    def add_mesh(self, name, primitives):
        """primitives: (Part, extra) with extra None or {"color": N x 4 bytes, "uv2": N x 2}, and maybe "uv3" too, that Godot
        gives to the shader as CUSTOM0."""
        output = []
        for part, extra in primitives:
            names = [m["name"] for m in self.json["materials"]]
            if part.material not in names:
                self.json["materials"].append({"name": part.material})
                names.append(part.material)
            position = part.p.astype(np.float32)
            attributes = {"POSITION": self._accessor(position, "VEC3", 5126)}
            self.json["accessors"][-1].update(min=position.min(0).tolist(), max=position.max(0).tolist())
            if self.small:
                # Its fourth byte is empty, and no one reads it.
                normals = np.round(np.c_[part.n, np.zeros(len(part.n))] * 127.0).astype(np.int8)
                attributes["NORMAL"] = self._accessor(normals, "VEC3", 5120, True)
                self.json["bufferViews"][-1]["byteStride"] = 4
            else:
                attributes["NORMAL"] = self._accessor(part.n.astype(np.float32), "VEC3", 5126)
            attributes["TEXCOORD_0"] = self._accessor(part.uv.astype(np.float32), "VEC2", 5126)
            if extra:
                attributes["TEXCOORD_1"] = self._accessor(np.round(np.clip(extra["uv2"], 0, 1) * 65535.0).astype(np.uint16), "VEC2", 5123, True) \
                    if self.small else self._accessor(extra["uv2"].astype(np.float32), "VEC2", 5126)
                if "uv3" in extra:
                    attributes["TEXCOORD_2"] = self._accessor(extra["uv3"].astype(np.float32), "VEC2", 5126)
                attributes["COLOR_0"] = self._accessor(extra["color"].astype(np.uint8), "VEC4", 5121, True)
            corners = (np.uint16, 5123) if self.small and len(part.p) < 65535 else (np.uint32, 5125)
            output.append({"attributes": attributes, "material": names.index(part.material),
                           "indices": self._accessor(part.tris.astype(corners[0]).ravel(), "SCALAR", corners[1], target=34963)})
        self.json["meshes"].append({"name": name, "primitives": output})
        self.json["nodes"].append({"name": name, "mesh": len(self.json["meshes"]) - 1})
        self.json["scenes"][0]["nodes"].append(len(self.json["nodes"]) - 1)

    def add_box(self, name, place, size):
        """A node without mesh whose scale is the size of a solid box, for the game to read."""
        matrix = place @ scaling(*size)
        self.json["nodes"].append({"name": name, "matrix": matrix.T.ravel().tolist()})
        self.json["scenes"][0]["nodes"].append(len(self.json["nodes"]) - 1)

    def save(self, path):
        if self.small:
            # Godot reads it, but refuses a file that asks for it.
            self.json["extensionsUsed"] = ["KHR_mesh_quantization"]
        write_glb(path, self.json, bytes(self.bin))


def write_glb(path, document, binary):
    binary += b"\0" * (-len(binary) % 4)
    document["buffers"] = [{"byteLength": len(binary)}]
    text = json.dumps(document, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    Path(path).write_bytes(struct.pack("<4sII", b"glTF", 2, 28 + len(text) + len(binary))
                           + struct.pack("<I4s", len(text), b"JSON") + text
                           + struct.pack("<I4s", len(binary), b"BIN\0") + binary)


def filter_animations(source, target, keep):
    """Copies an animated GLB with only some of its animations and without unused data."""
    src = Source(source)
    document = src.json
    document["animations"] = [a for a in document.get("animations", []) if a["name"] in keep]
    missing = set(keep) - {a["name"] for a in document["animations"]}
    if missing:
        raise ValueError(f"{source} has no animations {missing}")
    used = []
    for mesh in document["meshes"]:
        for primitive in mesh["primitives"]:
            used += list(primitive["attributes"].values()) + [primitive["indices"]]
    used += [skin["inverseBindMatrices"] for skin in document.get("skins", [])]
    for animation in document["animations"]:
        for sampler in animation["samplers"]:
            used += [sampler["input"], sampler["output"]]
    used = sorted(set(used))
    order = {old: new for new, old in enumerate(used)}
    binary, views, accessors = bytearray(), [], []
    for index in used:
        accessor = dict(document["accessors"][index])
        view = dict(document["bufferViews"][accessor["bufferView"]])
        start = view.get("byteOffset", 0)
        binary += b"\0" * (-len(binary) % 4)
        chunk = src.bin[start:start + view["byteLength"]]
        view.update(buffer=0, byteOffset=len(binary))
        binary += chunk
        accessor["bufferView"] = len(views)
        views.append(view)
        accessors.append(accessor)
    for mesh in document["meshes"]:
        for primitive in mesh["primitives"]:
            primitive["attributes"] = {k: order[v] for k, v in primitive["attributes"].items()}
            primitive["indices"] = order[primitive["indices"]]
    for skin in document.get("skins", []):
        skin["inverseBindMatrices"] = order[skin["inverseBindMatrices"]]
    for animation in document["animations"]:
        for sampler in animation["samplers"]:
            sampler.update(input=order[sampler["input"]], output=order[sampler["output"]])
    document.update(accessors=accessors, bufferViews=views)
    write_glb(target, document, bytes(binary))
