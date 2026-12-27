"""Bare ground and rock: the textures of Poly Haven that they use, and how their shapes are made."""
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter
from scipy.spatial import Delaunay

from . import mesh
from .gltf import Part, Source
from .surfaces import Surface, texture_import

#: By material: its source, the side of its square in metres, and the light and the contrast that are left in its color.
SHEETS = {"regolith": ("moon_dusted_05", 5.0, 0.74, 1.5), "crag": ("rock_face_03", 4.0, 0.62, 0.62)}
#: The stones, scanned one by one, by the same source.
STONES = ("moon_rock_01", "moon_rock_02", "moon_rock_03", "moon_rock_04", "moon_rock_05", "moon_rock_06")
_THREE = "Greg Zaal, Rico Cilliers and Jenelle van Heerden"
AUTHORS = {"moon_dusted_05": "Greg Zaal, Rico Cilliers, Jenelle van Heerden and Dario Barresi", "rock_face_03": "Dario Barresi and Rico Cilliers",
           "moon_rock_01": "Greg Zaal, Rico Cilliers, Jenelle van Heerden and Dario Barresi", **dict.fromkeys(STONES[1:], _THREE)}
TITLES = {name: name.replace("_", " ").title() for name in AUTHORS}
KINDS = {"albedo": "diff", "orm": "arm", "normal": "nor_gl"}
#: What changes in each one, as in surfaces.Surface. The dust is gold where the light is, and pink where it is not.
MATERIALS = {"regolith": dict(tint=(0.43, 0.357, 0.327), roughness=1.0, metallic=0.0, normal_scale=1.5),
             "crag": dict(tint=(0.80, 0.66, 0.63), roughness=1.0, metallic=0.0, normal_scale=1.35)}


def textures(downloads, folder):
    """Writes the sheets in the folder: their colors, gray, so that each place gives them its own."""
    for name, (source, _metres, light, contrast) in SHEETS.items():
        for kind, mark in KINDS.items():
            picture = Image.open(next((Path(downloads) / source / "src/textures").glob(f"*_{mark}_1k.jpg"))).convert("RGB")
            if kind == "albedo":
                gray = np.asarray(picture.convert("L"), float) / 255.0
                # Without its large stains, which would be seen again and again.
                gray = gray - gaussian_filter(gray, 90, mode="wrap") * 0.8 - gray.mean() * 0.2
                picture = Image.fromarray(np.round(np.clip(light + gray * contrast, 0, 1) * 255).astype(np.uint8)).convert("RGB")
            path = Path(folder) / f"{name}_{kind}.jpg"
            path.parent.mkdir(parents=True, exist_ok=True)
            picture.save(path, quality=90, subsampling=0, optimize=True)
            texture_import(path, compressed=True, normal=kind == "normal")


def surfaces(folder):
    result = {}
    for name, values in MATERIALS.items():
        surface = Surface(name)
        surface.faded, surface.used = 0.0, 0.0
        for kind in KINDS:
            setattr(surface, kind, Path(folder) / f"{name}_{kind}.jpg")
        for field, value in values.items():
            setattr(surface, field, value)
        result[name] = surface
    return result


# --- Noise -----------------------------------------------------------------------------------------------------------

def noise(points, seed=0):
    """Smooth noise of 1 metre, from -1 to 1."""
    table = np.random.default_rng(1000 + seed).uniform(-1, 1, 4096)
    cell = np.floor(points).astype(np.int64)
    t = points - cell
    t = t * t * t * (t * (t * 6 - 15) + 10)
    total = 0.0
    for corner in np.ndindex(2, 2, 2):
        at = cell + corner
        value = table[(at[:, 0] * 73856093 ^ at[:, 1] * 19349663 ^ at[:, 2] * 83492791) & 4095]
        total = total + value * np.prod(np.where(corner, t, 1 - t), 1)
    return total


def rough(points, size, octaves=4, seed=0, ridged=False):
    """Noise of several sizes, the largest one first. ridged: with sharp crests."""
    total, weight, most = 0.0, 1.0, 0.0
    for i in range(octaves):
        value = noise(np.asarray(points, float) / size * 2.03 ** i + i * 17.3, seed + i)
        total = total + weight * (1 - 2 * np.abs(value) if ridged else value)
        most += weight
        weight *= 0.5
    return total / most


# --- Outlines --------------------------------------------------------------------------------------------------------

def smooth(corners, step, wobble=0.0, seed=0):
    """A closed outline through some corners (x, z), rounded, with a point every so many metres."""
    corners = np.asarray(corners, float)
    count, curve = len(corners), []
    for i in range(count):
        a, b, c, d = (corners[(i + k - 1) % count] for k in range(4))
        for t in np.arange(24) / 24:
            curve.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    curve = np.array(curve)
    length = np.r_[0, np.cumsum(np.linalg.norm(np.diff(np.r_[curve, curve[:1]], axis=0), axis=1))]
    at = np.arange(int(length[-1] / step)) / int(length[-1] / step) * length[-1]
    ring = np.stack([np.interp(at, length, np.r_[curve[:, k], curve[0, k]]) for k in (0, 1)], 1)
    if wobble:
        ring = ring + outwards(ring) * (rough(np.c_[ring, 0 * at], 3.0, 3, seed) * wobble)[:, None]
    return ring


def area(ring):
    x, z = np.asarray(ring).T
    return 0.5 * (x * np.roll(z, -1) - np.roll(x, -1) * z).sum()


def outwards(ring):
    """At each point of a closed outline, the way out."""
    way = np.roll(ring, -1, 0) - np.roll(ring, 1, 0)
    out = np.stack([way[:, 1], -way[:, 0]], 1) * np.sign(area(ring))
    return out / np.linalg.norm(out, axis=1, keepdims=True)


def inside(points, ring):
    """If each point (x, z) is within a closed outline."""
    points, ring = np.asarray(points, float), np.asarray(ring, float)
    result = np.zeros(len(points), bool)
    for (ax, az), (bx, bz) in zip(ring, np.roll(ring, -1, 0)):
        if az == bz:
            continue
        cross = ax + (points[:, 1] - az) / (bz - az) * (bx - ax)
        result ^= ((az > points[:, 1]) != (bz > points[:, 1])) & (points[:, 0] < cross)
    return result


def away(points, ring):
    """How far each point (x, z) is from a closed outline, negative inside of it."""
    points, a = np.asarray(points, float), np.asarray(ring, float)
    b = np.roll(a, -1, 0)
    best = np.full(len(points), np.inf)
    for p, q in zip(a, b):
        way = q - p
        t = np.clip((points - p) @ way / max(way @ way, 1e-9), 0, 1)
        best = np.minimum(best, np.linalg.norm(points - p - t[:, None] * way, axis=1))
    return np.where(inside(points, ring), -best, best)


# --- Shapes ----------------------------------------------------------------------------------------------------------

def scatter(low, high, spacing, rng):
    """Points that are about spacing(points) from one another, without rows."""
    points = rng.uniform(low, high, (60_000, 2))
    wanted = spacing(points)
    cell, taken, kept = wanted.max(), {}, []
    for (x, z), gap in zip(points, wanted):
        i, j = int(x // cell), int(z // cell)
        near = [other for a in (-1, 0, 1) for b in (-1, 0, 1) for other in taken.get((i + a, j + b), ())]
        if all((x - u) ** 2 + (z - v) ** 2 > ((gap + g) * 0.42) ** 2 for u, v, g in near):
            taken.setdefault((i, j), []).append((x, z, gap))
            kept.append((x, z))
    return np.array(kept).reshape(-1, 2)


def joined(material, points, wanted, height=None, metres=SHEETS["regolith"][1]):
    """Ground through some points (x, z): the triangles whose middle is wanted. height: of each point."""
    points = points[np.unique(np.round(points, 2), axis=0, return_index=True)[1]]
    tris = Delaunay(points).simplices
    p = np.c_[points[:, 0], np.zeros(len(points)) if height is None else height(points), points[:, 1]]
    part = Part(material, p, np.zeros_like(p), points / metres, tris[wanted(points[tris].mean(1))])
    areas, faces = mesh.areas_and_normals(part)
    part.tris[faces[:, 1] < 0] = part.tris[faces[:, 1] < 0][:, ::-1]
    return softened(part.keep(areas > 1e-4))


def sheet_of(material, ring, spacing, rng):
    """Flat ground within an outline. spacing: metres between its points."""
    free = scatter(ring.min(0), ring.max(0), spacing, rng)
    free = free[away(free, ring) < -0.5 * spacing(free)]
    return joined(material, np.r_[ring, free], lambda centers: inside(centers, ring))


def whole(part):
    """Its points once each: the simplifier leaves the ones of each side apart."""
    _, first, where = np.unique(np.round(part.p, 4), axis=0, return_index=True, return_inverse=True)
    return Part(part.material, part.p[first], part.n[first], part.uv[first], where.reshape(-1)[part.tris])


def softened(part, crease=0.0):
    """With the normals of its shape: one for each point or, with crease, leaning to the one of each face."""
    areas, faces = mesh.areas_and_normals(part)
    n = np.zeros_like(part.p)
    for i in range(3):
        np.add.at(n, part.tris[:, i], faces * areas[:, None])
    # Where its faces look away from each other there is none.
    n[np.linalg.norm(n, axis=1) < 1e-9] = (0.0, 1.0, 0.0)
    n /= np.linalg.norm(n, axis=1, keepdims=True)
    if crease <= 0.0:
        return Part(part.material, part.p, n, part.uv, part.tris)
    corners = part.tris.reshape(-1)
    n = n[corners] * (1 - crease) + np.repeat(faces, 3, 0) * crease
    n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-12
    return Part(part.material, part.p[corners], n, part.uv[corners], np.arange(len(corners)).reshape(-1, 3))


def relaid(part, metres):
    """The texture laid on each triangle from the axis that it faces most."""
    corners = part.p[part.tris]
    axis = np.abs(mesh.areas_and_normals(part)[1]).argmax(1)
    pick = np.array([(2, 1), (0, 2), (0, 1)])[axis]
    uv = np.stack([np.take_along_axis(corners, np.repeat(pick[:, None, k:k + 1], 3, 1), 2)[..., 0] for k in (0, 1)], 2)
    uv[..., 1] = np.where((axis == 1)[:, None], uv[..., 1], -uv[..., 1])
    flat = part.tris.reshape(-1)
    return mesh.weld(Part(part.material, part.p[flat], part.n[flat], uv.reshape(-1, 2) / metres, np.arange(len(flat)).reshape(-1, 3)))


def cliff(material, ring, levels, seed=0, crease=0.0, metres=4.0, top=0.0):
    """What goes down from an outline. levels: of each row, how deep it is, how much of the way to the middle it has
    gone, how many metres in and how rough it is. top: how high each point of the outline is."""
    ring = np.asarray(ring, float)
    count, out, middle = len(ring), outwards(ring), ring.mean(0)
    rows = []
    for deep, shrink, inward, lump in levels:
        flat = middle + (ring - middle) * (1 - shrink) - out * inward
        p = np.c_[flat[:, 0], top * np.exp(-deep / 8.0) + np.full(count, -float(deep)), flat[:, 1]]
        if lump:
            strata = rough(p * (1.0, 2.6, 1.0), 5.0, 4, seed, ridged=True)
            block = rough(p, 11.0, 2, seed + 9)
            p[:, [0, 2]] += out * ((strata * 0.8 + block * 0.9) * lump)[:, None]
            p[:, 1] += rough(p, 4.0, 2, seed + 5) * lump * 0.35
        rows.append(p)
    i, tris = np.arange(count), []
    for k in range(len(rows) - 1):
        a, b = k * count + i, k * count + (i + 1) % count
        tris += [np.stack([a, b, b + count], 1), np.stack([a, b + count, a + count], 1)]
    p = np.concatenate(rows)
    part = Part(material, p, np.zeros_like(p), np.zeros((len(p), 2)), np.concatenate(tris))
    areas, faces = mesh.areas_and_normals(part)
    if (faces[:, [0, 2]] * out[part.tris[:, 0] % count]).sum(1) @ areas < 0:
        part.tris = part.tris[:, ::-1]
    return relaid(softened(part, crease), metres)


def stones(downloads):
    """The scanned ones, by name, one metre long, with their middle over the origin and their foot at y = 0."""
    result = {}
    for name in STONES:
        source = Source(Path(downloads) / name / "src" / f"{name}.gltf")
        part = mesh.merge(source.parts(sorted(source.nodes)[0]))[0]
        low, high = part.p.min(0), part.p.max(0)
        part.p = (part.p - [(low[0] + high[0]) / 2, low[1], (low[2] + high[2]) / 2]) / (high - low).max()
        # Only its shape stays: with nothing else, its points are joined and it can be made simpler.
        points, where = np.unique(np.round(part.p, 4), axis=0, return_inverse=True)
        result[name] = softened(Part("crag", points, np.zeros_like(points), np.zeros((len(points), 2)), where.reshape(-1)[part.tris]))
    return result
