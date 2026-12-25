# Vórtice: diseño

## Intención
Juego de acción 3D neón en tercera persona, para que el autor y sus amigos jueguen "una partida más". Gratis, sin publicidad y sin ánimo de lucro. Si gusta a más gente, ya se verá.

**Éxito de la primera entrega:** mover el vórtice, absorber y lanzar resulta divertido por sí solo en un móvil real.

## Objetivos
- Un proyecto Godot 4.8 para Android 15+ (API 35, arm64) y Windows 11 (x86_64).
- Distribución por GitHub Releases, con hashes SHA-256.
- Modo solitario primero; cooperativo de 2 a 4 después.

## No objetivos (por ahora)
Google Play, App Store, iOS, F-Droid, red, cuentas, compras, anuncios, telemetría.

## Lo que sería un fracaso
- Que los efectos impidan ver qué te está haciendo daño.
- Que vaya a tirones en el móvil.
- Que pida permisos que no necesita: el APK no pide ninguno, tampoco internet.

## Cómo se juega
- **Bucle:** absorbes escombros, orbitan a tu alrededor, los lanzas contra drones y encadenas combos.
- **Escudo:** un proyectil enemigo que llega a la órbita destruye el objeto más ligero en lugar de dañarte.
- **Riesgo:** a más carga, más daño y menos velocidad. Por encima de la capacidad, el vórtice estalla a los 2 segundos: te hiere y suelta todo.
- **Partida:** oleadas crecientes en una azotea neón. En la versión completa dura de 8 a 10 minutos, con una mejora a elegir entre tres tras cada oleada y un jefe final.
- **Control Android:** pulgar izquierdo, joystick flotante. Pulgar derecho, arrastrar para la cámara y botones de absorber y lanzar. Apuntado asistido.
- **Control Windows:** WASD y ratón (derecho absorbe, izquierdo lanza), o mando.
- **Accesibilidad:** opción de reducir destellos.

## Enfoques considerados
| Enfoque | A favor | En contra |
|---|---|---|
| **Órbita calculada + escombros sueltos con física (elegido)** | Órbita estable y barata; sincronizable en red más adelante | La órbita no choca de forma realista |
| Todo con fuerzas físicas | Más caótico y vistoso | Inestable, caro en móvil, casi imposible de sincronizar |
| Todo con partículas en GPU | Miles de objetos | No se puede jugar con ellos: sin colisiones fiables |

Los escombros pequeños son solo partículas decorativas.

## Preparado para el cooperativo
La lógica (carga, daño, combo, oleadas, vida) vive en clases sin escena. El jugador solo obedece a un `PlayerIntent`, venga del táctil, del teclado, de un bot o, más adelante, de la red. No se escribe código de red en esta entrega.

## Primera entrega
Una azotea, un tipo de dron, el vórtice, oleadas sin fin, puntuación con récord local, efectos principales, sonido y ajustes. Sin mejoras ni jefe.

## Restricciones
- Todo generado por código o propio: sin recursos de terceros. Licencia AGPL-3.0, la del repositorio.  *(Sustituido en la 0.2: ver 2026-12-22-vortice-campana-design.md.)*
- Objetivo de 60 FPS. Aquí no se puede medir: hay que comprobarlo en el móvil.
- Las claves de firma nunca entran en el repositorio.
