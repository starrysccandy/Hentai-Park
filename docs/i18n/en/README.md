[한국어](../../../README.md) · [简体中文](../zh-Hans/README.md) · [繁體中文](../zh-Hant/README.md) · [日本語](../ja/README.md) · [English](README.md) · [Español](../es/README.md) · [Русский](../ru/README.md) · [العربية](../ar/README.md)

> **Choose a version** · [Park Swift · iPhone, iPad and Mac](https://github.com/starrysccandy/Hentai-Park/blob/preview/ko-native/README.md#install-swift) (`preview/ko-native`) · [Classic Flutter · iOS and Android](#install-source) (`main`)
>
> Both editions build from source. Use distinct bundle identifiers to keep both iOS apps. Download links below point to the upstream project.
>
> The editions are maintained on separate branches. The YAS playback fix is in the Park Swift branch, and playback was verified on an iPhone with build 107. [Fix commit `9b967e0`](https://github.com/starrysccandy/Hentai-Park/commit/9b967e002541f58bd3ab642f159c65b8ad6261f5)

<p align="center"><img src="../../images/banner.svg" alt="HentaiPark · 18+" width="100%"></p>

<p align="center"><strong>An adult content client. Discover, read, watch and collect in one place.</strong></p>

<p align="center">Browse doujinshi, hentai anime, JAV, photo galleries, videos, novels and games, then pick up where you left off.</p>

<p align="center">
  <a href="https://github.com/twobirdsfly/Hentai-Park/releases/latest"><img src="https://img.shields.io/github/v/release/twobirdsfly/Hentai-Park?label=Upstream&amp;color=C96442" alt="Upstream download"></a>
  <img src="https://img.shields.io/badge/18%2B-Adult_content-C96442" alt="18+">
  <img src="https://img.shields.io/badge/Android_7.0%2B-333333" alt="Android 7.0+">
</p>

<p align="center"><a href="#build-92">What’s new</a> · <a href="#install-source">Install from source</a> · <a href="https://github.com/twobirdsfly/Hentai-Park/releases/latest">Upstream download</a> · <a href="#screenshots">Product demo</a> · <a href="#features">Features</a> · <a href="#faq">FAQ</a> · <a href="https://github.com/starrysccandy/Hentai-Park/issues">Feedback</a></p>

> **18+** Adults only, where permitted by local law. Content comes from third-party sites; HentaiPark does not host it.

<a id="build-92"></a>

## What’s new in the starrysccandy edition · iOS build 92

This edition builds on [HentaiPark v0.15.6](https://github.com/twobirdsfly/Hentai-Park/tree/v0.15.6). **Download links point to upstream releases.** [Install from source](#install-source)

- To save **favorite sites**, go to **Discover → All sites → View all** and tap ☆ beside a site. Shortcuts appear in the order you add them. Tap a name to open the site or ★ to remove it from favorites.
- **Hitomi.la** shows Korean works by default in Popular and Latest. Tap ↖ beside a search suggestion to add another tag, or choose **Select tags** on a work’s details page. Results match every selected tag.
- **YAS and YDC** are now built in. Once YAS detects a video, the in-app web view shows only the player. YDC supports search, sorting, and HLS and MP4 playback.
- The app now asks whether to remove **discontinued official plugins** only during a manual update check. This prompt no longer appears at launch or when you return to the app.
- **iOS builds** now work with Xcode 27.1. The app also accepts whole numbers such as `2.0` when WebKit reports plugin API versions and file sizes.

<a id="install-source"></a>

## Install from source

[macOS · Web](#build-macos) · [iOS · IPA](#build-ios) · [Android · APK](#build-android) · [Windows · EXE / ZIP](#build-windows)

Clone this repository once with Git. If you already have a copy, run the steps for your platform from the folder containing `pubspec.yaml`. Windows and Web use separate clients, so their features can differ from the Flutter app.

```sh
git clone --branch main --single-branch https://github.com/starrysccandy/Hentai-Park.git Hentai-Park-Flutter
cd Hentai-Park-Flutter
```

<a id="build-macos"></a>

### macOS · Web

On macOS, `main` provides the web client. For a native Mac app, choose Park Swift. Use **Node.js 24.x starting at 24.22.3** and **pnpm 10.33.2**. The web build rejects Node.js 26.

```sh
pnpm --dir clients/web install --frozen-lockfile
pnpm --dir clients/web build
pnpm --dir clients/web --filter @hentai-park/browser-worker exec playwright install chromium
pnpm --dir clients/web start
```

Keep Terminal open and visit `http://127.0.0.1:8787` on the same Mac. Stop with `Ctrl+C`. Next time, run only `pnpm --dir clients/web start`. Local data lives in `clients/web/data/`.

<a id="build-ios"></a>

### Build this edition for iOS on a Mac

Install Git, [Flutter and the iOS tools](https://docs.flutter.dev/platform-integration/ios/setup), Python 3 and Node.js on your Mac. We verified build 92 with Flutter 3.47.7, Xcode 27.1, CocoaPods 1.17.0 and Node.js 26. Run `flutter doctor -v` to check your Xcode and CocoaPods setup.

```sh
flutter pub get
flutter build ios --release --no-codesign --build-number=92 --no-pub
IOS_SIGNED=false node tools/platform_build.mjs package ios arm64
(cd test/distribution && shasum -a 256 -c *.ipa.sha256)
```

The **unsigned IPA** and its SHA-256 checksum are in `test/distribution/`. The last command prints `OK` if the checksum matches. The `87` in the filename comes from `pubspec.yaml`. The app built above has build number `92`.

**Sign the IPA** before installing it on an iPhone or iPad. To run from source, open Xcode with `open ios/Runner.xcworkspace`, check the Team and Bundle Identifier in [Runner’s signing settings](https://docs.flutter.dev/deployment/ios), select your connected device and run the app.

[Build and packaging details](../../DEVELOPMENT.md#ios-构建)

<a id="build-android"></a>

### Android 7.0+ · APK

Follow the [Android setup guide](https://docs.flutter.dev/platform-integration/android/setup) with Flutter 3.47.7, JDK 17, Android SDK 36 and Platform-Tools. Add `adb` to your PATH. Enable USB debugging, connect your phone and authorize the computer.

```sh
flutter pub get
flutter build apk --debug
adb install -r build/app/outputs/flutter-apk/app-debug.apk
```

The last command installs a debug APK on the connected device. If the installed app uses another signing key, back up your data before uninstalling it. A [release APK](https://docs.flutter.dev/deployment/android) requires your own signing configuration in `android/key.properties`.

<a id="build-windows"></a>

### Windows 10 / 11 · x64 / ARM64

.NET 10 SDK · Windows SDK 10.0.19041.0+ · Node.js 22+ · WebView2 Evergreen Runtime · Inno Setup 6 (EXE)

Run this in PowerShell on Windows. For an ARM64 PC, replace `x64` with `arm64`.

```powershell
node clients/windows/scripts/package-release.mjs package x64
```

Run the `.exe` with `-setup` in its name under `test/distribution/`. For the portable version, extract the entire `-portable` ZIP and open `HentaiPark.exe`. To build only the ZIP, omit Inno Setup and append `--skip-installer` to the command.

## Upstream downloads and platforms

**[Download this fork](https://github.com/starrysccandy/Hentai-Park/blob/main/README.md#download)**

**[Upstream download](https://github.com/twobirdsfly/Hentai-Park/releases/latest)**

**We recommend the Android phone app for everyday use.** Android phones are the only devices on which we’ve tested functionality, interface layout and interactions. Windows and iOS still lack some Android features.

- **Android 7.0+** — Most Android phones and tablets use `arm64-v8a`.
- For Windows, choose the x64 or ARM64 installer or portable ZIP for your device.
- iOS requires iOS 15 or later. IPA files must be signed before installation; see [platform differences](PLATFORMS.md#ios).
- The web version is currently a demo. We don’t recommend it as your primary client for everyday use. You can [host it yourself](../../../clients/web/DEPLOYMENT.md) for one user. Remote access requires HTTPS and an instance credential. Clients do not sync automatically.

[Platforms and installation](PLATFORMS.md)

<a id="screenshots"></a>

## Product demo

https://github.com/user-attachments/assets/d648927a-e4d6-48e8-b8c0-b77349ffd607

## Get started

1. In Discover, choose a category and browse sites, or search by work, tag, link or video code.
2. Open a work to read or watch. Add it to Favorites, or download it for offline use.
3. Resume from Home → Continue → All, and check new chapters in Favorites → Updates.

Configure sign-in under More → Sites and proxies under More → Network when needed.

<a id="features"></a>

## Features

| Feature | What you get |
| --- | --- |
| Discover and search | Filter by 2D, 3D and media type; search across sites, or jump to a work using a link or code. |
| Read and watch | Gossip articles and video; scrolling, paged and two-page comics; video episodes, speed and resume; novel bookmarks, notes and read-aloud. |
| Favorites and updates | Organize favorites, keep your progress, check new chapters and follow creators, channels or keywords. |
| Online games | Play browser games without installing packages, with fullscreen and optional virtual controls. |
| Offline and export | Download comics, videos, audio, novels, posts, article attachments and game resources; import and export CBZ, and export completed gallery chapters as PDF. |
| Rankings and image search | Browse doujinshi, anime and JAV rankings, or use an image to find candidate works. |
| Work information | Browse, search and filter work information, open original-site ranking details, and choose detail and search sites. |
| Site comments and live chat | Read comments, replies and images from supported sites, and show live chat in supported streams. |
| Translation and filters | Translate titles, chapter names, descriptions, tags, comments, text, text subtitles and live chat; current-language dictionaries take priority. Hide content by tag. |
| Privacy and backup | App lock, incognito browsing, blurred covers and screenshot blocking on supported platforms; back up favorites, progress, subscriptions and settings. |

## Supported sites and services

[View all sites, rankings and reverse image search services](SITES.md)

**Third-party plugins** are published and maintained independently by their authors. Repository recommendations in this README are for reference only. Before installing a plugin or an update, decide for yourself whether it is safe to use.

<a id="faq"></a>

## Limitations and FAQ

Tavern sends messages, character definitions, your persona and matching lorebook entries to your chosen OpenAI-compatible service. Charges may apply. Unencrypted library backups can contain saved characters and conversations. New Web exports exclude model connections, parameters and API keys. Older backups may contain them. Upgrading leaves keys in those files, so keep them private. See [Tavern and lorebooks](SITES.md).

Reading, playback, comments, subscriptions and downloads vary by site. Check what the app offers for each site. Site updates may require an app upgrade.

Image search sends images to the selected service; local image search history is unencrypted. Passwords and cookies are visible during manual sign-in, so take care when sharing your screen.

**A site will not open or content is unavailable?**

Check your connection, then sign in, confirm your age or complete site verification as prompted. Some regions may require a VPN or proxy; content and access are controlled by the original site. For supported birthday checks, the app uses the fixed date 1999-12-31 only after local adult confirmation; it does not read your real birthday.

**Can I send comments or live chat?**

Comments, replies and live chat are read-only. When a game resource site requires a reply to unlock a link, the reply is shown first and sent only after you confirm.

**How do I keep favorites and progress?**

Export or restore .parkbak under More → Backup. Restore merges data and excludes downloaded files. Site sign-in and confirmation state, including cookies, can be included optionally for use on another device. Expired or device-bound sessions may require verification again. Backups are unencrypted; store them securely. Online game saves are excluded from .parkbak. The separate in-game import/export covers localStorage only, not IndexedDB; exported files are unencrypted.

**How do I report an issue?**

Use Issues and include the app version, site and steps to reproduce. Redact accounts, cookies, tokens, backups and full signed URLs.

[Log guide](DIAGNOSTICS.md)

## Star History

<a href="https://www.star-history.com/#twobirdsfly/Hentai-Park&amp;Date">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="https://api.star-history.com/svg?repos=twobirdsfly/Hentai-Park&amp;type=Date&amp;theme=dark">
    <source media="(prefers-color-scheme: light)" srcset="https://api.star-history.com/svg?repos=twobirdsfly/Hentai-Park&amp;type=Date">
    <img alt="Stars over time" src="https://api.star-history.com/svg?repos=twobirdsfly/Hentai-Park&amp;type=Date">
  </picture>
</a>

---

[AGPL-3.0 · License](../../../LICENSE) · [Third-party notices](../../licenses/README.md) · [Platforms](PLATFORMS.md)
