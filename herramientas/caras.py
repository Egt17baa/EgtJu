# SPDX-License-Identifier: AGPL-3.0-or-later
"""Añade gestos de la cara a los personajes ya convertidos, sin volver a generar nada más.

Uso: python caras.py <carpeta con los *_facial.fbx de Microsoft Rocketbox (MIT)> juego/personas
La cabeza y el pelo pasan a una malla propia («Cara») con seis formas; el cuerpo queda como estaba.
Se empareja por posición: las mallas con gestos de Rocketbox son las mismas que las normales.
"""
import bpy, sys, os, json, struct, re
import numpy as np
from mathutils import Matrix
import math
FBX, SAL = sys.argv[1], sys.argv[2]
FORMAS = {"parpadeo": {"AU_45_Blink": 1}, "abre": {"AA_VI_10_aa": 1}, "redonda": {"AA_VI_13_O": 1}, "sonrisa": {"AK_44_MouthSmileLeft": 1, "AK_45_MouthSmileRight": 1, "AU_06_CheekRaiser": .6},
          "pena": {"AU_15_LipCornerDepressor": 1, "AU_01_InnerBrowRaiser": 1}, "enfado": {"AU_04_BrowLowerer": .8, "AU_24_LipPressor": .7}}
fuente = open(os.path.join(os.path.dirname(__file__), "importar_personas.py")).read()
GENTE = dict(re.findall(r'"(\w+)": \("(\w+)", [01]\)', fuente))
GIRO = Matrix.Rotation(math.pi, 4, "Z")


def origen(av):
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.fbx(filepath=f"{FBX}/{av}_facial.fbx")
    o = max((o for o in bpy.data.objects if o.type == "MESH"), key=lambda o: len(o.data.polygons)); K = o.data.shape_keys.key_blocks; n = len(o.data.vertices)
    def leer(k): v = np.empty(n * 3); k.data.foreach_get("co", v); return v.reshape(-1, 3)
    M = np.array(GIRO @ o.matrix_world); b = leer(K[0]); gl = lambda v: np.stack([v[:, 0], v[:, 2], -v[:, 1]], 1)
    return gl(b @ M[:3, :3].T + M[:3, 3]), {f: gl(sum(w * (leer(K[k]) - b) for k, w in q.items()) @ M[:3, :3].T) for f, q in FORMAS.items()}


def parche(nombre, av):
    ruta = f"{SAL}/{nombre}.glb"; b = open(ruta, "rb").read(); l = struct.unpack("<I", b[12:16])[0]; j = json.loads(b[20:20 + l]); bi = bytearray(b[28 + l:])
    if any(m["name"] == "Cara" for m in j["meshes"]): print("ya", nombre); return
    def pos(a):
        a = j["accessors"][a]; v = j["bufferViews"][a["bufferView"]]; assert "byteStride" not in v
        return np.frombuffer(bytes(bi), "<f4", a["count"] * 3, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, 3)
    base, F = origen(av); mapa = {}
    for i, p in enumerate(np.round(base / 2e-4).astype(int)): mapa.setdefault(tuple(p), i)
    def cerca(p):
        q = np.round(p / 2e-4).astype(int)
        for d in np.ndindex(3, 3, 3):
            r = mapa.get(tuple(q + np.array(d) - 1))
            if r is not None: return r
        return -1
    me = j["meshes"][0]; mat = lambda p: j["materials"][p["material"]]["name"]
    cara = [p for p in me["primitives"] if mat(p) in ("head", "cara", "opacity")]; me["primitives"] = [p for p in me["primitives"] if p not in cara]; falta = 0; tot = 0; mueve = {}
    for p in cara:
        idx = np.array([cerca(x) for x in pos(p["attributes"]["POSITION"])]); falta += (idx < 0).sum(); tot += len(idx); p["targets"] = []
        for f, d in F.items():
            x = np.where(idx[:, None] >= 0, d[idx], 0).astype("<f4"); x[np.abs(x) < 2e-5] = 0; mueve[f] = mueve.get(f, 0) + int((np.abs(x).max(1) > 1e-3).sum())
            while len(bi) % 4: bi.append(0)
            j["bufferViews"].append({"buffer": 0, "byteOffset": len(bi), "byteLength": x.nbytes}); bi += x.tobytes()
            j["accessors"].append({"bufferView": len(j["bufferViews"]) - 1, "componentType": 5126, "count": len(x), "type": "VEC3", "min": x.min(0).tolist(), "max": x.max(0).tolist()}); p["targets"].append({"POSITION": len(j["accessors"]) - 1})
    assert falta < tot * .02 and mueve["abre"] > 100, (nombre, falta, tot, mueve)
    j["meshes"].append({"name": "Cara", "primitives": cara, "weights": [0] * len(F), "extras": {"targetNames": list(F)}})
    cuerpo = next(i for i, n in enumerate(j["nodes"]) if n.get("mesh") == 0); j["nodes"].append({**j["nodes"][cuerpo], "name": "Cara", "mesh": 1})
    padre = next(n for n in j["nodes"] if cuerpo in n.get("children", [])); padre["children"].append(len(j["nodes"]) - 1)
    while len(bi) % 4: bi.append(0)
    j["buffers"][0]["byteLength"] = len(bi); t = json.dumps(j, separators=(",", ":")).encode(); t += b" " * (-len(t) % 4)
    open(ruta, "wb").write(struct.pack("<4sII", b"glTF", 2, 28 + len(t) + len(bi)) + struct.pack("<I4s", len(t), b"JSON") + t + struct.pack("<I4s", len(bi), b"BIN\0") + bi)
    print("OK", nombre, "sin pareja", falta, "de", tot, mueve)


que = sys.argv[3:] or list(GENTE) + ["detenido", "acusado"]
for n in que: parche(n, GENTE.get(n, GENTE["heroe"]) if n not in ("detenido", "acusado", "preso", "granjero") else GENTE["heroe"])
