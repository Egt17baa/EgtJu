# SPDX-License-Identifier: AGPL-3.0-or-later
"""Sintetiza la música de la Sala Neón (bucle de 16 compases a 118 pulsos) en juego/sonidos/musica_sala.ogg. Uso: python musica_sala.py <ffmpeg>"""
import numpy as np, subprocess, sys, os
R, BPM = 32000, 118.0
P = 60 / BPM
N = int(round(64 * P * R))
t = np.arange(N) / R
g = np.random.default_rng(7)
x = np.zeros(N)
def pon(s, en, v=1.0):
    i = np.arange(len(s)) + int(en * P * R)
    np.add.at(x, i % N, s * v)          # lo que sobra del final vuelve al principio: el bucle no se nota
def env(d, k): return np.exp(-np.arange(int(d * R)) / R * k)
def suave(s, k): return np.convolve(s, np.ones(k) / k, "same")
def nota(m): return 440 * 2 ** ((m - 69) / 12)
d = np.arange(int(.32 * R)) / R
bombo = np.sin(2 * np.pi * (48 * d + 9 * (1 - np.exp(-d * 34)))) * np.exp(-d * 11)
ruido = g.normal(0, 1, R)
plato = np.diff(ruido[:int(.05 * R) + 1]) * env(.05, 80) * .5
abierto = np.diff(ruido[:int(.2 * R) + 1]) * env(.2, 18) * .4
palma = (ruido[:int(.18 * R)] - suave(ruido[:int(.18 * R)], 24)) * env(.18, 26)
ACORDES = [(45, [57, 60, 64, 67]), (41, [57, 60, 65, 69]), (48, [55, 60, 64, 67]), (43, [55, 59, 62, 67])]
for c in range(16):
    bajo, notas = ACORDES[(c // 2) % 4]
    for b in range(4):
        e = c * 4 + b
        if not (c == 15 and b > 1): pon(bombo, e, .9)
        if b % 2: pon(palma, e, .28)
        pon(abierto, e + .5, .16)
        for q in (.25, .75): pon(plato, e + q, .13)
        for q in (.5, .75) if b % 2 == 0 else (.5,):
            u = np.arange(int(.2 * R)) / R
            f = nota(bajo - 12 + (12 if q == .75 else 0))
            pon(np.tanh(2.2 * np.sin(2 * np.pi * f * u)) * np.exp(-u * 9) * np.minimum(u * 300, 1), e + q, .34)
    for q in (0, .75, 1.5, 2.75, 3.5):       # acordes cortos a contratiempo
        u = np.arange(int(.38 * R)) / R
        s = sum(np.sin(2 * np.pi * nota(m) * u + 1.4 * np.sin(2 * np.pi * nota(m) * 2 * u) * np.exp(-u * 12)) for m in notas)
        pon(s * np.exp(-u * 8) * np.minimum(u * 200, 1), c * 4 + q, .055)
    if c >= 8:       # melodía en la segunda mitad
        for k, m in enumerate([0, 2, 3, 2, 1, 3, 2, 0]):
            u = np.arange(int(.3 * R)) / R
            s = np.sin(2 * np.pi * nota(notas[m] + 12) * u) + .3 * np.sin(4 * np.pi * nota(notas[m] + 12) * u)
            for eco in range(3): pon(s * np.exp(-u * 7) * np.minimum(u * 90, 1), c * 4 + k * .5 + eco * .75, .07 * .5 ** eco)
bomba = .55 + .45 * np.minimum(((t / P) % 1) * 2.2, 1)      # todo respira con el bombo
x = np.tanh(x * bomba * 1.25); x = x / np.abs(x).max() * .82
S = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../juego/sonidos/musica_sala.ogg")
subprocess.run([sys.argv[1], "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(R), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "3", S], input=(x * 32767).astype("<i2").tobytes(), check=True)
