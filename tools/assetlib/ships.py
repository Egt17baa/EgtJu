"""What the things of the ships share: their materials, and where the hauler of the hangar stands (tools/blender/things/craft.py models it)."""
import numpy as np

WHITE, DARK, RUBBER, STEEL = "hull_white", "hull_dark", "rubber", "hull_steel"
NEON, EXHAUST, LAMP = "neon_line", "engine_glow", "kit_light"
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
