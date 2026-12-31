# Doble Turno

De día eres policía. De noche, asesino en serie. Que nadie una los dos turnos.

Juego 3D en tercera persona para **Android 16 y 17** y **Windows**, hecho con Godot 4.8 y Blender 5.3.1.
Ficción para adultos: contiene violencia, sin sangre explícita. Estado: **beta 0.1**.

## Controles

| | PC | Android |
|---|---|---|
| Moverse / conducir | WASD | Joystick izquierdo |
| Cámara | Ratón | Arrastrar a la derecha |
| Acción (algunas se mantienen) | E | ACCIÓN |
| Subir y bajar del coche | F | COCHE |
| Sigilo | C | SIGILO |
| Correr | Mayús | CORRER |
| Pausa | Esc | II |

También admite mando.

## Desarrollo

```sh
godot --path juego                                     # jugar
sh juego/pruebas/todas.sh                              # cuatro partidas completas automáticas
godot --headless --path juego --export-release Windows ../construido/DobleTurno.exe
godot --headless --path juego --export-debug Android ../construido/DobleTurno.apk

pip install bpy==5.3.1                                 # Python 3.13
python herramientas/crear_modelos.py juego/modelos     # rehacer los modelos
python herramientas/crear_sonidos.py juego/sonidos     # rehacer los sonidos
```

Crea antes la carpeta `construido`. Para exportar a Android hacen falta el SDK de Android y Java 17 o posterior, configurados en el editor de Godot.

El diseño y las reglas están en [docs/diseno.md](docs/diseno.md).

## Licencia

[AGPL-3.0](LICENSE). Los modelos y los sonidos se generan con los scripts de `herramientas/`, bajo la misma licencia.
