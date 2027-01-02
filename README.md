# Doble Turno

De día eres policía. De noche, asesino en serie. Que nadie una los dos turnos.

Juego 3D en tercera persona para **Android 16 y 17** y **Windows**, hecho con Godot 4.8 y Blender 5.3.1.
Ficción para adultos: contiene violencia, sin sangre explícita. Estado: **beta 0.9**.

## Controles

| | PC | Android |
|---|---|---|
| Moverse / conducir | WASD | Joystick izquierdo |
| Cámara | Ratón | Arrastrar a la derecha |
| Acción (un toque; moverse la interrumpe) | E | ACCIÓN |
| Subir y bajar de coches, barcos y aeronaves | F | COCHE / BARCO / VOLAR |
| Volar: subir y bajar | Espacio y C | SUBIR / BAJAR |
| Mapa | Enter o M | Tocar el minimapa |
| Objetos | I | BOLSA |
| Usar el objeto a mano | R | USAR |
| Sigilo; en una pelea, cubrirse | C | SIGILO / CUBRIR |
| Pegar | Clic izquierdo o Q | GOLPE |
| Trotar | Ritmo normal | Joystick a fondo |
| Caminar (nadie te oye) | X | CAMINAR, o inclinar poco el joystick |
| Correr | Mantener Mayús | CORRER (un toque) |
| Saltar | Espacio (al trote, lo bajo se salta solo) | SALTAR |
| Radio del coche: cambiar de emisora | T | RADIO |
| Pausa | Esc | II |

También admite mando.

## Desarrollo

```sh
sh herramientas/traer_ia.sh                            # opcional: motor de IA local (EUPL-1.2)
godot --path juego                                     # jugar
sh juego/pruebas/todas.sh                              # partidas completas automáticas
godot --headless --path juego --export-release Windows ../construido/DobleTurno.exe
godot --headless --path juego --export-release Android ../construido/DobleTurno.apk
python herramientas/manifiesto_voz.py construido/DobleTurno.apk   # declara la voz del aparato; después, zipalign y apksigner

pip install bpy==5.3.1                                 # Python 3.13
python herramientas/crear_modelos.py juego/modelos     # rehacer los modelos
python herramientas/crear_sonidos.py juego/sonidos     # rehacer los sonidos
python herramientas/musica_radio.py ffmpeg             # rehacer la radio de los coches
python herramientas/crear_iconos.py                    # rehacer los iconos del mapa y los objetos
python herramientas/icono.py                           # rehacer el logo: dibuja el SVG y saca los PNG (Node con Playwright y Chromium)
python herramientas/crear_texturas.py juego/texturas   # rehacer rótulos y nubes (numpy y pillow)
```

Los recursos escaneados se rehacen con `importar_personas.py`, `hornear_escaneos.py`, `importar_escaneos.py`, `crear_coche.py` y `ajustar_importacion.py`; cada uno explica su uso en la cabecera y necesita las descargas originales.

La calidad gráfica se cambia en Ajustes, desde el menú o la pausa (bajos, medios, altos o ultra). En Android se eligen 60 o 120 FPS y la resolución 3D baja sola si no se llega.

En Windows el juego usa el renderizador Forward+ (oclusión ambiental y reflejos); en Android, el móvil.

Crea antes la carpeta `construido`. Para exportar a Android hacen falta el SDK de Android y Java 17 o posterior, configurados en el editor de Godot, y una clave de firma propia en las variables `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `GODOT_ANDROID_KEYSTORE_RELEASE_USER` y `GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD`. La clave nunca va en el repositorio.

El diseño y las reglas están en [docs/diseno.md](docs/diseno.md).

## Licencia

[AGPL-3.0](LICENSE). El código, los edificios, los coches y los sonidos son propios, bajo esa licencia. Los personajes y sus movimientos vienen de Microsoft Rocketbox (MIT), y las texturas fotográficas, los cielos, las ventanas, los árboles y parte del mobiliario, de Poly Haven (CC0). Los efectos de lluvia adaptan código de Overcast y Godot-Experiments (MIT). El detalle está en [CREDITOS.md](CREDITOS.md).

## Vecinos con inteligencia artificial (opcional)

Se activa desde el menú principal («Vecinos con IA»), en Ajustes o al hablar con cualquiera: descarga Gemma 4 E2B, de Google (2,6 GB, Apache-2.0).
Si Gemma no carga en ese aparato, no contesta o cierra el juego, toma el relevo Qwen3 1.7B, de Alibaba (1,1 GB, Apache-2.0), que se descarga sola. Con menos de 7 GB de memoria se ofrece Qwen desde el principio. Si en un momento dado no queda sitio para Gemma, se usa Qwen esa vez, y si no cabe ninguna, los vecinos hablan con sus frases escritas.
Para probar el relevo: `godot --headless --path juego pruebas/relevo.tscn -- gemma.gguf qwen.gguf` (el primero puede ser un archivo roto).
Después los vecinos no usan frases fijas: contestan con la IA, y se les escribe o se toca una de las preguntas que ella misma propone. Las reglas del juego deciden qué saben; la IA, cómo lo cuentan.
Todo se calcula en el dispositivo: la conexión solo se usa para esa descarga y lo que escribes no sale de él.
Sin modelo, el juego funciona igual con sus diálogos escritos.

## Voces

Todos los diálogos escritos están locutados con ElevenLabs (lo que improvisa la IA lo lee la voz en español del propio aparato, si tiene una); se apagan en Ajustes. Para rehacerlas:
`python herramientas/guion_voces.py --lotes` saca el guion por personaje y `herramientas/procesar_voces.py` prepara los audios.
Si cambias una frase, la prueba `reglas` avisa de que le falta la locución.
