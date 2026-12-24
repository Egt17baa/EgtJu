"""The debris: models of real things by Poly Haven, with few triangles and all in two atlases."""
import ctypes

import meshoptimizer
import numpy as np
from PIL import Image
from scipy import ndimage, sparse
from scipy.sparse import csgraph

from . import bake, fetch, gltf, mesh
from .gltf import Part, scaling, translation, turn

ATLAS = 2048
KINDS = {"albedo": "diff", "normal": "nor_gl", "orm": "arm"}


def pitch(degrees):
    """Rotation around X."""
    a = np.radians(degrees)
    m = np.eye(4)
    m[1, 1] = m[2, 2] = np.cos(a)
    m[1, 2], m[2, 1] = -np.sin(a), np.sin(a)
    return m


def roll(degrees):
    """Rotation around Z."""
    a = np.radians(degrees)
    m = np.eye(4)
    m[0, 0] = m[1, 1] = np.cos(a)
    m[0, 1], m[1, 0] = -np.sin(a), np.sin(a)
    return m


#: On its back.
LYING = pitch(-90)

PIPES = "modular_industrial_pipes_01"

#: What is made of each source: its author, the SHA-256 of what was downloaded, the texture, its
#: place in the atlas (which one, column, row and size, in cells of 512), what is erased from it
#: (labels, numbers and marks) its color and how much of a metal it is.
#: Colors: "red" is what red paint becomes; "fade", how much color is lost; "tint" multiplies.
SOURCES = {
    "metal_toolbox": dict(author="Mateusz Sadek", cell=(1, 0, 0, 2), erase=[(180, 40, 262, 118)],
                          red=(0.30, 0.26, 0.22), fade=0.1),
    "vintage_spacecraft_instrument": dict(
        author="Michał Wiśniewski", cell=(1, 2, 0, 2), red=(0.4, 0.4, 0.4), fade=0.25, tint=(1.0, 1.0, 1.02),
        # The maps of the Earth, and what is written by hand and around the dials.
        paint=[((402, 283, 742, 408), (22, 40, 44)), ((680, 426, 797, 552), (22, 40, 44)), ((220, 232, 336, 346), (22, 40, 44)),
               ((178, 868, 298, 986), (22, 40, 44)),
               ((135, 318, 416, 472), (26, 44, 46))],
        erase=[(478, 552, 565, 722), (40, 836, 104, 900), (76, 918, 156, 968), (24, 966, 108, 1000), (304, 822, 348, 840),
               (300, 982, 352, 1010), (156, 818, 200, 832)]),
    "industrial_pastic_container": dict(author="Galo Benivegna", cell=(1, 0, 2, 1), erase=[(70, 480, 158, 576), (762, 608, 822, 664)],
                                        recolor=((0.115, 0.2, 0.67), (0.33, 0.39, 0.45)), fade=0.55),
    "Barrel_01": dict(author="Jorge Camacho", cell=(1, 1, 2, 1), erase=[], red=(0.74, 0.72, 0.66), fade=0.1),
    "Barrel_02": dict(author="Jorge Camacho", cell=(1, 2, 2, 1), fade=0.62, tint=(0.95, 0.98, 1.0),
                      erase=[(404, 692, 470, 760), (12, 600, 66, 668), (800, 600, 862, 668), (764, 345, 796, 380)]),
    "barrel_03": dict(author="Serhii Khromov", cell=(1, 3, 2, 1), erase=[], fade=0.35, tint=(0.95, 1.0, 1.0)),
    "small_lpg_tank": dict(author="Ulan Cabanilla", cell=(1, 0, 3, 1), red=(1.0, 0.70, 0.27), fade=0.1,
                           erase=[(655, 250, 752, 334), (700, 716, 752, 758), (692, 812, 726, 858), (690, 816, 850, 956),
                                  (84, 868, 132, 944)]),
    "utility_box_01": dict(author="James Ray Cock", cell=(0, 0, 0, 2), fade=0.15,
                           erase=[(276, 570, 330, 596), (710, 564, 764, 590), (382, 902, 460, 980), (266, 984, 354, 1014)]),
    "utility_box_02": dict(author="James Ray Cock", cell=(0, 2, 0, 2), fade=0.55, tint=(1.0, 0.98, 0.95),
                           erase=[(725, 654, 745, 698), (346, 956, 366, 1000), (418, 696, 482, 760), (390, 938, 422, 1016)]),
    "portable_generator": dict(author="James Ray Cock", cell=(0, 0, 2, 2), red=(0.3, 0.3, 0.3), fade=0.12,
                               erase=[(386, 982, 538, 1022), (314, 920, 484, 941), (515, 923, 564, 944), (595, 933, 609, 968),
                                      (568, 965, 612, 979), (746, 736, 836, 764), (148, 721, 188, 744), (653, 976, 727, 1005),
                                      (310, 881, 352, 898), (570, 879, 607, 898), (712, 556, 768, 598), (658, 424, 712, 446),
                                      (3, 426, 50, 448), (783, 456, 814, 488)]),
    "modular_airduct_circular_01": dict(author="Riley Queen", cell=(1, 1, 3, 1), erase=[], fade=0.0, tint=(1.0, 1.0, 1.0), metal=0.35),
    PIPES: dict(author="Jorge Camacho", cell=(0, 2, 2, 1), texture="group01", erase=[], red=(0.55, 0.42, 0.18), fade=0.05),
    PIPES + "/2": dict(author="Jorge Camacho", cell=(0, 3, 2, 1), texture="group02", erase=[], red=(0.62, 0.42, 0.14), fade=0.05),
}
# The function of the package itself does not say the types of its arguments, and fails.
_SIMPLIFY = ctypes.CDLL(meshoptimizer._loader.lib._name).meshopt_simplifyWithAttributes
_SIMPLIFY.restype = ctypes.c_size_t
_SIMPLIFY.argtypes = [ctypes.c_void_p, ctypes.c_void_p, ctypes.c_size_t, ctypes.c_void_p, ctypes.c_size_t, ctypes.c_size_t,
                      ctypes.c_void_p, ctypes.c_size_t, ctypes.c_void_p, ctypes.c_size_t, ctypes.c_void_p, ctypes.c_size_t,
                      ctypes.c_float, ctypes.c_uint, ctypes.c_void_p]
PRUNE = 1 << 3
#: As their authors call them.
TITLES = {
    "metal_toolbox": "Metal Toolbox",
    "vintage_spacecraft_instrument": "Vintage Spacecraft Instrument",
    "industrial_pastic_container": "Industrial Plastic Container",
    "Barrel_01": "Barrel_01",
    "Barrel_02": "Barrel 02",
    "barrel_03": "Barrel 03",
    "small_lpg_tank": "Small Lpg Tank",
    "utility_box_01": "Utility Box 01",
    "utility_box_02": "Utility Box 02",
    "portable_generator": "Portable Generator",
    "modular_airduct_circular_01": "Modular Airduct Circular 01",
    "modular_industrial_pipes_01": "Modular Industrial Pipes 01",
}
GLASS = ("vintage_spacecraft_instrument_glass", "portable_generator_glass")


def whole(name, skip=()):
    return lambda sources: [p for node in sources[name].nodes if node not in skip for p in sources[name].parts(node)]


def tote(sources):
    """Open and without its flaps: the lattice under them takes more triangles than all the rest."""
    return sources["industrial_pastic_container"].parts("industrial_pastic_container")


def closed_toolbox(sources):
    """The lid turns around its hinge until it is shut."""
    source, name = sources["metal_toolbox"], "metal_toolbox"
    parts = source.parts(name) + source.parts(f"{name}_tray")
    hinge = source.nodes[f"{name}_lid"][1][:3, 3]
    shut = translation(*hinge) @ np.linalg.inv(_rotation(source.nodes[f"{name}_lid"][1])) @ translation(*-hinge)
    for node in source.nodes:
        if "lid" in node or "handle" in node:
            parts += [part.transformed(shut) for part in source.parts(node)]
    return parts


def _rotation(matrix):
    m = np.eye(4)
    m[:3, :3] = matrix[:3, :3] / np.linalg.norm(matrix[:3, :3], axis=0)
    return m


def piece(sources, number):
    """A pipe of the set, with its middle at the origin."""
    parts = sources[PIPES].parts(f"{PIPES}_pipe{number:02d}")
    points = np.concatenate([p.p for p in parts])
    return [p.transformed(translation(*-(points.min(0) + points.max(0)) / 2)) for p in parts]


def pipework(sources):
    """A stretch of plumbing torn out in one piece."""
    parts = []
    for height, side, way in ((0.0, -0.2, 0.0), (0.215, 0.2, 180.0)):
        layer = []
        for x in (-0.1955, 0.1955):
            layer += placed(piece(sources, 2), translation(x, 0, 0))
        layer += placed(piece(sources, 5), translation(0, 0.977 + 0.2164, 0) @ roll(180))
        parts += placed(placed(layer, LYING @ translation(0, -0.2164, 0)), translation(side, height, 0) @ turn(way))
    return parts


def placed(parts, matrix):
    return [part.transformed(matrix) for part in parts]


#: The models: what they are made of, the matrix that puts them in place, and the most triangles near and far.
MODELS = {
    "toolbox": (closed_toolbox, scaling(1.95), 1450, 520),
    "instrument": (whole("vintage_spacecraft_instrument"), scaling(2.3), 1450, 1450),
    "tote": (tote, scaling(1.5), 1450, 600),
    "drum_white": (whole("Barrel_01"), scaling(1.09), 900, 420),
    "drum_blue": (whole("Barrel_02"), scaling(1.18), 1000, 460),
    "drum_steel": (whole("barrel_03"), scaling(0.96), 800, 380),
    "gas_bottle": (whole("small_lpg_tank"), scaling(1.45), 1450, 560),
    "duct": (lambda sources: sources["modular_airduct_circular_01"].parts("modular_airduct_circular_triple"),
             scaling(1.48, 1.48, 1.0), 512, 300),
    "switchgear": (whole("utility_box_02"), scaling(0.9) @ LYING, 1450, 560),
    "generator": (whole("portable_generator"), scaling(0.96) @ turn(90), 1500, 1000),
    "cabinet": (whole("utility_box_01"), scaling(1.88) @ LYING, 2000, 640),
    "pipework": (pipework, scaling(0.93), 2900, 1300),
    "pipe": (lambda sources: piece(sources, 1), scaling(1.22) @ LYING, 500, 240),
}


#: What is made of many pieces that do not touch.
LOOSE = ("generator", "toolbox")


def standing(parts):
    points = np.concatenate([p.p for p in parts])
    low, high = points.min(0), points.max(0)
    return placed(parts, translation(-(low[0] + high[0]) / 2, -low[1], -(low[2] + high[2]) / 2))


def seen(part, eyes=160):
    """Without what nobody can see from outside, such as the inside of what is closed."""
    rng = np.random.default_rng(5)
    out = rng.normal(size=(eyes, 3))
    out *= 4.0 / np.linalg.norm(out, axis=1, keepdims=True)
    middle = (part.p.min(0) + part.p.max(0)) / 2
    return part.keep(bake.visible_triangles(part.p[part.tris], middle + out, rng, samples=2))


def _keeps_size(p, before, after):
    old, new = np.ptp(p[before], axis=0), np.ptp(p[after], axis=0)
    return (new > old * 0.96).all()


def simplified(part, wanted):
    """Fewer triangles, minding the normals and the texture, by meshoptimizer."""
    if len(part.tris) <= wanted:
        return part
    keys = np.concatenate([np.round(part.p, 5), np.round(part.n, 3), np.round(part.uv, 5)], 1) + 0.0
    _, first, where = np.unique(keys, axis=0, return_index=True, return_inverse=True)
    p, n, uv = (np.ascontiguousarray(values[first], np.float32) for values in (part.p, part.n, part.uv))
    indices = where.reshape(-1)[part.tris].astype(np.uint32).ravel()
    attributes = np.concatenate([n, uv], 1).astype(np.float32)
    # Few triangles are worth losing a seam for: each round minds the texture less. The first ones may drop
    # small loose parts, but not when that leaves next to nothing.
    for options in (PRUNE, 0):
        for weight in (1.0, 0.4, 0.12, 0.03, 0.0):
            out = np.zeros(len(indices), np.uint32)
            weights = np.array([0.5 * weight] * 3 + [weight] * 2, np.float32)
            count = _SIMPLIFY(out.ctypes.data, indices.ctypes.data, len(indices), p.ctypes.data, len(p), 12,
                              attributes.ctypes.data, 20, weights.ctypes.data, 5, None, wanted * 3, 1.0, options, None)
            if wanted * 0.6 <= count / 3 <= wanted * 1.02 and _keeps_size(p, indices, out[:count]):
                break
        else:
            continue
        break
    else:
        # Its parts are too torn for it.
        return mesh.reduced([part], wanted)[0]
    result = Part(part.material, p.astype(float), n.astype(float), uv.astype(float), out[:count].reshape(-1, 3).astype(np.int64))
    return result.keep(np.ones(len(result.tris), bool))


def by_pieces(part, wanted, least=0.004):
    """The same for what is made of many loose pieces: each gets its share by how large it is, so that a tank does
    not lose its shape to keep the screws. least: of the area of all of it, for a piece to stay."""
    _, where = np.unique(np.round(part.p, 5), axis=0, return_inverse=True)
    corners = where.reshape(-1)[part.tris]
    edges = np.concatenate([corners[:, :2], corners[:, 1:]])
    count = corners.max() + 1
    _, label = csgraph.connected_components(sparse.coo_matrix((np.ones(len(edges)), edges.T), (count, count)), False)
    label = label[corners[:, 0]]
    sides = part.p[part.tris]
    area = np.bincount(label, np.linalg.norm(np.cross(sides[:, 1] - sides[:, 0], sides[:, 2] - sides[:, 0]), axis=1))
    own = np.bincount(label)
    stay = np.flatnonzero(area > area.sum() * least)
    share = np.zeros(len(area))
    while len(stay):
        # What the simple ones do not need is for the rest.
        free = stay[share[stay] < own[stay]]
        left = wanted - share[np.setdiff1d(stay, free)].sum()
        offer = area[free] ** 0.7 / (area[free] ** 0.7).sum() * left
        share[free] = np.minimum(offer, own[free])
        if (offer <= own[free]).all():
            break
    parts = [simplified(part.keep(label == i), max(int(share[i]), 8)) for i in stay]
    return mesh.merge(parts)[0]


def _erase(pixels, boxes, rng):
    """Fills them with what is around, and with its grain."""
    for x0, y0, x1, y1 in boxes:
        a, b, c, d = max(y0 - 12, 0), min(y1 + 12, 1024), max(x0 - 12, 0), min(x1 + 12, 1024)
        area = pixels[a:b, c:d]
        hole = np.zeros(area.shape[:2], bool)
        hole[y0 - a:y1 - a, x0 - c:x1 - c] = True
        nearest = ndimage.distance_transform_edt(hole, return_distances=False, return_indices=True)
        # The median around each point of the edge, so that a scratch there does not become a stripe.
        calm = np.stack([ndimage.median_filter(area[..., i], 7) for i in range(3)], 2)
        filled = np.where(hole[..., None], calm[nearest[0], nearest[1]], area)
        for _ in range(60):
            soft = np.stack([ndimage.uniform_filter(filled[..., i], 5) for i in range(3)], 2)
            filled = np.where(hole[..., None], soft, area)
        grain = (area - calm)[~hole]
        grain = grain[np.abs(grain).max(1) <= np.percentile(np.abs(grain).max(1), 80)]
        noise = grain[rng.integers(0, len(grain), hole.shape)]
        pixels[a:b, c:d] = np.where(hole[..., None], filled + noise, area)
    return pixels


def _paint(pixels, how):
    """Red is only for danger, and nothing is as bright as a toy. In sRGB, from 0 to 1."""
    if "red" in how:
        value = pixels.max(2, keepdims=True)
        red = (pixels[..., :1] - pixels[..., 1:].max(2, keepdims=True)) / (value + 1e-3)
        part = np.clip((red - 0.30) / 0.25, 0, 1)
        pixels = pixels + (np.array(how["red"]) * np.clip(value * 1.45, 0.15, 1.15) - pixels) * part
    if "recolor" in how:
        old, new = (np.array(c) for c in how["recolor"])
        blue = (pixels[..., 2:] - pixels[..., :2].max(2, keepdims=True)) / (pixels.max(2, keepdims=True) + 1e-3)
        part = np.clip((blue - 0.3) / 0.2, 0, 1)
        pixels = pixels + (new + (pixels - old).mean(2, keepdims=True) * 0.9 - pixels) * part
    gray = pixels @ np.array([0.2126, 0.7152, 0.0722])
    return (gray[..., None] + (pixels - gray[..., None]) * (1.0 - how.get("fade", 0.0))) * np.array(how.get("tint", (1.0, 1.0, 1.0)))


def texture_of(root, name, kind):
    how, folder = SOURCES[name], root / name.split("/")[0] / "src/textures"
    tail = f"_{KINDS[kind]}_1k.jpg"
    return next(p for p in sorted(folder.iterdir()) if p.name.endswith(tail) and how.get("texture", "") in p.name)


def atlases(root):
    """Two pictures of each kind."""
    result = {(index, kind): np.zeros((ATLAS, ATLAS, 3), np.uint8) for index in (0, 1) for kind in KINDS}
    for name, how in SOURCES.items():
        index, column, row, cells = how["cell"]
        for kind in KINDS:
            pixels = np.asarray(Image.open(texture_of(root, name, kind)).convert("RGB").resize((1024, 1024)), float)
            pixels = _erase(pixels.copy(), how["erase"], np.random.default_rng(3))
            for (x0, y0, x1, y1), color in how.get("paint", []):
                if kind == "albedo":
                    pixels[y0:y1, x0:x1] = color + (pixels[y0:y1, x0:x1].mean(2, keepdims=True) - 170) * 0.08
            if kind == "orm":
                # Metals that only had the sky to reflect would be black here.
                pixels[..., 2] *= how.get("metal", 0.75)
            if kind == "albedo":
                pixels = _paint(pixels / 255, how) * 255
            size, x, y = cells * 512, column * 512, row * 512
            image = Image.fromarray(np.clip(np.round(pixels), 0, 255).astype(np.uint8))
            result[index, kind][y:y + size, x:x + size] = np.asarray(image.resize((size, size), Image.LANCZOS))
    return result


def models(sources, log):
    """By name, the parts of each one, near and far. Their material is the atlas."""
    cells = {}
    for name, how in SOURCES.items():
        index, column, row, size = how["cell"]
        cells[name.replace("/2", "_group02") if "/" in name else name] = (index, np.array([column, row]) / 4.0, size / 4.0)
    cells[f"{PIPES}_group01"] = cells[PIPES]
    result = {}
    for name, (make, matrix, near, far) in MODELS.items():
        moved = []
        for part in standing(placed(make(sources), matrix)):
            if part.material in GLASS:
                continue
            index, corner, size = cells[part.material]
            # A little inside, away from the neighbors in the atlas.
            uv = corner + (0.002 + np.clip(part.uv, 0, 1) * 0.996) * size
            moved.append(Part(f"debris_{'ab'[index]}", part.p, part.n, uv, part.tris))
        for kind, wanted in (("", near), ("_far", far)):
            joined = mesh.merge(moved)
            if len(joined) != 1:
                raise ValueError(f"{name} needs more than one draw call")
            fewer = by_pieces if name in LOOSE else simplified
            result[name + kind] = [fewer(seen(joined[0]), wanted)]
        log(f"{name}: {mesh.triangles(moved)} triangles, {len(seen(joined[0]).tris)} seen, now {len(result[name][0].tris)} and {len(result[name + '_far'][0].tris)}")
    return result


def read(root, sums):
    """The sources, downloaded if they are not in the folder. sums: their SHA-256."""
    result, found = {}, {}
    for name in SOURCES:
        if "/" not in name:
            path, found[name] = fetch.polyhaven(root, name, sums.get(name))
            result[name] = gltf.Source(path)
    return result, found
