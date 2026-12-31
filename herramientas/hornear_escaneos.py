# SPDX-License-Identifier: AGPL-3.0-or-later
"""Hornea modelos escaneados de Poly Haven (CC0) en texturas ligeras para el juego.

Uso: python hornear_escaneos.py <carpeta con las descargas> juego/texturas (ventanas|arbol) [juego/modelos]
"""
import bpy, sys, os, math
from mathutils import Vector, Matrix
PH, SAL, QUE = sys.argv[1:4]


def escena(ruta, w, h):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=ruta)
    e = bpy.context.scene; e.render.engine = "CYCLES"; e.cycles.device = "CPU"; e.cycles.samples = 24; e.cycles.use_denoising = False
    e.cycles.max_bounces = 0; e.cycles.transparent_max_bounces = 64
    e.render.film_transparent = True; e.view_settings.view_transform = "Standard"; e.render.resolution_x, e.render.resolution_y = w, h
    e.render.image_settings.file_format = "PNG"; e.render.image_settings.color_mode = "RGBA"
    e.world = bpy.data.worlds.new("w")
    c = bpy.data.objects.new("c", bpy.data.cameras.new("c")); e.collection.objects.link(c); c.data.type = "ORTHO"; e.camera = c
    return e, c


def materiales(modo, oclusion=1.0):
    """Sustituye cada material por emisión pura: su color (con oclusión) o su normal."""
    for m in bpy.data.materials:
        if not m.node_tree: continue
        t = m.node_tree; b = next((n for n in t.nodes if n.type == "BSDF_PRINCIPLED"), None)
        if not b: continue
        s = next(n for n in t.nodes if n.type == "OUTPUT_MATERIAL"); em = t.nodes.new("ShaderNodeEmission"); vidrio = "glass" in m.name
        if modo == "color":
            if vidrio: em.inputs[0].default_value = (0, 0, 1, 1)
            else:
                k = t.nodes.new("ShaderNodeMix"); k.data_type = "RGBA"; k.blend_type = "MULTIPLY"; k.inputs[0].default_value = oclusion
                ao = t.nodes.new("ShaderNodeAmbientOcclusion"); ao.inputs["Distance"].default_value = .25
                q = b.inputs["Base Color"]; dif = next((n for n in t.nodes if n.type == "TEX_IMAGE" and n.image and "diff" in n.image.name), None)
                if dif: t.links.new(dif.outputs[0], q)
                if q.links: t.links.new(q.links[0].from_socket, k.inputs[6])
                else: k.inputs[6].default_value = q.default_value
                t.links.new(ao.outputs["AO"], k.inputs[7]); t.links.new(k.outputs[2], em.inputs[0])
        else:
            n = b.inputs["Normal"]; f = n.links[0].from_socket if n.links and not vidrio else t.nodes.new("ShaderNodeNewGeometry").outputs["Normal"]
            v = t.nodes.new("ShaderNodeVectorTransform"); v.vector_type = "NORMAL"; v.convert_from = "WORLD"; v.convert_to = "CAMERA"; t.links.new(f, v.inputs[0])
            a = t.nodes.new("ShaderNodeVectorMath"); a.operation = "MULTIPLY_ADD"; a.inputs[1].default_value = (.5, .5, -.5); a.inputs[2].default_value = (.5, .5, .5)
            g = t.nodes.new("ShaderNodeGamma"); g.inputs[1].default_value = 2.2
            t.links.new(v.outputs[0], a.inputs[0]); t.links.new(a.outputs[0], g.inputs[0]); t.links.new(g.outputs[0], em.inputs[0])
        al = b.inputs["Alpha"]
        if al.links and not vidrio:
            tr = t.nodes.new("ShaderNodeBsdfTransparent"); mx = t.nodes.new("ShaderNodeMixShader"); t.links.new(al.links[0].from_socket, mx.inputs[0]); t.links.new(tr.outputs[0], mx.inputs[1]); t.links.new(em.outputs[0], mx.inputs[2]); t.links.new(mx.outputs[0], s.inputs[0])
        else: t.links.new(em.outputs[0], s.inputs[0])


def ventanas():
    K = f"{PH}/modular_urban_apartments_facade/modular_urban_apartments_facade.gltf"; os.makedirs(SAL + "/bruto", exist_ok=True)
    for modo in ("color", "normal"):
        for salida, pieza, w, h in (("ventana_a", "window_centered_large_01", 512, 640), ("ventana_b", "window_centered_small_01", 512, 768), ("ventana_c", "window_centered_double_01", 640, 512), ("puerta", "door_centered_large_01", 512, 768), ("muro", "wall_standard_standard_01", 512, 512)):
            e, c = escena(K, w, h); materiales(modo)
            o = bpy.data.objects[pieza]
            for x in bpy.data.objects:
                if x.type == "MESH" and x != o: x.hide_render = True
            q = [o.matrix_world @ Vector(v) for v in o.bound_box]; lo = Vector(map(min, zip(*q))); hi = Vector(map(max, zip(*q))); cen = (lo + hi) / 2; d = hi - lo
            c.location = (cen.x, lo.y - 3, cen.z); c.rotation_euler = (math.pi / 2, 0, 0); c.data.ortho_scale = max(d.x, d.z * w / h, 0) if w >= h else max(d.z, d.x * h / w)
            # encuadre exacto: estira el píxel para que la pieza llene la imagen
            e.render.pixel_aspect_x, e.render.pixel_aspect_y = 1, 1
            r = (d.x / d.z) / (w / h)
            if r > 1: e.render.pixel_aspect_x = min(r, 200); c.data.ortho_scale = max(d.x, d.z)
            else: e.render.pixel_aspect_y = 1 / r; c.data.ortho_scale = max(d.x, d.z)
            e.render.filepath = f"{SAL}/bruto/{salida}_{modo[0]}.png"; bpy.ops.render.render(write_still=True); print("OK", salida, modo, [round(x, 2) for x in d])


def arbol():
    """Árbol de calle ligero: tronco escaneado reducido y ramilletes en planos colocados donde estaban las hojas reales.
    Escribe bruto/racimo_0..3.png (cuatro ramilletes distintos) y arbol.glb."""
    import numpy as np, bmesh
    e, c = escena(f"{PH}/tree_small_02/tree_small_02.gltf", 512, 512)
    o = next(x for x in bpy.data.objects if x.type == "MESH"); me = o.data; M = np.array(o.matrix_world); E = 1.72
    co = np.empty(len(me.vertices) * 3, "f"); me.vertices.foreach_get("co", co); co = co.reshape(-1, 3) @ M[:3, :3].T + M[:3, 3]
    n = len(me.polygons); mi = np.empty(n, "i"); me.polygons.foreach_get("material_index", mi); ini = np.empty(n, "i"); me.polygons.foreach_get("loop_start", ini)
    lv = np.empty(len(me.loops), "i"); me.loops.foreach_get("vertex_index", lv); cen = co[lv[ini]]
    nom = [m.name for m in me.materials]; H, B, T = [next(k for k, x in enumerate(nom) if q in x) for q in ("leaves", "branches", "trunk")]
    hojas = cen[mi == H]; rng = np.random.default_rng(4); mu = hojas[rng.choice(len(hojas), 24000)]
    K = 120; k = mu[rng.choice(len(mu), K, replace=False)]
    for _ in range(14):
        d = ((mu[:, None] - k[None]) ** 2).sum(-1).argmin(1); k = np.array([mu[d == q].mean(0) if (d == q).any() else k[q] for q in range(K)])
    d = ((mu[:, None] - k[None]) ** 2).sum(-1).argmin(1); peso = np.bincount(d, minlength=K); radio = np.array([np.percentile(np.linalg.norm(mu[d == q] - k[q], axis=1), 92) if peso[q] > 5 else 0 for q in range(K)])
    print("ramilletes", K, "radio medio", radio.mean())
    uvs = np.empty(len(me.loops) * 2, "f"); me.uv_layers.active.data.foreach_get("uv", uvs); uvs = uvs.reshape(-1, 2)
    tot = np.empty(n, "i"); me.polygons.foreach_get("loop_total", tot); assert (tot == 3).all()

    def parte(nombre, mascara):
        f = np.flatnonzero(mascara); L = (ini[f][:, None] + np.arange(3)).ravel(); u, inv = np.unique(lv[L], return_inverse=True)
        q = bpy.data.meshes.new(nombre); q.from_pydata(co[u], [], inv.reshape(-1, 3)); w = q.uv_layers.new(name="UVMap"); w.data.foreach_set("uv", uvs[L].ravel())
        for x in me.materials: q.materials.append(x)
        q.polygons.foreach_set("material_index", mi[f]); q.shade_smooth(); q.update(); x = bpy.data.objects.new(nombre, q); e.collection.objects.link(x); return x
    tr = parte("tronco", mi == T); ra = parte("ramas", mi == B); tr.hide_render = ra.hide_render = True
    # cuatro ramilletes densos y separados entre sí
    R0 = float(np.percentile(radio, 85)) * 1.25; el = []
    for q in np.argsort(-peso):
        if all(np.linalg.norm(k[q] - k[x]) > R0 for x in el): el.append(q)
        if len(el) == 4: break
    manojos = [parte(f"r{i}", (np.linalg.norm(cen - k[q], axis=1) < R0) & (mi != T)) for i, q in enumerate(el)]
    bpy.data.objects.remove(o); e.cycles.samples = 64; c.rotation_euler = (math.pi / 2, 0, 0); c.data.ortho_scale = R0 * 2.05
    os.makedirs(SAL + "/bruto", exist_ok=True); materiales("color", .75)
    for i, q in enumerate(el):
        for x in manojos: x.hide_render = x != manojos[i]
        c.location = k[q] + np.array([0, -20, 0]); e.render.filepath = f"{SAL}/bruto/racimo_{i}.png"; bpy.ops.render.render(write_still=True)
    for x in manojos: bpy.data.objects.remove(x)
    for x, meta in ((tr, 700), (ra, 700)):
        bpy.ops.object.select_all(action="DESELECT"); x.select_set(True); bpy.context.view_layer.objects.active = x
        m = x.modifiers.new("d", "DECIMATE"); m.ratio = min(1, meta / max(1, len(x.data.polygons))); bpy.ops.object.modifier_apply(modifier="d"); print(x.name, len(x.data.polygons))
        x.data.transform(Matrix.Scale(E, 4)); x.data.materials.clear(); x.data.materials.append(bpy.data.materials.get("tronco") or bpy.data.materials.new("tronco"))
        a = x.data.color_attributes.new("Color", "BYTE_COLOR", "POINT")
        for v in x.data.vertices: a.data[v.index].color = (1, 1, 1, 1)
    bm = bmesh.new(); uv = bm.loops.layers.uv.new("UVMap"); cop = k.mean(0); nor = []; som = []
    zs = k[:, 2]; RM = np.linalg.norm(k - cop, axis=1).max()
    for i, q in enumerate(k):
        if radio[i] <= 0: continue
        for g in range(3 if peso[i] > np.median(peso) else 2):
            a = Vector(rng.normal(size=3)).normalized(); f = Vector((a.x, a.y, a.z * .55)).normalized(); u = f.cross(Vector((0, 0, 1))).normalized(); w = u.cross(f); r = max(radio[i], R0 * .7) * rng.uniform(1.0, 1.3)
            v = [bm.verts.new((Vector(q) + u * x * r + w * y * r) * E) for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))]; cara = bm.faces.new(v); s0 = rng.integers(4); es = rng.integers(2)
            for l, z in zip(cara.loops, ((0, 0), (1, 0), (1, 1), (0, 1))): l[uv].uv = ((s0 % 2 + (1 - z[0] if es else z[0])) / 2, (s0 // 2 + z[1]) / 2)
            for x in v:
                h = (Vector(x.co) / E - Vector(cop)); nor.append((h.normalized() + Vector((0, 0, .3))).normalized())
                som.append(min(1, .34 + .46 * (h.length / RM) ** 1.4 + .32 * (x.co.z / E - zs.min()) / (zs.max() - zs.min())))
    hm = bpy.data.meshes.new("copa"); bm.to_mesh(hm); ho = bpy.data.objects.new("copa", hm); e.collection.objects.link(ho); hm.materials.append(bpy.data.materials.new("follaje"))
    ca = hm.color_attributes.new("Color", "BYTE_COLOR", "POINT")
    for x in hm.vertices: g = som[x.index]; ca.data[x.index].color = (g, g, g * .95, 1)
    hm.normals_split_custom_set_from_vertices(nor)
    z0 = min(v.co.z for v in tr.data.vertices); x0 = [v.co for v in tr.data.vertices if v.co.z < z0 + .15]; pie = sum(x0, Vector()) / len(x0)
    for x in (ho, tr, ra): x.data.transform(Matrix.Translation((-pie.x, -pie.y, -z0 - .05)))
    bpy.ops.object.select_all(action="DESELECT")
    for x in (ho, ra, tr): x.select_set(True)
    bpy.context.view_layer.objects.active = tr; bpy.ops.object.join(); tr.name = "arbol"
    bpy.ops.export_scene.gltf(filepath=sys.argv[4] + "/arbol.glb", export_image_format="NONE", use_selection=True, export_animations=False, export_vertex_color="ACTIVE"); print("OK arbol", len(tr.data.polygons), tr.dimensions)


globals()[QUE]()
