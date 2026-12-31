# SPDX-License-Identifier: AGPL-3.0-or-later
"""Genera todos los modelos del juego con Blender 5.3 (modulo bpy) y los exporta a GLB.
Uso: python herramientas/crear_modelos.py juego/modelos
Convenio: el frente de cada modelo mira a +Y en Blender (-Z en Godot)."""
import bpy, math, random, sys, os
from mathutils import Vector, Matrix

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
    "tierra": (.2, .11, .06), "piedra": (.5, .47, .42), "reja": (.03, .035, .04), "luz": (1, .8, .5), "labio": (.5, .24, .2), "ambar": (1, .45, .05), "verde": (.05, .8, .25), "neon": (.2, .8, 1),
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

def caja(m, c, t, bisel=0.0, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=c, rotation=rot)
    o = bpy.context.object; o.scale = t
    if m == "ventana":   # un valor por ventana: el shader decide con el si esta encendida
        u = random.randrange(400) + .5
        for d in o.data.uv_layers.active.data: d.uv = (u, .5)
    return acabar(o, m, bisel)

def vidrio(c, n, w, h, tienda=False):
    """Ventana de dos triangulos orientada hacia n (cuatro lados)."""
    ux, uy = -n[1], n[0]
    me = bpy.data.meshes.new("v"); a = w / 2; b = h / 2
    me.from_pydata([(c[0] + s * ux * a, c[1] + s * uy * a, c[2] + z * b) for s, z in ((-1, -1), (1, -1), (1, 1), (-1, 1))], [], [(0, 1, 2, 3)])
    uv = me.uv_layers.new(name="UVMap"); u = random.randrange(400) + (1000 if tienda else 0)
    for l, q in enumerate(((.001, 0), (.999, 0), (.999, 1), (.001, 1))): uv.data[l].uv = (u + q[0], q[1])
    me.materials.append(mat("ventana"))
    o = bpy.data.objects.new("v", me); bpy.context.collection.objects.link(o)
    return o

def cil(m, c, r, h, v=12, r2=None, rot=(0, 0, 0), suave=True):
    bpy.ops.mesh.primitive_cone_add(vertices=v, radius1=r, radius2=r if r2 is None else r2, depth=h, location=c, rotation=rot)
    o = acabar(bpy.context.object, m)
    if suave: bpy.ops.object.shade_smooth_by_angle(angle=math.radians(40))
    return o

def bola(m, c, t, sub=2):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=sub, radius=1, location=c)
    o = bpy.context.object; o.scale = t; acabar(o, m)
    for p in o.data.polygons: p.use_smooth = True
    return o

def uv_metros(o):
    """Proyeccion de caja en metros: la escala de cada textura la decide el motor. Los vidrios conservan la suya."""
    me = o.data; uv = me.uv_layers.active or me.uv_layers.new(name="UVMap"); mw = o.matrix_world
    for p in me.polygons:
        if me.materials[p.material_index].name == "ventana": continue
        n = p.normal; e = max(range(3), key=lambda k: abs(n[k])); a, b = ((1, 2), (0, 2), (0, 1))[e]
        for l in p.loop_indices:
            c = mw @ me.vertices[me.loops[l].vertex_index].co; uv.data[l].uv = (c[a], c[b])

def unir(nombre, piezas, pivote=(0, 0, 0), padre=None):
    bpy.ops.object.select_all(action="DESELECT")
    for p in piezas: p.select_set(True)
    bpy.context.view_layer.objects.active = piezas[0]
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
    bpy.ops.mesh.primitive_cube_add(size=1, location=(a + b) / 2)
    o = bpy.context.object; o.scale = (g[0], g[1], d.length); o.rotation_mode = "QUATERNION"; o.rotation_quaternion = d.to_track_quat("Z", "Y")
    return acabar(o, m)

def deformar(o, fn):
    for v in o.data.vertices: v.co = fn(v.co.copy())
    o.data.update(); return o

def persona():
    limpiar()
    torso = unir("Torso", [
        tubo("camisa", [(0, 0, .9, .172, .118), (0, 0, .98, .168, .116), (0, .003, 1.1, .165, .113), (0, .008, 1.24, .19, .126), (0, .004, 1.35, .207, .122), (0, -.005, 1.43, .185, .102), (0, -.01, 1.485, .105, .078), (0, -.012, 1.515, .068, .066)], 18),
        tubo("pantalon", [(0, 0, .8, .12, .1), (0, 0, .85, .168, .116), (0, 0, .92, .174, .12)], 18),
        tubo("zapato", [(0, 0, .97, .176, .124), (0, 0, 1.012, .175, .123)], 18),
        caja("metal", (0, .125, .991), (.055, .014, .04), .004),
        tubo("piel", [(0, -.008, 1.46, .056, .058), (0, 0, 1.6, .052, .056)], 12),
        tubo("camisa", [(0, -.012, 1.49, .08, .078), (0, -.006, 1.545, .066, .068)], 14),
        caja("zapato", (0, .131, 1.2), (.006, .012, .36))], (0, 0, .92))
    # equipo de policia: cinturon, funda, radio y placa
    unir("Equipo", [caja("zapato", (.19, .02, .93), (.05, .08, .17), .012), caja("goma", (.2, .02, 1.02), (.035, .06, .06), .008), caja("zapato", (-.185, .03, .96), (.045, .07, .09), .01),
                    caja("goma", (-.1, .112, 1.36), (.045, .03, .08), .008), caja("metal", (.09, .124, 1.33), (.045, .014, .055), .006), caja("azul", (0, .134, 1.14), (.03, .008, .06))], (0, 0, .92), torso)
    def craneo(c):
        t = max(0, min(1, (1.70 - c.z) / .14)); c.x *= 1 - .34 * t; c.y = c.y * (1 - .1 * t) + .018 * t; return c
    cara = deformar(bola("piel", (0, 0, 0), (1, 1, 1), 3), lambda v: craneo(Vector((v.x * .1, v.y * .122, 1.685 + v.z * .145))))
    # la melena se corta por la cara y se cierra con grosor
    def casco(m, sx, sy, sz, cy, cz, fuera, grosor):
        o = deformar(bola(m, (0, 0, 0), (1, 1, 1), 3), lambda v: Vector((v.x * sx, v.y * sy + cy, v.z * sz + cz)))
        import bmesh
        b = bmesh.new(); b.from_mesh(o.data); bmesh.ops.delete(b, geom=[f for f in b.faces if fuera(f.calc_center_median())], context="FACES"); b.to_mesh(o.data); b.free()
        bpy.context.view_layer.objects.active = o; q = o.modifiers.new("s", "SOLIDIFY"); q.thickness = grosor; q.offset = -1; bpy.ops.object.modifier_apply(modifier="s"); return o
    unir("Cabeza", [cara, casco("pelo", .109, .131, .145, -.008, 1.7, lambda c: (c.y > .035 and c.z < 1.765) or c.z < 1.63 or (c.y > -.02 and c.z < 1.7), .012),
        tubo("piel", [(0, .118, 1.655, .018, .018), (0, .124, 1.67, .014, .02), (0, .112, 1.715, .008, .012)], 8),
        caja("labio", (0, .118, 1.618), (.044, .012, .009), .003)] +
        [bola("piel", (s * .1, -.002, 1.68), (.012, .022, .032), 1) for s in (-1, 1)] +
        [bola("blanco", (s * .037, .101, 1.7), (.016, .012, .01), 2) for s in (-1, 1)] + [bola("zapato", (s * .037, .111, 1.7), (.0075, .005, .0085), 1) for s in (-1, 1)] +
        [caja("pelo", (s * .038, .115, 1.727), (.038, .01, .008), .002, (0, s * .12, 0)) for s in (-1, 1)], (0, 0, 1.54), torso)
    cab = bpy.data.objects["Cabeza"]
    unir("Melena", [tubo("pelo", [(0, -.075, 1.44, .07, .03), (0, -.08, 1.55, .1, .042), (0, -.06, 1.7, .106, .06), (0, -.03, 1.78, .09, .06)], 12)], (0, 0, 1.54), cab)
    unir("Gorra", [tubo("gorra", [(0, 0, 1.755, .116, .137), (0, 0, 1.795, .118, .139)], 20), tubo("gorra", [(0, 0, 1.79, .118, .139), (0, -.005, 1.835, .155, .172), (0, -.01, 1.855, .14, .155), (0, -.01, 1.862, .05, .05)], 20),
                   deformar(tubo("goma", [(0, .1, 1.752, .105, .1), (0, .1, 1.762, .105, .1)], 20), lambda c: Vector((c.x, max(c.y, .06), c.z - max(0, c.y - .1) * .25))), caja("metal", (0, .158, 1.812), (.04, .012, .04), .008)], (0, 0, 1.54), cab)
    unir("Capucha", [casco("capucha", .138, .158, .185, -.02, 1.69, lambda c: c.y > .05 and 1.56 < c.z < 1.815, .014), tubo("capucha", [(0, -.012, 1.47, .15, .118), (0, -.02, 1.53, .125, .12), (0, -.03, 1.58, .1, .1)], 16)], (0, 0, 1.54), cab)
    for s, l in ((-1, "I"), (1, "D")):
        x = .222 * s
        b = unir("Brazo" + l, [bola("camisa", (x * .97, -.003, 1.395), (.068, .068, .062), 2), tubo("camisa", [(x + .012 * s, 0, 1.12, .05, .053), (x + .01 * s, 0, 1.2, .055, .058), (x, 0, 1.31, .062, .064), (x * .98, 0, 1.4, .058, .06)], 12)], (x, 0, 1.4), torso)
        xa = x + .014 * s
        unir("Antebrazo" + l, [bola("camisa", (x + .012 * s, 0, 1.13), (.051, .053, .05), 2), tubo("camisa", [(xa, .004, .915, .038, .041), (xa, .002, 1.0, .045, .048), (xa, 0, 1.12, .05, .052)], 12),
             tubo("piel", [(xa, .004, .88, .026, .032), (xa, .004, .925, .026, .03)], 10), caja("piel", (xa, .008, .845), (.034, .075, .08), .014), caja("piel", (xa - .004 * s, .012, .79), (.028, .064, .06), .012), caja("piel", (xa - .012 * s, .05, .845), (.024, .028, .06), .01)], (x, 0, 1.13), b)
        x = .092 * s
        p = unir("Pierna" + l, [tubo("pantalon", [(x, 0, .47, .062, .066), (x, .002, .6, .073, .08), (x, 0, .78, .088, .1), (x * .95, 0, .9, .085, .1)], 14)], (x, 0, .9), torso)
        unir("Pantorrilla" + l, [bola("pantalon", (x, .002, .485), (.063, .067, .06), 2), tubo("pantalon", [(x, -.004, .075, .058, .066), (x, -.008, .16, .052, .058), (x, -.012, .32, .06, .069), (x, 0, .48, .062, .066)], 14),
             deformar(caja("zapato", (x, .045, .058), (.1, .27, .1), .032, (0, 0, 0)), lambda c: Vector((c.x, c.y, c.z * (1 - .35 * max(0, c.y / .135))))), caja("goma", (x, .045, .012), (.104, .276, .024), .006)], (x, 0, .49), p)
    exportar("persona")

def coche():
    limpiar()
    # carroceria por secciones a lo largo del eje Y: (y, semiancho, altura de cintura)
    sec = [(-2.26, .74, .72), (-2.2, .84, .86), (-1.95, .9, .94), (-1.2, .925, .95), (.3, .93, .93), (1.0, .925, .91), (1.75, .89, .82), (2.1, .84, .73), (2.24, .74, .62)]
    v = []
    for y, w, z in sec:
        d = [(w * .9, .26), (w * .985, .38), (w, .56), (w * .975, z - .12), (w * .9, z - .02), (w * .6, z + .015), (0, z + .025)]
        v += [(x, y, h) for x, h in d] + [(-x, y, h) for x, h in reversed(d[:-1])]
    n = 13; f = [(r * n + k, r * n + (k + 1) % n, (r + 1) * n + (k + 1) % n, (r + 1) * n + k) for r in range(len(sec) - 1) for k in range(n)] + [tuple(range(n)), tuple(range((len(sec) - 1) * n, len(sec) * n))]
    p = [malla("pintura", v, f, 38)]
    ab = [(.79, 1.02), (.79, -1.62)]; ar = [(.63, .28), (.61, -1.08)]   # esquinas de la cabina, abajo y arriba
    cab = [(x * s, y, .92) for x, y in ab for s in (1, -1)] + [(x * s, y, 1.41) for x, y in ar for s in (1, -1)]
    p.append(malla("cristal", cab, [(0, 1, 3, 2), (4, 5, 7, 6), (0, 1, 5, 4), (2, 3, 7, 6), (0, 2, 6, 4), (1, 3, 7, 5)]))
    p.append(malla("pintura", [(x * s * k, y * (1 if y < 0 else 1) + dy, z) for x, y, k, dy, z in ((.655, .31, 1, 0, 1.4), (.635, -1.12, 1, 0, 1.4), (.63, .27, .93, -.03, 1.47), (.61, -1.07, .93, .03, 1.47)) for s in (1, -1)],
                   [(0, 1, 3, 2), (4, 5, 7, 6), (0, 1, 5, 4), (2, 3, 7, 6), (0, 2, 6, 4), (1, 3, 7, 5)], 60))
    for s in (-1, 1):
        p += [viga("pintura", (s * .795, 1.03, .92), (s * .64, .29, 1.42), (.05, .07)), viga("pintura", (s * .8, -.42, .92), (s * .64, -.4, 1.42), (.035, .09)), viga("pintura", (s * .795, -1.6, .92), (s * .625, -1.06, 1.42), (.06, .17)),
              caja("faro", (.6 * s, 2.165, .62), (.34, .1, .12), .03), caja("piloto", (.62 * s, -2.2, .74), (.34, .08, .12), .02), caja("ambar", (.83 * s, 2.06, .6), (.08, .16, .08), .02),
              caja("pintura", (.98 * s, .78, 1.0), (.16, .1, .12), .03), caja("goma", (.915 * s, 0, .3), (.06, 2.1, .09), .02), caja("metal", (.935 * s, .02, .8), (.02, .16, .03), .008), caja("metal", (.935 * s, -.95, .8), (.02, .16, .03), .008)]
        p += [caja("goma", (.928 * s, y, .66), (.012, .012, .5)) for y in (.85, -.36, -1.32)]
        p += [cil("goma", (.885 * s, y, .37), .415, .1, 20, rot=(0, math.pi / 2, 0)) for y in (1.4, -1.38)]
    p += [caja("goma", (0, 2.2, .44), (1.5, .12, .2), .04), caja("goma", (0, 2.19, .63), (.8, .08, .11), .015), caja("goma", (0, -2.24, .42), (1.55, .12, .2), .04),
          caja("blanco", (0, 2.268, .46), (.44, .012, .1)), caja("blanco", (0, -2.306, .5), (.44, .012, .1)), cil("metal", (-.55, -2.28, .31), .035, .14, 10, rot=(math.pi / 2, 0, 0)),
          caja("zapato", (.36, -.1, .98), (.42, .5, .5), .06), caja("zapato", (-.36, -.1, .98), (.42, .5, .5), .06)]
    c = unir("Carroceria", p)
    unir("Sirena", [caja("goma", (0, -.4, 1.49), (1.14, .3, .05), .01), caja("azul", (-.3, -.4, 1.56), (.5, .24, .11), .03), caja("rojo", (.3, -.4, 1.56), (.5, .24, .11), .03),
                    caja("azul", (0, -.3, .7), (1.885, 2.3, .1))], (0, -.4, 1.5), c)
    unir("Taxi", [caja("goma", (0, -.4, 1.49), (.5, .16, .04)), caja("luz", (0, -.4, 1.56), (.44, .12, .13), .03)], (0, -.4, 1.5), c)
    for n, x, y in (("RuedaDI", -.79, 1.4), ("RuedaDD", .79, 1.4), ("RuedaTI", -.79, -1.38), ("RuedaTD", .79, -1.38)):
        s = 1 if x > 0 else -1
        unir(n, [cil("goma", (x, y, .34), .34, .23, 22, rot=(0, math.pi / 2, 0)), cil("goma", (x + .02 * s, y, .34), .3, .23, 22, rot=(0, math.pi / 2, 0)), cil("metal", (x + .035 * s, y, .34), .075, .22, 12, rot=(0, math.pi / 2, 0)), cil("zapato", (x + .03 * s, y, .34), .22, .212, 20, rot=(0, math.pi / 2, 0))] +
             [caja("metal", (x + .135 * s, y + math.sin(a) * .13, .34 + math.cos(a) * .13), (.025, .055, .2), 0, (-a, 0, 0)) for a in [k * math.pi * .4 for k in range(5)]], (x, y, .34), c)
    exportar("coche")

def ventanas(w, d, h0, plantas, alto, nx, ny, vw=1.5, vh=1.6, marco="hormigon"):
    r = []
    for k in range(plantas):
        z = h0 + alto * (k + .5)
        for i in range(nx):
            x = -w / 2 + w * (i + .5) / nx
            for s in (-1, 1): r.append(vidrio((x, s * (d / 2 + .04), z), (0, s), vw, vh))
        for i in range(ny):
            y = -d / 2 + d * (i + .5) / ny
            for s in (-1, 1): r.append(vidrio((s * (w / 2 + .04), y, z), (s, 0), vw, vh))
        for s in (-1, 1):
            r.append(caja(marco, (0, s * (d / 2 + .04), z - vh / 2 - .1), (w, .22, .12)))
            r.append(caja(marco, (s * (w / 2 + .04), 0, z - vh / 2 - .1), (.22, d, .12)))
    return r

def edificios():
    # todos con planta de 15 x 15 m y bajos comerciales en las cuatro caras
    for n, muro, plantas, alto, nx in (("edificio_a", "ladrillo", 5, 3.2, 4), ("edificio_b", "yeso", 4, 3.3, 4),
                                       ("edificio_c", "torre", 11, 3.3, 6), ("edificio_d", "hormigon", 7, 3.3, 5), ("edificio_e", "torre", 24, 3.3, 5)):
        limpiar(); H = 4 + plantas * alto; cristal = n in ("edificio_c", "edificio_e"); vw, vh = (1.9, 2.3) if cristal else (1.35, 1.7)
        p = [caja(muro, (0, 0, H / 2), (15, 15, H)), caja("techo", (0, 0, H + .1), (15.1, 15.1, .2))]
        for k in range(4):   # pretil, cornisa y zocalo
            q = [caja(muro, (0, 7.4, H + .5), (15, .3, 1)), caja("piedra", (0, 7.6, H + .05), (15.7, .5, .35)), caja("piedra", (0, 7.56, 3.72), (15.3, .4, .3)), caja("piedra", (0, 7.53, .25), (15.2, .14, .5))]
            # escaparates, puerta y toldo
            q += [vidrio((-3.7, 7.56, 1.75), (0, 1), 5.4, 2.4, True), vidrio((4.7, 7.56, 1.75), (0, 1), 3.4, 2.4, True), caja("metal", (-3.7, 7.55, 2.98), (5.6, .14, .1)), caja("metal", (4.7, 7.55, 2.98), (3.6, .14, .1)), caja("metal", (-3.7, 7.55, 1.75), (.07, .14, 2.4)),
                  caja("madera", (1.2, 7.54, 1.3), (1.2, .12, 2.6)), caja("piedra", (1.2, 7.56, 2.72), (1.6, .3, .2)), caja("piedra", (.5, 7.56, 1.35), (.18, .22, 2.7)), caja("piedra", (1.9, 7.56, 1.35), (.18, .22, 2.7))]
            if k % 2 == 0: q.append(caja("toldo", (-3.7, 8.1, 3.12), (5.8, 1.3, .06), 0, (-.32, 0, 0)))
            for j in range(plantas):
                z = 4 + alto * (j + .5)
                q.append(caja("piedra" if not cristal else "metal", (0, 7.54, z - vh / 2 - .1), (15.1, .22 if not cristal else .1, .12)))
                for i in range(nx):
                    x = -7.5 + 15 * (i + .5) / nx; q.append(vidrio((x, 7.54, z), (0, 1), vw, vh))
                    if n == "edificio_b" and k % 2 == 0:   # balcones de forja
                        q += [caja("piedra", (x, 7.95, z - vh / 2 - .12), (2, .9, .12)), caja("reja", (x, 8.36, z - vh / 2 + .85), (2, .03, .05)), caja("reja", (x, 8.36, z - vh / 2 + .05), (2, .03, .04))] + [caja("reja", (x - .95 + .38 * t, 8.36, z - vh / 2 + .45), (.025, .025, .8)) for t in range(6)] + [caja("reja", (x + t * .98, 7.95, z - vh / 2 + .85), (.03, .85, .05)) for t in (-1, 1)]
                    elif n == "edificio_a": q.append(caja("piedra", (x, 7.56, z + vh / 2 + .12), (vw + .3, .16, .2)))
                    elif n == "edificio_d" and (i * 7 + j * 3 + k) % 5 == 0: q.append(caja("metal", (x + .1, 7.75, z - vh / 2 + .15), (.8, .4, .5)))
            if n in ("edificio_d", "edificio_e"): q += [caja("piedra", (-7.5 + 15 * i / nx, 7.6, 4 + (H - 4) / 2), (.4, .3, H - 4)) for i in range(nx + 1)]
            if cristal: q += [caja("metal", (-7.5 + 15 * i / nx, 7.56, 4 + (H - 4) / 2), (.1, .16, H - 4)) for i in range(nx + 1)]
            for o in q:
                o.matrix_world = Matrix.Rotation(k * math.pi / 2, 4, "Z") @ o.matrix_world
            p += q
        # azotea
        p += [caja("metal", (3, -2, H + 1), (2.4, 2.4, 1.6)), caja("goma", (3, -2, H + 1.85), (1.8, 1.8, .1)), caja("metal", (-4, 3.6, H + .8), (1.6, 1.6, 1.2)), caja(muro, (-3.6, -3.6, H + 1.4), (3, 3, 2.6)), caja("madera", (-2.08, -3.6, H + 1.2), (.06, 1, 2))]
        if n in ("edificio_a", "edificio_b", "edificio_d"):   # deposito de agua
            p += [cil("madera", (4, 4, H + 4.1), 1.35, 2.6, 14), cil("techo", (4, 4, H + 5.9), 1.5, 1.1, 14, .05)] + [viga("metal", (4 + a, 4 + b, H + .2), (4 + a * .8, 4 + b * .8, H + 2.8), (.14, .14)) for a in (-1, 1) for b in (-1, 1)]
        if n == "edificio_a":
            for k in range(plantas): p += [caja("reja", (7.98, 3, 4.6 + k * alto), (1, 4, .08)), caja("reja", (8.45, 3, 5.5 + k * alto), (.04, 4, .05)), caja("reja", (8.45, 3, 5.05 + k * alto), (.04, 4, .04)), caja("reja", (8.0, 3, 6.15 + k * alto), (.5, 4.2, .07), 0, (.8, 0, 0))]
        if n == "edificio_e": p += [caja("torre", (0, 0, H + 4), (9, 9, 8))] + [caja("neon", (0, s * 4.55, H + 7.2), (9.2, .1, .3)) for s in (-1, 1)] + [caja("neon", (s * 4.55, 0, H + 7.2), (.1, 9.2, .3)) for s in (-1, 1)] + [cil("metal", (0, 0, H + 14), .3, 14, 8, .05), bola("rojo", (0, 0, H + 21), (.25, .25, .25), 1)]
        unir(n, p); exportar(n)
    limpiar()   # comisaria 30 x 18
    p = [caja("hormigon", (0, 0, 4.5), (30, 18, 9)), caja("techo", (0, 0, 9.15), (30.8, 18.8, .3)), caja("azul", (0, 9.1, 7.9), (30.1, .15, .9)),
         caja("hormigon", (0, 10.5, 3.7), (9, 3.4, .4)), vidrio((0, 9.05, 1.6), (0, 1), 4, 3, True), cil("metal", (13, 11, 5), .07, 10), caja("azul", (12.1, 11, 9.3), (1.7, .04, 1.1))]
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
    limpiar(); random.seed(4)
    p = [tubo("tronco", [(0, 0, 0, .26, .26), (0, 0, .25, .17, .17), (.04, 0, 1.4, .14, .14), (0, .03, 2.7, .11, .11)], 9)]
    p += [viga("tronco", (0, .02, 2.1), (a, b, 3.2), (.09, .09)) for a, b in ((.7, .3), (-.6, .45), (.1, -.75))]
    for i in range(9):
        a = i * 2.4; r = .35 + .55 * (i % 3) / 2; q = random.uniform(.75, 1.15); c = Vector((math.cos(a) * r, math.sin(a) * r, 3.1 + .19 * i))
        o = bola("hoja" if i % 2 else "hoja2", (0, 0, 0), (1, 1, 1), 2)
        for w in o.data.vertices: w.co = w.co * q * random.uniform(.84, 1.12); w.co.z *= .8
        o.location = c; bpy.context.view_layer.update(); p.append(o)
    unir("arbol", p); exportar("arbol")
    limpiar(); unir("farola", [cil("metal", (0, 0, 3), .09, 6, 8, .06), cil("metal", (0, 0, .2), .18, .4, 8), caja("metal", (0, .8, 5.95), (.09, 1.7, .09)), caja("metal", (0, 1.5, 5.9), (.32, .7, .14), .03), caja("luz", (0, 1.5, 5.81), (.24, .55, .05))]); exportar("farola")
    limpiar(); poste = unir("Poste", [cil("metal", (0, 0, 2), .07, 4, 8), cil("metal", (0, 0, .15), .16, .3, 8)])
    unir("Cabezal", [caja("blanco", (0, .1, 4.1), (.24, .6, .24), .04), cil("goma", (0, .44, 4.1), .08, .1, 12, rot=(math.pi / 2, 0, 0)), caja("piloto", (.08, .41, 4.19), (.03, .02, .03))], (0, 0, 4.1), poste); exportar("camara")
    limpiar(); unir("contenedor", [caja("contenedor", (0, 0, .75), (2.2, 1.2, 1.2), .05), caja("contenedor", (0, .05, 1.4), (2.3, 1.35, .12), .03), caja("goma", (0, 0, .1), (1.8, 1, .16))] + [caja("contenedor", (x, .62, .75), (.09, .08, 1)) for x in (-.8, -.3, .3, .8)]); exportar("contenedor")
    limpiar(); unir("carga", [caja("pintura", (0, 0, 1.3), (2.44, 6.1, 2.6))] + [caja("pintura", (s * 1.24, -2.8 + i * .4, 1.3), (.06, .18, 2.3)) for i in range(15) for s in (-1, 1)] + [caja("metal", (x, 3.07, 1.3), (.06, .06, 2.4)) for x in (-.7, -.3, .3, .7)]); exportar("carga")
    limpiar(); unir("banco", [caja("madera", (0, y, .48), (1.8, .13, .05), .01) for y in (-.18, 0, .18)] + [caja("madera", (0, -.28, z), (1.8, .04, .13), .01) for z in (.7, .88)] + [caja("metal", (x, -.05, .35), (.06, .5, .7)) for x in (-.7, .7)]); exportar("banco")
    limpiar(); unir("caja", [caja("madera", (0, 0, .5), (1, 1, 1), .02)] + [caja("tronco", (0, s * .5, z), (1.04, .05, .1)) for s in (-1, 1) for z in (.08, .92)]); exportar("caja")
    limpiar(); unir("torreta", [caja("metal", (x, y, 4), (.25, .25, 8)) for x in (-1.3, 1.3) for y in (-1.3, 1.3)] + [caja("hormigon", (0, 0, 8.1), (3.6, 3.6, .3)), caja("hormigon", (0, 0, 8.8), (3.3, 3.3, 1.1)), caja("ventana", (0, 0, 9.8), (3.1, 3.1, .9)), caja("techo", (0, 0, 10.4), (4, 4, .3))]); exportar("torreta")
    limpiar(); unir("litera", [caja("metal", (x, y, .9), (.07, .07, 1.8)) for x in (-.45, .45) for y in (-1, 1)] + [caja("blanco", (0, 0, z), (.9, 2, .16), .04) for z in (.45, 1.45)]); exportar("litera")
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
    limpiar(); unir("hidrante", [cil("rojo", (0, 0, .35), .13, .7, 12), bola("rojo", (0, 0, .7), (.14, .14, .12)), cil("metal", (0, 0, .84), .035, .08, 6), cil("rojo", (0, 0, .5), .06, .44, 10, rot=(0, math.pi / 2, 0)), cil("rojo", (0, 0, .04), .17, .08, 12)]); exportar("hidrante")
    limpiar(); unir("papelera", [cil("contenedor", (0, 0, .5), .24, .8, 14, .28), cil("reja", (0, 0, .92), .3, .06, 14), cil("goma", (0, 0, .95), .2, .03, 14)]); exportar("papelera")

os.makedirs(SALIDA, exist_ok=True)
random.seed(8)
QUE = dict(persona=persona, coche=coche, edificios=edificios, objetos=objetos, calle=calle)
for k in ([x for x in sys.argv[1:-1] if x in QUE] or QUE): QUE[k]()
