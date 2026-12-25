"""VEGA-7, in the pose in which its skeleton was bound: it looks to +z, its left is +x and its arms are open.

What moves inside, its hands and its tubes, are those of the robot of the Godot TPS demo. All that covers it, its
head and its boots are made here. The lights of its body go out from the feet up as it loses health: the
order of each one says when, from 0 to 1."""
import numpy as np

from .machine import Machine
from .solid import ball, box, drum, facets, groove, inlay, lathe, plate, ring, skin

#: The bones whose old parts stay as they were.
KEPT = ["upper_arm.*", "forearm.*", "hand.*", "palm.*", "palm.01.*", "palm.02.*", "palm.03.*", "thumb.01.*", "thumb.02.*",
        "thumb.03.*", "f_index.01.*", "f_index.02.*", "f_index.03.*", "f_middle.01.*", "f_middle.02.*", "f_middle.03.*",
        "f_ring.01.*", "f_ring.02.*", "f_ring.03.*", "SPiston-a1.*", "SPiston-c2.*", "SPiston-b2.*", "SPiston-b1.*",
        "SPiston-a2.*", "SPiston-c1.*", "shoulder.*", "spine1", "spine2", "abdocable.*", "neck", "thigh.*", "knee.*"]
#: The orders of what does not tell the health: what is always lit, and the eyes, that add how high each point is.
ALWAYS, EYE = 1.5, 2.5
#: How bright the main lines are, and the thin ones.
LINE, FINE = 3.0, 2.2


def build(coarse=1.0):
    m = Machine(coarse)
    _head(m)
    _chest(m)
    _pack(m)
    _shoulders(m)
    _arms(m)
    _hips(m)
    _legs(m)
    return m


def _sided(*planes):
    """Those planes on both sides."""
    return [((s * n[0], n[1], n[2]), (s * at[0], at[1], at[2])) for n, at in planes for s in (1, -1)]


def _head(m):
    bone = "head.001"
    # A pebble with faces, wider than tall, as the barrel that it was.
    helmet = facets([((0, 1, 0), (0, 1.905, 0)), ((0, -1, 0), (0, 1.525, 0)), ((0, 0.12, 1), (0, 1.75, 0.205)),
                     ((0, 0.85, 1), (0, 1.865, 0.15)), ((0, -0.8, 1), (0, 1.58, 0.15)), ((0, 0, -1), (0, 1.72, -0.165)),
                     ((0, 0.9, -1), (0, 1.865, -0.1)), ((0, -0.9, -1), (0, 1.575, -0.1))]
                    + _sided(((1, 0.1, 0.12), (0.275, 1.72, 0)), ((1, 1.1, 0.0), (0.225, 1.875, 0)),
                             ((1, -0.9, 0.1), (0.225, 1.56, 0)), ((1, 0, 0.8), (0.235, 1.72, 0.165))),
                    0.045, [-0.31, 1.5, -0.2], [0.31, 1.93, 0.24])
    # Its face is a mask with two windows, and not a screen: the crest comes down between them as the nose of a helmet.
    window = plate([(0.045, 1.655), (0.045, 1.835), (0.225, 1.85), (0.27, 1.775), (0.2, 1.66), (0.1, 1.628)], 0.05, 0.4, corner=0.018).both()
    jaw = plate([(-0.105, 1.4), (0.105, 1.4), (0.13, 1.575), (0.095, 1.612), (-0.095, 1.612), (-0.13, 1.575)], 0.0, 0.4, corner=0.01)
    seam = box(2.0, 2.0, 0.4, at=(0, 1.7, -0.235))
    crest = plate([(-0.03, 1.66), (0.03, 1.66), (0.05, 1.86), (0.05, 2.1), (-0.05, 2.1), (-0.05, 1.86)], -0.12, 0.4, corner=0.006)
    m.add(groove(helmet, seam, 0.008, 0.012).cut(window, 0.005).cut(crest.grow(0.003)).cut(jaw.grow(0.003)), bone, "white", cell=0.0035)
    m.add(helmet.grow(-0.011), bone, "rubber", cell=0.008, error=0.002)
    m.add(helmet.grow(-0.007) & window.grow(-0.002), bone, "glass", error=0.0004)
    m.add(skin(helmet.grow(0.009), crest, 0.0, 0.016), bone, "blue", cell=0.003)
    m.add(skin(helmet.grow(0.009), box(0.022, 0.6, 0.2, 0.0, at=(0, 2.0, 0.0))), bone, "neon", cell=0.003, glow=FINE, order=0.98)
    m.add(skin(helmet, jaw, 0.004, 0.012), bone, "graphite", cell=0.003)
    for x in (-0.05, 0.0, 0.05):
        m.add(skin(helmet, plate([(x - 0.014, 1.54), (x + 0.014, 1.54), (x + 0.014, 1.59), (x - 0.014, 1.59)], 0.0, 0.4, corner=0.006), 0.007, 0.0),
              bone, "rubber", cell=0.003)
    for x in (-0.115, 0.115):
        eye = plate([(x - 0.03, 1.695), (x + 0.03, 1.695), (x + 0.03, 1.805), (x - 0.03, 1.805)], 0.1, 0.4, corner=0.016)
        m.add(skin(helmet.grow(-0.007), eye, 0.003, 0.004), bone, "neon", cell=0.003, glow=4.2, order=lambda p: EYE + (p[:, 1] - 1.75) / 0.055 * 0.4)
    # The drums at its ears.
    ear = lathe([(0, 0.255), (0.128, 0.255), (0.128, 0.292), (0.112, 0.318), (0.0, 0.318)], "x", 0.007)
    cap = lathe([(0, 0.3), (0.088, 0.3), (0.088, 0.33), (0.068, 0.343), (0, 0.343)], "x", 0.006)
    bar = box(0.02, 0.03, 0.12, 0.006, at=(0.345, 0, 0)).turn("x", 35)
    for solid, paint, more in ((ear, "graphite", {}), (cap, "white", {}), (bar, "blue", {}),
                               (ring(0.099, 0.0065, 0.3185, "x"), "neon", {"glow": LINE, "order": 0.95, "cell": 0.003})):
        for one in (solid, solid.mirror()):
            m.add(one.move(y=1.72, z=0.005), bone, paint, **more)
    # An aerial, only on its left: it works alone, far from everybody.
    m.add(plate([(1.78, -0.02), (1.84, 0.015), (2.075, -0.105), (2.085, -0.135), (1.8, -0.075)], 0.296, 0.311, 0.004, 0.006, "x"),
          bone, "graphite", cell=0.003)
    m.add(ball(0.014, at=(0.3035, 2.075, -0.122)), bone, "neon", cell=0.003, glow=LINE, order=0.96)
    # Behind: a line from ear to ear that goes down in the middle, and two vents.
    under = plate([(-0.4, 1.3), (0.4, 1.3), (0.4, 1.715), (0.1, 1.715), (0.055, 1.655), (-0.055, 1.655), (-0.1, 1.715), (-0.4, 1.715)], -0.4, -0.05)
    m.add(inlay(helmet, under, 0.02, 0.005, 0.0025) & box(0.6, 0.6, 0.3, at=(0, 1.7, -0.2)), bone, "neon", glow=LINE, order=0.9)
    for y in (1.795, 1.76):
        m.add(box(0.17, 0.016, 0.03, 0.005, at=(0, y, -0.163)), bone, "graphite", cell=0.003)


def _chest(m):
    bone = "chest"
    body = facets([((0, 1, -0.12), (0, 1.49, 0)), ((0, 0.75, 1), (0, 1.46, 0.13)), ((0, -0.18, 1), (0, 1.34, 0.185)), ((0, -1.1, 1), (0, 1.17, 0.13)),
                   ((0, -1, 0), (0, 1.1, 0)), ((0, 0, -1), (0, 1.3, -0.15)), ((0, 0.8, -1), (0, 1.46, -0.12)), ((0, -0.7, -1), (0, 1.15, -0.12))]
                  + _sided(((1, -0.42, 0), (0.225, 1.3, 0)), ((1, 1, 0), (0.2, 1.465, 0)), ((1, -0.1, 0.9), (0.17, 1.34, 0.145)),
                           ((1, -0.2, -0.9), (0.19, 1.34, -0.11))),
                  0.022, [-0.32, 1.06, -0.2], [0.32, 1.53, 0.23])
    body = body.cut(ball(0.128, at=(0.235, 1.345, -0.045)).both(), 0.012).cut(drum(0.1, 1.4, 1.7).move(z=-0.02), 0.012)
    # The panels: a breastplate that ends in a point, and what is under it.
    breast = plate([(-0.4, 1.6), (-0.4, 1.33), (-0.17, 1.235), (0, 1.17), (0.17, 1.235), (0.4, 1.33), (0.4, 1.6)], -0.02, 0.5)
    flank = box(0.8, 0.28, 0.48, at=(0, 1.14, -0.26))
    m.add(groove(groove(body, breast, 0.012, 0.014), flank, 0.008, 0.012), bone, "white")
    m.add(body.grow(-0.012), bone, "rubber", cell=0.008, error=0.002)
    belly = plate([(-0.115, 1.115), (0.115, 1.115), (0.155, 1.218), (0, 1.153), (-0.155, 1.218)], 0.0, 0.5, corner=0.004)
    m.add(body.grow(0.003).cut(body.grow(-0.008)) & belly, bone, "blue", cell=0.003)
    # The light of its heart, and two lines that go from it to the shoulders.
    heart = [(0, 1.29), (0.046, 1.332), (0.032, 1.392), (-0.032, 1.392), (-0.046, 1.332)]
    m.add(plate(heart, 0.1, 0.194, 0.006, 0.006).grow(0.013).cut(plate(heart, 0.18, 0.4, 0, 0.006)), bone, "graphite", cell=0.003)
    m.add(plate(heart, 0.15, 0.198, 0.005, 0.006).grow(-0.002), bone, "neon", cell=0.003, glow=LINE, order=0.99)
    m.add(skin(body, plate([(0.066, 1.372), (0.13, 1.418), (0.3, 1.418), (0.3, 1.433), (0.125, 1.433), (0.058, 1.386)], 0.05, 0.4).both()),
          bone, "neon", cell=0.003, glow=FINE, order=0.7)
    m.add(lathe([(0.082, 1.455), (0.112, 1.455), (0.106, 1.5), (0.086, 1.505)], "y", 0.005).move(z=-0.02), bone, "graphite")
    for x in (0.0, 0.034, 0.068):
        m.add(box(0.018, 0.012, 0.09, 0.004, at=(0.135 + x, 1.292 - x * 0.35, 0.155 - x * 0.75)).both(), bone, "graphite", cell=0.003)


def _pack(m):
    """On its back, the most seen of all: a disc with a ring of light, between two tanks and two short fins."""
    bone, height = "boosterpack", 1.315
    body = facets([((0, 0, -1), (0, 1.3, -0.262)), ((0, 1, -0.55), (0, 1.462, -0.2)), ((0, -1, -0.6), (0, 1.135, -0.2)), ((0, 0, 1), (0, 1.3, -0.1))]
                  + _sided(((1, 0.12, -0.55), (0.128, 1.3, -0.215)), ((0.8, 1, -0.2), (0.11, 1.42, -0.2))),
                  0.014, [-0.26, 1.04, -0.29], [0.26, 1.56, -0.08])
    low = box(0.6, 0.195, 0.6, at=(0, 1.0975, -0.25))
    m.add(groove(body, low, 0.008, 0.01).cut(drum(0.094, -0.4, -0.249, axis="z").move(y=height), 0.005), bone, "white")
    m.add(body.grow(-0.01).cut(drum(0.094, -0.4, -0.249, axis="z").move(y=height)), bone, "rubber", cell=0.007, error=0.0015)
    m.add(lathe([(0.084, -0.285), (0.105, -0.279), (0.108, -0.255), (0.084, -0.25)], "z", 0.004).move(y=height), bone, "graphite", cell=0.003)
    m.add(drum(0.088, -0.262, -0.24, 0.002, "z").move(y=height), bone, "glass", cell=0.003)
    # The ring empties as a clock does, from the top: what is left of its health.
    def left(p):
        return 0.02 + 0.93 * (np.arctan2(p[:, 0], height - p[:, 1]) / (2.0 * np.pi) + 0.5)
    m.add(ring(0.064, 0.0125, -0.263, "z").move(y=height) - box(0.01, 0.09, 0.2, at=(0, height + 0.065, -0.26)),
          bone, "neon", cell=0.003, glow=LINE, order=left)
    m.add(lathe([(0.0, -0.29), (0.022, -0.286), (0.036, -0.262), (0.036, -0.25), (0, -0.25)], "z", 0.004).move(y=height), bone, "steel", cell=0.003)

    def tank(solid):
        return solid.turn("z", 9).turn("x", 4).move(0.172, 1.3, -0.19).both()
    m.add(tank(lathe([(0, -0.15), (0.04, -0.15), (0.055, -0.13), (0.055, 0.12), (0.034, 0.155), (0, 0.155)], "y", 0.01)), bone, "white")
    m.add(tank(lathe([(0.03, -0.095), (0.06, -0.095), (0.06, -0.07), (0.03, -0.07)], "y", 0.004)), bone, "blue", cell=0.003)
    m.add(tank(lathe([(0.03, 0.075), (0.06, 0.075), (0.06, 0.1), (0.03, 0.1)], "y", 0.004)), bone, "graphite", cell=0.003)
    m.add(tank(lathe([(0.026, -0.2), (0.046, -0.2), (0.034, -0.14), (0.02, -0.14)], "y", 0.003)), bone, "gun", cell=0.003)
    m.add(tank(drum(0.027, -0.186, -0.178)), bone, "neon", cell=0.003, glow=2.4, order=ALWAYS)

    def fin(solid):
        return solid.turn("z", -30, (0, 1.4, 0)).move(x=0.115).both()
    m.add(fin(plate([(1.4, -0.15), (1.405, -0.25), (1.585, -0.31), (1.6, -0.285), (1.5, -0.145)], -0.013, 0.013, 0.006, 0.01, "x")),
          bone, "white", cell=0.003)
    m.add(fin(plate([(1.43, -0.262), (1.58, -0.312), (1.588, -0.296), (1.43, -0.243)], -0.0155, 0.0155, 0.003, 0.004, "x")),
          bone, "neon", cell=0.003, glow=LINE, order=0.85)


def _shoulders(m):
    bone = "shoulderpad-adjust.*"
    pad = facets([((0.32, 1, 0), (0.28, 1.545, -0.045)), ((1, 0.55, 0), (0.44, 1.46, -0.045)), ((1, -0.35, 0), (0.455, 1.4, -0.045)),
                  ((-1, 0.75, 0), (0.17, 1.5, -0.045)), ((-1, -0.1, 0), (0.158, 1.42, 0)), ((0, 0.3, 1), (0.3, 1.45, 0.105)), ((0, 0.3, -1), (0.3, 1.45, -0.195)),
                  ((0.2, 1, 0.9), (0.3, 1.52, 0.05)), ((0.2, 1, -0.9), (0.3, 1.52, -0.14)), ((0.9, 0.2, 1), (0.42, 1.44, 0.07)), ((0.9, 0.2, -1), (0.42, 1.44, -0.16)),
                  ((0, -1, 0), (0.3, 1.335, 0))],
                 0.016, [0.13, 1.31, -0.23], [0.49, 1.58, 0.14])
    hole = plate([(1.2, -0.155), (1.2, 0.065), (1.38, 0.065), (1.445, 0.015), (1.445, -0.105), (1.38, -0.155)], 0.0, 0.9, 0, 0.02, "x")
    band = box(1.8, 0.405, 1.0, at=(0.0, 1.2025, 0.0))
    stripe = box(0.065, 1.0, 1.0, at=(0.2675, 1.5, 0.0))
    shell = pad.cut(hole, 0.008)
    slot = inlay(pad, band, 0.024, 0.012, 0.01)
    m.pair(groove(shell, stripe, 0.007, 0.01).cut(slot).cut(stripe.grow(-0.003)), bone, "white")
    m.pair((shell & stripe.grow(-0.005)).grow(0.002).cut(hole.grow(0.004)).cut(slot), bone, "blue")
    m.pair(shell.grow(-0.008).cut(hole), bone, "rubber", cell=0.007, error=0.0015)
    m.pair(inlay(pad, band, 0.02, 0.009, 0.0015).cut(hole.grow(0.008)) & box(0.6, 0.5, 0.5, at=(0.5, 1.4, -0.045)),
           bone, "neon", cell=0.003, glow=LINE, order=0.75)
    # Its number, on the left one.
    seven = plate([(-0.095, 0.336), (0.005, 0.336), (0.005, 0.356), (-0.052, 0.4), (-0.066, 0.384), (-0.03, 0.356), (-0.095, 0.356)], 1.4, 1.7, axis="y")
    m.add(skin(pad, seven), "shoulderpad-adjust.L", "graphite", cell=0.003)


def _arms(m):
    """The left one has its armour. The right one is bare: the glove goes there."""
    bone, y, z = "forearm.L.003", 1.35, -0.045
    half, wide = 0.135, 0.128
    across = [(y - half, z - wide * 0.45), (y - half, z + wide * 0.45), (y - half * 0.2, z + wide), (y + half * 0.75, z + wide * 0.62), (y + half, z),
              (y + half * 0.75, z - wide * 0.62), (y - half * 0.2, z - wide)]

    def taper(p):
        k = 0.72 + 0.28 * np.clip((p[:, 0] - 0.4) / 0.24, 0, 1) ** 0.8 - 0.12 * np.clip((p[:, 0] - 0.7) / 0.08, 0, 1)
        return np.column_stack([p[:, 0], (p[:, 1] - y) / k + y, (p[:, 2] - z) / k + z])
    inner = drum(0.078, 0.3, 0.9, axis="x").move(y=y, z=z)
    bracer = plate(across, 0.4, 0.775, 0.016, 0.016, "x").bend(taper).cut(inner)
    cuff = box(0.69, 1.0, 1.0, at=(0.345, 1.35, 0))
    lid = plate([(-0.085, 0.47), (-0.105, 0.665), (0.015, 0.665), (-0.005, 0.47)], 1.38, 1.6, 0, 0.012, "y")
    well = lid.grow(-0.004) & bracer.grow(0.01).cut(bracer.grow(-0.006))
    m.add(groove(groove(bracer, cuff, 0.009, 0.012), lid, 0.008, 0.009).cut(well), bone, "white")
    m.add(bracer.grow(-0.01), bone, "rubber", cell=0.008, error=0.0015)
    m.add(bracer.grow(-0.003).cut(bracer.grow(-0.012)) & lid.grow(-0.006), bone, "blue", cell=0.003)
    lines = box(0.2, 0.018, 1.0, 0.0, at=(0.565, 1.372, z))
    m.add(skin(bracer, lines), bone, "neon", cell=0.003, glow=LINE, order=0.6)
    m.add(lathe([(0.07, 0.765), (0.102, 0.765), (0.102, 0.79), (0.07, 0.79)], "x", 0.005).move(y=y, z=z), bone, "graphite")
    bone = "forearm.R.003"
    m.add(lathe([(0, -0.775), (0.062, -0.775), (0.074, -0.75), (0.074, -0.43), (0.058, -0.4), (0, -0.4)], "x", 0.008).move(y=y, z=z), bone, "graphite")
    for x in (-0.72, -0.6, -0.48):
        m.add(lathe([(0.05, x - 0.02), (0.083, x - 0.02), (0.083, x + 0.02), (0.05, x + 0.02)], "x", 0.005).move(y=y, z=z), bone, "pearl")
    m.pair(facets([((0, 1, 0), (0, 1.432, 0)), ((1, 0.8, 0), (0.885, 1.41, 0)), ((-1, 0.8, 0), (0.785, 1.41, 0)), ((0, 0.8, 1), (0.8, 1.41, 0.02)),
                   ((0, 0.8, -1), (0.8, 1.41, -0.115)), ((0, -1, 0), (0, 1.395, 0))], 0.008, [0.75, 1.38, -0.15], [0.93, 1.45, 0.06]),
           "palm.*.001", "white", cell=0.003)


def _hips(m):
    bone = "hips"
    body = facets([((0, 1, 0), (0, 1.0, 0)), ((0, -0.35, 1), (0, 0.93, 0.125)), ((0, -1, 0.5), (0, 0.79, 0.05)), ((0, -0.4, -1), (0, 0.93, -0.125)),
                   ((0, -1, -0.5), (0, 0.79, -0.05))]
                  + _sided(((1, 0.2, 0), (0.165, 0.94, 0)), ((1, -1.15, 0), (0.13, 0.87, 0)), ((1, 0, 0.8), (0.13, 0.93, 0.085)), ((1, 0, -0.8), (0.13, 0.93, -0.085))),
                  0.015, [-0.2, 0.74, -0.16], [0.2, 1.02, 0.16])
    belt = box(0.8, 0.255, 1.0, at=(0, 1.0725, 0))
    m.add(groove(body, belt, 0.008, 0.01).cut(belt), bone, "graphite")
    m.add((body & belt).grow(0.006), bone, "white")
    m.add(body.grow(-0.012), bone, "rubber", cell=0.008, error=0.002)
    m.add(skin(body, plate([(-0.035, 0.83), (0.035, 0.83), (0.075, 0.93), (-0.075, 0.93)], 0.0, 0.4, corner=0.006), 0.012), bone, "white", cell=0.003)
    # Its tools: it has mended this place all its life.
    for angle in (150.0, 205.0):
        m.add((box(0.085, 0.085, 0.045, 0.01, at=(0, 0.925, 0.163)) | box(0.05, 0.02, 0.05, 0.005, at=(0, 0.945, 0.165))).turn("y", angle),
              bone, "blue", cell=0.003)
        m.add(box(0.06, 0.012, 0.006, 0.002, at=(0, 0.905, 0.187)).turn("y", angle), bone, "steel", cell=0.003)
    m.add(drum(0.045, 0.15, 0.178, 0.006, "x").move(y=0.895).both(), bone, "graphite", cell=0.003)
    m.add(drum(0.03, 0.17, 0.186, 0.004, "x").move(y=0.895).both(), bone, "steel", cell=0.003)


def _legs(m):
    middle = 0.118
    m.pair(facets([((1, 0.1, 0), (0.212, 0.75, 0.02)), ((-1, 0, 0), (0.165, 0.75, 0)), ((0, 1, 0), (0.2, 0.875, 0)), ((0, -1, 0), (0.2, 0.61, 0)),
                   ((0.4, 0.15, 1), (0.2, 0.76, 0.098)), ((0.4, 0.15, -1), (0.2, 0.76, -0.058)), ((0.3, 1, 1), (0.2, 0.85, 0.07)), ((0.3, -1, 1), (0.2, 0.64, 0.07)),
                   ((0.3, 1, -1), (0.2, 0.85, -0.03)), ((0.3, -1, -1), (0.2, 0.64, -0.03))], 0.012, [0.14, 0.58, -0.1], [0.25, 0.9, 0.14]),
           "thigh.*", "white")
    m.pair(facets([((0, 0.05, 1), (middle, 0.76, 0.118)), ((1, 0, 0.5), (0.155, 0.76, 0.1)), ((-1, 0, 0.5), (0.081, 0.76, 0.1)), ((0, 1, 0.4), (0, 0.85, 0.1)),
                   ((0, -1, 0.4), (0, 0.69, 0.1)), ((0, 0, -1), (0, 0, 0.06))], 0.008, [0.03, 0.62, 0.04], [0.21, 0.9, 0.14]), "thigh.*", "white")
    knee = facets([((0, 0, 1), (0.115, 0.56, 0.222)), ((0, 0.9, 1), (0.115, 0.65, 0.19)), ((0, -0.7, 1), (0.115, 0.47, 0.19)), ((1, 0.2, 0.7), (0.18, 0.56, 0.17)),
                   ((-1, 0.2, 0.7), (0.05, 0.56, 0.17)), ((0, 1, 0), (0, 0.69, 0)), ((0, -1, 0), (0, 0.42, 0)), ((0, 0, -1), (0, 0, 0.12)),
                   ((1, -0.45, 0), (0.185, 0.52, 0.1)), ((-1, -0.45, 0), (0.045, 0.52, 0.1))], 0.012, [0.0, 0.4, 0.1], [0.23, 0.7, 0.25])
    badge = plate([(0.082, 0.5), (0.148, 0.5), (0.155, 0.6), (0.115, 0.64), (0.075, 0.6)], 0.1, 0.4, corner=0.008)
    m.pair(groove(knee, badge, 0.007, 0.008).cut(badge.grow(-0.003) & knee.grow(0.01).cut(knee.grow(-0.005))), "kneepad.*", "white")
    m.pair(knee.grow(-0.007), "kneepad.*", "rubber", cell=0.007, error=0.0015)
    m.pair(knee.grow(-0.002).cut(knee.grow(-0.009)) & badge.grow(-0.005), "kneepad.*", "blue", cell=0.003)

    # The boot opens towards the floor, and has a pod on the calf.
    def flare(p):
        h = np.clip((0.56 - p[:, 1]) / 0.46, 0, 1)
        k = 0.7 + 0.34 * np.sin(h * 1.9) ** 1.2 + 0.05 * h
        return np.column_stack([(p[:, 0] - middle) / k + middle, p[:, 1], (p[:, 2] + 0.015) / k - 0.015])
    across = [(-0.148, 0.05), (-0.148, 0.186), (-0.07, 0.243), (0.06, 0.243), (0.145, 0.168), (0.145, 0.068), (0.06, -0.007), (-0.07, -0.007)]
    boot = plate(across, 0.075, 0.545, 0.014, 0.022, "y").bend(flare, 0.02)
    boot = boot.cut(box(0.17, 0.3, 0.2, 0.03, at=(middle, 0.575, 0.04)), 0.008).cut(box(0.17, 0.1, 0.22, 0.03, at=(middle, 0.06, 0.0)), 0.008)
    front = plate([(0.07, 0.0), (0.166, 0.0), (0.175, 0.7), (0.061, 0.7)], 0.03, 0.5)
    hem = box(1.0, 0.33, 1.0)
    m.pair(groove(groove(boot, front, 0.008, 0.01), hem, 0.008, 0.01), "shin.*", "white", cell=0.0045)
    m.pair(boot.grow(-0.009), "shin.*", "rubber", cell=0.009, error=0.002)
    pod = facets([((0, 0.25, -1), (middle, 0.33, -0.212)), ((1, 0, -0.7), (0.158, 0.33, -0.19)), ((-1, 0, -0.7), (0.078, 0.33, -0.19)),
                  ((0, 1, -0.5), (middle, 0.455, -0.18)), ((0, -1, -0.35), (middle, 0.19, -0.18)), ((0, 0, 1), (0, 0, -0.08))],
                 0.01, [-0.02, 0.14, -0.25], [0.26, 0.5, -0.06])
    m.pair(pod, "shin.*", "graphite")
    slit = plate([(0.106, 0.235), (0.13, 0.235), (0.13, 0.425), (0.106, 0.425)], -0.5, -0.1, corner=0.006)
    m.pair(pod.grow(0.0025).cut(pod.grow(-0.006)) & slit, "shin.*", "neon", cell=0.003, glow=LINE,
           order=lambda p: 0.04 + 0.3 * np.clip((p[:, 1] - 0.235) / 0.19, 0, 1))
    # The feet: thick soles, and a white cap over the toes.
    sole = [(-0.13, 0.013), (-0.165, 0.043), (-0.165, 0.193), (-0.13, 0.223), (0.128, 0.23), (0.128, 0.006)]
    m.pair(plate(sole, 0.0, 0.05, 0.012, 0.012, "y"), "foot.*", "rubber")
    m.pair(facets([((0, 1, 0.35), (middle, 0.125, 0)), ((0, 0.4, -1), (middle, 0.08, -0.145)), ((1, 0.35, 0), (0.213, 0.08, 0)), ((-1, 0.35, 0), (0.023, 0.08, 0)),
                   ((0, 0, 1), (0, 0, 0.125)), ((0, -1, 0), (0, 0.04, 0))], 0.018, [-0.01, 0.03, -0.19], [0.25, 0.17, 0.13]), "foot.*", "graphite")
    tip = [(0.13, 0.006), (0.13, 0.23), (0.235, 0.218), (0.29, 0.173), (0.29, 0.063), (0.235, 0.018)]
    m.pair(plate(tip, 0.0, 0.045, 0.012, 0.014, "y"), "toe.*", "rubber")
    m.pair(facets([((0, 1, 0.62), (middle, 0.105, 0.16)), ((0, 0.3, 1), (middle, 0.05, 0.28)), ((1, 0.35, 0.18), (0.217, 0.06, 0.16)), ((-1, 0.35, 0.18), (0.019, 0.06, 0.16)),
                   ((1, 0.2, 1.1), (0.175, 0.05, 0.26)), ((-1, 0.2, 1.1), (0.061, 0.05, 0.26)), ((0, 0, -1), (0, 0, 0.132)), ((0, -1, 0), (0, 0.035, 0))],
                  0.016, [-0.01, 0.02, 0.11], [0.25, 0.14, 0.31]), "toe.*", "white")
