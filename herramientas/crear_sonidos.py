# SPDX-License-Identifier: AGPL-3.0-or-later
"""Sintetiza los sonidos del juego. Uso: python herramientas/crear_sonidos.py juego/sonidos"""
import numpy as np, wave, sys, os
R = 22050; S = sys.argv[-1]; os.makedirs(S, exist_ok=True); g = np.random.default_rng(7)
t = lambda d: np.arange(int(R * d)) / R
def baja(x, k): return np.convolve(x, np.ones(k) / k, "same")
def ciclo(x, n):  # funde el final con el principio para que el bucle no chasquee
    f = np.linspace(0, 1, n); y = x[:-n].copy(); y[:n] = x[:n] * f + x[-n:] * (1 - f); return y
def w(n, x, v=.8):
    x = x / np.abs(x).max() * v
    with wave.open(f"{S}/{n}.wav", "wb") as f: f.setnchannels(1); f.setsampwidth(2); f.setframerate(R); f.writeframes((x * 32767).astype("<i2").tobytes())
ruido = lambda d: g.normal(size=int(R * d))
a = t(.12); w("paso", baja(ruido(.12), 9) * np.exp(-a * 45), .5)
a = t(.08); w("clic", np.sin(2 * np.pi * 900 * a) * np.exp(-a * 60), .4)
a = t(.5); w("exito", np.sin(2 * np.pi * np.where(a < .15, 523, np.where(a < .3, 659, 784)) * a) * np.exp(-a * 3), .5)
a = t(.9); w("alerta", (np.sin(2 * np.pi * 185 * a) + np.sin(2 * np.pi * 196 * a) + .5 * np.sin(2 * np.pi * 392 * a)) * np.exp(-a * 3), .7)
a = t(.7); w("golpe", (np.sin(2 * np.pi * (70 - 40 * a) * a) + .4 * baja(ruido(.7), 30)) * np.exp(-a * 7), .9)
a = t(2); w("sirena", np.sin(2 * np.pi * 800 * a - 150 / .5 * np.cos(2 * np.pi * .5 * a)), .4)
a = t(1); m = sum(np.sin(2 * np.pi * 45 * k * a) / k for k in range(1, 9)); w("motor", m, .5)
a = t(1); w("latido", (np.sin(2 * np.pi * 52 * a) * np.exp(-a * 16)) + np.where(a > .28, np.sin(2 * np.pi * 46 * a) * np.exp(-np.abs(a - .28) * 18), 0), .9)
a = t(13); w("ambiente_dia", ciclo(baja(ruido(13), 60) * (1 + .4 * np.sin(2 * np.pi * a / 6)), R), .25)
n = sum(np.sin(2 * np.pi * f * a + p) * (1 + .5 * np.sin(2 * np.pi * a / q)) for f, p, q in ((55, 0, 6), (65.4, 1, 4), (82.4, 2, 12), (110.3, 0, 3)))
w("ambiente_noche", ciclo(n + 6 * baja(ruido(13), 90), R), .4)
x = baja(ruido(13), 80) * .5
for k in range(22):
    i = int(g.uniform(0, 12) * R); d = t(.15); x[i:i + len(d)] += .05 * np.sin(2 * np.pi * (2600 + 900 * np.sin(2 * np.pi * 18 * d)) * d) * np.sin(np.pi * d / .15)
w("ambiente_campo", ciclo(x, R), .3)

# --- 0.6: agua, peleas, comercios. Siempre al final, para no alterar el sorteo de los anteriores ---
a = t(.5); w("brazada", baja(ruido(.5), 14) * np.sin(np.pi * a / .5) ** 2 * (1 + .6 * np.sin(2 * np.pi * 23 * a)), .35)
a = t(.28); w("chapoteo", baja(ruido(.28), 6) * np.exp(-a * 14) * (1 - np.exp(-a * 90)), .4)
a = t(1.1); w("splash", (baja(ruido(1.1), 5) * np.exp(-a * 5) + .5 * baja(ruido(1.1), 40) * np.exp(-a * 9)) * (1 - np.exp(-a * 60)), .7)
a = t(1); m = sum(np.sin(2 * np.pi * 32 * k * a + k) / k ** .8 for k in range(1, 12)); w("motor_barco", m + .5 * ciclo(baja(ruido(1.1), 12), int(.1 * R)) * (1 + .5 * np.sin(2 * np.pi * 8 * a)), .5)
a = t(14); w("olas", ciclo(baja(ruido(14), 10) * (.15 + .85 * np.sin(np.pi * ((a / 4.33) % 1)) ** 3), R), .4)
a = t(.22); w("punetazo", (np.sin(2 * np.pi * (150 - 260 * a) * a) + .8 * baja(ruido(.22), 8)) * np.exp(-a * 26), .9)
a = t(.18); w("bloqueo", (np.sin(2 * np.pi * 95 * a) + .5 * baja(ruido(.18), 16)) * np.exp(-a * 32), .6)
a = t(.25); w("silbido", baja(ruido(.25), 4) * np.sin(np.pi * a / .25) ** 4, .3)
a = t(1.3); w("campanilla", sum(v * np.sin(2 * np.pi * f * a) * np.exp(-a * k) for f, v, k in ((1865, 1, 4), (2794, .6, 6), (4186, .3, 9))) + np.where(a > .17, .7 * np.sin(2 * np.pi * 2093 * a) * np.exp(-np.abs(a - .17) * 5), 0), .35)
a = t(1.2); w("ascensor", np.sin(2 * np.pi * np.where(a < .35, 988, 784) * a) * np.exp(-np.where(a < .35, a, a - .35) * 4), .35)
a = t(.35); w("caja", sum(np.sin(2 * np.pi * f * a) for f in (1568, 2349, 3136)) * np.exp(-a * 12) + .6 * baja(ruido(.35), 3) * np.exp(-a * 40), .35)
a = t(7); w("cascada", ciclo(baja(ruido(7), 4) + 1.6 * baja(ruido(7), 18) + 2.4 * baja(ruido(7), 70), R), .5)
a = t(1); pala = np.exp(-((a * 11) % 1) * 9); w("rotor", ciclo(baja(ruido(1.1), 26), int(.1 * R)) * pala * 2.2 + .35 * sum(np.sin(2 * np.pi * 66 * k * a) / k for k in range(1, 6)) * (.4 + .6 * pala) + .12 * np.sin(2 * np.pi * 610 * a), .55)
a = t(1); w("helice", sum(np.sin(2 * np.pi * 76 * k * a + k * k) / k ** .7 for k in range(1, 14)) * (1 + .3 * np.sin(2 * np.pi * 38 * a)) + .5 * ciclo(baja(ruido(1.1), 5), int(.1 * R)), .5)
a = t(3); w("reactor", ciclo(baja(ruido(3.3), 4), int(.3 * R)) + 1.4 * ciclo(baja(ruido(3.3), 30), int(.3 * R)) + .1 * np.sin(2 * np.pi * 1340 * a) + .07 * np.sin(2 * np.pi * 1787 * a), .5)
a = t(.5); w("rueda_pista", baja(ruido(.5), 2) * np.exp(-a * 9) * (1 - np.exp(-a * 200)) + .5 * np.sin(2 * np.pi * 900 * a) * np.exp(-a * 14), .45)
a = t(2.6); w("estallido", baja(ruido(2.6), 30) * np.exp(-a * 2) * 2.2 + baja(ruido(2.6), 5) * np.exp(-a * 5) + np.sin(2 * np.pi * (60 - 14 * a) * a) * np.exp(-a * 3), .95)
