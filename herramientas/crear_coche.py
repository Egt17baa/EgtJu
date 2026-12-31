# SPDX-License-Identifier: AGPL-3.0-or-later
"""Berlina del juego: volumen curvo continuo y detalle dibujado como un plano técnico en cuatro proyecciones.

Uso: python crear_coche.py <descargas de Poly Haven> juego
"""
import bpy, sys, math, os
import numpy as np
from mathutils import Vector, Matrix
from PIL import Image, ImageDraw, ImageFilter, ImageFont
PH, J = sys.argv[1:3]


def curva(p):
    """Interpolación cúbica monótona (Fritsch-Carlson): sin ondas en la chapa."""
    p = sorted(p); x, y = np.array(p, float).T; h = np.diff(x); d = np.diff(y) / h; m = np.r_[d[0], [0 if a * b <= 0 else 2 * a * b / (a + b) for a, b in zip(d[:-1], d[1:])], d[-1]]
    def f(q):
        q = np.clip(q, x[0], x[-1]); i = np.clip(np.searchsorted(x, q) - 1, 0, len(h) - 1); t = (q - x[i]) / h[i]
        return y[i] * (1 + 2 * t) * (1 - t) ** 2 + m[i] * h[i] * t * (1 - t) ** 2 + y[i + 1] * t * t * (3 - 2 * t) + m[i + 1] * h[i] * t * t * (t - 1)
    return f


techo = curva([(-2.27, .86), (-2.22, .985), (-2.05, 1.035), (-1.78, 1.075), (-1.35, 1.27), (-1.0, 1.385), (-.55, 1.45), (-.2, 1.458), (.15, 1.425), (.55, 1.235), (1.0, 1.005), (1.4, .955), (1.8, .885), (2.08, .8), (2.2, .72), (2.25, .62)])
ancho = curva([(-2.27, .7), (-2.2, .81), (-2.0, .875), (-1.4, .912), (0, .92), (1.4, .91), (1.9, .86), (2.1, .79), (2.2, .7), (2.25, .6)])
linea = curva([(-2.27, .84), (-2.2, .955), (-1.8, .99), (-1, .975), (0, .95), (1, .925), (1.6, .86), (2.0, .77), (2.2, .67), (2.25, .58)])   # hombro
borde = curva([(-2.27, .6), (-1.9, .74), (-1.5, .64), (-1.0, .575), (-.3, .585), (.3, .6), (.7, .67), (1.05, .74), (1.6, .73), (2.1, .6), (2.25, .45)])   # media anchura donde acaba el lateral
suelo = curva([(-2.27, .36), (-2.1, .26), (-1.7, .2), (1.7, .2), (2.1, .22), (2.25, .3)])


def seccion(y):
    w, zt, zb, xr, zs = (float(f(y)) for f in (ancho, techo, linea, borde, suelo)); zb = min(zb, zt - .015); a = zt - zb; ze = zb + a * .87
    p = [(0, zs), (w * .8, zs), (w * .95, zs + .03)]
    for t in np.linspace(0, 1, 9)[1:]:                      # lateral con panza suave y nervio bajo el hombro
        z = zs + .06 + (zb - zs - .06) * t; p.append((w * (.968 + .032 * math.sin(math.pi * min(1, t * .95 + .05)) - .05 * max(0, t - .72) ** 1.5 / .148 * .28), z))
    x0 = p[-1][0]; xr = min(xr, x0 - .02)
    for t in np.linspace(0, 1, 7)[1:]: s = t * t * .25 + t * .75; p.append((x0 - .035 * min(1, t * 4) + (xr - x0 + .035) * s, zb + (ze - zb) * t))
    for t in np.linspace(0, 1, 7)[1:]: c = math.cos(t * math.pi / 2); p.append((xr * c if t < 1 else 0, ze + (zt - ze) * (1 - (c) ** 1.9)))
    return p


ESC = 445.0; SS = 2
def dibujar():
    """Atlas de 2048: lateral, planta, frente y zaga. C = color y alfa de chapa pintada; D = rugosidad, luz, altura."""
    W = 2048; C = Image.new("RGBA", (W * SS, W * SS), (8, 8, 9, 255)); R = Image.new("L", C.size, 70); L = Image.new("L", C.size, 0); H = Image.new("L", C.size, 128)
    dc, dr, dl, dh = (ImageDraw.Draw(q) for q in (C, R, L, H))
    lat = lambda y, z: ((y + 2.3) * ESC * SS, (1.55 - z) * ESC * SS)
    pla = lambda y, x: ((y + 2.3) * ESC * SS, (700 / ESC + .93 - x) * ESC * SS)
    fre = lambda x, z: ((x + .93) * ESC * SS, (1530 / ESC + 1.1 - z) * ESC * SS)
    zag = lambda x, z: ((x + .93 + 2.2) * ESC * SS, (1530 / ESC + 1.1 - z) * ESC * SS)

    def pol(P, q, col, pint=0, rug=70, luz=0, alt=None):
        k = [P(*a) for a in q]; dc.polygon(k, fill=(*col, pint)); dr.polygon(k, fill=rug); dl.polygon(k, fill=luz)
        if alt is not None: dh.polygon(k, fill=alt)
    def lin(P, q, g=.007, col=(6, 6, 7)):
        k = [P(*a) for a in q]; n = max(1, round(g * ESC * SS)); dc.line(k, fill=(*col, 0), width=n, joint="curve"); dr.line(k, fill=200, width=n, joint="curve"); dh.line(k, fill=20, width=n + 2, joint="curve")
    def rec(x0, z0, x1, z1, r=.02, n=6):
        q = []
        for cx, cz, a in ((x1 - r, z1 - r, 0), (x0 + r, z1 - r, 90), (x0 + r, z0 + r, 180), (x1 - r, z0 + r, 270)): q += [(cx + r * math.cos(math.radians(a + 90 * t / n)), cz + r * math.sin(math.radians(a + 90 * t / n))) for t in range(n + 1)]
        return q
    NEG, GOMA, CRIS, CROMO = (7, 7, 8), (16, 16, 17), (9, 11, 13), (190, 192, 196)
    # --- lateral
    g = lambda y: float(techo(y)); b = lambda y: float(linea(y))
    def ventana(y0, y1, m=.0, alto=.075): Y = np.linspace(y0, y1, 40); return [(y, b(y) + .028 + m) for y in Y] + [(y, max(b(y) + .03 + m, b(y) + (g(y) - b(y)) * .87 - .03 - m)) for y in Y[::-1]]
    pol(lat, ventana(.93, -1.62, -.014), NEG, 0, 60, 0, 118)                 # marco negro continuo
    pol(lat, [(y, b(y) + .012) for y in np.linspace(.9, -1.6, 30)] + [(y, b(y) + .026) for y in np.linspace(-1.6, .9, 30)], CROMO, 0, 45)
    for y0, y1 in ((.62, -.27), (-.36, -1.18), (-1.23, -1.5)): pol(lat, ventana(y0, y1, .006), CRIS, 0, 8, 0, 112)
    pol(lat, ventana(.84, .67, .006), CRIS, 0, 8, 0, 112)
    for q in ([(.72, b(.72)), (.76, .8), (.74, .5), (.66, .33)], [(-.315, b(-.3)), (-.33, .6), (-.31, .33)], [(-1.24, b(-1.2)), (-1.2, .86), (-1.02, .74), (-.93, .55), (-.95, .33)], [(.66, .33), (-.95, .33)], [(1.0, .925), (.98, .86), (.76, .84)]): lin(lat, q)
    pol(lat, [(1.0, .2), (1.0, .285), (-.98, .285), (-.98, .2)], GOMA, 0, 190, 0, 110)      # talonera
    for y in (-.12, -.98): pol(lat, rec(y - .1, .795, y + .1, .835, .018), (8, 8, 9), 255, 70, 0, 215); lin(lat, [(y - .11, .782), (y + .09, .782)], .006)
    lin(lat, rec(-1.62, .78, -1.44, .93, .04) + [(-1.44, .89)], .005)                       # tapa del depósito
    lin(lat, [(1.86, .60), (1.72, .56), (1.78, .3)]); lin(lat, [(-1.86, .72), (-1.8, .5), (-1.84, .3)])      # paragolpes
    pol(lat, [(2.25, .60), (2.2, .705), (2.05, .765), (1.82, .775), (1.9, .69), (2.05, .625)], (150, 156, 162), 0, 12, 0, 150); pol(lat, [(2.23, .63), (2.17, .69), (2.0, .735), (1.93, .73), (2.06, .65)], (238, 240, 245), 0, 10, 130)
    pol(lat, [(-2.27, .82), (-2.23, .93), (-2.0, .945), (-1.84, .9), (-1.98, .845)], (92, 4, 5), 0, 12, 200, 150)
    pol(lat, [(2.25, .2), (2.25, .3), (1.8, .27), (1.8, .2)], GOMA, 0, 190); pol(lat, [(-2.27, .2), (-2.27, .4), (-1.85, .33), (-1.85, .2)], GOMA, 0, 190)
    # --- planta
    X = lambda y: float(borde(y))
    def luna(y0, y1, m): Y = np.linspace(y0, y1, 30); return [(y, X(y) - m) for y in Y] + [(y, -X(y) + m) for y in Y[::-1]]
    pol(pla, luna(1.03, .2, .025), NEG, 0, 60, 0, 116); pol(pla, luna(.985, .245, .06), CRIS, 0, 8); pol(pla, luna(-1.02, -1.79, .03), NEG, 0, 60, 0, 116); pol(pla, luna(-1.06, -1.75, .065), CRIS, 0, 8)
    pol(pla, [(1.075, .72), (1.03, .73), (1.03, -.73), (1.075, -.72)], GOMA, 0, 200, 0, 100)
    for s in (-1, 1): pol(pla, [(1.02, s * .05 + .1), (.99, s * .05 - .5), (.98, s * .05 - .5), (1.0, s * .05 + .1)], (14, 14, 15), 0, 170, 0, 200); lin(pla, [(1.09, .76 * s), (1.6, .73 * s), (2.02, .56 * s)]); lin(pla, [(-1.82, .7 * s), (-2.2, .68 * s)]); lin(pla, [(.2, .555 * s), (-1.0, .54 * s)], .006)
    lin(pla, [(2.02, .56), (2.08, 0), (2.02, -.56)]); lin(pla, [(-1.82, .7), (-1.82, -.7)])
    pol(pla, [(-.72, .012), (-.86, .03), (-.86, -.03), (-.72, -.012)], NEG, 0, 60, 0, 190)
    # --- frente
    pol(fre, rec(-.93, .1, .93, .285, .01), GOMA, 0, 190); pol(fre, rec(-.55, .3, .55, .47, .05), NEG, 0, 170, 0, 60)
    for z in np.arange(.32, .46, .028): dc.line([fre(-.53, z), fre(.53, z)], fill=(26, 26, 28, 0), width=5)
    pol(fre, [(-.46, .56), (-.42, .7), (.42, .7), (.46, .56), (.38, .53), (-.38, .53)], CROMO, 0, 40, 0, 170); pol(fre, [(-.44, .565), (-.405, .688), (.405, .688), (.44, .565), (.37, .542), (-.37, .542)], NEG, 0, 140, 0, 60)
    for z in np.arange(.555, .69, .022): dc.line([fre(-.41, z), fre(.41, z)], fill=(38, 38, 41, 0), width=5)
    k = fre(0, .622); r = .045 * ESC * SS; dc.ellipse([k[0] - r, k[1] - r, k[0] + r, k[1] + r], fill=(*CROMO, 0)); dc.ellipse([k[0] - r * .7, k[1] - r * .7, k[0] + r * .7, k[1] + r * .7], fill=(20, 24, 34, 0)); dh.ellipse([k[0] - r, k[1] - r, k[0] + r, k[1] + r], fill=220)
    for s in (-1, 1):
        pol(fre, [(s * .46, .6), (s * .47, .69), (s * .62, .745), (s * .9, .77), (s * .9, .66), (s * .66, .6)], (52, 55, 60), 0, 10, 0, 150); pol(fre, [(s * .5, .675), (s * .64, .725), (s * .9, .75), (s * .9, .735), (s * .64, .708), (s * .5, .66)], (240, 242, 248), 0, 10, 255)
        for x, z in ((.56, .642), (.68, .672)): k = fre(s * x, z); r = .033 * ESC * SS; dc.ellipse([k[0] - r, k[1] - r, k[0] + r, k[1] + r], fill=(205, 212, 222, 0)); dl.ellipse([k[0] - r, k[1] - r, k[0] + r, k[1] + r], fill=220); dc.ellipse([k[0] - r * .45, k[1] - r * .45, k[0] + r * .45, k[1] + r * .45], fill=(250, 252, 255, 0))
        pol(fre, [(s * .62, .32), (s * .62, .43), (s * .8, .45), (s * .8, .34)], NEG, 0, 150, 0, 70); k = fre(s * .7, .385); r = .03 * ESC * SS; dc.ellipse([k[0] - r, k[1] - r, k[0] + r, k[1] + r], fill=(200, 204, 210, 0))
    F = next((f for f in ("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf") if os.path.exists(f)), None)
    letra = lambda n: ImageFont.truetype(F, n) if F else ImageFont.load_default(n)
    def placa(P, z):
        pol(P, rec(-.26, z - .055, .26, z + .055, .012), (225, 226, 222), 0, 90, 0, 175); pol(P, rec(-.255, z - .05, -.215, z + .05, .005), (20, 50, 150), 0, 90); dc.text(P(.022, z), "4827 KTV", font=letra(74), fill=(15, 15, 16, 0), anchor="mm")
    placa(fre, .5)
    # --- zaga
    pol(zag, rec(-.93, .1, .93, .4, .01), GOMA, 0, 190); lin(zag, [(-.62, .955), (-.6, .74), (-.42, .62), (.42, .62), (.6, .74), (.62, .955)]); lin(zag, [(-.93, .56), (-.6, .57), (.6, .57), (.93, .56)], .006)
    for s in (-1, 1):
        pol(zag, [(s * .4, .84), (s * .42, .905), (s * .9, .95), (s * .9, .81), (s * .62, .81)], (92, 4, 5), 0, 12, 60, 150); pol(zag, [(s * .44, .865), (s * .44, .885), (s * .9, .925), (s * .9, .9)], (225, 22, 18), 0, 12, 255); pol(zag, [(s * .66, .825), (s * .67, .85), (s * .84, .855), (s * .83, .825)], (225, 225, 222), 0, 12, 0)
        pol(zag, rec(min(s * .5, s * .66), .27, max(s * .5, s * .66), .33, .025), CROMO, 0, 50, 0, 190); pol(zag, rec(min(s * .515, s * .645), .28, max(s * .515, s * .645), .32, .018), (4, 4, 4), 0, 200, 0, 40)
    placa(zag, .72); pol(zag, rec(-.3, .785, .3, .805, .008), CROMO, 0, 45, 0, 190)
    # rótulo policial, en la esquina libre
    q = (2048, 1310); dc.rectangle([q[0] - 500, q[1] - 85, q[0] + 500, q[1] + 85], fill=(0, 0, 0, 0)); dc.text(q, "POLICÍA", font=letra(150), fill=(255, 255, 255, 0), anchor="mm")
    C = Image.merge("RGBA", [x.resize((W, W), Image.LANCZOS) for x in C.split()]); R, L, H = (x.resize((W, W), Image.LANCZOS) for x in (R, L, H)); h = np.asarray(H.filter(ImageFilter.GaussianBlur(1.0)), float) / 255
    gy, gx = np.gradient(h); C.save(f"{J}/texturas/coche_c.png"); n = np.dstack((np.clip(.5 - gx * 1.6, 0, 1), np.clip(.5 + gy * 1.6, 0, 1), np.asarray(R) / 255., )); Image.fromarray((n * 255).astype("u1"), "RGB").save(f"{J}/texturas/coche_d.png"); L.resize((1024, 1024)).save(f"{J}/texturas/coche_l.png")


def modelar():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    def mat(n):
        m = bpy.data.materials.get(n)
        if m: return m
        m = bpy.data.materials.new(n); m.use_nodes = True; m.use_backface_culling = True; b = next(x for x in m.node_tree.nodes if x.type == "BSDF_PRINCIPLED")
        b.inputs["Base Color"].default_value = (*{"goma": (.02, .02, .022), "azul": (.01, .06, .75), "blanco": (.75, .75, .73), "luz": (1, .85, .55)}.get(n, (.5, .5, .5)), 1); b.inputs["Roughness"].default_value = .25 if n == "azul" else .8; return m
    def obj(n, v, f, m, suave=True):
        me = bpy.data.meshes.new(n); me.from_pydata(v, [], f); me.materials.append(mat(m)); me.polygons.foreach_set("use_smooth", [suave] * len(me.polygons)); o = bpy.data.objects.new(n, me); bpy.context.collection.objects.link(o); return o
    def act(o): bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); bpy.context.view_layer.objects.active = o
    Y = np.unique(np.r_[np.linspace(-2.27, -1.75, 11), np.linspace(-1.75, 1.05, 27), np.linspace(1.05, 2.25, 19), 2.235, 2.215, -2.25]); v, f = [], []
    for y in Y:
        s = seccion(y); v += [(x, y, z) for x, z in s] + [(-x, y, z) for x, z in reversed(s[1:-1])]
    n = len(v) // len(Y); f = [(r * n + (k + 1) % n, r * n + k, (r + 1) * n + k, (r + 1) * n + (k + 1) % n) for r in range(len(Y) - 1) for k in range(n)] + [tuple(range(n)), tuple(reversed(range((len(Y) - 1) * n, len(Y) * n)))]
    c = obj("Carroceria", v, f, "carroceria"); act(c); bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.mesh.normals_make_consistent(inside=False); bpy.ops.object.mode_set(mode="OBJECT")
    for y in (1.4, -1.38):
        for s in (-1, 1):
            bpy.ops.mesh.primitive_cylinder_add(vertices=40, radius=.385, depth=.5, location=(s * .86, y, .345), rotation=(0, math.pi / 2, 0)); q = bpy.context.object; q.data.materials.append(mat("goma"))
            act(c); b = c.modifiers.new("b", "BOOLEAN"); b.object = q; b.solver = "EXACT"; b.operation = "DIFFERENCE"; b.material_mode = "TRANSFER"; bpy.ops.object.modifier_apply(modifier="b"); bpy.data.objects.remove(q)
    act(c); bpy.ops.object.shade_smooth_by_angle(angle=math.radians(42))
    print("carroceria", len(c.data.polygons), [round(x, 2) for x in c.dimensions], [m.name for m in c.data.materials])
    p = [c]
    for s in (-1, 1):   # retrovisores
        bpy.ops.mesh.primitive_uv_sphere_add(segments=14, ring_count=8, radius=1, location=(s * 1.0, .72, 1.0)); q = bpy.context.object; q.scale = (.115, .07, .07); q.data.materials.append(mat("carroceria")); bpy.ops.object.shade_smooth()
        for w in q.data.vertices: w.co.y = max(w.co.y, -.55)
        p.append(q); bpy.ops.mesh.primitive_cube_add(size=1, location=(s * .905, .72, .965)); q = bpy.context.object; q.scale = (.1, .05, .03); q.data.materials.append(mat("goma")); p.append(q)
    bpy.ops.object.select_all(action="DESELECT")
    for q in p: q.select_set(True)
    bpy.context.view_layer.objects.active = c; bpy.ops.object.transform_apply(); bpy.ops.object.join()

    def grupo(nombre, piezas, piv):
        ob = []
        for m, ce, t in piezas:
            bpy.ops.mesh.primitive_cube_add(size=1, location=ce); q = bpy.context.object; q.scale = t; q.data.materials.append(mat(m)); bpy.ops.object.transform_apply(location=False); b = q.modifiers.new("b", "BEVEL"); b.width = min(t) * .3; b.segments = 2; bpy.ops.object.modifier_apply(modifier="b"); bpy.ops.object.shade_smooth_by_angle(angle=.7); ob.append(q)
        bpy.ops.object.select_all(action="DESELECT")
        for q in ob: q.select_set(True)
        bpy.context.view_layer.objects.active = ob[0]; bpy.ops.object.join(); o = bpy.context.object; bpy.context.scene.cursor.location = piv; bpy.ops.object.origin_set(type="ORIGIN_CURSOR"); o.name = nombre; o.parent = c
    grupo("Sirena", [("goma", (0, -.25, 1.485), (1.1, .3, .05)), ("azul", (-.32, -.25, 1.55), (.44, .26, .1)), ("azul", (.32, -.25, 1.55), (.44, .26, .1)), ("blanco", (0, -.25, 1.545), (.18, .24, .08))], (0, -.25, 1.48))
    grupo("Taxi", [("goma", (0, -.25, 1.475), (.5, .16, .04)), ("luz", (0, -.25, 1.54), (.44, .12, .12))], (0, -.25, 1.48))
    # ruedas escaneadas
    antes = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=f"{PH}/covered_car/covered_car.gltf"); nuevos = [o for o in bpy.data.objects if o not in antes]
    w = max((o for o in nuevos if "wheel" in o.name), key=lambda o: o.matrix_world.translation.x); act(w); m = w.modifiers.new("d", "DECIMATE"); m.ratio = 620 / len(w.data.polygons); bpy.ops.object.modifier_apply(modifier="d"); w.data.transform(w.matrix_world)
    q = np.array([x.co for x in w.data.vertices]); ce = (q.min(0) + q.max(0)) / 2; t = q.max(0) - q.min(0); fuera = np.sign(ce[0]); print("rueda", t, "lado", fuera, len(w.data.polygons)); e = .68 / t[2]
    w.data.transform(Matrix.Diagonal((1.25, e, e, 1)) @ Matrix.Translation(-Vector(ce)))
    for s in w.material_slots: s.material.name = "ph_covered_car"
    me = w.data
    for o in nuevos: bpy.data.objects.remove(o)
    for n_, x, y in (("RuedaDI", -.79, 1.4), ("RuedaDD", .79, 1.4), ("RuedaTI", -.79, -1.38), ("RuedaTD", .79, -1.38)):
        d = me.copy()
        if math.copysign(1, x) != fuera: d.transform(Matrix.Rotation(math.pi, 4, "Z"))
        o = bpy.data.objects.new(n_, d); bpy.context.collection.objects.link(o); o.location = (x, y, .34); o.parent = c
    bpy.ops.export_scene.gltf(filepath=f"{J}/modelos/coche.glb", export_image_format="NONE", export_apply=True, export_animations=False); print("OK coche", sum(len(o.data.polygons) for o in bpy.data.objects))


dibujar(); modelar()
