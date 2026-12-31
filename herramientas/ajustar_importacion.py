# SPDX-License-Identifier: AGPL-3.0-or-later
"""Texturas comprimidas para GPU, con mipmaps y relieve marcado. Se ejecuta tras la primera importación de Godot."""
import glob, re, sys
for f in glob.glob(sys.argv[1] + "/texturas/*.import") + glob.glob(sys.argv[1] + "/personas/*.import"):
    s = o = open(f).read()
    if 'importer="texture"' not in s or "ruido.png" in f: continue   # el ruido son datos: sin comprimir
    b = f.rsplit(".", 2)[0]; hdr = f.endswith(".hdr.import")
    for k, v in (("compress/mode", 3 if hdr else 2), ("mipmaps/generate", "false" if hdr else "true"), ("detect_3d/compress_to", 0), ("compress/normal_map", 1 if b.endswith("_n") else 0), ("process/size_limit", 0)):
        s = re.sub(rf"^{re.escape(k)}=.*$", f"{k}={v}", s, flags=re.M)
    if s != o: open(f, "w").write(s); print("ajustada", f)
