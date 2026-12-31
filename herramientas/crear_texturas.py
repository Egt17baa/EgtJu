# SPDX-License-Identifier: AGPL-3.0-or-later
"""Genera el atlas de rótulos y el mapa de charcos (las demás texturas salen de importar_escaneos.py).
Uso: python herramientas/crear_texturas.py juego/texturas      (necesita numpy y pillow)"""
import numpy as np, os, sys, glob
from PIL import Image, ImageDraw, ImageFont, ImageFilter
S = sys.argv[-1]; os.makedirs(S, exist_ok=True); N = 512; g = np.random.default_rng(11)

def ruido(exp, n=N, lo=1, hi=None):
    """Ruido espectral 1/f^exp, periodico por construccion, normalizado a 0..1."""
    f = np.fft.fft2(g.normal(size=(n, n))); k = np.hypot(*np.meshgrid(np.fft.fftfreq(n) * n, np.fft.fftfreq(n) * n)); k[0, 0] = 1
    m = (k >= lo) * (k <= (hi or n)) / k ** exp; r = np.fft.ifft2(f * m).real
    a, b = np.percentile(r, [.5, 99.5]); return np.clip((r - a) / (b - a), 0, 1)
def color(a, n):
    if a.ndim == 2: a = np.dstack([a] * 3)
    Image.fromarray((np.clip(a, 0, 1) * 255).astype("u1")).save(f"{S}/{n}.png", optimize=True)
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
