# SPDX-License-Identifier: AGPL-3.0-or-later
"""Convierte avatares y animaciones de Microsoft Rocketbox (licencia MIT) al formato del juego.

Uso: python importar_personas.py <clon de microsoft/microsoft-rocketbox> juego/personas [nombre...]
Sin nombres convierte todo. El nombre «animaciones» genera la biblioteca de movimientos.
"""
import bpy, sys, os, glob, math
import numpy as np
from mathutils import Matrix, Vector, Quaternion
from PIL import Image, ImageDraw, ImageFilter

RB, SAL = sys.argv[1], sys.argv[2]
Image.MAX_IMAGE_PIXELS = None
# nombre en el juego: (avatar, textura grande)
GENTE = {
    "heroe": ("Police_Male_03", 1), "poli1": ("Police_Male_04", 0), "poli2": ("Police_Male_07", 0), "poli3": ("Security_Female_01", 0), "guardia": ("Security_Male_01", 0),
    "asesino": ("Male_Adult_18", 1), "preso": ("Construction_Male_02", 1), "granjero": ("Gardener_Male_01", 1),
    "traje1": ("Business_Male_01", 0), "traje2": ("Business_Male_02", 0), "traje3": ("Business_Male_04", 0), "traje4": ("Business_Female_01", 0), "medica": ("Medical_Female_02", 0),
    "civil1": ("Male_Adult_01", 0), "civil2": ("Male_Adult_03", 0), "civil3": ("Male_Adult_05", 0), "civil4": ("Male_Adult_08", 0), "civil5": ("Male_Adult_12", 0), "civil6": ("Male_Adult_14", 0), "civil7": ("Male_Adult_16", 0),
    "civil8": ("Female_Adult_01", 0), "civil9": ("Female_Adult_02", 0), "civil10": ("Female_Adult_07", 0), "civil11": ("Female_Adult_08", 0), "civil12": ("Female_Adult_13", 0), "civil13": ("Female_Adult_14", 0),
    "amparo": ("Business_Female_02", 0), "leo": ("Male_Adult_10", 0), "remedios": ("Female_Adult_05", 0), "nico": ("Male_Adult_06", 0),
    # los que solo pasan por la calle
    "civil14": ("Male_Adult_02", 0), "civil15": ("Male_Adult_04", 0), "civil16": ("Male_Adult_07", 0), "civil17": ("Male_Adult_09", 0), "civil18": ("Male_Adult_11", 0), "civil19": ("Male_Adult_13", 0), "civil20": ("Male_Adult_15", 0), "civil21": ("Male_Adult_17", 0), "civil22": ("Male_Adult_19", 0), "civil23": ("Male_Adult_20", 0), "civil24": ("Male_Adult_21", 0), "civil25": ("Female_Adult_03", 0), "civil26": ("Female_Adult_04", 0), "civil27": ("Female_Adult_06", 0), "civil28": ("Female_Adult_09", 0), "civil29": ("Female_Adult_10", 0), "civil30": ("Female_Adult_11", 0), "civil31": ("Female_Adult_12", 0), "civil32": ("Female_Adult_15", 0),
}
def envejecer(im, parte):
    """Amparo: pelo cano, piel más marcada y surcos en la frente, los ojos y la boca. Las medidas van sobre una textura de 500 x 500."""
    if parte not in ("head", "opacity"): return im
    a = np.asarray(im.convert("RGB")).astype(float); g = a.mean(2, keepdims=True); cano = np.clip(g * 1.12 + 34, 0, 238) * np.array([1.04, 1, .95])
    if parte == "opacity":
        return Image.merge("RGBA", (*Image.fromarray(cano.clip(0, 255).astype("u1")).split(), im.getchannel("A")))
    k = im.width / 500; esc = lambda l: [(x * k, y * k) for x, y in l]
    m = Image.new("L", im.size); d = ImageDraw.Draw(m)
    d.polygon(esc([(0, 250), (85, 260), (100, 165), (108, 148), (138, 158), (170, 104), (200, 82), (250, 64), (305, 68), (330, 98), (352, 166), (388, 164), (394, 196), (412, 252), (500, 250), (500, 360), (0, 360)]), fill=255)
    d.rectangle(esc([(0, 300), (64, 500)]), fill=255); d.ellipse(esc([(94, 426), (166, 500)]), fill=255)
    piel = np.asarray(m.filter(ImageFilter.GaussianBlur(4 * k))).astype(float)[..., None] / 255
    s = Image.new("L", im.size); d = ImageDraw.Draw(s); n = max(1, round(1.6 * k))
    for l in ([(228, 176), (219, 192), (217, 208)], [(268, 176), (277, 192), (280, 208)], [(200, 104), (248, 100), (300, 104)], [(204, 114), (248, 111), (296, 114)], [(200, 155), (212, 158), (226, 154)], [(272, 154), (286, 158), (298, 155)], [(194, 142), (184, 138)], [(194, 146), (184, 149)], [(305, 142), (315, 138)], [(305, 146), (315, 149)], [(227, 215), (224, 226)], [(271, 215), (274, 226)]):
        d.line(esc(l), fill=255, width=n, joint="curve")
    surco = np.asarray(s.filter(ImageFilter.GaussianBlur(1.5 * k))).astype(float)[..., None] / 255
    f = np.asarray(im.filter(ImageFilter.UnsharpMask(6 * k, 90, 0)).convert("RGB")).astype(float) * np.array([.97, .96, .95]) * (1 - .42 * surco)
    return Image.fromarray((f * piel + cano * (1 - piel)).clip(0, 255).astype("u1"))


def disfraz(im, parte):
    """El asesino es el mismo hombre que el policía: pasamontañas, guantes, sudadera oscura y su tono de piel en los ojos."""
    a = np.asarray(im.convert("RGB")).astype(float); h, w = a.shape[:2]; y, x = np.mgrid[0:h, 0:w]; y, x = y / h, x / w; g = a.mean(2, keepdims=True)
    if parte == "head":
        d = np.maximum(np.abs(x - .497) / .15, np.abs(y - .281) / .042); ojos = np.clip((1.06 - d) / .12, 0, 1)[..., None]; cara = ((y < .76) & (x > .14))[..., None]
        punto = 20 + 7 * (np.sin(x * w * 1.3) * np.sin(y * h * 1.3))[..., None] + g * .05
        piel = np.clip(a / np.array([112, 66, 46]) * np.array([205, 152, 126]), 0, 255) ** .97
        return Image.fromarray(np.where(cara, piel * ojos + punto * np.array([1, 1, 1.08]) * (1 - ojos), a).clip(0, 255).astype("u1"))
    if parte == "body":
        guante = ((y > .835) & ((x < .235) | (x > .765)))[..., None]
        return Image.fromarray(np.where(guante, g * .16 + 8, a * np.array([.5, .52, .6])).clip(0, 255).astype("u1"))
    return im


CLIPS = {"quieto": "m_idle_neutral_01", "quieto2": "m_idle_neutral_02", "quieta": "f_idle_neutral_01", "andar": "m_walk_neutral", "andar_mujer": "f_walk_neutral", "correr": "m_run_neutral",
         "correr_rapido": "m_run_fast_01", "agachado": "m_crouch_idle", "trabajar": "m_crouch_gestic", "telefono": "m_cell_phone_talk_01"}
B = "Bip01 "
HUESOS = [B + h for h in ["Pelvis", "Spine", "Spine1", "Spine2", "Neck", "Head"] + [f"{l} {h}" for l in "LR" for h in ("Clavicle", "UpperArm", "Forearm", "Hand", "Thigh", "Calf", "Foot", "Toe0")]]
CON_DEDOS = ("heroe", "asesino", "preso", "granjero")   # cierran la mano: los cuatro dedos van juntos en dos falanges
DEDOS = [B + f"{l} {h}" for l in "LR" for h in ("Finger2", "Finger21")]
GIRO = Matrix.Rotation(math.pi, 4, "Z")   # Rocketbox mira a -Y; el juego espera +Y


def cargar(ruta):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=ruta)
    return next(o for o in bpy.data.objects if o.type == "ARMATURE")


def rot(m): return m.to_quaternion().normalized()


def manos(anim_dir):
    """Dedos relajados: rotación de cada dedo respecto a su padre en una pose de reposo."""
    a = cargar(glob.glob(f"{RB}/Assets/Animations/*/m_idle_neutral_01.max.fbx")[0]); bpy.context.scene.frame_set(20)
    return {b.name: rot(b.parent.matrix).inverted() @ rot(b.matrix) for b in a.pose.bones if "Finger" in b.name and b.parent}


def persona(nombre, dedos):
    av, grande = GENTE[nombre]
    base = glob.glob(f"{RB}/Assets/Avatars/*/{av}")[0]
    a = cargar(f"{base}/Export/{av}.fbx")
    malla = max((o for o in bpy.data.objects if o.type == "MESH"), key=lambda o: len(o.data.polygons))
    # cierra un poco las manos y fija esa forma en la malla
    for b in a.pose.bones:
        if b.name in dedos:
            r0 = rot(b.parent.bone.matrix_local).inverted() @ rot(b.bone.matrix_local)
            b.rotation_mode = "QUATERNION"; b.rotation_quaternion = r0.inverted() @ dedos[b.name]
    bpy.context.view_layer.update()
    bpy.context.view_layer.objects.active = malla; malla.select_set(True)
    for m in list(malla.modifiers):
        if m.type == "ARMATURE": bpy.ops.object.modifier_apply(modifier=m.name)
    bpy.ops.object.select_all(action="DESELECT"); bpy.context.view_layer.objects.active = a; a.select_set(True)
    bpy.ops.object.mode_set(mode="POSE"); bpy.ops.pose.armature_apply(); bpy.ops.object.mode_set(mode="OBJECT"); bpy.context.view_layer.objects.active = malla
    guardar = HUESOS + (DEDOS if nombre in CON_DEDOS else [])
    if nombre == "preso":   # fuera el casco
        import bmesh
        k = [i for i, x in enumerate(malla.data.materials) if "helmet" in x.name]; b = bmesh.new(); b.from_mesh(malla.data)
        bmesh.ops.delete(b, geom=[f for f in b.faces if f.material_index in k], context="FACES"); b.to_mesh(malla.data); b.free()
    # pesos: todo lo que no se conserva pasa al antepasado conservado
    destino = {}
    for b in a.data.bones:
        p = b
        d = b.name.rsplit("Finger", 1)
        if nombre in CON_DEDOS and len(d) == 2 and d[1][0] in "1234": p = a.data.bones[d[0] + ("Finger2" if len(d[1]) == 1 else "Finger21")]
        while p and p.name not in guardar: p = p.parent
        destino[b.name] = p.name if p else HUESOS[0]
    me = malla.data; nombres = [g.name for g in malla.vertex_groups]; pesos = [{} for _ in me.vertices]
    for v in me.vertices:
        for g in v.groups:
            d = destino.get(nombres[g.group], HUESOS[0]); pesos[v.index][d] = pesos[v.index].get(d, 0) + g.weight
    malla.vertex_groups.clear(); gr = {h: malla.vertex_groups.new(name=h) for h in guardar}
    for i, w in enumerate(pesos):
        t = sum(w.values()) or 1
        for h, x in sorted(w.items(), key=lambda q: -q[1])[:4]: gr[h].add([i], x / t, "REPLACE")
    # transformaciones aplicadas: metros, mirando a +Y
    mm, ma = GIRO @ malla.matrix_world, GIRO @ a.matrix_world
    malla.parent = None; malla.matrix_world = Matrix(); me.transform(mm)
    if mm.determinant() < 0: me.flip_normals()
    a.animation_data_clear(); a.matrix_world = Matrix(); a.data.transform(ma)
    a.name = "Esqueleto"; a.data.name = "Esqueleto"; malla.name = "Cuerpo"; me.name = "Cuerpo"
    bpy.context.view_layer.objects.active = a
    bpy.ops.object.mode_set(mode="EDIT")
    for b in list(a.data.edit_bones):
        if b.name not in guardar: a.data.edit_bones.remove(b)
    bpy.ops.object.mode_set(mode="OBJECT")
    malla.parent = a; m = malla.modifiers.new("e", "ARMATURE"); m.object = a
    for o in list(bpy.data.objects):
        if o not in (a, malla): bpy.data.objects.remove(o)
    # texturas aparte, reducidas; los materiales solo llevan nombre
    for s in malla.material_slots:
        viejo = s.material.name.split(".")[0]; tex = viejo.replace("equpiment", "equipment")
        parte = tex.split("_", 1)[1]
        if parte == "helmet": s.material = bpy.data.materials.new(parte); continue
        cab = parte == "head"
        for tipo, lado in (("color", 1024 if grande or not cab else 512), ("normal", 1024 if grande else 512)):
            f = f"{base}/Textures/{tex}_{tipo}.tga"
            if parte == "glasses" and tipo == "color": f = f"{base}/Textures/{tex}_opacity_color.tga"
            if not os.path.exists(f): print("  sin", os.path.basename(f)); continue
            im = Image.open(f); lado = min(lado, im.width if parte in ("head", "body", "opacity") else 256)
            alfa = parte in ("opacity", "glasses") and tipo == "color" and im.mode == "RGBA"
            im = im.convert("RGBA" if alfa else "RGB").resize((lado, lado * im.height // im.width), Image.LANCZOS)
            if nombre == "preso" and tipo == "color" and parte == "body":   # mono azul -> naranja penitenciario
                q = np.asarray(im.convert("HSV")).copy(); z = (q[..., 0] > 125) & (q[..., 0] < 190) & (q[..., 1] > 50)
                q[..., 0][z] = 15; q[..., 1][z] = 225; q[..., 2][z] = np.clip(q[..., 2][z] * 1.5 + 25, 0, 235); im = Image.fromarray(q, "HSV").convert("RGB")
            if nombre == "amparo" and tipo == "color": im = envejecer(im, parte)
            if nombre == "asesino" and tipo == "color": im = disfraz(im, parte)
            im.save(f"{SAL}/{nombre}_{parte}_{'c' if tipo == 'color' else 'n'}.{'png' if alfa else 'jpg'}", quality=90)
        n = bpy.data.materials.new(parte); s.material = n
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=f"{SAL}/{nombre}.glb", export_animations=False, export_skins=True, export_def_bones=False, export_tangents=False, export_image_format="NONE", use_selection=True)
    print("OK", nombre, len(me.polygons), "caras", [round(x, 2) for x in malla.dimensions], "cadera", round(a.data.bones[HUESOS[0]].head_local.z, 3), [m.name for m in me.materials])


def mismo_hombre(nombre, cuerpo):
    """El protagonista con otra ropa: cuerpo de otro avatar y su propia cabeza sin gorra (comparten esqueleto)."""
    import bmesh
    bpy.ops.wm.read_factory_settings(use_empty=True)
    def traer(n):
        antes = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=f"{SAL}/{n}.glb"); k = [o for o in bpy.data.objects if o not in antes]
        return next(o for o in k if o.type == "ARMATURE"), max((o for o in k if o.type == "MESH"), key=lambda o: len(o.data.polygons))
    def quitar(o, fuera):
        b = bmesh.new(); b.from_mesh(o.data); bmesh.ops.delete(b, geom=[f for f in b.faces if fuera(f)], context="FACES"); b.to_mesh(o.data); b.free()
    def gorra(o):
        """Piezas sueltas de la cabeza que asoman por encima de 1,69 m sin llegar al cuello."""
        b = bmesh.new(); b.from_mesh(o.data); b.verts.ensure_lookup_table(); b.faces.ensure_lookup_table(); k = {}; uf = list(range(len(b.verts)))
        def r(x):
            while uf[x] != x: uf[x] = uf[uf[x]]; x = uf[x]
            return x
        for v in b.verts:
            c = tuple(round(q, 4) for q in v.co); uf[r(v.index)] = r(k.setdefault(c, v.index))
        for e in b.edges: uf[r(e.verts[0].index)] = r(e.verts[1].index)
        baja = {}
        for v in b.verts: baja[r(v.index)] = min(baja.get(r(v.index), 9), v.co.z)
        c = {f.index for f in b.faces if baja[r(f.verts[0].index)] > 1.685}; b.free(); return c
    nom = lambda o, f: o.material_slots[f.material_index].material.name.split(".")[0]
    a, m = traer("heroe"); g = gorra(m); m.data.materials[[x.name.split(".")[0] for x in m.data.materials].index("head")].name = "cara"
    if cuerpo == "heroe": quitar(m, lambda f: nom(m, f) == "cara" and f.index in g)
    else:
        quitar(m, lambda f: nom(m, f) != "cara" or f.index in g); a2, m2 = traer(cuerpo); quitar(m2, lambda f: nom(m2, f) == "opacity" or (nom(m2, f) == "head" and f.calc_center_median().z > 1.53))
        for x in m2.data.materials:
            if x.name.split(".")[0] == "head": x.name = "cuello"
        m.parent = a2; m.modifiers[0].object = a2; bpy.data.objects.remove(a); bpy.ops.object.select_all(action="DESELECT"); m.select_set(True); m2.select_set(True); bpy.context.view_layer.objects.active = m2; bpy.ops.object.join(); a, m = a2, m2
        for t in "cn":
            f = f"{SAL}/{cuerpo}_head_{t}.jpg"
            if os.path.exists(f): Image.open(f).resize((256, 256), Image.LANCZOS).save(f"{SAL}/{nombre}_cuello_{t}.jpg", quality=88)
    bpy.ops.object.select_all(action="DESELECT"); m.select_set(True); bpy.context.view_layer.objects.active = m; bpy.ops.object.material_slot_remove_unused()
    a.name = "Esqueleto"; m.name = "Cuerpo"; a.select_set(True)
    for o in list(bpy.data.objects):
        if o not in (a, m): bpy.data.objects.remove(o)
    bpy.ops.outliner.orphans_purge(do_recursive=True)
    for x in m.material_slots: x.material.name = x.material.name.split(".")[0]
    bpy.ops.export_scene.gltf(filepath=f"{SAL}/{nombre}.glb", export_animations=False, export_skins=True, export_def_bones=False, export_tangents=False, export_image_format="NONE", use_selection=True)
    print("OK", nombre, len(m.data.polygons), [x.name for x in m.data.materials])


MISMO = {"detenido": "heroe", "acusado": "traje1", "preso": "preso", "granjero": "granjero"}
def animaciones():
    datos = {}
    for clip, f in CLIPS.items():
        a = cargar(glob.glob(f"{RB}/Assets/Animations/*/{f}.max.fbx")[0]); e = bpy.context.scene
        act = max(bpy.data.actions, key=lambda x: x.frame_range[1] - x.frame_range[0]); n0, n1 = map(int, act.frame_range); n1 = min(n1, n0 + 240)
        filas = []
        for q in range(n0, n1 + 1):
            e.frame_set(q); w = GIRO @ a.matrix_world
            filas.append({h: (rot(w @ a.pose.bones[h].matrix), (w @ a.pose.bones[h].matrix).translation.copy()) for h in HUESOS})
        datos[clip] = filas
    # el esqueleto de referencia es el del protagonista ya convertido
    bpy.ops.wm.read_factory_settings(use_empty=True)
    av = GENTE["heroe"][0]; a = cargar(glob.glob(f"{RB}/Assets/Avatars/*/{av}/Export/{av}.fbx")[0])
    ma = GIRO @ a.matrix_world; a.animation_data_clear(); a.matrix_world = Matrix(); a.data.transform(ma); a.name = "Esqueleto"
    for o in list(bpy.data.objects):
        if o != a: bpy.data.objects.remove(o)
    bpy.context.view_layer.objects.active = a; bpy.ops.object.mode_set(mode="EDIT")
    for b in list(a.data.edit_bones):
        if b.name not in HUESOS: a.data.edit_bones.remove(b)
    bpy.ops.object.mode_set(mode="OBJECT"); bpy.context.scene.render.fps = 30
    a.animation_data_create()
    for clip, filas in datos.items():
        N = len(filas) - 1; p0, p1 = filas[0][HUESOS[0]][1], filas[-1][HUESOS[0]][1]
        d = p1 - p0; print("CLIP", clip, "dur", round(N / 30, 2), "vel", round(math.hypot(d.x, d.y) / (N / 30), 2), "dir", round(d.x, 2), round(d.y, 2), "cadera", round(sum(f[HUESOS[0]][1].z for f in filas) / len(filas), 3))
        centro = sum((f[HUESOS[0]][1] - d * (i / N) for i, f in enumerate(filas)), Vector()) / len(filas)
        act = bpy.data.actions.new(clip); a.animation_data.action = act
        previo = {}
        for i, f in enumerate(filas):
            for h in HUESOS:
                pb = a.pose.bones[h]; pb.rotation_mode = "QUATERNION"; par = pb.parent
                rl = rot(pb.bone.matrix_local) if not par else rot(par.bone.matrix_local).inverted() @ rot(pb.bone.matrix_local)
                q = rl.inverted() @ (f[h][0] if not par else f[par.name][0].inverted() @ f[h][0])
                if h in previo and previo[h].dot(q) < 0: q.negate()
                previo[h] = q.copy(); pb.rotation_quaternion = q; pb.keyframe_insert("rotation_quaternion", frame=i)
                if not par:
                    c = f[h][1] - d * (i / N); c = Vector((c.x - centro.x, c.y - centro.y, c.z))
                    pb.location = pb.bone.matrix_local.to_3x3().inverted() @ (c - pb.bone.head_local); pb.keyframe_insert("location", frame=i)
        t = a.animation_data.nla_tracks.new(); t.name = clip; s = t.strips.new(clip, 0, act); s.name = clip; a.animation_data.action = None
    bpy.ops.export_scene.gltf(filepath=f"{SAL}/animaciones.glb", export_animations=True, export_animation_mode="NLA_TRACKS", export_force_sampling=False, export_def_bones=False)
    print("OK animaciones", "cadera ref", round(a.data.bones[HUESOS[0]].head_local.z, 3))


os.makedirs(SAL, exist_ok=True)
que = sys.argv[3:] or list(GENTE) + ["animaciones"]
D = manos(RB) if any(q in GENTE for q in que) else {}
for q in que: animaciones() if q == "animaciones" else persona(q, D) if q in GENTE else None
for q, cuerpo in MISMO.items():
    if q in que or cuerpo in que: mismo_hombre(q, cuerpo)
