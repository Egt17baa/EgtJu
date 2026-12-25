"""The debris: models of real things by Poly Haven, with few triangles and all in a few atlases."""
import ctypes
from pathlib import Path

import meshoptimizer
import numpy as np
from PIL import Image
from scipy import ndimage, sparse
from scipy.sparse import csgraph

from . import bake, fetch, gltf, mesh
from .gltf import Part, scaling, translation, turn

#: Side of each atlas. Not larger: the engine keeps, for each thread that loads, a buffer as large as the largest
#: texture, and with atlases of 2048 those buffers took 24 MB of video memory.
ATLAS = 1024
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
#: place in the atlases (which sheet, column, row and size, in cells of 512; each quarter of a sheet is an atlas), what is erased from it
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
    PIPES: dict(author="Jorge Camacho", cell=(1, 2, 3, 1), texture="group01", erase=[], red=(0.55, 0.42, 0.18), fade=0.05),
    PIPES + "/2": dict(author="Jorge Camacho", cell=(1, 3, 3, 1), texture="group02", erase=[], red=(0.62, 0.42, 0.14), fade=0.05),
}
#: Each kind of debris has a clear coat of paint of its own, in sRGB: crates are blue, barrels green, cargo yellow
#: and the large ones turquoise, as in orange they were taken for the ring of a warning; the hoops of the barrels are
#: white. Pipes and ducts are bare steel, so that not all is painted and nothing long turns pinkish near the fire. Red
#: is left for danger, and violet for robot scrap.
BLUE, GREEN, YELLOW, TURQUOISE, WHITE = (0.13, 0.37, 0.64), (0.22, 0.48, 0.31), (0.76, 0.57, 0.13), (0.07, 0.55, 0.56), (0.76, 0.78, 0.81)
#: Over which color, and what of it takes it: what is at least "least" bright, and at most "most" (trims, stripes,
#: rubber and holes keep their own). "only": nothing but what was already of that warm color. "steel": no paint, only
#: the metal. "hoops": bands of "band" (white), from and to which part of the height, or of the longest side with
#: "along".
HOOPS = ((0.24, 0.31), (0.69, 0.76))
COATS = {
    "metal_toolbox": dict(color=BLUE, least=0.16, most=0.62),
    "vintage_spacecraft_instrument": dict(color=BLUE, least=0.2, most=0.66),
    "industrial_pastic_container": dict(color=BLUE, least=0.16, most=0.75),
    "Barrel_01": dict(color=GREEN, least=0.3, most=1.0, hoops=HOOPS),
    "Barrel_02": dict(color=GREEN, least=0.16, most=0.6, hoops=HOOPS),
    "barrel_03": dict(color=GREEN, least=0.16, most=0.75, hoops=HOOPS),
    "small_lpg_tank": dict(color=GREEN, least=0.12, most=1.0),
    "utility_box_02": dict(color=YELLOW, least=0.2, most=0.62),
    "portable_generator": dict(color=YELLOW, only=True),
    "modular_airduct_circular_01": dict(steel=True, hoops=((0.06, 0.13), (0.87, 0.94)), band=YELLOW, along=True),
    "utility_box_01": dict(color=TURQUOISE, least=0.2, most=0.6, hoops=((0.30, 0.40),), along=True),
    PIPES: dict(steel=True),
    PIPES + "/2": dict(steel=True),
}
#: Clean steel.
STEEL = (0.66, 0.69, 0.73)
#: The fine scratches of every paint, from assetlib/wear.py.
WEAR = Path(__file__).resolve().parents[2] / "assets/ambientcg/wear.png"
#: Bare metal where the paint is gone, which is only at the edges.
BARE = (0.70, 0.72, 0.75)
LUMA = np.array([0.2126, 0.7152, 0.0722])
#: Edges sharper than this, in degrees, get worn.
SHARP = 38.0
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
#: Their boxes are the bodies that hit things: as large, on average for each kind, as in the game before these models
#: (tests/integration/test_player_model.gd measures it), and never over Debris.SIZES. The cargo is stretched for it.
MODELS = {
    "toolbox": (closed_toolbox, scaling(2.44), 1450, 520),
    "instrument": (whole("vintage_spacecraft_instrument"), scaling(2.3), 1450, 1450),
    "tote": (tote, scaling(1.5), 1450, 600),
    "drum_white": (whole("Barrel_01"), scaling(1.01), 900, 420),
    "drum_blue": (whole("Barrel_02"), scaling(1.1), 1000, 460),
    "drum_steel": (whole("barrel_03"), scaling(0.89), 800, 380),
    "gas_bottle": (whole("small_lpg_tank"), scaling(1.24), 1450, 1000),
    "duct": (lambda sources: sources["modular_airduct_circular_01"].parts("modular_airduct_circular_triple"),
             scaling(2.22, 1.5, 1.05), 512, 300),
    "switchgear": (whole("utility_box_02"), scaling(0.905, 1.27, 1.25) @ LYING, 1450, 560),
    "generator": (whole("portable_generator"), scaling(1.15, 0.99, 1.2) @ turn(90), 1500, 1000),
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


def _cells():
    """By material, its place in the atlases, as SOURCES names it."""
    return {name.replace("/2", "_group02") if "/" in name else name: name for name in SOURCES} | {f"{PIPES}_group01": PIPES}


def _line(mask, a, b, wide):
    """Marks what is at most "wide" pixels away from the segment."""
    size = mask.shape[0]
    low = np.maximum(np.floor(np.minimum(a, b) - wide).astype(int), 0)
    high = np.minimum(np.ceil(np.maximum(a, b) + wide).astype(int) + 1, size)
    if (high <= low).any():
        return
    x, y = np.meshgrid(np.arange(low[0], high[0]) + 0.5, np.arange(low[1], high[1]) + 0.5)
    along = b - a
    t = np.clip(((x - a[0]) * along[0] + (y - a[1]) * along[1]) / max(along @ along, 1e-9), 0, 1)
    near = np.clip(1.0 - np.hypot(x - a[0] - t * along[0], y - a[1] - t * along[1]) / wide, 0, 1)
    area = mask[low[1]:high[1], low[0]:high[0]]
    np.maximum(area, near, out=area)


def _sharp_edges(mask, part, wide):
    """Over the texture of a model, where its outer edges are."""
    size = mask.shape[0]
    _, where = np.unique(np.round(part.p, 4), axis=0, return_inverse=True)
    corners = where.reshape(-1)[part.tris]
    sides = part.p[part.tris]
    normals = np.cross(sides[:, 1] - sides[:, 0], sides[:, 2] - sides[:, 0])
    normals /= np.linalg.norm(normals, axis=1, keepdims=True) + 1e-12
    edges = {}
    for triangle, three in enumerate(corners):
        for k in range(3):
            a, b = three[k], three[(k + 1) % 3]
            if a != b:
                edges.setdefault((min(a, b), max(a, b)), []).append((triangle, k))
    cosine = np.cos(np.radians(SHARP))
    for found in edges.values():
        if len(found) != 2:
            continue
        (first, k), (second, j) = found
        opposite = sides[second][(j + 2) % 3]
        # Only those that stick out: paint does not wear inside a corner.
        if normals[first] @ normals[second] > cosine or normals[first] @ (opposite - sides[first][k]) > 0:
            continue
        for triangle, side in found:
            uv = np.clip(part.uv[part.tris[triangle]], 0, 1) * size
            _line(mask, uv[side], uv[(side + 1) % 3], wide)


def _heights(out, part, low_end, span, axis):
    """Over the texture of a model, how far along an axis each point is, from 0 to 1."""
    size = out.shape[0]
    for tri in part.tris:
        uv, y = np.clip(part.uv[tri], 0, 1) * size, (part.p[tri, axis] - low_end) / span
        low = np.maximum(np.floor(uv.min(0) - 1).astype(int), 0)
        high = np.minimum(np.ceil(uv.max(0) + 1).astype(int), size)
        (ax, ay), (bx, by), (cx, cy) = uv
        area = (bx - ax) * (cy - ay) - (cx - ax) * (by - ay)
        if abs(area) < 1e-9 or (high <= low).any():
            continue
        x, yy = np.meshgrid(np.arange(low[0], high[0]) + 0.5, np.arange(low[1], high[1]) + 0.5)
        v = ((x - ax) * (cy - ay) - (cx - ax) * (yy - ay)) / area
        w = ((bx - ax) * (yy - ay) - (x - ax) * (by - ay)) / area
        inside = (v >= -0.05) & (w >= -0.05) & (v + w <= 1.05)
        value = y[0] + v * (y[1] - y[0]) + w * (y[2] - y[0])
        out[low[1]:high[1], low[0]:high[0]][inside] = value[inside]


def _marks(sources):
    """By source, over its texture: where its edges are, and for the ones with hoops, how high each point is."""
    cells, edges, heights = _cells(), {}, {}
    for make, matrix, _, _ in MODELS.values():
        parts = standing(placed(make(sources), matrix))
        points = np.concatenate([part.p for part in parts])
        for part in parts:
            name = cells.get(part.material)
            if name is None or name not in COATS:
                continue
            size = SOURCES[name]["cell"][3] * 512
            mask = edges.setdefault(name, np.zeros((size, size)))
            _sharp_edges(mask, part, 5.0)
            if "hoops" in COATS[name]:
                axis = int(np.ptp(points, axis=0).argmax()) if COATS[name].get("along") else 1
                _heights(heights.setdefault(name, np.full((size, size), -1.0)), part, points[:, axis].min(),
                         np.ptp(points[:, axis]), axis)
    return edges, heights


def _clouds(size, grain, rng):
    """Soft spots around 0, with a deviation of 1."""
    noise = ndimage.gaussian_filter(rng.random((size, size)), grain, mode="wrap")
    return (noise - noise.mean()) / (noise.std() + 1e-9)


def _coated(pictures, how, edge, height, rng):
    """pictures: albedo and ORM, from 0 to 1. Paints them anew, with what the old ones had that is fine: scratches,
    lines and shade, but no stains. Only the edges are worn down to the metal. Neither its tone nor its shine are
    even, or it would look like plastic."""
    albedo, orm = pictures["albedo"], pictures["orm"]
    size = albedo.shape[0]
    light = albedo @ LUMA
    steel = how.get("steel", False)
    if steel:
        paint = light > 0.12
    elif how.get("only"):
        paint = ((albedo[..., 2] < albedo[..., 0] * 0.6) & (albedo[..., 0] > 0.3) & (albedo[..., 1] > albedo[..., 0] * 0.55))
    else:
        paint = (light > how["least"]) & (light < how["most"])
        # Warning signs keep their yellow, and stripes their orange.
        paint &= ~((albedo[..., 2] < albedo[..., 0] * 0.45) & (light > 0.45))
    paint = ndimage.gaussian_filter(ndimage.binary_opening(paint).astype(float), 0.8)
    broad = ndimage.gaussian_filter(light, size / 64)
    fine = np.clip(light - ndimage.gaussian_filter(light, 2.5), -0.12, 0.12)
    usual = np.median(light[paint > 0.5]) if (paint > 0.5).any() else 0.4
    shade = np.clip((broad / max(usual, 0.05)) ** 0.12, 0.74, 1.12) + fine * 1.4
    spots, speckle, runs = _clouds(size, size / 45, rng), _clouds(size, 2.0, rng), _clouds(size, size / 110, rng)
    scratches = np.asarray(Image.open(WEAR).convert("RGB").resize((size, size), Image.LANCZOS), float)[..., 0] / 255
    color = np.broadcast_to(np.array(STEEL if steel else how["color"]), albedo.shape).copy()
    banded = np.zeros((size, size), bool)
    if height is not None:
        for low, high in how["hoops"]:
            banded |= (height > low) & (height < high)
        color[banded] = how.get("band", WHITE)
    # What is not painted keeps half of its rust.
    gray = light[..., None]
    rust = np.clip((albedo[..., 0] - albedo[..., 2]) / (albedo.max(2) + 1e-3) * 2.5 - 0.3, 0, 1)[..., None]
    albedo = albedo + (gray - albedo) * rust * 0.55
    # Hardly any spots: more of them, in the tone or in the shine, look like clouds on the paint.
    tone = shade * (1.0 + spots * 0.015 + speckle * 0.018)
    coat = color * tone[..., None]
    albedo = albedo + (coat - albedo) * paint[..., None]
    rough = np.clip(0.36 - fine * 1.2 + spots * 0.03 + scratches * 0.22 + speckle * 0.015, 0.18, 0.62)
    orm[..., 1] += (rough - orm[..., 1]) * paint
    orm[..., 1] *= 1.0 - (1.0 - paint) * 0.15
    bare_part = paint * ~banded if steel else 0.0 * paint
    orm[..., 2] += ((0.12 + (0.48 * (bare_part > 0.5))) - orm[..., 2]) * paint
    # Long stretches of an edge are worn, and others are not: even wear would look like a dashed line.
    worn = np.clip((edge * (0.55 + 0.18 * speckle + 0.42 * runs) - 0.40) * 3.5, 0, 1)
    # And some of the long scratches go through.
    worn = np.maximum(worn, np.clip((scratches - 0.55) * 2.5, 0, 0.8)) * paint
    albedo += (np.array(BARE) * (0.9 + fine[..., None] * 2) - albedo) * worn[..., None]
    orm[..., 1] += (0.28 - orm[..., 1]) * worn
    orm[..., 2] += (0.8 - orm[..., 2]) * worn
    pictures["albedo"] = np.clip(albedo, 0, 1)


def _atlas(how):
    """The name of the atlas of a source, and its corner there, from 0 to 1."""
    sheet, column, row, cells = how["cell"]
    return f"debris_{'ab'[sheet]}{row // 2 * 2 + column // 2}", np.array([column % 2, row % 2]) / 2.0, cells / 2.0


def atlases(root, sources):
    """By atlas and kind, its picture."""
    edges, heights = _marks(sources)
    result = {(index, kind): np.zeros((ATLAS * 2, ATLAS * 2, 3), np.uint8) for index in (0, 1) for kind in KINDS}
    for name, how in SOURCES.items():
        index, column, row, cells = how["cell"]
        size, x, y = cells * 512, column * 512, row * 512
        pictures = {}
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
            image = Image.fromarray(np.clip(np.round(pixels), 0, 255).astype(np.uint8))
            pictures[kind] = np.asarray(image.resize((size, size), Image.LANCZOS), float) / 255
        if name in COATS:
            _coated(pictures, COATS[name], edges.get(name, np.zeros((size, size))), heights.get(name),
                    np.random.default_rng(7))
        for kind in KINDS:
            result[index, kind][y:y + size, x:x + size] = np.clip(np.round(pictures[kind] * 255), 0, 255).astype(np.uint8)
    used = {_atlas(how)[0] for how in SOURCES.values()}
    quarters = {(f"debris_{'ab'[index]}{quarter}", kind): sheet[quarter // 2 * ATLAS:][:ATLAS, quarter % 2 * ATLAS:][:, :ATLAS]
                for (index, kind), sheet in result.items() for quarter in range(4)}
    return {key: pixels for key, pixels in quarters.items() if key[0] in used}


def models(sources, log):
    """By name, the parts of each one, near and far. Their material is the atlas."""
    cells = {material: _atlas(SOURCES[name]) for material, name in _cells().items()}
    result = {}
    for name, (make, matrix, near, far) in MODELS.items():
        moved = []
        for part in standing(placed(make(sources), matrix)):
            if part.material in GLASS:
                continue
            atlas, corner, size = cells[part.material]
            # A little inside, away from the neighbors in the atlas.
            uv = corner + (0.002 + np.clip(part.uv, 0, 1) * 0.996) * size
            moved.append(Part(atlas, part.p, part.n, uv, part.tris))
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
