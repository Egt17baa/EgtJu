"""The Demoledor, the large robot that comes every fifth wave: a demolition machine of glossy cobalt and ivory with two rams for fists,
that close as the two halves of a gate, a furnace behind three plates and a gun of seven mouths. It looks to +z, its left is +x and the
floor is y = 0, as in the robot of the Godot TPS demo, whose skeleton moves it. The game draws it at 1.9 times this size. See Miniboss,
RamArms and miniboss.gdshader. Of what is on both sides, only the left one is here."""
import numpy as np

from ..model import Model
from ..shapes import around, bolts, box, curve, drum, facets, hull, inlay, is_fine, lathe, plate, prism, ring, rod, rotation, sides, slab, tube
from .machinery import along, frame_of, grown, hose, hub, line, pad, placed, screws, stripes, tears

#: The orders of its lights. Those of a scale go from 0 to 1: how far the warning has got.
LINES, EYES, HEAT = 1.5, 2.5, 3.5
LINE = 2.4
#: What moves by itself, or goes: see miniboss.gdshader.
DOORS, JAW, HAMMER, FLAPS, FAN = 1, 2, 3, 4, 5
SHOULDER = (1.26, 1.03, 0.0)
HAND = (1.26, 0.19, 0.67)
KNEE = (0.67, 0.78, -0.83)
#: Along each arm: where its cylinder ends and where its bar begins, as in RamArms, and the way of the bone of the bar.
MOUTH, BAR_START, BAR_WAY = 0.62, 0.28, (0.0, -0.545, 0.304)
#: The middle of what burns inside: see Miniboss.CORE_AT.
FIRE = 1.2


def build(only=()):
    m = Model(2.0, 1.22)
    for make in (_hull, _face, _doors, _engine, _rear, _cannon, _arms, _rams, _legs, _tears):
        if not only or make.__name__[1:] in only:
            make(m)
    return m


def _trunk(g=0.0):
    planes = [((0, 1, 0), (0, 1.62, 0)), ((0, -1, 0.12), (0, 0.46, 0)), ((0, 0.5, 1), (0, 1.55, 0.74)), ((0, -0.5, 1), (0, 0.85, 0.82)), ((0, 0, 1), (0, 1, 0.8)), ((0, 0.12, -1), (0, 1.1, -0.98)),
              *sides(((1, 0.1, 0), (0.94, 1.1, 0)), ((1, -0.8, 0), (0.9, 0.8, 0)), ((1, 1, 0), (0.86, 1.6, 0)), ((1, 0, 0.8), (0.84, 1, 0.72)), ((1, 0, -0.9), (0.84, 1, -0.86)))]
    return facets(planes, g).round(0.05 + 0.5 * g, 5)


def _spoke(turn, wide, long, far):
    """Across what surrounds the furnace, that way from up."""
    return box(wide, long, 1, at=(0, far, 1.0)).turn("z", -turn).move(y=FIRE)


def _armour(shell, region, axis, low, high, thick, inside=0.05, edge=0.018, corner=0.02):
    """A plate with a line sunk along its border."""
    result = pad(shell, region, axis, low, high, thick, edge, corner)
    if is_fine() and inside:
        result = result - (line(region, axis, low - 0.1, high + 0.1, inside, 0.009) - shell(thick - 0.012))
    return result


def _hull(m):
    m.part("trunk", "Body", piece="body", share=0.45, error=0.0045)
    hull = _trunk() - drum(0.35, 0.45, 1.3, "z", 88, (0, FIRE, 0))
    if is_fine():
        hull = hull - [slab(_trunk, "y", y, 0.012, 0.012) for y in (0.85, 1.15)]
    m.add(hull, "graphite")
    # The furnace: a throat of ribs, its collar and the ring of heat around what burns.
    m.part("furnace", "Body", piece="body", share=0.9)
    at = (0, FIRE, 0)
    m.add(lathe([(0.29, 0.50), (0.36, 0.50), (0.36, 0.86), (0.335, 0.86), (0.29, 0.6)], "z", 96, at), "burnt")
    m.fine(lambda: [lathe([(0.285 + k * 0.011, 0.55 + 0.05 * k), (0.33, 0.55 + 0.05 * k), (0.34, 0.575 + 0.05 * k), (0.292 + k * 0.011, 0.575 + 0.05 * k)], "z", 96, at) for k in range(5)], "copper")
    m.add(drum(0.34, 0.5, 0.56, "z", 64, at, 0.01), "burnt")
    collar = lathe([(0.33, 0.7), (0.475, 0.7), (0.475, 0.862), (0.462, 0.890), (0.445, 0.9), (0.365, 0.9), (0.352, 0.89), (0.33, 0.862)], "z", 104, at)
    if is_fine():
        collar = collar - [box(0.022, 0.2, 0.03, at=(0, 0.43, 0.9)).turn("z", a).move(y=FIRE) for a in range(15, 375, 30)]
    m.add(collar, "steel")
    m.fine(lambda: [one.move(y=FIRE) for one in screws((0, 0, 0.9), "z", 12, 0.405, 0.022)], "gun")
    m.lamp(ring(0.336, 0.018, "z", (0, FIRE, 0.877), 48, 8), 2.2, HEAT)
    # What gets hot around it: slits that glow, and the ribs between them, that the plates hide.
    m.part("ribs", "Body", True, piece="body", share=0.7)
    for turn in (72, 101, 130, 159):
        m.lamp(inlay(_trunk, _spoke(turn, 0.036, 0.17, 0.6), -0.02, 0.006), 1.8, HEAT)
    m.add([inlay(_trunk, _spoke(turn, 0.1, 0.24, 0.61), -0.03, 0.045).round(0.014) for turn in (57, 87, 116, 145)], "gun")
    # On its sides, over the shoulders: armour in steps.
    m.part("flank", "Body", True, piece="body", share=0.9)
    for low, high in ((-0.86, -0.42), (-0.38, 0.06), (0.10, 0.5)):
        plated = _armour(_trunk, [(1.0, low), (1.0, high), (1.42, high), (1.42, low)], "x", 0.5, 1.4, 0.052)
        m.add(plated, "cobalt")
        m.fine(lambda: bolts(plated, [(3, y, z) for y in (1.05, 1.36) for z in (low + 0.05, high - 0.05)], (-1, 0, 0), 0.015), "steel")
    for low, high in ((-0.8, -0.3), (-0.26, 0.24), (0.28, 0.62)):
        plated = _armour(_trunk, [(low, 0.25), (high, 0.25), (high, 0.80), (low, 0.80)], "y", 1.4, 2.0, 0.038, 0.045, 0.015)
        m.add(plated, "gun")
        m.fine(lambda: bolts(plated, [(x, 3, z) for x in (0.27, 0.73) for z in (low + 0.022, high - 0.022)], (0, -1, 0), 0.012), "steel")
    m.lamp(box(0.03, 0.05, 1.4, at=(0.215, 1.635, -0.10)) & box(1, 1, 1.24, at=(0.215, 1.635, -0.05)), LINE, LINES)
    # The belly, and what feeds it.
    m.part("belly", "Body", piece="body", share=0.45, error=0.004)
    planes = [((0, 1, 0), (0, 0.7, 0)), ((0, -1, 0), (0, 0.3, 0)), ((0, 0, 1), (0, 0, 0.62)), ((0, 0, -1), (0, 0, -0.5)), *sides(((1, -0.6, 0), (0.52, 0.45, 0)))]

    def belly(g=0.0):
        return facets(planes, g).round(0.04 + 0.5 * g, 4)
    under = belly()
    if is_fine():
        under = under - [box(3, 0.5, 0.04, at=(0, 0.25, z)) - belly(-0.018) for z in np.arange(-0.42, 0.6, 0.1)]
    m.add(under, "gun")
    m.part("pipes", "Body", True, piece="body", share=0.6)
    feed = [(0.36, 0.62, 0.72), (0.5, 0.46, 0.7), (0.62, 0.4, 0.45), (0.6, 0.5, 0.1), (0.66, 0.62, -0.2)]
    m.add(hose(feed, 0.056, 0.04, 0.013), "rubber")
    m.add(tube(curve([(0.24, 0.6, 0.74), (0.34, 0.38, 0.72), (0.42, 0.32, 0.4), (0.38, 0.42, -0.1)]), 0.036), "copper")
    m.add(rod((0.36, 0.64, 0.7), (0.41, 0.55, 0.71), 0.074), "steel")
    # What its arms turn in.
    m.part("socket", "Body", True, piece="body", share=0.7)
    m.add(hub(SHOULDER[1:], 0.3, 0.7, 1.0)[0], "gun")


def _face(m):
    """Two heavy brows, one on each side of the gun, with an eye under each."""
    planes = [((0, 1, 0.25), (0, 1.79, 0.7)), ((0, -1, 0.2), (0, 1.53, 0.8)), ((0, 0.75, 1), (0, 1.72, 0.92)), ((0, -0.8, 1), (0, 1.6, 0.94)), ((0, 0, -1), (0, 0, 0.4)),
              ((-1, 0.4, 0), (0.24, 1.6, 0)), ((1, 0.1, 0.35), (0.86, 1.6, 0.7)), ((0.35, 1, 0), (0.6, 1.79, 0))]

    def brow(g=0.0):
        return facets(planes, g).round(0.028 + 0.5 * g, 4)
    slit = [(0.29, 1.598), (0.80, 1.663), (0.80, 1.728), (0.29, 1.663)]
    m.part("brow", "Body", True, piece="body", share=1.5, error=0.0024)
    m.add(brow() - (prism(slit, 0.6, 1.3) - brow(-0.055)), "graphite")
    m.lamp(inlay(brow, prism(slit, 0.6, 1.3, "z", 0.0, 0.006), -0.08, -0.012), 3.0, EYES)
    top = [(0.2, 1.690), (0.82, 1.765), (1.0, 1.755), (1.0, 2.1), (0.2, 2.1)]
    cap = _armour(brow, top, "z", 0.42, 1.3, 0.045, 0.045)
    m.add(cap, "ivory")
    m.fine(lambda: bolts(cap, [(0.36, 3, 0.50), (0.70, 3, 0.50), (0.36, 3, 0.70), (0.68, 3, 0.70)], (0, -1, 0), 0.013), "steel")
    # Lamps of work, over each brow.
    for x in (0.5, 0.7):
        m.add(lathe([(0, 0.52), (0.066, 0.52), (0.08, 0.6), (0.08, 0.745), (0.064, 0.745), (0.060, 0.715), (0, 0.715)], "z", 48, (x, 1.9, 0)), "gun")
        m.lamp(drum(0.060, 0.69, 0.730, "z", 20, (x, 1.9, 0)), 2.0, LINES)
    m.add(tube([(0.42, 1.79, 0.6), (0.42, 1.88, 0.6), (0.44, 1.9, 0.6), (0.76, 1.9, 0.6), (0.78, 1.88, 0.6), (0.78, 1.78, 0.6)], 0.018, 12), "steel")


DOOR = [(0.016, 1.235), (0.62, 0.79), (0.8, 0.94), (0.86, 1.12), (0.86, 1.34), (0.7, 1.52), (0.34, 1.52), (0.24, 1.44), (0.016, 1.44)]
JAW_SHAPE = [(0.0, 1.195), (-0.6, 0.752), (-0.64, 0.6), (-0.5, 0.42), (-0.24, 0.36), (0.24, 0.36), (0.5, 0.42), (0.64, 0.6), (0.6, 0.752)]


def _doors(m):
    """The three plates over the furnace, that a hard hit tears off."""
    def bent(solid):
        """They are two planes on each side: the cuts are where they fold."""
        cut = solid.sliced("x", (0.0,)).sliced("y", (FIRE,))
        return cut.warp(lambda p: p - np.outer(0.3 * np.abs(p[:, 0]) + 0.1 * np.abs(p[:, 1] - FIRE), [0, 0, 1]))
    for name, outline, limb, twin, piece in (("door", DOOR, DOORS, True, "plate_l"), ("jaw", JAW_SHAPE, JAW, False, "plate_low")):
        m.part(name, "Body", twin, limb=limb, piece=piece, share=1.3, error=0.0024)
        back = plate(outline, 1.070, 1.125, "z", 0.02, 0.016, 0.014)
        m.add(bent(back), "gun")
        m.fine(lambda: [bent(one) for one in bolts(back, along(grown(outline, 0.93), 0.14), (0, 0, -1), 0.013)], "steel")
        inner = grown(outline, 0.86)
        front = plate(inner, 1.1, 1.172, "z", 0.02, 0.022)
        if is_fine():
            front = front - line(inner, "z", 1.160, 1.4, 0.042, 0.009)
        # The marks of danger, along its lower part.
        if twin:
            band = [prism(grown(outline, 0.70), 1.0, 1.4) & prism([(0.0, 0.70), (0.94, 0.70), (0.94, 1.10), (0.0, 1.10)], 1.0, 1.4) & stripes("z", (0.02, 0.70), 6, 0.17, 0.40, 1.0, 1.4)]
        else:
            band = [prism(grown(outline, 0.80), 1.0, 1.4) & prism([(-0.7, 0.36), (0.7, 0.36), (0.7, 0.62), (-0.7, 0.62)], 1.0, 1.4) & one
                    for one in (stripes("z", (0.0425, 0.36), 6, 0.17, 0.27, 1.0, 1.4, -1.0) & box(2, 2, 2, at=(1.0425, 0.5, 1.2)), stripes("z", (-0.0425 - 6 * 0.17 + 0.085, 0.36), 6, 0.17, 0.27, 1.0, 1.4) & box(2, 2, 2, at=(-1.0425, 0.5, 1.2)))]
        m.add(bent(front - band), "ivory")
        m.add([bent(front & one) for one in band], "ink")
    # On each door, the bar that locks it and its hinges; on the jaw, two hooks.
    m.part("bolt", "Body", True, limb=DOORS, piece="plate_l", share=1.0)
    bar = box(0.13, 0.42, 0.09, at=(0.58, 1.24, 1.175), corner=0.02).round(0.014).turn("z", -24, (0.58, 1.24, 1.175))
    m.add(bent(bar), "cobalt")
    m.fine(lambda: [bent(one) for one in bolts(bar, [(0.52, 1.1, 3), (0.645, 1.385, 3)], (0, 0, -1), 0.028)], "steel")
    m.add([drum(0.052, y - 0.07, y + 0.07, "y", 32, (0.87, 0, 0.86), 0.01) for y in (1.06, 1.36)], "steel")
    m.part("hook", "Body", True, limb=JAW, piece="plate_low", share=0.8)
    hook = box(0.1, 0.2, 0.11, at=(0.3, 0.52, 1.175), corner=0.018).round(0.014)
    m.add(bent(hook), "cobalt")
    m.fine(lambda: [bent(one) for one in bolts(hook, [(0.3, 0.52, 3)], (0, 0, -1), 0.028)], "steel")


def _block(g=0.0):
    planes = [((0, 1, 0), (0, 2.02, 0)), ((0, -1, 0), (0, 1.5, 0)), ((0, 0.5, 1), (0, 1.95, -0.62)), ((0, 0.25, -1), (0, 1.8, -1.2)),
              *sides(((1, 0.2, 0), (0.66, 1.8, 0)), ((1, 1, 0), (0.6, 2.0, 0)), ((1, 0, -1), (0.6, 1.8, -1.16)))]
    return facets(planes, g).round(0.04 + 0.5 * g, 4)


def _engine(m):
    """On its back: the motor, with its flaps, its chimneys and what cools it."""
    m.part("block", "Body", piece="body", share=0.5, error=0.0035)
    m.add(_block(), "graphite")
    grille = [(1.62, -1.02), (1.62, -0.7), (1.86, -0.74), (1.86, -1.0)]
    m.part("side", "Body", True, piece="body", share=0.9)
    flank = [(1.72, -1.24), (1.72, -0.46), (2.4, -0.46), (2.4, -1.24)]
    hood = _armour(_block, flank, "x", 0.32, 1.2, 0.045) - prism(grown(grille, 1.18), 0.5, 1.0, "x", 0.02)
    m.add(hood, "cobalt")
    m.fine(lambda: bolts(hood, [(0.42, 3, -0.66), (0.42, 3, -1.10)], (0, -1, 0), 0.014), "steel")
    m.add(inlay(_block, prism(grown(grille, 1.12), 0.4, 1.0, "x", 0.02), -0.03, 0.020) - ([prism([(y, -1.01), (y, -0.72), (y + 0.028, -0.72), (y + 0.028, -1.01)], 0.4, 1.2, "x", 0.012) - _block(-0.012) for y in np.arange(1.63, 1.85, 0.055)] if is_fine() else []), "steel")
    # The fan, behind its bars.
    at = (0, 1.76, -1.2)

    def leaning(solid):
        return solid.turn("x", 8).move(*at)
    m.part("shroud", "Body", piece="body", share=0.8)
    m.add(leaning(lathe([(0.24, 0.06), (0.24, -0.07), (0.26, -0.115), (0.275, -0.122), (0.30, -0.115), (0.325, -0.09), (0.33, -0.07), (0.33, 0.06)], "z", 88)), "ivory")
    m.add([leaning(ring(0.17, 0.011, "z", (0, 0, -0.115), 48, 8))] + [leaning(rod(a, b, 0.010, 10)) for a, b in (((-0.25, 0, -0.115), (0.25, 0, -0.115)), ((0, -0.25, -0.115), (0, 0.25, -0.115)))], "steel")
    m.lamp(inlay(_block, box(0.42, 0.4, 0.46, at=(0, 2.02, -0.87)), -0.02, 0.006), 1.9, HEAT)
    m.part("fan", "Body", piece="body", limb=FAN, share=0.5)
    m.add([leaning(box(0.075, 0.24, 0.016, at=(0, 0.13, 0)).turn("y", 34, (0, 0.13, 0)).turn("z", 360.0 * k / 7)) for k in range(7)], "steel")
    m.add(leaning(lathe([(0, -0.085), (0.045, -0.075), (0.07, -0.05), (0.07, 0.03), (0, 0.03)], "z", 40)), "copper")
    # The flaps over the hot air: they open as it gets ready to attack, and while it rests.
    m.part("flaps", "Body", piece="body", limb=FLAPS, share=1.0)
    for z in (-0.72, -0.87, -1.02):
        flap = box(0.47, 0.034, 0.142, at=(0, 2.047, z)).round(0.010)
        if is_fine():
            flap = flap - [box(0.34, 0.02, 0.012, at=(0, 2.064, z + s * 0.03)) for s in (1, -1)]
        m.add(flap, "ivory")
    # Four chimneys, leaning back.
    m.part("chimneys", "Body", True, piece="body", share=0.7)
    for x, z, high in ((0.44, -1.02, 2.62), (0.64, -0.86, 2.48)):
        def put(solid):
            return solid.turn("x", -14, (0, 1.9, 0)).turn("z", -5, (0, 1.9, 0)).move(x, 0, z)
        m.add(put(lathe([(0, 1.86), (0.074, 1.86), (0.074, 2.32), (0, 2.32)], "y", 56)), "steel")
        m.add(put(lathe([(0.058, 2.30), (0.080, 2.30), (0.09, 2.32), (0.09, high - 0.03), (0.082, high - 0.008), (0.070, high), (0.058, high - 0.012)], "y", 56)), "burnt")
        m.fine(lambda: [put(ring(0.090, 0.007, "y", (0, y, 0))) for y in (2.34, high - 0.06)], "copper")
        m.add(put(lathe([(0.07, 2.02), (0.098, 2.02), (0.104, 2.03), (0.104, 2.25), (0.098, 2.26), (0.07, 2.26)], "y", 56)), "cobalt")


def _rear(m):
    """The weight that balances it, and its fuel."""
    planes = [((0, 1, 0), (0, 1.3, 0)), ((0, -1, -0.2), (0, 0.5, -0.8)), ((0, 0, -1), (0, 0.8, -1.02)), ((0, 0, 1), (0, 0.8, -0.35)), *sides(((1, 0, 0), (0.5, 0.85, -0.7)))]
    m.part("hips", "Bone.001", piece="body", share=0.4, error=0.004)
    m.add(facets(planes).round(0.04, 4), "graphite")
    planes = [((0, 1, -0.3), (0, 1.42, -1.1)), ((0, -1, -0.5), (0, 0.9, -1.1)), ((0, 0.12, -1), (0, 1.15, -1.46)), ((0, -0.8, -1), (0, 1.0, -1.43)), ((0, 0, 1), (0, 0, -0.98)),
              *sides(((1, 0, 0), (0.74, 1, 0)), ((1, 0, -1), (0.68, 1, -1.42)), ((1, 0.8, 0), (0.7, 1.34, 0)), ((1, -0.8, 0), (0.7, 0.98, 0)))]
    m.part("weight", "Bone.001", piece="body", share=1.1, error=0.0035)
    whole = facets(planes).round(0.04, 5)
    band = box(1.10, 0.17, 0.5, at=(0, 1.13, -1.55), corner=0.0)
    if is_fine():
        whole = whole - (box(1.16, 0.23, 0.6, at=(0, 1.13, -1.6)) - box(1.142, 0.212, 2, at=(0, 1.13, -1.5)) - facets(planes, -0.012))
    marks = [stripes("z", (0.01, 1.03), 6, 0.17, 0.2, -2, -1.2) & band & box(2, 2, 2, at=(1.01, 1, -1.5)), stripes("z", (-0.095 - 5 * 0.17, 1.03), 6, 0.17, 0.2, -2, -1.2, -1.0) & band & box(2, 2, 2, at=(-1.01, 1, -1.5))]
    m.add(whole - band, "cobalt")
    m.add((whole & band) - marks, "ivory")
    m.add([whole & one for one in marks], "ink")
    m.fine(lambda: bolts(whole, [(s * 0.60, y, -3) for s in (1, -1) for y in (0.99, 1.27)], (0, 0, 1), 0.02), "steel")
    m.part("handle", "Bone.001", True, piece="body", share=0.5)
    m.add(box(0.09, 0.06, 0.1, at=(0.3, 1.47, -1.26), corner=0.012), "gun")
    m.add(rod((0.0, 1.5, -1.26), (0.3, 1.5, -1.26), 0.024), "steel")
    m.lamp(box(0.05, 0.06, 0.05, at=(0.625, 1.13, -1.45)), 2.4, LINES)
    at = (0, 0.68, -1.2)
    m.part("tank", "FuelTank", piece="tank", share=0.9)
    m.add(lathe([(0, -0.5), (0.13, -0.5), (0.17, -0.48), (0.185, -0.44), (0.185, 0.44), (0.17, 0.48), (0.13, 0.5), (0, 0.5)], "x", 88, at), "ivory")
    m.add([lathe([(0.17, x - 0.03), (0.2, x - 0.03), (0.207, x - 0.02), (0.207, x + 0.02), (0.2, x + 0.03), (0.17, x + 0.03)], "x", 72, at) for x in (-0.32, 0.0, 0.32)], "gun")
    m.part("feed", "FuelTank", True, piece="tank", share=0.5)
    m.add(box(0.07, 0.3, 0.1, at=(0.32, 0.88, -1.12), corner=0.012), "gun")
    m.add(hose([(0.48, 0.68, -1.2), (0.6, 0.7, -1.18), (0.62, 0.84, -1.0), (0.5, 0.95, -0.8)], 0.037, 0.028, 0.01), "copper")


def _cannon(m):
    """Seven barrels around a shaft, that turn as they shoot."""
    y = 1.94
    m.part("base", "Body", piece="body", share=0.7)
    m.add(lathe([(0, 1.58), (0.44, 1.58), (0.44, 1.672), (0.425, 1.70), (0.4, 1.715), (0.3, 1.715), (0.3, 1.76), (0, 1.76)], "y", 96, (0, 0, -0.17)), "gun")
    m.add(lathe([(0.305, 1.70), (0.335, 1.70), (0.33, 1.735), (0.31, 1.735)], "y", 96, (0, 0, -0.17)), "copper")
    m.fine(lambda: screws((0, 1.715, -0.17), "y", 12, 0.38, 0.02), "steel")
    m.part("cheek", "Cannon-TrackTurret", True, piece="cannon", share=1.0)
    outline = [(1.72, -0.46), (1.72, 0.2), (1.86, 0.32), (2.02, 0.32), (2.12, 0.2), (2.14, -0.3), (2.02, -0.5)]
    side = plate(outline, 0.25, 0.355, "x", 0.02, 0.02, 0.012)
    if is_fine():
        side = side - line(outline, "x", 0.345, 0.6, 0.045, 0.009)
    m.add(side, "cobalt")
    m.fine(lambda: bolts(side, [(3, 1.755, -0.40), (3, 1.755, 0.12), (3, 2.09, -0.28)], (-1, 0, 0), 0.014), "steel")
    m.add(plate([(-0.3, 0.06), (0.17, 0.06), (0.17, 0.3), (-0.3, 0.3)], 2.09, 2.185, "y", 0.02, 0.016), "ivory")
    cap, band, make = hub((y, 0.1), 0.125, 0.33, 0.42, 6)
    m.add(cap, "steel")
    m.add(band, "copper")
    # What it is fed from, and the belt.
    m.part("feeder", "Cannon-TrackTurret", True, piece="cannon", share=0.7)
    m.add(box(0.24, 0.3, 0.34, at=(0.5, 1.9, -0.26), corner=0.02).round(0.016), "graphite")
    m.add(box(0.05, 0.10, 0.22, at=(0.605, 1.95, -0.26)).round(0.008), "ivory")
    m.part("motor", "Cannon_TrackElevation", piece="cannon", share=0.7)
    motor = lathe([(0, -0.52), (0.13, -0.52), (0.158, -0.508), (0.17, -0.48), (0.17, -0.3), (0.2, -0.295), (0.21, -0.28), (0.21, -0.06), (0, -0.06)], "z", 80, (0, y, 0))
    m.add(motor, "gun")
    m.fine(lambda: [ring(0.17, 0.010, "z", (0, y, z)) for z in np.arange(-0.46, -0.31, 0.034)], "copper")
    # What turns.
    m.part("magazine", "CannonAnimRecoil", piece="cannon", share=0.9)
    magazine = lathe([(0, -0.02), (0.2, -0.02), (0.218, -0.01), (0.227, 0.02), (0.227, 0.34), (0.218, 0.37), (0.2, 0.38), (0, 0.38)], "z", 98, (0, y, 0))
    start = 90 + 180 / 7
    m.add(magazine - [drum(0.052, 0.05, 0.31, "z", 24, (a, y + b, 0)) for a, b in around(7, 0.255, start)], "steel")
    barrel = lathe([(0, 0.36), (0.05, 0.36), (0.05, 0.62), (0.043, 0.64), (0.043, 1.62), (0, 1.62)], "z", 26)
    mouth = lathe([(0, 1.60), (0.043, 1.60), (0.056, 1.665), (0.056, 1.775), (0.050, 1.79), (0.037, 1.79), (0.034, 1.72), (0, 1.72)], "z", 26)
    m.part("barrels", "CannonAnimRecoil", piece="cannon", share=0.6)
    m.add([barrel.move(a, y + b) for a, b in around(7, 0.128, 90)], "gun")
    m.add([mouth.move(a, y + b) for a, b in around(7, 0.128, 90)], "burnt")
    m.add(drum(0.05, 0.3, 1.5, "z", 32, (0, y, 0)), "steel")
    m.part("clamps", "CannonAnimRecoil", piece="cannon", share=0.8)
    for z, paint in ((0.78, "ivory"), (1.14, "ivory"), (1.5, "cobalt")):
        m.add(lathe([(0, z - 0.037), (0.185, z - 0.037), (0.2, z - 0.028), (0.204, z - 0.015), (0.204, z + 0.015), (0.2, z + 0.028), (0.185, z + 0.037), (0, z + 0.037)], "z", 80, (0, y, 0)), paint)
        m.fine(lambda: [one.move(y=y) for one in screws((0, 0, z + 0.037), "z", 7, 0.062, 0.012)], "steel")
    for k, z in enumerate((0.46, 0.96, 1.32, 1.585)):
        m.lamp(lathe([(0.0, z - 0.03), (0.080, z - 0.03), (0.086, z - 0.02), (0.086, z + 0.02), (0.080, z + 0.03), (0.0, z + 0.03)], "z", 24, (0, y, 0)), LINE * 1.1, (k + 0.5) / 4.4)


def _arms(m):
    # The fender: broad, and as heavy as the rest of it.
    planes = [((0, 1, 0), (0, 1.5, 0)), ((0, 1, 1), (0, 1.43, 0.3)), ((0, 1, -1), (0, 1.43, -0.32)), ((0, 0, 1), (0, 1, 0.46)), ((0, 0, -1), (0, 1, -0.48)), ((1, 0.25, 0), (1.68, 1.2, 0)),
              ((-1, 0, 0), (0.99, 1, 0)), ((0.8, 1, 0), (1.56, 1.47, 0)), ((0, -1, 0), (0, 0.98, 0))]

    def fender(g=0.0):
        return facets(planes, g).round(0.04 + 0.5 * g, 5)
    m.part("fender", "L-Arm", True, piece="arm_l", share=1.0)
    m.add(fender(-0.012), "graphite")
    for low, high, paint in ((-0.62, -0.17, "cobalt"), (-0.13, 0.13, "ivory"), (0.17, 0.6, "cobalt")):
        region = [(low, 1.0), (high, 1.0), (high, 1.75), (low, 1.75)]
        plated = pad(fender, region, "y", 1.10, 1.8, 0.052, 0.02, 0.02)
        if paint == "ivory":
            bars = [prism([(-0.2, x), (0.2, x + 0.2), (0.2, x + 0.3), (-0.2, x + 0.1)], 0.9, 1.9, "y") for x in (0.80, 1.0, 1.2, 1.4, 1.6)]
            m.add(plated - bars, "ivory")
            m.add([one for one in (plated & bar for bar in bars) if not one.is_empty], "ink")
        else:
            if is_fine():
                plated = plated - (line(region, "y", 1.0, 1.9, 0.05, 0.009) - fender(0.040))
            m.add(plated, paint)
            z = (low + high) / 2
            far = 0.27 if z > 0 else -0.27
            m.fine(lambda: bolts(plated, [(1.06, 3, far), (1.48, 3, far)], (0, -1, 0), 0.015) + bolts(plated, [(3, 1.2, far * 1.35)], (-1, 0, 0), 0.015), "steel")
    for z in (0.15, -0.15):
        m.lamp(inlay(fender, box(0.72, 0.8, 0.028, at=(1.38, 1.45, z)), -0.01, 0.020), LINE, LINES)
    m.part("hub", "L-Arm", True, piece="arm_l", share=0.9)
    cap, band, make = hub(SHOULDER[1:], 0.27, 1.0, 1.72)
    m.add(cap, "gun")
    m.add(band, "copper")
    m.fine(make, "steel")
    # The arm is a cylinder, and its bar gets to the fist, as long as needed: see RamArms, that takes both to that line.
    way = np.array(HAND) - SHOULDER
    long = np.linalg.norm(way)
    basis = frame_of(way, (0, 0, 1))
    sleeve = lathe([(0, 0.1), (0.17, 0.1), (0.2, 0.115), (0.21, 0.15), (0.21, 0.46), (0.235, 0.475), (0.24, 0.49), (0.24, MOUTH - 0.02), (0.22, MOUTH), (0.185, MOUTH), (0.185, MOUTH - 0.05), (0, MOUTH - 0.05)], "y", 88)
    m.part("sleeve", "L-Arm", True, piece="arm_l", share=0.8)
    m.add(placed(sleeve, basis, SHOULDER), "gun")
    m.fine(lambda: [placed(ring(0.21, 0.011, "y", (0, t, 0)), basis, SHOULDER) for t in (0.20, 0.27, 0.34)], "steel")
    m.add(placed(lathe([(0.2, 0.495), (0.246, 0.495), (0.253, 0.505), (0.253, 0.555), (0.246, 0.565), (0.2, 0.565)], "y", 88), basis, SHOULDER), "cobalt")
    # Two pistons by its side, that go with it. Across, and to the front.
    side, front = np.array([1.0, 0.0, 0.0]), np.array([0.0, -way[2], way[1]]) / -long
    for across in (-0.23, 0.23):
        path = SHOULDER + side * across + front * 0.2
        m.add(tube([path + way / long * t for t in (0.12, 0.17, 0.56, 0.59)], [0.055, 0.066, 0.066, 0.052], 24), "gun")
        m.fine(lambda: [tube([path + way / long * t, path + way / long * (t + 0.03)], 0.072) for t in (0.30, 0.40)], "copper")
    for t in (0.2, 0.5):
        m.add(placed(box(0.5, 0.05, 0.16).round(0.012), np.column_stack([side, way / long, front]), SHOULDER + way / long * t + front * 0.2), "graphite")
    m.add(hose([(1.02, 0.96, -0.3), (0.98, 0.74, -0.26), (1.0, 0.56, -0.02), (1.1, 0.56, 0.2)], 0.041, 0.032, 0.011), "rubber")
    # Its bone only grows along itself, so at rest the bar leans as it does, from the fist.
    lean = rotation("x", np.degrees(np.arctan2(way[2], -way[1]) - np.arctan2(BAR_WAY[2], -BAR_WAY[1])))

    def at_bar(t, off=(0.0, 0.0, 0.0)):
        return np.array(HAND) + lean @ (np.asarray(off) + way / long * (t - long))
    m.part("bar", "L-PistonArm2b", True, piece="arm_l", share=0.6)
    m.add(tube([at_bar(BAR_START), at_bar(BAR_START + 0.345), at_bar(BAR_START + 0.36), at_bar(BAR_START + 0.375)], [0.168, 0.168, 0.164, 0.150], 48), "copper")
    m.add(rod(at_bar(BAR_START + 0.3), at_bar(long), 0.128, 44), "steel")
    m.add([rod(at_bar(BAR_START, side * across + front * 0.2), at_bar(long, side * across + front * 0.2), 0.036, 18) for across in (-0.23, 0.23)], "steel")
    # The heel of the fist: what holds the ram, down to the floor.
    planes_of_fist = [((0, 1, 0), (0, 0.5, 0)), ((0, -1, 0), (0, 0.02, 0)), ((0, 0, 1), (0, 0, 0.82)), ((0, 0.5, -1), (0, 0.25, 0.32)), ((1, 0.2, 0), (1.56, 0.25, 0)), ((-1, 0.2, 0), (0.96, 0.25, 0))]

    def fist(g=0.0):
        return facets(planes_of_fist, g).round(0.035 + 0.5 * g, 4)
    m.part("fist", "L-Hand", True, piece="arm_l", share=0.8)
    m.add(fist(), "graphite")
    plated = _armour(fist, [(0.14, 0.43), (0.40, 0.43), (0.40, 0.73), (0.14, 0.73)], "x", 1.3, 1.9, 0.042, 0.04)
    m.add(plated, "cobalt")
    m.fine(lambda: bolts(plated, [(3, 0.27, z) for z in (0.50, 0.66)], (-1, 0, 0), 0.018), "steel")
    # Two spurs that hold the floor behind it.
    m.add([plate([(0.3, 0.42), (0.24, 0.3), (0.02, 0.1), (0.0, 0.18), (0.06, 0.44)], x, x + 0.1, "x", 0.012, 0.012, 0.012) for x in (1.03, 1.39)], "steel")


OUTER = [(0.92, 0.2), (1.62, 0.2), (1.68, 0.3), (1.68, 1.42), (1.5, 1.7), (1.16, 1.7), (0.85, 1.36), (0.85, 0.3)]


def _rams(m):
    """Its fists: a wall of armour each, with a face to break stone and teeth below. The weight behind it goes up as
    it gets ready, and comes down with the blow."""
    def flat(low, high, by=1.0, corner=0.02):
        return prism(grown(OUTER, by), low, high, "z", corner)
    m.part("ram", "L-Shield", True, piece="shield_l", share=1.2, error=0.0026)
    m.add(flat(0.86, 0.95, 0.995), "graphite")
    rim = plate(OUTER, 0.925, 1.065, "z", 0.035, 0.026, 0.012) - flat(0.8, 1.3, 0.875)
    m.add(rim, "ivory")
    m.fine(lambda: bolts(rim, along(grown(OUTER, 0.937), 0.2), (0, 0, -1), 0.017), "steel")
    m.lamp((flat(0.93, 1.012, 0.885) - flat(0.8, 1.4, 0.825)) & box(4, 0.98, 4, at=(0, 0.86, 1)), LINE, LINES)
    # Its face: above, a plate with the marks of danger of any machine; in the middle, the one that breaks.
    inner = grown(OUTER, 0.815)
    whole = plate(inner, 0.94, 1.082, "z", 0.025, 0.022)
    if is_fine():
        whole = whole - line(inner, "z", 1.070, 1.3, 0.042, 0.009)
    top, low = whole & box(3, 0.6, 3, at=(0, 1.5, 1)), whole & box(3, 0.4, 3, at=(0, 0.3, 1))
    panel = box(0.29, 0.39, 1, at=(1.262, 1.347, 1.0), corner=0.02)
    marks = [prism(grown(OUTER, 0.74), 0.9, 1.3) & box(3, 0.6, 3, at=(0, 1.548, 1)) & stripes("z", (0.60, 1.20), 6, 0.23, 0.5, 0.9, 1.3) - panel]
    m.add(top - marks - panel, "ivory")
    m.add([top & one for one in marks] + [top & panel], "ink")
    m.add(low, "cobalt")
    m.fine(lambda: bolts(low, [(x, 0.432, 3) for x in (1.04, 1.265, 1.49)], (0, 0, -1), 0.017), "steel")
    m.part("die", "L-Shield", True, piece="shield_l", share=1.0)
    m.add(box(0.62, 0.62, 0.22, at=(1.265, 0.85, 1.02)).round(0.02), "gun")
    m.add([_stud(1.265 + 0.185 * i, 0.85 + 0.185 * j, 0.084, 0.038) for i in (-1, 0, 1) for j in (-1, 0, 1)], "steel")
    # Teeth, along the lower edge.
    tooth = plate([(0.26, 0.9), (0.26, 1.08), (0.12, 1.2), (0.03, 1.24), (0.05, 1.12), (0.1, 0.92)], 0.9, 1.04, "x", 0.012, 0.016, 0.016)
    m.add([tooth.move(x) for x in (0.0, 0.195, 0.39, 0.585)], "steel")
    # How far it has got, on the front: bars that light up one after the other.
    for k in range(5):
        m.lamp(box(0.21, 0.044, 0.04, at=(1.262, 1.215 + 0.066 * k, 1.073)), LINE * 1.2, (k + 0.5) / 5.4)
    # The rails of the weight, and the weight.
    m.part("rails", "L-Shield", True, piece="shield_l", share=0.6)
    m.add([box(0.06, 1.3, 0.16, at=(x, 1.04, 0.8), corner=0.012) for x in (0.99, 1.53)], "gun")
    m.add(box(0.62, 0.08, 0.2, at=(1.26, 0.44, 0.78)).round(0.014), "cobalt")
    m.add(rod((1.26, 0.46, 0.7), (1.26, 1.1, 0.7), 0.05), "steel")
    m.part("hammer", "L-Shield", True, piece="shield_l", limb=HAMMER, share=0.8)
    planes = [((0, 1, 0), (0, 1.62, 0)), ((0, -1, 0), (0, 1.02, 0)), ((0, 0, 1), (0, 0, 0.855)), ((0, 0.25, -1), (0, 1.3, 0.56)), ((1, 0, 0), (1.485, 0, 0)), ((-1, 0, 0), (1.035, 0, 0)), ((0, 1, -1), (0, 1.6, 0.62))]
    weight = facets(planes).round(0.025, 4)
    if is_fine():
        weight = weight - [slab(lambda g: facets(planes, g), "y", y, 0.012, 0.012) for y in (1.12, 1.40)]
    band = box(1, 0.10, 1, at=(1.26, 1.5, 0.6))
    m.add(weight - band, "ivory")
    m.add(weight & band, "cobalt")
    m.add(box(0.3, 0.07, 0.05, at=(1.26, 1.64, 0.76), corner=0.01), "gun")


def _stud(x, y, wide, narrow):
    """A blunt point of steel, to break stone."""
    return hull([(x + a * wide, y + b * wide, z) for a in (1, -1) for b in (1, -1) for z in (1.10, 1.152)] + [(x + a * narrow, y + b * narrow, 1.2) for a in (1, -1) for b in (1, -1)])


def _legs(m):
    m.part("knee", "L-Leg", True, piece="leg_l", share=0.8)
    cap, band, make = hub(KNEE[1:], 0.23, 0.46, 1.0)
    m.add(cap, "gun")
    m.add(band, "copper")
    m.fine(make, "steel")
    m.part("thigh", "L-Leg", True, piece="leg_l", share=0.8)
    outline = [(0.98, -0.72), (0.92, -1.12), (0.66, -1.42), (0.5, -1.36), (0.52, -1.0), (0.66, -0.68)]
    thigh = plate(outline, 0.5, 0.86, "x", 0.03, 0.03, 0.03)
    m.add(thigh, "graphite")
    m.part("shin", "L-LowerLeg", True, piece="leg_l", share=0.7)
    m.add(plate([(0.72, -1.14), (0.62, -1.02), (0.3, -1.2), (0.3, -1.48), (0.62, -1.44)], 0.54, 0.8, "x", 0.02, 0.018, 0.018), "gun")
    # Each stands on a short crawler track, that rocks on its axle as it walks.
    y, z = 0.27, -1.32
    loop = [(y + r * np.sin(t), z + c + r * np.cos(t)) for c, r, start, turn, count in ((0.2, 0.24, -90, 150, 9), (0.05, 0.25, 60, 40, 3), (-0.24, 0.22, 90, 180, 9)) for t in np.radians(np.linspace(start, start + turn, count))]
    m.part("track", "L-RearFoot", True, piece="leg_l", share=0.6, error=0.004)
    m.add(plate(loop, 0.4, 0.95, "x", 0.0, 0.02, 0.02) - prism(grown(loop, 0.8), 0.3, 1.1, "x"), "rubber")
    path = np.asarray(loop + loop[:1])
    steps = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))])
    spots = np.linspace(0, steps[-1], 19, endpoint=False)

    def on_loop(t):
        return np.column_stack([np.interp(t % steps[-1], steps, path[:, k]) for k in (0, 1)])
    m.add([box(0.57, 0.05, 0.07).turn("x", -np.degrees(np.arctan2(way[0], way[1]))).move(0.675, *spot) for spot, way in zip(on_loop(spots), on_loop(spots + 0.02) - on_loop(spots))], "graphite")
    m.part("wheels", "L-RearFoot", True, piece="leg_l", share=0.8)
    m.add(prism(grown(loop, 0.62), 0.42, 0.93, "x"), "gun")
    for at, r in ((-1.12, 0.15), (-1.55, 0.14)):
        m.add(lathe([(0, 0.385), (r - 0.03, 0.385), (r, 0.4), (r, 0.95), (r - 0.008, 0.962), (r - 0.03, 0.968), (r * 0.82, 0.968), (r * 0.76, 0.952), (r * 0.46, 0.952), (r * 0.42, 0.968), (0, 0.968)], "x", 64, (0, y, at)), "steel")
        m.fine(lambda: screws((0.968, y, at), "x", 5, r * 0.28, 0.013), "copper")
    m.part("fender_of_track", "L-RearFoot", True, piece="leg_l", share=0.9)
    cover = prism([(0.5, -1.62), (0.6, -1.5), (0.62, -1.18), (0.52, -1.02), (0.47, -1.02), (0.56, -1.2), (0.54, -1.48), (0.45, -1.62)], 0.38, 0.99, "x").round(0.012)
    bars = [prism([(-1.7, x), (-0.9, x + 0.6), (-0.9, x + 0.68), (-1.7, x + 0.08)], 0.3, 0.9, "y") & box(0.7, 1, 0.24, at=(0.68, 0.6, -1.34)) for x in (-0.02, 0.14, 0.30, 0.46)]
    m.add(cover - bars, "ivory")
    m.add([cover & one for one in bars if not (cover & one).is_empty], "ink")
    m.add(rod((0.5, 0.6, -1.33), (0.84, 0.6, -1.33), 0.08), "gun")
    m.part("guard", "L-RearLegGuard", True, piece="leg_l", share=1.0)
    outline = [(1.0, -1.36), (0.9, -1.28), (0.44, -1.5), (0.42, -1.6), (0.66, -1.7), (0.92, -1.56)]
    guard = plate(outline, 0.46, 0.9, "x", 0.025, 0.026, 0.026)
    m.add(guard, "cobalt")
    m.fine(lambda: bolts(guard, [(3, 0.90, -1.41), (3, 0.54, -1.57)], (-1, 0, 0), 0.02), "steel")
    m.part("struts", "L-Leg", True, piece="leg_l", share=0.4)
    m.add([rod((x, 0.88, -1.0), (x, 0.68, -1.24), 0.05) for x in (0.47, 0.89)], "gun")
    m.part("rods", "L-LowerLeg", True, piece="leg_l", share=0.4)
    m.add([rod((x, 0.7, -1.215), (x, 0.4, -1.36), 0.03) for x in (0.47, 0.89)], "steel")


def _tears(m):
    """Where its pieces come apart."""
    wires = ("ivory", "copper", "cobalt", "rubber", "scarlet")
    tears(m, "tear", [("cannon", (0.0, 1.72, -0.17), ("x", 180.0)), ("body", (0.0, 1.70, -0.17), ("x", 0.0)), ("tank", (0.0, 0.70, -1.02), ("x", 90.0)),
                      ("shield_l", (1.26, 0.72, 0.78), ("x", -90.0)), ("shield_r", (-1.26, 0.72, 0.78), ("x", -90.0))], 0.18, wires)
    tears(m, "joint_tear", [("arm_l", (0.99, 1.03, 0.0), ("z", 90.0)), ("arm_r", (-0.99, 1.03, 0.0), ("z", -90.0)), ("body", (0.98, 1.03, 0.0), ("z", -90.0)), ("body", (-0.98, 1.03, 0.0), ("z", 90.0)),
                            ("leg_l", (0.5, 0.78, -0.83), ("z", 90.0)), ("leg_r", (-0.5, 0.78, -0.83), ("z", -90.0))], 0.16, wires, seed=8)
