# SPDX-License-Identifier: AGPL-3.0-or-later
"""Descarga las locuciones generadas y las prepara para el juego: recorta silencios, iguala el volumen
y pasa a OGG mono. Emisora, radio y noticias llevan filtro de altavoz.
Uso: python -I procesar_voces.py <estado.json>... <carpeta_mp3> <repositorio>"""
import json, pathlib, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
# --sesiones sesiones.json: {sesión: voz}, para cuando dos voces dicen la misma frase
sesiones = json.load(open(sys.argv.pop(sys.argv.index("--sesiones") + 1))) if "--sesiones" in sys.argv else {}
if sesiones:
    sys.argv.remove("--sesiones")
*estados, mp3, R = sys.argv[1:]
mp3, R = pathlib.Path(mp3), pathlib.Path(R)
estado = {"generation_links": [], "generations": []}
for e in estados:
    for k, v in json.load(open(e)).items():
        if k in estado:
            estado[k] += v
mp3.mkdir(parents=True, exist_ok=True)
frases = json.load(open(R / "juego/voces/guion.json"))["frases"]
enlaces = {g["generation_id"]: g.get("fallback_download_url") or g["download_url"] for g in estado["generation_links"]}
voz_de = lambda g: sesiones.get((g.get("thumbnail_url") or "").split("/content_generation/")[-1].split("/")[0])
hechas = {(voz_de(g), g["prompt"]): g for g in sorted(estado["generations"], key=lambda g: g["created_at_unix_ms"]) if g["status"] == "completed" and g.get("prompt")}
RADIO = "highpass=f=420,lowpass=f=3000,acompressor=threshold=-20dB:ratio=6,volume=3dB,"


def una(f):
    g = hechas.get((f["voz"], f["locucion"])) or hechas.get((None, f["locucion"]))
    if g is None and (R / f"juego/voces/{f['id']}.ogg").exists():
        return None
    if g is None or not (g["id"] in enlaces or (mp3 / (g["id"] + ".mp3")).exists()):
        return f"FALTA {f['voz']}: {f['texto'][:60]}"
    o = mp3 / (g["id"] + ".mp3")
    if not o.exists():
        subprocess.run(["curl", "-sSfL", "--retry", "3", "-o", str(o), enlaces[g["id"]]], check=True)
    filtro = RADIO if f["personaje"] in ("Emisora", "Radio", "Noticias", "Megafonía", "Piloto") else ""
    recorte = "silenceremove=start_periods=1:start_threshold=-50dB,areverse,silenceremove=start_periods=1:start_threshold=-50dB:start_silence=0.12,areverse,"
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", str(o), "-af", recorte + filtro + "loudnorm=I=-17:TP=-1.5:LRA=11",
                    "-ac", "1", "-ar", "44100", "-c:a", "libvorbis", "-q:a", "3", str(R / f"juego/voces/{f['id']}.ogg")], check=True)
    d = float(subprocess.check_output(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", str(R / f"juego/voces/{f['id']}.ogg")]))
    n = len(f["texto"]) / d
    return f"RARA {n:.0f} car/s {d:.1f}s {f['voz']}: {f['texto'][:60]}" if not 6 <= n <= 24 else None


with ThreadPoolExecutor(8) as p:
    r = [x for x in p.map(una, frases) if x]
print("\n".join(r) or "todas correctas", f"\n{len(frases)} frases")
