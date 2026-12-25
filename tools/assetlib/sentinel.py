"""The sentinel, the robot that walks: a beast of dark metal that carries its two shields as blades. It looks to +z, its
left is +x and the floor is y = 0, as in the robot of the Godot TPS demo, whose skeleton moves it."""
import numpy as np

from .machine import Machine
from .solid import box, drum, facets, groove, lathe, plate, ring, skin, tube

#: The orders of its lights. Those of the cannon go from 0, at its breech, to 1: how far its charge has got.
LINES, EYES, FUEL = 1.5, 2.5, 3.5
LINE = 2.6
SHOULDER = (1.26, 1.03, 0.0)
KNEE = (0.67, 0.78, -0.83)


def build(coarse=1.0):
    m = Machine(coarse, 0.004)
    _body(m)
    _rear(m)
    _cannon(m)
    _arms(m)
    _shields(m)
    _legs(m)
    return m


def _sided(*planes):
    """Those planes on both sides."""
    return [((s * n[0], n[1], n[2]), (s * at[0], at[1], at[2])) for n, at in planes for s in (1, -1)]


def _body(m):
    bone, more = "Body", {"piece": "body", "cell": 0.008}
    # High at the shoulders and low behind, with the head thrust forward.
    body = facets([((0, 1, -0.24), (0, 1.6, 0)), ((0, -1, 0.3), (0, 0.5, 0)), ((0, 1.1, 1), (0, 1.47, 0.62)), ((0, -1.1, 1), (0, 0.66, 0.78)),
                   ((0, 0.3, -1), (0, 1.0, -0.8))]
                  + _sided(((0.62, 0.1, 1), (0, 1.1, 1.0)), ((1, 0.25, 0.1), (0.8, 1.1, 0)), ((1, -0.6, 0.1), (0.76, 0.75, 0)),
                           ((1, 1.2, 0), (0.6, 1.5, 0)), ((1, 0, -0.8), (0.6, 1.0, -0.7))),
                  0.02, [-1.15, 0.05, -1.3], [1.15, 2.0, 1.25])
    # Its visor: two slits that meet low in the middle, under a heavy brow.
    visor = plate([(0, 0.9), (0.56, 1.16), (0.56, 1.275), (0.3, 1.19), (0, 1.03)], 0.0, 1.5, corner=0.004)
    visor = visor | visor.mirror()
    # On the sides of x the outline is (y, z): this one is seen from the side.
    back = plate([(1.18, -0.66), (1.36, 0.46), (2.2, 0.46), (2.2, -0.66)], 0.13, 1.0, corner=0.01, axis="x").both()
    cheek = plate([(0.13, 0.4), (1.0, 0.4), (1.0, 1.1), (0.6, 1.1), (0.16, 0.84)], 0.2, 1.5, corner=0.01).both()
    shell = body.cut(visor, 0.012)
    m.add(shell.cut(back, 0.006).cut(cheek.grow(0.004), 0.006), bone, "coal", **more)
    m.add(body.grow(-0.045), bone, "rubber", cell=0.016, error=0.006, piece="body")
    m.add(skin(body.grow(-0.035), visor.grow(-0.006), 0.012, 0.008), bone, "neon", cell=0.006, glow=4.0, order=EYES, piece="body")
    m.add(skin(body, cheek.grow(-0.008), 0.004, 0.03), bone, "gun", **more)
    for y in (0.62, 0.71, 0.8):
        m.add(skin(body, plate([(0.2, y), (0.5, y + 0.03), (0.5, y + 0.07), (0.2, y + 0.04)], 0.3, 1.5).both(), 0.018, 0.0), bone, "coal", **more)
    # The plates of its back, in three pieces on each side.
    plates = body.grow(0.022).cut(body.grow(-0.02)) & back.grow(-0.008)
    for z in (0.1, -0.29):
        plates = plates.cut(box(3, 3, 0.03, at=(0, 1.5, z)).turn("x", 12, (0, 1.5, z)), 0.004)
    m.add(plates, bone, "acid", **more)
    brow = plate([(0, 1.05), (0.3, 1.215), (0.62, 1.31), (0.62, 1.4), (0.3, 1.38), (0, 1.22)], 0.2, 1.5, corner=0.004)
    m.add(skin(body, brow | brow.mirror(), 0.05, 0.02), bone, "gun", **more)
    m.add(skin(body, box(0.05, 1, 0.92, 0.0, at=(0, 1.6, -0.16)), 0.006, 0.01), bone, "neon", cell=0.006, glow=LINE, order=LINES, piece="body")
    # What its arms turn in.
    m.add(drum(0.2, 0.66, 0.96, 0.02, "x").move(y=1.03).both(), bone, "gun", **more)


def _rear(m):
    """Its weak side: the fuel, behind glass, with nothing in front."""
    hips = facets([((0, 1, 0.1), (0, 1.12, -0.7)), ((0, -1, 0), (0, 0.55, 0)), ((0, 0, -1), (0, 0.8, -0.93)), ((0, 0, 1), (0, 0.8, -0.35))]
                  + _sided(((1, 0.2, -0.2), (0.46, 0.85, -0.7))), 0.02, [-0.8, 0.45, -1.05], [0.8, 1.35, -0.25])
    m.add(hips, "Bone.001", "coal", cell=0.008, piece="body")
    m.add(drum(0.13, 0.3, 0.56, 0.015, "x").move(y=KNEE[1], z=KNEE[2]).both(), "Bone.001", "gun", cell=0.008, piece="body")

    def upright(solid):
        return solid.turn("x", 8, (0, 1.0, -1.1)).move(z=-1.12)
    m.add(upright(lathe([(0, 0.72), (0.185, 0.72), (0.2, 0.76), (0.2, 1.36), (0.185, 1.4), (0, 1.4)], "y", 0.01)), "FuelTank", "neon",
          cell=0.007, glow=1.5, order=FUEL, piece="tank")
    for low, high in ((0.62, 0.76), (1.36, 1.5)):
        m.add(upright(lathe([(0, low), (0.2, low), (0.25, low + 0.04), (0.25, high - 0.03), (0.21, high), (0, high)], "y", 0.01)),
              "FuelTank", "gun", cell=0.007, piece="tank")
    m.add(upright(lathe([(0.19, 1.035), (0.232, 1.035), (0.232, 1.085), (0.19, 1.085)], "y", 0.006)), "FuelTank", "coal", cell=0.006, piece="tank")
    for angle in (45.0, 135.0, 225.0, 315.0):
        m.add(upright(box(0.05, 0.7, 0.035, 0.008, at=(0, 1.06, 0.225)).turn("y", angle)), "FuelTank", "acid", cell=0.007, piece="tank")
    m.add(box(0.3, 0.14, 0.24, 0.02, at=(0, 0.78, -0.95)), "FuelTank", "coal", cell=0.008, piece="tank")


def _cannon(m):
    """Two rails with coils between them, that light up one after the other."""
    turret, more = "Cannon-TrackTurret", {"piece": "cannon", "cell": 0.008}
    m.add(lathe([(0, 1.5), (0.44, 1.5), (0.44, 1.64), (0.36, 1.7), (0, 1.7)], "y", 0.012).move(z=-0.12), "Body", "gun", cell=0.008, piece="body")
    side = plate([(1.68, -0.5), (1.68, 0.28), (1.88, 0.34), (2.06, 0.26), (2.12, -0.05), (2.0, -0.62), (1.8, -0.66)], 0.23, 0.33, 0.012, 0.02, "x")
    m.add(side.both(), turret, "coal", **more)
    m.add(skin(side, plate([(1.8, -0.52), (1.8, -0.02), (2.02, 0.02), (1.95, -0.54)], 0.3, 0.6, 0, 0.01, "x"), 0.014).both(), turret, "acid", **more)
    m.add(box(0.44, 0.22, 0.3, 0.03, at=(0, 1.86, -0.5)), turret, "gun", **more)
    m.add(drum(0.09, 0.32, 0.37, 0.01, "x").move(y=1.94, z=0.19).both(), turret, "steel", **more)
    m.add(box(0.4, 0.24, 0.46, 0.03, at=(0, 1.94, 0.02)), "Cannon_TrackElevation", "coal", **more)
    bone = "CannonAnimRecoil"
    rail = plate([(1.82, 0.2), (1.82, 1.3), (1.88, 1.46), (2.03, 1.46), (2.08, 1.34), (2.08, 0.2)], 0.105, 0.185, 0.01, 0.01, "x")
    m.add(rail.both(), bone, "coal", **more)
    m.add(skin(rail, plate([(1.93, 0.3), (1.93, 1.4), (1.96, 1.4), (1.96, 0.3)], 0.15, 0.3, axis="x"), 0.004).both(), bone, "neon", cell=0.006,
          glow=LINE, order=lambda p: np.clip((p[:, 2] - 0.3) / 1.1, 0.0, 1.0), piece="cannon")
    m.add(drum(0.05, 0.2, 1.4, 0.01, "z").move(y=1.95), bone, "steel", **more)
    for k in range(5):
        z = 0.36 + 0.2 * k
        m.add(lathe([(0.03, z - 0.05), (0.1, z - 0.05), (0.1, z + 0.05), (0.03, z + 0.05)], "z", 0.01).move(y=1.95), bone, "neon", cell=0.006,
              glow=LINE * 1.2, order=(k + 0.5) / 5.5, piece="cannon")
    brake = plate([(-0.23, 1.8), (0.23, 1.8), (0.23, 2.02), (0.15, 2.12), (-0.15, 2.12), (-0.23, 2.02)], 1.2, 1.38, 0.012, 0.01)
    m.add(brake.cut(drum(0.085, 1.0, 1.6, axis="z").move(y=1.95)), bone, "gun", **more)
    m.add(ring(0.085, 0.016, 1.385, "z").move(y=1.95), bone, "neon", cell=0.006, glow=LINE, order=0.98, piece="cannon")


def _arms(m):
    more = {"piece": "arm_*", "cell": 0.008}
    x, y, z = SHOULDER
    pad = facets([((0, 1, 0), (0, 1.33, 0)), ((0, 0, 1), (0, 1, 0.3)), ((0, 0, -1), (0, 1, -0.38)), ((1, 0.3, 0), (1.52, 1.1, 0)), ((-1, 0, 0), (0.99, 1, 0)),
                  ((0.6, 1, 0), (1.4, 1.3, 0)), ((0, 1, 1), (0, 1.27, 0.24)), ((0, 1, -1), (0, 1.27, -0.32)), ((0, -1, 0), (0, 0.95, 0))],
                 0.02, [0.9, 0.85, -0.5], [1.7, 1.5, 0.45])
    m.pair(groove(pad, box(0.7, 0.2, 2, at=(1.3, 1.0, 0)), 0.014, 0.014), "*-Arm", "acid", **more)
    m.pair(drum(0.24, 0.97, 1.47, 0.02, "x").move(y=y, z=z), "*-Arm", "gun", **more)
    # The upper arm goes down and forward, to the wrist.
    beam = box(0.3, 0.66, 0.26, 0.03, at=(x, 0.7, 0.0)).turn("x", -22, SHOULDER)
    m.pair(groove(beam, box(1, 0.36, 1, at=(x, 0.5, 0.1)), 0.014, 0.014), "*-Arm", "coal", **more)
    for at in (1.17, 1.37):
        m.pair(tube([(at, 1.02, 0.36), (at, 0.72, 0.52)], 0.05), "*-PistonArm%da" % (2 if at < x else 1), "gun", **more)
        m.pair(tube([(at, 0.72, 0.52), (at, 0.42, 0.68)], 0.03), "*-PistonArm%db" % (2 if at < x else 1), "steel", **more)
    m.pair(tube([(x, 0.3, 0.1), (x, 0.24, 0.66)], 0.085), "*-ArmExtender", "gun", **more)
    fist = facets([((0, 1, 0), (0, 0.46, 0)), ((0, -1, 0), (0, 0.02, 0)), ((0, 0.4, 1), (0, 0.25, 0.98)), ((0, 0, -1), (0, 0, 0.42)), ((1, 0.3, 0), (1.54, 0.25, 0)),
                   ((-1, 0.3, 0), (0.98, 0.25, 0)), ((0, 1, 1), (0, 0.42, 0.88))], 0.025, [0.8, -0.05, 0.3], [1.7, 0.6, 1.1])
    m.pair(groove(fist, box(2, 0.16, 2, at=(x, 0.08, 0.6)), 0.014, 0.014), "*-Hand", "coal", **more)
    # Three claws that hold the floor.
    for at in (1.08, 1.26, 1.44):
        claw = plate([(0.3, 0.88), (0.2, 1.12), (0.0, 1.3), (-0.02, 1.26), (0.04, 0.9)], at - 0.055, at + 0.055, 0.008, 0.004, "x")
        m.pair(claw, "*-Fingers", "steel", **more)


def _shields(m):
    bone, more = "*-Shield", {"piece": "shield_*", "cell": 0.008}
    outer = [(1.2, 0.3), (1.5, 0.5), (1.72, 1.0), (1.82, 1.62), (1.7, 2.2), (1.42, 2.52), (1.3, 2.2), (0.98, 2.02), (0.86, 1.5), (0.84, 0.9), (0.96, 0.5)]
    middle = np.mean(outer, axis=0)

    def smaller(by):
        return [tuple(middle + (np.array(p) - middle) * by) for p in outer]

    def bent(solid):
        """As the bow of a ship: it throws to the sides what hits it."""
        return solid.bend(lambda p: np.column_stack([p[:, 0], p[:, 1], p[:, 2] + 0.42 * np.abs(p[:, 0] - 1.3)]), 0.3)
    m.pair(bent(plate(outer, 0.94, 1.0, 0.012, 0.03)), bone, "coal", **more)
    # A line all around, inside the edge.
    m.pair(bent(plate(smaller(0.9), 0.96, 1.006, 0.0, 0.02) - plate(smaller(0.855), 0.9, 1.1, 0.0, 0.02)), bone, "neon", cell=0.006, glow=LINE, order=LINES,
           piece="shield_*")
    plates = plate(smaller(0.8), 0.95, 1.035, 0.012, 0.015)
    for at, angle in ((1.02, 24), (1.72, 24)):
        plates = plates.cut(box(3, 0.035, 1, at=(1.3, at, 1.0)).turn("z", angle, (1.3, at, 1.0)), 0.004)
    band = box(3, 0.7, 1, at=(1.3, 1.37, 1.0)).turn("z", 24, (1.3, 1.37, 1.0))
    m.pair(bent(plates.cut(band)), bone, "acid", **more)
    m.pair(bent(plates & band), bone, "gun", **more)
    m.pair(box(0.12, 1.5, 0.1, 0.02, at=(1.3, 1.3, 0.9)), bone, "gun", **more)
    m.pair(box(0.34, 0.16, 0.26, 0.02, at=(1.26, 0.6, 0.8)), bone, "coal", **more)


def _legs(m):
    more = {"piece": "leg_*", "cell": 0.008}
    x, y, z = KNEE
    thigh = facets([((0, 0.6, 1), (0, 1.0, -0.68)), ((0, 1, -0.75), (0, 0.98, -0.95)), ((0, -1, -0.1), (0, 0.56, -1.0)), ((0, 0, -1), (0, 0, -1.42)),
                    ((1, 0, 0), (0.86, 0, 0)), ((-1, 0, 0), (0.54, 0, 0)), ((0, -0.6, 1), (0, 0.62, -0.66))], 0.022, [0.45, 0.4, -1.55], [0.98, 1.2, -0.5])
    m.pair(thigh, "*-Leg", "coal", **more)
    m.pair(skin(thigh, box(0.2, 0.26, 0.5, 0.0, at=(0.9, 0.82, -0.98)).turn("x", 32, (0.9, 0.82, -0.98)), 0.03), "*-Leg", "acid", **more)
    m.pair(drum(0.12, 0.5, 0.92, 0.015, "x").move(y=y, z=z), "*-Leg", "gun", **more)
    m.pair(plate([(0.72, -1.14), (0.62, -1.02), (0.34, -1.28), (0.4, -1.46), (0.62, -1.42)], 0.59, 0.75, 0.012, 0.02, "x"), "*-LowerLeg", "gun", **more)
    m.pair(plate([(0.66, -1.4), (0.6, -1.32), (0.14, -1.24), (0.0, -1.2), (0.0, -1.52), (0.1, -1.56)], 0.58, 0.76, 0.014, 0.015, "x"), "*-RearFoot", "steel", **more)
    m.pair(plate([(0.95, -1.4), (0.86, -1.32), (0.3, -1.52), (0.28, -1.6), (0.62, -1.68)], 0.55, 0.79, 0.014, 0.015, "x"), "*-RearLegGuard", "coal", **more)
