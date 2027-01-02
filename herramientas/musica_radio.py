# SPDX-License-Identifier: AGPL-3.0-or-later
"""Compone y sintetiza la música de la radio del coche: dos temas de pop, dos de reguetón y dos de hip-hop.
Todo sale de este programa: ni muestras ni melodías de nadie. Uso: python musica_radio.py <ffmpeg> [tema...]"""
import numpy as np, subprocess, sys, os
from multiprocessing import Pool
R = 32000
MAYOR, MENOR = [0, 2, 4, 5, 7, 9, 11], [0, 2, 3, 5, 7, 8, 10]
def hz(m): return 440 * 2 ** ((m - 69) / 12)


class Tema:
    def __init__(s, bpm, compases, semilla, columpio=0.0):
        s.p, s.c, s.sw = 60 / bpm, compases, columpio
        s.n = int(round(compases * 4 * s.p * R))
        s.g = np.random.default_rng(semilla)
        s.pistas = {k: np.zeros((s.n, 2)) for k in ("bateria", "bajo", "fondo", "voz")}
        s.ruido = s.g.normal(0, 1, R * 2)
    def t(s, d): return np.arange(int(d * R)) / R
    def pon(s, x, pulso, v=1.0, en="bateria", pan=0.0):
        e = pulso * 4 % 2                       # las semicorcheas pares llegan tarde si el tema va columpiado
        i = int((pulso + (s.sw if 0.9 < e < 1.1 else 0)) * s.p * R) + np.arange(len(x))
        i %= s.n                                # lo que sobra vuelve al principio y el bucle no se nota
        np.add.at(s.pistas[en], (i, 0), x * v * (1 - max(pan, 0))); np.add.at(s.pistas[en], (i, 1), x * v * (1 + min(pan, 0)))
    def bombo(s, largo=.3, f=46, clic=.25):
        t = s.t(largo); return np.sin(2 * np.pi * (f * t + 7 * (1 - np.exp(-t * 38)))) * np.exp(-t * 3.4 / largo) + clic * s.ruido[:len(t)] * np.exp(-t * 380)
    def caja(s, tono=185, aire=.16):
        t = s.t(.24); r = np.diff(s.ruido[:len(t) + 1]); return .55 * np.sin(2 * np.pi * tono * t) * np.exp(-t * 26) + .5 * r * np.exp(-t / aire * 2.6)
    def palma(s):
        t = s.t(.22); r = np.convolve(s.ruido[100:len(t) + 100], [1, 0, -1], "same"); e = sum(np.where(t >= o, np.exp(-(t - o) * (150 if o < .02 else 20)), 0) for o in (0, .011, .022)); return .33 * r * e
    def plato(s, largo=.05): t = s.t(largo); return np.diff(np.diff(s.ruido[:len(t) + 2])) * np.exp(-t * 4 / largo) * .22
    def aro(s): t = s.t(.06); return (np.sin(2 * np.pi * 1720 * t) + .6 * np.sin(2 * np.pi * 2480 * t)) * np.exp(-t * 90)
    def bajo(s, m, d, sucio=1.6, cae=1.5):
        t = s.t(d); return np.tanh(sucio * (np.sin(2 * np.pi * hz(m) * t) + .25 * np.sin(4 * np.pi * hz(m) * t))) * np.minimum(t * 220, 1) * np.minimum((d - t) * 60, 1) * np.exp(-t * cae)
    def sierra(s, f, t, k=14):
        return sum(np.sin(2 * np.pi * f * n * t + n) / n for n in range(1, k) if f * n < 9000)
    def colchon(s, ms, d, brillo=7):
        t = s.t(d); x = np.zeros((len(t), 2))
        for m in ms:
            for c, de in ((0, -.05), (1, .06)): x[:, c] += s.sierra(hz(m + de), t, brillo)
        return x * (np.minimum(t * 5, 1) * np.minimum((d - t) * 6, 1))[:, None]
    def tecla(s, m, d, fuerza=1.5):             # piano eléctrico por modulación de frecuencia
        t = s.t(d); f = hz(m); return np.sin(2 * np.pi * f * t + fuerza * np.sin(2 * np.pi * f * t) * np.exp(-t * 5) + .25 * np.sin(2 * np.pi * f * 7 * t) * np.exp(-t * 22)) * np.exp(-t * 2.4) * np.minimum(t * 300, 1) * np.minimum((d - t) * 50, 1)
    def punteo(s, m, d=.5):                     # cuerda pulsada (Karplus-Strong en frecuencia)
        t = s.t(d); f = hz(m); return sum(np.sin(2 * np.pi * f * n * t) / n ** 1.2 * np.exp(-t * (4 + n * 2.3)) for n in range(1, 11) if f * n < 12000) * np.minimum(t * 500, 1)
    def canto(s, m, d, antes=None):             # voz sintética: desliza hasta la nota y vibra al sostenerla
        t = s.t(d); m0 = m if antes is None else antes
        mm = m + (m0 - m) * np.exp(-t * 38) + .22 * np.sin(2 * np.pi * 5.4 * t) * np.clip((t - .18) * 4, 0, 1)
        fa = 2 * np.pi * np.cumsum(hz(mm)) / R; f = hz(m); x = 0
        for n in range(1, 15):
            fr = f * n
            x = x + np.sin(fa * n) / n ** .6 * sum(a * np.exp(-((fr - c) / w) ** 2) for c, w, a in ((720, 210, 1), (1250, 260, .6), (2700, 420, .22)))
        return x * np.minimum(t * 40, 1) * np.minimum((d - t) * 22, 1)
    def eco(s, en, pulsos, v, veces=3):
        x = s.pistas[en]; y = x.copy()
        for k in range(1, veces + 1): y += np.roll(x[:, ::-1] if k % 2 else x, int(pulsos * k * s.p * R), 0) * v ** k
        s.pistas[en] = y
    def sala(s, en, v=.22, largo=1.5):
        g = np.random.default_rng(3); k = int(largo * R); ir = g.normal(0, 1, (k, 2)) * np.exp(-np.arange(k) / R * 5 / largo)[:, None]; ir = ir[1:] + ir[:-1]; ir /= np.sqrt((ir ** 2).sum(0))
        x = s.pistas[en]; F = np.fft.rfft(x, axis=0) * np.fft.rfft(ir, s.n, axis=0); s.pistas[en] = x + v * np.fft.irfft(F, s.n, axis=0)
    def mezcla(s, bombos, hondo=.5):
        d = np.zeros(s.n); v = int(.22 * R); c = 1 - np.linspace(0, 1, v) ** .7
        for b in bombos: np.maximum.at(d, (int(b * s.p * R) + np.arange(v)) % s.n, c)
        baja = (1 - hondo * d)[:, None]
        x = s.pistas["bateria"] + baja * (s.pistas["bajo"] + s.pistas["fondo"]) + (1 - .3 * hondo * d)[:, None] * s.pistas["voz"]
        x = np.tanh(x * 1.1 / (np.percentile(np.abs(x), 99.7) + 1e-9)); return x / np.abs(x).max() * .86


def melodia(g, notas, compases, densidad, escala, tonica):
    """Frase de dos compases que se repite y cambia al final: así se pega."""
    ritmos = [[0, .75, 1.5, 2, 2.75], [0, .5, 1, 2, 2.5, 3], [.5, 1, 1.5, 2.5, 3], [0, 1, 1.5, 2, 3, 3.5]]
    a, b = ritmos[g.integers(4)], ritmos[g.integers(4)]
    paso = [int(x) for x in np.cumsum(g.choice([-2, -1, -1, 0, 1, 1, 2], 16))]; r = []
    for c in range(compases):
        ac = notas[c % len(notas)]; lista = a if c % 2 == 0 else b
        for k, e in enumerate(lista):
            if g.random() > densidad and k: continue
            gr = paso[(k + (c % 2) * 6) % 16] % 5; m = tonica + 12 + escala[gr]
            if k in (0, len(lista) - 1): m = min((x + 12 * o for x in ac for o in (0, 1, 2)), key=lambda y: abs(y - m))     # empieza y acaba en el acorde
            sig = lista[k + 1] if k + 1 < len(lista) else 4
            r.append((c * 4 + e, m, min(sig - e, 1.4) * .92))
    return r


def acorde(escala, tonica, g, septima=False):
    return [tonica + escala[(g + k) % 7] + 12 * ((g + k) // 7) for k in ((0, 2, 4, 6) if septima else (0, 2, 4))]


def pop(semilla, bpm, tonica, grados):
    T = Tema(bpm, 24, semilla); ac = [acorde(MAYOR, tonica, g) for g in grados]; bombos = []
    for c in range(T.c):
        parte = c // 8; a = ac[c % 4]; raiz = a[0] - 24
        for b in range(4):
            e = c * 4 + b
            if parte or b in (0, 2): T.pon(T.bombo(.24, 50), e, .95); bombos.append(e)
            if b % 2: T.pon(T.caja(200), e, .5); T.pon(T.palma(), e, .8)
            for q in (0, .25, .5, .75): T.pon(T.plato(.16 if q == .5 else .04), e + q, .30 if q == .5 else .16, pan=.3)
            for q in (0, .5): T.pon(T.bajo(raiz + (12 if q and parte else 0), T.p * .46, 1.3, 3), e + q, .5, "bajo")
        x = T.colchon([m + (12 if m < 60 else 0) for m in a], T.p * 4, 8 if parte else 4)
        i = (int(c * 4 * T.p * R) + np.arange(len(x))) % T.n; np.add.at(T.pistas["fondo"], i, x * .045)
        for k in range(8): T.pon(T.punteo(a[[0, 1, 2, 1, 0, 2, 1, 2][k]] + 12, .5), c * 4 + k * .5, .16 if parte != 1 else .10, "fondo", -.35)
        if c % 8 == 7:
            for k in range(8): T.pon(T.caja(210, .1), c * 4 + 2 + k * .25, .1 + .05 * k)
    antes = None
    for e, m, d in melodia(T.g, ac, 8, .95, [0, 2, 4, 7, 9], tonica):
        for v in (0, 8, 16):
            T.pon(T.canto(m, d * T.p, antes), e + v * 4, .30, "voz")
            if v == 16: T.pon(T.canto(m + 12, d * T.p, antes), e + v * 4, .09, "voz", .4); T.pon(T.canto(m - 5, d * T.p), e + v * 4, .05, "voz", -.4)
        antes = m
    T.eco("voz", .75, .28); T.sala("voz", .30); T.sala("fondo", .25); return T.mezcla(bombos, .45)


def regueton(semilla, bpm, tonica, grados):
    T = Tema(bpm, 20, semilla); ac = [acorde(MENOR, tonica, g) for g in grados]; bombos = []
    for c in range(T.c):
        a = ac[c % 4]; raiz = a[0] - 24; lleno = c >= 4; corte = c % 8 == 7
        for b in range(4):
            e = c * 4 + b
            if not (corte and b == 3): T.pon(T.bombo(.3, 47), e, 1.0); bombos.append(e)
            if b % 2 == 0:      # dembow: tres golpes contra los cuatro del bombo
                for q, v in ((.75, .75), (1.5, .9)): T.pon(T.caja(230, .1), e + q, .55 * v); T.pon(T.aro(), e + q, .16 * v, pan=.25)
            for q in (.5,) if not lleno else (.25, .5, .75): T.pon(T.plato(.05), e + q, .2, pan=-.3)
        if lleno:
            for q, d, o in ((0, .7, 0), (.75, .6, 0), (1.5, .45, 0), (2, .7, 0), (2.75, .6, 7), (3.5, .45, 0)): T.pon(T.bajo(raiz + o, T.p * d, 2.0, 1.2), c * 4 + q, .62, "bajo")
        for q in (0, .75, 1.5, 2, 2.75, 3.5):
            for k, m in enumerate(a): T.pon(T.punteo(m + 12, .42), c * 4 + q + k * .012, .17, "fondo", (k - 1) * .4)
        x = T.colchon(a, T.p * 4, 4); i = (int(c * 4 * T.p * R) + np.arange(len(x))) % T.n; np.add.at(T.pistas["fondo"], i, x * .03)
    antes = None
    for e, m, d in melodia(T.g, ac, 4, .9, [0, 3, 5, 7, 10], tonica - 12):
        for v in (4, 8, 12, 16): T.pon(T.canto(m + (0 if v < 12 else 12 if m < tonica + 3 else 0), d * T.p * .85, antes), e + v * 4, .32, "voz"); T.pon(T.punteo(m + 12, .6), e + v * 4, .14 if v in (8, 16) else 0, "fondo", .3)
        antes = m
    T.eco("voz", .5, .25); T.sala("voz", .22); T.sala("fondo", .2, 1.1); return T.mezcla(bombos, .4)


def hiphop(semilla, bpm, tonica, grados):
    T = Tema(bpm, 16, semilla, .055); ac = [acorde(MENOR, tonica, g, True) for g in grados]; bombos = []
    for c in range(T.c):
        a = ac[c // 2 % 2 * 2 + c % 2]; raiz = a[0] - 24
        for q in ((0, .75, 2.5) if c % 2 == 0 else (0, 1.75, 2.25, 2.5)): T.pon(T.bombo(.34, 44, .4), c * 4 + q, 1.0); bombos.append(c * 4 + q)
        for q in (1, 3): T.pon(T.caja(175, .2), c * 4 + q, .72); T.pon(T.palma(), c * 4 + q, .35)
        if c % 4 == 3: T.pon(T.caja(175, .1), c * 4 + 3.75, .28)
        for k in range(8):
            T.pon(T.plato(.05), c * 4 + k * .5, .26 if k % 2 == 0 else .17, pan=.25)
            if T.g.random() < .3: T.pon(T.plato(.03), c * 4 + k * .5 + .25, .12, pan=.25)
        for q, d, o in ((0, 1.1, 0), (1.5, .4, 7), (2.5, 1.2, 0)): T.pon(T.bajo(raiz + o, T.p * d, 1.2, 1.0), c * 4 + q, .6, "bajo")
        for q, d in ((0, 1.6), (1.75, .6), (2.5, 1.4)):
            for k, m in enumerate(a): T.pon(T.tecla(m, T.p * d + .25), c * 4 + q + k * .02, .17, "fondo", (k - 1.5) * .3)
    frase = melodia(T.g, ac, 4, .7, [0, 3, 5, 7, 10], tonica)
    for v in (4, 8, 12):
        for e, m, d in frase: T.pon(T.tecla(m, T.p * d + .5, 2.6) if v != 12 else T.canto(m, d * T.p), e + v * 4, .22, "voz", .15)
    t = np.arange(T.n) / R; crepita = (T.g.random(T.n) > .99985) * T.g.normal(0, .5, T.n); soplo = np.convolve(T.g.normal(0, 1, T.n), np.ones(6) / 6, "same") * .007
    T.pistas["bateria"] += (np.convolve(crepita, np.exp(-np.arange(40) / 8), "same") + soplo)[:, None]
    T.eco("voz", .75, .32); T.sala("voz", .25); T.sala("fondo", .15, 1.0); return T.mezcla(bombos, .3)


TEMAS = {"radio_pop_1": lambda: pop(11, 112, 60, [0, 4, 5, 3]), "radio_pop_2": lambda: pop(24, 120, 57, [5, 3, 0, 4]),
         "radio_regueton_1": lambda: regueton(5, 93, 57, [0, 5, 2, 6]), "radio_regueton_2": lambda: regueton(17, 98, 62, [0, 3, 5, 4]),
         "radio_hiphop_1": lambda: hiphop(8, 86, 60, [0, 3, 5, 4]), "radio_hiphop_2": lambda: hiphop(31, 92, 57, [0, 5, 3, 6])}


def una(n):
    x = TEMAS[n](); S = os.path.join(os.path.dirname(os.path.abspath(__file__)), f"../juego/sonidos/{n}.ogg")
    subprocess.run([sys.argv[1], "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(R), "-ac", "2", "-i", "-", "-af", "loudnorm=I=-15:TP=-1.5", "-ar", str(R), "-map_metadata", "-1", "-c:a", "libvorbis", "-q:a", "3", S], input=(x * 32767).astype("<i2").tobytes(), check=True)
    return f"{n} {len(x) / R:.1f}s pico {np.abs(x).max():.2f} eficaz {np.sqrt((x ** 2).mean()):.3f} {os.path.getsize(S) >> 10} KB"


if __name__ == "__main__":
    with Pool(3) as p: print("\n".join(p.map(una, sys.argv[2:] or TEMAS)))
