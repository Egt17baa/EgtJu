#!/usr/bin/env python3
"""Draws the icon of the game: the glove that holds the vortex. One drawing, on a square of 512, for every place:
icon.svg (Windows and the engine) and the three layers of the adaptive icon of Android in packaging/android.

    python3 tools/build_icon.py

No launcher cuts the circle of 264 in the middle of the 432 of a layer: the vortex and the fingers are inside of it.
The wrist goes on to the edge, whatever the mask is."""
import math
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
HOLE = (256, 206)
RADIUS = 92
LEAN = -14
#: Where the vortex and the fingers have their middle, and the size of the drawing in a layer.
MIDDLE = 268
LAYER_SCALE = 0.575

#: The plates of the left finger, from the palm to the tip: from, to, and the width at each end. The right one is its mirror.
FINGER = [((196, 446), (112, 398), 74, 62), ((100, 380), (66, 288), 60, 50), ((66, 266), (98, 186), 46, 16)]
#: The one in front of the palm.
SHORT = [((222, 444), (196, 376), 56, 46), ((194, 360), (212, 326), 38, 16)]
OUTLINE = "#0a0a26"
#: Of each plate: the side that looks at the vortex takes its light.
STEEL = ("#ffffff", "#b4c4e6")

DEFS = """  <defs>
    <radialGradient id="room" gradientUnits="userSpaceOnUse" cx="256" cy="206" r="380">
      <stop offset="0" stop-color="#8a3dff"/><stop offset="0.42" stop-color="#4420b4"/><stop offset="1" stop-color="#120a4a"/>
    </radialGradient>
    <radialGradient id="glow" gradientUnits="userSpaceOnUse" cx="256" cy="206" r="200">
      <stop offset="0.42" stop-color="#ff7ae6" stop-opacity="0.95"/><stop offset="0.62" stop-color="#d24bff" stop-opacity="0.5"/>
      <stop offset="1" stop-color="#7a4bff" stop-opacity="0"/>
    </radialGradient>
    <linearGradient id="ring" gradientUnits="userSpaceOnUse" x1="150" y1="130" x2="360" y2="290">
      <stop offset="0" stop-color="#ffffff"/><stop offset="0.4" stop-color="#ff9cf0"/><stop offset="1" stop-color="#a04bff"/>
    </linearGradient>
    <linearGradient id="disk" gradientUnits="userSpaceOnUse" x1="50" y1="0" x2="462" y2="0">
      <stop offset="0" stop-color="#ff5fdc" stop-opacity="0"/><stop offset="0.16" stop-color="#ff6fe0"/>
      <stop offset="0.5" stop-color="#ff9cf0"/><stop offset="0.82" stop-color="#b05bff"/><stop offset="1" stop-color="#5f6bff" stop-opacity="0"/>
    </linearGradient>
    <linearGradient id="core" gradientUnits="userSpaceOnUse" x1="106" y1="0" x2="406" y2="0">
      <stop offset="0" stop-color="#ffffff" stop-opacity="0"/><stop offset="0.35" stop-color="#ffffff"/><stop offset="1" stop-color="#ffe0fa" stop-opacity="0"/>
    </linearGradient>
  </defs>
"""


def points(corners):
    return " ".join(f"{x:.1f},{y:.1f}" for x, y in corners)


def plate(start, end, wide, narrow, is_mirrored):
    """A tapered plate of steel with its corners cut and an edge along its middle."""
    length = math.dist(start, end)
    along = ((end[0] - start[0]) / length, (end[1] - start[1]) / length)
    cut = min(wide, narrow) * 0.3

    def at(far, side):
        x, y = start[0] + along[0] * far - along[1] * side, start[1] + along[1] * far + along[0] * side
        return (512 - x if is_mirrored else x), y
    outer = [at(0, -wide / 2 + cut), at(cut, -wide / 2), at(length - cut, -narrow / 2), at(length, -narrow / 2 + cut)]
    inner = [at(length, narrow / 2 - cut), at(length - cut, narrow / 2), at(cut, wide / 2), at(0, wide / 2 - cut)]
    middle = [at(length, 0), at(0, 0)]
    return outer + inner, inner + middle[::-1]


def finger(parts, color=None):
    """color: all of it in one, without its light nor its edges."""
    drawn = []
    for is_mirrored in (False, True):
        plates = [plate(*part, is_mirrored) for part in parts]
        if color:
            drawn += [f'<polygon points="{points(whole)}" fill="{color}"/>' for whole, _ in plates]
            continue
        # What joins them is dark, and thinner.
        joints = " ".join(f"{'M' if i == 0 else 'L'}{512 - x if is_mirrored else x} {y}" for i, (x, y) in
                          enumerate(p for part in parts for p in part[:2]))
        drawn.append(f'<path d="{joints}" fill="none" stroke="#2a3160" stroke-width="30" stroke-linejoin="round"/>')
        for whole, bright in plates:
            drawn += [f'<polygon points="{points(whole)}" fill="{STEEL[1]}" stroke="{OUTLINE}" stroke-width="11" stroke-linejoin="round"/>',
                      f'<polygon points="{points(whole)}" fill="{STEEL[1]}"/>', f'<polygon points="{points(bright)}" fill="{STEEL[0]}"/>']
    return drawn


def near_disk(outer, thick, color):
    """The half of the disc that crosses in front of the hole."""
    x, y = HOLE
    return (f'<path transform="rotate({LEAN} {x} {y})" fill="{color}" d="M{x - outer} {y} A{outer} {outer * 0.2:.1f} 0 0 0 {x + outer} {y} '
            f'A{outer} {outer * 0.2 - thick:.1f} 0 0 1 {x - outer} {y} Z"/>')


def vortex():
    x, y = HOLE
    drawn = [f'<circle cx="{x}" cy="{y}" r="200" fill="url(#glow)"/>']
    # Matter on its way in: arcs that thin out as they go away.
    for far, start, turn, width, color in ((34, 150, 150, 7, "#ff9cf0"), (50, 185, 105, 5, "#c98bff"), (36, -25, 85, 6, "#5fdcff"), (54, -40, 60, 4, "#8fa0ff")):
        r = RADIUS + far
        a, b = math.radians(start), math.radians(start + turn)
        drawn.append(f'<path d="M{x + r * math.cos(a):.1f} {y + r * math.sin(a):.1f} A{r} {r} 0 {int(turn > 180)} 1 {x + r * math.cos(b):.1f} {y + r * math.sin(b):.1f}" '
                     f'fill="none" stroke="{color}" stroke-width="{width}" stroke-linecap="round" stroke-opacity="0.85"/>')
    return drawn + [f'<circle cx="{x}" cy="{y}" r="{RADIUS + 10}" fill="#04020f" stroke="url(#ring)" stroke-width="22"/>',
                    f'<circle cx="{x}" cy="{y}" r="{RADIUS + 3}" fill="none" stroke="#ffffff" stroke-width="8"/>',
                    near_disk(206, 26, "url(#disk)"), near_disk(150, 13, "url(#core)")]


def lit(path, width):
    """A light set into the steel."""
    return [f'<path d="{path}" fill="none" stroke="#0d2a66" stroke-width="{width + 9}" stroke-linecap="round" stroke-linejoin="round"/>',
            f'<path d="{path}" fill="none" stroke="#27dcff" stroke-width="{width}" stroke-linecap="round" stroke-linejoin="round"/>']


def hand(bottom):
    drawn = finger(FINGER)
    drawn += [f'<polygon points="150,{bottom} 168,470 206,430 306,430 344,470 362,{bottom}" fill="{STEEL[1]}" stroke="{OUTLINE}" stroke-width="11" stroke-linejoin="round"/>',
              f'<polygon points="206,430 306,430 344,470 168,470" fill="{STEEL[0]}"/>',
              f'<polygon points="168,470 344,470 362,{bottom} 150,{bottom}" fill="#d5dff4"/>']
    drawn += finger(SHORT)
    for side in (lambda v: v, lambda v: 512 - v):
        drawn += lit(f"M{side(92)} 362 L{side(74)} 310", 9)
    return drawn + lit("M194 486 H318", 12)


def svg(size, body, scale=None, defs=True):
    if scale:
        # The vortex and the fingers in the middle of the layer.
        body = [f'<g transform="translate({size / 2 - 256 * scale:g} {size / 2 - MIDDLE * scale:g}) scale({scale:g})">'] + body + ["</g>"]
    head = f'<svg xmlns="http://www.w3.org/2000/svg" width="{size}" height="{size}" viewBox="0 0 {size} {size}">\n'
    return (head + "  <!-- Drawn by tools/build_icon.py. -->\n" + (DEFS if defs else "")
            + "".join(f"  {part}\n" for part in body) + "</svg>\n")


def monochrome(bottom):
    """Only its shape counts: the launcher paints it in one color."""
    x, y = HOLE
    white = "#ffffff"
    return [f'<circle cx="{x}" cy="{y}" r="{RADIUS + 8}" fill="none" stroke="{white}" stroke-width="24"/>', near_disk(150, 22, white),
            *finger([(a, b, w - 6, n) for a, b, w, n in FINGER], white),
            f'<polygon points="150,{bottom} 168,474 212,440 300,440 344,474 362,{bottom}" fill="{white}"/>']


def main():
    android = ROOT / "packaging" / "android"
    # Below the drawing, so that the wrist reaches the edge of the layer.
    bottom = 760
    (ROOT / "icon.svg").write_text(svg(512, ['<clipPath id="shape"><rect width="512" height="512" rx="108"/></clipPath>', '<g clip-path="url(#shape)">',
                                             '<rect width="512" height="512" fill="url(#room)"/>', *vortex(), *hand(560), "</g>"]))
    (android / "icon_background.svg").write_text(svg(432, ['<g transform="scale(0.84375)"><rect width="512" height="512" fill="url(#room)"/></g>']))
    (android / "icon_foreground.svg").write_text(svg(432, vortex() + hand(bottom), LAYER_SCALE))
    (android / "icon_monochrome.svg").write_text(svg(432, monochrome(bottom), LAYER_SCALE, False))


if __name__ == "__main__":
    main()
