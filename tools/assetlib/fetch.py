"""Downloads the public domain (CC0) sources, and makes sure that they are the ones that were looked at."""
import hashlib
import json
import subprocess
import zipfile
from pathlib import Path

AGENT = "asset-fetch/1.0"
#: Of an ambientCG zip, only the pictures are taken out: nothing that a program could run.
MAPS = ("Color", "Opacity", "Roughness", "Displacement", "NormalGL")


def _get(url, target):
    if not url.startswith(("https://dl.polyhaven.org/", "https://api.polyhaven.com/", "https://ambientcg.com/")):
        raise ValueError(f"{url} is not from the sources")
    target.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run(["curl", "-sSfL", "--retry", "3", "-A", AGENT, "-o", str(target), url], check=True)


def digest(paths):
    """SHA-256 of a file or, of more than one, of the list of their names and SHA-256."""
    sums = [(path.name, hashlib.sha256(path.read_bytes()).hexdigest()) for path in sorted(paths, key=lambda p: p.name)]
    return sums[0][1] if len(sums) == 1 else hashlib.sha256("".join(f"{s}  {n}\n" for n, s in sums).encode()).hexdigest()


def _check(name, paths, wanted):
    found = digest(paths)
    if wanted and found != wanted:
        raise ValueError(f"{name} has changed at its source: {found}, not {wanted}")
    return found


def polyhaven(root, name, wanted=None):
    """The glTF of a model with textures of 1024. Returns its path and the SHA-256."""
    folder = Path(root) / name / "src"
    main = folder / f"{name}.gltf"
    if not main.exists():
        table = Path(root) / name / "files.json"
        _get(f"https://api.polyhaven.com/files/{name}", table)
        entry = json.loads(table.read_text())["gltf"]["1k"]["gltf"]
        for place, file in entry["include"].items():
            if ".." in place or place.startswith("/"):
                raise ValueError(f"{name}: {place}")
            _get(file["url"], folder / place)
        _get(entry["url"], main)
    return main, _check(name, [p for p in folder.rglob("*") if p.is_file()], wanted)


def ambientcg(root, name, wanted=None):
    """The folder with the pictures of a surface, of 1024, and the SHA-256 of the zip."""
    folder = Path(root) / name
    packed = folder / f"{name}.zip"
    if not packed.exists():
        _get(f"https://ambientcg.com/get?file={name}_1K-JPG.zip", packed)
    found = _check(name, [packed], wanted)
    with zipfile.ZipFile(packed) as pack:
        for kind in MAPS:
            inside = f"{name}_1K-JPG_{kind}.jpg"
            if inside in pack.namelist():
                (folder / f"{kind}.jpg").write_bytes(pack.read(inside))
    return folder, found
