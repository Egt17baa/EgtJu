"""The materials of the plaza, all drawn by code: stucco, paving stones, planks, turf and leaves.

Each sheet is a square that repeats. As in paint.py, it is drawn twice as large; what is plain is kept small."""
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import distance_transform_edt, gaussian_filter

from .paint import _split
from .surfaces import Surface, texture_import

#: Side in metres of the square of each one.
STUCCO_METRES, PAVING_METRES, TIMBER_METRES, TURF_METRES = 3.0, 6.0, 2.4, 3.0


def _picture(values, size):
    image = Image.fromarray(np.round(np.clip(values, 0, 1) * 255).astype(np.uint8))
    return image.resize((size, size), Image.LANCZOS)


def _relief(height, strength):
    """Green looks up, as in the other textures."""
    slope_x = np.roll(height, -1, 1) - np.roll(height, 1, 1)
    slope_y = np.roll(height, -1, 0) - np.roll(height, 1, 0)
    normal = np.stack([-slope_x * strength, slope_y * strength, np.ones_like(height)], 2)
    return normal / np.linalg.norm(normal, axis=2, keepdims=True) * 0.5 + 0.5


def _noise(rng, side, size, stretch=(1.0, 1.0)):
    """Soft stains that repeat, from -1 to 1."""
    values = gaussian_filter(rng.standard_normal((side, side)), (size * stretch[0], size * stretch[1]), mode="wrap")
    return values / (np.abs(values).max() + 1e-9)


def _mask(side, draw):
    image = Image.new("L", (side, side))
    draw(ImageDraw.Draw(image))
    return np.asarray(image, float) / 255.0


def stucco():
    """Plaster laid by hand: strokes of the trowel, and paint over it."""
    rng, side = np.random.default_rng(3), 1024
    strokes = sum(_noise(rng, side, 5.0, way) * 0.5 for way in ((0.6, 7.0), (5.0, 0.8), (2.0, 2.0)))
    height = gaussian_filter(strokes * 1.6 + _noise(rng, side, 1.1) * 0.35, 0.8, mode="wrap")
    color = 0.86 + _noise(rng, side, 60) * 0.045 + strokes * 0.03
    return {"albedo": _picture(color[..., None] * np.array([1.0, 0.99, 0.975]), 512), "normal": _picture(_relief(height, 1.5), 512)}


def paving():
    """Slabs of stone of all sizes, cool and pale, each one of its tone, with their edges worn round."""
    rng, side = np.random.default_rng(12), 2048
    scale = side / PAVING_METRES
    boxes = _split(rng, (0.0, 0.0, PAVING_METRES, PAVING_METRES), 0.5, 1.25)
    height, tone, warm = np.zeros((side, side)), np.zeros((side, side)), np.zeros((side, side))
    for x0, y0, x1, y1 in boxes:
        gap = 0.017
        area = tuple(slice(int(round(a * scale)), int(round(b * scale))) for a, b in ((y0, y1), (x0, x1)))
        slab = _mask(side, lambda pen: pen.rounded_rectangle([v * scale for v in (x0 + gap, y0 + gap, x1 - gap, y1 - gap)],
                                                             0.05 * scale, fill=255))[area]
        tilt = rng.normal(0, 0.02, 2)
        v, u = np.mgrid[0:slab.shape[0], 0:slab.shape[1]] / scale
        height[area] = slab * (1 + u * tilt[0] + v * tilt[1])
        tone[area] = rng.choice([-0.07, -0.03, 0.0, 0.0, 0.03, 0.06]) + rng.normal(0, 0.012)
        warm[area] = rng.choice([0.0, 0.0, 0.35, 0.7, -0.4])
    slabs = np.clip(height, 0, 1)
    soft = gaussian_filter(slabs, 5.0, mode="wrap")
    veins = _noise(rng, side, 26, (1.0, 2.4)) * 0.035 + _noise(rng, side, 7) * 0.022 + _noise(rng, side, 1.4) * 0.03
    pits = np.clip(_noise(rng, side, 2.2) - 0.42, 0, 1) * 2.0
    gray = 0.60 + tone + veins - pits * 0.10
    stone = np.stack([gray * (1 + 0.045 * warm), gray * (1 + 0.008 * warm), gray * (1.03 - 0.055 * warm)], 2)
    stone *= 1 - np.clip(1.0 - soft, 0, 1)[..., None] * 0.32
    joint = np.array([0.30, 0.325, 0.29]) * (1 + _noise(rng, side, 6)[..., None] * 0.35)
    color = joint + (stone - joint) * slabs[..., None]
    relief = gaussian_filter(height, 2.4, mode="wrap") * 5.0 + veins * 6.0 - pits * 0.6
    rough = np.clip(0.62 + _noise(rng, side, 40) * 0.13 - tone + pits * 0.2, 0.3, 1) * slabs + 0.95 * (1 - slabs)
    orm = np.stack([1 - (1 - soft) * 0.55, rough, np.zeros_like(rough)], 2)
    return {"albedo": _picture(color, 1024), "normal": _picture(_relief(relief, 1.1), 1024), "orm": _picture(orm, 512)}


def timber():
    """Upright planks, oiled, with their grain."""
    rng, side, count = np.random.default_rng(8), 1024, 14
    color, height = np.zeros((side, side, 3)), np.ones((side, side))
    x, y = np.arange(side), np.linspace(0, 1, side, endpoint=False)[:, None]
    for i in range(count):
        a, b = round(i * side / count), round((i + 1) * side / count)
        own, u = rng.uniform(0, 1, 4), (x[a:b] - a) / (b - a)
        bend = 0.12 * np.sin(2 * np.pi * (y + own[0])) + 0.05 * np.sin(4 * np.pi * (y + own[1]))
        rings = np.sin((u[None] + bend + own[2]) * 34.0) * 0.5 + np.sin((u[None] * 2.3 + bend) * 61.0) * 0.25
        shade = (0.86 + own[3] * 0.24) * (0.9 + rings * 0.085)
        color[:, a:b] = shade[..., None] * np.array([0.66, 0.43, 0.25])
        height[:, a:b] = 1.0 + rings * 0.06
        for edge in (slice(a, a + 3), slice(b - 3, b)):
            height[:, edge] = 0.2
            color[:, edge] *= 0.32
    color *= (1 + _noise(rng, side, 1.0, (14.0, 0.7)) * 0.16)[..., None]
    return {"albedo": _picture(color, 512), "normal": _picture(_relief(gaussian_filter(height, 1.0, mode="wrap"), 1.6), 512)}


def turf():
    """Short grass seen from above: thousands of blades."""
    rng, side, count = np.random.default_rng(6), 1024, 26000
    image = Image.new("RGB", (side, side), (38, 74, 26))
    pen = ImageDraw.Draw(image)
    at, turn, long = rng.uniform(0, side, (count, 2)), rng.uniform(0, 2 * np.pi, count), rng.uniform(9, 26, count)
    patches = _noise(rng, side, 70)
    for i in range(count):
        (x, y), light = at[i], i / count
        lush = patches[int(y), int(x)]
        color = np.array([0.30 + 0.12 * light - 0.05 * lush, 0.56 + 0.05 * lush, 0.14 + 0.05 * light]) * (0.5 + 0.62 * light + rng.normal(0, 0.07))
        dx, dy = np.cos(turn[i]) * long[i], np.sin(turn[i]) * long[i]
        ink = tuple(int(v) for v in np.clip(color, 0, 1) * 255)
        for ox in (-side, 0, side):
            for oy in (-side, 0, side):
                if -30 < x + ox < side + 30 and -30 < y + oy < side + 30:
                    pen.line([x + ox, y + oy, x + ox + dx, y + oy + dy], fill=ink, width=3 if i % 3 else 2)
    color = np.asarray(image, float) / 255.0
    return {"albedo": _picture(color, 512)}


# --- Leaves and flowers ----------------------------------------------------------------------------------------------

#: What each square of the sheet of leaves has, by rows, from the top: four by four.
SPRIGS = ("lemon", "broad", "olive", "ivy", "blossom", "cypress", "fern", "herb",
          "daisy", "lavender", "poppy", "marigold", "grass", "petals", "bell", "round")
LEAF_SIDE = 1024


def _ink(color):
    return tuple(int(v) for v in np.clip(color, 0, 1) * 255) + (255,)


def _leaf(pen, base, angle, long, wide, color, vein=None, tip=0.6):
    """A pointed leaf, folded along its middle: one half in the light. tip: where it is the widest."""
    way, side = np.array([np.cos(angle), -np.sin(angle)]), np.array([np.sin(angle), np.cos(angle)])
    t = np.linspace(0, 1, 12)
    half = wide / 2 * np.sin(np.pi * t ** (np.log(0.5) / np.log(tip)))
    middle = np.asarray(base) + t[:, None] * long * way
    for sign, light in ((1, 1.12), (-1, 0.86)):
        points = np.concatenate([middle, (middle + sign * half[:, None] * side)[::-1]])
        pen.polygon([tuple(p) for p in points], fill=_ink(np.asarray(color) * light))
    if vein is not None:
        pen.line([tuple(middle[0]), tuple(middle[-2])], fill=_ink(vein), width=max(int(wide / 14), 2))


def _petals(pen, at, count, long, wide, color, heart, heart_size, turn=0.0):
    for i in range(count):
        _leaf(pen, at, turn + i * 2 * np.pi / count, long, wide, np.asarray(color) * (0.94 + 0.12 * (i % 2)))
    r = heart_size
    pen.ellipse([at[0] - r, at[1] - r, at[0] + r, at[1] + r], fill=_ink(heart))


#: Leaves along twigs that open from the foot: how many, their length and width, their color and that of their veins.
SPRAYS = {"lemon": (7, 104, 42, (0.20, 0.44, 0.11), (0.40, 0.60, 0.26)), "broad": (7, 108, 58, (0.29, 0.53, 0.16), (0.42, 0.64, 0.26)),
          "olive": (8, 104, 24, (0.44, 0.56, 0.36), (0.7, 0.78, 0.6)), "blossom": (3, 110, 50, (0.27, 0.48, 0.17), (0.55, 0.72, 0.35))}
#: Flowers: petals, their color, the heart; how many petals, their length and width, and the size of the heart.
FLOWERS = {"daisy": ((0.97, 0.97, 0.99), (1.0, 0.76, 0.10), 13, 48, 17, 15), "poppy": ((0.55, 0.42, 0.98), (0.98, 0.94, 0.72), 5, 56, 56, 11),
           "marigold": ((1.0, 0.82, 0.13), (0.86, 0.52, 0.05), 11, 48, 25, 15), "bell": ((0.98, 0.52, 0.76), (1.0, 0.93, 0.75), 6, 50, 38, 11)}


def _sprig(kind, rng, side):
    """A square of the sheet, drawn larger. Its foot is at the bottom."""
    image = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    pen = ImageDraw.Draw(image)
    s, up = side / 512.0, np.pi / 2
    foot = np.array([side / 2, side * 0.98])

    def leaf(at, angle, long, wide, color, tone=(0.8, 1.2), **more):
        _leaf(pen, at, angle, long * s, wide * s, np.asarray(color) * rng.uniform(*tone), **more)

    if kind in SPRAYS:
        count, long, wide, color, vein = SPRAYS[kind]
        for angle in np.linspace(-1.25, 1.25, 5) * 0.8:
            way = np.array([np.sin(angle), -np.cos(angle)])
            far = side * (0.7 if kind == "blossom" else 0.8) * (1.0 - 0.2 * abs(angle))
            pen.line([tuple(foot), tuple(foot + way * far)], fill=_ink((0.32, 0.36, 0.16)), width=int(5 * s))
            for i in range(count):
                t = (i + 1.5) / (count + 1.0)
                for sign in (-1, 1):
                    turn = up - angle + sign * rng.uniform(0.55, 0.95) * (1.1 - 0.5 * t)
                    leaf(foot + way * far * t, turn, long * rng.uniform(0.85, 1.15), wide, np.array(color) * (0.62 + 0.55 * t), vein=np.array(vein) * (0.62 + 0.5 * t), tip=0.5)
    if kind == "blossom":
        for _ in range(46):
            a, r = rng.uniform(0, 2 * np.pi), np.sqrt(rng.uniform(0, 1)) * 0.40 * side
            at = np.array([side / 2 + np.cos(a) * r, side * 0.45 + np.sin(a) * r])
            _petals(pen, at, 3, 50 * s, 48 * s, np.array([0.93, 0.22, 0.55]) * rng.uniform(0.82, 1.08), (0.98, 0.92, 0.72), 6 * s, rng.uniform(0, 6))
    elif kind == "ivy":
        for _ in range(58):
            at, turn = np.array([rng.uniform(0.12, 0.88), rng.uniform(0.13, 0.9)]) * side, rng.uniform(-0.6, 0.6) - up
            tone = rng.uniform(0.75, 1.2)
            for k, long in ((-1.15, 58), (1.15, 58), (0.0, 84)):
                leaf(at, turn + k, long, 52, np.array([0.19, 0.42, 0.17]) * tone, (0.97, 1.03), vein=np.array([0.55, 0.7, 0.42]) * tone, tip=0.45)
    elif kind == "cypress":
        for i in range(120):
            t = i / 120
            at = foot + np.array([rng.normal(0, 0.15) * (1 - t * 0.6), -t * 0.92]) * side
            leaf(at, up + rng.normal(0, 0.45), rng.uniform(60, 100), 22, (0.15, 0.36, 0.17), (0.7, 1.35), tip=0.4)
    elif kind == "fern":
        for angle in np.linspace(-1.1, 1.1, 5):
            for i in range(16):
                t = i / 16
                bend = angle * (0.55 + 0.6 * t)
                at = foot + np.array([np.sin(bend), -np.cos(bend)]) * side * 0.86 * t * (1 - 0.18 * abs(angle))
                for sign in (-1, 1):
                    leaf(at, up - bend + sign * 1.1, 78 * (1.05 - t), 21, (0.33, 0.62, 0.17), tip=0.35)
    elif kind == "herb":
        for _ in range(70):
            a, r = rng.uniform(-1.15, 1.15), rng.uniform(0.2, 0.86)
            leaf(foot + np.array([np.sin(a), -np.cos(a)]) * side * r, up - a + rng.normal(0, 0.6), 66, 42,
                 np.array([0.36, 0.62, 0.22]) * (0.6 + 0.6 * r), vein=np.array([0.6, 0.8, 0.4]) * r, tip=0.5)
    elif kind in FLOWERS:
        for _ in range(54):
            x = rng.uniform(-0.42, 0.42)
            leaf(foot + [x * side, 0], up + rng.normal(-x * 0.7, 0.22), rng.uniform(150, 290), 19, (0.27, 0.52, 0.17), (0.7, 1.25), tip=0.45)
        for x, y in ((-0.33, 0.44), (-0.11, 0.22), (0.13, 0.36), (0.34, 0.27), (-0.24, 0.13), (0.24, 0.10), (0.01, 0.55), (-0.38, 0.27), (0.39, 0.50)):
            at = np.array([side * (0.5 + x), side * (y + 0.07)])
            pen.line([tuple(at), tuple(foot + [x * side * 0.75, 0])], fill=_ink((0.3, 0.5, 0.18)), width=int(6 * s))
            color, heart, count, long, wide, size = FLOWERS[kind]
            _petals(pen, at, count, long * s * rng.uniform(0.95, 1.25), wide * s, color, heart, size * s, rng.uniform(0, 6))
    elif kind == "lavender":
        for _ in range(30):
            leaf(foot + [rng.uniform(-0.34, 0.34) * side, 0], up + rng.normal(0, 0.35), rng.uniform(90, 190), 13, (0.46, 0.60, 0.40))
        for _ in range(15):
            x, high = rng.uniform(-0.4, 0.4), rng.uniform(0.62, 0.95)
            low, top = foot + [x * side * 0.6, 0], np.array([side * (0.5 + x), side * (1 - high)])
            pen.line([tuple(low), tuple(top)], fill=_ink((0.42, 0.56, 0.32)), width=int(5 * s))
            for i in range(15):
                for sign in (-1, 1):
                    leaf(top + (low - top) * i / 15 * 0.42, up + sign * 0.8, 34, 20, (0.55, 0.38, 0.92), (0.75, 1.25), tip=0.5)
    elif kind == "petals":
        # Fallen ones, over the whole square, and a few leaves.
        for i in range(46):
            at = rng.uniform(0.06, 0.94, 2) * side
            petal = i % 6
            leaf(at, rng.uniform(0, 6.28), 25 if petal else 34, 20 if petal else 14, (0.95, 0.34, 0.60) if petal else (0.42, 0.52, 0.18), (0.8, 1.1), tip=0.55)
    elif kind == "grass":
        color = np.array([0.36, 0.60, 0.17])
        for _ in range(64):
            x, t = rng.uniform(-0.44, 0.44), np.linspace(0, 1, 9)
            bend, long, wide = rng.normal(x * 0.5, 0.18), rng.uniform(0.45, 0.95) * side, 15 * s
            line = foot + np.stack([x * side + np.sin(bend * t * 1.4) * long * t, -np.cos(bend * t) * long * t], 1)
            half = np.c_[wide / 2 * (1 - t ** 2), 0 * t]
            pen.polygon([tuple(p) for p in np.concatenate([line - half, (line + half)[::-1]])], fill=_ink(color * rng.uniform(0.62, 1.25)))
    elif kind == "round":
        # Of a clipped bush: small round leaves everywhere.
        for i in range(300):
            a, r = rng.uniform(0, 2 * np.pi), np.sqrt(rng.uniform(0, 1)) * 0.46
            at = np.array([0.5 + np.cos(a) * r, 0.5 + np.sin(a) * r]) * side
            leaf(at, rng.uniform(0, 6.28), 52, 34, np.array([0.24, 0.48, 0.15]) * (0.62 + 0.62 * i / 300), (0.85, 1.15), tip=0.5)
    return image


def leaves():
    """All of them in a sheet, with what is around of the color of its nearest leaf, or its edges would be black."""
    square = LEAF_SIDE // 4
    sheet = Image.new("RGBA", (LEAF_SIDE, LEAF_SIDE))
    for i, kind in enumerate(SPRIGS):
        big = _sprig(kind, np.random.default_rng(40 + i), square * 4)
        pixels = np.asarray(big, float)
        nearest = distance_transform_edt(pixels[..., 3] < 128, return_distances=False, return_indices=True)
        color = Image.fromarray(pixels[..., :3][tuple(nearest)].astype(np.uint8)).resize((square - 4,) * 2, Image.LANCZOS)
        alpha = big.getchannel("A").resize((square - 4,) * 2, Image.LANCZOS)
        # Its borders are empty, or a square would show the one beside it.
        whole = Image.new("RGBA", (square, square), tuple(int(v) for v in np.asarray(color).reshape(-1, 3).mean(0)) + (0,))
        whole.paste(Image.merge("RGBA", (*color.split(), alpha)), (2, 2))
        sheet.paste(whole, (i % 4 * square, i // 4 * square))
    return {"albedo": sheet}


SHEETS = {"stucco": stucco, "paving": paving, "timber": timber, "turf": turf, "leaves": leaves}
KINDS = {"stucco": ("albedo", "normal"), "paving": ("albedo", "normal", "orm"), "timber": ("albedo", "normal"), "turf": ("albedo",),
         "leaves": ("albedo",)}
#: The material of the leaves, that src/levels/leaves.gdshader draws.
LEAVES = "leaves"


def _wall(*tint):
    return "stucco", dict(tint=tint, roughness=0.86, used=0.3)


def _flat(*color, rough=0.9, metal=0.0):
    return None, dict(color=color, roughness=rough, metallic=metal)


def _lamp(color, glow, energy, power):
    return None, dict(color=color, glow=glow, energy=energy, power=power, roughness=0.4)


MATERIALS = {
    # The houses, each one of a color.
    "stucco_white": _wall(1.0, 0.98, 0.94), "stucco_butter": _wall(1.05, 0.86, 0.50), "stucco_coral": _wall(1.04, 0.58, 0.48),
    "stucco_sky": _wall(0.50, 0.76, 0.98), "stucco_sage": _wall(0.62, 0.84, 0.64), "stucco_lilac": _wall(0.76, 0.66, 0.98),
    "planks": ("timber", dict(tint=(1.05, 1.0, 0.95), roughness=0.62, used=0.3)),
    "slabs": ("paving", dict(tint=(0.55, 0.60, 0.70), roughness=0.9, used=0.35)),
    "slabs_pale": ("paving", dict(tint=(0.80, 0.81, 0.84), roughness=0.8, used=0.3)),
    "turf": ("turf", dict(roughness=1.0, used=0.0)),
    LEAVES: ("leaves", dict(roughness=0.7, used=0.0)),
    # Without a texture.
    "soil": _flat(0.24, 0.17, 0.13), "bark": _flat(0.42, 0.34, 0.27), "stone_edge": _flat(0.80, 0.79, 0.76, rough=0.75),
    "metal_dark": _flat(0.20, 0.23, 0.29, rough=0.42, metal=0.5), "metal_white": _flat(0.86, 0.89, 0.93, rough=0.4, metal=0.1),
    "metal_brass": _flat(0.86, 0.66, 0.32, rough=0.32, metal=0.8), "clay": _flat(0.76, 0.42, 0.29, rough=0.8),
    "glaze": _flat(0.10, 0.52, 0.55, rough=0.25), "china": _flat(0.94, 0.95, 0.97, rough=0.2),
    "door_blue": _flat(0.12, 0.34, 0.68, rough=0.38), "door_green": _flat(0.12, 0.46, 0.36, rough=0.38),
    "door_plum": _flat(0.46, 0.20, 0.48, rough=0.38), "door_yellow": _flat(0.95, 0.70, 0.16, rough=0.38),
    "cloth_white": _flat(0.93, 0.92, 0.89), "cloth_blue": _flat(0.24, 0.45, 0.80), "cloth_green": _flat(0.26, 0.60, 0.46),
    "cloth_rose": _flat(0.92, 0.48, 0.58), "cloth_yellow": _flat(0.97, 0.78, 0.30), "cloth_teal": _flat(0.10, 0.56, 0.62),
    "chalkboard": _flat(0.09, 0.17, 0.16), "chalk": _flat(0.95, 0.95, 0.92), "lemon_skin": _flat(1.0, 0.86, 0.10, rough=0.4),
    "pane": _flat(0.10, 0.16, 0.24, rough=0.12, metal=0.4),
    "water": _flat(0.03, 0.24, 0.28, rough=0.06, metal=0.25),
    # What shines: the windows and the lamps, which sleep in the morning.
    "window_warm": _lamp((0.36, 0.46, 0.58), (1.0, 0.70, 0.34), 1.5, 1.6), "window_soft": _lamp((0.72, 0.70, 0.66), (0.98, 0.56, 0.28), 0.95, 1.6),
    "window_dim": _lamp((0.42, 0.44, 0.52), (0.96, 0.60, 0.44), 0.30, 0.6), "curtain": _flat(0.80, 0.74, 0.68),
    "home_warm": _lamp((0.36, 0.46, 0.58), (1.0, 0.72, 0.30), 5.5, 0.0), "home_soft": _lamp((0.72, 0.70, 0.66), (1.0, 0.58, 0.24), 2.6, 0.0),
    "bulb": _lamp((0.95, 0.85, 0.65), (1.0, 0.80, 0.50), 2.2, 5.0), "eave_line": _lamp((0.6, 0.6, 0.55), (1.0, 0.83, 0.58), 2.0, 1.4),
    "teal_line": _lamp((0.03, 0.20, 0.25), (0.10, 0.80, 0.95), 1.8, 1.1),
}


def clouds():
    """Soft heaps of all sizes, for the screens of the sky."""
    rng, side = np.random.default_rng(17), 512
    heap = sum(_noise(rng, side, size) * share for size, share in ((60, 1.0), (28, 0.6), (13, 0.36), (6, 0.2), (3, 0.10)))
    heap -= heap.min()
    return Image.fromarray(np.round(heap / heap.max() * 255).astype(np.uint8))


def _save(picture, path):
    """A fifth of what a PNG takes, and nobody can tell: the grain of the stone is noise."""
    picture.save(path, quality=92, method=6)


def surfaces(folder):
    """The materials, with their sheets in that folder, where they are drawn if they are not there."""
    result = {}
    for name, (sheet, values) in MATERIALS.items():
        surface = Surface(name)
        surface.faded = 0.0
        for field, value in values.items():
            setattr(surface, field, value)
        if sheet:
            files = {kind: folder / f"{sheet}_{kind}.webp" for kind in KINDS[sheet]}
            if not all(file.exists() for file in files.values()):
                folder.mkdir(parents=True, exist_ok=True)
                for kind, picture in SHEETS[sheet]().items():
                    _save(picture, files[kind])
                    texture_import(files[kind], compressed=True, normal=kind == "normal")
            for kind, file in files.items():
                setattr(surface, kind, file)
        result[name] = surface
    if not (folder / "clouds.webp").exists():
        _save(clouds(), folder / "clouds.webp")
        texture_import(folder / "clouds.webp", compressed=True)
    return result
