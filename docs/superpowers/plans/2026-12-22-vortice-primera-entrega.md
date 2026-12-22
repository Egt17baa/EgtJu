# Vórtice, primera entrega: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Un APK y un `.exe` jugables: azotea neón, dron, vórtice que absorbe y lanza, oleadas, efectos, sonido y ajustes.

**Architecture:** Lógica pura en `src/core` (RefCounted, sin escena, con tests). Nodos en `src/game` que la consultan. `src/vfx` y `src/ui` solo escuchan señales. El jugador obedece a un `PlayerIntent`, sin leer nunca `Input`.

**Tech Stack:** Godot 4.8-stable, GDScript con tipado estático, Jolt Physics, Forward+ en Windows y Mobile en Android.

**Spec:** docs/superpowers/specs/2026-12-22-vortice-design.md

## Global Constraints
- Godot 4.8-stable exacto (`godot` en el PATH). GDScript con tipos en todas las variables, parámetros y retornos.
- Android: arm64-v8a, minSdk 35, targetSdk 36, cero permisos. Windows: x86_64.
- Sin red, telemetría, anuncios ni recursos o addons de terceros. Mallas, shaders y sonidos generados por código.
- Nunca subir keystores, contraseñas, `.godot/`, `build/` ni `android/build/`.
- `src/core` no hereda de Node ni usa `Input`, `Engine` ni el árbol de escenas.
- Identificadores en inglés; textos visibles en español.
- `tools/test.sh` debe pasar, sin `SCRIPT ERROR` ni `ERROR:` propios, antes de cada commit.
- Cada comando de comprobación acaba en menos de un minuto (las exportaciones, en menos de cinco).
- Autor de commits: la configuración git existente. Mensajes en inglés, imperativo.

## Review Focus
1. La app pasa a segundo plano o pierde el foco con dedos pulsados: la partida se pausa y no queda ningún control "pegado" (Tarea 3).
2. Un objeto se libera mientras orbita o es atraído: no hay acceso a instancias liberadas ni masa fantasma (Tarea 4).
3. `user://settings.cfg` corrupto o con valores fuera de rango: se usan los valores por defecto, sin cierre (Tarea 6).
4. Muerte durante la cámara lenta: `Engine.time_scale` vuelve a 1 al reiniciar (Tarea 6).
5. Pantallas muy alargadas o con muesca: HUD y botones quedan dentro de la zona segura (Tarea 3 y Tarea 5).

---

### Task 1: Proyecto, tests y exportación

**Files:** Create `project.godot`, `export_presets.cfg`, `icon.svg`, `.gitignore`, `scenes/main.tscn`, `src/game/main.gd`, `tests/run_tests.gd`, `tests/test_case.gd`, `tests/unit/test_sanity.gd`, `tools/test.sh`, `tools/shot.sh`, `tools/build.sh`.

**Interfaces — Produces:**
- `tests/test_case.gd`: `class_name TestCase extends RefCounted` con `check(cond: bool, msg: String)`, `check_eq(actual: Variant, expected: Variant, msg: String = "")`, `check_near(actual: float, expected: float, eps: float = 0.001, msg: String = "")`, y `var tree: SceneTree` para tests de integración.
- `tools/test.sh [filtro]`: importa, ejecuta todo `tests/unit/test_*.gd` y `tests/integration/test_*.gd` (métodos `test_*`, admite `await`), y sale con código distinto de 0 si algo falla, si un test no comprueba nada o si la salida contiene `SCRIPT ERROR`.
- `tools/shot.sh OUT.png [args de juego...]`: ejecuta el juego con xvfb a 1280x720 y pasa `--shot=OUT.png --shot-after=SEGUNDOS` (por defecto 3).
- `tools/build.sh android|windows`: deja `build/vortice.apk` o `build/vortice.exe` y su `.sha256`. Lee la firma solo de variables de entorno (`GODOT_ANDROID_KEYSTORE_*`).

- [ ] Escribe `tests/unit/test_sanity.gd` con `test_project_name` (`ProjectSettings.get_setting("application/config/name") == "Vórtice"`) y ejecútalo: debe fallar.
- [ ] Crea el proyecto: Jolt, 60 ticks de física, 1280x720 con stretch `canvas_items`/`expand`, orientación `sensor_landscape`, Forward+ y `rendering_method.mobile="mobile"`, compresión ETC2/ASTC. Escena principal vacía con `main.gd`, que atiende `--shot`.
- [ ] Demuestra que el runner detecta los fallos: un test que falla, uno sin comprobaciones y uno con error de script deben dar código distinto de 0. Bórralos después e incluye la salida en el informe.
- [ ] Exporta. minSdk 35 exige `gradle_build/use_gradle_build=true` con la plantilla `android_source.zip` instalada en `android/build` (ignorada por git; `build.sh` la prepara si falta). Comprueba con `aapt2 dump badging` (`/opt/android-sdk/build-tools/36.1.0`): `minSdkVersion:'35'`, `targetSdkVersion:'36'`, `arm64-v8a` y ninguna línea `uses-permission`. Si Gradle no puede funcionar en este entorno, informa con el error exacto, no lo rodees.
- [ ] Commit.

### Task 2: Lógica pura

**Files:** Create `src/core/{player_intent,vortex_model,score_model,wave_director,health_model}.gd`; Test `tests/unit/test_{vortex_model,score_model,wave_director,health_model}.gd`.

**Interfaces — Produces** (todas `extends RefCounted`, con `class_name`):
- `PlayerIntent`: `move: Vector2` (x derecha, y adelante, longitud ≤ 1), `look: Vector2` (radianes de este tick), `absorb: bool`, `launch: bool`; `clear() -> void`.
- `VortexModel`: `CAPACITY=100.0`, `MAX_ITEMS=24`, `OVERLOAD_SECONDS=2.0`, `OVERLOAD_DAMAGE=30.0`, `LAUNCH_INTERVAL=0.12`. `try_absorb(id: int, mass: float) -> bool`; `launch() -> Dictionary` (`{}` o `{id, mass, damage}`); `shield_hit() -> int` (id o -1); `remove(id: int) -> void`; `release_all() -> Array[int]`; `tick(delta: float) -> bool` (true en el tick en que estalla, sin vaciar); `load_mass() -> float`; `load_ratio() -> float` (sin límite superior); `speed_multiplier() -> float`; `overload_progress() -> float` (0..1); `item_ids() -> Array[int]`; `static orbit_offset(index: int, count: int, time: float) -> Vector3`.
- `ScoreModel`: `COMBO_WINDOW=3.0`, `MAX_MULTIPLIER=12`; `score: int`, `combo: int`; `register_kill(points: int) -> int`; `multiplier() -> int`; `tick(delta: float) -> void`; `break_combo() -> void`.
- `WaveDirector`: `SPAWN_INTERVAL=0.8`, `BREAK_SECONDS=3.0`, `MAX_ALIVE=8`; `wave: int`; `static enemies_in_wave(n: int) -> int`; `tick(delta: float, alive: int) -> int` (cuántos crear ahora, 0 o 1); `is_last_enemy(alive: int) -> bool` (nada por crear y `alive == 1`).
- `HealthModel`: `MAX=100.0`, `INVULNERABLE_SECONDS=0.5`; `current: float`; `damage(amount: float) -> bool` (true si se aplicó); `is_dead() -> bool`; `tick(delta: float) -> void`.

- [ ] Tests primero. Aserciones obligatorias:
  - Rechaza id repetido, masa ≤ 0, NaN o infinita, y el objeto 25.
  - `speed_multiplier`: 1.0 vacío, 0.775 a media carga, 0.55 a carga 1.0 o más.
  - `launch` saca el más pesado (en empate, el más antiguo). Daño = masa × 2 × (1 + min(ratio, 1)), con el ratio previo al lanzamiento: con masas 20 y 30, el primero hace 90. Otro antes de 0.12 s devuelve `{}`.
  - `shield_hit` elimina el más ligero; vacío devuelve -1.
  - Carga 100 exacta no sobrecarga. Con 101, estalla al acumular 2.0 s, una sola vez; bajar de 100 reinicia el contador.
  - `orbit_offset`: finito, distancia al centro entre 1.8 y 3.2, y 24 objetos separados al menos 0.3 en `time=0`.
  - Multiplicador = min(1 + (combo − 1) / 2, 12) en división entera, mínimo 1: bajas 1 y 2 dan ×1; la 3, ×2. Expira pasados 3.0 s sin bajas.
  - `enemies_in_wave`: 3, 5, 7 para 1, 2, 3, con tope 20. Nunca hay más de 8 vivos. La oleada siguiente empieza 3.0 s después de morir el último.
  - Daño negativo o NaN no cambia la vida; la invulnerabilidad dura 0.5 s; la vida nunca baja de 0.
- [ ] Comprueba que fallan, implementa, comprueba que pasan y commit.

### Task 3: Azotea, jugador, cámara y controles

**Files:** Create `src/game/{arena,player,camera_rig}.gd`, `src/input/{input_source,desktop_input,touch_input,bot_input}.gd`, `src/ui/touch_controls.gd`, `src/vfx/skyline.gdshader`; Modify `src/game/main.gd`, `scenes/main.tscn`; Test `tests/unit/test_touch_input.gd`, `tests/integration/test_player.gd`.

**Interfaces:**
- Consumes: `PlayerIntent`.
- Produces: `InputSource extends Node` con `poll(delta: float) -> PlayerIntent` y `reset() -> void`. `Player extends CharacterBody3D` con `var intent: PlayerIntent`, `var speed_multiplier: float = 1.0`, `BASE_SPEED=9.0`, `vortex_center() -> Vector3` (1.4 m sobre los pies), `aim_direction() -> Vector3`. `Arena extends Node3D` con `HALF_SIZE=30.0` y `random_point(rng: RandomNumberGenerator, margin: float) -> Vector3`. `main.gd` elige `BotInput` con `--bot`.

- [ ] Tests: con intención adelante, el jugador avanza unos 9 m en 1 s y con multiplicador 0.55, unos 4.95; no sale de la azotea aunque empuje 10 s contra el borde; el joystick asigna cada dedo por índice y dos dedos no interfieren; `reset()` tras pulsar deja la intención a cero; soltar un dedo desconocido no hace nada.
- [ ] Implementa. Azotea de 60×60 m con barreras de energía, conductos y focos; alrededor, rascacielos en un MultiMesh con shader de ventanas. Personaje humanoide de mallas simples con traje oscuro, líneas emisivas y guante. Cámara a 6 m con SpringArm3D, cabeceo entre −50° y 25°. En Windows, `Esc` pausa y libera el ratón. En mando: sticks, LT absorbe, RT lanza.
- [ ] Táctil: joystick flotante en la mitad izquierda; la derecha arrastra la cámara; botones ABSORBER y LANZAR de 120 px o más dentro de `DisplayServer.get_display_safe_area()`. Al perder el foco o pasar a segundo plano: `reset()` y pausa. El botón atrás de Android pausa, no cierra.
- [ ] Haz una captura con `tools/shot.sh` en cada renderizador, mírala y corrige lo que no se lea bien. Commit.

### Task 4: Escombros y vórtice

**Files:** Create `src/game/{debris,debris_spawner,vortex}.gd`; Modify `src/game/main.gd`; Test `tests/integration/test_vortex.gd`.

**Interfaces:**
- Consumes: `VortexModel`, `Player`, `Arena`.
- Produces: `Debris extends RigidBody3D` con `enum State {LOOSE, ORBITING, LAUNCHED}`, `var mass_value: float`, `var damage: float`, `signal impacted(debris: Debris, target: Node3D, position: Vector3)`. `DebrisSpawner` con `max_count: int` (80 en Windows, 40 en Android) y `spawn_scrap(position: Vector3) -> void`. `Vortex extends Node3D` con `var model: VortexModel` y señales `absorbed(debris: Debris)`, `launched(debris: Debris)`, `shielded(position: Vector3)`, `overloaded(position: Vector3)`; `try_shield() -> bool`; `var target_provider: Callable` (devuelve `Array[Node3D]`).

- [ ] Tests con física real: un escombro a 8 m se absorbe en menos de 3 s con `absorb` y no se mueve sin él; uno a 15 m no se atrae; lanzar lo dirige al objetivo dentro de un cono de 20° o, si no hay, hacia `aim_direction()`; liberar con `queue_free()` un objeto en órbita quita su masa sin errores; el estallido suelta todo y emite `overloaded` una vez.
- [ ] Implementa. Atracción por fuerza hasta 10 m, captura a 2.5 m. En órbita: `freeze` cinemático, sin colisión, posición suavizada hacia `vortex_center() + orbit_offset`. Lanzado a 38 m/s con detección continua; vuelve a LOOSE tras impactar o a los 3 s. Tipos (masa, proporción): caja 3 (45%), bidón 6 (30%), climatizador 12 (18%), coche 20 (7%), cada uno con malla y color neón propios. El spawner repone hasta el máximo cada 1.5 s, nunca a menos de 6 m del jugador.
- [ ] Captura con `--bot` absorbiendo, mírala. Commit.

### Task 5: Drones, oleadas y partida completa

**Files:** Create `src/game/{drone,projectile,game_session}.gd`, `src/ui/{hud,game_over,pause_menu}.gd`; Modify `src/game/main.gd`; Test `tests/integration/test_session.gd`.

**Interfaces:**
- Consumes: todo lo anterior.
- Produces: `Drone extends CharacterBody3D` con `hit(damage: float, from: Vector3) -> void` y `signal died(drone: Drone, position: Vector3)`. `GameSession extends Node` con señales `enemy_killed(position: Vector3, gained: int, last_of_wave: bool)`, `player_hurt(amount: float)`, `wave_started(n: int)`, `game_over(score: int, best: int)`; `restart() -> void`; `toggle_pause() -> void`.

- [ ] Tests: 40 de daño mata al dron y suma 100 × multiplicador; un proyectil con órbita llena consume un objeto y no quita vida, y con órbita vacía quita 10 y rompe el combo; el estallido quita 30; morir emite `game_over` una sola vez; `restart()` deja puntuación 0, oleada 1, vida 100 y ningún dron, proyectil ni objeto en órbita; el bot juega 20 s simulados sin errores y mata al menos a un dron.
- [ ] Implementa. Dron: vida 40, vuela a 3 m, mantiene entre 10 y 16 m, 6 m/s, dispara cada 2 s con aviso luminoso de 0.4 s; proyectil a 14 m/s, 4 s de vida. Al morir suelta 2 trozos de masa 4. Récord en `user://record.cfg`, tolerante a archivos corruptos.
- [ ] HUD en zona segura: vida, puntuación, multiplicador, oleada, arco de carga alrededor de la mira que pasa a rojo en sobrecarga, e indicador de drones fuera de pantalla. Menús de pausa y fin utilizables con táctil, teclado y mando. Reinicio en menos de 1 s.
- [ ] Capturas del combate y del fin de partida, míralas. Commit.

### Task 6: Espectáculo, sonido y ajustes

**Files:** Create `src/core/settings_data.gd`, `src/game/settings.gd` (autoload `Settings`), `src/ui/settings_menu.gd`, `src/vfx/{vfx_director,camera_shake,time_warp,lightning,shockwave,explosion}.gd`, `src/vfx/{black_hole,accretion,shockwave}.gdshader`, `src/audio/{synth,audio_director}.gd`; Modify `src/game/main.gd`, `src/ui/pause_menu.gd`; Test `tests/unit/test_settings_data.gd`, `tests/unit/test_synth.gd`, `tests/integration/test_vfx.gd`.

**Interfaces:**
- Consumes: señales de `Vortex` y `GameSession`; nada del juego depende de `src/vfx` ni `src/audio`.
- Produces: `SettingsData` con `quality: int` (0 baja, 1 media, 2 alta), `reduce_flashes: bool`, `sensitivity: float` (0.2..3.0), `volume: float` (0..1); `to_dict() -> Dictionary`; `static from_dict(d: Dictionary) -> SettingsData`. `Synth.render(kind: StringName) -> AudioStreamWAV`.

- [ ] Tests: `from_dict` con tipos erróneos, NaN o valores fuera de rango da valores válidos; un `settings.cfg` corrupto carga los predeterminados; cada sonido tiene muestras, no satura y dura menos de 3 s; reiniciar durante la cámara lenta deja `Engine.time_scale == 1.0`; con `reduce_flashes` no hay rayos ni destello a pantalla completa y la sacudida se reduce al 30%; los nodos de efectos se liberan o reciclan (30 explosiones no dejan más nodos que 5).
- [ ] Implementa. Agujero negro con distorsión de pantalla, borde brillante y disco de acreción que crece con la carga; estelas al lanzar; onda expansiva, chispas y rayos al impactar; explosión de dron por capas; cámara lenta (escala 0.25 durante 0.6 s reales) en la última baja de cada oleada; sacudida; bloom y niebla según calidad. En baja: sin distorsión, partículas al 40% y escala 3D 0.7. Predeterminado: media en Android, alta en Windows.
- [ ] Los disparos enemigos usan un color reservado (rojo anaranjado) y siempre se distinguen de los efectos propios.
- [ ] Sonidos sintetizados: absorber, lanzar, impacto, explosión, daño, estallido, aviso de sobrecarga y un bucle ambiental.
- [ ] Capturas en ambos renderizadores: absorbiendo, impacto, estallido y calidad baja. Míralas y ajusta hasta que sea espectacular y legible. Commit.

### Task 7: Entregables

**Files:** Modify `README.md`, `tools/build.sh`; Create `tools/verify_builds.sh`.

- [ ] `tools/verify_builds.sh`: comprueba minSdk 35, targetSdk 36, arm64, cero permisos, firma válida, PE x86-64, hashes correctos y ningún keystore ni contraseña dentro de los paquetes ni en `git ls-files`.
- [ ] Genera ambos paquetes y pasa la verificación.
- [ ] README en español: qué es, controles, instalación en Android y Windows con los avisos esperables, comprobación de hashes, compilación, privacidad y licencia. Sin afirmar rendimiento no medido. Commit.
