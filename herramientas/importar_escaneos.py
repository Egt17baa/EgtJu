# SPDX-License-Identifier: AGPL-3.0-or-later
"""Prepara para el juego texturas, cielos y objetos de Poly Haven (CC0) y lo horneado por hornear_escaneos.py.

Uso: python importar_escaneos.py <descargas> <horneado> juego [texturas|atlas|objetos|herramientas|cielos]...
"""
import sys, os, glob, json, math, shutil
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
PH, HOR, J = sys.argv[1:4]; QUE = [q for q in sys.argv[4:] if "=" not in q] or ["texturas", "atlas", "follaje", "clima", "objetos", "herramientas", "cielos"]
T = J + "/texturas"
SOLO = sys.argv[5].split("=")[1].split(",") if len(sys.argv) > 5 and sys.argv[5].startswith("solo=") else None
# nombre en el juego: (Poly Haven, metros que cubre)
DOS_K = ("asfalto", "losa", "ladrillo", "ladrillo2", "revoco", "hormigon", "asfalto2")     # lo que se ve de cerca, a 2048
FOTOS = {"roca": ("cliff_side", 4.5), "hojarasca": ("forrest_ground_01", 2.0), "cantos": ("dry_river_pebbles", 2.0), "asfalto": ("asphalt_04", 4.04), "losa": ("concrete_pavement", 1.8), "ladrillo": ("red_brick_03", 1.0), "ladrillo2": ("factory_brick", 1.5), "revoco": ("painted_plaster_wall", 2.0), "hormigon": ("concrete_wall_008", 2.71),
         "hierba": ("leafy_grass", 2.0), "tierra": ("brown_mud_02", 1.3), "corteza": ("bark_brown_02", 1.0), "teja": ("clay_roof_tiles_02", 2.5), "madera": ("wood_planks", 1.5), "chapa": ("box_profile_metal_sheet", 2.0), "azotea": ("concrete_floor_worn_001", 3.0), "arena": ("sand_01", 1.5), "tarima": ("wood_floor", 1.7), "baldosa": ("floor_tiles_06", 3.0)}


def texturas():
    medias = {}
    for n, (p, m) in FOTOS.items():
        if SOLO and n not in SOLO: continue
        fuente = f"{PH}/../2k/{p}" if n in DOS_K else f"{PH}/{p}"
        a = Image.open(f"{fuente}/Diffuse.jpg").convert("RGB"); a.save(f"{T}/{n}_c.jpg", quality=90)
        Image.open(f"{fuente}/nor_gl.jpg").convert("RGB").save(f"{T}/{n}_n.jpg", quality=92)
        r = Image.open(f"{PH}/{p}/Rough.jpg").convert("L").resize((512, 512)); f = f"{PH}/{p}/AO.jpg"
        ao = Image.open(f).convert("L").resize((512, 512)) if os.path.exists(f) else Image.new("L", (512, 512), 255)
        Image.merge("RGB", (ao, r, Image.new("L", (512, 512), 0))).save(f"{T}/{n}_r.jpg", quality=90)
        x = np.asarray(a.resize((256, 256)), float) / 255; medias[n] = [round(float(v), 3) for v in x.mean((0, 1))] + [m]
    print("MEDIAS", json.dumps(medias))


def atlas():
    """8 celdas de 512: color con alfa 0 donde hay vidrio, y su relieve."""
    C = Image.new("RGBA", (2048, 1024), (20, 20, 22, 255)); N = Image.new("RGB", (2048, 1024), (128, 128, 255))
    for i, n in enumerate(("ventana_a", "ventana_b", "ventana_c", "puerta")):
        c = Image.open(f"{HOR}/bruto/{n}_c.png").convert("RGBA"); r = Image.open(f"{HOR}/bruto/{n}_n.png").convert("RGBA"); k = c.getchannel("A").point(lambda v: 255 if v > 128 else 0)
        col = np.asarray(k).any(0); x0 = int(col.argmax()); hueco = np.flatnonzero(~col[x0:]); x1 = x0 + int(hueco[0]) if len(hueco) else len(col)   # solo la primera pieza
        k = k.crop((x0, 0, x1, k.height)).getbbox(); k = (k[0] + x0, k[1], k[2] + x0, k[3])
        a = np.asarray(c.crop(k).resize((512, 512), Image.LANCZOS)).copy(); vid = (a[..., 2] > 150) & (a[..., 0] < 90); fuera = a[..., 3] < 200
        a[..., 3] = np.where(vid, 0, 255); a[fuera] = (24, 25, 24, 255); a[vid, :3] = (24, 25, 24)
        C.paste(Image.fromarray(a, "RGBA"), (i * 512, 0)); b = Image.new("RGB", r.size, (128, 128, 255)); b.paste(r, (0, 0), r); N.paste(b.crop(k).resize((512, 512), Image.LANCZOS), (i * 512, 0))

    def marco(col, barras, tono):
        """Carpintería metálica: barras = rectángulos en 0..1; el relieve sale de la altura."""
        h = Image.new("L", (512, 512), 0); d = ImageDraw.Draw(h)
        for x0, y0, x1, y1 in barras: d.rectangle([x0 * 512, y0 * 512, x1 * 512 - 1, y1 * 512 - 1], fill=255)
        a = np.zeros((512, 512, 4), "u1"); q = np.asarray(h) > 0; ruido = np.random.default_rng(1).normal(0, 3, (512, 512)); a[..., :3] = np.clip(np.array(tono)[None, None] + ruido[..., None], 0, 255); a[..., 3] = np.where(q, 255, 0)
        s = np.asarray(h.filter(ImageFilter.GaussianBlur(2.5)), float) / 255; gy, gx = np.gradient(s); n = np.dstack((-gx * 9, gy * 9, np.ones_like(s))); n /= np.linalg.norm(n, axis=2, keepdims=True)
        x, y = col * 512, 512; C.paste(Image.fromarray(a, "RGBA"), (x, y)); N.paste(Image.fromarray(((n * .5 + .5) * 255).astype("u1"), "RGB"), (x, y))
    b = .02
    marco(0, [(0, 0, 1, b), (0, 1 - b, 1, 1), (0, 0, b, 1), (1 - b, 0, 1, 1), (.49, 0, .51, 1), (0, .72, 1, .735)], (62, 64, 68))
    marco(1, [(0, 0, 1, .03), (0, .88, 1, 1), (0, 0, .018, 1), (.982, 0, 1, 1), (.325, 0, .337, 1), (.663, 0, .675, 1), (0, .2, 1, .215)], (30, 30, 32))
    marco(2, [(0, 0, 1, .05), (0, .95, 1, 1), (0, 0, .05, 1), (.95, 0, 1, 1), (.475, 0, .525, 1)], (176, 174, 168))
    marco(3, [(0, 0, 1, 1)], (96, 98, 100))
    # cierre metálico: lamas horizontales
    y = np.arange(512); o = np.sin(y / 512 * 2 * math.pi * 26); n = np.dstack((np.zeros((512, 512)), np.repeat(np.cos(y / 512 * 2 * math.pi * 26)[:, None], 512, 1) * .6, np.ones((512, 512)))); n /= np.linalg.norm(n, axis=2, keepdims=True)
    N.paste(Image.fromarray(((n * .5 + .5) * 255).astype("u1"), "RGB"), (1536, 512)); sucio = np.random.default_rng(2).normal(0, 1, (16, 16)); sucio = np.asarray(Image.fromarray(sucio).resize((512, 512), Image.BICUBIC))
    v = np.clip(104 + 10 * o[:, None] + sucio * 8, 0, 255); C.paste(Image.fromarray(np.dstack((v, v, v * 1.02, np.full_like(v, 255))).clip(0, 255).astype("u1"), "RGBA"), (1536, 512))
    C.save(f"{T}/ventanas_c.png"); N.save(f"{T}/ventanas_n.png")


def follaje():
    """Cuatro ramilletes en una hoja de 1024; el borde transparente lleva el verde medio para que no haya halos."""
    F = Image.new("RGBA", (1024, 1024))
    for i in range(4): F.paste(Image.open(f"{HOR}/bruto/racimo_{i}.png").convert("RGBA").resize((512, 512), Image.LANCZOS), (i % 2 * 512, 512 - i // 2 * 512))
    a = np.asarray(F).astype(float); m = a[..., 3] > 100; med = a[m][:, :3].mean(0); a[~m] = (*med, 0)
    Image.fromarray(a.astype("u1"), "RGBA").save(f"{T}/follaje_c.png"); print("OK atlas; verde medio", med)


def clima():
    """Cielo cubierto, calzada agrietada y corteza del árbol, tal como vienen."""
    shutil.copy(f"{PH}/overcast_soil/overcast_soil.hdr", f"{T}/cielo_nublado.hdr")
    for a, b in (("Diffuse", "c"), ("nor_gl", "n")): shutil.copy(f"{PH}/../2k/road_damaged_clean/{a}.jpg", f"{T}/asfalto2_{b}.jpg")
    for a, b in (("diff", "c"), ("nor_gl", "n")): shutil.copy(f"{PH}/tree_small_02/textures/tree_small_02_{a}_1k.jpg", f"{T}/tronco_{b}.jpg")


OBJ = {"hidrante": ("fire_hydrant", 1400), "papelera": ("metal_trash_can", 900), "armario": ("utility_box_02", 700), "basura": ("trashbag", 500), "alcantarilla": ("water_manhole_cover", 300),
       "banco": ("painted_wooden_bench", 630), "terraza": ("outdoor_table_chair_set_01", 3600), "jardinera": ("planter_box_02", 1400), "barrera": ("concrete_road_barrier_02", 900), "pizarra": ("standing_chalkboard_01", 1200),
       "carton": ("cardboard_box_01", 700), "fruta": ("plastic_crate_02", 1200),
       # comercios, pisos y mar
       "estante": ("steel_frame_shelves_01", 900), "expositor": ("wooden_display_shelves_01", 1100), "caja_cobro": ("CashRegister_01", 2200), "taburete": ("bar_chair_round_01", 900), "mesa": ("round_wooden_table_01", 800), "silla": ("dining_chair_02", 900),
       "sofa": ("sofa_02", 2200), "tele": ("television_02", 700), "mesita": ("modern_coffee_table_01", 500), "maceta": ("potted_plant_04", 3500), "butaca": ("modern_arm_chair_01", 1800), "libreria": ("wooden_bookshelf_worn", 900),
       "latas": ("russian_food_cans_01", 1800), "botellas": ("wine_bottles_01", 1600), "cafetera": ("CoffeeCart_01", 5000), "cofre_taller": ("metal_tool_chest", 2200), "cuadro_pared": ("hanging_picture_frame_01", 300), "conservas": ("long_life_food", 1200),
       "merendero": ("wooden_picnic_table", 900), "lampara": ("hanging_industrial_lamp", 1000), "lampara_casa": ("modern_ceiling_lamp_01", 1200), "salvavidas": ("lifebuoy", 900), "chaleco": ("life_jacket", 1600), "boya": ("ocean_buoy", 1600),
       "rocas": ("coast_rocks_01", 2600), "tronco_caido": ("dead_tree_trunk", 900), "prismaticos": ("vintage_binocular", 1600)}
ESCALA = {"estante": .1, "rocas": .16}     # estos vienen a otra escala


def objetos():
    import bpy
    from mathutils import Matrix
    for n, (p, caras) in OBJ.items():
        if SOLO and n not in SOLO: continue
        bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=f"{PH}/{p}/{p}.gltf")
        o = [x for x in bpy.data.objects if x.type == "MESH"]; print(p, [(x.name, len(x.data.polygons), [round(v, 2) for v in x.dimensions]) for x in o], [m.name for m in bpy.data.materials])
        if n in ("papelera", "hidrante"): o = o[:1] if n == "hidrante" else [max(o, key=lambda x: x.dimensions.z)]
        bpy.ops.object.select_all(action="DESELECT")
        for x in o: x.select_set(True)
        bpy.context.view_layer.objects.active = o[0]
        if len(o) > 1: bpy.ops.object.join()
        o = o[0]; o.data.transform(o.matrix_world); o.parent = None; o.matrix_world = Matrix(); o.name = n
        if n in ESCALA: o.data.transform(Matrix.Scale(ESCALA[n], 4))
        t = len(o.data.polygons); m = o.modifiers.new("d", "DECIMATE"); m.ratio = min(1, caras / t); bpy.ops.object.modifier_apply(modifier="d")
        v = [q.co for q in o.data.vertices]; cx, cy = (min(q.x for q in v) + max(q.x for q in v)) / 2, (min(q.y for q in v) + max(q.y for q in v)) / 2; o.data.transform(Matrix.Translation((-cx, -cy, -min(q.z for q in v))))
        for s in o.material_slots:
            im = {k: next((x.image for x in s.material.node_tree.nodes if x.type == "TEX_IMAGE" and k in x.image.name), None) for k in ("diff", "nor", "arm")}; nom = "ph_" + s.material.name.split(".")[0]
            for k, f in (("diff", "c"), ("nor", "n"), ("arm", "r")):
                if im[k]: Image.open(bpy.path.abspath(im[k].filepath)).convert("RGB").resize((512, 512), Image.LANCZOS).save(f"{T}/{nom}_{f}.jpg", quality=88)
            s.material.name = nom
        bpy.ops.object.select_all(action="DESELECT"); o.select_set(True)
        bpy.ops.export_scene.gltf(filepath=f"{J}/modelos/{n}.glb", export_image_format="NONE", use_selection=True, export_animations=False); print("OK", n, len(o.data.polygons), [round(x, 2) for x in o.dimensions])


# nombre: (Poly Haven, caras, eje de la punta, punto de agarre en metros a lo largo de ese eje). En el juego la punta queda hacia +Y y la mano en el origen.
UTIL = {"pala": ("rusted_spade_01", 3200, "-z", -.58), "cizallas": ("bolt_cutters_01", 2200, "z", -.41), "palanca": ("crowbar_01", 1100, "-z", -.17), "alicates": ("pliers", 1700, "z", -.075),
        "paletin": ("trowel_01", 1700, "-y", -.085), "llave": ("pipe_wrench", 2400, "z", -.13), "linterna": ("small_plastic_torch", 2400, "-y", -.02), "destornillador": ("screwdriver", 1100, "z", -.03),
        "mechero": ("vintage_lighter", 1800, "z", -.005), "portapapeles": ("clipboard", 1500, "z", 0), "cuadro": ("power_box_01", 6000, "z", 0), "cemento": ("cement_bag", 800, "z", 0)}
def herramientas():
    import bpy, bmesh
    from mathutils import Matrix
    for n, (p, caras, eje, mano) in UTIL.items():
        if SOLO and n not in SOLO: continue
        bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=f"{PH}/{p}/{p}.gltf")
        o = [x for x in bpy.data.objects if x.type == "MESH"]
        for x in o: x.data.transform(x.matrix_world); x.parent = None; x.matrix_world = Matrix()
        if n == "cizallas":    # cada brazo es un grupo de piezas sueltas
            bpy.context.view_layer.objects.active = o[0]; o[0].select_set(True); bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.mesh.remove_doubles(threshold=1e-5); bpy.ops.mesh.separate(type="LOOSE"); bpy.ops.object.mode_set(mode="OBJECT")
            o = [x for x in bpy.data.objects if x.type == "MESH"]
            lado = lambda x: "A" if sum(v.co.x * (v.co.z < 0) * abs(v.co.z) + v.co.x * 1e-3 for v in x.data.vertices) < 0 else "B"
            grupos = {"A": [x for x in o if lado(x) == "A"], "B": [x for x in o if lado(x) == "B"]}; print({k: [(len(x.data.polygons), round(min(v.co.z for v in x.data.vertices), 2), round(max(v.co.z for v in x.data.vertices), 2)) for x in g] for k, g in grupos.items()})
        elif n == "alicates": grupos = {"A": [x for x in o if not x.name.endswith("_b")], "B": [x for x in o if x.name.endswith("_b")]}
        elif n == "cuadro": grupos = {"Caja": [x for x in o if "door" not in x.name], "Puerta": [x for x in o if "door" in x.name]}
        else: grupos = {n: o}
        giro = {"z": Matrix(), "-z": Matrix.Rotation(math.pi, 4, "X"), "-y": Matrix.Rotation(-math.pi / 2, 4, "X")}[eje]; total = sum(len(x.data.polygons) for x in o); partes = []
        for k, g in grupos.items():
            bpy.ops.object.select_all(action="DESELECT")
            for x in g: x.select_set(True)
            bpy.context.view_layer.objects.active = g[0]
            if len(g) > 1: bpy.ops.object.join()
            x = g[0]; x.name = k; m = x.modifiers.new("d", "DECIMATE"); m.ratio = min(1, caras / total); bpy.ops.object.modifier_apply(modifier="d"); x.data.transform(Matrix.Translation((0, 0, -mano)) @ giro); partes.append(x)
        for s in {s.material.name: s for x in partes for s in x.material_slots}.values():
            if "glass" in s.material.name: s.material.name = "cristal"; continue
            im = {k: next((x.image for x in s.material.node_tree.nodes if x.type == "TEX_IMAGE" and k in x.image.name), None) for k in ("diff", "nor", "arm")}; nom = "ph_" + s.material.name.split(".")[0]; lado = 1024 if n in ("pala", "cuadro") else 512
            for k, f in (("diff", "c"), ("nor", "n"), ("arm", "r")):
                if im[k]: Image.open(bpy.path.abspath(im[k].filepath)).convert("RGB").resize((lado, lado), Image.LANCZOS).save(f"{T}/{nom}_{f}.jpg", quality=88)
            s.material.name = nom
        bpy.ops.object.select_all(action="DESELECT")
        for x in partes: x.select_set(True)
        v = [q.co for x in partes for q in x.data.vertices]
        bpy.ops.export_scene.gltf(filepath=f"{J}/modelos/{n}.glb", export_image_format="NONE", use_selection=True, export_animations=False); print("OK", n, sum(len(x.data.polygons) for x in partes), [round(min(q[i] for q in v), 3) for i in range(3)], [round(max(q[i] for q in v), 3) for i in range(3)], [m.name for m in bpy.data.materials])


def cielos():
    for n, p in (("dia", "kloofendal_48d_partly_cloudy_puresky"), ("noche", "qwantani_night_puresky"), ("ocaso", "qwantani_sunset_puresky")):
        f = f"{PH}/{p}/{p}.hdr"; shutil.copy(f, f"{T}/cielo_{n}.hdr")
        d = open(f, "rb").read(); i = d.index(b"\n\n") + 2; k = d.index(b"\n", i); h, w = int(d[i:k].split()[1]), int(d[i:k].split()[3]); b = np.frombuffer(d, "u1", offset=k + 1); q = 0; im = np.empty((h, w, 4), "u1")
        for y in range(h):   # RLE por canales
            q += 4
            for c in range(4):
                x = 0
                while x < w:
                    r = int(b[q]); q += 1
                    if r > 128: im[y, x:x + r - 128, c] = b[q]; q += 1; x += r - 128
                    else: im[y, x:x + r, c] = b[q:q + r]; q += r; x += r
        L = im[..., :3].mean(2) * 2.0 ** (im[..., 3].astype(float) - 136); y, x = np.unravel_index(L[: h // 2].argmax(), L[: h // 2].shape); print("CIELO", n, w, h, "sol u,v", round(x / w, 4), round(y / h, 4), "altura", round(90 - 180 * y / h, 1), "max", round(L.max(), 1), "media arriba", round(L[: h // 2].mean(), 4), "abajo", round(L[h // 2:].mean(), 4))


for q in QUE: globals()[q]()
