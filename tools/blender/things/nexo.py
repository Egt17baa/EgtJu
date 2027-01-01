"""NEXO, who goes with the player: a pebble of the same white as VEGA-7, with a face that is a single eye of light.

It looks to +z and its middle is the origin. The eye is not here: its face is a lamp in which nexo.gdshader draws it, so that it
can look, blink and smile. Its fins and its tail are limbs: the shader moves them around FIN and TAIL, that it has too. The player
sees it mostly from behind, so its tail ends in a light, and at its back it has the same line as the helmet of VEGA-7. Nothing round
there: it would look like another eye."""
import numpy as np

from ..model import Model
from ..shapes import ball, box, curve, drum, gap, inlay, is_fine, lathe, loft, prism, tube, under

#: Where the left fin turns, and the tail. nexo.gdshader has them too.
FIN = (0.112, 0.022, -0.020)
TAIL = (0.0, -0.030, -0.098)
#: The orders of its lights: what shines as its mood does, and its face.
MOOD, FACE = 0.5, 2.5
LINE = 3.0
FINS, TAILS = 1, 2


def build(only=()):
    m = Model()
    for make in (_body, _face, _fin, _tail):
        if not only or make.__name__[1:] in only:
            make(m)
    return m


def _shell(g=0.0):
    return loft("y", [(-0.098, (0.0, 0.0), (0.050, 0.046, 0.056, 0.056), 2.2), (-0.062, (0.0, 0.0), (0.090, 0.084, 0.100, 0.100), 2.4),
                      (0.000, (0.0, 0.0), (0.112, 0.104, 0.126, 0.126), 2.5), (0.058, (0.0, 0.0), (0.098, 0.092, 0.112, 0.112), 2.5),
                      (0.100, (0.0, 0.0), (0.056, 0.052, 0.066, 0.066), 2.3)], g, 150, 80, (0.022, 0.022))


def _body(m):
    m.part("body", "", share=1.2, error=0.0009)
    crest = [(-0.042, 0.04), (0.042, 0.04), (0.042, 0.3), (-0.042, 0.3)]
    face = drum(0.094, 0.02, 0.3, "z", 128, (0, 0.002, 0))
    line = [(-0.5, -0.4), (0.5, -0.4), (0.5, 0.030), (0.052, 0.030), (0.030, 0.006), (-0.030, 0.006), (-0.052, 0.030), (-0.5, 0.030)]
    behind = box(0.9, 0.9, 0.30, at=(0, 0, -0.165))
    belt = box(0.9, 0.0085, 0.9, at=(0, -0.050, 0))
    shell = _shell() - [face - _shell(-0.03), gap(_shell, line, "z", -0.4, -0.015, 0.0155, 0.005), (prism(crest, -0.4, 0.4, grow=0.003) & box(0.9, 0.506, 0.9, at=(0, 0.300, 0))) - _shell(-0.006), belt - _shell(-0.007)]
    m.add(shell & box(0.9, 0.5, 0.9, at=(0, 0.200, 0)), "white")
    m.add(shell & box(0.9, 0.5, 0.9, at=(0, -0.300, 0)), "blue")
    m.add(under(_shell, 0.006) - face, "graphite")
    m.add((inlay(_shell, prism(crest, -0.4, 0.4) & box(0.9, 0.5, 0.9, at=(0, 0.300, 0)), -0.012, 0.004) - face), "blue")
    m.lamp(inlay(_shell, box(0.017, 0.4, 0.100, at=(0, 0.262, -0.045)), -0.004, 0.0075), LINE, MOOD)
    m.lamp((prism(line, -0.4, -0.015, grow=0.0055) - prism(line, -0.5, 0.1, grow=-0.0055)) & (_shell(0.0035) - _shell(-0.007)) & behind, LINE, MOOD)
    # Its jet: it hangs from it in the air.
    m.add(lathe([(0.024, -0.088), (0.046, -0.088), (0.050, -0.100), (0.043, -0.114), (0.034, -0.114), (0.024, -0.104)], "y", 96), "brass")
    m.lamp(drum(0.035, -0.108, -0.095, "y", 40), LINE, MOOD)


def _face(m):
    m.part("face", "", share=1.1, error=0.0009)
    at = (0, 0.002, 0)
    rim = lathe([(0.074, 0.060), (0.094, 0.060), (0.0965, 0.090), (0.0925, 0.107), (0.0845, 0.1115), (0.0790, 0.106), (0.074, 0.098)], "z", 160, at)
    if is_fine():
        rim = rim - [box(0.006, 0.012, 0.02, at=(0, 0.0965, 0.100)).turn("z", a).move(*at) for a in (45.0, 135.0, 225.0, 315.0)]
    m.add(rim, "blue")
    m.add(drum(0.078, 0.060, 0.092, "z", 96, at), "glass")
    # A lens, a little swollen.
    r = np.linspace(0.0, 0.0785, 9)
    swell = [(a, 0.1135 - 0.0125 * (a / 0.0785) ** 2) for a in r[::-1]]
    m.lamp(lathe([(0.0, 0.088), (0.0785, 0.088)] + swell, "z", 64, at), 1.0, FACE, error=0.0006)


def _fin(m):
    x, y, z = FIN
    m.part("fin", "", twin=True, limb=FINS, share=1.1, voxel=0.0020, error=0.0010)
    # An ear and a wing: from its hinge outwards and up.
    leaf = [(-0.004, -0.022), (0.056, -0.044), (0.122, -0.020), (0.166, 0.048), (0.170, 0.092), (0.128, 0.084), (0.056, 0.050), (-0.004, 0.022)]
    leaf = [(a + x, b + y) for a, b in leaf]
    tip = box(0.2, 0.4, 0.4, at=(x + 0.178, y, z))
    blade = prism(leaf, z - 0.0095, z + 0.0095, "z", 0.018)
    if is_fine():
        blade = blade - [(prism(leaf, z + s * 0.0125 - 0.005, z + s * 0.0125 + 0.005, "z", 0.018, grow=-0.0125) - prism(leaf, -0.4, 0.4, "z", 0.018, grow=-0.0165)) for s in (1, -1)]
    m.add(blade - tip, "white")
    m.add(blade & tip, "blue")
    edge = [(0.054, -0.0485), (0.126, -0.0225), (0.172, 0.048), (0.1595, 0.052), (0.1165, -0.0115), (0.052, -0.0370)]
    m.lamp(prism([(a + x, b + y) for a, b in edge], z - 0.0125, z + 0.0125, "z", 0.002), LINE, MOOD)
    m.add(ball(0.0205, at=(x + 0.002, y, z), axis="z", around=48), "brass")


def _tail(m):
    x, y, z = TAIL
    m.part("tail", "", limb=TAILS, share=0.9, voxel=0.0020, error=0.0012)
    line = curve([(x, y, z + 0.012), (x, y - 0.018, z - 0.030), (x, y - 0.020, z - 0.072), (x, y + 0.006, z - 0.112)])
    m.add(tube(line, np.linspace(0.0125, 0.0070, len(line)), 16), "graphite")
    for t, size, coat in ((0.18, 0.0185, "white"), (0.42, 0.0160, "white"), (0.66, 0.0140, "white")):
        k = int(t * (len(line) - 1))
        m.add(tube([line[k - 3], line[k - 2], line[k + 2], line[k + 3]], [size * 0.8, size, size, size * 0.8], 32), coat)
    m.add(tube([line[-6], line[-2]], [0.0095, 0.0125], 24), "brass")
    m.lamp(ball(0.0235, at=(x, y + 0.018, z - 0.126), around=24), LINE, MOOD)
