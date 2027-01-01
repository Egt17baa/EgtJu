# Vórtice

Juego de acción 3D en tercera persona para Android y Windows. Eres un robot en una estación espacial, a un paso de un agujero negro, y llevas otro pequeño contigo: absorbe chatarra, haz que orbite a tu alrededor y lánzala contra las máquinas que te atacan.

Gratis, sin anuncios, sin compras y sin ánimo de lucro.

> **Aviso de fotosensibilidad.** El juego tiene destellos, explosiones y luces intensas que pueden molestar o provocar crisis a personas con epilepsia fotosensible. La primera vez, el juego lo avisa y te deja elegir el **modo cómodo**, que suaviza la cámara y baja los destellos. También puedes activar solo **Reducir destellos** en **Ajustes**. Los bajan, pero **no los eliminan**, y no son una garantía médica. Si has tenido alguna crisis o tienes dudas, consulta a un médico antes de jugar. Si notas mareo, dolor de cabeza, visión alterada o espasmos, deja de jugar.

**Estado:** versión 0.8.0, para un jugador. Todavía sin multijugador: el cooperativo vendrá después.

- **Historia:** una campaña en siete capítulos, con mejoras a elegir, jefes y dos finales. Dura unos 40 minutos y se guarda sola.
- **Idioma y voces:** textos y voces en español o en inglés. Se cambia en el menú principal o en **Ajustes**, sin reiniciar. Las voces están hechas con IA de ElevenLabs.
- **Nexo:** un robot pequeño que vuela a tu lado, en la historia y en el modo infinito. Señala los peligros que no ves, te trae alguna pieza cuando vas sin nada, te enseña el camino y te va cogiendo confianza de una partida a otra. Nada le hace daño. Se puede quitar en **Ajustes**.
- **Gravedad y antigravedad:** columnas que te suben por el aire, a ti, a los robots y a la chatarra; zonas donde todo pesa más; y carga suspendida que puedes soltar de un disparo sobre quien esté debajo. Están en el hangar y, en el modo infinito, también en la cubierta de carga y en un patio donde a ratos todo pierde su peso.
- **Modo infinito:** oleadas sin fin de sala en sala: cada partida empieza en una distinta y en todas hay una puerta de luz siempre abierta, para pasar a la siguiente cuando quieras. También lleva a los lugares de la historia que ya hayas visitado. Hay un récord que batir en cada nivel de dificultad. Cada dos oleadas eliges una mejora, que dura hasta que acaba la partida. Se abre al terminar la historia, también si vienes de la 0.1.0: tu récord sigue guardado.
  - **Enemigos nuevos:** el Cazador (violeta) embiste en línea recta, el Escolta (verde) cubre a los demás con una cúpula y el Tirador (magenta) apunta desde lejos con una línea.
  - **Generadores:** cada sala tiene uno. Acércate con chatarra, o lánzasela, y la estación pelea contigo durante 45 segundos de combate. Lo que hace depende de la sala, y mientras funciona se abre una segunda puerta.
  - **Oleadas especiales:** gravedad baja, apagón parcial, lluvia de chatarra y enjambre.
  - **Demoledor:** un minijefe blindado que vuelve cada cinco oleadas. Arráncale las placas con piezas pesadas; sin ellas cambia de ataque y se cubre.

> **Sin destripes:** `data/campaign_es.json`, `data/campaign_en.json`, `assets/voices` y `docs/historia-biblia.md` contienen la historia entera, con los finales, y el resto de `docs/` cuenta partes. No los abras si quieres descubrirla jugando.

## Cómo se juega

- La chatarra que orbita te protege: un disparo enemigo destruye la pieza más ligera en lugar de herirte.
- Cuanta más carga llevas, más daño haces al lanzar, pero te mueves más despacio.
- Si te pasas de la capacidad, el vórtice estalla al cabo de unos segundos: te hiere y lo suelta todo.
- Si algo se pone rojo, está a punto de atacar: muévete.
- Si caes en la historia, repites solo ese combate.

| Acción | Android | Windows (teclado y ratón) | Mando |
|---|---|---|---|
| Moverte | Pulgar izquierdo, en cualquier punto de su lado | W A S D | Stick izquierdo |
| Mirar y apuntar | Arrastra el pulgar derecho | Ratón | Stick derecho |
| Absorber | Botón ABSORBER | Clic derecho | LT |
| Lanzar | Botón LANZAR | Clic izquierdo | RT |
| Seguir leyendo | Toca la pantalla | Clic izquierdo, Intro o espacio | A |
| Saltar una escena o conversación | Botón SALTAR | Tab, o el botón SALTAR | Y |
| Pausa y ajustes | Botón o gesto de volver atrás | Esc | Start |
| Pantalla completa o ventana | | F11, o Alt e Intro | |

En Android el mando solo sirve para los menús y los textos: se juega con la pantalla táctil.

### Dificultad

El juego la pregunta al empezar una partida nueva y al entrar en el modo infinito. «Continuar» no pregunta: sigue con la última que elegiste.

| Nivel | Daño que recibes | Aviso antes de atacar | Descanso entre ataques | Aguante de los enemigos |
|---|---|---|---|---|
| Fácil | Mucho menos | Mucho más largo | Mucho más largo | Menos |
| Medio fácil | Menos | Algo más largo | Algo más largo | Un poco menos |
| **Medio** | Normal | Normal | Normal | Normal |
| Medio difícil | Más | Algo más corto | Algo más corto | Un poco más |
| Difícil | Mucho más | Más corto | Más corto, y te apuntan más a la vez | Más |

- **En la historia** la cambias cuando quieras, en **Ajustes** o desde la pausa. Vale desde el próximo combate o intento. La historia y sus finales son los mismos en todos los niveles.
- **En el modo infinito** no cambia hasta que acaba la partida, y cada nivel tiene su propio récord. El que ya tenías es el de Medio.
- Si pierdes dos veces seguidas el mismo combate, puedes bajarla ahí mismo. Nunca baja sola.
- La sobrecarga de tu vórtice hiere igual en todos.

### Con una sola mano, o sin ratón

Antes de la primera partida el juego pregunta cómo vas a jugar: con las dos manos, solo con la izquierda o solo con la derecha. En Windows hay una respuesta más, **Solo teclado**, pensada para un portátil sin ratón: valen las teclas de las dos manos. Menos con las dos manos en el móvil o con ratón, la vista gira y el guante absorbe por sí solos, y tú te mueves y lanzas:

| Acción | Android, un dedo | Windows, mano izquierda | Windows, mano derecha |
|---|---|---|---|
| Moverte | Arrastra el dedo por cualquier parte | W A S D | Flechas |
| Lanzar | Toque corto en cualquier parte | Espacio | Intro |
| Seguir leyendo | Toca la pantalla | Espacio | Intro |
| Saltar una escena o conversación | Botón SALTAR | Tab | Supr |
| Pausa y ajustes | Botón, en el lado de tu mano | Esc | Retroceso |

### Ajustes

En **Ajustes** cambias la [dificultad](#dificultad), la calidad y los volúmenes, y reduces los destellos. En **Ajustes > Controles**, según con qué juegues:

- **Manos**: las dos, solo la izquierda o solo la derecha. En Windows, con ratón, solo el teclado o una de las dos.
- **Lanzamiento automático**: el guante lanza por sí solo cuando tienes un enemigo a tiro. También con las dos manos. El juego lo pregunta antes de la primera partida.
- **Botones**: su tamaño en la pantalla, del 80 al 150 %.
- **Cambiar lados**: los botones a la izquierda y el movimiento a la derecha.
- **Vibración** del móvil. Está apagada hasta que digas que sí.
- **Sensibilidad** al mirar.

En **Ajustes > Comodidad**:

- **Modo cómodo**: suaviza la cámara, quita los temblores y la cámara lenta, y baja brillos y destellos. La dificultad y los récords son los mismos.
- **Campo de visión**: 85, 95 o 105 grados. Si te marea, prueba otro.
- **Recordar descansos**: cada 15, 30 o 60 minutos, o nunca. Viene en 30, y en 15 con el modo cómodo.

En Windows, en **Ajustes > Pantalla**:

- **Pantalla completa**, o en una ventana.
- **Límite de fotogramas**: 30, 60, 120 o sin límite. Con menos, el ordenador trabaja y se calienta menos.
- **Resolución automática**: si el juego va lento, la imagen baja un poco de resolución. Los textos no cambian. Viene encendida si la gráfica es la del procesador.

En Android, en **Ajustes > Pantalla**:

- **Fotogramas**: 30, 60 o 120 por segundo, si tu pantalla llega. Con 60 va fluido y fresco. Con 120 se ve más suave, pero gasta más batería y el móvil se calienta más. Si no llega a 120, el juego te avisa y sigue a 60 fijos.
- **Resolución automática**: si el juego va lento, la imagen baja un poco de resolución y luego vuelve sola. Los textos no cambian. Viene encendida.

**Medidor:** en **Ajustes** puedes ver los fotogramas por segundo mientras juegas. **Copiar resumen** deja en el portapapeles cómo de fluido ha ido en cada sala, con la calidad, el límite y la gráfica de tu aparato, para pegarlo donde quieras. Se guarda solo en tu aparato: el juego no envía nada.

Todo se puede cambiar también desde la pausa. El entrenamiento se salta desde ahí.

## Instalación

Descarga los archivos solo de la página [Releases](https://github.com/Egt17baa/EgtJu/releases) de este repositorio y [comprueba su hash](#comprobar-la-descarga).

### Android

Necesitas Android 15 o posterior y un móvil de 64 bits (arm64).

1. Descarga `vortice.apk` y ábrelo.
2. Android avisará de que el navegador o el gestor de archivos no puede instalar aplicaciones desconocidas. Es normal fuera de Google Play: da permiso a esa aplicación y vuelve atrás. Después de instalar puedes quitárselo.
3. Play Protect puede decir que no conoce al desarrollador o proponer analizar la aplicación. Si el hash coincide, puedes elegir instalar de todos modos. Si te dice que la aplicación es **dañina**, no la instales y abre una incidencia.

La aplicación solo usa un permiso, el de vibrar (`VIBRATE`), que Android concede sin preguntar. La vibración viene apagada: solo funciona si la activas en los ajustes. No pide ningún otro permiso.

**Actualizar.** Instala la versión nueva encima de la anterior, sin desinstalar: conservas tu partida, tu récord y tus ajustes. Android solo lo permite si las dos están firmadas con la misma clave. La 0.1.0, la 0.2.0, la 0.3.1, la 0.4.0, la 0.6.x y la 0.7.0 usan la misma, que es provisional. Al pasar a una versión firmada con la definitiva verás un error de conflicto: tendrás que desinstalar primero, y **eso borra tu partida, tu récord y tus ajustes**.

### Windows

Hecho para Windows 11 de 64 bits (x86-64). No hay instalador: descarga `vortice.exe` y ábrelo.

SmartScreen mostrará «Windows protegió su PC», porque el archivo no lleva una firma digital de pago. Si el hash coincide, pulsa **Más información** y luego **Ejecutar de todas formas**.

La partida, el récord y los ajustes se guardan en `%APPDATA%\Godot\app_userdata\Vórtice`. Para actualizar, cambia el `.exe` por el nuevo. Para desinstalar, borra el `.exe` y esa carpeta.

## Comprobar la descarga

Cada archivo tiene al lado otro acabado en `.sha256` con su huella. Calcula la tuya y compárala: si cambia un solo carácter, no lo abras.

**Windows**, en PowerShell (da igual que salga en mayúsculas):

```powershell
Get-FileHash .\vortice.exe -Algorithm SHA256
```

O en el símbolo del sistema:

```bat
certutil -hashfile vortice.exe SHA256
```

**Android**, con un gestor de archivos que calcule SHA-256, o en una terminal como Termux:

```sh
sha256sum vortice.apk
```

También puedes comprobar el APK en un ordenador antes de pasarlo al móvil.

El hash indica que la descarga es la misma que se publicó. No protege si alguien cambia a la vez el archivo y su hash en la página.

## Privacidad

El juego no se conecta a internet, no tiene cuentas, telemetría ni publicidad, y no recoge ningún dato. La partida, el récord y los ajustes no salen de tu dispositivo.

## Compilar

Necesitas Linux, [Godot 4.8-stable](https://godotengine.org/download/archive/) como `godot` en el PATH, con sus plantillas de exportación, y Python 3. Para Android, además, JDK 21 y el SDK de Android (plataforma 36 y build-tools 36), configurados en Godot. La variable `ANDROID_HOME` indica dónde está el SDK; si falta, se usa `/opt/android-sdk`.

```sh
tools/test.sh               # pruebas
tools/check_look.sh         # dibuja robots y piezas sueltas y mide lo que hay que ver en ellos (necesita xvfb)
tools/build.sh windows      # build/vortice.exe
tools/build.sh android      # build/vortice.apk
tools/verify_builds.sh      # comprueba los dos paquetes
tools/smoke_test.sh DIR     # arranca el contenido de los dos en cada sala y guarda capturas
tools/play_campaign.sh       # un robot juega la historia entera; sin argumentos, explica cómo
```

`build.sh` verifica cada paquete, crea su `.sha256` y borra el resultado si algo falla. Cada paquete lleva dentro el commit del que sale, y `verify_builds.sh` rechaza los que no son del commit actual.

En cada *push* y *pull request*, [GitHub Actions](.github/workflows/checks.yml) comprueba las licencias de los recursos, pasa las pruebas y exporta la versión de Windows y el paquete de datos de Android, sin ninguna clave y sin publicar nada.

Al publicar, sube junto a los paquetes sus `.sha256` y los archivos `LICENSE` y `THIRD_PARTY_LICENSES.txt`, que `build.sh` deja también en `build/`.

### Firma del APK

Sin configurar nada sale un APK de depuración, que solo sirve para probar. El que se reparte necesita una clave. Créala una vez, **fuera del repositorio**:

```sh
keytool -genkeypair -keystore ~/vortice.keystore -alias vortice \
  -keyalg RSA -keysize 4096 -validity 10000
```

Y pásala con variables de entorno al compilar:

```sh
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH=~/vortice.keystore
export GODOT_ANDROID_KEYSTORE_RELEASE_USER=vortice
read -rs GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD
export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD
tools/build.sh android
```

- Guarda una copia de la clave y de su contraseña en un lugar seguro. Sin ellas no podrás publicar actualizaciones que se instalen encima.
- Nunca las subas a GitHub.
- **Mientras se exporta, la contraseña es visible en la lista de procesos** (`ps`), porque Godot se la pasa a Gradle como argumento. Firma solo en un ordenador donde no haya otros usuarios ni programas en los que no confíes.
- Antes de publicar, `tools/verify_builds.sh` debe acabar en `all checks passed`. También muestra la huella del certificado con el que está firmado el APK.

## Licencia

Vórtice es software libre bajo la [GNU AGPL-3.0](LICENSE). Puedes usarlo, estudiarlo, modificarlo y compartirlo. Si distribuyes una versión modificada, o la ofreces a través de una red, tienes que dar también su código con la misma licencia.

Los shaders, muchos de los sonidos y la mayoría de los modelos nuevos se generan con código de este repositorio; los modelos, con [Blender](https://www.blender.org). El resto es de otros autores:

- **Parte del personaje, los robots y los objetos, la textura del núcleo del reactor, animaciones y otros sonidos:** «[Third Person Shooter Demo](https://github.com/godotengine/tps-demo)» de Godot Engine, de Juan Linietsky y Fernando Miguel Calabró, con licencia [CC-BY 3.0](https://creativecommons.org/licenses/by/3.0/). Muchos de sus materiales los cedió [GameTextures.com](https://gametextures.com).
- **Música:** Christian Fernando Perucchi, de la misma demostración y con la misma licencia.
- **Paredes, suelos y puertas:** [Modular SciFi MegaKit](https://quaternius.com/packs/modularscifimegakit.html), de Quaternius, con licencia CC0 1.0.
- **Rocas y su suelo:** modelos de [Poly Haven](https://polyhaven.com), con licencia CC0 1.0.
- **Arañazos, suciedad y desgaste:** superficies de [ambientCG](https://ambientcg.com), de Lennart Demes, con licencia CC0 1.0.
- **Voces:** hechas con IA de [ElevenLabs](https://elevenlabs.io), con un plan de pago. No están bajo la AGPL, sino bajo los [términos de ese servicio](https://elevenlabs.io/terms-of-use): si compartes una versión tuya, léelos o quita `assets/voices` y `data/voice_lengths.json`.
- **Letra:** [Chakra Petch](https://github.com/google/fonts/tree/main/ofl/chakrapetch), de Cadson Demak, con licencia [SIL Open Font License 1.1](https://openfontlicense.org).

Todos menos la letra están modificados para Vórtice. El origen exacto y los cambios están en el `SOURCE.txt` de cada carpeta de `assets/`, y los créditos, también dentro del juego.

Los paquetes incluyen el motor [Godot](https://godotengine.org/license), con licencia MIT, y componentes de terceros con las suyas. Todos los avisos están en [THIRD_PARTY_LICENSES.txt](THIRD_PARTY_LICENSES.txt), que también va dentro de cada paquete. Si cambian la versión de Godot o los recursos, se regenera con:

```sh
godot --headless --path . -s res://tools/third_party_licenses.gd
```
