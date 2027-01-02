# SPDX-License-Identifier: AGPL-3.0-or-later
"""Declara en el APK que se usa la voz del aparato. Uso: python manifiesto_voz.py juego.apk

Desde Android 11 una aplicación no ve el motor de lectura si no lo pide en <queries>, y la plantilla de Godot no lo trae.
Añade al AndroidManifest.xml binario:
    <queries><intent><action android:name="android.intent.action.TTS_SERVICE"/></intent></queries>
Hay que alinear y firmar el APK después."""
import os
import struct
import sys
import tempfile
import zipfile

ACCION = "android.intent.action.TTS_SERVICE"
NADA = 0xFFFFFFFF


def leer_textos(b, p):
    _, cab, tam, n, estilos, marcas, ini, _ = struct.unpack_from("<HHIIIIII", b, p)
    assert estilos == 0, "no se esperaban textos con estilo"
    utf8 = bool(marcas & 0x100)
    r = []
    for k in range(n):
        q = p + ini + struct.unpack_from("<I", b, p + cab + 4 * k)[0]
        if utf8:
            q += 2 if b[q] & 0x80 else 1
            largo = b[q]
            q += 1
            if largo & 0x80:
                largo = (largo & 0x7F) << 8 | b[q]
                q += 1
            r.append(b[q:q + largo].decode("utf-8"))
        else:
            largo = struct.unpack_from("<H", b, q)[0]
            q += 2
            if largo & 0x8000:
                largo = (largo & 0x7FFF) << 16 | struct.unpack_from("<H", b, q)[0]
                q += 2
            r.append(b[q:q + largo * 2].decode("utf-16-le"))
    return r, tam


def escribir_textos(l):
    datos, pos = b"", []
    for t in l:
        pos.append(len(datos))
        u = t.encode("utf-16-le")
        k = len(u) // 2
        datos += (struct.pack("<H", k) if k < 0x8000 else struct.pack("<HH", 0x8000 | k >> 16, k & 0xFFFF)) + u + b"\0\0"
    datos += b"\0" * (-len(datos) % 4)
    ini = 28 + 4 * len(l)
    return struct.pack("<HHIIIIII", 1, 28, ini + len(datos), len(l), 0, 0, ini, 0) + struct.pack(f"<{len(l)}I", *pos) + datos


def corregir(b):
    assert struct.unpack_from("<HH", b, 0) == (3, 8), "no es un manifiesto binario"
    textos, tam = leer_textos(b, 8)
    if ACCION in textos:
        return None
    resto = b[8 + tam:]

    def i(t):      # siempre al final: los primeros textos van emparejados con identificadores de recursos
        if t not in textos:
            textos.append(t)
        return textos.index(t)

    espacio = textos.index("http://schemas.android.com/apk/res/android")
    nombre = textos.index("name")

    def abre(e, atributos=b"", n=0):
        return struct.pack("<HHIIIIIHHHHHH", 0x102, 16, 36 + len(atributos), 0, NADA, NADA, i(e), 20, 20, n, 0, 0, 0) + atributos

    def cierra(e):
        return struct.pack("<HHIIIII", 0x103, 16, 24, 0, NADA, NADA, i(e))

    v = i(ACCION)
    nuevo = abre("queries") + abre("intent") + abre("action", struct.pack("<IIIHBBI", espacio, nombre, v, 8, 0, 3, v), 1) + cierra("action") + cierra("intent") + cierra("queries")
    p = fin = 0
    while p < len(resto):      # justo antes de cerrar <manifest>, que es el último cierre
        tipo, _, largo = struct.unpack_from("<HHI", resto, p)
        if tipo == 0x103:
            fin = p
        p += largo
    cuerpo = escribir_textos(textos) + resto[:fin] + nuevo + resto[fin:]
    return struct.pack("<HHI", 3, 8, 8 + len(cuerpo)) + cuerpo


def main(apk):
    with zipfile.ZipFile(apk) as z:
        m = corregir(z.read("AndroidManifest.xml"))
        if m is None:
            print("el manifiesto ya lo declara")
            return
        otro = tempfile.NamedTemporaryFile(dir=os.path.dirname(os.path.abspath(apk)), delete=False).name
        with zipfile.ZipFile(otro, "w") as s:
            for x in z.infolist():      # cada archivo conserva su forma de guardarse
                s.writestr(x, m if x.filename == "AndroidManifest.xml" else z.read(x), compress_type=x.compress_type)
    os.replace(otro, apk)
    print("manifiesto corregido")


if __name__ == "__main__":
    main(sys.argv[1])
