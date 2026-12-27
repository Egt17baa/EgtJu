"""What several of the enemies are built with, over solid.py: planes on both sides, plates of armour and rows of bolts."""
import numpy as np

from .solid import Solid, soft_max


def sided(*planes):
    """Those planes on both sides."""
    return [((s * n[0], n[1], n[2]), (s * at[0], at[1], at[2])) for n, at in planes for s in (1, -1)]


def slab(solid, region, thick, lift=0.0, edge=0.012):
    """A plate of armour over what a region covers of a solid, as thick as that."""
    low, high = np.maximum(solid.low - lift - thick, region.low), np.minimum(solid.high + lift + thick, region.high)
    return Solid(lambda p: np.maximum(soft_max(solid(p) - lift - thick, region(p), edge), lift - 0.012 - solid(p)), low, high)


def circle(radius, count, axis, at, turn=0.0):
    a = np.arange(count) / count * 2.0 * np.pi + turn
    u, v = {"x": (1, 2), "y": (2, 0), "z": (0, 1)}[axis]
    spots = np.tile(np.asarray(at, float), (count, 1))
    spots[:, u] += np.cos(a) * radius
    spots[:, v] += np.sin(a) * radius
    return spots


def lifted(solid, points, spare=0.0):
    """Raised, or sunk, by what a smooth line through (|x|, y) says: a wing from a flat plate."""
    x, y = np.asarray(points, float).T
    fine = np.linspace(x[0], x[-1], 200)
    rises = np.interp(fine, x, y)
    for _ in range(3):
        rises = np.convolve(np.pad(rises, 10, "edge"), np.ones(21) / 21.0, "valid")

    def rise(p):
        return np.interp(np.abs(p[:, 0]), fine, rises)
    low, high = solid.low.copy(), solid.high.copy()
    low[1] += rises.min() - spare
    high[1] += rises.max() + spare
    return Solid(lambda p: solid(np.column_stack([p[:, 0], p[:, 1] - rise(p), p[:, 2]])), low, high)
