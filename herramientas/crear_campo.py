# SPDX-License-Identifier: AGPL-3.0-or-later
"""Parque de la Ribera y valle del Salto, al oeste de Nueva Almudena: relieve, río, lago, cascada, caminos y arbolado.
Deja juego/modelos/campo.glb (malla troceada), juego/datos/campo.bin (alturas y casillas que no se pisan) y juego/datos/campo.json.
Uso: python herramientas/crear_campo.py juego        (con el Python de Blender, que trae numpy)"""
import json, os, sys
import numpy as np
S = sys.argv[1]; g = np.random.default_rng(12); os.makedirs(f"{S}/datos", exist_ok=True)
X0, X1, Z0, Z1, C = -800, -256, -344, 344, 2.0
nx, nz = int((X1 - X0) / C) + 1, int((Z1 - Z0) / C) + 1
x = np.linspace(X0, X1, nx); z = np.linspace(Z0, Z1, nz); X, Z = np.meshgrid(x, z)      # filas = z
paso = lambda a, b, v: (lambda t: t * t * (3 - 2 * t))(np.clip((v - a) / (b - a), 0, 1))


def ruido(esc, sem):                       # ruido suave de longitud de onda [esc] metros, entre -1 y 1 más o menos
    r = np.random.default_rng(sem); n = r.normal(size=(nz + 200, nx + 200)); f = np.fft.rfft2(n)
    ky = np.fft.fftfreq(nz + 200, C)[:, None]; kx = np.fft.rfftfreq(nx + 200, C)[None]
    v = np.fft.irfft2(f * np.exp(-(kx ** 2 + ky ** 2) * esc ** 2 * 3.5), s=n.shape)[:nz, :nx]; return v / v.std() * .5


def curva(p, paso_m=2.0):                  # Catmull-Rom muestreada cada paso_m
    p = [np.array(q, float) for q in p]; p = [2 * p[0] - p[1]] + p + [2 * p[-1] - p[-2]]; r = []
    for a, b, c, d in zip(p, p[1:], p[2:], p[3:]):
        n = max(2, int(np.linalg.norm(c - b) / paso_m))
        for t in np.arange(n) / n: r.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t ** 2 + (3 * b - a - 3 * c + d) * t ** 3))
    return np.array(r + [p[-2]])


def distancia(c):                          # a la curva, y por dónde queda más cerca (0..1)
    d = np.full(X.shape, 1e9); k = np.zeros(X.shape)
    for i, (a, b) in enumerate(zip(c, c[1:])):
        v = b - a; t = np.clip(((X - a[0]) * v[0] + (Z - a[1]) * v[1]) / (v @ v), 0, 1); e = np.hypot(X - a[0] - v[0] * t, Z - a[1] - v[1] * t); m = e < d
        d[m] = e[m]; k[m] = (i + t[m]) / (len(c) - 1)
    return d, k


SALTO = np.array([-632., -70.]); CIMA = 25.0
rio = curva([(-622, -70), (-596, -66), (-560, -36), (-520, -14), (-490, 26), (-456, 62), (-438, 100), (-430, 150), (-412, 196), (-404, 240), (-410, 300), (-404, 344)])
alto = curva([(-800, -120), (-740, -96), (-690, -60), (-655, -68), (-632, -70)])
carretera = curva([(-252, 84), (-300, 84), (-360, 86), (-410, 99), (-438, 101), (-468, 104), (-520, 122), (-560, 150), (-590, 168)])
senda = curva([(-480, 108), (-500, 74), (-528, 34), (-556, 4), (-584, -34), (-600, -46)])
subida = curva([(-556, 4), (-580, 20), (-620, 24), (-662, 8), (-690, -14), (-700, -40), (-676, -52), (-648, -54)])
paseo_a = curva([(-258, -196), (-290, -190), (-322, -160), (-336, -110), (-326, -50), (-312, 0), (-290, 40), (-262, 56)])
paseo_b = curva([(-258, -84), (-280, -84), (-296, -66), (-326, -50)]); paseo_c = curva([(-258, -140), (-276, -140), (-290, -126), (-312, -138), (-322, -160)])
ESTANQUE = (-300., -98.)
dr, kr = distancia(rio); da, _ = distancia(alto); dc, kc = distancia(carretera); ds, _ = distancia(senda); du, ku = distancia(subida)
dp = np.minimum(np.minimum(distancia(paseo_a)[0], distancia(paseo_b)[0]), distancia(paseo_c)[0])
lago = np.hypot((X + 408) / 1.25, Z - 196) - 30; est = np.hypot((X - ESTANQUE[0]) / 1.35, (Z - ESTANQUE[1])) - 13 + ruido(22, 5) * 2.4
# relieve base: llano junto a la ciudad, colinas hacia el oeste, sierra al fondo
o = np.clip(-258 - X, 0, None)
h = .12 + paso(90, 190, o) * (2.2 + 2.4 * ruido(70, 1) + 1.1 * ruido(32, 2)) + paso(4, 60, o) * (1 - paso(70, 110, o)) * np.clip(ruido(38, 3), 0, 1) * 1.1
h += paso(150, 330, np.abs(Z)) * paso(100, 260, o) * (9 + 7 * ruido(60, 4)) + paso(400, 520, o) * (22 + 16 * ruido(70, 6))
h = np.maximum(h, .7 * paso(88, 120, o) + .12 * paso(0, 30, o))
# meseta y cortado de la cascada
borde = X + 632 + ruido(26, 7) * 5 + np.clip(np.abs(Z + 70) - 46, 0, None) * .5
meseta = 1 - paso(-1, 7, borde); cerca = 1 - paso(70, 150, np.abs(Z + 70))
h = h * (1 - meseta * cerca) + (CIMA + .5 + 1.2 * ruido(40, 8)) * meseta * cerca
# ribera: el terreno baja con suavidad hasta el agua
def valle(h, d, media, hondo, ladera):
    tope = .45 + np.clip(d - media, 0, None) * .16 * ladera
    h = np.where(d > media, np.minimum(h, np.maximum(tope, h * paso(media, media + 46, d))), h); return np.where(d < media + 3, np.minimum(h, -hondo + (hondo + .5) * paso(media * .45, media + 3, d)), h)
fuera = 1 - meseta * cerca
hv = valle(h, dr, 6.5, 2.4, 1.0); hv = valle(hv, np.hypot(X + 611, Z + 70) - 6, 6.5, 3.2, 1.3); hv = valle(hv, np.clip(lago + 6, 0, None), 6, 3.0, 1.0)
h = np.where(fuera > .5, hv, h); h = valle(h, np.clip(est + 5, 0, None), 5, 1.9, 1.0)
# cauce de arriba, hasta el labio
h = np.where((meseta > .5) & (da < 9), np.minimum(h, CIMA - 1.0 + 1.7 * paso(2.5, 9, da)), h)
# caminos: se allanan sobre la media del terreno a lo largo de su eje
def explanar(h, c, ancho, cota=None):
    d, k = distancia(c); i = np.clip(((c[:, 0] - X0) / C).round().astype(int), 0, nx - 1); j = np.clip(((c[:, 1] - Z0) / C).round().astype(int), 0, nz - 1)
    p = h[j, i] if cota is None else cota(c); n = 9; p = np.convolve(np.pad(p, n, "edge"), np.ones(2 * n + 1) / (2 * n + 1), "valid") if cota is None else p
    y = np.interp(k, np.linspace(0, 1, len(c)), p); w = 1 - paso(ancho, ancho + 7, d); return h * (1 - w) + y * w
def cota_carretera(c):
    i = np.clip(((c[:, 0] - X0) / C).round().astype(int), 0, nx - 1); j = np.clip(((c[:, 1] - Z0) / C).round().astype(int), 0, nz - 1)
    p = np.maximum(h[j, i], .05); p = np.convolve(np.pad(p, 14, "edge"), np.ones(29) / 29, "valid"); s = -258 - c[:, 0]
    w = np.exp(-((c[:, 0] + 438) / 34) ** 2); p = p * (1 - w) + 2.0 * w; return p * paso(4, 40, s)
base = h.copy(); h = explanar(h, carretera, 4.2, cota_carretera); h = np.where(dr < 10.5, base, h)      # bajo el puente sigue el río
sub = subida; L = np.linspace(0, 1, len(sub)); i0 = int((sub[0, 0] - X0) / C); ini = h[int((sub[0, 1] - Z0) / C), i0]
h = explanar(h, senda, 1.6); h = explanar(h, subida, 2.0, lambda c: ini + (CIMA + .7 - ini) * paso(0, .9, L)); h = explanar(h, paseo_a, 2.0); h = explanar(h, paseo_b, 2.0); h = explanar(h, paseo_c, 2.0)
granja = np.maximum(np.abs(X + 606) - 24, np.abs(Z - 186) - 22); hg = h[int((168 - Z0) / C), int((-592 - X0) / C)]; w = 1 - paso(0, 12, granja); h = h * (1 - w) + hg * w
h = np.where(dr < 8, np.minimum(h, base), h)
w = paso(-262, -256, X); h = h * (1 - w) - .03 * w; h = np.where((o < 9) & (o >= 0) & (np.abs(Z) < 300), np.minimum(h, .12), h)
# --- máscaras: R camino de tierra, G bosque, B orilla de cantos, A carretera ---
pend = np.hypot(*np.gradient(h, C)); nat = ruido(9, 9)
R = np.clip(np.maximum.reduce([1 - paso(1.2, 2.3, ds + nat * .5), 1 - paso(1.4, 2.5, du + nat * .5), 1 - paso(1.5, 2.1, dp + nat * .2), (1 - paso(-2, 3, granja + nat * 3)) * .75]), 0, 1)
bosque = np.clip(paso(-.1, .55, ruido(46, 10) + paso(130, 260, np.abs(Z)) * .5) * paso(96, 150, o) * (1 - paso(.7, 1.1, pend)), 0, 1)
ribera = np.maximum.reduce([1 - paso(7, 13, dr + nat * 2), 1 - paso(3, 8, lago + nat * 2), 1 - paso(.5, 3, est + nat), 1 - paso(8, 14, np.hypot(X + 611, Z + 70) - 6 + nat * 2)])
B = np.where(h < 1.2, 1 - paso(.35, 1.2, h + nat * .15), 0) * ribera; A = 1 - paso(3.2, 5.2, dc + nat * .5)      # arcén de grava; el asfalto es una cinta aparte
# --- arbolado y rocas ---
def sitios(n, prob, sep, sem):
    r = np.random.default_rng(sem); q = []; malla = {}
    for _ in range(n * 30):
        if len(q) >= n: break
        a, b = r.uniform(-790, -262), r.uniform(-335, 335); i, j = int((a - X0) / C), int((b - Z0) / C)
        if r.random() > prob[j, i]: continue
        k = (int(a // sep), int(b // sep))
        if any(np.hypot(a - p, b - s) < sep for u in (-1, 0, 1) for v in (-1, 0, 1) for p, s in malla.get((k[0] + u, k[1] + v), [])): continue
        malla.setdefault(k, []).append((a, b)); q.append([round(a, 2), round(b, 2), round(float(alt(a, b)), 2), round(r.uniform(.75, 1.25), 2), round(r.uniform(0, 6.28), 2)])
    return q
def alt(a, b):
    u, v = (a - X0) / C, (b - Z0) / C; i, j = min(int(u), nx - 2), min(int(v), nz - 2); u -= i; v -= j
    return h[j, i] * (1 - u) * (1 - v) + h[j, i + 1] * u * (1 - v) + h[j + 1, i] * (1 - u) * v + h[j + 1, i + 1] * u * v
libre = (h > .5) & (pend < .8) & (dc > 6.5) & (ds > 3.5) & (du > 3.5) & (dp > 3.4) & (granja > 3) & (np.hypot(X + 600, Z + 66) > 24)
parque = (o > 8) & (o < 84) & (h > -.02) & (dp > 3.4) & (dc > 6.5) & (est > 3)
arboles = sitios(1050, libre * (bosque * .95 + .025 * (o > 90)), 4.4, 21) + sitios(95, parque * .5, 9.0, 22)
rocas = sitios(70, libre * ((dr < 15) * .6 + .05 * bosque + (pend > .45) * .25), 7.0, 23)
troncos = sitios(14, libre * bosque, 30.0, 24)
# casillas que no se pisan (las de la búsqueda de caminos del juego, de 2 m)
cx = np.arange(X0 + 1, X1, 2.0); cz = np.arange(Z0 + 1, Z1, 2.0); ix = ((cx - X0) / C).astype(int); iz = ((cz - Z0) / C).astype(int)
hc = (h[np.ix_(iz, ix)] + h[np.ix_(iz + 1, ix + 1)] + h[np.ix_(iz + 1, ix)] + h[np.ix_(iz, ix + 1)]) / 4; gx = (h[np.ix_(iz, ix + 1)] - h[np.ix_(iz, ix)]) / C; gz = (h[np.ix_(iz + 1, ix)] - h[np.ix_(iz, ix)]) / C
solido = (hc < -.45) | (np.hypot(gx, gz) > .8)
CX, CZ = np.meshgrid(cx, cz)
solido[(meseta * cerca)[np.ix_(iz, ix)] > .5] |= (da[np.ix_(iz, ix)] < 5)[(meseta * cerca)[np.ix_(iz, ix)] > .5]
for a, b, *_ in arboles + rocas + troncos: solido[int((b - Z0) // 2), int((a - X0) // 2)] = True
with open(f"{S}/datos/campo.bin", "wb") as f: f.write(h.astype("<f4").tobytes()); f.write(solido.astype("u1").tobytes())
verde = ((1 - R) * (1 - A) * (1 - paso(.5, .8, pend)) * paso(.25, .6, h + .5 * (o < 90)) * (1 - bosque * .55) * (o > 5)).astype("<f4"); open(f"{S}/datos/campo.bin", "ab").write(verde.tobytes())
al = lambda c: [[round(float(p), 2), round(float(q), 2), round(float(alt(p, q)), 2)] for p, q in c]
json.dump({"x0": X0, "z0": Z0, "nx": nx, "nz": nz, "celda": C, "cima": CIMA, "salto": SALTO.tolist(), "rio": [[round(float(v), 2) for v in p] for p in rio[::2]], "alto": [[round(float(v), 2) for v in p] for p in alto[::2]],
           "carretera": al(carretera[::2]), "senda": al(senda[::3]), "subida": al(subida[::3]), "paseos": [al(c[::3]) for c in (paseo_a, paseo_b, paseo_c)], "estanque": ESTANQUE, "granja": round(float(hg), 2),
           "arboles": arboles, "rocas": rocas, "troncos": troncos}, open(f"{S}/datos/campo.json", "w"))
print("alturas", h.shape, round(float(h.min()), 1), round(float(h.max()), 1), "árboles", len(arboles), "rocas", len(rocas), "no pisables %.0f%%" % (solido.mean() * 100), "pendiente subida", round(float(pend[du < 1].max()), 2))
if "--vista" in sys.argv:
    from PIL import Image
    sol = np.gradient(h, C); luz = np.clip(.6 + (sol[1] - sol[0]) * .5, 0, 1)[..., None]; im = np.array([.30, .42, .18]) * (1 - bosque[..., None] * .5); im = np.where((pend > .8)[..., None], [.45, .42, .4], im)
    im = im * (1 - R[..., None]) + np.array([.6, .47, .3]) * R[..., None]; im = im * (1 - A[..., None]) + .2 * A[..., None]; im = np.where((h < .02)[..., None] & (o[..., None] > 5), [.1, .3, .45], im * luz * 1.5)
    im[(meseta * cerca > .5) & (da < 5)] = [.1, .3, .45]
    im = np.clip(im, 0, 1); im = (im ** .7 * 255).astype("u1")
    for a, b, *_ in arboles: im[int((b - Z0) / C), int((a - X0) / C)] = [20, 60, 20]
    Image.fromarray(im).resize((nx * 3, nz * 3), 0).save(sys.argv[sys.argv.index("--vista") + 1])
    sys.exit()
# --- malla troceada; Godot le genera los niveles de detalle al importarla ---
import bpy
bpy.ops.wm.read_factory_settings(use_empty=True)
gy, gxx = np.gradient(h, C); N = np.dstack([-gxx, np.ones_like(h), -gy]); N /= np.linalg.norm(N, axis=2, keepdims=True); mat = bpy.data.materials.new("campo")
T = 43      # casillas por lado de cada trozo
for a in range(0, nx - 1, T):
    for b in range(0, nz - 1, T):
        i1, j1 = min(a + T, nx - 1), min(b + T, nz - 1); m = np.s_[b:j1 + 1, a:i1 + 1]; w = i1 - a + 1; l = j1 - b + 1
        co = np.dstack([X[m], -Z[m], h[m]]).reshape(-1, 3); q = np.arange(w * l).reshape(l, w); f = np.stack([q[:-1, :-1], q[1:, :-1], q[1:, 1:], q[:-1, 1:]], -1).reshape(-1, 4)
        me = bpy.data.meshes.new(f"trozo_{a}_{b}"); me.from_pydata(co.tolist(), [], f.tolist()); me.materials.append(mat)
        c = me.color_attributes.new("Color", "FLOAT_COLOR", "POINT"); c.data.foreach_set("color", np.dstack([R[m], bosque[m], B[m], A[m]]).reshape(-1).astype("f4")); me.color_attributes.active_color = c
        me.shade_smooth(); n = N[m].reshape(-1, 3); me.normals_split_custom_set_from_vertices(np.stack([n[:, 0], -n[:, 2], n[:, 1]], 1).tolist()); bpy.context.collection.objects.link(bpy.data.objects.new(me.name, me))
bpy.ops.export_scene.gltf(filepath=f"{S}/modelos/campo.glb", export_yup=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_materials="EXPORT", export_animations=False)
print("OK campo.glb", os.path.getsize(f"{S}/modelos/campo.glb") >> 10, "KB")
