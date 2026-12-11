# Crear la aplicación (exportar)

Proyecto Godot 4.3, renderer **GL Compatibility** (el más compatible: móviles
antiguos, navegador y cualquier GPU). Los presets están en
`export_presets.cfg` (ya en el repo, sin contraseñas): Web, Android, Windows,
Linux y macOS. Salida en `build/` (ignorada por git).

## Una vez
1. Godot **4.3.stable** (no .NET).
2. `Editor → Administrar plantillas de exportación → Descargar e instalar` (4.3.stable).

## Escritorio y Web (probado desde consola)
```
godot --headless --path . --export-release "Windows Desktop" build/windows/DeciBelTycoon.exe
godot --headless --path . --export-release "Linux"           build/linux/DeciBelTycoon.x86_64
godot --headless --path . --export-release "macOS"           build/macos/DeciBelTycoon.zip
godot --headless --path . --export-release "Web"             build/web/index.html
```
O desde el editor: `Proyecto → Exportar…` → preset → *Exportar proyecto*.
- Web: servir `build/web/` con cualquier servidor HTTP (no abrir con `file://`).
  Sin hilos (`thread_support=false`), así que no exige cabeceras COOP/COEP.
- macOS: sin firmar ni notarizar; para distribuir fuera de tu Mac hace falta una
  cuenta Apple Developer (`codesign/*` y `notarization/*` del preset).
- Windows: sin icono `.ico` propio (usa el de Godot); para ponerlo, `application/icon`
  y `modify_resources=true` (requiere `rcedit`).

## Android (no se pudo probar en el contenedor: no hay Android SDK)
1. Instala JDK 17 y el Android SDK (Android Studio o *command-line tools*;
   paquetes `platform-tools`, `build-tools;34.0.0`, `platforms;android-34`,
   `cmdline-tools;latest`, `cmake;3.10.2.4988404`, NDK `r23c`).
2. Godot → `Editor → Ajustes del editor → Export → Android`: rutas del SDK y de
   `keytool`/`jarsigner`, y el *debug keystore* (se crea con
   `keytool -genkeypair -v -keystore debug.keystore -storepass android -alias androiddebugkey -keypass android -keyalg RSA -keysize 2048 -validity 10000 -dname "CN=Android Debug,O=Android,C=US"`).
3. Para publicar en Play Store, un keystore propio **fuera del repo**
   (`*.keystore` está en `.gitignore`) y rellenarlo en el preset
   (`keystore/release`, `release_user`, `release_password`) solo en tu copia local.
   Formato AAB: preset Android → `gradle_build/use_gradle_build=true` +
   `Proyecto → Instalar plantilla de compilación de Android`, `export_format=1`.
4. `godot --headless --path . --export-release "Android" build/android/DeciBelTycoon.apk`
   (o ▶ "Despliegue con un clic" con el móvil por USB).

Identificador de paquete: `com.decibeltycoon.game` (cámbialo antes de publicar si
quieres otro). Versión: `config/version` en `project.godot` y `version/code`/`version/name`
en el preset de Android. Orientación: horizontal.

## iOS
Solo desde un Mac con Xcode: añade un preset *iOS* en el editor (necesita tu
Team ID y bundle id) y exporta el proyecto Xcode.
