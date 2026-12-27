"""The ships of the hangar, made out of their sections. Each one stands on y = 0, over the origin, and looks at -Z.

A paint is the material of its marks: the same ship can have several."""
import numpy as np

from .gltf import scaling, translation, turn
from .pieces import placed
from .outlines import faces, lathe, loft, prism, slab, tube

WHITE, DARK, GLASS, RUBBER, STEEL = "hull_white", "hull_dark", "canopy", "rubber", "hull_steel"
NEON, EXHAUST, LAMP = "neon_line", "engine_glow", "kit_light"
METRES = 5.0
#: Where the belly of the hauler is: everybody passes under it.
BELLY = 4.4
#: Its feet: x and z of each one, and half of their side.
FEET, FOOT = ((-4.3, -4.6), (4.3, -4.6), (-4.3, 4.9), (4.3, 4.9)), 0.75


def tipped(degrees, axis):
    """A turn around X (0) or Z (2)."""
    a, m = np.radians(degrees), np.eye(4)
    i, j = ((1, 2), None, (0, 1))[axis]
    m[i, i] = m[j, j] = np.cos(a)
    m[i, j], m[j, i] = -np.sin(a), np.sin(a)
    return m


def mirrored(parts):
    """The same on both sides."""
    return parts + placed(parts, scaling(-1, 1, 1))


def _hull(stations, materials, metres=METRES, caps=(DARK, DARK)):
    """A body with the same shape on both sides. stations: z and the corners (x, y) of its right side, from top to bottom.
    materials: of the face over the top, then of each one of the side, and of the one under it."""
    rings = []
    for z, *corners in stations:
        rings.append([(x, y, z) for x, y in corners] + [(-x, y, z) for x, y in reversed(corners)])
    sides = list(materials[1:-1])
    return loft(rings, sides + [materials[-1]] + sides[::-1] + [materials[0]], metres, caps)


def nacelle(paint, radius, length, glow=EXHAUST, line=NEON):
    """An engine along Z: it takes the air at 0 and throws it at length."""
    r, l = radius, length
    return [lathe(WHITE, [(r * 0.86, 0.0), (r * 0.98, 0.10), (r, 0.3), (r, l * 0.34)], 20, METRES),
            lathe(paint, [(r * 1.03, l * 0.34), (r * 1.03, l * 0.46)], 20, METRES),
            lathe(DARK, [(r, l * 0.34), (r * 1.03, l * 0.34)], 20, METRES), lathe(DARK, [(r * 1.03, l * 0.46), (r, l * 0.46)], 20, METRES),
            lathe(WHITE, [(r, l * 0.46), (r, l * 0.68), (r * 0.94, l * 0.72)], 20, METRES),
            lathe(DARK, [(r * 0.94, l * 0.72), (r * 0.9, l * 0.74), (r * 0.86, l * 0.92), (r * 0.72, l), (r * 0.64, l), (r * 0.6, l * 0.9)],
                  20, METRES),
            lathe(glow, [(r * 0.6, l * 0.9), (r * 0.02, l * 0.88)], 20, METRES),
            lathe(line, [(r * 0.955, l * 0.715), (r * 0.955, l * 0.728)], 20, METRES),
            # The mouth, with its fan.
            lathe(DARK, [(r * 0.24, 0.42), (r * 0.8, 0.36), (r * 0.86, 0.0)], 20, METRES),
            lathe(STEEL, [(0.01, -0.02), (r * 0.16, 0.12), (r * 0.24, 0.42)], 12, METRES),
            *[faces(STEEL, [[(np.cos(a) * r * 0.2, np.sin(a) * r * 0.2, 0.30), (np.cos(a + 0.10) * r * 0.8, np.sin(a + 0.10) * r * 0.8, 0.20),
                             (np.cos(a + 0.38) * r * 0.8, np.sin(a + 0.38) * r * 0.8, 0.33),
                             (np.cos(a + 0.5) * r * 0.2, np.sin(a + 0.5) * r * 0.2, 0.36)][::-1]], METRES)
              for a in np.arange(12) * np.pi / 6]]


def _wing(root, tip, material):
    """Between two sections: x, y, where its edge starts and ends in z, and how thick it is."""
    rings = []
    for x, y, front, back, thick in (root, tip):
        long = back - front
        rings.append([(x, y, front), (x, y + thick / 2, front + long * 0.16), (x, y + thick / 2, front + long * 0.74),
                      (x, y + thick * 0.12, back), (x, y - thick * 0.12, back), (x, y - thick / 2, front + long * 0.74),
                      (x, y - thick / 2, front + long * 0.16)])
    return loft(rings, material, METRES, (DARK, DARK))


def _leg(x, z, top, foot=0.34):
    """A strut with its pad."""
    return ([tube(STEEL, [(x, top, z), (x, 0.2, z)], 0.085, 10), tube(DARK, [(x, top, z), (x, top * 0.55, z)], 0.14, 10),
             tube(DARK, [(x, top * 0.95, z + 0.75), (x, 0.42, z)], 0.055, 8)]
            + slab(RUBBER, (x - foot, 0.0, z - foot * 1.25), (x + foot, 0.2, z + foot * 1.25), METRES, 0.08))


def courier(paint, engines=(-1, 1), whole=True):
    """A fast ship for two: 13 m long, with a wing on each side. engines: the sides that have theirs.
    If it is not whole, its canopy comes apart."""
    parts, stations = [], []
    for z, wt, yt, ws, ys, w, y, wb, yb in (
            (-6.9, 0.10, 1.50, 0.22, 1.46, 0.30, 1.32, 0.12, 1.16), (-6.2, 0.26, 1.74, 0.50, 1.64, 0.64, 1.36, 0.34, 1.08),
            (-4.8, 0.46, 2.08, 0.88, 1.92, 1.12, 1.42, 0.68, 0.98), (-3.0, 0.62, 2.42, 1.18, 2.16, 1.50, 1.48, 0.98, 0.90),
            (-0.6, 0.76, 2.78, 1.42, 2.40, 1.80, 1.54, 1.22, 0.86), (1.6, 0.84, 2.90, 1.52, 2.50, 1.92, 1.58, 1.30, 0.86),
            (3.8, 0.80, 2.78, 1.42, 2.42, 1.80, 1.62, 1.18, 0.98), (5.3, 0.64, 2.50, 1.14, 2.22, 1.42, 1.64, 0.92, 1.18),
            (5.9, 0.52, 2.30, 0.92, 2.08, 1.12, 1.62, 0.74, 1.28)):
        thin = min(1.0, w / 1.1)
        stations.append((z, (wt, yt), (ws, ys), (w, y + 0.15 * thin), (w - 0.07 * thin, y + 0.09 * thin), (w - 0.07 * thin, y + 0.045 * thin),
                         (w - 0.07 * thin, y - 0.045 * thin), (w - 0.07 * thin, y - 0.09 * thin), (w, y - 0.15 * thin), (wb, yb)))
    bands = 8
    seam = [NEON] * (bands - 1) + [DARK]
    # The nose and two stretches of the back carry the paint.
    top = [paint, WHITE, WHITE, WHITE, WHITE, paint, WHITE, DARK]
    parts += _hull(stations, [top, [paint, paint, WHITE, WHITE, WHITE, paint, WHITE, DARK], [WHITE, WHITE, WHITE, WHITE, WHITE, paint, WHITE, DARK],
                              DARK, DARK, seam, DARK, DARK, DARK, DARK])
    # The cockpit: glass in a dark frame.
    glass = []
    for z, half, low, high in ((-5.0, 0.30, 1.98, 2.06), (-4.2, 0.60, 2.08, 2.52), (-3.0, 0.76, 2.30, 2.96), (-1.8, 0.78, 2.48, 3.08),
                               (-0.7, 0.70, 2.64, 2.98), (0.2, 0.50, 2.76, 2.86)):
        glass.append((z, (half * 0.42, high), (half * 0.84, low + (high - low) * 0.62), (half, low - 0.12)))
    canopy = _hull(glass, [GLASS, GLASS, GLASS, DARK])
    for z, half, low, high in ((-3.0, 0.76, 2.30, 2.96), (-0.75, 0.71, 2.63, 2.99)):
        hoop = [(half * 1.05, low - 0.1), (half * 0.88, low + (high - low) * 0.65), (half * 0.44, high + 0.035)]
        hoop = hoop + [(-x, y) for x, y in reversed(hoop)]
        canopy.append(tube(DARK, [(x, y, z) for x, y in hoop], 0.055, 6))
    # The spine, between the cockpit and the tail.
    parts += _hull([(0.1, (0.22, 2.96), (0.42, 2.72)), (2.6, (0.26, 3.16), (0.46, 2.74)), (5.2, (0.18, 2.86), (0.36, 2.4))], [DARK, DARK, DARK])
    side = _wing((1.6, 1.62, -0.9, 4.1, 0.40), (5.5, 1.42, 2.5, 4.7, 0.16), WHITE)
    side += _wing((4.42, 1.485, 1.52, 4.62, 0.235), (5.52, 1.425, 2.48, 4.72, 0.175), paint)
    # Light along the edge of the wing, set into a dark lip.
    lip = np.array([(1.9, 1.62, -0.67), (5.45, 1.42, 2.42)])
    side.append(tube(DARK, lip, 0.06, 6))
    side.append(tube(NEON, lip + (0.0, 0.02, -0.045), 0.03, 6))
    fin = placed(_wing((0.0, 0.0, 0.0, 2.4, 0.16), (1.65, 0.0, 1.5, 2.7, 0.08), WHITE), translation(5.42, 1.40, 2.35) @ tipped(76, 2))
    fin += placed(_wing((1.18, 0.0, 1.07, 2.63, 0.125), (1.67, 0.0, 1.5, 2.72, 0.09), paint), translation(5.42, 1.40, 2.35) @ tipped(76, 2))
    side += fin
    side += slab(DARK, (1.5, 1.72, 1.9), (2.1, 2.24, 4.6), METRES, 0.1)
    # The mouths beside the cockpit, and the small engines to turn.
    side += _hull_intake()
    side += placed([lathe(DARK, [(0.01, -0.02), (0.08, 0.0), (0.12, -0.12)], 10, METRES)], translation(0.52, 1.6, -5.9) @ turn(-75))
    side += _leg(1.55, 3.4, 1.2)
    for x in engines:
        parts += placed(nacelle(paint, 0.80, 5.6), translation(x * 2.46, 2.02, 1.1))
    parts += mirrored(side) + _leg(0.0, -4.2, 1.15, 0.3)
    parts += [tube(STEEL, [(0.0, 1.38, -6.7), (0.0, 1.42, -8.1)], 0.028, 6)]
    return parts + canopy if whole else (parts, canopy)


def _hull_intake():
    """One of the two mouths, at the side."""
    outer = [[(1.42, 1.95, -1.5), (2.02, 1.88, -1.2), (2.02, 1.3, -1.2), (1.5, 1.1, -1.5)],
             [(1.42, 2.1, 1.2), (2.06, 1.98, 1.2), (2.06, 1.3, 1.2), (1.5, 1.02, 1.2)]]
    inner = [[(1.48, 1.86, -1.46), (1.94, 1.80, -1.2), (1.94, 1.38, -1.2), (1.54, 1.2, -1.46)],
             [(1.48, 1.80, -0.7), (1.8, 1.76, -0.7), (1.8, 1.42, -0.7), (1.54, 1.28, -0.7)]]
    parts = loft(outer, WHITE, METRES, (None, DARK))
    walls = [[inner[0][i], inner[0][(i + 1) % 4], inner[1][(i + 1) % 4], inner[1][i]] for i in range(4)]
    middle = np.mean(inner, (0, 1))
    facing = []
    for quad in walls + [[outer[0][i], outer[0][(i + 1) % 4], inner[0][(i + 1) % 4], inner[0][i]] for i in range(4)] + [inner[1]]:
        quad = np.array(quad)
        normal = np.cross(quad[1] - quad[0], quad[2] - quad[0])
        towards = middle - quad.mean(0) + (0, 0, -3.0)
        facing.append(quad if normal @ towards > 0 else quad[::-1])
    return parts + [faces(DARK, facing, METRES)]


def hauler(paint):
    """The one that brings the cargo: it stands on four legs with an engine on each one, so high that one goes under it."""
    b, parts = BELLY, []
    # From the top to the belly: the seam of light goes around it, at the middle.
    def ring(z, half, top, low, tight=1.0):
        c, m = 1.0 * tight, (top + low) / 2 - 0.25
        return (z, (half - c, top), (half, top - c * 0.9), (half, m + 0.20), (half - 0.10, m + 0.14), (half - 0.10, m + 0.06),
                (half - 0.10, m - 0.06), (half - 0.10, m - 0.14), (half, m - 0.20), (half, low + c * 0.7), (half - c * 0.8, low))
    body = [ring(-5.2, 3.1, b + 3.5, b + 0.1), ring(-4.9, 3.3, b + 3.7, b), ring(-3.0, 3.3, b + 3.7, b), ring(-2.0, 3.3, b + 3.7, b),
            ring(2.6, 3.3, b + 3.7, b), ring(3.6, 3.3, b + 3.7, b), ring(6.2, 3.3, b + 3.7, b), ring(6.8, 2.9, b + 3.3, b + 0.3)]
    marks = [DARK, WHITE, paint, WHITE, paint, WHITE, DARK]
    parts += _hull(body, [marks, marks, marks, DARK, DARK, NEON, DARK, DARK, [DARK, WHITE, paint, WHITE, paint, WHITE, DARK], DARK, DARK])
    # The cabin, that looks down.
    cabin = [(-8.7, (0.9, b + 1.55), (1.25, b + 1.25), (1.3, b + 0.75), (0.8, b + 0.45)),
             (-8.2, (1.35, b + 1.95), (1.85, b + 1.55), (1.95, b + 0.75), (1.35, b + 0.3)),
             (-7.0, (1.55, b + 3.05), (2.2, b + 2.45), (2.35, b + 0.85), (1.7, b + 0.15)),
             (-6.2, (1.6, b + 3.2), (2.35, b + 2.6), (2.5, b + 0.9), (1.85, b + 0.1)),
             (-5.1, (1.6, b + 3.2), (2.35, b + 2.6), (2.5, b + 0.9), (1.85, b + 0.1))]
    parts += _hull(cabin, [[WHITE, GLASS, WHITE, DARK], [WHITE, GLASS, WHITE, DARK], [paint, WHITE, WHITE, DARK], DARK, DARK], caps=(WHITE, DARK))
    for t in (0.0, 1.0):
        parts.append(tube(DARK, [(-1.42, b + 1.98 + t * 1.06, -8.2 + t * 1.2), (1.42, b + 1.98 + t * 1.06, -8.2 + t * 1.2)], 0.07, 6))
    parts.append(tube(DARK, [(0, b + 2.0, -8.2), (0, b + 3.08, -7.0)], 0.06, 6))
    parts += mirrored([faces(LAMP, [[(0.5, b + 0.98, -8.72), (0.98, b + 0.98, -8.72), (0.98, b + 1.12, -8.72), (0.5, b + 1.12, -8.72)][::-1]], 1.0)])
    # Tanks and boxes on its back, and the door for the cargo.
    parts += placed([lathe(STEEL, [(0.05, 0), (0.5, 0.15), (0.62, 0.45), (0.62, 3.4), (0.5, 3.7), (0.05, 3.85)], 16, METRES)],
                    translation(-1.0, b + 3.95, -1.6))
    parts += placed([lathe(STEEL, [(0.05, 0), (0.5, 0.15), (0.62, 0.45), (0.62, 3.4), (0.5, 3.7), (0.05, 3.85)], 16, METRES)],
                    translation(1.0, b + 3.95, -1.6))
    parts += slab(DARK, (-1.9, b + 3.6, 3.4), (1.9, b + 4.3, 5.9), METRES, 0.2)
    parts += slab(DARK, (-1.9, b + 0.5, 6.7), (1.9, b + 2.9, 6.92), METRES, 0.05)
    # Under it: a frame, and lamps for who works there.
    for x in (-1.9, 1.9):
        parts += slab(DARK, (x - 0.22, b - 0.14, -4.6), (x + 0.22, b + 0.05, 5.9), METRES)
    for z in (-3.0, 0.6, 4.2):
        parts += slab(DARK, (-0.95, b - 0.1, z - 0.32), (0.95, b + 0.05, z + 0.32), METRES)
        parts.append(faces(LAMP, [[(-0.8, b - 0.11, z - 0.16), (0.8, b - 0.11, z - 0.16), (0.8, b - 0.11, z + 0.16), (-0.8, b - 0.11, z + 0.16)]], 1.0))
    for x, z in FEET:
        parts += _pod(paint, x, z)
    return parts


def _pod(paint, x, z):
    """An engine that looks down, on its leg, and the arm to the body."""
    side, b = np.sign(x), BELLY
    out = x + side * 1.35
    parts = prism(WHITE, [(-0.75, 0.0), (-0.5, -0.35), (0.5, -0.35), (0.75, 0.0), (0.75, 0.55), (0.5, 0.9), (-0.5, 0.9), (-0.75, 0.55)],
                  (side * 3.0, b + 1.35, z), (0, 0, 1), (0, 1, 0), (side * 2.6, 0, 0), METRES)
    parts += placed(nacelle(paint, 1.12, 3.5), translation(out, b + 3.55, z) @ tipped(90, 0))
    # The leg goes down from the arm, inside of the engine.
    parts += slab(DARK, (x - 0.36, 1.5, z - 0.36), (x + 0.36, b + 1.2, z + 0.36), METRES, 0.1)
    parts += slab(STEEL, (x - 0.22, 0.3, z - 0.22), (x + 0.22, 1.6, z + 0.22), METRES, 0.05)
    parts += slab(DARK, (x - FOOT, 0.0, z - FOOT), (x + FOOT, 0.42, z + FOOT), METRES, 0.2)
    parts += slab(paint, (x - 0.42, 2.3, z - 0.42), (x + 0.42, 2.75, z + 0.42), METRES, 0.05)
    return parts
