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
    """Árbol ligero: tronco escaneado reducido y ramas en planos colocados donde estaban las hojas reales."""
    import numpy as np, bmesh
    from mathutils.kdtree import KDTree
    e, c = escena(f"{PH}/jacaranda_tree/jacaranda_tree.gltf", 1024, 1024)
    o = next(x for x in bpy.data.objects if x.type == "MESH"); me = o.data; M = np.array(o.matrix_world)
    co = np.empty(len(me.vertices) * 3, "f"); me.vertices.foreach_get("co", co); co = co.reshape(-1, 3) @ M[:3, :3].T + M[:3, 3]
    n = len(me.polygons); mi = np.empty(n, "i"); me.polygons.foreach_get("material_index", mi); ini = np.empty(n, "i"); me.polygons.foreach_get("loop_start", ini)
    lv = np.empty(len(me.loops), "i"); me.loops.foreach_get("vertex_index", lv); cen = co[lv[ini]]
    nom = [m.name for m in me.materials]; H = [k for k, x in enumerate(nom) if "leaves" in x][0]; T = [k for k, x in enumerate(nom) if "trunk" in x][0]
    hojas = cen[mi == H]; rng = np.random.default_rng(4); mu = hojas[rng.choice(len(hojas), 20000)]
    K = 54; k = mu[rng.choice(len(mu), K, replace=False)]
    for _ in range(12):
        d = ((mu[:, None] - k[None]) ** 2).sum(-1).argmin(1); k = np.array([mu[d == q].mean(0) if (d == q).any() else k[q] for q in range(K)])
    # racimo: lo que hay alrededor del centro más poblado
    k = k[k[:, 2] * .42 > 2.9]
    dens = [(np.linalg.norm(mu - q, axis=1) < 1.9).sum() for q in k]; p0 = k[int(np.argmax(dens))]
    dentro = np.linalg.norm(cen - p0, axis=1) < 1.9
    tot = np.empty(n, "i"); me.polygons.foreach_get("loop_total", tot); assert (tot == 3).all()
    uvs = np.empty(len(me.loops) * 2, "f"); me.uv_layers.active.data.foreach_get("uv", uvs); uvs = uvs.reshape(-1, 2)

    def parte(nombre, mascara):
        f = np.flatnonzero(mascara); L = (ini[f][:, None] + np.arange(3)).ravel(); u, inv = np.unique(lv[L], return_inverse=True)
        q = bpy.data.meshes.new(nombre); q.from_pydata(co[u], [], inv.reshape(-1, 3)); w = q.uv_layers.new(name="UVMap"); w.data.foreach_set("uv", uvs[L].ravel())
        for x in me.materials: q.materials.append(x)
        q.polygons.foreach_set("material_index", mi[f]); q.shade_smooth(); q.update(); x = bpy.data.objects.new(nombre, q); e.collection.objects.link(x); return x
    b = parte("racimo", dentro & (mi != T)); tr = parte("tronco", mi == T)
    bpy.ops.object.select_all(action="DESELECT"); tr.select_set(True); bpy.context.view_layer.objects.active = tr
    m = tr.modifiers.new("d", "DECIMATE"); m.ratio = min(1, 620 / max(1, len(tr.data.polygons))); bpy.ops.object.modifier_apply(modifier="d"); print("tronco", len(tr.data.polygons), tr.dimensions)
    bpy.data.objects.remove(o); tr.hide_render = True
    e.cycles.samples = 48; c.location = p0 + np.array([0, -20, 0]); c.rotation_euler = (math.pi / 2, 0, 0); c.data.ortho_scale = 4
    for modo in ("color", "normal"):
        materiales(modo, 0.0); e.render.filepath = f"{SAL}/bruto/racimo_{modo[0]}.png"; bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(b)
    # planos: tres por racimo, con normales hacia fuera de la copa para una luz suave
    E = .42; bm = bmesh.new(); uv = bm.loops.layers.uv.new("UVMap"); cop = k.mean(0); nor = []
    for q in k:
        for g in range(3):
            a = Vector(rng.normal(size=3)).normalized(); f = Vector((a.x, a.y, abs(a.z) * .6 + .1)).normalized(); u = f.cross(Vector((0, 0, 1))).normalized(); w = u.cross(f); r = rng.uniform(1.5, 2.1)
            v = [bm.verts.new((Vector(q) + u * x * r + w * y * r) * E) for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))]; cara = bm.faces.new(v)
            for l, z in zip(cara.loops, ((0, 0), (1, 0), (1, 1), (0, 1))): l[uv].uv = z
            nor += [((x.co / E - Vector(cop)).normalized() + Vector((0, 0, .35))).normalized() for x in v]
    hm = bpy.data.meshes.new("copa"); bm.to_mesh(hm); ho = bpy.data.objects.new("copa", hm); e.collection.objects.link(ho); hm.materials.append(bpy.data.materials.new("follaje"))
    ce = Vector(cop) * E; R = max((x.co - ce).length for x in hm.vertices); zs = [x.co.z for x in hm.vertices]; z0_, z1_ = min(zs), max(zs)
    ca = hm.color_attributes.new("Color", "BYTE_COLOR", "POINT")   # el interior y los bajos de la copa, en sombra
    for x in hm.vertices: g = min(1, .28 + .5 * ((x.co - ce).length / R) ** 1.5 + .4 * (x.co.z - z0_) / (z1_ - z0_)); ca.data[x.index].color = (g, g, g * .95, 1)
    ct = tr.data.color_attributes.new("Color", "BYTE_COLOR", "POINT")
    for x in tr.data.vertices: ct.data[x.index].color = (1, 1, 1, 1)
    hm.normals_split_custom_set_from_vertices(nor); tr.data.transform(Matrix.Scale(E, 4)); tr.data.materials.clear(); tr.data.materials.append(bpy.data.materials.new("tronco"))
    z0 = min(v.co.z for v in tr.data.vertices); x0 = [v.co for v in tr.data.vertices if v.co.z < z0 + .15]; pie = sum(x0, Vector()) / len(x0)
    for x in (ho, tr): x.data.transform(Matrix.Translation((-pie.x, -pie.y, -z0 - .05)))
    bpy.ops.object.select_all(action="SELECT"); c.select_set(False); bpy.context.view_layer.objects.active = tr; bpy.ops.object.join(); tr.name = "arbol"
    bpy.ops.export_scene.gltf(filepath=sys.argv[4] + "/arbol.glb", export_image_format="NONE", use_selection=True, export_animations=False, export_vertex_color="ACTIVE"); print("OK arbol", len(tr.data.polygons), tr.dimensions)


globals()[QUE]()
