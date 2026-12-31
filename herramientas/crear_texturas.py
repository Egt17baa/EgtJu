# SPDX-License-Identifier: AGPL-3.0-or-later
"""Genera las texturas del juego (color + relieve) y el atlas de rotulos. Todas son repetibles sin costura.
Uso: python herramientas/crear_texturas.py juego/texturas      (necesita numpy y pillow)"""
import numpy as np, os, sys, glob
from PIL import Image, ImageDraw, ImageFont, ImageFilter
S = sys.argv[-1]; os.makedirs(S, exist_ok=True); N = 512; g = np.random.default_rng(11)

def ruido(exp, n=N, lo=1, hi=None):
    """Ruido espectral 1/f^exp, periodico por construccion, normalizado a 0..1."""
    f = np.fft.fft2(g.normal(size=(n, n))); k = np.hypot(*np.meshgrid(np.fft.fftfreq(n) * n, np.fft.fftfreq(n) * n)); k[0, 0] = 1
    m = (k >= lo) * (k <= (hi or n)) / k ** exp; r = np.fft.ifft2(f * m).real
    a, b = np.percentile(r, [.5, 99.5]); return np.clip((r - a) / (b - a), 0, 1)
def voronoi(c):
    p = g.random((c, 2)) * N; y, x = np.mgrid[:N, :N]; d = np.full((2, N, N), 1e9)
    for px, py in p:
        dx = np.abs(x - px); dy = np.abs(y - py); q = np.hypot(np.minimum(dx, N - dx), np.minimum(dy, N - dy))
        d[1] = np.where(q < d[0], d[0], np.minimum(d[1], q)); d[0] = np.minimum(d[0], q)
    return d[1] - d[0]
def relieve(h, fuerza, n):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * fuerza; dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * fuerza
    v = np.dstack([-dx, dy, np.ones_like(h)]); v /= np.linalg.norm(v, axis=2, keepdims=True)
    Image.fromarray(((v * .5 + .5) * 255).astype("u1")).save(f"{S}/{n}_n.png", optimize=True)
def color(a, n):
    if a.ndim == 2: a = np.dstack([a] * 3)
    Image.fromarray((np.clip(a, 0, 1) * 255).astype("u1")).save(f"{S}/{n}.png", optimize=True)
def tono(v, c): return v[..., None] * np.array(c)

y, x = np.mgrid[:N, :N]
b, m, f = ruido(1.6), ruido(1.0, lo=4), ruido(.2, lo=40)
# asfalto: arido fino, manchas grandes y grietas
gr = np.clip(voronoi(9) / 2.2, 0, 1); zona = ruido(1.8, hi=6) > .62; gr = np.where(zona, gr, 1)
h = f * .6 + m * .4 - (1 - gr) * .8
color(.62 + .2 * f + .16 * (b - .5) - .28 * (1 - gr), "asfalto"); relieve(h, 2.2, "asfalto")
# losa de acera: 4 x 4 baldosas
def rejilla(cx, cy, j, traba=False):
    ty, tx = N / cy, N / cx; fila = (y // ty).astype(int); xx = (x + (fila % 2) * tx / 2 * traba) % N
    col = (xx // tx).astype(int); bx = np.minimum(xx % tx, tx - xx % tx); by = np.minimum(y % ty, ty - y % ty)
    return fila, col, np.clip(np.minimum(bx, by) / j, 0, 1)
fi, co, j = rejilla(4, 4, 4); t = g.random((4, 4))[fi, co]
color((.7 + .12 * t + .1 * (m - .5) + .1 * (b - .5) + .06 * f) * (.62 + .38 * j), "losa"); relieve(j * 1.2 + f * .25 + m * .2, 2.0, "losa")
# ladrillo a soga
fi, co, j = rejilla(6, 16, 3.5, True); t = g.random((16, 6))[fi, co]
la = tono(.62 + .34 * t + .16 * (m - .5) + .08 * f, (1, .96, .93)); mo = tono(.8 + .1 * f, (1.15, 1.12, 1.05))
color(la * j[..., None] + mo * (1 - j[..., None]), "ladrillo"); relieve(j * 1.6 + m * .35 + f * .2, 2.4, "ladrillo")
# hormigon con juntas y chorretones; revoco; hierba; madera; teja; tela
fi, co, j = rejilla(1, 1, 3); ch = np.repeat(ruido(1.2, lo=3)[:1], N, 0) * (.4 + .6 * b)
color((.72 + .14 * (b - .5) + .1 * (m - .5) - .1 * ch + .05 * f) * (.8 + .2 * j), "hormigon"); relieve(j + m * .3 + f * .15, 1.6, "hormigon")
color(.78 + .1 * (b - .5) + .08 * (m - .5) + .06 * f, "revoco"); relieve(f * .5 + m * .5, 1.8, "revoco")
he = ruido(.35, lo=20); color(np.dstack([.55 + .3 * he + .25 * (b - .5), .6 + .35 * he + .12 * (b - .5), .45 + .25 * he]), "hierba"); relieve(he, 3, "hierba")
v = np.sin((x / N * 2 * np.pi * 14) + 7 * np.repeat(ruido(1.4, hi=8)[:, :1], N, 1) + 3 * b); p = np.clip(np.minimum(x % 128, 128 - x % 128) / 3, 0, 1)
color(tono((.68 + .12 * v * .6 + .1 * g.random(4)[x // 128] + .06 * f) * (.55 + .45 * p), (1, .95, .88)), "madera"); relieve(p + v * .12, 2, "madera")
o = np.abs(np.sin(x / N * np.pi * 8)); q = (y % 64) / 64; color(tono((.55 + .3 * o) * (.65 + .35 * q) + .12 * (m - .5), (1, .95, .9)), "teja"); relieve(o * 2 + q * 1.5, 4, "teja")
te = (np.sin(x * np.pi / 4) * np.sin(y * np.pi / 4)); color(.86 + .07 * te + .1 * (b - .5), "tela"); relieve(te * .3 + b * 1.5, 1.6, "tela")
im = np.dstack([ruido(1.7, 256), ruido(1.3, 256, 3), ruido(2.2, 256)]); color(im, "nubes")

# --- Rotulos: 4 x 4 celdas de 512 x 256 ---
fuente = next(iter(sorted(glob.glob("/usr/share/fonts/**/*Sans*Bold.ttf", recursive=True)) or glob.glob("/usr/share/fonts/**/*.ttf", recursive=True)))
R = [("BAR ROMA", "#ff5a3c"), ("HOTEL", "#ffc247"), ("FARMACIA", "#3cff8a"), ("24 HORAS", "#49c8ff"), ("CINE LUX", "#ff4fa3"), ("PIZZA", "#ff7a2e"),
     ("TATTOO", "#b56bff"), ("LIBRERÍA", "#ffe08a"), ("BANCO ALMUDENA", "#5fa8ff"), ("KARAOKE", "#ff3f6e"), ("CAFÉ PUERTO", "#ffb066"), ("GIMNASIO", "#7dff5c")]
A = Image.new("RGB", (2048, 1024), "black")
def texto(d, xy, t, tam, c, ancho=460):
    while tam > 14 and d.textlength(t, font=ImageFont.truetype(fuente, tam)) > ancho: tam -= 2
    d.text(xy, t, font=ImageFont.truetype(fuente, tam), fill=c, anchor="mm")
for i, (t, c) in enumerate(R):
    z = Image.new("RGB", (512, 256), "#0a0b10"); d = ImageDraw.Draw(z)
    d.rounded_rectangle((16, 16, 495, 239), 26, outline=c, width=7); texto(d, (256, 128), t, 118, c, 430)
    halo = z.filter(ImageFilter.GaussianBlur(11)); z = Image.fromarray(np.clip(np.asarray(z, float) + np.asarray(halo, float) * .8, 0, 255).astype("u1"))
    A.paste(z, ((i % 4) * 512, (i // 4) * 256))
C = [("#c22d25", "SE BUSCA", "¿Has visto al Justiciero?"), ("#1d4e89", "POLICÍA DE NUEVA ALMUDENA", "Dormimos poco para que tú duermas"),
     ("#d9a62e", "PATATAS DEL VALLE", "Lejos de todo. Cerca de ti."), ("#2d2f3a", "ABOGADOS CANO & RUIZ", "Todos merecen salir libres")]
for i, (c, a, e) in enumerate(C):
    z = Image.new("RGB", (512, 256), c); d = ImageDraw.Draw(z); d.rectangle((0, 178, 512, 256), fill="#f2ede0")
    texto(d, (256, 92), a, 80, "#ffffff"); texto(d, (256, 217), e, 34, "#1b1b1f"); A.paste(z, (i * 512, 768))
A.save(f"{S}/rotulos.png", optimize=True)

# --- Icono: placa de policia partida, mitad sol y mitad sombra ---
W = 1024; M = 512; im = Image.new("RGB", (W, W), "#e9b43c"); d = ImageDraw.Draw(im); d.rectangle((M, 0, W, W), fill="#0b0d14")
def estrella(r1, r2, n=5): return [(M + (r1 if i % 2 == 0 else r2) * np.sin(i * np.pi / n), M - 10 - (r1 if i % 2 == 0 else r2) * np.cos(i * np.pi / n)) for i in range(2 * n)]
def partido(forma, izq, der):
    k = Image.new("L", (W, W)); forma(ImageDraw.Draw(k)); c = Image.new("RGB", (W, W), izq); c.paste(der, (M, 0, W, W)); im.paste(c, (0, 0), k)
partido(lambda q: [q.polygon(estrella(370, 185), fill=255)] + [q.ellipse((a - 42, b - 42, a + 42, b + 42), fill=255) for a, b in estrella(370, 185)[::2]], "#14284f", "#b3161b")
partido(lambda q: q.ellipse((M - 150, M - 160, M + 150, M + 140), fill=255), "#e9b43c", "#0b0d14")
partido(lambda q: q.polygon([(M - 26, M - 110), (M + 26, M - 110), (M + 26, M + 20), (M, M + 95), (M - 26, M + 20)], fill=255), "#14284f", "#e8e6df")
im.resize((512, 512), Image.LANCZOS).save(os.path.join(S, "..", "icono.png"))
