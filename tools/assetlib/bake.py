"""Bakes the light of a level into its vertices, and into a texture for its floor.

Every point gets the light that arrives from the emitters (with soft shadows) and what
the rest of the level reflects. It is what a phone cannot compute while playing."""
import numpy as np
from embreex import mesh_construction
from embreex import rtcore_scene

BATCH = 1 << 20
#: Largest value that a vertex or a texel can store.
RANGE = 6.0
GAMMA = 2.2


class Emitters:
    """Triangles that give light. Each group gets its own share of the samples."""

    def __init__(self):
        self.groups = []

    def add(self, corners, radiance, samples):
        """corners: N x 3 x 3; radiance: one color, or one per triangle."""
        corners = np.asarray(corners, float)
        cross = np.cross(corners[:, 1] - corners[:, 0], corners[:, 2] - corners[:, 0])
        double_area = np.linalg.norm(cross, axis=1)
        good = double_area > 1e-9
        corners, cross, double_area = corners[good], cross[good], double_area[good]
        radiance = np.broadcast_to(np.asarray(radiance, float), (len(good), 3))[good]
        power = double_area / 2.0 * radiance.sum(1)
        self.groups.append((corners, cross / double_area[:, None], radiance, power / power.sum(),
                            double_area / 2.0, samples))

    def picks(self, rng):
        """The same samples for every point: soft shadows without noise."""
        points, normals, weights = [], [], []
        for corners, normal, radiance, chance, area, samples in self.groups:
            order = (np.arange(samples) + rng.random()) / samples
            index = np.minimum(np.searchsorted(np.cumsum(chance), order), len(chance) - 1)
            u, v = _halton(samples, 2), _halton(samples, 3)
            root = np.sqrt(u)
            bary = np.stack([1 - root, root * (1 - v), root * v], 1)
            points.append((corners[index] * bary[:, :, None]).sum(1))
            normals.append(normal[index])
            weights.append(radiance[index] * (area[index] / chance[index] / samples)[:, None])
        return np.concatenate(points), np.concatenate(normals), np.concatenate(weights)


def _halton(count, base):
    result = np.zeros(count)
    for i in range(count):
        f, n = 1.0, i + 1
        while n:
            f /= base
            result[i] += f * (n % base)
            n //= base
    return result


class Tracer:
    def __init__(self, corners, thin=None):
        """thin: which triangles have no inside, like a leaf, and reflect the same from both sides."""
        self.thin = thin
        self.scene = rtcore_scene.EmbreeScene()
        self.mesh = mesh_construction.TriangleMesh(self.scene, corners.astype(np.float32))
        cross = np.cross(corners[:, 1] - corners[:, 0], corners[:, 2] - corners[:, 0])
        self.normals = cross / (np.linalg.norm(cross, axis=1, keepdims=True) + 1e-20)

    def hit(self, origins, directions):
        return self.scene.run(origins.astype(np.float32), directions.astype(np.float32), output=True)

    def is_clear(self, origins, directions, distances):
        found = self.scene.run(origins.astype(np.float32), directions.astype(np.float32),
                               distances.astype(np.float32), query="OCCLUDED")
        return found != 0


def visible_triangles(corners, eyes, rng, samples=4):
    """The triangles that face some of the eyes with nothing in between."""
    tracer = Tracer(corners)
    seen = np.zeros(len(corners), bool)
    for eye in eyes:
        rest = np.flatnonzero(~seen)
        towards = eye - corners[rest].mean(1)
        rest = rest[(towards * tracer.normals[rest]).sum(1) > 0.0]
        for _ in range(samples):
            weights = rng.dirichlet((0.7, 0.7, 0.7), len(rest))
            target = (corners[rest] * weights[:, :, None]).sum(1) + tracer.normals[rest] * 0.004
            path = target - eye
            clear = tracer.is_clear(np.broadcast_to(eye, path.shape), path, np.full(len(path), 0.9995))
            seen[rest[clear]] = True
            rest = rest[~clear]
    return seen


def _frames(normals):
    helper = np.where(np.abs(normals[:, 1:2]) < 0.99, [[0.0, 1.0, 0.0]], [[1.0, 0.0, 0.0]])
    tangent = np.cross(helper, normals)
    tangent /= np.linalg.norm(tangent, axis=1, keepdims=True)
    return tangent, np.cross(normals, tangent)


def direct_light(tracer, points, normals, emitters, rng):
    """Light over pi that arrives straight from the emitters, and its main direction."""
    where, facing, power = emitters.picks(rng)
    light, flow = np.zeros((len(points), 3)), np.zeros((len(points), 3))
    for start in range(0, len(points), max(BATCH // len(where), 1)):
        block = slice(start, start + max(BATCH // len(where), 1))
        p, n = points[block], normals[block]
        path = where[None] - p[:, None]
        distance = np.linalg.norm(path, axis=2)
        path /= distance[:, :, None] + 1e-9
        amount = np.clip((path * n[:, None]).sum(2), 0, None) * np.clip(-(path * facing[None]).sum(2), 0, None)
        amount /= np.pi * np.maximum(distance ** 2, 0.3)
        rays = np.nonzero(amount > 1e-7)
        clear = tracer.is_clear(p[rays[0]], path[rays], distance[rays] - 0.03)
        amount[rays] *= clear
        arriving = amount[:, :, None] * power[None]
        light[block] = arriving.sum(1)
        flow[block] = (arriving.sum(2)[:, :, None] * path).sum(1)
    return light, flow


def bounced_light(tracer, points, normals, look_up, samples):
    """Light over pi reflected by the level. look_up gives the light that leaves each hit."""
    u, v = _halton(samples, 2), _halton(samples, 3)
    radius, angle = np.sqrt(u), 2 * np.pi * v
    local = np.stack([radius * np.cos(angle), radius * np.sin(angle), np.sqrt(1 - u)], 1)
    light, flow, inside = np.zeros((len(points), 3)), np.zeros((len(points), 3)), np.zeros(len(points))
    size = max(BATCH // samples, 1)
    for start in range(0, len(points), size):
        p, n = points[start:start + size], normals[start:start + size]
        tangent, bitangent = _frames(n)
        directions = (local[None, :, :1] * tangent[:, None] + local[None, :, 1:2] * bitangent[:, None]
                      + local[None, :, 2:] * n[:, None]).reshape(-1, 3)
        found = tracer.hit(np.repeat(p, samples, axis=0), directions)
        triangle = found["primID"]
        hits = np.flatnonzero(triangle >= 0)
        front = (tracer.normals[triangle[hits]] * directions[hits]).sum(1) < 0.0
        if tracer.thin is not None:
            front |= tracer.thin[triangle[hits]]
        behind = np.zeros(len(directions))
        behind[hits[~front]] = 1.0
        inside[start:start + size] = behind.reshape(-1, samples).mean(1)
        hits = hits[front]
        arriving = np.zeros((len(directions), 3))
        arriving[hits] = look_up(triangle[hits], found["u"][hits], found["v"][hits])
        light[start:start + size] = arriving.reshape(-1, samples, 3).mean(1)
        flow[start:start + size] = (arriving.sum(1)[:, None] * directions).reshape(-1, samples, 3).mean(1)
    return light, flow, inside


def without(corners, absent):
    """The same triangles, with those far away and without size, so that nothing finds them."""
    if absent is None:
        return corners
    corners = corners.copy()
    corners[absent] = (0.0, -900.0, 0.0)
    return corners


def light_again(tracer, points, normals, look_up, emitters, samples=96):
    """The light of some points once other things stand there."""
    start = points + normals * 0.02
    direct, flow = direct_light(tracer, start, normals, emitters, np.random.default_rng(7))
    bounced, bounced_flow, _ = bounced_light(tracer, start, normals, look_up, samples)
    light = direct + bounced
    return light, (flow + bounced_flow) / np.maximum(light.sum(1, keepdims=True), 1e-6)


def bake(corners, points, normals, corner_points, albedo, emitters, bounces=3, samples=96, log=print, absent=None, thin=None):
    """corner_points: for each triangle, the index of the point of each of its corners.
    absent: which triangles get their light but throw no shadow. thin: see Tracer.
    Returns the light over pi and its direction, of length 1 when all comes from one side."""
    rng = np.random.default_rng(7)
    tracer = Tracer(without(corners, absent), thin)
    # A little away from the surface and from the edges, where other pieces may touch it.
    inward = np.zeros_like(points)
    weight = np.zeros(len(points))
    centers = np.repeat(corners.mean(1), 3, axis=0)
    np.add.at(inward, corner_points.reshape(-1), centers)
    np.add.at(weight, corner_points.reshape(-1), 1.0)
    inward /= np.maximum(weight, 1.0)[:, None]
    start = points + (inward - points) * 0.08 + normals * 0.02
    direct, direct_flow = direct_light(tracer, start, normals, emitters, rng)
    log(f"  direct light on {len(points)} points")
    total, flow = direct, direct_flow
    for bounce in range(bounces):
        def look_up(triangle, u, v):
            corner = corner_points[triangle]
            light = (total[corner[:, 0]] * (1 - u - v)[:, None] + total[corner[:, 1]] * u[:, None]
                     + total[corner[:, 2]] * v[:, None])
            return light * albedo[triangle]
        last = bounce == bounces - 1
        light, bounced_flow, inside = bounced_light(tracer, start, normals, look_up, samples if last else samples // 3)
        total, flow = direct + light, direct_flow + bounced_flow
        total, flow = _fill_hidden(total, flow, inside > 0.35, corner_points)
        log(f"  bounce {bounce + 1}")
    luminance = total.sum(1, keepdims=True)
    return total, flow / np.maximum(luminance, 1e-6), tracer, look_up


def _fill_hidden(light, flow, hidden, corner_points):
    """Points inside other pieces take the light of the ones around them."""
    light, flow, known = light.copy(), flow.copy(), ~hidden
    pairs = np.concatenate([corner_points[:, [0, 1]], corner_points[:, [1, 2]], corner_points[:, [2, 0]]])
    pairs = np.concatenate([pairs, pairs[:, ::-1]])
    for _ in range(12):
        useful = pairs[known[pairs[:, 0]] & ~known[pairs[:, 1]]]
        if len(useful) == 0:
            break
        count = np.zeros(len(light))
        np.add.at(count, useful[:, 1], 1.0)
        for values in (light, flow):
            sums = np.zeros_like(values)
            np.add.at(sums, useful[:, 1], values[useful[:, 0]])
            values[count > 0] = sums[count > 0] / count[count > 0, None]
        known |= count > 0
    return light, flow


def even_out(values, points, normals, corner_points, reach=0.7, passes=4):
    """Between coils and flanges, each lamp is seen from one point and not from the next one: on a smooth surface whose points are
    closer than reach, each one takes some of the light of those around it. Those at the seam of something turned are the same."""
    pairs = np.concatenate([corner_points[:, [0, 1]], corner_points[:, [1, 2]], corner_points[:, [2, 0]]])
    keys = np.round(points, 2)
    order = np.lexsort(keys.T)
    same = np.flatnonzero((keys[order[1:]] == keys[order[:-1]]).all(1))
    pairs = np.concatenate([pairs, pairs[:, ::-1], np.stack([order[same], order[same + 1]], 1), np.stack([order[same + 1], order[same]], 1)])
    far = np.linalg.norm(points[pairs[:, 0]] - points[pairs[:, 1]], axis=1)
    near = (far < reach) & ((normals[pairs[:, 0]] * normals[pairs[:, 1]]).sum(1) > 0.85)
    pairs, weight = pairs[near], 1.0 / (far[near] + 0.05)
    total = np.bincount(pairs[:, 1], weight, len(points))
    for _ in range(passes):
        around = np.stack([np.bincount(pairs[:, 1], weight * values[pairs[:, 0], k], len(points)) for k in range(values.shape[1])], 1)
        values = np.where(total[:, None] > 0.0, values * 0.4 + around / np.maximum(total, 1e-9)[:, None] * 0.6, values)
    return values


def fill_grid(light, flow, hidden, size):
    """The same for a square grid of points."""
    index = np.arange(size * size).reshape(size, size)
    a, b, c, d = index[:-1, :-1].ravel(), index[1:, :-1].ravel(), index[1:, 1:].ravel(), index[:-1, 1:].ravel()
    return _fill_hidden(light, flow, hidden, np.concatenate([np.stack([a, b, c], 1), np.stack([a, c, d], 1)]))


def encode_light(light, directed):
    """Bytes for the color of the vertices: the light, and how much it comes from one side."""
    color = np.clip(light / RANGE, 0, 1) ** (1 / GAMMA)
    return np.round(np.concatenate([color, np.clip(directed, 0, 1)[:, None]], 1) * 255.0)


def encode_direction(direction):
    """A direction as two numbers between 0 and 1 (octahedral map)."""
    d = direction / (np.abs(direction).sum(1, keepdims=True) + 1e-9)
    folded = (1 - np.abs(d[:, [2, 0]])) * np.where(d[:, [0, 2]] >= 0, 1.0, -1.0)
    return np.where(d[:, 1:2] >= 0, d[:, [0, 2]], folded) * 0.5 + 0.5


#: How many paints there are, and how many steps of how one-sided the light is, for each byte of pack().
PAINTS = 16


def pack(color, direction, paint=0):
    """A light as encode_light() and encode_direction() give it, in two numbers: three bytes in each one. paint: which of the
    colors of its material each vertex has, in the half of a byte that how one-sided the light is can do without."""
    color, way = np.round(color).astype(np.int64), np.round(np.clip(direction, 0, 1) * 255.0).astype(np.int64)
    last = np.round(color[:, 3] / 255.0 * (PAINTS - 1)).astype(np.int64) * PAINTS + paint
    return np.stack([color[:, 0] + (color[:, 1] << 8) + (color[:, 2] << 16), way[:, 0] + (way[:, 1] << 8) + (last << 16)], 1)


def write_hdr(path, pixels):
    """A Radiance .hdr file, without compression."""
    height, width = pixels.shape[:2]
    top = np.maximum(pixels.max(2), 1e-9)
    mantissa, exponent = np.frexp(top)
    scale = mantissa * 256.0 / top
    data = np.concatenate([np.clip(pixels * scale[:, :, None], 0, 255), (exponent + 128)[:, :, None]], 2)
    with open(path, "wb") as file:
        file.write(b"#?RADIANCE\nFORMAT=32-bit_rle_rgbe\n\n-Y %d +X %d\n" % (height, width))
        file.write(data.astype(np.uint8).tobytes())


