#!/usr/bin/env python3
"""Describes an exported Windows executable, for tools/verify_builds.sh.

Usage: tools/inspect_exe.py GAME.exe [--extract DIR]
Prints one "key=value" line per property and one "file=path" line per packed file.
--extract writes the pack as DIR/vortice.pck and what it contains in DIR/files.
"""
import pathlib
import struct
import sys

PCK_MAGIC = b"GDPC"
PCK_FORMAT = 4
FLAG_ENCRYPTED = 1
FLAG_RELATIVE_OFFSETS = 2


def version_string(data: bytes, key: str) -> str:
    """Reads a value from the version resource, whose strings are UTF-16."""
    start = max(data.rfind("VS_VERSION_INFO".encode("utf-16-le")), 0)
    at = data.find((key + "\0").encode("utf-16-le"), start)
    if at < 0:
        return ""
    at += len(key) * 2 + 2
    while data[at : at + 2] == b"\0\0":
        at += 2
    end = at
    while data[end : end + 2] != b"\0\0":
        end += 2
    return data[at:end].decode("utf-16-le")


def embedded_pck(data: bytes) -> bytes:
    """The file ends with the size of the pack and its magic."""
    if data[-4:] != PCK_MAGIC:
        sys.exit("inspect_exe.py: the executable has no embedded pack")
    (size,) = struct.unpack("<Q", data[-12:-4])
    return data[-12 - size : -12]


def pck_files(pck: bytes) -> dict[str, bytes]:
    magic, pack_format = struct.unpack_from("<4sI", pck, 0)
    if magic != PCK_MAGIC or pack_format != PCK_FORMAT:
        sys.exit(f"inspect_exe.py: unknown pack format {magic!r} {pack_format}")
    flags, file_base, at = struct.unpack_from("<IQQ", pck, 20)
    if flags & FLAG_ENCRYPTED:
        sys.exit("inspect_exe.py: the pack is encrypted, cannot list it")
    base = file_base if flags & FLAG_RELATIVE_OFFSETS else 0
    (count,) = struct.unpack_from("<I", pck, at)
    at += 4
    files = {}
    for _ in range(count):
        (length,) = struct.unpack_from("<I", pck, at)
        at += 4
        path = pck[at : at + length].rstrip(b"\0").decode()
        offset, size = struct.unpack_from("<QQ", pck, at + length)
        files[path] = pck[base + offset : base + offset + size]
        at += length + 8 + 8 + 16 + 4  # offset, size, MD5, flags
    return files


def main() -> None:
    with open(sys.argv[1], "rb") as file:
        data = file.read()
    (pe,) = struct.unpack_from("<I", data, 0x3C)
    if data[:2] != b"MZ" or data[pe : pe + 4] != b"PE\0\0":
        sys.exit("inspect_exe.py: not a PE executable")
    (machine,) = struct.unpack_from("<H", data, pe + 4)
    (optional_magic,) = struct.unpack_from("<H", data, pe + 24)
    pck = embedded_pck(data)
    files = pck_files(pck)
    if len(sys.argv) == 4 and sys.argv[2] == "--extract":
        out = pathlib.Path(sys.argv[3]).resolve()
        for path, content in files.items():
            target = (out / "files" / path).resolve()
            if not target.is_relative_to(out):
                sys.exit(f"inspect_exe.py: unsafe path in the pack: {path}")
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(content)
        (out / "vortice.pck").write_bytes(pck)
    print(f"machine={machine:#x}")
    print(f"optional_magic={optional_magic:#x}")
    for key in ("ProductName", "FileVersion"):
        print(f"{key}={version_string(data, key)}")
    for path in files:
        print(f"file={path}")


main()
