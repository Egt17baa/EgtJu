# SPDX-License-Identifier: AGPL-3.0-or-later
"""Genera todos los modelos del juego con Blender 5.3 (modulo bpy) y los exporta a GLB.
Uso: python herramientas/crear_modelos.py juego/modelos
Convenio: el frente de cada modelo mira a +Y en Blender (-Z en Godot)."""
import bpy, math, random, sys, os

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
    "tierra": (.2, .11, .06), "luz": (1, .8, .5),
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
        u = random.random()
        for d in o.data.uv_layers.active.data: d.uv = (u, 0)
    return acabar(o, m, bisel)

def vidrio(c, n, w, h):
    """Ventana de dos triangulos orientada hacia n (cuatro lados)."""
    ux, uy = -n[1], n[0]
    me = bpy.data.meshes.new("v"); a = w / 2; b = h / 2
    me.from_pydata([(c[0] + s * ux * a, c[1] + s * uy * a, c[2] + z * b) for s, z in ((-1, -1), (1, -1), (1, 1), (-1, 1))], [], [(0, 1, 2, 3)])
    uv = me.uv_layers.new(name="UVMap"); u = random.random()
    for d in uv.data: d.uv = (u, 0)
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

def unir(nombre, piezas, pivote=(0, 0, 0), padre=None):
    bpy.ops.object.select_all(action="DESELECT")
    for p in piezas: p.select_set(True)
    bpy.context.view_layer.objects.active = piezas[0]
    if len(piezas) > 1: bpy.ops.object.join()
    o = bpy.context.object
    bpy.context.scene.cursor.location = pivote
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
    o.name = nombre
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

def persona():
    limpiar()
    torso = unir("Torso", [
        caja("camisa", (0, 0, 1.2), (.44, .25, .52), .08),
        caja("pantalon", (0, 0, .93), (.38, .24, .18), .05),
        caja("zapato", (0, 0, 1.0), (.4, .26, .05), .01),
        caja("metal", (0, .135, 1.0), (.07, .02, .05)),
        cil("piel", (0, 0, 1.5), .065, .12)], (0, 0, .92))
    unir("Cabeza", [
        bola("piel", (0, .01, 1.68), (.115, .135, .155), 3),
        bola("pelo", (0, -.025, 1.735), (.125, .137, .12), 2),
        bola("piel", (0, .145, 1.67), (.02, .03, .03), 1),
        bola("zapato", (.045, .128, 1.7), (.016, .012, .018), 1),
        bola("zapato", (-.045, .128, 1.7), (.016, .012, .018), 1)], (0, 0, 1.54), torso)
    cab = bpy.data.objects["Cabeza"]
    unir("Gorra", [cil("gorra", (0, 0, 1.83), .125, .07, 16, .16), cil("gorra", (0, 0, 1.79), .135, .05, 16),
                   caja("gorra", (0, .16, 1.775), (.2, .12, .02), .008), caja("metal", (0, .14, 1.83), (.05, .02, .05))], (0, 0, 1.54), cab)
    unir("Capucha", [bola("capucha", (0, -.035, 1.7), (.16, .155, .19), 2), cil("capucha", (0, -.01, 1.52), .17, .12, 12, .11)], (0, 0, 1.54), cab)
    for s, l in ((-1, "I"), (1, "D")):
        x = .275 * s
        b = unir("Brazo" + l, [caja("camisa", (x, 0, 1.28), (.125, .14, .34), .05)], (x, 0, 1.4), torso)
        unir("Antebrazo" + l, [caja("camisa", (x, 0, 1.03), (.1, .115, .26), .04), bola("piel", (x, .005, .87), (.045, .05, .075), 2)], (x, 0, 1.13), b)
        x = .1 * s
        p = unir("Pierna" + l, [caja("pantalon", (x, 0, .69), (.17, .19, .46), .06)], (x, 0, .9), torso)
        unir("Pantorrilla" + l, [caja("pantalon", (x, 0, .3), (.13, .15, .46), .045), caja("zapato", (x, .045, .05), (.13, .29, .1), .035)], (x, 0, .49), p)
    exportar("persona")

def coche():
    limpiar()
    # carroceria con perfil extruido
    def perfil(m, pts, ancho, techo=1.0, bis=.05):
        me = bpy.data.meshes.new("p"); n = len(pts)
        v = []
        for s in (-1, 1):
            for y, z in pts:
                a = ancho * (techo if z > 1.2 else 1)
                v.append((s * a / 2, y, z))
        f = [tuple(range(n)), tuple(range(2 * n - 1, n - 1, -1))] + [(i, i + n, (i + 1) % n + n, (i + 1) % n) for i in range(n)]
        me.from_pydata(v, [], f); me.update()
        o = bpy.data.objects.new("p", me); bpy.context.collection.objects.link(o)
        bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); bpy.context.view_layer.objects.active = o
        bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.mesh.normals_make_consistent(); bpy.ops.object.mode_set(mode="OBJECT")
        return acabar(o, m, bis)
    p = [perfil("pintura", [(-2.2, .35), (2.15, .35), (2.25, .6), (2.1, .8), (.95, .95), (-1.7, .97), (-2.2, .9), (-2.28, .6)], 1.86, bis=.07),
         perfil("cristal", [(-1.6, .93), (1.0, .93), (.3, 1.4), (-1.05, 1.42)], 1.66, .84, .04),
         perfil("pintura", [(-1.1, 1.39), (.33, 1.38), (.22, 1.46), (-.98, 1.48)], 1.6, .86, .02),
         caja("goma", (0, 2.2, .42), (1.7, .16, .18), .04), caja("goma", (0, -2.24, .42), (1.7, .16, .18), .04)]
    for s in (-1, 1):
        p += [caja("faro", (.66 * s, 2.17, .66), (.36, .1, .13)), caja("piloto", (.68 * s, -2.22, .74), (.34, .08, .14)),
              caja("pintura", (.98 * s, .72, 1.0), (.16, .12, .12), .03), caja("pintura", (.76 * s, -.35, 1.16), (.06, .09, .5), 0, (0, -.25 * s, 0))]
    p += [cil("goma", (.9 * s, y, .37), .42, .08, 18, rot=(0, math.pi / 2, 0)) for s in (-1, 1) for y in (1.4, -1.38)]
    c = unir("Carroceria", p)
    unir("Sirena", [caja("goma", (0, -.35, 1.5), (1.1, .3, .05)), caja("azul", (-.3, -.35, 1.57), (.45, .24, .12), .03), caja("rojo", (.3, -.35, 1.57), (.45, .24, .12), .03)], (0, -.35, 1.5), c)
    for n, x, y in (("RuedaDI", -.79, 1.4), ("RuedaDD", .79, 1.4), ("RuedaTI", -.79, -1.38), ("RuedaTD", .79, -1.38)):
        unir(n, [cil("goma", (x, y, .34), .34, .24, 18, rot=(0, math.pi / 2, 0)), cil("metal", (x, y, .34), .2, .26, 10, rot=(0, math.pi / 2, 0))], (x, y, .34), c)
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
    # todos con planta de 15 x 15 m, fachada a +Y
    for n, muro, plantas, alto, nx in (("edificio_a", "ladrillo", 5, 3.2, 4), ("edificio_b", "yeso", 4, 3.3, 4),
                                       ("edificio_c", "torre", 11, 3.3, 6), ("edificio_d", "hormigon", 7, 3.3, 5), ("edificio_e", "torre", 24, 3.3, 5)):
        limpiar(); H = 4 + plantas * alto
        p = [caja(muro, (0, 0, H / 2), (15, 15, H)), caja("techo", (0, 0, H + .15), (15.5, 15.5, .3)),
             caja(muro, (0, 7.4, H + .5), (15.4, .3, .8)), caja(muro, (0, -7.4, H + .5), (15.4, .3, .8)),
             caja(muro, (7.4, 0, H + .5), (.3, 15.4, .8)), caja(muro, (-7.4, 0, H + .5), (.3, 15.4, .8)),
             caja("metal", (3, -2, H + 1), (2.4, 2.4, 1.6)), caja("metal", (-4, 3, H + .8), (1.6, 1.6, 1.2)), cil("metal", (-3, -4, H + 2.2), .06, 4)]
        p += ventanas(15, 15, 4, plantas, alto, nx, nx, 1.9 if n in "edificio_c edificio_e" else 1.4, 2.3 if n in "edificio_c edificio_e" else 1.6)
        if n == "edificio_e": p += [caja("hormigon", (0, 0, H + 4), (9, 9, 8)), caja("ventana", (0, 0, H + 5), (9.2, 9.2, 2)), cil("metal", (0, 0, H + 14), .3, 14, 8, .05)]
        for s in (-1, 1):   # bajos comerciales
            p += [caja("ventana", (-3.6, s * 7.5, 1.7), (5.6, .12, 2.3)), caja("ventana", (4.6, s * 7.5, 1.7), (3.6, .12, 2.3)),
                  caja("madera", (1.2, s * 7.5, 1.35), (1.4, .16, 2.7)), caja("toldo", (-3.6, s * 8.1, 3.15), (6, 1.4, .12), 0, (-.3 * s, 0, 0)),
                  caja("hormigon", (0, s * 7.55, 3.75), (15.2, .3, .35)),
                  caja("ventana", (s * 7.5, -3.6, 1.7), (.12, 5.6, 2.3)), caja("ventana", (s * 7.5, 4.6, 1.7), (.12, 3.6, 2.3)),
                  caja("madera", (s * 7.5, 1.2, 1.35), (.16, 1.4, 2.7)), caja("hormigon", (s * 7.55, 0, 3.75), (.3, 15.2, .35))]
        if n == "edificio_a":   # escalera de incendios
            for k in range(plantas): p += [caja("metal", (7.95, 3, 4.6 + k * alto), (1, 4, .08)), caja("metal", (8.4, 3, 5.1 + k * alto), (.05, 4, .06)), caja("metal", (7.95, 3, 6.1 + k * alto), (.5, 4.2, .07), 0, (.8, 0, 0))]
        unir(n, p); exportar(n)
    limpiar()   # comisaria 30 x 18
    p = [caja("hormigon", (0, 0, 4.5), (30, 18, 9)), caja("techo", (0, 0, 9.15), (30.8, 18.8, .3)), caja("azul", (0, 9.1, 7.9), (30.1, .15, .9)),
         caja("hormigon", (0, 10.5, 3.7), (9, 3.4, .4)), caja("ventana", (0, 9, 1.6), (4, .15, 3)), cil("metal", (13, 11, 5), .07, 10), caja("azul", (12.1, 11, 9.3), (1.7, .04, 1.1))]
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
    p += [caja("ventana", (x, y, 1.8), (1.5, .12, 1.3)) for x in (-3, 3) for y in (-4, 4)]
    unir("casa", p); exportar("casa")
    limpiar()   # granero
    p = [caja("granero", (0, 0, 2.6), (9, 12, 5.2)), caja("blanco", (0, 6.02, 1.9), (3.6, .1, 3.8)), caja("granero", (0, 6.07, 1.9), (3.2, .1, 3.4)), caja("blanco", (0, 6.12, 1.9), (.25, .08, 4.5), 0, (0, .75, 0)), caja("blanco", (0, 6.12, 1.9), (.25, .08, 4.5), 0, (0, -.75, 0))]
    t = tejado(13, 10, 5.2, 3, "techo"); t.rotation_euler = (0, 0, math.pi / 2); p.append(t)
    unir("granero", p); exportar("granero")

def objetos():
    limpiar(); random.seed(4)
    p = [cil("tronco", (0, 0, 1.4), .2, 2.8, 8, .13)] + [bola("hoja" if i % 2 else "hoja2", (random.uniform(-.8, .8), random.uniform(-.8, .8), 3.2 + random.random() * 1.6), (1.25, 1.25, 1.05), 2) for i in range(6)]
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

os.makedirs(SALIDA, exist_ok=True)
persona(); coche(); edificios(); objetos()
