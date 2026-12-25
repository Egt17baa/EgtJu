#!/usr/bin/env python3
"""Prints what the game needs and is not in a package: rooms, models, textures, sounds,
scripts, scenes and the text of the story, one per line. Nothing if it is all there.

Usage: tools/missing_files.py DIR, with the files of the package already taken out in DIR.
It compares it with the files that git knows, so run it from the root of the repository.
"""

import re
import subprocess
import sys
from pathlib import Path

# In the repository, but not for the players.
NOT_PACKED = re.compile(r"^src/levels/showcase\.gd$|^src/game/triangle_count\.gd$|^scenes/showcase\.tscn$")
# What the engine imports has its original replaced by one or more files of its own.
TARGET = re.compile(r'^path[.\w]*="res://(.+)"$', re.MULTILINE)


def leads_somewhere(package: Path, pointer: Path) -> bool:
    """If one of the files that an .import or a .remap points at is there."""
    if not pointer.is_file():
        return False
    targets = TARGET.findall(pointer.read_text(encoding="utf-8"))
    return any((package / target).is_file() and (package / target).stat().st_size > 0 for target in targets)


def is_packed(package: Path, name: str) -> bool:
    if name.endswith(".import"):
        return leads_somewhere(package, package / name)
    if name.endswith(".gd"):
        return (package / name).with_suffix(".gdc").is_file()
    return (package / name).is_file() or leads_somewhere(package, package / f"{name}.remap")


def main() -> int:
    if len(sys.argv) != 2 or not Path(sys.argv[1]).is_dir():
        print(__doc__, file=sys.stderr)
        return 2
    package = Path(sys.argv[1])
    listed = subprocess.run(["git", "ls-files", "-z", "assets", "data", "scenes", "src"],
                            capture_output=True, check=True, text=True).stdout.split("\0")
    needed = [name for name in listed if not NOT_PACKED.match(name)
              and re.search(r"\.(import|tres|res|gd|gdshader|gdshaderinc|tscn|json)$", name)]
    if len(needed) < 100:
        print("too few files in the repository: is this its root?")
    for name in needed:
        if not is_packed(package, name):
            print(name)
    return 0


if __name__ == "__main__":
    sys.exit(main())
