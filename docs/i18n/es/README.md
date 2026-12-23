[한국어](../../../README.md) · [简体中文](../zh-Hans/README.md) · [繁體中文](../zh-Hant/README.md) · [日本語](../ja/README.md) · [English](../en/README.md) · [Español](README.md) · [Русский](../ru/README.md) · [العربية](../ar/README.md)

> **Elige una versión** · [Park Swift · iPhone, iPad y Mac](https://github.com/starrysccandy/Hentai-Park/blob/preview/ko-native/README.md#install-swift) (`preview/ko-native`) · [Flutter clásico · iOS y Android](#install-source) (`main`)
>
> Ambas versiones se compilan desde el código fuente. Usa identificadores de paquete distintos para conservar las dos apps en iOS. Los enlaces de descarga apuntan al proyecto original.
>
> Cada versión se mantiene en su propia rama. La corrección de reproducción de YAS está en la rama de Park Swift y se verificó en un iPhone con la compilación 107. [Commit de la corrección `9b967e0`](https://github.com/starrysccandy/Hentai-Park/commit/9b967e002541f58bd3ab642f159c65b8ad6261f5)

<p align="center"><img src="../../images/banner.svg" alt="HentaiPark · 18+" width="100%"></p>

<p align="center"><strong>Tu cliente de contenido para adultos. Descubre, lee, mira y guarda en un solo lugar.</strong></p>

<p align="center">Explora doujinshi, anime para adultos, JAV, galerías, vídeos, novelas y juegos, y retoma lo que estabas viendo.</p>

<p align="center">
  <a href="https://github.com/twobirdsfly/Hentai-Park/releases/latest"><img src="https://img.shields.io/github/v/release/twobirdsfly/Hentai-Park?label=Upstream&amp;color=C96442" alt="Descargar la versión original"></a>
  <img src="https://img.shields.io/badge/18%2B-Adult_content-C96442" alt="18+">
  <img src="https://img.shields.io/badge/Android_7.0%2B-333333" alt="Android 7.0+">
</p>

<p align="center"><a href="#build-92">Novedades</a> · <a href="#install-source">Instalar desde el código fuente</a> · <a href="https://github.com/twobirdsfly/Hentai-Park/releases/latest">Descargar la versión original</a> · <a href="#screenshots">Demostración</a> · <a href="#features">Funciones</a> · <a href="#faq">Preguntas</a> · <a href="https://github.com/starrysccandy/Hentai-Park/issues">Comentarios</a></p>

> **18+** Solo para adultos y donde lo permita la ley local. El contenido procede de sitios externos; HentaiPark no lo aloja.

<a id="build-92"></a>

## Novedades de la edición de starrysccandy · Compilación 92 para iOS

Esta edición se basa en [HentaiPark v0.15.6](https://github.com/twobirdsfly/Hentai-Park/tree/v0.15.6). **Los enlaces de descarga llevan a las versiones del proyecto original.** [Instalar desde el código fuente](#install-source)

- **Sitios favoritos**. En **Explorar → Todos los sitios → Ver todo**, pulsa ☆ junto a un sitio. Los accesos directos aparecen en el orden en que los añades. Pulsa el nombre para abrir el sitio o ★ para quitarlo de favoritos.
- **Hitomi.la** muestra obras en coreano por defecto en las listas de populares y novedades. Pulsa ↖ junto a una sugerencia para añadir otra etiqueta o elige **Seleccionar etiquetas** en la ficha de una obra. Los resultados incluyen todas las etiquetas seleccionadas.
- **YAS y YDC** vienen incluidos. Cuando YAS detecta un vídeo, la vista web de la aplicación muestra solo el reproductor. YDC permite buscar, ordenar resultados y reproducir vídeos en HLS y MP4.
- **Actualizaciones de plugins**. La aplicación solo pregunta si quieres eliminar los plugins oficiales retirados cuando buscas actualizaciones manualmente. El aviso ya no aparece al abrir la aplicación ni al volver a ella.
- **Compatibilidad con iOS**. Se corrigieron un error de compilación en Xcode 27.1 y los fallos de validación cuando WebKit devuelve la versión de la API de un plugin o el tamaño de un recurso como número de coma flotante.

<a id="install-source"></a>

## Instalar desde el código fuente

[macOS · Web](#build-macos) · [iOS · IPA](#build-ios) · [Android · APK](#build-android) · [Windows · EXE / ZIP](#build-windows)

Clona este repositorio una sola vez con Git. Si ya lo tienes, sigue los pasos de tu plataforma desde la carpeta que contiene `pubspec.yaml`. Windows y Web tienen clientes independientes y sus funciones pueden diferir de las de Flutter.

```sh
git clone --branch main --single-branch https://github.com/starrysccandy/Hentai-Park.git Hentai-Park-Flutter
cd Hentai-Park-Flutter
```

<a id="build-macos"></a>

### macOS · Web

En macOS, `main` ofrece el cliente web. Para una aplicación nativa de Mac, elige Park Swift. Usa **Node.js 24.x a partir de 24.22.3** y **pnpm 10.33.2**. La compilación web rechaza Node.js 26.

```sh
pnpm --dir clients/web install --frozen-lockfile
pnpm --dir clients/web build
pnpm --dir clients/web --filter @hentai-park/browser-worker exec playwright install chromium
pnpm --dir clients/web start
```

Mantén Terminal abierto y visita `http://127.0.0.1:8787` en el mismo Mac. Detén el servidor con `Ctrl+C`. La próxima vez solo tendrás que ejecutar `pnpm --dir clients/web start`. Los datos se guardan en `clients/web/data/`.

<a id="build-ios"></a>

### Compilar esta edición para iOS en un Mac

Instala Git, [Flutter y las herramientas de iOS](https://docs.flutter.dev/platform-integration/ios/setup), Python 3 y Node.js en el Mac. Verificamos la compilación 92 con Flutter 3.47.7, Xcode 27.1, CocoaPods 1.17.0 y Node.js 26. Ejecuta `flutter doctor -v` para comprobar la configuración de Xcode y CocoaPods.

```sh
flutter pub get
flutter build ios --release --no-codesign --build-number=92 --no-pub
IOS_SIGNED=false node tools/platform_build.mjs package ios arm64
(cd test/distribution && shasum -a 256 -c *.ipa.sha256)
```

En `test/distribution/` encontrarás el **IPA sin firmar** y su suma de verificación SHA-256. Si coincide, el último comando mostrará `OK`. El `87` del nombre de archivo procede de `pubspec.yaml`. La aplicación compilada con estos comandos lleva el número de compilación `92`.

**Firma el IPA antes de instalarlo en el dispositivo.** Para ejecutar la aplicación desde el código fuente, abre Xcode con `open ios/Runner.xcworkspace`, revisa Team y Bundle Identifier en los [ajustes de firma de Runner](https://docs.flutter.dev/deployment/ios), selecciona el dispositivo conectado y ejecuta la aplicación.

[Detalles de compilación y empaquetado](../../DEVELOPMENT.md#ios-构建)

<a id="build-android"></a>

### Android 7.0+ · APK

Sigue la [guía de configuración de Android](https://docs.flutter.dev/platform-integration/android/setup) con Flutter 3.47.7, JDK 17, Android SDK 36 y Platform-Tools. Añade `adb` al PATH. Activa la depuración USB, conecta el teléfono y autoriza el ordenador.

```sh
flutter pub get
flutter build apk --debug
adb install -r build/app/outputs/flutter-apk/app-debug.apk
```

El último comando instala el APK de depuración en el dispositivo conectado. Si la aplicación instalada tiene otra clave de firma, haz una copia de seguridad antes de desinstalarla. Para crear un [APK de publicación](https://docs.flutter.dev/deployment/android), configura tu propia clave en `android/key.properties`.

<a id="build-windows"></a>

### Windows 10 / 11 · x64 / ARM64

.NET 10 SDK · Windows SDK 10.0.19041.0+ · Node.js 22+ · WebView2 Evergreen Runtime · Inno Setup 6 (EXE)

Ejecuta el comando en PowerShell en Windows. En equipos ARM64, cambia `x64` por `arm64`.

```powershell
node clients/windows/scripts/package-release.mjs package x64
```

Ejecuta el `.exe` que contiene `-setup` en su nombre en `test/distribution/`. Para la versión portátil, extrae todo el ZIP `-portable` y abre `HentaiPark.exe`. Si solo necesitas el ZIP, omite Inno Setup y añade `--skip-installer` al final del comando.

## Descargas y plataformas del proyecto original

**[Descargar esta versión](https://github.com/starrysccandy/Hentai-Park/blob/main/README.md#download)**

**[Descargar la versión original](https://github.com/twobirdsfly/Hentai-Park/releases/latest)**

**Para el uso diario, recomendamos la aplicación para teléfonos Android.** Solo en teléfonos Android se han probado en dispositivos reales las funciones, la interfaz y la experiencia de uso. En Windows e iOS aún faltan algunas funciones de Android.

- **Android 7.0+** — La mayoría de los teléfonos y tabletas Android usan `arm64-v8a`.
- En Windows, elige el instalador o el ZIP portátil para x64 o ARM64 según tu dispositivo.
- iOS requiere iOS 15 o posterior. Los archivos IPA deben firmarse antes de instalarlos; consulta las [diferencias entre plataformas](PLATFORMS.md#ios).
- La versión web es una demo. Por ahora no la recomendamos como cliente principal de uso diario. Puedes [alojarla en tu servidor](../../../clients/web/DEPLOYMENT.md) para una persona. El acceso remoto requiere HTTPS y una credencial de la instancia. Los clientes no se sincronizan automáticamente.

[Plataformas e instalación](PLATFORMS.md)

<a id="screenshots"></a>

## Demostración

https://github.com/user-attachments/assets/d648927a-e4d6-48e8-b8c0-b77349ffd607

## Primeros pasos

1. En Explorar, elige una categoría y un sitio, o busca por obra, etiqueta, enlace o código.
2. Abre una obra para leerla o verla. Guárdala en Favoritos o descárgala para usarla sin conexión.
3. Retoma desde Inicio → Continuar → Todo y consulta capítulos nuevos en Favoritos → Actualizaciones.

Configura el acceso en Más → Sitios y el proxy en Más → Red cuando sea necesario.

<a id="features"></a>

## Funciones

| Función | Qué ofrece |
| --- | --- |
| Descubrir y buscar | Filtra por 2D, 3D y tipo de contenido; busca en varios sitios o abre una obra con un enlace o código. |
| Leer y ver | Artículos de cotilleos y vídeos; cómics con desplazamiento, páginas y doble página; episodios, velocidad y reanudación de vídeo; marcadores, notas y lectura de novelas en voz alta. |
| Favoritos y novedades | Organiza grupos, guarda el progreso y consulta capítulos nuevos. Sigue autores, canales o palabras clave. |
| Juegos en línea | Juega en el navegador sin instalar paquetes, con pantalla completa y controles virtuales opcionales. |
| Sin conexión y exportación | Descarga cómics, vídeos, audio, novelas, publicaciones, adjuntos de artículos y recursos de juegos. Importa y exporta CBZ y exporta capítulos completos de galerías a PDF. |
| Listas y búsqueda por imagen | Explora clasificaciones de doujinshi, anime y JAV o busca posibles obras con una imagen. |
| Información de obras | Explora, busca y filtra información de obras, abre los detalles del sitio original de los rankings y elige los sitios de detalles y búsqueda. |
| Comentarios y chat | Lee comentarios, respuestas e imágenes de los sitios compatibles y muestra el chat en directos compatibles. |
| Traducción y filtros | Traduce títulos, nombres de capítulos, descripciones, etiquetas, comentarios, textos, subtítulos de texto y chat en directo; se prioriza el diccionario del idioma actual. Oculta contenido por etiquetas. |
| Privacidad y copias | Bloqueo de la app, modo incógnito, portadas borrosas y bloqueo de capturas donde sea compatible. Copias de favoritos, progreso, suscripciones y ajustes. |

## Sitios y servicios compatibles

[Ver todos los sitios, rankings y servicios de búsqueda inversa de imágenes](SITES.md)

**Los complementos de terceros** se publican y mantienen de forma independiente por sus respectivos autores. Los repositorios recomendados en este README sirven solo de referencia. Antes de instalar un complemento o una actualización, evalúa por tu cuenta si es seguro hacerlo.

<a id="faq"></a>

## Limitaciones y preguntas

La taberna envía los mensajes, la definición del personaje, tu perfil de rol y las entradas pertinentes del libro de mundo al servicio compatible con OpenAI que elijas. Puede haber cargos. Las copias de la biblioteca no están cifradas y pueden incluir personajes y conversaciones. Las nuevas copias web excluyen las conexiones, los parámetros y las claves API del modelo. Las copias antiguas pueden contenerlos. Las claves siguen en esos archivos tras actualizar. Guárdalos en privado. Consulta [la taberna y los libros de mundo](SITES.md).

La lectura, reproducción, comentarios, suscripciones y descargas dependen de cada sitio. Consulta las opciones disponibles en la app. Las actualizaciones de sitios pueden exigir actualizar la app.

La búsqueda por imagen envía imágenes al servicio elegido; el historial local no está cifrado. Las contraseñas y cookies son visibles al iniciar sesión manualmente; ten cuidado al compartir pantalla.

**¿No puedes abrir un sitio o contenido?**

Comprueba la conexión y sigue las indicaciones para iniciar sesión, confirmar tu edad o superar la verificación del sitio. En algunas regiones puede ser necesario un VPN o proxy; el sitio original controla el contenido y los permisos. Las comprobaciones de cumpleaños compatibles usan la fecha fija 1999-12-31 solo tras confirmar la mayoría de edad en el dispositivo; no leen tu fecha real.

**¿Puedo enviar comentarios o chat?**

Los comentarios, respuestas y chat son de solo lectura. Si un recurso de juego requiere una respuesta para desbloquearse, se muestra el texto y solo se envía tras tu confirmación.

**¿Cómo guardo favoritos y progreso?**

Exporta o restaura .parkbak en Más → Copia de seguridad. La restauración combina los datos y excluye las descargas. Puedes incluir opcionalmente el estado de acceso y confirmación de los sitios, incluidas las cookies, para usarlo en otro dispositivo. Las sesiones caducadas o vinculadas al dispositivo pueden requerir una nueva verificación. Las copias no están cifradas; guárdalas de forma segura. Las partidas en línea no se incluyen en .parkbak. La importación y exportación del juego solo abarca localStorage, no IndexedDB; los archivos exportados no están cifrados.

**¿Cómo informo de un problema?**

Usa Issues e indica versión, sitio y pasos. Oculta cuentas, cookies, tokens, copias y URL firmadas completas.

[Guía de registros](DIAGNOSTICS.md)

## Star History

<a href="https://www.star-history.com/#twobirdsfly/Hentai-Park&amp;Date">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="https://api.star-history.com/svg?repos=twobirdsfly/Hentai-Park&amp;type=Date&amp;theme=dark">
    <source media="(prefers-color-scheme: light)" srcset="https://api.star-history.com/svg?repos=twobirdsfly/Hentai-Park&amp;type=Date">
    <img alt="Estrellas a lo largo del tiempo" src="https://api.star-history.com/svg?repos=twobirdsfly/Hentai-Park&amp;type=Date">
  </picture>
</a>

---

[AGPL-3.0 · Licencia](../../../LICENSE) · [Avisos de terceros](../../licenses/README.md) · [Plataformas](PLATFORMS.md)
