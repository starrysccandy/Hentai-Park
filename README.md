[한국어](README.md) · [简体中文](docs/i18n/zh-Hans/README.md) · [繁體中文](docs/i18n/zh-Hant/README.md) · [日本語](docs/i18n/ja/README.md) · [English](docs/i18n/en/README.md) · [Español](docs/i18n/es/README.md) · [Русский](docs/i18n/ru/README.md) · [العربية](docs/i18n/ar/README.md)

<p align="center"><img src="docs/images/banner.svg" alt="HentaiPark · 18+" width="100%"></p>

<p align="center"><strong>성인 콘텐츠를 한곳에서. 탐색, 감상, 독서와 즐겨찾기까지.</strong></p>

<p align="center">동인지, 성인 애니메이션, JAV, 화보, 영상, 소설과 게임을 둘러보고 보던 곳에서 이어 보세요.</p>

<p align="center">
  <a href="https://github.com/twobirdsfly/Hentai-Park/releases/latest"><img src="https://img.shields.io/github/v/release/twobirdsfly/Hentai-Park?label=Upstream&amp;color=C96442" alt="원본 다운로드"></a>
  <img src="https://img.shields.io/badge/18%2B-Adult_content-C96442" alt="18+">
  <img src="https://img.shields.io/badge/Android_7.0%2B-333333" alt="Android 7.0+">
</p>

<p align="center"><a href="#download">수정판 다운로드</a> · <a href="#choose-version">버전 선택</a> · <a href="#swift-test-v0200">Swift v0.20.0 시험판</a> · <a href="#install-source">소스에서 설치</a> · <a href="https://github.com/twobirdsfly/Hentai-Park/releases/latest">원본 다운로드</a> · <a href="#screenshots">제품 소개</a> · <a href="#features">기능</a> · <a href="#faq">FAQ</a> · <a href="https://github.com/starrysccandy/Hentai-Park/issues">문제 제보</a></p>

> **18+** 현지 법률이 허용하는 성인만 이용할 수 있습니다. 콘텐츠는 외부 사이트에서 제공하며 HentaiPark는 원본 콘텐츠를 호스팅하지 않습니다.

<a id="choose-version"></a>

## 설치할 버전 고르기

iPhone·iPad에서는 **Swift 시험판**, **기존 Swift**, **Flutter** 중 원하는 버전을 선택하세요. Mac에서는 Swift 앱을 설치하거나 브라우저로 웹 버전을 사용할 수 있습니다.

| 버전 | 소스 브랜치 | 이런 분께 권합니다 | 설치 안내 |
| --- | --- | --- | --- |
| **Park Swift 최신 소스** · v0.20.0 기반 | [`test/ko-native-v0.20.0`](https://github.com/starrysccandy/Hentai-Park/tree/test/ko-native-v0.20.0) | 설정 검색과 여러 사이트의 상태 확인을 사용하려면 | [iPhone·iPad·Mac 소스 빌드](https://github.com/starrysccandy/Hentai-Park/blob/test/ko-native-v0.20.0/README.md#install-swift) |
| **Park Swift 기존 시험판** · v0.18.1 기반 | [`test/ko-native-v0.18.1`](https://github.com/starrysccandy/Hentai-Park/tree/test/ko-native-v0.18.1) | 배포된 IPA 또는 Mac ZIP과 같은 버전을 사용하려면 | [iPhone·iPad·Mac 시험판 빌드](https://github.com/starrysccandy/Hentai-Park/blob/test/ko-native-v0.18.1/README.md#install-swift) |
| **Park Swift** · 0.17.1 기반 | [`preview/ko-native`](https://github.com/starrysccandy/Hentai-Park/tree/preview/ko-native) | 홈에서 사이트 순서를 직접 바꾸고, 탐색에서 여러 사이트의 영상을 카드로 넘겨 보고 싶다면 | [iPhone·iPad와 Mac에 Swift 설치](https://github.com/starrysccandy/Hentai-Park/blob/preview/ko-native/README.md#install-swift) |
| **기존 HentaiPark** · Flutter 0.15.6 기반 | [`main`](https://github.com/starrysccandy/Hentai-Park/tree/main) | 기존 화면과 사용 방식을 유지하거나 Android에서 이용하려면 | [다운로드](#download) · [Flutter 소스 받기](#install-source) |

기존 Park Swift의 **야x닷컴(yas) 재생 수정**은 `preview/ko-native`에 반영됐으며, iPhone에서 빌드 107로 재생을 확인했습니다. [수정 커밋 `9b967e0`](https://github.com/starrysccandy/Hentai-Park/commit/9b967e002541f58bd3ab642f159c65b8ad6261f5)

**다른 환경** · [Mac에서 웹으로 실행](#build-macos) · [Windows 설치](#build-windows)

수정판은 아래에서 받거나 [소스에서 빌드](#install-source)할 수 있습니다. 이 페이지의 **원본 다운로드**는 [원작자 배포 페이지](https://github.com/twobirdsfly/Hentai-Park/releases/latest)로 연결됩니다.

> **두 앱을 함께 쓰려면** iPhone·iPad에 Swift 앱을 설치하기 전에 [서명 설정](https://github.com/starrysccandy/Hentai-Park/blob/preview/ko-native/README.md#swift-ios)에서 기존 Flutter 앱과 다른 Bundle Identifier를 지정하세요. 두 앱의 데이터는 따로 저장됩니다.

<a id="download"></a>

## 수정판 다운로드

**아래 Swift 설치 파일은 v0.18.1입니다.** [Swift v0.20.0 시험판](#swift-test-v0200)과 이번 Flutter 플러그인 변경을 사용하려면 각 브랜치의 소스를 빌드하세요.

| 플랫폼 | 파일 | 설치 방법 |
| --- | --- | --- |
| **Android** | [ARM64 APK](https://github.com/starrysccandy/Hentai-Park/releases/download/ko-0.15.6-93/HentaiPark-0.15.6-93-android-arm64-v8a.apk) · [32비트 ARM APK](https://github.com/starrysccandy/Hentai-Park/releases/download/ko-0.15.6-93/HentaiPark-0.15.6-93-android-armeabi-v7a.apk) · [x86-64 APK](https://github.com/starrysccandy/Hentai-Park/releases/download/ko-0.15.6-93/HentaiPark-0.15.6-93-android-x86_64.apk) | 대부분의 Android 폰에서는 **ARM64** 파일을 받아 엽니다. |
| **iPhone·iPad** | [Swift IPA](https://github.com/starrysccandy/Hentai-Park/releases/download/ko-0.15.6-93/ParkSwift-0.18.1-110-ios-arm64-unsigned.ipa) · [Flutter IPA · 빌드 94](https://github.com/starrysccandy/Hentai-Park/releases/download/ko-0.15.6-94/HentaiPark-0.15.6-94-ios-arm64-unsigned.ipa) | 두 IPA 모두 **미서명**입니다. 기기에 맞게 서명하거나 [Xcode로 Swift 설치](https://github.com/starrysccandy/Hentai-Park/blob/test/ko-native-v0.18.1/README.md#install-swift)할 수 있습니다. |
| **macOS** | [Park Swift Mac ZIP](https://github.com/starrysccandy/Hentai-Park/releases/download/ko-0.15.6-93/ParkSwift-0.18.1-110-macos-universal.zip) | 압축을 풀고 앱을 엽니다. Apple Silicon과 Intel을 지원하는 시험판입니다. |
| **Windows x64** | [설치 EXE](https://github.com/starrysccandy/Hentai-Park/releases/download/ko-0.15.6-93/HentaiPark-0.15.6-87-windows-x64-setup-unsigned.exe) · [포터블 ZIP](https://github.com/starrysccandy/Hentai-Park/releases/download/ko-0.15.6-93/HentaiPark-0.15.6-87-windows-x64-portable-unsigned.zip) | EXE를 실행하거나 ZIP을 전부 풀고 `HentaiPark.exe`를 엽니다. |
| **Windows ARM64** | [설치 EXE](https://github.com/starrysccandy/Hentai-Park/releases/download/ko-0.15.6-93/HentaiPark-0.15.6-87-windows-arm64-setup-unsigned.exe) · [포터블 ZIP](https://github.com/starrysccandy/Hentai-Park/releases/download/ko-0.15.6-93/HentaiPark-0.15.6-87-windows-arm64-portable-unsigned.zip) | ARM 기반 Windows 기기에서 사용합니다. |
| **Web** | [웹 소스 ZIP](https://github.com/starrysccandy/Hentai-Park/archive/refs/tags/ko-0.15.6-93.zip) · [직접 호스팅 안내](clients/web/DEPLOYMENT.md) | 웹 서버를 실행한 뒤 브라우저에서 접속합니다. |

**Flutter iOS 빌드 94**에는 야x콘(ydc) 0.1.10이 포함되어 최신 목록을 불러올 때 발생하던 HTTP 500을 줄였습니다. 기존 Flutter 앱에 덮어 설치했다면 **YDC → 사이트 설정 → 관리 → 기본 제공 버전으로 되돌리기**에서 새 내장 플러그인을 적용하세요.

Android 앱의 기존 서명 키가 다르면 덮어쓰기가 제한됩니다. 설치본을 바꾸기 전에 앱 안에서 데이터를 백업하세요. Windows 파일은 미서명이며 Mac 앱은 임시 서명된 시험판입니다. 해시 파일은 [Flutter iOS 빌드 94 릴리스](https://github.com/starrysccandy/Hentai-Park/releases/tag/ko-0.15.6-94)와 [기존 배포판 릴리스](https://github.com/starrysccandy/Hentai-Park/releases/tag/ko-0.15.6-93)에서 확인할 수 있습니다.

<a id="swift-test-v0200"></a>

### Park Swift v0.20.0 한국어 시험판

[Swift 소스와 설치 방법](https://github.com/starrysccandy/Hentai-Park/blob/test/ko-native-v0.20.0/README.md#install-swift) · [원작 v0.20.0 변경 내역](https://github.com/twobirdsfly/Hentai-Park/releases/tag/v0.20.0)

- **더보기 → 설정 검색**에서 기능 이름을 입력해 해당 설정으로 이동할 수 있습니다.
- **사이트 관리**에서 여러 사이트의 접속 상태를 함께 확인하고, 통합 검색에서는 실패한 사이트만 다시 시도할 수 있습니다.
- **탐색**에서 최신순·인기순과 즐겨찾는 사이트를 선택하거나, 다 본 영상을 숨길 수 있습니다.
- **Flutter**는 `main`에 유지합니다. MissAV 0.0.22를 포함한 플러그인 18개를 갱신했습니다.

<a id="swift-test-v0181"></a>

### Park Swift v0.18.1 시험판 · 야x콘(ydc) 0.1.9

한국어 홈과 탐색, 즐겨찾는 사이트, 야x콘(ydc)·야x닷컴(yas)·Hitomi 플러그인을 [원작 v0.18.1](https://github.com/twobirdsfly/Hentai-Park/releases/tag/v0.18.1)에 옮겼습니다. **야x콘(ydc)**의 기본 사이트 주소를 18번 도메인으로 갱신했고, 영상 상세 페이지에 공개된 플레이어 주소를 재생할 때마다 확인하도록 변경했습니다. 실제 영상 두 편에서 HLS 재생 목록을 확인했습니다.

[시험판 변경 내용 및 설치 방법](https://github.com/starrysccandy/Hentai-Park/blob/test/ko-native-v0.18.1/README.md)

<a id="swift-preview"></a>

### Park Swift에서 달라진 점

- **홈**에서 즐겨찾는 사이트를 길게 눌러 옮기고, **사이트 관리**에서 사이트와 장르의 순서를 편집할 수 있습니다.
- **탐색**에서 동영상·만화·BJ 등 장르를 고를 수 있습니다. 원형 사이트 아이콘을 누르면 해당 사이트가 열립니다.
- 한국어 지원 사이트를 먼저 보여 주며, 전체 사이트도 선택할 수 있습니다. HTTP 451을 받은 사이트는 목록 아래에 따로 표시합니다.
- 사이트 이름 옆 톱니바퀴에서 인증, 도메인 변경과 플러그인 업데이트를 관리합니다. 빌드 98에서는 **야x닷컴(yas)** 목록과 다음 페이지 로딩도 수정했습니다.

[Swift 설치 방법](https://github.com/starrysccandy/Hentai-Park/blob/preview/ko-native/README.md#install-swift) · [Swift 소스](https://github.com/starrysccandy/Hentai-Park/tree/preview/ko-native) · [홈과 탐색 사용법](https://github.com/starrysccandy/Hentai-Park/blob/preview/ko-native/README.md#swift-features)

<a id="build-92"></a>

## 기존 Flutter 버전 · 0.15.6 기반

[HentaiPark v0.15.6](https://github.com/twobirdsfly/Hentai-Park/tree/v0.15.6)을 바탕으로 만든 수정판입니다. [기존 버전 설치 방법](#install-source)

- **최신 동영상**을 추가했습니다. **탐색 → 전체**의 사이트 목록 아래에서 각 사이트의 최신 영상을 볼 수 있고, 계속 내리면 다음 카드가 로드됩니다.
- **즐겨찾는 사이트**를 추가했습니다. 「탐색 → 모든 사이트 → 모두 보기」에서 사이트 옆의 ☆를 누르면 추가한 순서대로 바로가기가 생깁니다. 이름을 누르면 사이트가 열리고 ★를 누르면 즐겨찾기에서 빠집니다.
- **Hitomi.la**의 인기순과 최신순 목록은 기본 설정에서 한국어 작품을 보여 줍니다. 검색 제안 옆의 ↖ 버튼을 눌러 태그를 이어서 입력하거나 작품 상세에서 **태그 여러 개 선택**을 누르세요. 선택한 태그를 모두 포함하는 작품을 찾을 수 있습니다.
- **야x콘(ydc), 야x닷컴(yas)** 플러그인을 추가했습니다. 야x콘은 검색과 정렬, HLS 및 MP4 재생을 지원합니다. 야x닷컴은 앱 내 웹 플레이어에서 영상을 감지하면 재생 영역만 표시합니다.
- **플러그인 삭제 안내**는 사이트 관리에서 업데이트를 직접 확인할 때만 표시합니다. 앱을 시작하거나 다시 열 때는 배포가 중단된 공식 플러그인을 삭제할지 묻지 않습니다.
- **iOS 호환성**을 개선했습니다. Xcode 27.1에서 발생하던 빌드 오류를 수정했습니다. WebKit이 `2`를 `2.0`처럼 전달해도 플러그인 API 버전과 파일 크기를 올바르게 인식합니다.

<a id="install-source"></a>

## 기존 버전 설치하기

[macOS · Web](#build-macos) · [iOS · IPA](#build-ios) · [Android · APK](#build-android) · [Windows · EXE / ZIP](#build-windows)

아래 명령은 기존 버전이 있는 `main` 브랜치를 받습니다. 이미 소스를 받았다면 `main`의 `pubspec.yaml`이 있는 폴더에서 원하는 플랫폼 단계로 이동하세요. iOS와 Android는 Flutter를 사용하고 Windows와 웹은 별도 클라이언트입니다.

```sh
git clone --branch main --single-branch https://github.com/starrysccandy/Hentai-Park.git Hentai-Park-Flutter
cd Hentai-Park-Flutter
```

<a id="build-macos"></a>

### macOS · Web

`main`의 웹 버전은 브라우저에서 실행합니다. Mac용 `.app`을 원하면 [Swift 설치 안내](https://github.com/starrysccandy/Hentai-Park/blob/preview/ko-native/README.md#install-swift)를 따르세요. **Node.js 24.x**(24.22.3 이상)와 pnpm **10.33.2**를 준비하세요. Node.js 26으로는 웹 빌드가 중단됩니다.

```sh
pnpm --dir clients/web install --frozen-lockfile
pnpm --dir clients/web build
pnpm --dir clients/web --filter @hentai-park/browser-worker exec playwright install chromium
pnpm --dir clients/web start
```

터미널을 열어 둔 채 같은 Mac에서 `http://127.0.0.1:8787`을 여세요. `Ctrl+C`로 종료하고 다음부터는 `pnpm --dir clients/web start`만 실행하세요. 개인 데이터는 `clients/web/data/`에 저장됩니다.

<a id="build-ios"></a>

### Mac에서 Flutter 버전을 iPhone·iPad에 설치하기

Mac에 Git, [Flutter와 iOS 개발 도구](https://docs.flutter.dev/platform-integration/ios/setup), CocoaPods, Python 3, Node.js를 설치하세요. 빌드 94는 Flutter 3.47.7, Xcode 27.1, CocoaPods 1.17.0, Node.js 26에서 확인했습니다. `flutter doctor -v`로 Xcode와 CocoaPods 설정을 점검할 수 있습니다.

**기기에 바로 설치하려면** 다음 명령으로 필요한 라이브러리를 설치하고 Xcode를 여세요.

```sh
flutter pub get
(cd ios && pod install)
open ios/Runner.xcworkspace
```

실기기에 설치하려면 Xcode에서 **Runner → Signing & Capabilities**를 열어 [Team과 Bundle Identifier](https://docs.flutter.dev/deployment/ios)를 설정하세요. 연결한 iPhone·iPad 또는 시뮬레이터를 실행 대상으로 선택하고 **Product → Run**(⌘R)을 누르세요.

**빌드 94의 IPA 파일이 필요하면** 저장소 루트에서 다음 명령을 실행하세요.

```sh
flutter pub get
flutter build ios --release --no-codesign --build-number=94 --no-pub
IOS_SIGNED=false node tools/platform_build.mjs package ios arm64
(cd test/distribution && shasum -a 256 -c *.ipa.sha256)
```

`test/distribution/`에 **미서명 IPA**와 SHA-256 검증 파일이 생성됩니다. 마지막 명령이 `OK`를 출력하면 체크섬이 일치합니다. 소스의 기본 빌드 번호와 패키지 파일명에는 `pubspec.yaml`의 `87`이 쓰입니다. 위 명령으로 만든 IPA 내부의 실제 빌드 번호는 `94`입니다.

**iPhone이나 iPad에 설치하려면 IPA에 서명해야 합니다.**

[빌드 및 패키징 상세 안내](docs/DEVELOPMENT.md#ios-构建)

<a id="build-android"></a>

### Android 7.0+ · APK

[Android 개발 환경 설정 안내](https://docs.flutter.dev/platform-integration/android/setup)에 따라 Flutter 3.47.7, JDK 17, Android SDK 36과 Platform-Tools를 준비하고 `adb`를 PATH에 추가하세요. 휴대폰에서 USB 디버깅을 켜고 연결한 컴퓨터를 승인하세요.

```sh
flutter pub get
flutter build apk --debug
adb install -r build/app/outputs/flutter-apk/app-debug.apk
```

마지막 명령은 개인 테스트용 APK를 연결된 기기에 설치합니다. 기존 앱과 서명 키가 다르면 덮어쓸 수 없습니다. 앱을 삭제하기 전에 데이터를 백업하세요. [릴리스 APK](https://docs.flutter.dev/deployment/android)를 만들려면 `android/key.properties`에 본인의 서명 키를 설정해야 합니다.

<a id="build-windows"></a>

### Windows 10 / 11 · x64 / ARM64

.NET 10 SDK · Windows SDK 10.0.19041.0+ · Node.js 22+ · WebView2 Evergreen Runtime · Inno Setup 6 (EXE)

Windows에서 PowerShell을 열고 실행하세요. ARM64 PC라면 `x64`를 `arm64`로 바꾸세요.

```powershell
node clients/windows/scripts/package-release.mjs package x64
```

`test/distribution/`에서 `-setup`이 들어간 `.exe`를 실행하세요. 설치 없이 사용하려면 `-portable` ZIP 전체를 풀고 `HentaiPark.exe`를 여세요. ZIP만 필요하면 Inno Setup을 생략하고 명령 끝에 `--skip-installer`를 붙이세요.

## 원본 배포본과 지원 플랫폼

**[원본 다운로드](https://github.com/twobirdsfly/Hentai-Park/releases/latest)**

**일상적으로 사용하려면 Android 스마트폰 앱을 권장합니다.** Windows와 iOS 버전에는 Android의 일부 기능이 아직 없습니다.

- **Android 7.0+** — 대부분의 Android 휴대전화와 태블릿에서는 `arm64-v8a`를 선택하세요.
- Windows에서는 기기에 맞는 x64 또는 ARM64 설치 파일이나 포터블 ZIP을 선택하세요.
- iOS 15 이상을 지원합니다. IPA를 설치하려면 서명이 필요합니다. [플랫폼별 차이](docs/i18n/ko/PLATFORMS.md#ios)를 확인하세요.
- Web 버전은 현재 체험용 데모입니다. 일상적으로 사용하는 주 클라이언트로는 권장하지 않습니다. [직접 호스팅](clients/web/DEPLOYMENT.md)할 수 있으며 인스턴스 하나는 한 사람만 사용합니다. 원격 접속에는 HTTPS와 인스턴스 인증 정보가 필요합니다. 기기 간 자동 동기화는 지원하지 않습니다.

[플랫폼 및 설치 안내](docs/i18n/ko/PLATFORMS.md)

<a id="screenshots"></a>

## 제품 소개

https://github.com/user-attachments/assets/d648927a-e4d6-48e8-b8c0-b77349ffd607

## 시작하기

1. 「탐색」에서 분류와 사이트를 선택하거나 작품, 태그, 링크 또는 품번으로 검색하세요.
2. 작품을 열어 읽거나 재생하세요. 좋아하는 작품을 「즐겨찾기」에 추가하거나 오프라인으로 다운로드하세요.
3. 홈의 「이어 보기 → 전체」에서 이어 보고 「즐겨찾기 → 업데이트」에서 새 장을 확인하세요.

필요하면 「더 보기 → 사이트」에서 로그인하고 「더 보기 → 네트워크」에서 프록시를 설정하세요.

<a id="features"></a>

## 주요 기능

| 기능 | 사용 경험 |
| --- | --- |
| 탐색과 검색 | 2D, 3D 및 미디어 유형 필터와 여러 사이트 검색. 링크나 품번으로 작품에 바로 이동합니다. |
| 읽기와 감상 | 이미지 기사와 영상, 만화 스크롤·페이지·양면 보기, 영상 회차·배속·이어 보기, 소설 책갈피·주석·읽어주기. |
| 즐겨찾기와 업데이트 | 그룹 정리, 진행 상황 저장, 새 장 확인과 작가·채널·키워드 구독. |
| 온라인 게임 | 설치 없이 웹 게임을 실행하고 전체 화면과 가상 키를 전환할 수 있습니다. |
| 오프라인과 내보내기 | 만화, 영상, 음성, 소설, 게시물·기사 첨부 파일, 게임 리소스 다운로드. CBZ 가져오기·내보내기와 완료한 화보 장의 PDF 내보내기. |
| 순위와 역검색 | 동인지, 성인 애니메이션, JAV 순위와 이미지로 작품 후보 찾기. |
| 작품 정보 | 작품 정보 탐색·검색·필터링, 순위 작품의 원본 사이트 상세 보기와 상세·검색 사이트 선택. |
| 원본 댓글과 채팅 | 지원 사이트의 댓글·답글·이미지를 읽고 지원 라이브 방송의 채팅을 표시합니다. |
| 번역과 필터 | 제목, 장 이름, 소개, 태그, 댓글, 본문, 텍스트 자막과 실시간 채팅 번역. 현재 언어 사전을 우선 사용하며 태그로 콘텐츠를 숨깁니다. |
| 개인정보와 백업 | 앱 잠금, 시크릿 탐색, 표지 흐림과 지원 플랫폼의 화면 캡처 차단. 즐겨찾기, 진행 상황, 구독과 설정 백업. |

## 지원 사이트 및 서비스

[전체 사이트, 순위 및 이미지 역검색 서비스 보기](docs/i18n/ko/SITES.md)

**서드파티 플러그인**은 각 작성자가 독립적으로 배포하고 관리합니다. 이 README에서 추천하는 저장소는 참고용입니다. 플러그인을 설치하거나 업데이트하기 전에 안전성을 직접 판단하세요.

<a id="faq"></a>

## 제한 사항 및 FAQ

선술집은 메시지, 캐릭터 설정, 사용자 페르소나 및 일치하는 세계관 책 항목을 선택한 OpenAI 호환 서비스로 전송하며 요금이 발생할 수 있습니다. 서재 백업은 암호화되지 않으며 저장한 캐릭터와 대화가 포함될 수 있습니다. 새 Web 백업에서는 모델 연결 설정, 매개변수와 API 키를 제외합니다. 이전 백업에 저장된 키는 앱을 업데이트해도 남으므로 해당 파일을 비공개로 보관하세요. [선술집과 세계관 책](docs/i18n/ko/SITES.md)

읽기, 재생, 댓글, 구독과 다운로드 지원은 사이트마다 다릅니다. 앱 내 표시를 확인하세요. 사이트 업데이트에 앱 업그레이드가 필요할 수 있습니다.

이미지 검색은 선택한 서비스에 이미지를 전송하며 기기 내 검색 기록은 암호화되지 않습니다. 수동 로그인 시 비밀번호와 Cookie가 표시되므로 화면 공유에 주의하세요.

**사이트나 콘텐츠가 열리지 않나요?**

네트워크를 확인하고 안내에 따라 로그인, 연령 확인 또는 사이트 인증을 완료하세요. 지역에 따라 VPN이나 프록시가 필요할 수 있으며 콘텐츠와 접근 권한은 원본 사이트에서 결정합니다. 지원되는 생일 확인은 기기에서 성인 확인을 마친 경우에만 고정 날짜 1999-12-31을 사용하며 실제 생일은 읽지 않습니다.

**댓글이나 채팅을 보낼 수 있나요?**

댓글, 답글, 라이브 채팅은 읽기 전용입니다. 게임 리소스 해제에 답글이 필요하면 내용을 먼저 보여 주고 확인 후에만 전송합니다.

**즐겨찾기와 진행 상황을 보관하려면?**

「더 보기 → 백업」에서 .parkbak을 내보내거나 복원하세요. 복원은 데이터를 병합하며 다운로드 파일은 포함하지 않습니다. Cookie 등 사이트 로그인·확인 상태는 선택적으로 포함하여 다른 기기에서도 사용할 수 있습니다. 만료되거나 기기에 연결된 세션은 다시 확인해야 할 수 있습니다. 백업은 암호화되지 않으므로 안전하게 보관하세요. 온라인 게임 저장은 .parkbak에 포함되지 않습니다. 게임 내 별도 가져오기·내보내기는 localStorage만 지원하며 IndexedDB는 포함하지 않고 파일은 암호화되지 않습니다.

**문제를 제보하려면?**

Issues에 앱 버전, 사이트와 재현 단계를 알려 주세요. 계정, Cookie, Token, 백업과 전체 서명 URL은 숨겨 주세요.

[로그 안내](docs/i18n/ko/DIAGNOSTICS.md)

## 원본 프로젝트의 GitHub 스타 추이

<a href="https://www.star-history.com/#twobirdsfly/Hentai-Park&amp;Date">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="https://api.star-history.com/svg?repos=twobirdsfly/Hentai-Park&amp;type=Date&amp;theme=dark">
    <source media="(prefers-color-scheme: light)" srcset="https://api.star-history.com/svg?repos=twobirdsfly/Hentai-Park&amp;type=Date">
    <img alt="날짜별 Star 수" src="https://api.star-history.com/svg?repos=twobirdsfly/Hentai-Park&amp;type=Date">
  </picture>
</a>

---

[AGPL-3.0 · 라이선스](LICENSE) · [제3자 고지](docs/licenses/README.md) · [플랫폼](docs/i18n/ko/PLATFORMS.md)
