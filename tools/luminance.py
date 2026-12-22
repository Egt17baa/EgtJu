#!/usr/bin/env python3
"""Checks that screenshots of a level are neither dark nor washed out (see src/levels/look.gd).

    python3 tools/luminance.py SHOT.png...

It measures the sRGB luminance, from 0 to 255. It fails if the median is out of range, if
too much is almost black, or if more than the core and the lamps is burnt."""
import sys

import numpy as np
from PIL import Image

MEDIAN = (70, 110)
DARK, MAX_DARK = 20, 15.0
#: What may be: the core, the lamps and the ring of light of the black hole. No view needs more.
BURNT, MAX_BURNT = 250, 2.0


def main():
    failed = False
    for path in sys.argv[1:]:
        luminance = np.asarray(Image.open(path).convert("RGB"), float) @ (0.2126, 0.7152, 0.0722)
        median, dark = np.median(luminance), (luminance < DARK).mean() * 100
        burnt = (luminance >= BURNT).mean() * 100
        ok = MEDIAN[0] <= median <= MEDIAN[1] and dark < MAX_DARK and burnt < MAX_BURNT
        failed |= not ok
        print(f"{'ok  ' if ok else 'FAIL'} {path}: median {median:.0f}, dark {dark:.1f}%, burnt {burnt:.2f}%")
    sys.exit(1 if failed or len(sys.argv) < 2 else 0)


if __name__ == "__main__":
    main()
