# SPDX-License-Identifier: AGPL-3.0-or-later
"""Genera todos los modelos del juego con Blender 5.3 (modulo bpy) y los exporta a GLB.
Uso: python herramientas/crear_modelos.py juego/modelos
Convenio: el frente de cada modelo mira a +Y en Blender (-Z en Godot)."""
import bpy, math, random, sys, os
from mathutils import Vector, Matrix, Euler

SALIDA = os.path.abspath(sys.argv[-1])
COL = {
    "piel": (.72, .48, .35), "camisa": (.12, .2, .42), "pantalon": (.06, .07, .12), "zapato": (.02, .02, .02),
    "pelo": (.07, .04, .025), "gorra": (.03, .05, .13), "capucha": (.025, .025, .03), "metal": (.35, .37, .4),
    "pintura": (.5, .07, .06), "cristal": (.03, .05, .08), "goma": (.015, .015, .015), "faro": (1, .92, .7),
    "piloto": (.7, .02, .02), "azul": (.03, .1, .9), "rojo": (.9, .03, .03),
    "ladrillo": (.36, .15, .1), "hormigon": (.42, .41, .39), "yeso": (.62, .54, .42), "torre": (.16, .2, .26),
    "ventana": (.07, .1, .15), "toldo": (.5, .1, .1), "techo": (.14, .13, .13), "teja": (.38, .13, .08),
    "madera": (.3, .17, .08), "hoja": (.09, .24, .07), "hoja2": (.16, .33, .08), "tronco": (.17, .1, .06),
    "contenedor": (.07, .25, .15), "granero": (.42, .07, .05), "blanco": (.8, .78, .72), "patata": (.5, .33, .15),
    "tierra": (.2, .11, .06), "marco": (.05, .05, .048), "bajo": (.3, .29, .27), "caliza": (.62, .56, .46), "ladrillo2": (.4, .3, .22), "rotulo": (.03, .035, .04), "aparato": (.42, .43, .43), "puerta": (.12, .13, .14), "piedra": (.5, .47, .42), "reja": (.03, .035, .04), "luz": (1, .8, .5), "labio": (.5, .24, .2), "ambar": (1, .45, .05), "verde": (.05, .8, .25), "neon": (.2, .8, 1), "vela": (.86, .85, .8), "palma": (.13, .25, .05), "lona": (.75, .72, .62), "casco": (.82, .83, .84), "antideslizante": (.55, .55, .52), "asiento": (.72, .68, .6),
    "esmalte": (.3, .36, .37), "colchon": (.42, .47, .5), "manta": (.13, .15, .17), "almohada": (.68, .68, .64), "acero": (.55, .57, .58), "taquilla": (.16, .24, .27),
}

def limpiar():
    bpy.ops.wm.read_factory_settings(use_empty=True)

def mat(n):
    m = bpy.data.materials.get(n)
    if m: return m
    m = bpy.data.materials.new(n)
    m.use_nodes = True; m.use_backface_culling = True
    b = next(x for x in m.node_tree.nodes if x.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = (*COL[n], 1)
    b.inputs["Roughness"].default_value = .25 if n in ("cristal", "pintura", "ventana") else .85
    return m

def acabar(o, m, bisel=0.0, seg=2):
    o.data.materials.clear(); o.data.materials.append(mat(m))
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    if bisel:
        b = o.modifiers.new("b", "BEVEL"); b.width = bisel; b.segments = seg
        bpy.ops.object.modifier_apply(modifier="b")
        for p in o.data.polygons: p.use_smooth = True
        w = o.modifiers.new("w", "WEIGHTED_NORMAL"); bpy.ops.object.modifier_apply(modifier=w.name)
    return o

def suelta(m, v, f, c=(0, 0, 0), rot=(0, 0, 0), suaves=()):
    """Pieza creada sin operadores: miles de ellas en segundos."""
    me = bpy.data.meshes.new("s"); R = Euler(rot).to_matrix(); C = Vector(c); me.from_pydata([R @ Vector(x) + C for x in v], [], f); me.materials.append(mat(m))
    for i in suaves: me.polygons[i].use_smooth = True
    o = bpy.data.objects.new("s", me); bpy.context.collection.objects.link(o); return o

def caja(m, c, t, bisel=0.0, rot=(0, 0, 0)):
    if not bisel:
        x, y, z = (k / 2 for k in t)
        return suelta(m, [(-x, -y, -z), (x, -y, -z), (x, y, -z), (-x, y, -z), (-x, -y, z), (x, -y, z), (x, y, z), (-x, y, z)], [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], c, rot)
    bpy.ops.mesh.primitive_cube_add(size=1, location=c, rotation=rot)
    o = bpy.context.object; o.scale = t
    if m == "ventana":   # un valor por ventana: el shader decide con el si esta encendida
        u = random.randrange(400) + .5
        for d in o.data.uv_layers.active.data: d.uv = (u, .5)
    return acabar(o, m, bisel)

def vidrio(c, n, w, h, celda=4):
    """Hueco de ventana. UV = posición dentro de la ventana; UV2 = (celda del atlas, identificador)."""
    n = Vector((n[0], n[1], 0)).normalized(); u = Vector((-n.y, n.x, 0)); c = Vector(c)
    me = bpy.data.meshes.new("v"); me.from_pydata([c - u * w / 2 - Vector((0, 0, h / 2)), c + u * w / 2 - Vector((0, 0, h / 2)), c + u * w / 2 + Vector((0, 0, h / 2)), c - u * w / 2 + Vector((0, 0, h / 2))], [], [(0, 1, 2, 3)])
    o = bpy.data.objects.new("v", me); bpy.context.collection.objects.link(o); me.materials.append(mat("ventana"))
    a, b = me.uv_layers.new(name="UVMap"), me.uv_layers.new(name="UV2"); i = random.randrange(400)
    for l, q in enumerate(((0, 0), (1, 0), (1, 1), (0, 1))): a.data[l].uv = q; b.data[l].uv = (celda + .5, 1 - (i + .5))
    return o

def cil(m, c, r, h, v=12, r2=None, rot=(0, 0, 0), suave=True):
    r2 = r if r2 is None else r2; a = [2 * math.pi * k / v for k in range(v)]
    return suelta(m, [(r * math.cos(x), r * math.sin(x), -h / 2) for x in a] + [(r2 * math.cos(x), r2 * math.sin(x), h / 2) for x in a],
                  [(k, (k + 1) % v, v + (k + 1) % v, v + k) for k in range(v)] + [tuple(reversed(range(v))), tuple(range(v, 2 * v))], c, rot, range(v) if suave else ())

def bola(m, c, t, sub=2):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=sub, radius=1, location=c)
    o = bpy.context.object; o.scale = t; acabar(o, m)
    for p in o.data.polygons: p.use_smooth = True
    return o

def uv_metros(o):
    """Proyeccion de caja en metros: la escala de cada textura la decide el motor. Los vidrios conservan la suya."""
    me = o.data; uv = me.uv_layers.get("UVMap") or me.uv_layers.new(name="UVMap"); mw = o.matrix_world
    for p in me.polygons:
        if me.materials[p.material_index].name == "ventana": continue
        n = p.normal; e = max(range(3), key=lambda k: abs(n[k])); a, b = ((1, 2), (0, 2), (0, 1))[e]
        for l in p.loop_indices:
            c = mw @ me.vertices[me.loops[l].vertex_index].co; uv.data[l].uv = (c[a], c[b])

def unir(nombre, piezas, pivote=(0, 0, 0), padre=None):
    bpy.ops.object.select_all(action="DESELECT")
    for p in piezas: p.select_set(True)
    bpy.context.view_layer.objects.active = piezas[0]
    if not piezas[0].data.uv_layers.get("UVMap"): piezas[0].data.uv_layers.new(name="UVMap")
    if len(piezas) > 1: bpy.ops.object.join()
    o = bpy.context.object
    bpy.context.scene.cursor.location = pivote
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
    o.name = nombre
    uv_metros(o)
    if padre:
        bpy.context.view_layer.update()
        o.parent = padre; o.matrix_parent_inverse = padre.matrix_world.inverted()
        # posicion local limpia, sin inversa residual
        mw = o.matrix_world.copy(); o.matrix_parent_inverse.identity(); o.matrix_world = mw
    return o

def exportar(n):
    ruta = os.path.join(SALIDA, n + ".glb")
    bpy.ops.export_scene.gltf(filepath=ruta, export_format="GLB", export_yup=True, export_apply=True,
                              export_texcoords=True, export_animations=False)
    print("OK", n, sum(len(o.data.polygons) for o in bpy.data.objects if o.type == "MESH"), "caras")

def tubo(m, anillos, n=14, cierre=True):
    """Superficie por secciones: anillos = [(x, y, z, rx, ry)] de abajo arriba."""
    v = [(x + rx * math.cos(2 * math.pi * k / n), y + ry * math.sin(2 * math.pi * k / n), z) for x, y, z, rx, ry in anillos for k in range(n)]
    f = [(r * n + k, r * n + (k + 1) % n, (r + 1) * n + (k + 1) % n, (r + 1) * n + k) for r in range(len(anillos) - 1) for k in range(n)]
    if cierre: f += [tuple(reversed(range(n))), tuple(range((len(anillos) - 1) * n, len(anillos) * n))]
    return malla(m, v, f, 50)

def malla(m, v, f, angulo=None):
    me = bpy.data.meshes.new("m"); me.from_pydata(v, [], f); me.update()
    o = bpy.data.objects.new("m", me); bpy.context.collection.objects.link(o); me.materials.append(mat(m))
    bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); bpy.context.view_layer.objects.active = o
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.mesh.normals_make_consistent(inside=False); bpy.ops.object.mode_set(mode="OBJECT")
    if angulo: bpy.ops.object.shade_smooth_by_angle(angle=math.radians(angulo))
    return o

def viga(m, a, b, g):
    a, b = Vector(a), Vector(b); d = b - a
    return caja(m, (a + b) / 2, (g[0], g[1], d.length), 0, d.to_track_quat("Z", "Y").to_euler())

def deformar(o, fn):
    for v in o.data.vertices: v.co = fn(v.co.copy())
    o.data.update(); return o

def ventanas(w, d, h0, plantas, alto, nx, ny, vw=1.5, vh=1.6, marco="piedra", celda=6):
    p = []
    for j in range(plantas):
        z = h0 + alto * (j + .5)
        for ejes, n in ((nx, 0), (ny, 1)):
            for i in range(ejes):
                for s in (-1, 1):
                    L, P = (w, d) if n == 0 else (d, w); a = -L / 2 + L * (i + .5) / ejes; f = s * P / 2
                    c, q = ((a, f + s * .06, z), (0, s)) if n == 0 else ((f + s * .06, a, z), (s, 0))
                    p.append(vidrio(c, q, vw, vh, celda))
                    for dz, g in ((-vh / 2 - .08, .16), (vh / 2 + .07, .14)): p.append(caja(marco, (c[0], c[1], z + dz), (vw + .3, .3, g) if n == 0 else (.3, vw + .3, g)))
    return p

def cornisa(m, L, z, perfil):
    """Moldura corrida alrededor de una planta cuadrada de lado L; perfil = [(vuelo, altura)]."""
    v = [(x * (L / 2 + f), y * (L / 2 + f), z + h) for f, h in perfil for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    return malla(m, v, [(r * 4 + k, r * 4 + (k + 1) % 4, r * 4 + 4 + (k + 1) % 4, r * 4 + 4 + k) for r in range(len(perfil) - 1) for k in range(4)], 25)
CORONA = [(0, 0), (.08, .05), (.08, .2), (.16, .26), (.2, .4), (.42, .52), (.5, .6), (.5, .74), (.56, .78), (.56, .88), (0, .95)]
IMPOSTA = [(0, 0), (.1, .04), (.1, .16), (.2, .24), (.2, .34), (0, .38)]
FILETE = [(0, 0), (.09, .03), (.09, .14), (0, .17)]
TAM = {0: (2.12, 2.3), 1: (1.12, 2.3), 2: (2.62, 2.3), 3: (2.08, 2.8), 4: (2.9, 2.9), 5: (5.4, 2.7), 6: (1.5, 1.6)}

def edificios():
    # todos con planta de 15 x 15 m y bajos comerciales en las cuatro caras: (muro, plantas, huecos por cara, celdas de ventana)
    TIPOS = {"edificio_a": ("ladrillo", 5, 5, (0, 1, 2, 1, 0)), "edificio_b": ("yeso", 4, 5, (1, 1, 1, 1, 1)), "edificio_c": ("torre", 11, 5, (4,) * 5), "edificio_d": ("hormigon", 7, 5, (6, 0, 6, 0, 6)),
             "edificio_e": ("torre", 24, 5, (4,) * 5), "edificio_f": ("ladrillo2", 6, 6, (1, 1, 1, 1, 1, 1)), "edificio_g": ("caliza", 9, 5, (1, 2, 1, 2, 1))}
    for n, (muro, plantas, nx, celdas) in TIPOS.items():
        limpiar(); random.seed(n); alto = 3.3; H = 4.4 + plantas * alto; cristal = n in ("edificio_c", "edificio_e")
        p = [caja(muro, (0, 0, 4.4 + (H - 4.4) / 2), (15, 15, H - 4.4)), caja("bajo", (0, 0, 2.2), (15, 15, 4.4)), caja("techo", (0, 0, H + .02), (14.6, 14.6, .1)),
             cornisa("piedra", 15, 0, [(.1, 0), (.1, .5), (0, .56)]), cornisa("piedra", 15, 4.05, IMPOSTA)]
        if cristal: p += [cornisa("metal", 15, H - .3, [(0, 0), (.12, 0), (.12, 1.2), (-.2, 1.2), (-.2, .3)])]
        else: p += [cornisa("piedra", 15, H - .55, CORONA), cornisa(muro, 15, H + .4, [(0, 0), (0, .55), (-.3, .55), (-.3, -.4)]), cornisa("piedra", 15, H + .95, [(.06, 0), (.06, .1), (-.36, .1), (-.36, 0)])]
        fino = []   # detalle que solo se dibuja de cerca
        for k in range(4):
            dt = []; q = [vidrio((-3.9, 7.57, 1.95), (0, 1), 5.4, 2.7, 5), vidrio((4.75, 7.57, 1.95), (0, 1), 4.2, 2.7, 5), vidrio((.9, 7.6, 1.42), (0, 1), 1.9, 2.8, 3)]
            q += [caja("rotulo", (-3.9, 7.62, 3.62), (5.7, .16, .6), .02), caja("rotulo", (4.75, 7.62, 3.62), (4.4, .16, .6), .02)] + [caja("piedra", (x, 7.58, 2), (.4, .24, 4)) for x in (-7.2, -.55, 2.3, 7.2)]
            if k % 2 == 0: q += [malla("toldo", [(-6.7, 7.7, 3.3), (-1.1, 7.7, 3.3), (-1.1, 9, 2.75), (-6.7, 9, 2.75), (-1.1, 9, 2.5), (-6.7, 9, 2.5)], [(0, 3, 2, 1), (3, 5, 4, 2)])]
            for j in range(plantas):
                z = 4.4 + alto * (j + .5)
                for i in range(nx):
                    x = -7.5 + 15 * (i + .5) / nx; c = celdas[i % len(celdas)]; w, h = TAM[c]; w = min(w, 15 / nx - .25) if not cristal else 15 / nx - .1; h = h if not cristal else alto - .3
                    q.append(vidrio((x, 7.5 + (.12 if not cristal else .04), z - (.1 if not cristal else 0)), (0, 1), w, h, c))
                    if cristal: continue
                    zb, zt = z - .1 - h / 2, z - .1 + h / 2
                    dt += [caja("marco" if c < 3 else "piedra", (x, 7.6, zt + .04), (w + .16, .34, .12)), caja("piedra", (x, 7.6, zb - .05), (w + .24, .36, .1))] + [caja("marco" if c < 3 else "piedra", (x + s * (w / 2 + .01), 7.55, (zb + zt) / 2), (.05, .14, h)) for s in (-1, 1)]
                    if (n == "edificio_b" and k % 2 == 0) or (n == "edificio_g" and c == 2 and k % 2 == 0 and j % 2 == 0):   # balcones de forja
                        b = w + .7; q += [caja("piedra", (x, 7.95, zb - .1), (b + .1, .9, .14))]; dt += [caja("reja", (x, 8.36, zb + t), (b, .035, .045)) for t in (.06, .95)] + [caja("reja", (x - b / 2 + b * t / 14, 8.36, zb + .5), (.018, .018, .9)) for t in range(15)] + [caja("reja", (x + s * b / 2, 7.95, zb + t), (.035, .85, .045)) for s in (-1, 1) for t in (.06, .95)] + [caja("reja", (x + s * b / 2, 7.65 + t * .18, zb + .5), (.018, .018, .9)) for s in (-1, 1) for t in range(4)]
                    elif n in ("edificio_d", "edificio_f") and zb > 7.5 and (i * 7 + j * 3 + k) % 5 == 0: dt += [caja("aparato", (x + .1, 7.85, zb + .2), (.8, .42, .52), .03), cil("goma", (x + .02, 8.07, zb + .2), .2, .02, 14, rot=(math.pi / 2, 0, 0))]
                if cristal: q.append(caja("metal", (0, 7.55, 4.4 + alto * j), (15.1, .16, .3)))
            if cristal: q += [caja("metal", (-7.5 + 15 * i / nx, 7.58, 4.4 + (H - 4.4) / 2), (.1, .2, H - 4.4)) for i in range(nx + 1)]
            if n == "edificio_d": q += [caja("hormigon", (-7.5 + 15 * i / nx, 7.6, 4.4 + (H - 4.9) / 2), (.4, .3, H - 4.9)) for i in range(nx + 1)]
            if not cristal and k == 1: q.append(cil("metal", (7.1, 7.6, H / 2), .06, H - .6, 8))
            for o in q + dt: o.matrix_world = Matrix.Rotation(k * math.pi / 2, 4, "Z") @ o.matrix_world
            p += q; fino += dt
        if not cristal: fino += [cornisa("piedra", 15, 4.35 + alto * j, FILETE) for j in range(1, plantas) if n not in ("edificio_d",)]
        # azotea
        p += [caja("aparato", (3, -2, H + 1), (2.4, 2.4, 1.6), .05), cil("goma", (3, -2, H + 1.82), .9, .06, 20), caja("aparato", (-4, 3.6, H + .8), (1.6, 1.6, 1.2), .05), caja(muro, (-3.6, -3.6, H + 1.4), (3, 3, 2.6)), caja("techo", (-3.6, -3.6, H + 2.75), (3.3, 3.3, .14)), caja("puerta", (-2.08, -3.6, H + 1.2), (.06, 1, 2))]
        p += [viga("aparato", (-4, 2.8, H + .5), (2, -1.5, H + .5), (.35, .35)), cil("metal", (5.5, 5.5, H + 1), .12, 1.8, 10), cil("metal", (5.5, 4.9, H + .8), .08, 1.4, 10)]
        if n in ("edificio_a", "edificio_b", "edificio_f"):   # deposito de agua
            p += [cil("madera", (4, 4, H + 4.1), 1.35, 2.6, 18)] + [cil("reja", (4, 4, H + 3 + t * .55), 1.37, .05, 18) for t in range(5)] + [cil("techo", (4, 4, H + 5.9), 1.5, 1.1, 18, .05)] + [viga("reja", (4 + a, 4 + b, H + .1), (4 + a * .8, 4 + b * .8, H + 2.8), (.14, .14)) for a in (-1, 1) for b in (-1, 1)]
        if n in ("edificio_a", "edificio_f"):   # escalera de incendios
            for k in range(plantas):
                z = 4.7 + k * alto; fino += [caja("reja", (8.05, 3 - 6 + t * .3, z), (1.1, .05, .04)) for t in range(16)] + [caja("reja", (8.55, -.75, z + t), (.04, 4.6, .04)) for t in (0, .5, 1)] + [caja("reja", (8.55, -3 + t * .9, z + .5), (.03, .03, 1)) for t in range(6)]
                if k < plantas - 1: fino += [viga("reja", (7.9 + a, -2.6, z), (7.9 + a, .9, z + alto), (.04, .16)) for a in (0, .55)] + [caja("reja", (8.17, -2.6 + 3.5 * t / 11, z + alto * t / 11), (.55, .2, .03)) for t in range(1, 11)]
        if n == "edificio_e": p += [caja("torre", (0, 0, H + 4), (9, 9, 8)), cornisa("metal", 9, H + 7.7, [(0, 0), (.15, 0), (.15, .5), (0, .5)])] + [caja("neon", (0, s * 4.55, H + 7.2), (9.2, .1, .3)) for s in (-1, 1)] + [caja("neon", (s * 4.55, 0, H + 7.2), (.1, 9.2, .3)) for s in (-1, 1)] + [cil("metal", (3.95, 3.95, H + 14), .3, 14, 8, .05), bola("rojo", (3.95, 3.95, H + 21), (.25, .25, .25), 1)] + [caja("blanco", (x, 0, H + 8.02), (.34, 3, .05)) for x in (-.95, .95)] + [caja("blanco", (0, 0, H + 8.02), (1.6, .34, .05))] + [caja("ambar", (math.cos(t * math.pi / 16) * 3.1, math.sin(t * math.pi / 16) * 3.1, H + 8.02), (.14, .63, .05), rot=(0, 0, t * math.pi / 16)) for t in range(32)]
        unir("Base", p)
        if fino: unir("Fino", fino)
        exportar(n)
    limpiar()   # comisaria 30 x 18
    p = [caja("hormigon", (0, 0, 4.5), (30, 18, 9)), caja("techo", (0, 0, 9.15), (30.8, 18.8, .3)), caja("azul", (0, 9.1, 7.9), (30.1, .15, .9)),
         caja("hormigon", (0, 10.5, 3.7), (9, 3.4, .4)), vidrio((0, 9.05, 1.6), (0, 1), 4, 3, 5), cil("metal", (13, 11, 5), .07, 10), caja("azul", (12.1, 11, 9.3), (1.7, .04, 1.1))]
    p += [cil("hormigon", (x, 11.7, 1.75), .25, 3.5) for x in (-4, 4)] 
    v = ventanas(30, 18, 1.2, 2, 3.3, 8, 5, 1.6, 1.7)
    fuera = {7, 9, 28}   # dos ventanas y la cornisa que chocaban con la puerta
    for i in fuera: bpy.data.objects.remove(v[i])
    p += [q for i, q in enumerate(v) if i not in fuera]
    p += [caja("hormigon", (s * 8.5, 9.04, 1.9), (13, .22, .12)) for s in (-1, 1)] + [caja("metal", (x, 9.1, 1.6), (.12, .12, 3.1)) for x in (-2.05, 0, 2.05)] + [caja("metal", (0, 9.1, 3.15), (4.2, .12, .14))]
    unir("comisaria", p); exportar("comisaria")
    limpiar()   # casa 10 x 8
    def tejado(w, d, z, h, m):
        me = bpy.data.meshes.new("t"); a, b = w / 2, d / 2
        me.from_pydata([(-a, -b, z), (a, -b, z), (a, b, z), (-a, b, z), (-a, 0, z + h), (a, 0, z + h)], [], [(0, 3, 2, 1), (0, 1, 5, 4), (2, 3, 4, 5), (1, 2, 5), (3, 0, 4)])
        o = bpy.data.objects.new("t", me); bpy.context.collection.objects.link(o); me.materials.append(mat(m)); return o
    p = [caja("yeso", (0, 0, 1.6), (10, 8, 3.2)), tejado(11, 9.4, 3.2, 2.4, "teja"), caja("madera", (0, 4, 1.15), (1.2, .15, 2.3)), caja("ladrillo", (3, -1.5, 5), (.9, .9, 2.2)), caja("madera", (0, 5, .1), (4, 2, .2))]
    p += [vidrio((x, y * 1.01, 1.8), (0, math.copysign(1, y)), 1.5, 1.3) for x in (-3, 3) for y in (-4, 4)] + [caja("blanco", (x, y, z), (1.8, .16, .12)) for x in (-3, 3) for y in (-4, 4) for z in (1.08, 2.52)]
    unir("casa", p); exportar("casa")
    limpiar()   # granero
    p = [caja("granero", (0, 0, 2.6), (9, 12, 5.2)), caja("blanco", (0, 6.02, 1.9), (3.6, .1, 3.8)), caja("granero", (0, 6.07, 1.9), (3.2, .1, 3.4)), caja("blanco", (0, 6.12, 1.9), (.25, .08, 4.5), 0, (0, .75, 0)), caja("blanco", (0, 6.12, 1.9), (.25, .08, 4.5), 0, (0, -.75, 0))]
    t = tejado(13, 10, 5.2, 3, "techo"); t.rotation_euler = (0, 0, math.pi / 2); p.append(t)
    unir("granero", p); exportar("granero")

def objetos():
    limpiar(); unir("farola", [cil("metal", (0, 0, 3), .09, 6, 8, .06), cil("metal", (0, 0, .2), .18, .4, 8), caja("metal", (0, .8, 5.95), (.09, 1.7, .09)), caja("metal", (0, 1.5, 5.9), (.32, .7, .14), .03), caja("luz", (0, 1.5, 5.81), (.24, .55, .05))]); exportar("farola")
    limpiar(); poste = unir("Poste", [cil("metal", (0, 0, 2), .07, 4, 8), cil("metal", (0, 0, .15), .16, .3, 8)])
    unir("Cabezal", [caja("blanco", (0, .1, 4.1), (.24, .6, .24), .04), cil("goma", (0, .44, 4.1), .08, .1, 12, rot=(math.pi / 2, 0, 0)), caja("piloto", (.08, .41, 4.19), (.03, .02, .03))], (0, 0, 4.1), poste); exportar("camara")
    limpiar(); unir("contenedor", [caja("contenedor", (0, 0, .75), (2.2, 1.2, 1.2), .05), caja("contenedor", (0, .05, 1.4), (2.3, 1.35, .12), .03), caja("goma", (0, 0, .1), (1.8, 1, .16))] + [caja("contenedor", (x, .62, .75), (.09, .08, 1)) for x in (-.8, -.3, .3, .8)]); exportar("contenedor")
    limpiar(); unir("carga", [caja("pintura", (0, 0, 1.3), (2.44, 6.1, 2.6))] + [caja("pintura", (s * 1.24, -2.8 + i * .4, 1.3), (.06, .18, 2.3)) for i in range(15) for s in (-1, 1)] + [caja("metal", (x, 3.07, 1.3), (.06, .06, 2.4)) for x in (-.7, -.3, .3, .7)]); exportar("carga")
    limpiar(); unir("banco", [caja("madera", (0, y, .48), (1.8, .13, .05), .01) for y in (-.18, 0, .18)] + [caja("madera", (0, -.28, z), (1.8, .04, .13), .01) for z in (.7, .88)] + [caja("metal", (x, -.05, .35), (.06, .5, .7)) for x in (-.7, .7)]); exportar("banco")
    limpiar(); unir("caja", [caja("madera", (0, 0, .5), (1, 1, 1), .02)] + [caja("tronco", (0, s * .5, z), (1.04, .05, .1)) for s in (-1, 1) for z in (.08, .92)]); exportar("caja")
    limpiar(); unir("torreta", [caja("metal", (x, y, 4), (.25, .25, 8)) for x in (-1.3, 1.3) for y in (-1.3, 1.3)] + [caja("hormigon", (0, 0, 8.1), (3.6, 3.6, .3)), caja("hormigon", (0, 0, 8.8), (3.3, 3.3, 1.1)), caja("ventana", (0, 0, 9.8), (3.1, 3.1, .9)), caja("techo", (0, 0, 10.4), (4, 4, .3))]); exportar("torreta")
    limpiar(); unir("verja", [cil("metal", (-2 + i * .25, 0, 1.6), .025, 3.2, 6) for i in range(17)] + [caja("metal", (0, 0, z), (4.1, .06, .08)) for z in (.2, 1.6, 3.1)]); exportar("verja")
    limpiar(); random.seed(2)
    p = [bola("tierra", (0, 0, .02), (.5, .5, .16), 2)]
    for i in range(9):
        a = i * 2.4; q = .12 + .02 * i; p.append(caja("hoja2" if i % 2 else "hoja", (math.cos(a) * q, math.sin(a) * q, .32 + .02 * i), (.22, .13, .03), .01, (random.uniform(-.5, .5), random.uniform(-.5, .5), a)))
    p.append(cil("hoja", (0, 0, .25), .02, .35, 6)); unir("planta", p); exportar("planta")
    limpiar(); unir("patata", [bola("patata", (0, 0, .1), (.13, .1, .09)), bola("patata", (.18, .1, .08), (.1, .08, .07)), bola("patata", (-.1, .17, .08), (.09, .11, .075))]); exportar("patata")

def calle():
    limpiar(); unir("semaforo", [cil("reja", (0, 0, 2.2), .07, 4.4, 10), cil("reja", (0, 0, .15), .14, .3, 10), caja("reja", (0, .2, 3.9), (.32, .26, .95), .04)] + [cil(m, (0, .335, z), .1, .03, 14, rot=(math.pi / 2, 0, 0)) for m, z in (("goma", 4.2), ("ambar", 3.9), ("goma", 3.6))] + [caja("reja", (0, .4, z + .12), (.24, .16, .02)) for z in (4.2, 3.9, 3.6)]); exportar("semaforo")
    limpiar(); unir("parada", [caja("reja", (x, y, 1.25), (.08, .08, 2.5)) for x in (-1.9, 1.9) for y in (-.6, .5)] + [caja("reja", (0, 0, 2.53), (4.2, 1.6, .1), .02), caja("cristal", (0, -.6, 1.3), (3.7, .04, 1.9)), caja("madera", (-.4, -.35, .5), (2.4, .4, .06)), caja("reja", (-1.4, -.35, .25), (.06, .3, .5)), caja("reja", (.6, -.35, .25), (.06, .3, .5)), caja("luz", (1.9, 0, 1.4), (.1, .9, 1.5)), caja("luz", (0, 0, 2.46), (3.4, .2, .04))]); exportar("parada")
    limpiar(); unir("cabina", [caja("rojo", (x, y, 1.15), (.08, .08, 2.3)) for x in (-.45, .45) for y in (-.45, .45)] + [caja("rojo", (0, 0, 2.4), (1.05, 1.05, .25), .04), caja("luz", (0, .5, 2.4), (.75, .06, .13)), caja("cristal", (-.45, 0, 1.2), (.03, .82, 1.9)), caja("cristal", (.45, 0, 1.2), (.03, .82, 1.9)), caja("reja", (0, -.42, 1.35), (.5, .14, .7), .02), caja("metal", (0, -.34, 1.45), (.22, .04, .25)), caja("rojo", (0, 0, .06), (1, 1, .12))]); exportar("cabina")

def orientar(o, fuera=True, centro=(0, 0, .2), arriba=False):
    """Pone las caras mirando hacia fuera del eje longitudinal (o hacia dentro, o hacia arriba)."""
    me = o.data
    for q in me.polygons:
        c = q.center; d = Vector((0, 0, 1)) if arriba else Vector((c.x - centro[0], 0, c.z - centro[2]))
        if (q.normal.dot(d) > 0) != (fuera or arriba): q.flip()
    me.update(); return o

def casco(L, B, calado, borda, banera, n=22, m="pintura"):
    """Casco por secciones, con la proa hacia +Y y la flotación en z = 0. banera = (y inicial, y final, altura del piso)."""
    def sec(i):
        s = i / n; a = max(0, (s - .42) / .58); w = max(.03, B / 2 * (.9 + .1 * min(1, s / .3)) * (1 - a ** 2.4)); return (-L / 2 + L * s, w, borda * (1 + .32 * s * s), -calado * (1 - max(0, (s - .55) / .45) ** 2.2))
    S = [sec(i) for i in range(n + 1)]; v = []; f = []
    for y, w, z, q in S: v += [(x * w, y + (z * .16 * max(0, (y / L)) if k == 0 else 0), a) for k, (x, a) in enumerate(((-1, z), (-.97, z * .45), (-.8, q * .3), (0, q), (.8, q * .3), (.97, z * .45), (1, z)))]
    for i in range(n): f += [(7 * i + k, 7 * i + k + 1, 7 * i + k + 8, 7 * i + k + 7) for k in range(6)]
    p = [orientar(suelta(m, v, f, suaves=range(len(f))), centro=(0, 0, borda))]
    p.append(suelta(m, v[:7], [tuple(range(7))]))
    if p[-1].data.polygons[0].normal.y > 0: p[-1].data.polygons[0].flip()
    y0, y1, piso = banera; cub = []; d = .1
    for i in range(n):
        a, b = S[i], S[i + 1]; dentro = a[0] >= y0 - 1e-6 and b[0] <= y1 + 1e-6
        if dentro:
            for s in (-1, 1):
                cub.append(orientar(suelta("casco", [(s * a[1], a[0], a[2]), (s * (a[1] - d), a[0], a[2] + .02), (s * (b[1] - d), b[0], b[2] + .02), (s * b[1], b[0], b[2])], [(0, 1, 2, 3)]), arriba=True))
                cub.append(orientar(suelta("casco", [(s * (a[1] - d), a[0], a[2] + .02), (s * (a[1] - d * 1.3), a[0], piso), (s * (b[1] - d * 1.3), b[0], piso), (s * (b[1] - d), b[0], b[2] + .02)], [(0, 1, 2, 3)]), False, (0, 0, a[2] * .5)))
            cub.append(orientar(suelta("antideslizante", [(-a[1] + d * 1.3, a[0], piso), (a[1] - d * 1.3, a[0], piso), (b[1] - d * 1.3, b[0], piso), (-b[1] + d * 1.3, b[0], piso)], [(0, 1, 2, 3)]), arriba=True))
        else: cub.append(orientar(suelta("casco", [(-a[1], a[0], a[2]), (0, a[0], a[2] + .05), (a[1], a[0], a[2]), (b[1], b[0], b[2]), (0, b[0], b[2] + .05), (-b[1], b[0], b[2])], [(0, 1, 4, 5), (1, 2, 3, 4)]), arriba=True))
    dentro = [s for s in S if y0 - 1e-6 <= s[0] <= y1 + 1e-6]
    for s, g in ((dentro[0], 1), (dentro[-1], -1)):
        o = suelta("casco", [(-s[1] + d, s[0], piso), (s[1] - d, s[0], piso), (s[1] - d, s[0], s[2] + .04), (-s[1] + d, s[0], s[2] + .04)], [(0, 1, 2, 3)]); cub.append(o)
        if o.data.polygons[0].normal.y * g < 0: o.data.polygons[0].flip()
    return p + cub, S

def barandilla(S, desde, hasta, alto):
    q = [(s, x) for x in (-1, 1) for s in S if desde <= s[0] <= hasta]; r = []
    for x in (-1, 1):
        l = [Vector((x * max(0, s[1] - .06), s[0], s[2])) for s in S if desde <= s[0] <= hasta]
        r += [viga("metal", a + Vector((0, 0, alto)), b + Vector((0, 0, alto)), (.03, .03)) for a, b in zip(l, l[1:])] + [cil("metal", a + Vector((0, 0, alto / 2)), .014, alto, 6) for a in l[::2]]
    return r

def lamina(m, g, grosor=.012):
    """Superficie de rejilla vista por las dos caras."""
    n, k = len(g), len(g[0]); v = [Vector(x) for f in g for x in f]; f = [(i * k + j, i * k + j + 1, (i + 1) * k + j + 1, (i + 1) * k + j) for i in range(n - 1) for j in range(k - 1)]
    a = suelta(m, v, f, suaves=range(len(f))); d = a.data.polygons[len(f) // 2].normal * grosor; return [a, suelta(m, [x - d for x in v], [tuple(reversed(q)) for q in f], suaves=range(len(f)))]

def volante(y, z, inclina=.5, r=.19):
    R = Euler((-inclina, 0, 0)).to_matrix(); c = Vector((0, y, z)); a = [c + R @ Vector((r * math.cos(t * math.pi / 8), 0, r * math.sin(t * math.pi / 8))) for t in range(17)]
    return [viga("goma", a[i], a[i + 1], (.035, .035)) for i in range(16)] + [viga("metal", c, a[i], (.025, .025)) for i in (1, 7, 12)]

def mar():
    limpiar()   # lancha de 6,4 m: puesto de mando central
    p, S = casco(6.4, 2.3, .38, .72, (-2.62, 1.2, .12)); p += barandilla(S, 1.2, 3.1, .3)
    p += [caja("casco", (0, .1, .55), (.8, .5, .9), .05), caja("reja", (0, -.14, .96), (.62, .06, .26), .02, (-.5, 0, 0)), caja("cristal", (0, .36, 1.25), (.86, .02, .5), 0, (.35, 0, 0))] + volante(-.24, .98)
    p += [caja("asiento", (0, -.95, .42), (.9, .5, .16), .05), caja("casco", (0, -.95, .23), (.8, .42, .24)), caja("asiento", (0, -1.22, .74), (.9, .1, .5), .04), caja("asiento", (0, -2.35, .46), (1.7, .45, .14), .05), caja("casco", (0, -2.35, .26), (1.6, .42, .3))]
    p += [caja("goma", (0, -3.42, .75), (.46, .5, .55), .1), caja("reja", (0, -3.42, .2), (.2, .3, .7), .03), caja("reja", (0, -3.42, -.35), (.08, .42, .5), .02), cil("metal", (0, -3.66, -.42), .17, .06, 10, rot=(math.pi / 2, 0, 0))]
    p += [viga("metal", (s * .5, .3, .9), (s * .55, -.35, 2.15), (.045, .045)) for s in (-1, 1)] + [viga("metal", (s * .5, -.75, .12), (s * .55, -.9, 2.15), (.045, .045)) for s in (-1, 1)] + [caja("lona", (0, -.5, 2.18), (1.5, 1.5, .06), .03)]
    unir("Casco", p); exportar("lancha")
    limpiar()   # velero de 9 m
    p, S = casco(9.2, 2.9, .5, .95, (-4.2, -1.1, .3)); p += barandilla(S, -3.6, 4.4, .55)
    p += [caja("casco", (0, .7, 1.25), (1.7, 3.5, .62), .14), caja("madera", (0, -1.02, 1.1), (.7, .05, .75))] + [caja("cristal", (s * .86, .8 + k, 1.32), (.03, .62, .2), .01) for s in (-1, 1) for k in (-1, 0, 1)]
    p += [caja("madera", (s * .95, -2.5, .62), (.5, 2.4, .08), .02) for s in (-1, 1)] + [caja("casco", (0, -3.05, .65), (.3, .25, .8), .05)] + volante(-3.25, 1.2, .2, .42)
    p += [cil("metal", (0, 1.1, 6.4), .075, 10.6, 10, .05), caja("reja", (0, 0, -.95), (.14, 1.6, 1.2), .03), caja("reja", (0, -3.9, -.5), (.06, .4, .9), .02)]
    p += [viga("metal", (0, 1.1, 11.6), q, (.014, .014)) for q in ((0, 4.55, 1.25), (0, -4.5, 1.0), (1.3, .9, 1.05), (-1.3, .9, 1.05))] + [viga("metal", (-.7, 1.1, 7), (.7, 1.1, 7), (.04, .04))]
    c = unir("Casco", p)
    def tela(pun, n=9, hinche=.34):   # triángulo combado: puño de amura, de escota y de driza
        A, E, D = (Vector(x) for x in pun); g = []
        for i in range(n + 1):
            t = i / n; a, e = A.lerp(D, t), E.lerp(D, t * .985); g.append([a.lerp(e, j / 6) + Vector((hinche * math.sin(math.pi * j / 6) * math.sin(math.pi * min(1, t + .12)) ** .7, 0, 0)) for j in range(7)])
        return lamina("vela", g)
    unir("Mayor", tela(((0, .98, 2.5), (0, -3.1, 2.55), (0, 1.0, 11.2))) + [cil("metal", (0, -1, 2.4), .055, 4.3, 8, rot=(math.pi / 2, 0, 0))], (0, 1.1, 2.4), c)
    unir("Foque", tela(((0, 4.35, 1.5), (0, 1.35, 1.9), (0, 1.5, 10.2)), 9, .3), (0, 4.4, 1.4), c); exportar("velero")
    limpiar()   # yate de 17 m
    p, S = casco(17, 4.8, .8, 1.75, (-7.7, -3.9, 1.0), 30); p += barandilla(S, -3.5, 8.3, .8)
    p += [caja("casco", (0, .6, 2.75), (3.7, 8.6, 1.9), .22), caja("cristal", (0, .8, 2.95), (3.76, 7.6, .72), .03), caja("cristal", (0, 4.78, 2.9), (3.1, .5, .8), .05, (.5, 0, 0)), caja("casco", (0, -.4, 3.76), (4.1, 8.6, .14), .05)]
    p += [caja("casco", (0, .9, 4.35), (2.9, 3.6, 1.1), .2), caja("cristal", (0, 1.1, 4.5), (2.96, 3.2, .5), .03), caja("casco", (0, .2, 5.7), (3.3, 4.4, .12), .05)] + [viga("casco", (s * 1.35, -1.6, 3.8), (s * 1.4, -1.9, 5.7), (.12, .3)) for s in (-1, 1)]
    p += [viga("casco", (0, -.8, 5.7), (0, -1.6, 7), (.5, .2)), caja("casco", (0, -1.6, 7), (1.5, .25, .14), .04), cil("casco", (.5, -1.6, 7.15), .22, .2, 14), cil("metal", (-.5, -1.6, 7.8), .02, 1.6, 6)]
    p += [caja("madera", (0, -5.8, 1.02), (3.9, 3.6, .03)), caja("asiento", (0, -7.1, 1.35), (3.2, .7, .5), .08), caja("asiento", (0, -7.42, 1.75), (3.2, .16, .5), .06), caja("cristal", (0, -3.72, 2.5), (2.2, .05, 1.6)), caja("madera", (0, -8.85, .25), (3.8, 1, .1), .02), caja("madera", (0, -5.9, 1.5), (1.2, .8, .06), .02), cil("metal", (0, -5.9, 1.25), .06, .5, 8)]
    p += [caja("piloto", (0, -8.52, 1.3), (1.6, .02, .06)), caja("luz", (0, -3.66, 3.55), (1.6, .04, .05))]
    unir("Casco", p); exportar("yate")
    for n, sem in (("palmera", 3), ("palmera2", 9)):
        limpiar(); random.seed(sem); alto = 6.4 + sem * .12; q = []; x = Vector((0, 0, 0)); lado = random.uniform(.5, 1.1)
        for i in range(14):
            t = i / 14; y = Vector((lado * math.sin(t * 1.5) * .9, .15 * math.sin(t * 3), alto * (i + 1) / 14)); q.append(viga("tronco", x, y, (.3 - .11 * t, .3 - .11 * t))); q.append(cil("tronco", (x + y) / 2, .2 - .07 * t, .12, 9, .17 - .07 * t)); x = y
        for k in range(15):
            a = k * 2.4; sube = .75 - .1 * k; largo = random.uniform(2.5, 3.1); d = Vector((math.cos(a), math.sin(a), 0)); l = Vector((-d.y, d.x, 0)); e = []; v = []; f = []
            for i in range(13): t = i / 12; e.append(x + d * largo * (t - .18 * t * t) + Vector((0, 0, largo * (sube * t - (.62 + .03 * k) * t * t))))
            for i in range(1, 12):
                t = i / 12; w = .62 * math.sin(math.pi * min(1, t * .85 + .12)) + .1; av = (e[i + 1] - e[i]).normalized()
                for s in (-1, 1):
                    b = len(v); v += [e[i] - av * .075, e[i] + av * .075, e[i] + l * s * w + av * .34 - Vector((0, 0, w * .42))]; f += [(b, b + 1, b + 2), (b + 2, b + 1, b)]
            q += [suelta("palma", v, f)] + [viga("palma", e[i], e[i + 1], (.045 - .003 * i, .03)) for i in range(12)]
        q += [bola("tronco", x + Vector((math.cos(t) * .2, math.sin(t) * .2, -.15)), (.12, .12, .14), 1) for t in (0, 2, 4)]; unir(n, q); exportar(n)
    limpiar(); n = 16; p = [cil("casco", (0, 0, 1.15), .025, 2.3, 8)]   # sombrilla
    for k in range(n):
        a, b = 2 * math.pi * k / n, 2 * math.pi * (k + 1) / n; r = [(0, 2.35), (.75, 2.2), (1.35, 1.88), (1.36, 1.74)]; v = [(math.cos(t) * w, math.sin(t) * w, z) for w, z in r for t in (a, b)]
        f = [(0, 2, 3), (2, 4, 5, 3), (4, 6, 7, 5)]; p += [suelta("pintura" if k % 2 else "lona", v, f + [tuple(reversed(x)) for x in f])]
    unir("sombrilla", p); exportar("sombrilla")
    limpiar(); p = [viga("madera", (s * .32, -.95, .3), (s * .32, .45, .3), (.05, .05)) for s in (-1, 1)] + [caja("madera", (s * .32, y, .15), (.05, .05, .3)) for s in (-1, 1) for y in (-.85, .35)]   # tumbona
    p += [caja("pintura", (0, -.3, .37), (.6, 1.35, .07), .03), caja("pintura", (0, .68, .62), (.6, .78, .07), .03, (.72, 0, 0))]; unir("tumbona", p); exportar("tumbona")
    limpiar(); p = [viga("madera", (x * 1.25, y * 1.25, 0), (x, y, 2), (.14, .14)) for x in (-1, 1) for y in (-1, 1)] + [caja("madera", (0, -1.1 + .2 * k, 2.03), (2.5, .18, .06)) for k in range(12)]   # puesto de socorrista
    p += [caja("pintura", (0, -1, 3), (2.3, .06, 2)), caja("pintura", (-1.12, -.2, 2.65), (.06, 1.6, 1.25)), caja("pintura", (1.12, -.2, 2.65), (.06, 1.6, 1.25)), caja("blanco", (0, 0, 4.12), (2.9, 2.8, .09), 0, (.1, 0, 0))] + [caja("madera", (s * 1.12, .95, 3.05), (.08, .08, 2)) for s in (-1, 1)]
    p += [viga("madera", (s * .35, 2.2, 0), (s * .35, 1.05, 2.05), (.08, .08)) for s in (-1, 1)] + [caja("madera", (0, 2.2 - 1.15 * k / 7, .28 * k), (.7, .09, .05)) for k in range(1, 7)]; unir("socorrista", p); exportar("socorrista")
    limpiar(); random.seed(5); p = [caja("madera", (0, -2.9 + .2 * k, -.03 + random.uniform(-.006, .006)), (2.4, .18, .06), 0, (0, 0, random.uniform(-.008, .008))) for k in range(30)] + [caja("tronco", (s * 1.0, 0, -.16), (.14, 6, .2)) for s in (-1, 1)]
    p += [cil("tronco", (s * 1.12, 2.4, -1), .13, 3.6, 10) for s in (-1, 1)]; unir("pantalan", p); exportar("pantalan")

def fuselaje(m, secs, n=20, e=2.2):
    """Cuerpo por secciones a lo largo de Y: (y, z del centro, semiancho, semialto). e > 2 lo hace más cuadrado."""
    v = []
    for y, z, rx, rz in secs:
        for k in range(n):
            a = 2 * math.pi * k / n; c, q = math.cos(a), math.sin(a)
            v.append((rx * math.copysign(abs(c) ** (2 / e), c), y, z + rz * math.copysign(abs(q) ** (2 / e), q)))
    f = [(r * n + k, r * n + (k + 1) % n, (r + 1) * n + (k + 1) % n, (r + 1) * n + k) for r in range(len(secs) - 1) for k in range(n)]
    return malla(m, v, f + [tuple(range(n)), tuple(range((len(secs) - 1) * n, len(secs) * n))], 40)

def parabrisas_rejilla(secs, y0, y1, a0, a1, e, k, holgura):
    r = []
    for u in range(k + 1):
        y = y0 + (y1 - y0) * u / k
        s, t = next((s, t) for s, t in zip(secs, secs[1:]) if t[0] <= y <= s[0]); w = (s[0] - y) / (s[0] - t[0]); z, rx, rz = (s[i] + (t[i] - s[i]) * w for i in (1, 2, 3))
        for v in range(k + 1):
            a = math.radians(a0 + (a1 - a0) * v / k); c, q = math.cos(a), math.sin(a)
            r.append(((rx + holgura) * math.copysign(abs(c) ** (2 / e), c), y, z + (rz + holgura) * math.copysign(abs(q) ** (2 / e), q)))
    return r

def parabrisas(m, secs, y0, y1, a0, a1, panos=1, e=2.0, k=4, holgura=.02):
    """Lunas pegadas a un fuselaje de las mismas secciones: entre y0 e y1 y entre los ángulos a0 y a1 (90 = arriba)."""
    def en(y, a):
        for s, t in zip(secs, secs[1:]):
            if t[0] <= y <= s[0]:
                w = (s[0] - y) / (s[0] - t[0]); z, rx, rz = (s[i] + (t[i] - s[i]) * w for i in (1, 2, 3)); break
        c, q = math.cos(math.radians(a)), math.sin(math.radians(a))
        return ((rx + holgura) * math.copysign(abs(c) ** (2 / e), c), y, z + (rz + holgura) * math.copysign(abs(q) ** (2 / e), q))
    r = []; d = (a1 - a0) / panos
    for i in range(panos):
        b0, b1 = a0 + d * i + d * .03, a0 + d * (i + 1) - d * .03
        r += lamina(m, [[en(y0 + (y1 - y0) * u / k, b0 + (b1 - b0) * v / k) for v in range(k + 1)] for u in range(k + 1)], .01)
    return r

def vaciar(o, *cortes):
    """Quita de una pieza el volumen de otras, que se gastan: cabinas huecas y huecos de ventana."""
    for c in cortes:
        b = o.modifiers.new("b", "BOOLEAN"); b.operation = "DIFFERENCE"; b.object = c; b.solver = "EXACT"
        bpy.context.view_layer.objects.active = o; bpy.ops.object.modifier_apply(modifier="b")
        bpy.data.objects.remove(c)
    return o

PERFIL = [(1, 0), (.8, .36), (.6, .66), (.4, .92), (.25, 1), (.12, .86), (.04, .52), (0, 0), (.04, -.34), (.12, -.5), (.25, -.52), (.5, -.38), (.8, -.14)]
def ala(m, secs, vertical=False):
    """Ala por secciones: (x, y del borde de ataque, z, cuerda, grosor). En vertical, la x es altura."""
    v = []
    for x, y, z, c, g in secs:
        for t, h in PERFIL: v.append((z + h * g / 2, y - t * c, x) if vertical else (x, y - t * c, z + h * g / 2))
    n = len(PERFIL); f = [(r * n + k, r * n + (k + 1) % n, (r + 1) * n + (k + 1) % n, (r + 1) * n + k) for r in range(len(secs) - 1) for k in range(n)]
    return malla(m, v, f + [tuple(range(n)), tuple(range((len(secs) - 1) * n, len(secs) * n))], 45)
def alas(m, secs): return [ala(m, secs), ala(m, [(-x, y, z, c, g) for x, y, z, c, g in secs])]

def rueda_avion(x, y, r, g): return [cil("goma", (x, y, r), r, g, 16, rot=(0, math.pi / 2, 0)), cil("metal", (x, y, r), r * .5, g + .02, 12, rot=(0, math.pi / 2, 0))]

def aire():
    # avioneta de ala alta, 8,3 m de largo y 11 de envergadura
    limpiar()
    p = [fuselaje("casco", [(3.55, 1.28, .2, .2), (3.45, 1.28, .42, .36), (3.1, 1.3, .5, .44), (2.4, 1.34, .55, .5), (1.75, 1.4, .58, .56), (1.0, 1.5, .6, .68), (-.3, 1.5, .6, .68), (-1.1, 1.46, .52, .58), (-2.6, 1.46, .32, .36), (-4.5, 1.5, .1, .17)], 20, 2.8)]
    LUNA = [(1.72, 1.66, .5, .28), (1.05, 1.86, .555, .34), (.2, 1.9, .605, .25), (-.6, 1.88, .59, .24), (-1.25, 1.8, .44, .2)]
    vaciar(p[0], fuselaje("casco", [(1.2, 1.5, .5, .52), (.2, 1.5, .54, .6), (-.6, 1.5, .5, .54), (-1.1, 1.5, .4, .42)], 16, 3.4), fuselaje("casco", [(y, z, rx - .004, rz - .004) for y, z, rx, rz in LUNA], 16, 3.4))
    p += [caja("asiento", (s * .27, -.2 - .1, 1.24), (.44, .46, .12), .03) for s in (-1, 1)] + [caja("asiento", (s * .27, -.56 - .02, 1.56), (.42, .1, .6), .03) for s in (-1, 1)] + [caja("goma", (0, 1.16, 1.5), (.9, .2, .34), .03)]
    p += [fuselaje("pintura", [(3.2, 1.16, .505, .09), (1.5, 1.16, .605, .1), (-.4, 1.2, .612, .1), (-2.0, 1.3, .44, .08), (-4.4, 1.45, .12, .05)], 12, 4)]
    p += [fuselaje("cristal", [(1.72, 1.66, .5, .28), (1.05, 1.86, .555, .34), (.2, 1.9, .605, .25), (-.6, 1.88, .59, .24), (-1.25, 1.8, .44, .2)], 16, 3.4)]
    p += [viga("casco", (s * .57, 1.45, 1.66), (s * .53, .95, 2.2), (.05, .07)) for s in (-1, 1)] + [caja("casco", (s * .6, -.02, 1.9), (.05, .09, .56)) for s in (-1, 1)]
    p += alas("casco", [(0, 1.05, 2.26, 1.62, .2), (2.9, 1.05, 2.3, 1.6, .19), (5.35, .9, 2.38, 1.12, .12), (5.52, .8, 2.39, .8, .05)])
    p += alas("pintura", [(4.5, .99, 2.356, 1.34, .165), (5.3, .93, 2.382, 1.17, .145)])
    p += [viga("casco", (s * .55, .55, 1.0), (s * 2.7, .55, 2.24), (.14, .04)) for s in (-1, 1)]
    p += alas("casco", [(0, -3.5, 1.55, .98, .1), (1.7, -3.68, 1.55, .66, .06)]) + [ala("pintura", [(1.5, -3.1, 0, 1.45, .1), (2.05, -3.45, 0, 1.08, .09), (2.95, -3.85, 0, .7, .06)], True)]
    p += rueda_avion(1.25, .25, .25, .17) + rueda_avion(-1.25, .25, .25, .17) + rueda_avion(0, 2.65, .22, .14)
    p += [viga("metal", (s * .45, .35, .98), (s * 1.2, .25, .28), (.07, .05)) for s in (-1, 1)] + [viga("metal", (0, 2.72, .95), (0, 2.65, .3), (.07, .07))]
    for x, y in ((-1.25, .25), (1.25, .25), (0, 2.65)): p.append(deformar(fuselaje("casco", [(.46, .26, .04, .05), (.2, .34, .13, .16), (-.15, .34, .12, .14), (-.55, .3, .02, .03)], 10), lambda v, x=x, y=y: v + Vector((x, y, 0))))
    p += [bola("piloto", (-5.5, .5, 2.4), (.05, .09, .05), 1), bola("verde", (5.5, .5, 2.4), (.05, .09, .05), 1), caja("luz", (0, 3.5, 1.05), (.2, .05, .1)), cil("metal", (.28, 3.0, .84), .04, .3, 8, rot=(.5, 0, 0))]
    c = unir("Cuerpo", p)
    h = [cil("casco", (0, 3.74, 1.28), .17, .36, 14, .03, rot=(-math.pi / 2, 0, 0))]
    for s in (1, -1): h += [caja("goma", (0, 3.68, 1.28 + s * .5), (.15, .03, .86))]
    unir("Helice", h, (0, 3.68, 1.28), c); exportar("avioneta")
    # helicóptero ligero
    limpiar()
    def HUECOS(H):   # tacos macizos con el contorno de cada luna
        r = []
        for y0, y1, a0, a1, panos in ((2.2, .97, 4, 176, 2), (.8, .04, 6, 50, 1), (.8, .04, 130, 174, 1), (-.12, -.73, 10, 44, 1), (-.12, -.73, 136, 170, 1)):
            d = (a1 - a0) / panos
            for i in range(panos):
                caras = [parabrisas_rejilla(H, y0, y1, a0 + d * i + d * .04, a0 + d * (i + 1) - d * .04, 2.5, 8, h) for h in (.06, -.16)]
                n = 9; v = caras[0] + caras[1]; N = n * n; f = []
                for u in range(n - 1):
                    for w in range(n - 1):
                        k = u * n + w; f += [(k, k + 1, k + n + 1, k + n), (N + k + n, N + k + n + 1, N + k + 1, N + k)]
                    for x, y in ((u, u + 1), ((n - 1) * n + u + 1, (n - 1) * n + u), ((u + 1) * n, u * n), (u * n + n - 1, (u + 1) * n + n - 1)): f.append((y, x, N + x, N + y))
                r.append(malla("casco", v, f))
        return r
    H = [(2.35, 1.1, .12, .12), (2.15, 1.12, .42, .34), (1.6, 1.22, .7, .6), (.9, 1.35, .8, .8), (0, 1.42, .82, .86), (-.8, 1.48, .74, .76), (-1.5, 1.66, .46, .46), (-2.1, 1.78, .24, .26), (-5.6, 1.98, .11, .12)]
    p = [vaciar(fuselaje("pintura", H, 22, 2.5), fuselaje("casco", [(y, z, rx - .05, rz - .05) for y, z, rx, rz in H[1:7]], 22, 2.5), *HUECOS(H))] + parabrisas("cristal", H, 2.24, .95, 2, 178, 2, 2.5, 8) + parabrisas("cristal", H, .82, .02, 4, 52, 1, 2.5) + parabrisas("cristal", H, .82, .02, 128, 176, 1, 2.5) + parabrisas("cristal", H, -.1, -.75, 8, 46, 1, 2.5) + parabrisas("cristal", H, -.1, -.75, 134, 172, 1, 2.5)
    p += [fuselaje("casco", [(.75, 2.3, .2, .1), (.2, 2.36, .42, .24), (-.9, 2.34, .4, .24), (-1.7, 2.1, .2, .12)], 16, 2.6), cil("metal", (.3, -1.35, 2.42), .09, .5, 10, rot=(1.1, 0, .2)), cil("metal", (-.3, -1.35, 2.42), .09, .5, 10, rot=(1.1, 0, -.2))]
    p += [cil("metal", (0, 0, 2.72), .06, .5, 10)] + [ala("casco", [(1.5, -5.1, 0, .75, .07), (2.1, -5.25, 0, .6, .07), (2.95, -5.75, 0, .42, .05)], True), ala("casco", [(1.0, -5.75, 0, .35, .04), (1.9, -5.2, 0, .6, .06)], True)] + alas("casco", [(0, -4.0, 1.9, .5, .05), (.95, -4.05, 1.9, .42, .04)])
    for s in (-1, 1):
        p += [cil("metal", (s * 1.02, .1, .07), .05, 3.5, 10, rot=(math.pi / 2, 0, 0)), viga("metal", (s * 1.02, 1.84, .07), (s * 1.02, 2.15, .3), (.08, .08))] + [viga("metal", (s * 1.02, y, .07), (s * .55, y, .72), (.07, .07)) for y in (1.0, -.8)]
    p += [caja("asiento", (s * .36, .55, .98), (.5, .5, .12), .03) for s in (-1, 1)] + [caja("asiento", (s * .36, .27, 1.36), (.48, .11, .72), .03) for s in (-1, 1)] + [caja("goma", (0, 1.5, 1.0), (1.0, .3, .3), .04)]
    p += [caja("luz", (0, 2.1, .84), (.2, .1, .1)), bola("piloto", (0, -5.75, 2.96), (.05, .05, .05), 1)]
    c = unir("Cuerpo", p)
    unir("Rotor", [caja("goma", (0, s * 2.6, 2.98), (.24, 5.0, .035)) for s in (-1, 1)] + [cil("metal", (0, 0, 2.96), .16, .14, 12), caja("metal", (0, 0, 2.98), (.1, .9, .07))], (0, 0, 2.98), c)
    unir("RotorCola", [caja("goma", (.16, -5.55, 1.98), (.02, .13, 1.5)), cil("metal", (.12, -5.55, 1.98), .05, .14, 8, rot=(0, math.pi / 2, 0))], (.16, -5.55, 1.98), c); exportar("helicoptero")
    # avión de pasajeros, 37 m
    limpiar()
    S = [(18.5, 3.0, .15, .15), (18.1, 3.05, .7, .62), (17.2, 3.2, 1.25, 1.2), (15.8, 3.4, 1.72, 1.72), (14, 3.5, 1.95, 1.98), (-8, 3.5, 1.95, 1.98), (-12, 3.75, 1.6, 1.68), (-15.5, 4.2, .9, 1.05), (-18.6, 4.7, .22, .32)]
    p = [fuselaje("casco", S, 28, 2), *parabrisas("cristal", S, 17.1, 16.2, 28, 152, 6)]
    p += [caja("cristal", (s * 1.925, 12.6 - k * .78, 3.95), (.05, .28, .42)) for s in (-1, 1) for k in range(29)]
    p += [caja("marco", (s * 1.93, y, 3.45), (.04, .05, 1.9)) for s in (-1, 1) for y in (14.5, 13.55, -9.3, -10.1)]
    p += alas("casco", [(0, 5.2, 2.5, 7.6, .9), (2.0, 4.5, 2.5, 6.6, .8), (6.5, 1.9, 2.85, 4.0, .45), (16.2, -3.6, 3.65, 1.6, .18), (17.0, -4.3, 4.9, .8, .08)]) + [fuselaje("casco", [(6.2, 2.1, 1.2, .5), (3, 1.95, 1.85, .75), (-2, 1.95, 1.85, .75), (-5, 2.2, 1.1, .45)], 18, 2.6)]
    p += alas("casco", [(0, -13.3, 4.7, 3.6, .3), (6.2, -16.6, 5.1, 1.4, .1)]) + [ala("pintura", [(4.6, -10.3, 0, 7, .4), (6.0, -12.4, 0, 5.0, .38), (11.6, -16.6, 0, 2.2, .16)], True)]
    for s in (-1, 1):
        p += [fuselaje("pintura", [(5.5, 1.5, 1.02, 1.02), (5.2, 1.5, 1.14, 1.14), (3.2, 1.5, 1.12, 1.12), (1.9, 1.55, .78, .78)], 22, 2), cil("goma", (0, 5.52, 1.5), .9, .06, 22, rot=(math.pi / 2, 0, 0)), cil("metal", (0, 5.58, 1.5), .26, .3, 14, .04, rot=(-math.pi / 2, 0, 0)), cil("metal", (0, 1.6, 1.55), .5, .9, 16, .3, rot=(math.pi / 2, 0, 0)), viga("casco", (0, 3.2, 2.5), (0, 1.0, 2.75), (.2, .9))]
        for o in p[-5:]: deformar(o, lambda v, s=s: v + Vector((s * 5.7, 0, 0)))
        p += rueda_avion(s * 3.6, -1.2, .55, .42) + rueda_avion(s * 4.15, -1.2, .55, .42) + [cil("metal", (s * 3.88, -1.2, 1.4), .13, 1.7, 10)]
    p += rueda_avion(-.22, 13.2, .38, .24) + rueda_avion(.22, 13.2, .38, .24) + [cil("metal", (0, 13.2, 1.0), .09, 1.3, 10)]
    p += [bola("piloto", (-17, -4.7, 4.9), (.1, .25, .1), 1), bola("verde", (17, -4.7, 4.9), (.1, .25, .1), 1)] + [caja("luz", (s * 2.1, 5.0, 2.55), (.5, .1, .16)) for s in (-1, 1)]
    c = unir("Cuerpo", p); exportar("avion")
    # torre de control
    limpiar(); p = [cil("hormigon", (0, 0, 11), 2.3, 22, 20, 1.9), cil("casco", (0, 0, 22.4), 2.2, 1.6, 24, 4.2), cil("cristal", (0, 0, 24.8), 4.0, 3.2, 12, 4.7, suave=False), cil("casco", (0, 0, 26.65), 5.1, .5, 24), cil("casco", (0, 0, 27.2), 2.2, .7, 16), cil("metal", (0, 0, 30), .07, 5, 8), cil("metal", (1.2, .6, 28.7), .04, 2.6, 6), bola("rojo", (0, 0, 32.6), (.2, .2, .2), 1)]
    p += [viga("casco", (4.0 * math.cos(a), 4.0 * math.sin(a), 23.2), (4.7 * math.cos(a), 4.7 * math.sin(a), 26.4), (.14, .14)) for a in (2 * math.pi * k / 12 for k in range(12))] + [caja("cristal", (0, 2.08 - .004 * z, z), (.9, .5, 1.2)) for z in range(4, 21, 4)]
    p += [caja("hormigon", (0, 0, 1.7), (9, 7, 3.4), .1), caja("cristal", (0, 3.5, 1.9), (6, .08, 1.5)), caja("puerta", (3.7, 3.5, 1.1), (1, .08, 2.2))]; unir("torre_control", p); exportar("torre_control")
    # terminal de 84 m: vidrio, costillas y cubierta en ala. El frente (+Y) da a la pista
    limpiar(); W = 42; p = [caja("hormigon", (0, 0, .15), (2 * W + 4, 17, .3)), caja("cristal", (0, 0, 4.65), (2 * W - 1, 13, 8.7)), caja("casco", (0, 0, 4.2), (2 * W - .6, 13.3, .5)), caja("luz", (0, 6.53, 8.2), (2 * W - 4, .06, .12)), caja("luz", (0, -6.53, 8.2), (2 * W - 4, .06, .12)), caja("casco", (-W, 0, 4.55), (1.2, 13.6, 9.1)), caja("casco", (W, 0, 4.55), (1.2, 13.6, 9.1))]
    cub = lambda y: 8.4 + 1.5 * math.cos(y / 10.5 * 1.35) + .05 * y
    ys = [-10.5 + 21 * k / 14 for k in range(15)]; v = [(x, y, cub(y) + d) for d in (0, .35) for y in ys for x in (-W - 2, W + 2)]; n = 30
    p += [malla("casco", v, [(2 * k, 2 * k + 1, 2 * k + 3, 2 * k + 2) for k in range(14)] + [(n + 2 * k, n + 2 * k + 2, n + 2 * k + 3, n + 2 * k + 1) for k in range(14)] + [(0, n, n + 1, 1), (28, 29, n + 29, n + 28)] + [(2 * k, 2 * k + 2, n + 2 * k + 2, n + 2 * k) for k in range(14)] + [(2 * k + 1, n + 2 * k + 1, n + 2 * k + 3, 2 * k + 3) for k in range(14)], 50)]
    for k in range(15):
        x = -W + 6 * k; p += [caja("casco", (x, s * 6.6, 4.6), (.28, .5, 9)) for s in (-1, 1)] + [viga("casco", (x, s * 6.6, 7.2), (x, s * 9.8, cub(s * 9.8)), (.2, .2)) for s in (-1, 1)]
    p += [caja("marco", (x, -6.62, 1.45), (4.2, .25, 2.5)) for x in (-24, 0, 24)] + [caja("luz", (x, -7.2, 3.05), (4.6, 1.2, .1)) for x in (-24, 0, 24)] + [caja("casco", (x, -7.6, 3.2), (5.4, 2.6, .18)) for x in (-24, 0, 24)]
    unir("terminal", p); exportar("terminal")
    # pasarela de embarque
    limpiar(); p = [caja("casco", (0, 6, 4.6), (2.9, 15, 2.8), .1), caja("cristal", (0, 6, 4.9), (2.96, 13.6, 1.1)), caja("casco", (0, 14.2, 4.6), (3.9, 3.6, 3.2), .15), caja("marco", (0, 16.0, 4.5), (3.3, .5, 2.9), .1), cil("metal", (0, 12.2, 1.7), .35, 3.2, 12), caja("aparato", (0, 12.2, .5), (3, 1.2, .7), .1)] + rueda_avion(-1.2, 12.2, .45, .35) + rueda_avion(1.2, 12.2, .45, .35)
    unir("pasarela", p); exportar("pasarela")
    # hangar abierto por delante
    limpiar(); n = 14; A = [(11.5 * math.cos(math.pi * k / n), 3.2 + 6.0 * math.sin(math.pi * k / n)) for k in range(n + 1)]; A = [(11.5, 0)] + A + [(-11.5, 0)]; q = len(A); v = [(x * e, y, z * e2) for e, e2 in ((1, 1), (.975, .97)) for y in (9, -9) for x, z in A]
    f = [(k, k + 1, q + k + 1, q + k) for k in range(q - 1)] + [(2 * q + k, 3 * q + k, 3 * q + k + 1, 2 * q + k + 1) for k in range(q - 1)] + [(k, 2 * q + k, 2 * q + k + 1, k + 1) for k in range(q - 1)]
    p = [malla("aparato", v, f, 40), malla("aparato", [(x, -8.9, z) for x, z in A] + [(x, -8.7, z) for x, z in A], [tuple(range(q)), tuple(reversed(range(q, 2 * q)))])]
    p += [viga("metal", (A[k][0] * .96, y, A[k][1] * .95), (A[k + 1][0] * .96, y, A[k + 1][1] * .95), (.18, .25)) for y in (-6, -2, 2, 6) for k in range(q - 1)] + [caja("pintura", (0, 9.06, 8.35), (9, .1, 1.1))] + [caja("luz", (x, y, 8.0), (2.2, .2, .08)) for x in (-4, 4) for y in (-4, 3)]
    p += [caja("aparato", (-10, -7.6, 1), (1.8, .8, 2), .03), caja("rojo", (9.4, -7.6, .5), (1.2, .6, 1), .03), cil("metal", (8, -7.8, .45), .3, .9, 12)]; unir("hangar", p); exportar("hangar")
    # manga de viento
    limpiar(); p = [cil("metal", (0, 0, 3), .06, 6, 8)]; x = .0
    for k in range(5): p.append(cil("pintura" if k % 2 == 0 else "blanco", (.3 + .6 * k, 0, 5.8 - .05 * k * k), .32 - .035 * k, .6, 14, .285 - .035 * k, rot=(0, math.pi / 2 + .05 * k, 0)))
    unir("manga", p); exportar("manga")

os.makedirs(SALIDA, exist_ok=True)
random.seed(8)
def utiles():
    limpiar()   # cuchillo de cocina: mango en el origen, hoja hacia arriba
    hoja = suelta("metal", [(-.0012, -.014, .045), (.0012, -.014, .045), (0, .022, .045), (-.0012, -.014, .15), (.0012, -.014, .15), (0, .020, .15), (0, -.004, .215)],
                  [(0, 2, 5, 3), (1, 4, 5, 2), (0, 3, 4, 1), (0, 1, 2), (3, 5, 6), (4, 6, 5), (3, 6, 4)])
    unir("cuchillo", [hoja, caja("madera", (0, .002, -.005), (.017, .027, .1), .005), caja("metal", (0, .002, .043), (.016, .026, .008), .002)])
    exportar("cuchillo")


def carcel():
    """Mobiliario de la prisión."""
    limpiar()   # litera de tubo: 0,95 x 2,05 x 1,85; la cabecera hacia +Y
    p = [cil("esmalte", (x, y, .92), .028, 1.84, 10) for x in (-.44, .44) for y in (-.99, .99)] + [bola("esmalte", (x, y, 1.84), (.03, .03, .02), 1) for x in (-.44, .44) for y in (-.99, .99)]
    for z in (.36, 1.32):
        p += [viga("esmalte", (x, -.99, z), (x, .99, z), (.03, .06)) for x in (-.44, .44)] + [viga("esmalte", (-.44, y, z), (.44, y, z), (.03, .06)) for y in (-.99, .99)]
        p += [caja("esmalte", (0, -.85 + .17 * t, z), (.86, .035, .012)) for t in range(11)]
        p += [caja("colchon", (0, 0, z + .075), (.82, 1.9, .11), .035), caja("almohada", (.02, .74, z + .165), (.56, .32, .09), .04, (.06, 0, .05))]
        p += [caja("manta", (0, -.32, z + .1), (.87, 1.24, .1), .03), caja("almohada", (0, .29, z + .125), (.868, .13, .058), .02)]
        p += [cil("esmalte", (0, y, z + h), .016, .88, 8, rot=(0, math.pi / 2, 0)) for y in (-.99, .99) for h in (.2, .38)]
    p += [viga("esmalte", (.47, -.62, .1), (.47, -.62, 1.62), (.03, .03)), viga("esmalte", (.47, -.28, .1), (.47, -.28, 1.62), (.03, .03))] + [cil("esmalte", (.47, -.45, .32 + .27 * t), .013, .34, 8, rot=(math.pi / 2, 0, 0)) for t in range(5)]
    p += [cil("esmalte", (-.44, y, 1.56), .014, .7, 8, rot=(math.pi / 2, 0, 0)) for y in (.3,)]
    unir("litera", p); exportar("litera")
    limpiar()   # lavabo e inodoro de acero en una pieza; la pared queda en -Y
    p = [caja("acero", (0, -.06, .55), (.5, .34, 1.1), .02), cil("acero", (0, .26, .2), .17, .4, 20, .2), cil("acero", (0, .28, .41), .215, .03, 24), cil("goma", (0, .28, .427), .15, .006, 24), cil("acero", (0, .02, 1.1), .17, .05, 24), cil("goma", (0, .02, 1.127), .13, .004, 24), cil("acero", (0, -.13, 1.17), .016, .14, 8), cil("acero", (0, -.08, 1.235), .014, .11, 8, rot=(math.pi / 2, 0, 0)), caja("acero", (0, -.215, 1.75), (.42, .02, .55), .008), caja("cristal", (0, -.2, 1.75), (.36, .012, .49))]
    unir("sanitario", p); exportar("sanitario")
    limpiar()   # cuatro taquillas: 1,6 x 0,5 x 1,85
    p = [caja("taquilla", (0, 0, .96), (1.6, .5, 1.78), .01), caja("goma", (0, 0, .04), (1.5, .42, .08))]
    for t in range(4):
        x = -.6 + .4 * t; p += [caja("taquilla", (x, .255, .97), (.375, .02, 1.7), .006), caja("metal", (x + .14, .272, 1.0), (.02, .02, .12), .004)] + [caja("goma", (x, .2665, 1.55 + .05 * r), (.2, .004, .014)) for r in range(4)] + [caja("blanco", (x, .2665, 1.4), (.09, .003, .045))]
    unir("taquillas", p); exportar("taquillas")
    limpiar()   # dos metros de alambre de espino en espiral
    v, f = [], []; N, L = 78, 3; R = .36
    for i in range(N + 1):
        a = i * 2 * math.pi / 13; y = -1 + 2 * i / N; c = Vector((R * math.cos(a), y, R + R * math.sin(a)))
        for l in range(L): b = 2 * math.pi * l / L; v.append(c + Vector((math.cos(a) * math.cos(b), 0, math.sin(a) * math.cos(b))) * .007 + Vector((0, math.sin(b) * .007, 0)))
    for i in range(N): f += [(i * L + l, i * L + (l + 1) % L, (i + 1) * L + (l + 1) % L, (i + 1) * L + l) for l in range(L)]
    p = [malla("acero", v, f, 60)] + [caja("acero", (R * math.cos(a), -1 + 2 * i / N, R + R * math.sin(a)), (.05, .006, .012), 0, (0, -a, .4)) for i in range(0, N, 3) for a in (i * 2 * math.pi / 13,)]
    unir("concertina", p); exportar("concertina")
    limpiar()   # canasta
    p = [cil("reja", (0, -1.1, 1.75), .07, 3.5, 12), viga("reja", (0, -1.1, 3.3), (0, -.05, 3.3), (.09, .09)), caja("blanco", (0, 0, 3.4), (1.5, .04, 1.0), .005)] + [caja("rojo", (x, .022, 3.3), (.03, .004, .4)) for x in (-.3, .3)] + [caja("rojo", (0, .022, z), (.63, .004, .03)) for z in (3.1, 3.5)]
    p += [viga("rojo", (.23 * math.cos(a), .27 + .23 * math.sin(a), 3.05), (.23 * math.cos(b), .27 + .23 * math.sin(b), 3.05), (.02, .02)) for a, b in ((2 * math.pi * t / 14, 2 * math.pi * (t + 1) / 14) for t in range(14))]
    unir("canasta", p); exportar("canasta")
    limpiar()   # tubo fluorescente con rejilla, colgado de y = 0
    p = [caja("esmalte", (0, 0, -.06), (.3, 1.5, .08), .01), cil("reja", (0, -.5, .2), .01, .5, 6), cil("reja", (0, .5, .2), .01, .5, 6)] + [cil("luz", (x, 0, -.115), .022, 1.4, 10, rot=(math.pi / 2, 0, 0)) for x in (-.07, .07)] + [caja("reja", (0, -.65 + .26 * t, -.15), (.28, .012, .012)) for t in range(6)] + [caja("reja", (x, 0, -.15), (.012, 1.42, .012)) for x in (-.13, .13)]
    unir("fluorescente", p); exportar("fluorescente")


QUE = dict(carcel=carcel, utiles=utiles, edificios=edificios, objetos=objetos, calle=calle, mar=mar, aire=aire)
for k in ([x for x in sys.argv[1:-1] if x in QUE] or QUE): QUE[k]()
