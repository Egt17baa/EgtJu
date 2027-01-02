# SPDX-License-Identifier: AGPL-3.0-or-later
"""Saca de los guiones todas las frases habladas y escribe juego/voces/guion.json.
Cada entrada: archivo, personaje, texto tal como sale en pantalla y texto que se locuta (con indicaciones de tono).
Uso: python guion_voces.py [--lotes]   (--lotes imprime las frases agrupadas por voz, en orden)"""
import glob, hashlib, json, re, sys
R = __file__.rsplit("/herramientas", 1)[0] if "/herramientas" in __file__ else "."
CARA = r'"((?:[^"\\]|\\.)*)"'
VOCES = {  # personaje -> (identificador, voz de ElevenLabs, voice_id)
    "Tú": ("tu", "Martin Osborne", "z3kTTwYbQrmL7ckdGcJi"),
    "Marcos": ("marcos", "Ricky", "yv3vt90rgveHul7WsJb3"),
    "": ("narrador", "Antonio López", "Mp0FxvmcFw5jcgtdbXmd"),
    "Comisario Salcedo": ("salcedo", "Gaspar", "nMvZRihyU408YNgNXHuX"),
    "Inspectora Duarte": ("duarte", "Inmaculada", "KJks7FFRbBYP1Sb4Ojf9"),
    "Sargento Rivas": ("rivas", "Jorge", "U62VbhcRtDhKaKU23lzX"),
    "Emisora": ("emisora", "David Portillo", "x4ORmg0HwHDM7jXXhkff"),
    "Jueza": ("jueza", "Montserrat", "dubKHhgsG7CuDP2q9AE9"),
    "Fiscal": ("fiscal", "David Portillo", "x4ORmg0HwHDM7jXXhkff"),
    "Policía": ("policia", "Jorge", "U62VbhcRtDhKaKU23lzX"),
    "Agente": ("agente", "Manu", "mIZ8msGi8zg48xzxIiiA"),
    "Guardia": ("guardia", "Anselmo", "9ZO1spxvhrxOOrY16KSJ"),
    "Noticias": ("noticias", "Juanjo", "xDBQcgkcIkVTnR4ef6Cy"),
    "Médica": ("medica", "Itziar", "EYsgjI5J4tfkfjtgnlrF"),
    "Tendera": ("tendera", "Engracia", "CAUZuxZlJAKTgeXNvW7T"),
    "Vecina": ("vecina", "Fuensanta", "9IHug8Bl51zNAM8JEBJI"),
    "Ladrón": ("ladron", "Daniel", "KU1CYCFsZtASTp1xujHS"),
    "Estudiante": ("estudiante", "Diego", "QsTDFJEiyr4lxTvPVk8E"),
    "Conductor": ("conductor", "Toribio", "iQXWnPwmu2KxbSS9c8R6"),
    "Anciano": ("anciano", "Alejandro", "BsKnJiNFINLoFHTDzR0f"),
    "Vega": ("vega", "Carola", "MRt19tD6rMokUrV2rr6Z"),
    "Leo": ("leo", "Mateo", "oxlXwH38Wog7guFTiUVS"),
    "Amparo": ("amparo", "Elena", "RTuKyXJgRGAQSx8Qz8Mf"),
    "Remedios": ("remedios", "Montserrat", "dubKHhgsG7CuDP2q9AE9"),
    "Nico": ("nico", "Samuel Martí", "p0BtqOowRRDL0yZSA8ki"),
    "Gálvez": ("galvez", "Johnny", "HMCmDsbKeaSZp5LMOYKR"),
    "Sole": ("sole", "Estela", "iuYybvSfclFoJ9ab2Im6"),
    "Irina": ("irina", "Almudena", "yCLssSosdMTxyB24Ts1n"),
    "Dana": ("dana", "Candela", "lK0ONLTrmcFYJ2Of0rej"),
    "Portera": ("portera", "Alicia", "gJRiPFmdtnzy8AZHi9ZF"),
    "Panadera": ("panadera", "Mónica", "tMIUJmi6IZdUQ0uSyjWu"),
    "Becario": ("becario", "Ivan", "tiLLtV9wMMOH9veLVjTi"),
    "Taxista": ("taxista", "Santino Oseina", "uC6hqNAXd5MFykznIdPu"),
    "Megafonía": ("megafonia", "Vera", "tDswH7a7ZrRe2vorUfDe"),
    "Azafata": ("azafata", "Laura", "tDswH7a7ZrRe2vorUfDe"),
    "Piloto": ("piloto", "Pablo", "f87TLULJcj26JlZe4ovm"),
    "Turista": ("turista", "Pepe Joker", "VS8EG6AwAt596OVil44L"),
    "Guardabosques": ("guardabosques", "Gabriel Jiménez", "0ax9MLYGdJqDICkrcrJ0"),
    "Músico": ("musico", "Gerard", "HKmS7A8aSPcIanvSuj1q"),
    "Pasajero": ("pasajero", "la del piloto, sin filtro de radio", "f87TLULJcj26JlZe4ovm"),
}
ALIAS = {"Tendero": "Conductor", "Salcedo": "Comisario Salcedo", "Herido": "Agente", "Quiosquero": "Guardia", "Radio": "Noticias", "Patrullera": "Médica", "Testigo": "Agente", "Instructora": "Sole", "Pescador": "Anciano", "Doña Pilar": "Amparo"}
TONO = [
    ("No ha pasado nada, agente", "nervous, lying"), ("Veintiséis años", "tired"), ("Le he dicho que nadie", "whispers, tense"), ("La escoba está", "softly, then whispers"), ("Eso mismo me dijo", "bitterly"), ("Siéntese, que hoy", "warmly"),
    ("A mi sobrino lo tienen", "bitterly"), ("Nico ha vuelto", "softly"), ("Ese hombre ha mandado", "tired, scared"), ("Han matado a Gálvez. Ya", "uneasy"), ("Han matado a Gálvez y", "bitterly"), ("Pase, hombre", "happy"), ("Lo ha arreglado un", "moved"),
    ("Cerrado. A mi", "bitterly"), ("Y el que se lo", "coldly"), ("Se les escapó. Lo", "angry"), ("Duermo aquí", "determined"), ("¡Vale, no corro", "breathless, scared"), ("No he hecho nada. Bueno", "nervous, rambling"), ("Le debo tres mil", "ashamed"),
    ("Dígale a mi tía", "sad"), ("¿En serio? No", "incredulous, nervous"), ("Le entrego el sobre", "whispers, scared"), ("¡No me haga nada", "terrified"), ("Gálvez sabe que", "scared"), ("Falta un sobre, Nico", "calm, threatening"), ("¿Por unos sobres", "smug, calm"),
    ("Viene los viernes", "whispers"), ("A mí también me cobra", "bitterly"), ("Tengo la matrícula", "nervous, proud"), ("El que recoge los", "sad"), ("Manda a un crío", "angry"), ("No le grite", "softly"), ("¿Me he caído", "confused, embarrassed"), ("Catorce horas", "weak, joking"),
    ("Tres noches sin", "weak"), ("Ha sido el calor", "embarrassed"), ("¡Mi cartera", "surprised, moved"), ("¿Y está todo", "suspicious, then embarrassed"), ("Ya la daba por", "relieved"), ("Un policía que devuelve", "amused"), ("Vale, tenga. Si", "breathless, annoyed"),
    ("Vega, del Diario", "tired, wry"), ("Podría ser usted, mire", "playful, then suspicious"), ("Alivio. Vaya", "surprised"), ("¿En serio? Pensé", "surprised"), ("Ese estafador", "excited"), ("La gente que no tiene", "suspicious"), ("Debería. Qué", "suspicious"), ("He hablado con Duarte", "coldly"), ("Mañana, entonces", "coldly"),
    ("¡Eh, eh, que no", "nervous, fast"), ("¿Me va a detener", "defiant"), ("Usted otra vez. Oiga", "whispers"), ("Me puse una capucha", "in pain, joking"), ("Tres costillas", "in pain"), ("He pintado otra", "proud, shy"), ("¿Trabajar? ¿Trab", "horrified, joking"), ("Ya. Tranquilo. Eso", "hurt"),
    ("Era mi piso", "sad"), ("Lo han matado. Me", "softly"), ("¿Sabe qué pasa ahora", "bitterly"), ("Me han devuelto", "happy"), ("Le he hecho rosq", "warmly"), ("Me voy con mi hija", "sad"), ("Usted quiso ayud", "softly"), ("¿Encargarse cómo", "worried"), ("¿A la prensa? ¿Con", "excited"),
    ("Otro muerto. Esta", "whispers"), ("Han matado a uno", "whispers"), ("Falta uno del", "worried"), ("Un policía le lev", "angry"), ("Hablan bien de un", "amused"), ("Le pegaron a uno de aquí", "angry"), ("Ese de la capucha ya", "nervous"), ("Un encapuchado atacó", "worried"),
    ("Están robando", "urgent"), ("Lancha negra", "urgent"), ("Un ladrón de pisos", "urgent"), ("Una avioneta ha", "urgent"), ("¡No se acerque", "panicked"), ("Cuatro plantas", "breathless"), ("¡Vale! ¡Paro", "nervous"), ("¡Aquí! ¡Aqu", "shouting"), ("¿Yo? Yo est", "annoyed"),
     # comienzo de la frase -> indicación
    ("Despegar es", "warmly"), ("Un escalador her", "urgent"), ("Un hombre buscado", "urgent"), ("Llevo seis horas", "breathless"), ("Cuatro minutos. Me", "breathless"), ("Negocios. Solo", "nervous"), ("El escalador est", "annoyed"),
    ("Tú no vienes", "suspicious"), ("Otra vez tú. Ya", "amused"), ("Cansada. Est", "tired"), ("La policía viene", "bitterly"), ("Nadie había", "softly"), ("A ese lo", "whispers"), ("Desde esta esq", "whispers"),
    ("Esto no va con", "threatening"), ("¿Y tú qué mir", "drunk, angry"), ("¿Última? ¡V", "drunk, shouting"), ("Me han echado", "sad"), ("Creía que", "breathless"), ("He tragado", "breathless"), ("Me resbal", "embarrassed"),
    ("¡Me ha pegado", "shocked"), ("¡Ay! ¡Soc", "screaming"), ("¡Pero qué haces", "shocked"), ("¡Mi cara", "in pain"), ("¿A mí? Yo", "angry"), ("Ven aquí", "angry"), ("¿Quieres bron", "angry"), ("Te has equiv", "threatening"),
    ("Vale, vale. Ya", "breathless"), ("Déjeme en", "crying"), ("¡Para! Me", "panicked"), ("Suficiente", "breathless"), ("Ay, la cab", "groaning"), ("¿Dónde estoy", "confused"), ("Estás enf", "angry"), ("Me acordar", "threatening"),
    ("¡Que se mat", "shouting"), ("¡Basta ya", "shouting"), ("¡Dale! No", "excited"), ("Se sienta siem", "whispers"),
    ("Buenos días, comp", "warmly"), ("Otro caso anoche", "tired"), ("Ya. Perdona", "sighs"), ("...Vale", "cautiously"),
    ("Te ha visto", "suspicious"), ("Los he llamado yo", "sad"), ("Marcos...", "whispers"), ("Encontré la capucha", "sad"),
    ("Tú sabes a qui", "angry"), ("Y sé que ya no", "sad"), ("Quitadle la placa", "coldly"), ("Díselo", "trembling voice"),
    ("...Apague", "softly"), ("Creo que llevo", "sad"), ("¡No disparen", "panicked"), ("No me deje morir", "breathless"),
    ("Dos minutos", "relieved"), ("Ha perdido mucha", "serious"), ("Gracias, agente", "relieved"), ("Hoy, tráfico", "annoyed"),
    ("¡Vale, vale", "breathless"), ("Vi a alguien", "nervous"), ("¿El Justiciero", "mischievously"), ("Se movía como", "nervous"),
    ("¡Eh! ¿Qué", "surprised"), ("¡Quieto", "shouting"), ("¡Preso fuera", "shouting"), ("¿Adónde vas", "mocking"),
    ("Otra vez tú", "mocking"), ("¿Tú? Estabas", "terrified"), ("Yo solo te puse", "nervous"), ("Puedo hacer que", "cautiously"),
    ("Sabía que serías", "tired"), ("No te llamé ases", "sad"), ("Que ellos nunca", "coldly"), ("Y usted sí", "coldly"),
    ("Anoche pasé", "curious"), ("Te llamé tres", "suspicious"), ("Traes barro", "curious"), ("El asesino conoce", "serious"),
    ("Salcedo pide", "cautiously"), ("Atraco en curso", "urgent"), ("Tirón en", "urgent"), ("Hombre herido", "urgent"), ("A todas las un", "urgent"),
    ("Antes me ha emp", "annoyed"), ("Usted casi me", "annoyed"), ("¿Ahora pregunta", "annoyed"), ("Primero me emp", "annoyed"), ("Hay un hombre que pasa", "whispers"), ("Uno viene a comprar", "whispers"), ("Apunto matr", "whispers"), ("Anoche llev", "whispers"),
    ("Mi madre dec", "thoughtful"), ("El último le", "sighs"), ("Si acierta", "thoughtful"), ("Lo llaman just", "scoffs"), ("No me gusta o", "suspicious"), ("Oiga, eso suena", "suspicious"), ("Eso es justo lo", "suspicious"), ("¿Hola", "curious"),
    ("No digas esas", "whispers"), ("Calla, calla", "whispers"), ("¡Oiga! ¿Es", "annoyed"), ("¡Cuidado, h", "annoyed"), ("¡Eh! Que", "annoyed"), ("¿Qué prisa", "annoyed"), ("¿Cómo ha sab", "breathless"), ("Salta la al", "urgent"), ("Dos hombres a p", "urgent"), ("Humo en un", "urgent"),
    ("¡Me ha ray", "shouting"), ("¡Que ya est", "shouting"), ("Abajo. A la", "embarrassed"), ("Mi hija est", "annoyed"), ("Todo en regla", "nervous"), ("Han abierto", "annoyed"), ("Llamó usted", "relieved"), ("Han tragado", "serious"), ("Una nariz", "annoyed"), ("Dos cuerpos en", "coldly"), ("Dos tumbas", "coldly"),
    ("Un cadáver en", "urgent"), ("Hombre armado con", "urgent"), ("Choque entre", "urgent"), ("Buscamos a un", "urgent"), ("Mochila aband", "urgent"),
    ("Explosión contr", "relieved"), ("Treinta y ocho", "coldly"), ("En las fotos", "suspicious"), ("Un robo, ent", "tired"), ("¡Ni un paso", "shouting"),
    ("Solo quería que", "crying"), ("Iba a cincuenta", "breathless"), ("¿Es usted mi", "confused"), ("Tiene usted buena", "warmly"), ("Ese hombre decl", "serious"),
    ("No se separe", "nervous"), ("Gracias. Si todos", "relieved"), ("Está vivo, pero", "serious"), ("Dicen que es uno", "whispers"), ("Mi hijo ya no", "worried"),
    ("¡Ay, Dios", "screaming"), ("¡Policía!", "screaming"), ("¡Corre, corre", "panicked"), ("¡Socorro", "shouting"), ("¿Policía?", "panicked"),
    ("Hay un hombre en", "trembling voice"), ("Oiga, manden", "panicked"), ("¿Emergencias?", "nervous"), ("No diré nada", "terrified"), ("Tengo nietos", "crying"),
    ("Vale, vale", "terrified"), ("Tranquilo. Ya", "nervous"), ("¡Que me mata", "shouting"), ("¡Animal", "angry"), ("¡Eh! ¡Casi", "angry"), ("¡Mira por", "angry"),
    ("¿Quién anda", "suspicious"), ("He oído algo", "suspicious"), ("¡Se escapa", "shouting"), ("¡Eh, tú", "shouting"), ("¡Va hacia", "shouting"),
    ("Lo he perdido", "breathless"), ("¡Aquí hay un cu", "shouting"), ("Dios... Central", "shocked"), ("¡Un cuerpo", "shouting"),
]


def clave(quien, texto):
    return hashlib.md5((quien + "|" + texto).encode()).hexdigest()[:10]


def leer(n):
    return open(f"{R}/juego/scripts/{n}.gd").read()


frases = []
def pon(q, t):
    t = t.replace("\\n", "\n")
    if (q, t) not in frases:
        frases.append((q, t))


personajes = set(VOCES) | set(ALIAS)
for n in ("dia", "servicios_fuera", "noche", "escena", "prision", "venganza", "granja", "vecinos", "director", "npc", "interior", "nocturnas", "aeropuerto", "gran_via", "sucesos", "encargos", "cacerias", "terminal", "vuelo_panoramico"):
    for m in re.finditer(r"\[\s*" + CARA + r",\s*" + CARA + r"\s*(?:,\s*(?:true|false))?\]|UI\.decir\(" + CARA + r",\s*" + CARA, leer(n)):
        q, t = (m[1], m[2]) if m[2] is not None else (m[3], m[4])
        if (q in personajes) and "%" not in t and t != "(...)" and t != "clase":
            pon(q, t)
barrios = re.findall(CARA, re.search(r"const BARRIOS := (.*)", leer("ciudad"))[1])
for t in [b + "." for b in barrios] + re.findall(r'_radio\([^"]*"([^"]+)"\)', leer("dia") + leer("servicios_fuera") + leer("gran_via") + leer("encargos")):
    pon("Emisora", t)
for t in ("El Salto.", "Valle del Salto.", "Puente del Estrecho.", "La Marina.", "Paseo del Mar.", "El Faro.", "Parque de la Ribera.", "Aeropuerto de Almudena.", "Playa de Levante.", "Aeroclub.", "La Laguna.", "Granja de los Olmos.", "El Estrecho.", "Mar abierto."):
    pon("Emisora", t)
i = leer("interior")
for t in re.findall(r'UI\.decir\(quien, "([^"]+)"', i) + re.findall(r'"\w+": "([^"]+)"', re.search(r"UI\.decir\(quien, \{(.*?)\}", i, re.S)[1]):
    pon("Tendera", t)
    pon("Tendero", t)
for q, t in re.findall(r'"(Sole|Irina|Dana)": "([^"]+)"', leer("nocturnas")):
    pon(q, t)
for q, l in re.findall(r'"(Sole|Irina|Dana)": \[("[^\n]*?")\]', re.search(r"const HOLA := .*?\n.*?\n.*?\n", leer("nocturnas"), re.S)[0]):
    for t in re.findall(CARA, l):
        pon(q, t)
# la otra mitad de la gente de la calle dice lo mismo con otra voz
otra = dict(re.findall(r'"(\w+)": "(\w+)"', re.search(r"const OTRA_VOZ := (.*)", leer("vecinos"))[1]))
for n, parte in (("vecinos", r"const NOCHE_TEMAS.*?static var"), ("npc", r"const FRASES := \{.*?\n\}")):
    for q, t in re.findall(r"\[" + CARA + ", " + CARA + r"\]", re.search(parte, leer(n), re.S)[0]):
        if q in otra:
            pon(otra[q], t)
for t in ("Buenos días. ¿En qué puedo ayudarle?", "Buenas noches. Ya queda poca gente. ¿Qué necesita?"):
    pon("Azafata", t)
for t in ("Torre, pista a la vista y limpia. Dele las gracias a ese loco de ahí abajo.", "Torre, nos desviamos. Aquí abajo sigue habiendo alguien recogiendo basura."):
    pon("Piloto", t)
for t in re.findall(r'"Emisora", "([^"]*%s[^"]*)"', leer("dia") + leer("servicios_fuera") + leer("encargos")):
    for b in barrios:
        pon("Emisora", t.replace("%s", b))
for t in re.findall(r'\n\t\["([^"]+)", \[', leer("dia")):
    pon("Marcos", t)
for t in re.findall(CARA, re.search(r'UI\.decir\("Instructora", (.* if .*)', leer("aeropuerto"))[1]):
    pon("Instructora", t)
for q in ("Turista", "Estudiante", "Conductor"):      # el del pasaporte falso puede ser cualquiera de los tres
    pon(q, "Me dijeron que nadie lee los papeles. Que solo miran la foto.")
m = re.search(r'UI\.decir\("Tendera" if k == 0 else "Conductor", "([^"]+)" if k == 0 else "([^"]+)"', leer("encargos"))
pon("Tendera", m[1])
pon("Conductor", m[2])
for q, t in re.findall(r'_figurante\("civil", [^\n]*?\), "(Conductor|Músico|Vecina)", "([^"]+)"', leer("encargos")):
    pon(q, t)
for q in ("Vecina", "Conductor"):
    pon(q, "¿Yo? Yo estoy paseando, agente. Mire en mi bolsa si quiere: una toalla y arena.")
pon("", "Despiertas en el hospital. El médico no se explica cómo sigues vivo. Tú tampoco.")
pon("", "Alguien llama a una ambulancia. Un sanitario te quita la capucha antes de que puedas impedirlo.")
pon("", "Convences al agente de que era un error de protocolo. No te cree del todo.")
for t in re.findall(CARA, re.search(r"\[\"Te revuelves.*?\]", leer("noche"))[0]):
    pon("", t)
for t in ("Vidas restantes: 2.", "Vidas restantes: 1."):
    pon("", t)
e = leer("escena")
for t in re.findall(r'"(?:camaras|cuerpo|testigos|compras|coartada|patron)": "([^"]+)"', e):
    pon("", "Meses de doble vida. Turnos de doce horas, noches sin dormir. Y al final, un solo error: %s." % t)
for t in re.findall(r'"\w+": "([^"]+)"', re.search(r"const CATEGORIAS := \{(.*?)\}", leer("juego"), re.S)[1]):
    pon("Fiscal", t + ".")
for t in re.findall(CARA, re.search(r'UI\.decir\("Guardia", \[(.*?)\]\[', leer("prision"))[1]):
    pon("Guardia", t)
for t in re.findall(CARA, re.search(r'UI\.decir\("Tú", (.* if .*)\)', leer("prision"))[1]):
    pon("Tú", t)
for t in re.findall(r'\n\t"(\([^"]+\))"', leer("granja")):
    pon("Tú", t)
f = re.findall(CARA, re.search(r"const FRASES := (.*)", leer("venganza"))[1])
for q, t in zip(("Sargento Rivas", "Inspectora Duarte", "Comisario Salcedo"), f):
    pon(q, t)

guion, lotes = [], {}
for q, t in frases:
    v = VOCES.get(ALIAS.get(q, q))
    dicho = t.replace("\n\n", " ").replace("FINAL MALO: LA LISTA INFINITA", "[long pause] Final malo: la lista infinita.").replace("FINAL BUENO: TIERRA", "[softly] Final bueno: tierra.")
    dicho = dicho.replace("Vidas restantes: 1.", "Vidas restantes: una.").replace("Vidas restantes: 2.", "Vidas restantes: dos.")
    if dicho.startswith("(") and dicho.endswith(")"):
        dicho = "[quietly, thinking to himself] " + dicho[1:-1]
    for ini, tono in TONO:
        if t.startswith(ini):
            dicho = f"[{tono}] " + dicho
            break
    if q == "Herido":
        dicho = dicho.replace("[breathless]", "[breathless] [weak voice]")
    guion.append({"id": clave(q, t), "personaje": q, "voz": v[0], "texto": t, "locucion": dicho})
    lotes.setdefault(v[0], []).append(dicho)
if __name__ == "__main__":
    assert len({g["id"] for g in guion}) == len(guion)
    json.dump({"voces": {v[0]: {"elevenlabs": v[1], "voice_id": v[2]} for v in VOCES.values()}, "frases": guion},
              open(f"{R}/juego/voces/guion.json", "w"), ensure_ascii=False, indent=1)
    if "--lotes" in sys.argv:
        for v, l in lotes.items():
            print(f"### {v} {len(l)}\n" + json.dumps([{"text": x} for x in l], ensure_ascii=False))
    print(len(guion), "frases,", sum(len(g["locucion"]) for g in guion), "caracteres")
