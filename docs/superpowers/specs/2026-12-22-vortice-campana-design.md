# Vórtice 0.2: aspecto nuevo y campaña

## Intención
El autor probó la 0.1.0 en su móvil (Honor Magic 8 Pro): funciona, pero no le gusta cómo se ve y pide una historia con introducción, nudo y desenlace. En su captura muere en la oleada 1 con 0 puntos: el arranque es demasiado duro y no enseña a jugar.

**Éxito:** al abrirlo parece un juego de verdad, se entiende sin instrucciones y apetece llegar al final.

## Aspecto
Los modelos generados por código se sustituyen por modelos profesionales con licencia libre:

| Fuente | Uso | Licencia |
|---|---|---|
| Demo TPS de Godot (`a82f154`) | Protagonista, robot enemigo, reactor, vehículos, cajas, música | CC-BY 3.0, con atribución |
| Quaternius, Modular Sci-Fi MegaKit y Sci-Fi Essentials Kit | Paredes, suelos, puertas, plataformas, atrezo | CC0 |

- Descartada la demo de GDQuest: sus modelos son CC-BY-NC-SA.
- Nuestro código sigue en AGPL-3.0. Los recursos viven en `assets/`, cada fuente en su carpeta con su licencia, y conservan la suya. La atribución sale en los créditos del juego, el README y `THIRD_PARTY_LICENSES.txt`.
- La sala de la demo no cabe tal cual en un móvil: 2.138 llamadas de dibujo y 1,9 GB de memoria gráfica medidos aquí. Se toman piezas sueltas con texturas de 1K como máximo y se ilumina de nuevo.
- Materiales PBR, contraste de luz fría y cálida, niebla, reflejos baratos. Se conservan los efectos del vórtice y el límite de destellos.

## Historia
**Lugar:** la estación *Horizonte*, en órbita de un agujero negro que se ve por las ventanas.
**Protagonista:** VEGA-7, robot de mantenimiento con un guante que nadie debería tener.
**Voz:** ECO, un mensaje de texto que parece la ayuda de la estación.

1. **Introducción, "Despertar" (2-3 min).** Muelle de mantenimiento en alerta. ECO enseña a moverse, absorber, usar el escudo y lanzar, paso a paso y sin peligro. Después llega el primer robot, uno solo.
2. **Nudo, "La huida" (5-6 min).** Cubierta de carga con ventanales. Tres combates con robots y drones; tras cada uno se elige una mejora entre tres. Los registros de la estación contradicen a ECO. Giro: el reactor es un fragmento cautivo del agujero negro, ECO es su voz y los robots intentaban contenerlo.
3. **Desenlace, "El núcleo" (3-4 min).** Sala del reactor. El Guardián, un jefe de tres fases, protege el núcleo. Al vencerlo se elige:
   - **Cerrar:** VEGA-7 entrega el guante, el fragmento se apaga y la estación se salva.
   - **Liberar:** el fragmento vuelve con el agujero negro y la estación cae detrás.
   Cada final tiene su escena corta, y luego los créditos. Se desbloquea el modo infinito.

Escenas con cámara dentro del motor y subtítulos cortos, siempre saltables. Sin voces grabadas.

## Reglas nuevas
- Punto de control al empezar cada capítulo y cada combate. Morir reinicia ese combate, no la campaña.
- Mejoras que se conservan en la campaña: más capacidad, imán más ancho, lanzamiento doble, impacto explosivo, escudo resistente, reparación al limpiar un combate, piernas rápidas, sobrecarga tardía.
- Dificultad suave: el primer robot avisa con tiempo antes de disparar. Ningún combate del capítulo 1 mata a quien se mueve.
- Menú principal: Continuar, Nueva partida, Modo infinito (bloqueado hasta terminar), Ajustes, Créditos y Salir.

## Límites
- Sin red, permisos, anuncios ni telemetría. Todo en local.
- Presupuesto en calidad media: 300 llamadas de dibujo, 500.000 triángulos visibles y 350 MB de memoria gráfica. APK de menos de 200 MB. Ningún archivo del repositorio de más de 50 MB.
- La fluidez real solo se mide en el móvil.

## Fuera de esta entrega
Cooperativo, voces, más estaciones, publicación en Releases y clave de firma definitiva.
