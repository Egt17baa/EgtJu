# SPDX-License-Identifier: AGPL-3.0-or-later
"""Monta el tráiler: fotogramas de pruebas/trailer.gd, rótulos, subtítulos, voces, efectos y música.
Uso: python montar_trailer.py <carpeta_de_planos> <musica.wav> <salida.mp4> [solo_sonido|solo_imagen]"""
import pathlib, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

R = pathlib.Path(__file__).resolve().parents[1] / "juego"
PLANOS, MUSICA, SALIDA = (pathlib.Path(a) for a in sys.argv[1:4])
MODO = sys.argv[4] if len(sys.argv) > 4 else ""
FPS, W, H, SR = 24, 1920, 1080, 44100
B = 60 / 90
GOLPE = 15.6
CORTE = GOLPE + 36 * B
FIN = CORTE + 14.0
TOTAL = FIN + 6.4
b = lambda n: GOLPE + n * B
# (entrada, salida, plano, segundo del plano en que empieza)
MONTAJE = [
    (0.0, 4.2, "comisaria", 0), (4.2, 7.3, "persecucion", 0), (7.3, 13.25, "rostro", 0),
    (13.25, b(5), "tormenta", 0), (b(5), b(10), "acecho", 0), (b(10), b(12), "cables", .3),
    (b(12), b(14), "*TRES VIDAS", 0), (b(14), b(19), "pala", 0), (b(19), b(21), "quemar", .5),
    (b(21), b(24), "maletero", .1), (b(24), b(27), "puerto", .2), (b(27), b(31), "huida", .2), (b(31), b(35), "choque", 0),
    (CORTE + .7, CORTE + 3.8, "traicion", 0), (CORTE + 3.8, CORTE + 6.3, "marcos", 0),
    (CORTE + 6.3, CORTE + 8.9, "patio", .2), (CORTE + 8.9, CORTE + 10.9, "valla", .3),
    (CORTE + 10.9, FIN - .35, "granja", .2), (FIN, TOTAL, "final", 0)]
# (segundo, fichero de voz, volumen, subtítulo)
VOCES = [
    (.5, "d4a5514ffd", 1, "Marcos: Buenos días, compañero. Café, placa y a la calle. Lo de siempre."),
    (6.7, "c0918dba12", 1, "Marcos es mi mejor amigo. Es también quien mejor me conoce.\nEso es un problema."),
    (13.2, "98ad06ade9", 1.15, "El uniforme, en el armario.\nLa ley ya tuvo su oportunidad con ellos."),
    (b(14.3), "9c74e6b667", 1.15, "Marcos: El asesino conoce nuestros turnos de patrulla.\n¿Quién puede saber eso?"),
    (CORTE + 1.2, "abdd9a25dd", 1, "Marcos: Los he llamado yo."),
    (CORTE + 2.9, "b7418b8b01", 1, "Marcos..."),
    (CORTE + 4.1, "bb33a8481c", 1, "Marcos: Creo que llevo años desayunando\ncon alguien a quien no conozco."),
    (CORTE + 7.9, "111e7751ba", 1, "Módulo de alta seguridad.\nDicen que nadie ha salido de aquí andando.")]
# (segundo, sonido, volumen, duración o None, tono)
EFECTOS = [
    (0, "ambiente_dia", .35, 13.2, 1), (4.2, "motor", .30, 3.1, 1.25), (4.2, "sirena", .22, 3.1, 1),
    (13.25, "lluvia", .30, b(12) - 13.25, 1), (GOLPE, "trueno", .9, None, 1),
    (b(10.3), "cizalla", .5, None, 1), (b(11.3), "cortocircuito", .4, None, 1),
    (b(14), "ambiente_noche", .3, 3.3, 1), (b(14.6), "pala", .6, None, 1), (b(16), "tierra", .6, None, 1), (b(17.2), "pala", .6, None, .95),
    (b(19), "mechero", .6, None, 1), (b(21), "lluvia", .25, b(24) - b(21), 1), (b(22.4), "maletero", .7, None, 1),
    (b(25.4), "chapuzon", .8, None, 1), (b(27), "lluvia", .25, b(35) - b(27), 1), (b(27), "sirena", .32, 2.66, 1),
    (b(31), "motor", .4, 1.0, 1.35), (CORTE + .1, "lluvia", .16, 6.2, 1), (CORTE + .2, "latido", .5, None, 1),
    (CORTE + 6.3, "ambiente_noche", .25, 4.6, 1), (CORTE + 9.2, "cizalla", .55, None, 1), (CORTE + 10.2, "cizalla", .55, None, .95),
    (CORTE + 10.9, "ambiente_campo", .4, 2.8, 1), (FIN, "trueno", .8, None, .9), (FIN, "lluvia", .22, 6.2, 1)]
PASOS = [(.2, 4.0, .55, .22), (b(5), b(10), .56, .2), (b(27), b(31), .30, .3), (CORTE + 11, FIN - .4, .6, .1)]


def sonido() -> pathlib.Path:
    n = int(TOTAL * SR)

    def leer(p, tono=1.0):
        f = ["-af", f"asetrate={int(SR * tono)},aresample={SR}"] if tono != 1 else []
        x = subprocess.run(["ffmpeg", "-v", "error", "-i", str(p), "-ac", "2", "-ar", str(SR), *f, "-f", "f32le", "-"], check=True, capture_output=True).stdout
        return np.frombuffer(x, np.float32).reshape(-1, 2).copy()

    def pon(pista, x, t, g):
        i = int(t * SR)
        x = x[:max(0, n - i)]
        pista[i:i + len(x)] += x * g

    musica, voz, fx = (np.zeros((n, 2), np.float32) for _ in range(3))
    pon(musica, leer(MUSICA), 0, .62)
    for t, f, g, _ in VOCES:
        pon(voz, leer(R / f"voces/{f}.ogg"), t, 1.25 * g)
    busca = lambda s: next(R.glob(f"sonidos/{s}.*[!t]"), None) or next(p for p in R.glob(f"sonidos/{s}.*") if p.suffix in (".ogg", ".wav"))
    efectos = list(EFECTOS) + [(t, "paso", g, None, .94 + .12 * (k % 3) / 2) for a, z, c, g in PASOS for k, t in enumerate(np.arange(a, z, c))]
    choque = PLANOS / "choque" / "golpe.txt"
    efectos.append((b(31) + (float(choque.read_text()) if choque.exists() else .8), "choque", 1.0, None, 1))
    for t, s, g, d, tono in efectos:
        x = leer(busca(s), tono)
        if d:
            x = np.tile(x, (int(d * SR / len(x)) + 1, 1))[:int(d * SR)]
            r = min(len(x) // 3, int(.15 * SR))
            x[:r] *= np.linspace(0, 1, r)[:, None]
            x[-r:] *= np.linspace(1, 0, r)[:, None]
        pon(fx, x, t, g)
    # la música y los efectos bajan mientras alguien habla
    e = np.abs(voz).max(1)
    k = int(.25 * SR)
    e = np.convolve(np.minimum(e * 12, 1), np.ones(k) / k, "same")
    m = musica * (1 - .58 * e)[:, None] + fx * (1 - .45 * e)[:, None] + voz
    m = np.tanh(m * .95)
    f = int(.9 * SR)
    m[-f:] *= np.linspace(1, 0, f)[:, None]
    o = SALIDA.with_suffix(".wav")
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", "-", "-af", "loudnorm=I=-15:TP=-1.5:LRA=12", "-ar", "48000", str(o)], input=m.astype(np.float32).tobytes(), check=True)
    return o


letra = lambda t, peso="Bold": ImageFont.truetype(f"/usr/share/fonts/opentype/inter/InterDisplay-{peso}.otf", t)


def ancho(f, t, sep):
    return sum(f.getlength(c) + sep for c in t) - sep


def escribe(d, x, y, t, f, sep, col):
    for c in t:
        d.text((x, y), c, font=f, fill=col, anchor="ls")
        x += f.getlength(c) + sep


def sombra(capa, radio=9):
    a = capa.getchannel("A").filter(ImageFilter.GaussianBlur(radio)).point(lambda v: min(255, int(v * 1.7)))
    s = Image.new("RGBA", capa.size, (0, 0, 0, 0))
    s.putalpha(a)
    return Image.alpha_composite(s, capa)


def cartel(t):
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    f = letra(150, "Black")
    escribe(ImageDraw.Draw(im), (W - ancho(f, t, 26)) / 2, H / 2 + 54, t, f, 26, (245, 245, 245, 255))
    return im


def titulo():
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    f = letra(190, "Black")
    w1, w2 = ancho(f, "DOBLE", 14), ancho(f, "TURNO", 14)
    x = (W - w1 - w2 - 64) / 2
    escribe(d, x, 800, "DOBLE", f, 14, (248, 248, 248, 255))
    escribe(d, x + w1 + 64, 800, "TURNO", f, 14, (255, 194, 64, 255))
    return sombra(im, 16)


def pie():
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    for t, y, s, q, c in [("De día, la placa. De noche, la capucha.", 880, 46, "Medium", (240, 240, 240, 255)), ("Android  ·  Windows  ·  Software libre  ·  Beta 0.5", 950, 34, "Medium", (205, 205, 205, 255))]:
        d.text((W / 2, y), t, font=letra(s, q), fill=c, anchor="ms")
    return sombra(im)


def subtitulo(t):
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    l = t.split("\n")
    for k, x in enumerate(l):
        y = 1000 - 56 * (len(l) - 1 - k)
        f = letra(42, "Medium")
        if ": " in x and k == 0 and x.startswith("Marcos"):
            q, x = x.split(": ", 1)
            a = f.getlength(q + "  ")
            p = (W - a - f.getlength(x)) / 2
            d.text((p, y), q, font=f, fill=(255, 194, 64, 255), anchor="ls")
            d.text((p + a, y), x, font=f, fill=(255, 255, 255, 255), anchor="ls")
        else:
            d.text((W / 2, y), x, font=f, fill=(255, 255, 255, 255), anchor="ms")
    return sombra(im)


def imagen(wav):
    dur = lambda f: float(subprocess.check_output(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", str(R / f"voces/{f}.ogg")]))
    subs = [(t, t + dur(f) + .25, subtitulo(s)) for t, f, _, s in VOCES]
    for k in range(len(subs) - 1):
        subs[k] = (subs[k][0], min(subs[k][1], subs[k + 1][0]), subs[k][2])
    TI, PI = titulo(), pie()
    carteles = {p: cartel(p[1:]) for _, _, p, _ in MONTAJE if p[0] == "*"}
    listas = {p: sorted((PLANOS / p).glob("*.jpg")) for _, _, p, _ in MONTAJE if p[0] != "*"}
    negro = Image.new("RGB", (W, H))
    rng = np.random.default_rng(3)
    grano = [Image.fromarray(np.clip(rng.normal(128, 3, (H, W)), 0, 255).astype(np.uint8)).convert("RGB") for _ in range(6)]

    def opaca(c, a):
        if a >= 1:
            return c
        c = c.copy()
        c.putalpha(c.getchannel("A").point(lambda v: int(v * a)))
        return c

    def uno(i):
        t = (i + .5) / FPS
        im = negro.copy()
        for a, z, p, de in MONTAJE:
            if not a <= t < z:
                continue
            if p[0] == "*":
                q = 1 + .05 * (t - a) / (z - a)
                c = carteles[p]
                c = c.resize((int(W * q), int(H * q)), Image.BICUBIC)
                im.paste(c, ((W - c.width) // 2, (H - c.height) // 2), c)
                break
            l = listas[p]
            k = int((t - a + de) * FPS)
            if k >= len(l) + 2:
                raise SystemExit(f"{p}: faltan fotogramas ({k} de {len(l)})")
            im = Image.open(l[min(k, len(l) - 1)]).convert("RGB").resize((W, H), Image.LANCZOS).filter(ImageFilter.UnsharpMask(1.6, 45, 2))
            if p == "final":
                im = im.point(lambda v: int(v * .82))
            break
        im = ImageChops.add(im, grano[i % 6], 1, -128)
        f = min(1, t / .9)
        if CORTE + .7 <= t < CORTE + 1.3:
            f = (t - CORTE - .7) / .6
        if t > TOTAL - .9:
            f = max(0, (TOTAL - t) / .9)
        if f < 1:
            im = im.point(lambda v: int(v * f))
        for a, z, c in subs:
            if a <= t < z:
                im.paste(c, (0, 0), c)
        for c, a in ((TI, FIN + .1), (PI, FIN + 1.4)):
            if t >= a:
                q = opaca(c, min(1, (t - a) / .35) * f)
                im.paste(q, (0, 0), q)
        return im.tobytes()

    n = int(TOTAL * FPS)
    p = subprocess.Popen(["ffmpeg", "-v", "error", "-y", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{W}x{H}", "-r", str(FPS), "-i", "-", "-i", str(wav),
        "-vf", "scale=out_color_matrix=bt709:out_range=tv,format=yuv420p", "-c:v", "libx264", "-preset", "medium", "-crf", "21", "-maxrate", "9M", "-bufsize", "18M", "-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "bt709",
        "-c:a", "aac", "-b:a", "192k", "-shortest", "-movflags", "+faststart", str(SALIDA)], stdin=subprocess.PIPE)
    with ThreadPoolExecutor(4) as e:
        for g in range(0, n, 48):
            for x in e.map(uno, range(g, min(n, g + 48))):
                p.stdin.write(x)
    p.stdin.close()
    if p.wait():
        raise SystemExit("ffmpeg ha fallado")


o = SALIDA.with_suffix(".wav") if MODO == "solo_imagen" else sonido()
if MODO != "solo_sonido":
    imagen(o)
print("tráiler de %.1f s; golpe %.2f, corte %.2f, final %.2f" % (TOTAL, GOLPE, CORTE, FIN))
