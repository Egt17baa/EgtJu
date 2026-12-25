# Vórtice 0.2, aspecto nuevo y campaña: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Sustituir el aspecto por modelos libres de calidad y añadir una campaña de tres capítulos con jefe, mejoras y dos finales.

**Architecture:** La lógica sigue en `src/core`. Los niveles son escenas en `scenes/levels` construidas con piezas de `assets/`. Un `CampaignModel` puro decide qué toca; `CampaignDirector` lo ejecuta (nivel, combates, diálogos, escenas). `src/vfx`, `src/ui` y `src/audio` solo escuchan señales.

**Tech Stack:** Godot 4.8-stable, GDScript con tipado estático, Jolt, Forward+ en Windows y Mobile en Android.

**Spec:** docs/superpowers/specs/2026-12-22-vortice-campana-design.md

## Global Constraints
- Godot 4.8-stable. Tipos en todas las variables, parámetros y retornos. Identificadores en inglés; textos visibles en español.
- Android arm64-v8a, minSdk 35, targetSdk 36, cero permisos. Windows x86_64. Sin red, telemetría, anuncios ni addons.
- Recursos de terceros solo CC0 o CC-BY, y solo de las fuentes de la spec, en `assets/<fuente>/` con su `LICENSE` y su origen exacto (URL y commit o SHA-256). Nada de CC-BY-NC, CC-BY-SA ni licencia dudosa. Nada de las carpetas de GDQuest.
- Texturas de 1024 px como máximo, comprimidas para VRAM (ASTC/ETC2 en Android, S3TC/BPTC en Windows). Solo se sube lo que se usa. Ningún archivo de más de 50 MB; `assets/` entero, menos de 120 MB.
- Presupuesto en calidad media (renderizador Mobile, 1280x720, peor vista): 300 llamadas de dibujo, 500.000 triángulos, 350 MB de memoria gráfica. Se mide con `RenderingServer.get_rendering_info`.
- El rojo anaranjado de los disparos enemigos debe seguir distinguiéndose del escenario. Se mantienen los límites de destellos: menos del 20% de serie y del 10% reducidos.
- `src/core` no hereda de Node ni usa `Input`, `Engine` ni el árbol de escenas. El jugador solo obedece a `PlayerIntent`.
- `tools/test.sh` pasa sin `SCRIPT ERROR` ni `ERROR:` propios antes de cada commit. Cada comprobación acaba en cerca de un minuto. Un solo render pesado a la vez: la memoria del contenedor es de 15 GB y ya se ha agotado una vez.
- Nunca subir keystores, contraseñas, `.godot/`, `build/` ni `android/build/`. Commits en inglés, imperativo.

## Review Focus
1. La app se cierra o pasa a segundo plano en mitad de un combate, diálogo o escena: al volver se continúa desde el punto de control, sin bloqueo (Tarea 4).
2. Se salta una escena en cualquier fotograma, o se muere durante ella: el control, la cámara y `time_scale` vuelven siempre (Tarea 4).
3. Un combate no puede quedarse sin terminar: enemigo fuera de la sala, atascado o sin chatarra que lanzar (Tareas 5 y 6).
4. `user://campaign.cfg` corrupto o de otra versión: se empieza de nuevo sin cerrarse (Tarea 2).
5. Las mejoras se combinan sin romper límites ni fundir el móvil: masa, piezas, partículas y daño siguen acotados (Tareas 2 y 5).

---

### Task 1: Recursos y aspecto objetivo
**Files:** Create `assets/godot_tps_demo/`, `assets/quaternius/`, `tools/import_assets.py` (repetible: toma de las fuentes solo lo usado y reduce), `scenes/levels/reactor.tscn` o su constructor `src/levels/reactor.gd`, `src/levels/level.gd`, `src/levels/look.gd` (entorno, luces y materiales por calidad), `scenes/showcase.tscn`. Modify `THIRD_PARTY_LICENSES.txt` y su generador, `tools/verify_builds.sh` (archivos permitidos), `tools/shot.sh`.
**Interfaces — Produces:** `class_name Level extends Node3D`: `player_start: Marker3D`, `enemy_spawns: Array[Marker3D]`, `debris_spawns: Array[Marker3D]`, `bounds: AABB`, `is_inside(point: Vector3) -> bool`, `apply_quality(quality: StringName) -> void`.
- [ ] Sala del reactor jugable, de unos 40x40 m, con el núcleo al fondo como protagonista visual: esfera de energía, brazos y columnas. Suelo despejado para combatir, cobertura baja y colisiones simples propias.
- [ ] Iluminación nueva: pocas luces dinámicas, ambiente, niebla, brillo y reflejos con una sola sonda o textura. Contraste de naranja del núcleo y cian de las columnas. Nada de negros sin detalle: el personaje y los enemigos se distinguen siempre del fondo.
- [ ] Protagonista y robot rojo colocados y animados en reposo, con cajas y bidones de la demo, en `showcase.tscn`.
- [ ] Capturas en Mobile media y en Forward+ alta. Míralas, compáralas con `/tmp/claude-0/s/394058661635/scratchpad/gfx/tps.png` y mejora hasta que aguanten la comparación. Tabla de llamadas, triángulos y VRAM.

### Task 2: Lógica de la campaña
**Files:** Create `src/core/{campaign_model,upgrade_model,dialogue_script,campaign_data}.gd` y `data/campaign_es.json` (textos); Tests en `tests/unit/`.
**Interfaces — Produces** (RefCounted):
- `CampaignModel`: `chapter: int`, `step: int`, `is_finished: bool`, `ending: StringName`; `current() -> Dictionary` (paso: `{id, type, ...}` con tipos `cutscene|dialogue|tutorial|combat|upgrade|choice|credits`); `advance() -> void`; `choose(option: StringName) -> void`; `checkpoint() -> Dictionary`; `restore(data: Dictionary) -> bool` (valida todo; false y estado inicial si no cuadra).
- `UpgradeModel`: `offer(rng: RandomNumberGenerator) -> Array[StringName]` (3 distintas y aplicables), `take(id: StringName) -> void`, `level(id: StringName) -> int`, `value(stat: StringName) -> float` (con tope).
- `CampaignData`: guardar y cargar en `user://campaign.cfg`, solo valores escalares validados, nunca objetos.
- [ ] Textos completos en español: tono cercano, frases de menos de 90 caracteres, ECO amable al principio e inquietante después. Registros de la estación que siembran el giro. Los dos finales.
- [ ] Tests primero: orden de los pasos, puntos de control, los dos finales, datos corruptos, topes de las mejoras, ningún texto vacío o demasiado largo.

### Task 3: Protagonista y chatarra
**Files:** Modify `src/game/{player,camera_rig,debris,debris_spawner,vortex}.gd`; Create `src/game/player_model.gd`.
- [ ] El robot sustituye al muñeco: reposo, correr en 8 direcciones, apuntar, absorber, lanzar, recibir daño y muerte, con mezclas suaves. El guante es el brazo cañón. Un pie que se desliza se nota: ajusta la velocidad de la animación a la real.
- [ ] La chatarra son cajas, bidones, tanques y vehículos de la demo, con las mismas masas, escudo y límites que ahora. MultiMesh o mallas compartidas.

### Task 4: Campaña, escenas y diálogos
**Files:** Create `src/game/campaign_director.gd`, `src/game/cutscene.gd`, `src/ui/{dialogue_box,chapter_title,upgrade_menu,choice_menu,main_menu,credits}.gd`; Modify `src/game/{main,game_session}.gd`, `src/ui/{hud,neon_theme}.gd`.
- [ ] Menú principal, capítulos, diálogos, tutorial con objetivos que reconocen lo que hace el jugador, elección de mejora, elección final y créditos con todas las atribuciones.
- [ ] El modo infinito usa las reglas actuales en la sala del reactor.

### Task 5: Enemigos y jefe
**Files:** Create `src/game/{enemy,walker,guardian}.gd`; Modify `src/game/{drone,projectile,game_session}.gd`.
- [ ] Robot andante: camina, apunta con aviso visible, dispara y se rompe en piezas. Dron con modelo nuevo. Los dos comparten `Enemy` y no se atascan.
- [ ] Guardián: tres fases que obligan a usar escudo, movimiento y lanzamientos cargados. Barra de vida y puntos débiles claros. Siempre hay chatarra.

### Task 6: Muelle y cubierta de carga
**Files:** Create `src/levels/{dock,cargo_deck}.gd` y sus escenas, `src/levels/space_sky.gdshader`; Delete `src/game/arena.gd` y lo que quede sin uso.
- [ ] Dos salas distintas entre sí y de la del reactor, con ventanales al agujero negro y su disco. Mismos presupuestos y misma interfaz `Level`.

### Task 7: Sonido y remate
**Files:** Modify `src/audio/*`, `src/vfx/*`, `src/ui/*`.
- [ ] Música de la demo por capítulo (CC-BY), sonidos de pasos, robots, puertas y jefe. Efectos ajustados a la nueva luz. HUD coherente con el aspecto nuevo.

### Task 8: Entrega 0.2.0
**Files:** Modify `project.godot`, `export_presets.cfg`, `tools/*`, `README.md`.
- [ ] Versión 0.2.0, versionCode 2, misma clave provisional para que se instale encima. Un bot termina la campaña por los dos finales. APK y `.exe` verificados y con arranque comprobado.
