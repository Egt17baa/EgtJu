# Doble Turno 0.8: un mundo con memoria

Estado: hecho en la 0.8.0. Lo que cambió al programarlo está al final.

## De dónde se parte (comprobado en el código de la 0.7.4)

| Ya existe | Qué le falta |
|---|---|
| `Mente`: carácter, costumbres, percepción, `recuerdo` | `renovar()` borra el recuerdo en cuanto el peatón se recoloca lejos: nadie dura más de una manzana |
| `Persona.ficha`: nombre, oficio, edad, secreto | Sale de `randi()`: no se puede volver a encontrar a la misma persona |
| `Juego.confianza` por barrio | Solo un número. No se sabe por qué subió o bajó |
| `Nivel.suceso()` avisa a quien está cerca | El suceso se olvida al terminar |
| `Vecinos` e IA local: las reglas deciden, el modelo redacta | No hay hechos que contarle salvo el número de víctimas y el último barrio |
| Servicios de día y expedientes de noche | Se eligen sin mirar lo que ha pasado antes |
| Dos momentos: día y noche | No hay hora |

Las personas solo tienen hueso de cabeza: ni mandíbula, ni párpados, ni formas faciales en ninguno de los modelos.

## Una sola columna vertebral

```
lo que ocurre ──> Cronica.anotar() ──> confianza del barrio
                        │          ──> ánimo y recuerdos de vecinos
                        │          ──> rumores que pasan por sus vínculos
                        └──────────> Director: qué situación toca y con quién
                                        │
IA local <── hechos ya decididos <──────┘
```

Nada se comunica por otro camino. Un sistema nuevo solo anota hechos o los consulta.

### `cronica.gd`: hechos
- Un hecho es `{id, dia, hora, tipo, barrio, quien, publico}`. `publico` dice si se sabe o si solo lo sabe quien lo vio.
- Una tabla fija por tipo las consecuencias: confianza, ánimo, gravedad y días que dura.
- Lo que hace el protagonista de noche **nunca** queda a su nombre: los vecinos saben que ocurrió, no quién fue.
- Tope de 80 hechos. Se olvidan primero los leves y antiguos.
- `Juego.fiarse()` y `Nivel.suceso()` siguen igual; quien los llama hoy no cambia.

### `padron.gd`: vecinos que duran
- Unos 120 vecinos que salen de la semilla de la partida: nombre, oficio, carácter, aspecto, casa, trabajo, horario y dos o tres vínculos.
- Solo se guarda lo que ha cambiado: relación contigo, ánimo, recuerdos y si sigue vivo.
- Tres niveles de coste:
  1. **Cerca**: cuerpo completo, como ahora.
  2. **Mismo barrio**: sin cuerpo; su sitio se calcula con la hora.
  3. **Lejos**: nada. Se resuelve al consultarlo.
- `Ciudad._recolocar()` deja de inventar a alguien: pide al padrón quién debería estar ahí a esa hora. Si no hay nadie, sigue saliendo un transeúnte anónimo.
- Solo hay 13 aspectos de civil, así que habrá vecinos parecidos.

### Hora
El día va de 8:00 a 20:00 y la noche de 21:00 a 5:00. Avanza con el juego y con cada misión. Nunca hace perder una misión en curso.

### IA
- Recibe como mucho seis hechos que esa persona conoce, su opinión y un resumen de la última charla.
- El resumen lo hacen las reglas (temas tocados y cómo acabó), no el modelo.
- Sin IA, las mismas reglas eligen frases escritas.

### Director
- Puntúa situaciones según hora, clima, barrio, vínculos y hechos recientes, y descarta las que se repiten.
- Tres historias recurrentes de varios días. La tensión sale de investigar, de las relaciones y de lo que se decide, sin detallar métodos.

## Zona de demostración
Gran Vía, el barrio central: 15 a 20 minutos con exploración, vecinos que duran, una situación que surge sola, una misión con decisión y el paso a la noche, donde se nota lo decidido.

## Imagen y sonido
Todo se añade; no se quita ni se rebaja nada de lo actual.
- Luz y cielo que cambian con la hora, usando los cielos que ya hay.
- Sonido ambiente por barrio y hora, colocado en el espacio, y que calla cuando pasa algo grave.
- Caras: requieren crear formas en Blender sobre 27 modelos. Primero se prueba con uno; si queda mal, no entra.
- Iluminación global en tiempo real: descartada en el móvil, el renderizador móvil de Godot no la ofrece.

## Límites
- CPU: como mucho 0,3 ms más por fotograma que la 0.7.4 en el mismo servidor.
- Memoria: como mucho 10 MB más, sin contar voces.
- Guardado: las partidas de la 0.7 siguen cargando.
- FPS y temperatura: solo los puede medir quien tenga el móvil.

## Orden
1. Crónica y hora. 2. Padrón. 3. IA con hechos. 4. Director e historias. 5. Gran Vía. 6. Imagen y sonido. 7. Mediciones y revisión.

Cada paso lleva su prueba y la batería completa antes de empezar el siguiente.

## Cómo quedó
- **Gran Vía** (`gran_via.gd`): «El cobrador». Un día y una noche alrededor del Café Lisboa, con tres salidas (detener al chico, seguirlo hasta quien le manda o soltarlo). Lo decidido cambia la fachada del café, lo que cuentan sus vecinos, la noche y la mañana siguiente. Está dentro de la partida y también suelta en el menú, «Un día en Gran Vía».
- **Situaciones sueltas** (`sucesos.gd`): un tirón, un desmayo, una cartera perdida y una discusión, con vecinos del padrón.
- **Caras**: las fuentes de Rocketbox sí traen huesos faciales. `herramientas/caras.py` los convierte en seis formas (parpadeo, dos bocas, sonrisa, pena y enfado) en los 33 personajes. La boca sigue el volumen de la voz y solo se mueve a menos de 12 metros.
- **Sonido con sitio** (`rincones.gd`): tres altavoces que se mudan a la terraza y al parque más cercanos. Las terrazas se callan si alguien grita de miedo cerca.
- **Cambios de turno** (`transicion.gd`): la cámara sube mientras cae la tarde y baja al empezar la noche. Se saltan pulsando.
