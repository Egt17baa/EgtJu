#!/usr/bin/env python3
"""Writes data/voice_lengths.json: how long each recording of assets/voices lasts, in seconds.

  python3 tools/list_voices.py

Run it again when a recording changes. A test compares both. It needs ffprobe.
"""
import json
import pathlib
import subprocess

ROOT = pathlib.Path(__file__).resolve().parent.parent


def seconds(path: pathlib.Path) -> float:
    said = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", str(path)],
                          check=True, capture_output=True, text=True).stdout
    return round(float(said), 3)


def main() -> None:
    lengths = {folder.name: {path.stem: seconds(path) for path in sorted(folder.glob("*.ogg"))}
               for folder in sorted((ROOT / "assets/voices").iterdir()) if folder.is_dir()}
    text = json.dumps(lengths, indent="\t", sort_keys=True)
    (ROOT / "data/voice_lengths.json").write_text(text + "\n", encoding="utf-8")
    print({language: (len(lines), round(sum(lines.values()))) for language, lines in lengths.items()})


if __name__ == "__main__":
    main()
