# HentaiPark 한국어 네이티브 프리뷰

[한국어](docs/i18n/ko/README.md) · [简体中文](https://github.com/twobirdsfly/Hentai-Park/blob/v0.17.1/README.md) · [繁體中文](docs/i18n/zh-Hant/README.md) · [日本語](docs/i18n/ja/README.md) · [English](docs/i18n/en/README.md) · [Español](docs/i18n/es/README.md) · [Русский](docs/i18n/ru/README.md) · [العربية](docs/i18n/ar/README.md)

**0.17.1+93**은 원작 v0.17.1(빌드 92)을 바탕으로 한 한국어 프리뷰입니다. iPhone·iPad·Mac에서 SwiftUI 화면과 Rust 공유 코어를 사용합니다. Mac에서도 네이티브 앱으로 실행됩니다. 이 브랜치는 소스 빌드용입니다.

## 둘러보기

- 한국어 UI로 처음 열면 한국어 콘텐츠 또는 한국어 필터를 제공하는 사이트부터 표시합니다. **전체 보기**에서 다른 사이트를 찾을 수 있습니다. 선택한 범위와 즐겨찾는 사이트 순서는 설정 백업에 포함됩니다.
- 사이트 이름을 검색한 뒤 별표를 누르면 탐색 화면에서 바로 열 수 있습니다. 필터에 가려진 즐겨찾기는 숨겨진 개수로 표시됩니다.
- 현재 네트워크에서 HTTP 451을 받은 사이트는 한국어 목록에서 잠시 숨깁니다. 전체 보기에서 상태를 확인하고 다시 시도할 수 있습니다.
- **Hitomi.la**의 기본 언어는 한국어입니다. 작품 상세에서 **태그 여러 개 선택**을 누르고 두 개 이상 고른 뒤 검색하면 모두 일치하는 작품을 찾습니다. 사이트 검색창에 여러 조건을 직접 입력할 수도 있습니다.
- **야x콘(ydc)**은 목록과 동영상 재생을, **야x닷컴(yas)**은 격리된 웹 플레이어에서 영상 보기 기능을 제공합니다. 야x닷컴은 원본 페이지에 플레이어가 나타날 때까지 기다리며, 준비에 실패하면 다시 시도할 수 있습니다. 이용 가능 여부는 사이트와 네트워크 상태에 따라 달라집니다.

## 소스에서 빌드하기

macOS에 Xcode와 Rust를 설치하고 다음 브랜치를 받으세요.

```sh
git clone --branch preview/ko-native https://github.com/starrysccandy/Hentai-Park.git
cd Hentai-Park
rustup target add aarch64-apple-ios aarch64-apple-ios-sim x86_64-apple-ios aarch64-apple-darwin x86_64-apple-darwin
python3 tools/build_apple_core.py
open clients/apple/Park.xcodeproj
```

Xcode에서 **HentaiPark** 스킴을 선택합니다. iPhone·iPad는 iOS·iPadOS 15 이상 기기나 시뮬레이터를, macOS 12 이상에서는 **My Mac**을 실행 대상으로 고르세요. 실제 iPhone·iPad에 설치하려면 Signing & Capabilities에서 본인의 개발 팀과 기기에 유효한 서명을 설정하세요.

로컬 패키지가 필요하면 코어 빌드 후 `bash tools/package_apple.sh`를 실행하세요. `test/distribution/`에 생성되는 iOS IPA는 설치 전 서명이 필요하며, 범용 macOS 앱은 임시 서명됩니다. 기존 앱을 교체하기 전에는 설정에서 백업을 내보내 보관하세요. 계정 정보 포함 여부와 암호는 백업 옵션에서 확인할 수 있습니다.

Apple과 Android의 도구 및 빌드 명령은 [개발 안내](docs/DEVELOPMENT.md)에 있습니다. 다른 플랫폼은 [Windows](docs/windows/DEVELOPMENT.md), [Linux](docs/linux/DEVELOPMENT.md), [Web](docs/web/DEVELOPMENT.md) 문서를 참고하세요. 위의 한국어 화면 변경은 Apple 클라이언트를 대상으로 합니다.

## 출처와 이용 범위

원작은 [twobirdsfly/Hentai-Park v0.17.1](https://github.com/twobirdsfly/Hentai-Park/tree/v0.17.1)이며, 이 브랜치는 기존 한국어판의 사이트 기능을 네이티브 앱으로 이식한 프리뷰입니다. 프로젝트는 [GNU Affero General Public License v3](LICENSE)를 따릅니다. 콘텐츠는 각 외부 사이트에서 제공합니다. 현지 법률이 허용하는 성인만 이용하세요.
