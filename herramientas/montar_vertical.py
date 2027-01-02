# SPDX-License-Identifier: AGPL-3.0-or-later
"""Monta el tráiler vertical (1080 x 1920) con los planos de pruebas/trailer_vertical.gd.
Uso: python montar_vertical.py <carpeta_de_planos> <musica> <salida.mp4>
Los cortes van con la música: golpe en GOLPE y compases de 4 tiempos a 140 pulsaciones."""
import pathlib, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

R = pathlib.Path(__file__).resolve().parents[1] / "juego"
PLANOS, MUSICA, SALIDA = (pathlib.Path(a) for a in sys.argv[1:4])
FPS, W, H, SR = 24, 1080, 1920, 48000
DESDE, GOLPE = 3.40, 4.34          # por dónde entra la música y cuándo cae el golpe
C = 4 * 60 / 140
c = lambda n: GOLPE + n * C
FIN, TOTAL = c(12), 27.8
BLANCO, AMBAR, ROJO = (250, 250, 250), (255, 194, 64), (255, 62, 48)
# (entrada, salida, plano, segundo del plano en que empieza)
LISTO = .34                        # los primeros fotogramas salen con los colores sin asentar
MONTAJE = [(0, c(0), "v_placa", LISTO), (c(0), c(1), "v_capucha", LISTO), (c(1), c(2), "v_acecho", LISTO), (c(2), c(3), "v_persecucion", LISTO), (c(3), c(4), "v_choque", LISTO),
    (c(4), c(5), "v_helicoptero", LISTO), (c(5), c(6), "v_lancha", LISTO), (c(6), c(7), "v_huida", LISTO), (c(7), c(8), "v_reja", LISTO), (c(8), c(9), "v_modulo", LISTO),
    (c(9), c(9.5), "v_choque", 1.55), (c(9.5), c(10), "v_huida", 1.7), (c(10), c(10.5), "v_helicoptero", 1.7), (c(10.5), c(11), "v_persecucion", 1.4)]
MONTAJE += [(c(11 + k / 8), c(11 + (k + 1) / 8), ("v_placa", "v_capucha")[k % 2], 3.0 + k * .15 if k % 2 == 0 else 1.0 + k * .12) for k in range(8)] + [(FIN, TOTAL, "v_final", LISTO)]
# (entrada, salida, líneas: (texto, tamaño, color), altura)
TEXTOS = [(.15, 1.0, [("EL ASESINO CONOCE", 84, BLANCO)], 1330), (1.0, 2.35, [("NUESTROS TURNOS", 84, BLANCO), ("DE PATRULLA", 84, BLANCO)], 1290),
    (2.45, 4.3, [("¿QUIÉN PUEDE", 92, BLANCO), ("SABER ESO?", 92, AMBAR)], 1290), (c(0) + .04, c(1) - .1, [("YO", 420, ROJO)], 1400),
    (c(1), c(2), [("DE NOCHE", 96, BLANCO), ("LA CAPUCHA", 136, ROJO)], 1290), (c(2), c(3), [("DE DÍA", 96, BLANCO), ("LA PLACA", 150, AMBAR)], 1290),
    (c(4), c(5), [("POR AIRE", 150, BLANCO)], 1380), (c(5), c(6), [("POR MAR", 150, BLANCO)], 1380), (c(6), c(7), [("3 VIDAS", 190, ROJO)], 1380),
    (c(7), c(8), [("Y SI TE PILLAN", 104, BLANCO)], 1380), (c(8), c(9), [("NADIE HA SALIDO", 92, BLANCO), ("DE AQUÍ", 150, ROJO)], 1270)]
VOCES = [(.05, "9c74e6b667", 1.25), (c(7) + .1, "111e7751ba", 1.15)]
EFECTOS = [(0, "ambiente_dia", .25, 4.3, 1), (c(0), "trueno", .8, None, 1), (c(1), "lluvia", .16, C, 1), (c(2), "sirena", .22, C, 1), (c(2), "motor", .3, C, 1.3),
    (c(5), "motor", .25, C, .8), (c(6), "sirena", .2, C, 1), (c(6), "lluvia", .16, C, 1), (c(10.5), "sirena", .22, C / 2, 1), (FIN, "trueno", 1.0, None, .85), (FIN, "lluvia", .2, TOTAL - FIN, 1)]


def leer(p, tono=1.0, desde=0.0):
    f = ["-af", f"asetrate={int(SR * tono)},aresample={SR}"] if tono != 1 else []
    x = subprocess.run(["ffmpeg", "-v", "error", "-ss", str(desde), "-i", str(p), "-ac", "2", "-ar", str(SR), *f, "-f", "f32le", "-"], check=True, capture_output=True).stdout
    return np.frombuffer(x, np.float32).reshape(-1, 2).copy()


def sonido():
    n = int(TOTAL * SR)
    musica, voz, fx = (np.zeros((n, 2), np.float32) for _ in range(3))

    def pon(pista, x, t, g):
        i = int(t * SR); x = x[:max(0, n - i)]; pista[i:i + len(x)] += x * g

    pon(musica, leer(MUSICA, 1, DESDE), 0, .85)
    for t, f, g in VOCES:
        pon(voz, leer(R / f"voces/{f}.ogg"), t, 1.25 * g)
    busca = lambda s: next(p for p in R.glob(f"sonidos/{s}.*") if p.suffix in (".ogg", ".wav"))
    golpe = PLANOS / "v_choque" / "golpe.txt"
    ef = EFECTOS + [(c(3) + (float(golpe.read_text()) if golpe.exists() else .7) - LISTO, "choque", 1.0, None, 1)]
    for t, s, g, d, tono in ef:
        x = leer(busca(s), tono)
        if d:
            x = np.tile(x, (int(d * SR / len(x)) + 1, 1))[:int(d * SR)]; r = min(len(x) // 3, int(.08 * SR))
            x[:r] *= np.linspace(0, 1, r)[:, None]; x[-r:] *= np.linspace(1, 0, r)[:, None]
        pon(fx, x, t, g)
    e = np.abs(voz).max(1); k = int(.15 * SR); e = np.convolve(np.minimum(e * 12, 1), np.ones(k) / k, "same")
    m = np.tanh((musica * (1 - .5 * e)[:, None] + fx * (1 - .5 * e)[:, None] + voz) * .95)
    f = int(.8 * SR); m[-f:] *= np.linspace(1, 0, f)[:, None]
    o = SALIDA.with_suffix(".wav")
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", "-", "-af", "loudnorm=I=-14:TP=-1.5:LRA=11", "-ar", str(SR), str(o)], input=m.astype(np.float32).tobytes(), check=True)
    return o


letra = lambda t, peso="Black": ImageFont.truetype(f"/usr/share/fonts/opentype/inter/InterDisplay-{peso}.otf", t)


def sombra(capa, radio=14):
    a = capa.getchannel("A").filter(ImageFilter.GaussianBlur(radio)).point(lambda v: min(235, int(v * 1.6)))
    s = Image.new("RGBA", capa.size, (0, 0, 0, 0)); s.putalpha(a)
    return Image.alpha_composite(s, capa)


def rotulo(lineas, base):
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0)); d = ImageDraw.Draw(im); y = base
    for k, (t, s, col) in enumerate(lineas):
        f = letra(s)
        while f.getlength(t) > 900:      # la derecha y el pie los tapan los botones de la aplicación
            s -= 2; f = letra(s)
        y += 0 if k == 0 else int(s * 1.02)
        d.text((W / 2 - 20, y), t, font=f, fill=(*col, 255), anchor="ms")
    return sombra(im)


def titulo():
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    for t, y, s, col in (("DOBLE", 1210, 236, BLANCO), ("TURNO", 1410, 228, AMBAR)):
        d.text((W / 2, y), t, font=letra(s), fill=(*col, 255), anchor="ms")
    return sombra(im, 20)


def pie():
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    for t, y, s in (("Android y Windows · Software libre", 1480, 42), ("En desarrollo", 1535, 36)):
        d.text((W / 2, y), t, font=letra(s, "Medium"), fill=(235, 235, 235, 255), anchor="ms")
    return sombra(im)


def imagen(wav):
    rot = [(a, z, rotulo(l, y)) for a, z, l, y in TEXTOS]
    TI, PI = titulo(), pie()
    listas = {p: sorted((PLANOS / p).glob("*.jpg")) for _, _, p, _ in MONTAJE}
    rng = np.random.default_rng(3)
    grano = [Image.fromarray(np.clip(rng.normal(128, 2.5, (H, W)), 0, 255).astype(np.uint8)).convert("RGB") for _ in range(6)]
    yy, xx = np.mgrid[0:H, 0:W]; v = 1 - .38 * np.clip(np.hypot((xx - W / 2) / (W * .75), (yy - H / 2) / (H * .62)) - .45, 0, 1)
    vin = Image.fromarray((v * 255).astype(np.uint8)).convert("RGB")
    cortes = [a for a, *_ in MONTAJE if c(0) <= a < c(11)] + [FIN]

    def capa(im, x, q, a):
        if q != 1:
            x = x.resize((int(W * q), int(H * q)), Image.BICUBIC)
        if a < 1:
            x = x.copy(); x.putalpha(x.getchannel("A").point(lambda v: int(v * a)))
        im.paste(x, ((W - x.width) // 2, int((H - x.height) * .7)), x)

    def uno(i):
        t = (i + .5) / FPS
        a, z, p, de = next(m for m in MONTAJE if m[0] <= t < m[1] or m[1] == TOTAL)
        l = listas[p]; k = int(((t - a) * min(1, (len(l) / FPS - de) / (z - a)) + de) * FPS)      # si falta un pelo, algo más despacio
        if k >= len(l) + 3:
            raise SystemExit(f"{p}: faltan fotogramas ({k} de {len(l)})")
        im = Image.open(l[min(k, len(l) - 1)]).convert("RGB")
        if im.size != (W, H):
            im = im.resize((W, H), Image.LANCZOS)
        d = min((t - x for x in cortes if t >= x), default=9)
        q = 1 + .07 * np.exp(-d * 11)      # tirón de cámara en cada corte
        if q > 1.004:
            w, h = W / q, H / q; im = im.resize((W, H), Image.BICUBIC, ((W - w) / 2, (H - h) / 2, (W + w) / 2, (H + h) / 2))
        im = im.point([min(255, max(0, int((x / 255 + .07 * np.sin((x / 255 - .5) * 2 * np.pi) ) * 255))) for x in range(256)] * 3)
        if p in ("v_modulo", "v_reja"):
            im = im.point(lambda x: min(255, int(255 * (x / 255) ** .82)))
        im = ImageChops.multiply(im, vin)
        if p == "v_final":
            im = im.point(lambda x: int(x * .78))
        im = ImageChops.add(im, grano[i % 6], 1, -128)
        if d < .13 and (abs(t - d - c(0)) < .01 or abs(t - d - FIN) < .01 or abs(t - d - c(9)) < .01):      # destello en los golpes
            im = Image.blend(im, Image.new("RGB", (W, H), (255, 255, 255)), .85 * (1 - d / .13))
        for a2, z2, x in rot:
            if a2 <= t < z2:
                e = t - a2; capa(im, x, 1 + .35 * np.exp(-e * 22), min(1, e / .05))
        if t >= FIN + .1:
            capa(im, TI, 1 + .5 * np.exp(-(t - FIN - .1) * 14), 1)
        if t >= FIN + .8:
            capa(im, PI, 1, min(1, (t - FIN - .8) / .3))
        if t > TOTAL - .5:
            f = max(0, (TOTAL - t) / .5); im = im.point(lambda x: int(x * f))
        return im.tobytes()

    n = int(TOTAL * FPS)
    p = subprocess.Popen(["ffmpeg", "-v", "error", "-y", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{W}x{H}", "-r", str(FPS), "-i", "-", "-i", str(wav), "-vf", "scale=out_color_matrix=bt709:out_range=tv,format=yuv420p",
        "-c:v", "libx264", "-preset", "medium", "-crf", "18", "-maxrate", "14M", "-bufsize", "28M", "-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "bt709", "-c:a", "aac", "-b:a", "192k", "-shortest", "-movflags", "+faststart", str(SALIDA)], stdin=subprocess.PIPE)
    with ThreadPoolExecutor(3) as e:
        for g in range(0, n, 36):
            for x in e.map(uno, range(g, min(n, g + 36))):
                p.stdin.write(x)
    p.stdin.close()
    if p.wait():
        raise SystemExit("ffmpeg ha fallado")


imagen(sonido())
print("tráiler vertical de %.1f s" % TOTAL)
