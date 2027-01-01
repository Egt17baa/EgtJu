"""Painted metal made by code: the panels of the hulls and the plates of the floor of the hangar.

Each one is a square that repeats, with its color, its relief and how it shines. It is drawn twice as large."""
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter

from .surfaces import Surface, texture_import

SIZE = 1024
#: Side in metres of the square of each one.
HULL_METRES, DECK_METRES = 5.0, 6.0
SHELL_METRES = 4.0
COAT_METRES = 7.0
#: Along each side, for plates with six equal ones.
HEX_METRES = (6.0, 6.0 * np.sqrt(3) / 2)


class Sheet:
    """Layers of a surface, in pixels of the large drawing: height, color, occlusion, roughness and metal."""

    def __init__(self, metres, color, rough):
        self.side = SIZE * 2
        self.scale = self.side / metres
        whole = (self.side, self.side)
        self.height, self.color = np.zeros(whole), np.full(whole, color)
        self.open, self.rough, self.metal = np.ones(whole), np.full(whole, rough), np.zeros(whole)

    def mask(self, draw):
        """What a function draws, from 0 to 1. It gets a pen and what turns metres into pixels."""
        image = Image.new("L", (self.side, self.side))
        draw(ImageDraw.Draw(image), self.scale)
        return np.asarray(image, float) / 255.0

    def save(self, relief):
        """color, orm and normal, as pictures."""
        height = gaussian_filter(self.height, 1.2, mode="wrap")
        slope = [np.roll(height, -1, axis) - np.roll(height, 1, axis) for axis in (1, 0)]
        normal = np.stack([-slope[0] * relief, slope[1] * relief, np.ones_like(height)], 2)
        normal /= np.linalg.norm(normal, axis=2, keepdims=True)
        gray = self.color[..., None] * np.array([0.985, 0.995, 1.0])
        orm = np.stack([self.open, self.rough, self.metal], 2)
        return {kind: Image.fromarray(np.round(np.clip(pixels, 0, 1) * 255).astype(np.uint8)).resize((SIZE, SIZE), Image.LANCZOS)
                for kind, pixels in (("albedo", gray), ("orm", orm), ("normal", normal * 0.5 + 0.5))}


def _split(rng, box, least, most):
    """Cuts a rectangle in two, again and again, until its pieces are small enough."""
    x0, y0, x1, y1 = box
    wide, high = x1 - x0, y1 - y0
    if max(wide, high) <= most and (rng.random() < 0.45 or max(wide, high) < 2 * least):
        return [box]
    cut = rng.choice([0.33, 0.5, 0.5, 0.67])
    if wide * rng.uniform(0.8, 1.25) > high:
        middle = round((x0 + wide * cut) * 8) / 8
        return _split(rng, (x0, y0, middle, y1), least, most) + _split(rng, (middle, y0, x1, y1), least, most) \
            if least <= middle - x0 and least <= x1 - middle else [box]
    middle = round((y0 + high * cut) * 8) / 8
    return _split(rng, (x0, y0, x1, middle), least, most) + _split(rng, (x0, middle, x1, y1), least, most) \
        if least <= middle - y0 and least <= y1 - middle else [box]


def _clouds(rng, side, size):
    """Soft stains that repeat, around 0."""
    noise = gaussian_filter(rng.standard_normal((side // 8, side // 8)), size / 8, mode="wrap")
    noise = np.asarray(Image.fromarray((noise / np.abs(noise).max()).astype(np.float32)).resize((side, side), Image.BICUBIC))
    return noise


def _groove(sheet, boxes, width, lost):
    """The joint around each panel. lost: how much darker it is."""
    def draw(pen, scale):
        for x0, y0, x1, y1 in boxes:
            pen.rectangle([x0 * scale + width * scale / 2, y0 * scale + width * scale / 2,
                           x1 * scale - width * scale / 2, y1 * scale - width * scale / 2], fill=255)
    panel = sheet.mask(draw)
    sheet.height += panel
    soft = gaussian_filter(1.0 - panel, width * sheet.scale * 0.9, mode="wrap")
    sheet.open *= 1.0 - np.clip((1.0 - panel) * 0.7 + soft * 0.25, 0, 0.8)
    sheet.color *= 1.0 - (1.0 - panel) * lost


def hull(seed=21):
    """Clean paint over panels of all sizes, with their bolts, some hatches and some vents."""
    rng = np.random.default_rng(seed)
    sheet = Sheet(HULL_METRES, 0.80, 0.34)
    boxes = _split(rng, (0.0, 0.0, HULL_METRES, HULL_METRES), 0.62, 2.6)
    _groove(sheet, boxes, 0.018, 0.48)
    for box in boxes:
        x0, y0, x1, y1 = box
        wide, high = x1 - x0, y1 - y0
        area = lambda pen, scale: pen.rectangle([v * scale for v in (x0 + 0.011, y0 + 0.011, x1 - 0.011, y1 - 0.011)], fill=255)
        inside = sheet.mask(area)
        sheet.color += inside * rng.choice([0.0, 0.0, 0.02, -0.035, -0.07])
        sheet.rough += inside * rng.uniform(-0.05, 0.07)
        kind = rng.random()
        if kind < 0.42 and min(wide, high) > 0.45:
            at = [(x, y) for x in (x0 + 0.09, x1 - 0.09) for y in (y0 + 0.09, y1 - 0.09)]
            bolts = sheet.mask(lambda pen, scale: [pen.ellipse([(x - 0.022) * scale, (y - 0.022) * scale, (x + 0.022) * scale,
                                                               (y + 0.022) * scale], fill=255) for x, y in at])
            sheet.height -= bolts * 0.7
            sheet.metal = np.maximum(sheet.metal, bolts * 0.9)
            sheet.color = sheet.color * (1 - bolts) + bolts * 0.55
        elif kind < 0.68 and min(wide, high) > 0.6:
            # A hatch: a panel within the panel, with round corners.
            m = 0.14
            outer = sheet.mask(lambda pen, scale: pen.rounded_rectangle(
                [v * scale for v in (x0 + m, y0 + m, x1 - m, y1 - m)], 0.09 * scale, fill=255))
            inner = sheet.mask(lambda pen, scale: pen.rounded_rectangle(
                [v * scale for v in (x0 + m + 0.016, y0 + m + 0.016, x1 - m - 0.016, y1 - m - 0.016)], 0.08 * scale, fill=255))
            line = outer - inner
            sheet.height -= line * 0.9
            sheet.color = sheet.color * (1 - line * 0.42) + inner * 0.018
            sheet.open *= 1 - line * 0.55
        elif kind < 0.8 and min(wide, high) > 0.45:
            count = 5
            rows = [(x0 + wide * 0.25, y0 + high * (0.3 + 0.1 * i), x1 - wide * 0.25, y0 + high * (0.3 + 0.1 * i) + 0.035) for i in range(count)]
            slots = sheet.mask(lambda pen, scale: [pen.rounded_rectangle([v * scale for v in row], 0.015 * scale, fill=255) for row in rows])
            sheet.height -= slots * 1.6
            sheet.color = sheet.color * (1 - slots * 0.85)
            sheet.open *= 1 - slots * 0.7
    stains = _clouds(rng, sheet.side, 90)
    sheet.rough += stains * 0.05
    sheet.color += stains * 0.012
    return sheet.save(2.2)


def deck(seed=5):
    """Plates of dark metal, large and polished by who walks on them, some with small studs."""
    rng = np.random.default_rng(seed)
    sheet = Sheet(DECK_METRES, 0.40, 0.34)
    boxes = [(x, y, x + 3.0, y + 1.5) for row, y in enumerate((0.0, 1.5, 3.0, 4.5)) for x in ((0.0, 3.0) if row % 2 == 0 else (-1.5, 1.5, 4.5))]
    _groove(sheet, boxes, 0.028, 0.65)
    for index, (x0, y0, x1, y1) in enumerate(boxes):
        if x1 > DECK_METRES or x0 < 0:
            # The two halves of the same plate.
            tone, soft = -0.012, 0.03
        else:
            tone, soft = rng.choice([0.0, 0.022, -0.02]), rng.uniform(-0.05, 0.05)
        inside = sheet.mask(lambda pen, scale: pen.rectangle([v * scale for v in (x0 + 0.015, y0 + 0.015, x1 - 0.015, y1 - 0.015)], fill=255))
        sheet.color += inside * tone
        sheet.rough += inside * soft
        studs = [(x0 + dx, y0 + dy) for dx in (0.12, 1.5, 2.88) for dy in (0.12, 1.38)]
        bolts = sheet.mask(lambda pen, scale: [pen.ellipse([(x - 0.03) * scale, (y - 0.03) * scale, (x + 0.03) * scale,
                                                           (y + 0.03) * scale], fill=255) for x, y in studs])
        sheet.height -= bolts * 0.6
        sheet.color = sheet.color * (1 - bolts * 0.5)
        if index % 4 == 1 and 0 <= x0 and x1 <= DECK_METRES:
            grid = [(x0 + 0.3 + 0.12 * i, y0 + 0.27 + 0.12 * j) for i in range(21) for j in range(9)]
            grip = sheet.mask(lambda pen, scale: [pen.ellipse([(x - 0.02) * scale, (y - 0.02) * scale, (x + 0.02) * scale,
                                                              (y + 0.02) * scale], fill=255) for x, y in grid])
            sheet.height += grip * 0.5
            sheet.color += grip * 0.05
    stains = _clouds(rng, sheet.side, 120)
    sheet.rough += stains * 0.09 + _clouds(rng, sheet.side, 30) * 0.03
    sheet.metal[:] = 0.25
    return sheet.save(2.0)


def _rounded(sheet, boxes, width, radius, lost):
    """As _groove(), for panels with round corners. Returns what is inside of them."""
    def draw(pen, scale):
        for x0, y0, x1, y1 in boxes:
            pen.rounded_rectangle([(x0 + width / 2) * scale, (y0 + width / 2) * scale, (x1 - width / 2) * scale, (y1 - width / 2) * scale],
                                  radius * scale, fill=255)
    panel = sheet.mask(draw)
    # A soft edge: it catches the light before the joint.
    sheet.height += panel * 0.6 + gaussian_filter(panel, 0.012 * sheet.scale, mode="wrap") * 1.6
    soft = gaussian_filter(1.0 - panel, 0.03 * sheet.scale, mode="wrap")
    sheet.open *= 1.0 - np.clip((1.0 - panel) * 0.55 + soft * 0.3, 0, 0.8)
    sheet.color *= 1.0 - (1.0 - panel) * lost
    return panel


def shell(seed=8):
    """Smooth paint over large plates with round corners, as of something that is touched every day: few joints, thin ones,
    and small things in them."""
    rng = np.random.default_rng(seed)
    sheet = Sheet(SHELL_METRES, 0.84, 0.36)
    boxes = [(0.0, 0.0, 2.5, 1.5), (2.5, 0.0, 4.0, 1.5), (0.0, 1.5, 1.25, 3.0), (1.25, 1.5, 4.0, 3.0), (0.0, 3.0, 2.75, 4.0), (2.75, 3.0, 4.0, 4.0)]
    _rounded(sheet, boxes, 0.014, 0.05, 0.30)
    for index, (x0, y0, x1, y1) in enumerate(boxes):
        inside = sheet.mask(lambda pen, scale: pen.rounded_rectangle([v * scale for v in (x0 + 0.01, y0 + 0.01, x1 - 0.01, y1 - 0.01)], 0.05 * scale, fill=255))
        sheet.color += inside * (0.0, -0.025, -0.02, 0.012, -0.012, 0.0)[index]
        sheet.rough += inside * rng.uniform(-0.05, 0.05)
        # What holds it: round caps, flush with it.
        at = [(x, y) for x in (x0 + 0.13, x1 - 0.13) for y in (y0 + 0.13, y1 - 0.13)]
        caps = sheet.mask(lambda pen, scale: [pen.ellipse([(x - 0.026) * scale, (y - 0.026) * scale, (x + 0.026) * scale, (y + 0.026) * scale], fill=255) for x, y in at])
        heart = sheet.mask(lambda pen, scale: [pen.ellipse([(x - 0.018) * scale, (y - 0.018) * scale, (x + 0.018) * scale, (y + 0.018) * scale], fill=255) for x, y in at])
        sheet.height -= (caps - heart) * 0.9
        sheet.color = sheet.color * (1 - (caps - heart) * 0.25)
        sheet.rough -= heart * 0.1
    # A hand hold, a grille of round holes and a slot for the air.
    hold = lambda grow: sheet.mask(lambda pen, scale: pen.rounded_rectangle([v * scale for v in (2.95 - grow, 2.05 - grow, 3.65 + grow, 2.23 + grow)], (0.09 + grow) * scale, fill=255))
    sheet.height -= hold(0.0) * 1.6
    sheet.color *= 1 - hold(0.0) * 0.35
    sheet.open *= 1 - hold(0.0) * 0.4
    holes = [(3.02 + 0.06 * i, 0.42 + 0.06 * j) for i in range(9) for j in range(11)]
    grille = sheet.mask(lambda pen, scale: [pen.ellipse([(x - 0.017) * scale, (y - 0.017) * scale, (x + 0.017) * scale, (y + 0.017) * scale], fill=255) for x, y in holes])
    slots = sheet.mask(lambda pen, scale: [pen.rounded_rectangle([v * scale for v in (0.4, 3.42 + 0.09 * i, 1.3, 3.45 + 0.09 * i)], 0.015 * scale, fill=255) for i in range(3)])
    for hole in (grille, slots):
        sheet.height -= hole * 1.2
        sheet.color *= 1 - hole * 0.55
        sheet.open *= 1 - hole * 0.6
    # Thin lines pressed into it.
    line = sheet.mask(lambda pen, scale: [pen.rounded_rectangle([v * scale for v in box], 0.006 * scale, fill=255)
                                          for box in ((0.32, 0.72, 1.5, 0.732), (1.62, 0.72, 1.9, 0.732), (0.6, 1.85, 0.612, 2.65), (3.1, 3.7, 3.7, 3.712))])
    sheet.height -= line * 0.8
    sheet.color *= 1 - line * 0.3
    stains = _clouds(rng, sheet.side, 110)
    sheet.rough += stains * 0.06 + _clouds(rng, sheet.side, 24) * 0.02
    sheet.color += stains * 0.012
    return sheet.save(1.6)


def hexes(seed=14):
    """A polished floor of plates with six sides. The square stands for HEX_METRES, which is not a square."""
    rng = np.random.default_rng(seed)
    sheet = Sheet(1.0, 0.50, 0.26)
    steps, rows = 4, 4
    y, x = (np.mgrid[0:sheet.side, 0:sheet.side] + 0.5) / sheet.side
    x, y = x * HEX_METRES[0], y * HEX_METRES[1]
    wide, high = HEX_METRES[0] / steps, HEX_METRES[1] / rows
    ways = np.radians((0.0, 60.0, 120.0))
    edge, tone, soft = np.full(x.shape, -9.0), np.zeros(x.shape), np.zeros(x.shape)
    for row in range(-1, rows + 1):
        for step in range(-1, steps + 1):
            shade = np.random.default_rng((seed, row % rows, step % steps)).uniform(-1, 1, 2)
            dx, dy = x - (step + 0.5 * (row % 2) + 0.25) * wide, y - (row + 0.5) * high
            inner = wide / 2 - np.max([np.abs(dx * np.cos(a) + dy * np.sin(a)) for a in ways], axis=0)
            mine = inner > edge
            edge = np.where(mine, inner, edge)
            tone, soft = np.where(mine, shade[0], tone), np.where(mine, shade[1], soft)
    joint = 1.0 - np.clip((edge - 0.006) / 0.006, 0, 1)
    sheet.height = np.clip(edge / 0.035, 0, 1) ** 0.5 * 2.2
    sheet.color += tone * 0.022
    sheet.rough += soft * 0.05
    sheet.color *= 1 - joint * 0.5
    sheet.open *= 1 - joint * 0.5 - 0.12 * np.clip(1 - edge / 0.03, 0, 1)
    # A line inside of each one, that is only seen when it shines.
    line = np.clip(1 - np.abs(edge - 0.12) / 0.006, 0, 1)
    sheet.rough += line * 0.22 + joint * 0.3
    stains = _clouds(rng, sheet.side, 120)
    sheet.rough += stains * 0.07 + _clouds(rng, sheet.side, 30) * 0.03
    return sheet.save(1.5)


def coat(seed=31):
    """Thick paint sprayed on sheet metal, without joints: duller and shinier by places, rubbed, and with the skin of an
    orange. That skin is what the wear of room.gdshaderinc looks for, so with a large normal_scale the paint chips."""
    rng = np.random.default_rng(seed)
    sheet = Sheet(COAT_METRES, 0.93, 0.46)
    sheet.rough += _clouds(rng, sheet.side, 90) * 0.12 + _clouds(rng, sheet.side, 26) * 0.08
    sheet.color += _clouds(rng, sheet.side, 140) * 0.035
    # What has rubbed against it left lines that shine, nearly level.
    strokes = []
    for _ in range(420):
        x, y, long, lean = *rng.uniform(0, COAT_METRES, 2), rng.uniform(0.08, 0.7), rng.normal(0, 0.06)
        strokes += [(x + i * COAT_METRES, y, x + long + i * COAT_METRES, y + long * lean) for i in (0, -1)]
    lines = sheet.mask(lambda pen, scale: [pen.line([v * scale for v in stroke], fill=int(rng.integers(90, 255)), width=2) for stroke in strokes])
    sheet.rough -= lines * 0.16
    sheet.color += lines * 0.04
    skin = _clouds(rng, sheet.side, 9)
    sheet.height = skin / skin.std() * 1.1
    return sheet.save(1.0)


SHEETS = {"coat": coat, "hull": hull, "deck": deck, "shell": shell, "hexes": hexes}

#: The materials that are made with each sheet, or with none: what changes in each one, as in surfaces.Surface.
MATERIALS = {
    "hull_white": ("hull", dict(tint=(0.90, 0.92, 0.95), metallic=0.35, roughness=0.75)),
    "hull_dark": ("hull", dict(tint=(0.34, 0.38, 0.46), metallic=0.5, roughness=0.8)),
    "hull_steel": ("hull", dict(tint=(0.78, 0.84, 0.92), metallic=0.9, roughness=0.75)),
    "hull_blue": ("hull", dict(tint=(0.08, 0.36, 0.98), metallic=0.35, roughness=0.65)),
    "hull_amber": ("hull", dict(tint=(1.12, 0.66, 0.10), metallic=0.3, roughness=0.7)),
    "deck_plate": ("deck", dict(tint=(0.78, 0.84, 0.95), metallic=0.6, roughness=0.9)),
    "deck_lane": ("deck", dict(tint=(0.48, 0.55, 0.68), metallic=0.6, roughness=0.75)),
    "deck_grate": ("deck", dict(tint=(0.36, 0.41, 0.50), metallic=0.8, roughness=0.8)),
    "shell_white": ("shell", dict(tint=(0.95, 0.93, 0.90), metallic=0.0, roughness=0.9)),
    "coat": ("coat", dict(roughness=1.0, normal_scale=0.08, used=0.45)),
    "hex_floor": ("hexes", dict(tint=(0.28, 0.43, 0.49), metallic=0.0, roughness=1.0)),
    "deck_channel": (None, dict(color=(0.07, 0.08, 0.10), metallic=0.4, roughness=0.45)),
    "deck_paint": (None, dict(color=(0.66, 0.69, 0.73), roughness=0.5)),
    "neon_line": (None, dict(color=(0.03, 0.20, 0.25), glow=(0.08, 0.76, 1.0), energy=1.9, power=1.1)),
    "paint_white": (None, dict(color=(0.86, 0.89, 0.93), roughness=0.5)),
    "paint_yellow": (None, dict(color=(0.98, 0.70, 0.10), roughness=0.5)),
    "paint_amber": (None, dict(color=(0.98, 0.58, 0.08), metallic=0.2, roughness=0.42)),
    "rubber": (None, dict(color=(0.09, 0.095, 0.11), roughness=0.8)),
    "canopy": (None, dict(color=(0.03, 0.10, 0.17), metallic=0.7, roughness=0.08)),
    "engine_glow": (None, dict(color=(0.1, 0.3, 0.5), glow=(0.10, 0.62, 1.0), energy=1.9, power=2.0)),
    "work_lamp": (None, dict(color=(0.8, 0.7, 0.5), glow=(1.0, 0.70, 0.36), energy=2.4, power=5.0)),
    "slope_lamp": (None, dict(color=(0.8, 0.85, 0.9), glow=(0.86, 0.95, 1.0), energy=1.7, power=1.6)),
    "booth": (None, dict(color=(0.6, 0.45, 0.3), glow=(1.0, 0.72, 0.42), energy=0.8, power=2.0)),
}
#: Of the panels of the walls and the ships.
FAR_BLUR = 2.5
SHEET_OF = {name: sheet for name, (sheet, _) in MATERIALS.items() if sheet}


def surfaces(folder):
    """The materials, with their sheets in that folder, where they are written if they are not there."""
    result = {}
    for name, (sheet, values) in MATERIALS.items():
        surface = Surface(name)
        surface.faded, surface.used = 0.0, 0.35
        surface.far_blur = FAR_BLUR if sheet == "hull" else 0.0
        for field, value in values.items():
            setattr(surface, field, value)
        if sheet:
            for kind in ("albedo", "orm", "normal"):
                setattr(surface, kind, folder / f"{sheet}_{kind}.png")
            if not surface.normal.exists():
                folder.mkdir(parents=True, exist_ok=True)
                for kind, picture in SHEETS[sheet]().items():
                    picture.save(folder / f"{sheet}_{kind}.png", optimize=True)
                    texture_import(folder / f"{sheet}_{kind}.png", compressed=True, normal=kind == "normal")
        result[name] = surface
    return result
