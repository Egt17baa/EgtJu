# Vórtice

Juego de acción 3D neón en tercera persona para Android y Windows. Estás en una azotea, de noche, y llevas un agujero negro contigo: absorbe chatarra, haz que orbite a tu alrededor y lánzala contra los drones.

Gratis, sin anuncios, sin compras y sin ánimo de lucro.

**Estado:** prototipo 0.1.0. Un jugador, una azotea, un tipo de dron y oleadas sin fin, con récord local. El cooperativo vendrá después.

## Cómo se juega

- La chatarra que orbita te protege: un disparo enemigo destruye la pieza más ligera en lugar de herirte.
- Cuanta más carga llevas, más daño haces al lanzar, pero te mueves más despacio.
- Si te pasas de la capacidad, el vórtice estalla a los 2 segundos: te hiere y lo suelta todo.

| Acción | Android | Windows (teclado y ratón) | Mando |
|---|---|---|---|
| Moverte | Pulgar izquierdo, en cualquier punto de su lado | W A S D | Stick izquierdo |
| Mirar y apuntar | Arrastra el pulgar derecho | Ratón | Stick derecho |
| Absorber | Botón ABSORBER | Clic derecho | LT |
| Lanzar | Botón LANZAR | Clic izquierdo | RT |
| Pausa y ajustes | Botón o gesto de volver atrás | Esc | Start |

En los ajustes puedes cambiar la calidad, la sensibilidad y el volumen, y **reducir los destellos**. El juego tiene luces y destellos intensos: actívalo si te molestan. Si eres fotosensible, ten en cuenta que esa opción los reduce, pero no los elimina.

## Instalación

Descarga los archivos solo de la página [Releases](https://github.com/Egt17baa/EgtJu/releases) de este repositorio y [comprueba su hash](#comprobar-la-descarga).

### Android

Necesitas Android 15 o posterior y un móvil de 64 bits (arm64).

1. Descarga `vortice.apk` y ábrelo.
2. Android avisará de que el navegador o el gestor de archivos no puede instalar aplicaciones desconocidas. Es normal fuera de Google Play: da permiso a esa aplicación y vuelve atrás. Después de instalar puedes quitárselo.
3. Play Protect puede decir que no conoce al desarrollador o proponer analizar la aplicación. Si el hash coincide, puedes elegir instalar de todos modos. Si te dice que la aplicación es **dañina**, no la instales y abre una incidencia.

La aplicación no pide ningún permiso.

**Actualizar.** Instala la versión nueva encima de la anterior. Android solo lo permite si las dos están firmadas con la misma clave. Los prototipos usan una clave provisional, así que al pasar a una versión firmada con la definitiva verás un error de conflicto: tendrás que desinstalar primero, y **eso borra tu récord y tus ajustes**.

### Windows

Hecho para Windows 11 de 64 bits (x86-64). No hay instalador: descarga `vortice.exe` y ábrelo.

SmartScreen mostrará «Windows protegió su PC», porque el archivo no lleva una firma digital de pago. Si el hash coincide, pulsa **Más información** y luego **Ejecutar de todas formas**.

El récord y los ajustes se guardan en `%APPDATA%\Godot\app_userdata\Vórtice`. Para desinstalar, borra el `.exe` y esa carpeta.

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

El juego no se conecta a internet, no tiene cuentas, telemetría ni publicidad, y no recoge ningún dato. El récord y los ajustes no salen de tu dispositivo.

## Compilar

Necesitas Linux, [Godot 4.8-stable](https://godotengine.org/download/archive/) como `godot` en el PATH, con sus plantillas de exportación, y Python 3. Para Android, además, JDK 21 y el SDK de Android (plataforma 36 y build-tools 36), configurados en Godot. La variable `ANDROID_HOME` indica dónde está el SDK; si falta, se usa `/opt/android-sdk`.

```sh
tools/test.sh               # pruebas
tools/build.sh windows      # build/vortice.exe
tools/build.sh android      # build/vortice.apk
tools/verify_builds.sh      # comprueba los dos paquetes
tools/smoke_test.sh DIR     # arranca el contenido de los dos y guarda capturas
```

`build.sh` verifica cada paquete, crea su `.sha256` y borra el resultado si algo falla. Cada paquete lleva dentro el commit del que sale, y `verify_builds.sh` rechaza los que no son del commit actual.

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

Los shaders, parte de los modelos y la mayoría de los sonidos se generan con código de este repositorio. El resto de modelos, texturas, sonidos y la música son de otros autores, con licencias CC-BY 3.0 y CC0: sus créditos están en la carpeta de cada uno, dentro de `assets/`, y en los créditos del juego. Los paquetes incluyen el motor [Godot](https://godotengine.org/license), con licencia MIT, y componentes de terceros con las suyas. Todos los avisos están en [THIRD_PARTY_LICENSES.txt](THIRD_PARTY_LICENSES.txt), que también va dentro de cada paquete. Si cambia la versión de Godot, se regenera con:

```sh
godot --headless --path . -s res://tools/third_party_licenses.gd
```
