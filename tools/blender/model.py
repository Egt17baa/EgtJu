"""What a robot is while it is modelled: parts, each with the bones that carry it, and in them solids with their coats."""
from dataclasses import dataclass, field

import numpy as np

from . import shapes


@dataclass(frozen=True)
class Coat:
    """What something is made of. color: sRGB. edge: how round its edges look, in metres. chips: how much its edges have lost,
    from 0 to 1, and under: what is seen there. grain: how rough its surface is to the touch. smudge: how uneven its shine is.
    rim: how far from its edges it is lighter, in metres, and how much. tint: the game gives it its color: it is white here."""
    color: tuple
    metallic: float
    roughness: float
    edge: float = 0.003
    chips: float = 0.0
    under: tuple = (0.42, 0.44, 0.47)
    grain: float = 0.0
    smudge: float = 0.25
    rim: tuple = (0.0055, 0.22)
    tint: bool = False


COATS = {
    "white": Coat((0.865, 0.89, 0.92), 0.0, 0.26, 0.0032, 0.10),
    "pearl": Coat((0.60, 0.655, 0.72), 0.25, 0.34, 0.0028, 0.15),
    "blue": Coat((0.015, 0.33, 0.74), 0.3, 0.26, 0.0028, 0.2, (0.62, 0.66, 0.72)),
    "violet": Coat((0.30, 0.13, 0.86), 0.45, 0.24, 0.0028, 0.3, (0.62, 0.62, 0.72)),
    "graphite": Coat((0.155, 0.17, 0.205), 0.55, 0.42, 0.0026, 0.55, (0.55, 0.57, 0.6), 0.35),
    "gun": Coat((0.33, 0.35, 0.40), 0.9, 0.36, 0.0022, 0.4, (0.72, 0.74, 0.77), 0.15),
    "steel": Coat((0.70, 0.72, 0.75), 1.0, 0.30, 0.0018, 0.0, smudge=0.4),
    "copper": Coat((0.86, 0.50, 0.29), 1.0, 0.30, 0.0015, 0.0, smudge=0.4),
    "brass": Coat((0.96, 0.66, 0.25), 0.7, 0.28, 0.0022, 0.0, smudge=0.3),
    "rubber": Coat((0.075, 0.08, 0.095), 0.0, 0.62, 0.0025, 0.0, grain=0.6),
    "glass": Coat((0.012, 0.018, 0.035), 0.0, 0.07, 0.002, 0.0, smudge=0.1),
    "ink": Coat((0.13, 0.15, 0.19), 0.0, 0.42, 0.0, 0.0),
    # The paint of the enemies, that are seen from further than the player: with lighter edges.
    "saffron": Coat((0.97, 0.56, 0.035), 0.0, 0.28, 0.004, 0.25, (0.62, 0.64, 0.68), rim=(0.009, 0.55)),
    "scarlet": Coat((0.80, 0.055, 0.04), 0.0, 0.28, 0.004, 0.25, (0.62, 0.64, 0.68), rim=(0.009, 0.5)),
    # Deep, both: what is as bright as a red of these could be is about to shoot. tools/check_look.sh measures it.
    "garnet": Coat((0.475, 0.032, 0.023), 0.0, 0.28, 0.004, 0.25, (0.62, 0.64, 0.68), rim=(0.009, 0.5)),
    "crimson": Coat((0.45, 0.014, 0.053), 0.1, 0.24, 0.004, 0.25, (0.62, 0.64, 0.68), rim=(0.009, 0.5)),
    "cobalt": Coat((0.035, 0.20, 0.84), 0.15, 0.24, 0.004, 0.25, (0.62, 0.64, 0.68), rim=(0.009, 0.5)),
    "petrol": Coat((0.012, 0.36, 0.44), 0.15, 0.24, 0.004, 0.25, (0.62, 0.66, 0.68), rim=(0.009, 0.5)),
    "gold": Coat((0.95, 0.64, 0.22), 1.0, 0.27, 0.0015, 0.0, smudge=0.4),
    "burnt": Coat((0.46, 0.27, 0.22), 0.9, 0.38, 0.003, 0.2, (0.6, 0.5, 0.45), 0.2),
    "emerald": Coat((0.015, 0.50, 0.27), 0.1, 0.24, 0.004, 0.25, (0.60, 0.66, 0.62), rim=(0.009, 0.5)),
    "pink": Coat((0.88, 0.09, 0.46), 0.05, 0.24, 0.004, 0.25, (0.70, 0.62, 0.68), rim=(0.009, 0.5)),
    "blush": Coat((0.85, 0.82, 0.86), 0.05, 0.22, 0.004, 0.2, rim=(0.009, 0.3)),
    "purple": Coat((0.46, 0.10, 0.86), 0.2, 0.24, 0.004, 0.25, (0.62, 0.62, 0.72), rim=(0.009, 0.5)),
    "night": Coat((0.115, 0.095, 0.20), 0.4, 0.32, 0.004, 0.35, (0.55, 0.55, 0.66), rim=(0.009, 0.7)),
    "lilac": Coat((0.80, 0.76, 0.90), 0.0, 0.28, 0.004, 0.2, rim=(0.009, 0.3)),
    "ivory": Coat((0.87, 0.85, 0.79), 0.0, 0.30, 0.004, 0.2, rim=(0.009, 0.3)),
    "gunmetal": Coat((0.21, 0.225, 0.26), 0.6, 0.40, 0.004, 0.4, (0.6, 0.62, 0.66), 0.2, rim=(0.009, 0.6)),
    # Of what is scrap: larger marks, to be seen from further.
    "paint": Coat((0.80, 0.80, 0.80), 0.0, 0.36, 0.0055, 0.55, (0.62, 0.64, 0.67), rim=(0.011, 0.5), tint=True),
    "plastic": Coat((0.80, 0.80, 0.80), 0.0, 0.44, 0.0065, 0.0, grain=0.25, rim=(0.012, 0.4), tint=True),
    "shell": Coat((0.80, 0.83, 0.86), 0.0, 0.36, 0.0055, 0.5, (0.55, 0.57, 0.6), rim=(0.011, 0.4)),
    "zinc": Coat((0.66, 0.69, 0.73), 0.85, 0.38, 0.0045, 0.0, smudge=0.5),
    "iron": Coat((0.20, 0.215, 0.25), 0.5, 0.44, 0.0045, 0.5, (0.6, 0.62, 0.65), 0.2, rim=(0.010, 0.5)),
    "brass": Coat((0.80, 0.60, 0.28), 1.0, 0.30, 0.003, 0.0, smudge=0.4),
    "orange": Coat((0.93, 0.56, 0.07), 0.0, 0.36, 0.004, 0.4, (0.62, 0.64, 0.67), rim=(0.009, 0.4)),
    # Of the rooms, that are modelled ten times smaller: their edges are those of large things.
    "wall": Coat((0.70, 0.745, 0.80), 0.0, 0.36, 0.0045, 0.12, (0.45, 0.48, 0.52)),
    "navy": Coat((0.085, 0.165, 0.30), 0.1, 0.42, 0.0035, 0.2, (0.45, 0.48, 0.52)),
    "azure": Coat((0.03, 0.30, 0.62), 0.2, 0.32, 0.0035, 0.15, (0.55, 0.60, 0.66)),
    "slate": Coat((0.235, 0.265, 0.32), 0.25, 0.44, 0.0035, 0.35, (0.55, 0.57, 0.6), 0.2),
    "deck": Coat((0.30, 0.34, 0.41), 0.15, 0.40, 0.0016, 0.3, (0.55, 0.57, 0.6), 0.1, rim=(0.003, 0.25)),
    "deck_light": Coat((0.42, 0.465, 0.54), 0.1, 0.38, 0.0016, 0.25, (0.55, 0.57, 0.6), 0.1, rim=(0.003, 0.25)),
    "deck_dark": Coat((0.16, 0.19, 0.25), 0.2, 0.42, 0.0016, 0.3, (0.55, 0.57, 0.6), 0.1, rim=(0.003, 0.25)),
    "plate": Coat((0.34, 0.46, 0.62), 0.05, 0.36, 0.0045, 0.12, (0.5, 0.53, 0.57)),
    "floor": Coat((0.13, 0.185, 0.27), 0.15, 0.40, 0.0016, 0.3, (0.55, 0.57, 0.6), 0.1, rim=(0.003, 0.25)),
    "floor_light": Coat((0.21, 0.29, 0.41), 0.1, 0.38, 0.0016, 0.25, (0.55, 0.57, 0.6), 0.1, rim=(0.003, 0.25)),
    "floor_dark": Coat((0.07, 0.10, 0.165), 0.2, 0.42, 0.0016, 0.3, (0.55, 0.57, 0.6), 0.1, rim=(0.003, 0.25)),
    "teal": Coat((0.05, 0.36, 0.39), 0.1, 0.34, 0.0035, 0.15, (0.55, 0.60, 0.62)),
    "pine": Coat((0.055, 0.15, 0.175), 0.1, 0.42, 0.0035, 0.2, (0.45, 0.48, 0.52)),
    "honey": Coat((0.95, 0.56, 0.13), 0.0, 0.38, 0.0035, 0.2, (0.45, 0.46, 0.48)),
    "amber": Coat((0.94, 0.52, 0.12), 0.0, 0.40, 0.0035, 0.2, (0.45, 0.46, 0.48)),
    "cream": Coat((0.80, 0.765, 0.70), 0.0, 0.40, 0.0045, 0.1, (0.45, 0.46, 0.48)),
    "sign": Coat((0.93, 0.73, 0.12), 0.0, 0.45, 0.0, 0.0),
    # Of the plaza. The plain one gets its color where it is placed: see TINT in assetlib/pieces.py.
    "plain": Coat((0.84, 0.84, 0.83), 0.0, 0.42, 0.0040, 0.0),
    "timber": Coat((0.50, 0.325, 0.19), 0.0, 0.55, 0.0040, 0.2, (0.74, 0.56, 0.38), 0.35),
    "stone": Coat((0.85, 0.83, 0.785), 0.0, 0.62, 0.0060, 0.03, (0.66, 0.65, 0.60), 0.3),
    "clay": Coat((0.72, 0.37, 0.24), 0.0, 0.60, 0.0040, 0.2, (0.82, 0.60, 0.48), 0.3),
    "linen": Coat((0.90, 0.87, 0.80), 0.0, 0.85, 0.0030, 0.0),
    # The cells of the wings of the station.
    "solar": Coat((0.045, 0.12, 0.34), 0.25, 0.22, 0.0020, 0.0, smudge=0.3),
}


@dataclass
class Part:
    name: str
    #: A bone, or a function that says for some points how much of each one they have: {bone: weights}.
    bone: object
    #: Of the same thing on the other side of x: its bones are the same ones with .R.
    twin: bool
    #: The same thing again, with the same textures: see again().
    copies: tuple = ()
    #: How far the triangles of the game can be from it, in metres, and how fine what they come from is. With a voxel of 0, they are
    #: those of the rough model as they are: for walls and machines of plain shapes. See room.py.
    error: float = 0.0015
    voxel: float = 0.0028
    #: Of the textures, by the metre, from the usual.
    share: float = 1.0
    #: If it is a light: how bright it is, and the order of each point. See UV2 in machine.gdshaderinc.
    glow: float = 0.0
    order: object = 0.0
    #: What moves it by itself in the shader.
    limb: int = 0
    #: How much use its surface shows, from the usual.
    use: float = 1.0
    #: Whether it is large enough for its shadow to be seen.
    casts: bool = True
    #: Of what is left when it breaks, in which one it goes: see save.gd. Of a twin, the other one is that of the other side.
    piece: str = ""
    #: If it is only there: what a tear shows.
    torn: bool = False
    solids: list = field(default_factory=list)

    @property
    def is_neon(self):
        return self.glow > 0.5


def again(rename=("", ""), move=(0.0, 0.0, 0.0), turn=("y", 0.0), limb=0, order=0.0, piece=""):
    """One more of the same part: what changes in the names of its bones, how it is turned around the origin and then moved, what
    is added to its limb and to the order of its lights, and in which piece it goes, if it is another one."""
    return {"rename": rename, "move": tuple(map(float, move)), "turn": turn, "limb": limb, "order": order, "piece": piece}


class Model:
    def __init__(self, scale=1.0, coarse=1.0):
        """scale: how large what is small in it is, from what it is in a robot as tall as a person: how round its edges look, the marks
        of its use, and how fine its parts are if they do not say it. coarse: how much further than each part says its triangles can be."""
        self.scale, self.coarse = scale, coarse
        self.parts = {}
        self._part = None

    def part(self, name, bone, twin=False, **more):
        if name in self.parts:
            raise ValueError("there is already a part %s" % name)
        more = {"error": Part.error * self.scale, "voxel": Part.voxel * self.scale, **more}
        more["error"] *= self.coarse
        self._part = self.parts[name] = Part(name, bone, twin, **more)

    def add(self, solid, coat):
        """solid: one, or several."""
        written, shapes.written = shapes.written, False
        if written and self._part.twin:
            raise ValueError("%s has letters, and its twin would have them mirrored: use again() to turn it" % self._part.name)
        for one in solid if isinstance(solid, (list, tuple)) else [solid]:
            if one.is_empty:
                raise ValueError("nothing left of something of %s, %s" % (self._part.name, coat))
            self._part.solids.append((one, coat))

    def fine(self, make, coat):
        """Only for what is baked: make gives the solids, and is not even called for the triangles of the game."""
        if shapes.fine:
            self.add(make(), coat)

    def lamp(self, solid, glow, order, bone=None, twin=None, limb=None, error=0.0):
        """A light of the part in hand: it is apart, as it has no textures."""
        host = self._part
        name = "%s_lamp%d" % (host.name, sum(p.startswith(host.name + "_lamp") for p in self.parts))
        self.parts[name] = Part(name, bone or host.bone, host.twin if twin is None else twin, host.copies, (error or 0.0012 * self.scale) * self.coarse, glow=glow,
                                order=order, limb=host.limb if limb is None else limb, casts=False, piece=host.piece, torn=host.torn, solids=[(solid, "neon")])


def blend(axis, *stops):
    """The bones of something that bends. stops: (where along the axis, bone), in order."""
    at = [s[0] for s in stops]

    def weights(points):
        spot = points[:, "xyz".index(axis)] if isinstance(axis, str) else axis(points)
        result = {}
        for k, (_, bone) in enumerate(stops):
            level = np.interp(spot, at, [float(i == k) for i in range(len(stops))])
            result[bone] = result.get(bone, 0.0) + level
        return result
    return weights


def between(start, end, first, last):
    """Of a rod that goes from one bone to another."""
    start, end = np.asarray(start, float), np.asarray(end, float)
    way = (end - start) / ((end - start) @ (end - start))
    return blend(lambda p: np.clip((p - start) @ way, 0.0, 1.0), (0.0, first), (1.0, last))
