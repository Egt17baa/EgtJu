"""Pieces that the levels are made of: taken from the sources, or made with their textures."""
import numpy as np

from . import gltf, mesh
from .gltf import Part, scaling, translation, turn  # noqa: F401

FLOOR = "@floor"
#: Of the plain walls behind the ones that are seen.
BACKING = "@backing"
#: Before the name of something that the game moves or hides: it goes to a node of its own, "paint_white@thing_door".
THING = "@thing_"
#: Before the color that the light of a part is given in the bake, so that things of many colors share a material: "street@tint_1,0.2,0.1",
#: linear. See tinted().
TINT = "@tint_"
#: The lines of light of a level, that src/levels/neon.gdshader draws: a tube set into a dark channel. See ribbon().
NEON = "neon"
#: Where the disc of the black hole is, seen from the station (see src/levels/space_sky.gd), and its light.
DISC = np.array([0.78, 0.24, -0.58]) / np.linalg.norm([0.78, 0.24, -0.58])
DISC_LIGHT = np.array([1.0, 0.74, 0.42])
#: Names of the materials of the MegaKit that are variations of another one, or flat colors.
KIT_MATERIALS = {"MI_Trim_02_Floor": "MI_Trim_02",
                 "MI_Trim_02_Rails": "MI_Trim_02", "MI_Trim_02_Variation": "MI_Trim_02",
                 "MI_Trim_01_Floor": "MI_Trim_01", "MI_Trim_01_Stairs": "MI_Trim_01",
                 "MI_Trim_03_Dark": "MI_Trim_03", "MI_Trim_03_Cables_Blue": "MI_Trim_03_Cables",
                 "M_Black": "kit_black", "M_Light": "kit_light", "M_Glass": "kit_glass",
                 "M_Decal_Screen": "kit_screen", "M_LightFade_Red": "kit_light"}


def tinted(parts, color):
    """The same, of another color. color: what its texture is multiplied by, linear."""
    for part in parts:
        name, mark, thing = part.material.partition(THING)
        part.material = name + TINT + ",".join("%.3f" % value for value in color) + mark + thing
    return parts


def tint_of(material):
    found = material.partition(THING)[0].partition(TINT)[2]
    return np.array([float(value) for value in found.split(",")]) if found else np.ones(3)


def untinted(material):
    name, mark, thing = material.partition(THING)
    return name.partition(TINT)[0] + mark + thing


def size_of(parts):
    points = np.concatenate([part.p for part in parts])
    return points.min(0), points.max(0)


def placed(parts, matrix):
    return [part.transformed(matrix) for part in parts]


def standing(parts):
    """The same, centered over the origin and standing on y = 0."""
    low, high = size_of(parts)
    return placed(parts, translation(-(low[0] + high[0]) / 2, -low[1], -(low[2] + high[2]) / 2))


def loose(source, names):
    """Pieces of a file as if the first one stood at the origin, looking at +Z."""
    _, world = source.nodes[names[0]]
    frame = world.copy()
    frame[:3, :3] /= np.linalg.norm(frame[:3, :3], axis=0)
    back = np.linalg.inv(frame)
    return standing([part.transformed(back) for name in names for part in source.parts(name)])


def lighter(parts, reduction):
    return [mesh.simplify(part, reduction) if len(part.tris) > 150 else part for part in parts]


def kit(root, name):
    """A piece of the MegaKit, without its decals."""
    source = gltf.Source(next(root.glob(f"glTF/*/{name}.gltf")))
    parts = [part for node in source.nodes for part in source.parts(node)]
    for part in parts:
        part.material = KIT_MATERIALS.get(part.material, part.material)
    return [part for part in parts if "Decal" not in part.material]


def unbent(parts, width):
    """A stretch of the ring-shaped hall of the demo made straight, along X and centered.
    Z is how far it was from the center of the ring."""
    angles = np.concatenate([np.arctan2(part.p[:, 0], part.p[:, 2]) for part in parts])
    # Away from the jump between -pi and pi.
    middle = np.arctan2(np.sin(angles).mean(), np.cos(angles).mean())
    angles = np.angle(np.exp(1j * (angles - middle)))
    middle += (angles.min() + angles.max()) / 2
    scale = width / (angles.max() - angles.min())
    result = []
    for part in parts:
        angle = np.angle(np.exp(1j * (np.arctan2(part.p[:, 0], part.p[:, 2]) - middle)))
        turned = middle + angle
        p = np.stack([angle * scale, part.p[:, 1], np.hypot(part.p[:, 0], part.p[:, 2])], 1)
        n = np.stack([part.n[:, 0] * np.cos(turned) - part.n[:, 2] * np.sin(turned), part.n[:, 1],
                      part.n[:, 2] * np.cos(turned) + part.n[:, 0] * np.sin(turned)], 1)
        result.append(Part(part.material, p, n, part.uv, part.tris))
    return result


def sheet(material, corner, along, across, metres, box=None):
    """A rectangle seen from the side where along x across points. The texture repeats every
    metres or, with box, its part (u0, v0, u1, v1) does it only along."""
    corner, along, across = (np.asarray(v, float) for v in (corner, along, across))
    length, width = np.linalg.norm(along), np.linalg.norm(across)
    normal = np.cross(along, across)
    normal /= np.linalg.norm(normal)
    if box is None:
        uv = [(0, 0), (length / metres, 0), (length / metres, width / metres), (0, width / metres)]
        return Part(material, np.array([corner, corner + along, corner + along + across, corner + across]),
                    np.tile(normal, (4, 1)), np.array(uv, float), np.array([[0, 1, 2], [0, 2, 3]]))
    u0, v0, u1, v1 = box
    count = max(int(round(length / metres)), 1)
    p = np.concatenate([[corner + along * i / count, corner + along * (i + 1) / count,
                         corner + along * (i + 1) / count + across, corner + along * i / count + across]
                        for i in range(count)])
    first = np.arange(count)[:, None] * 4
    return Part(material, p, np.tile(normal, (len(p), 1)), np.tile([(u0, v0), (u1, v0), (u1, v1), (u0, v1)], (count, 1)).astype(float),
                np.concatenate([first + [0, 1, 2], first + [0, 2, 3]]))


def ribbon(points, normals, width):
    """A line of light: a strip along some points of a surface, that faces where it does. u goes across, and v along, in metres."""
    along = np.gradient(points, axis=0)
    across = np.cross(normals, along)
    across *= width / 2 / np.linalg.norm(across, axis=1, keepdims=True)
    length = np.concatenate([[0.0], np.cumsum(np.linalg.norm(np.diff(points, axis=0), axis=1))])
    i = np.arange(len(points) - 1)[:, None] * 2
    # BACKING: it is not looked for what is hidden, nor split for the light.
    return Part(NEON + BACKING, np.stack([points - across, points + across], 1).reshape(-1, 3), np.repeat(normals, 2, axis=0),
                np.stack([np.tile([0.0, 1.0], len(points)), np.repeat(length, 2)], 1),
                np.concatenate([i + [0, 3, 1], i + [0, 2, 3]]))


def beam(material, start, end, width, height, metres, box=None, up=(0, 1, 0)):
    """A box from one point to another. height goes along up, as far as it can."""
    start, end = np.asarray(start, float), np.asarray(end, float)
    along = end - start
    side = np.cross(along, up)
    side *= width / np.linalg.norm(side)
    rise = np.cross(side, along)
    rise *= height / np.linalg.norm(rise)
    corner = start - side / 2 - rise / 2
    return [sheet(material, corner + rise, along, -rise, metres, box),
            sheet(material, corner + side, along, rise, metres, box),
            sheet(material, corner, along, side, metres, box),
            sheet(material, corner + side + rise, along, -side, metres, box),
            sheet(material, corner, side, rise, metres, box),
            sheet(material, corner + along + side, -side, rise, metres, box)]


def block(material, low, high, metres):
    """An upright box between two corners."""
    low, high = np.asarray(low, float), np.asarray(high, float)
    middle = (low + high) / 2
    return beam(material, (middle[0], middle[1], low[2]), (middle[0], middle[1], high[2]),
                high[0] - low[0], high[1] - low[1], metres)


def box_around(parts, matrix):
    """The place and the size of a solid box around some pieces that are at the origin."""
    low, high = size_of(parts)
    return matrix @ translation(*(low + high) / 2), high - low


def room_boxes(low, high, thickness=3.0):
    """The four walls and the ceiling around a room without floor, given by two corners."""
    low, high = np.asarray(low, float), np.asarray(high, float)
    middle, size = (low + high) / 2, high - low
    boxes = []
    for axis, side in ((0, -1), (0, 1), (1, 1), (2, -1), (2, 1)):
        at, box = middle.copy(), size + thickness * 2 * (np.arange(3) != 1)
        at[axis] += side * (size[axis] + thickness) / 2
        box[axis] = thickness
        boxes.append((translation(*at), box))
    return boxes


def sphere(center, radius, rings=10):
    lat = np.linspace(0, np.pi, rings + 1)
    lon = np.linspace(0, 2 * np.pi, rings * 2 + 1)
    p = np.stack([np.outer(np.sin(lat), np.cos(lon)), np.outer(np.cos(lat), np.ones_like(lon)),
                  np.outer(np.sin(lat), np.sin(lon))], 2) * radius + center
    a, b, c, d = p[:-1, :-1], p[1:, :-1], p[1:, 1:], p[:-1, 1:]
    quads = np.concatenate([np.stack([a, c, b], 2).reshape(-1, 3, 3), np.stack([a, d, c], 2).reshape(-1, 3, 3)])
    normal = np.cross(quads[:, 1] - quads[:, 0], quads[:, 2] - quads[:, 0])
    flip = (normal * (quads.mean(1) - center)).sum(1) < 0
    quads[flip] = quads[flip][:, ::-1]
    return quads


def panel(center, half_x, half_z):
    """A lamp that looks down."""
    x, y, z = center
    a, b, c, d = ((x - half_x, y, z - half_z), (x + half_x, y, z - half_z), (x + half_x, y, z + half_z),
                  (x - half_x, y, z + half_z))
    return np.array([[a, b, c], [a, c, d]], float)


def window_light(corner, along, across):
    """A lamp on a window, which looks to the side where along x across points."""
    corner, along, across = (np.asarray(v, float) for v in (corner, along, across))
    return np.array([[corner, corner + along, corner + along + across], [corner, corner + along + across, corner + across]])


def wall_light(center, out, width, height):
    """An upright lamp out of sight that lights the wall in front of it, towards out."""
    center, out = np.asarray(center, float), np.asarray(out, float)
    along = np.cross((0, 1, 0), out)
    along *= width / np.linalg.norm(along)
    across = np.array([0.0, height, 0.0])
    return window_light(center - along / 2 - across / 2, along, across)


def backing(material, low, high, sides, metres=5.0):
    """Plain walls behind the ones of a room, seen from inside, so that nothing is seen through
    their joints. sides: of west, east, north, south and down."""
    (x0, y0, z0), (x1, y1, z1) = low, high
    x, y, z = x1 - x0, y1 - y0, z1 - z0
    faces = {"west": ((x0, y0, z1), (0, 0, -z), (0, y, 0)), "east": ((x1, y0, z0), (0, 0, z), (0, y, 0)),
             "north": ((x0, y0, z0), (x, 0, 0), (0, y, 0)), "south": ((x1, y0, z1), (-x, 0, 0), (0, y, 0)),
             "down": ((x0, y0, z1), (x, 0, 0), (0, 0, -z))}
    return [sheet(material + BACKING, *faces[side], metres) for side in sides]


def sky_light(directions, hole=DISC):
    """What the reflections find through the windows: the sky, and the disc in it."""
    facing = directions @ hole
    sky = np.array([0.10, 0.14, 0.26]) + np.clip(facing, 0, 1)[:, None] ** 6 * np.array([0.5, 0.34, 0.2])
    disc = (np.abs(directions[:, 1] - hole[1]) < 0.05) & (facing > 0.88)
    return sky + disc[:, None] * DISC_LIGHT * 14.0


def add_glowing(lamps, parts, surfaces, samples=96):
    """Everything that glows in the level lights it."""
    corners, radiance = [], []
    for part in parts:
        surface = surfaces[part.material.split("@")[0]]
        if surface.emission:
            uv = part.uv[part.tris]
            light = np.mean([surface.sample("emission", uv.mean(1) + (uv[:, i] - uv.mean(1)) * 0.6)
                             for i in range(3)], 0) * surface.energy
        elif any(surface.glow):
            light = np.broadcast_to(np.array(surface.glow) ** 2.2 * surface.energy, (len(part.tris), 3))
        else:
            continue
        lit = light.sum(1) > 0.05
        corners.append(part.p[part.tris[lit]] + part.n[part.tris[lit]] * 0.03)
        radiance.append(light[lit] * surface.power)
    lamps.add(np.concatenate(corners), np.concatenate(radiance), samples)
