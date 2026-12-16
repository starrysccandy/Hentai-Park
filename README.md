# Park Swift · 한국어 네이티브 프리뷰

**Park Swift 0.17.1 · 빌드 99**는 SwiftUI와 Rust로 만든 iPhone·iPad·Mac용 앱입니다.

| 원하는 버전 | 설치 안내 |
| --- | --- |
| **Park Swift** · 홈과 탐색을 나눠 쓰고 Mac에서도 앱으로 실행 | [Swift 설치하기](#install-swift) · `preview/ko-native` |
| **기존 HentaiPark** · 익숙한 Flutter 화면과 사용 방식 유지 | [Flutter 설치하기](https://github.com/starrysccandy/Hentai-Park/blob/main/README.md#install-source) · `main` |

[홈과 탐색 사용법](#swift-features) · [iPhone·iPad](#swift-ios) · [macOS](#swift-macos) · [IPA와 Mac ZIP 만들기](#swift-package)

> 이 저장소에서는 직접 빌드할 수 있는 소스를 제공합니다. 현지 법률이 허용하는 성인만 이용하세요.

<a id="install-swift"></a>

## Swift 설치하기

Mac에 Git, Xcode, Python 3.10 이상, [Rust와 rustup](https://rustup.rs/), Node.js 24.22.3, pnpm 10.33.2를 준비하세요. Node.js와 pnpm은 앱에 포함되는 사이트 플러그인의 실행 환경을 만드는 데 사용합니다.

```sh
git clone --branch preview/ko-native https://github.com/starrysccandy/Hentai-Park.git Hentai-Park-Swift
cd Hentai-Park-Swift
pnpm --dir clients/web install --frozen-lockfile
rustup target add aarch64-apple-ios aarch64-apple-ios-sim x86_64-apple-ios aarch64-apple-darwin x86_64-apple-darwin
python3 tools/build_apple_core.py
open clients/apple/Park.xcodeproj
```

`build_apple_core.py`가 Swift 바인딩, XCFramework와 내장 리소스를 생성합니다. 처음에는 여러 플랫폼의 Rust 라이브러리를 컴파일하므로 시간이 걸립니다. 작업이 끝나면 Xcode에서 **HentaiPark** 스킴을 선택하세요.

<a id="swift-ios"></a>

### iPhone·iPad에 설치하기

1. iOS·iPadOS 15 이상 기기를 Mac에 연결하고 Xcode의 실행 대상으로 선택하세요. 화면만 확인하려면 iPhone 또는 iPad 시뮬레이터를 선택해도 됩니다.
2. 실기기에서는 **HentaiPark 타깃 → Signing & Capabilities**에서 본인의 **Team**과 서명 가능한 **Bundle Identifier**를 지정하세요.
3. 기존 Flutter 앱도 유지하려면 **첫 실행 전에** Swift 앱에 다른 Bundle Identifier를 지정하세요. 예를 들어 `com.example.park.swift`의 `example` 부분을 본인 고유 이름으로 바꿉니다. **General → Display Name**을 `Park Swift`로 설정하면 두 앱을 구별하기 쉽습니다.
4. **Product → Run**(⌘R)을 누릅니다. 다음 업데이트에도 같은 Team과 Bundle Identifier를 사용하세요.

> 두 앱의 기본 Bundle Identifier가 같습니다. 서로 다른 ID로 설치한 앱은 설정, 즐겨찾기와 다운로드를 각자 보관합니다. 기존 앱을 교체하려면 먼저 백업을 내보내세요.

<a id="swift-macos"></a>

### Mac에서 실행하기

macOS 12 이상에서 Xcode 실행 대상을 **My Mac**으로 바꾸고 **Product → Run**(⌘R)을 누르세요. 브라우저에서 사용하려면 [기존 버전의 로컬 웹 안내](https://github.com/starrysccandy/Hentai-Park/blob/main/README.md#build-macos)를 참고하세요.

<a id="swift-package"></a>

### IPA와 Mac ZIP 만들기

파일로 배포할 때만 필요한 단계입니다. 코어를 빌드한 뒤 저장소 루트에서 실행하세요. 패키징 스크립트는 기본 Bundle Identifier를 검사하므로, 개인용 ID로 변경하기 전에 실행하세요.

```sh
bash tools/package_apple.sh
(cd test/distribution && shasum -a 256 -c *.ipa.sha256 *.zip.sha256)
```

`test/distribution/`에 iPhone·iPad용 **미서명 IPA**와 Intel·Apple Silicon용 **임시 서명된 Mac 앱 ZIP**이 생성됩니다. IPA를 기기에 설치하려면 별도로 서명해야 합니다.

<a id="swift-features"></a>

## 홈과 탐색 사용법

- 기본 탭인 **홈**에서 통합 검색, 이어 보기, 모든 사이트, 장르별 바로가기와 즐겨찾는 사이트를 이용할 수 있습니다. 각 분류 아래의 작품은 옆으로 넘겨 보세요.
- 첫 실행 시 연령 확인 후 홈 위에 관심사와 개인정보 보호 설정이 열립니다. 이후 **홈 → 오른쪽 위 톱니바퀴 → 홈 관심사**에서 다시 고를 수 있습니다.
- **홈 → 사이트 관리**에서 모든 사이트, 즐겨찾는 사이트, 분류 순서를 한곳에서 관리합니다. iPhone과 iPad에서는 행 오른쪽 손잡이를 끌어 옮기세요. Mac에서는 순서 메뉴에서 위나 아래로 옮깁니다.
- 홈의 **즐겨찾는 사이트**에서 이름을 길게 눌러 옮기거나 **편집**을 누르세요. 즐겨찾기 편집에서 별을 해제해도 사이트는 계속 사용할 수 있습니다.
- 장르를 선택하면 상단 검색과 순위에 해당 장르가 적용됩니다. 장르 안에서 사이트 이름을 끌어 순서를 바꾸거나, 장르 옆의 **위아래 화살표**로 접었을 때 보여 줄 대표 사이트를 고르세요.
- **사이트 이름 옆 톱니바퀴**에서 Cloudflare 인증, 원본 사이트 열기, 도메인 설정, 플러그인 업데이트 확인과 계정 관리를 할 수 있습니다. 사용자 에이전트와 요청 헤더, 쿠키 가져오기는 고급 설정에 있습니다.
- **도메인 설정**에는 사이트가 공식적으로 공지한 새 HTTPS 주소를 경로 없이 입력하세요. 주소 변경이나 기본 도메인 복원을 확정하면 해당 사이트의 로그인 정보, 쿠키와 직접 입력한 헤더 등이 초기화됩니다. 플러그인을 업데이트하거나 기본 제공 버전으로 되돌리면 새로 설치한 버전의 주소가 적용됩니다.

### 탐색과 사이트

- 하단의 **탐색** 탭에서는 여러 사이트의 영상을 세로로 넘겨 볼 수 있습니다. 개별 동영상 사이트에서도 같은 카드가 기본이며, 사이트 우측 상단 **⋮ → 그리드**를 누르면 격자 보기로 바뀝니다.
- 한국어 UI로 처음 열면 한국어 콘텐츠 또는 한국어 필터를 제공하는 사이트부터 표시합니다. **전체 보기**에서 다른 사이트를 찾을 수 있습니다. 선택한 범위와 즐겨찾는 사이트 순서는 설정 백업에 포함됩니다.
- 탐색 상단에서 **전체 · 동영상 · 만화 · BJ · 짧은 동영상** 등 장르를 고르면 해당 사이트 아이콘과 목록이 함께 바뀝니다. BJ에는 라이브와 녹화 방송이 포함됩니다. 현재 표시 범위에 해당하는 장르만 나타나며, 오른쪽 필터에서 언어와 콘텐츠 범위를 바꿀 수 있습니다.
- **전체**와 **동영상**에서 아래로 스크롤하면 여러 사이트의 영상이 한 편씩 번갈아 표시됩니다. 사이트별 기본 목록 순서를 유지하며, 전체에서는 일반 영상 다음에 방송과 다른 장르도 볼 수 있습니다. 데이터 절약 모드에서는 미리보기를 생략합니다.
- 썸네일과 제목을 누르면 작품 상세가 열립니다. 원형 아이콘이나 영상 아래 사이트 이름을 누르면 해당 사이트의 기존 탭으로 이동하고, 돌아오면 선택한 장르가 유지됩니다. 카드의 **⋮** 메뉴에서 사이트 설정과 즐겨찾기를 관리할 수 있습니다.
- 홈의 **모두 보기** 또는 탐색의 원형 아이콘 줄 오른쪽 격자 버튼으로 **모든 사이트**를 열 수 있습니다. 별표를 누르면 해당 사이트가 아이콘 줄 앞에 표시됩니다. 전체 장르에서 필터에 가려진 즐겨찾기의 개수를 확인할 수 있습니다.
- HTTP 451을 받은 사이트는 탐색과 모든 사이트 목록 맨 아래의 **접근 제한 · HTTP 451** 구역으로 이동합니다. 한국어 지원 및 검색 필터는 유지됩니다. 즐겨찾기와 원래 순서는 그대로 보존하며, 제한 중에는 미리보기를 자동으로 불러오지 않습니다. 같은 호스트에서 정상 응답을 받거나 마지막 451 응답으로부터 10분이 지나면 원래 순서로 돌아갑니다.
- **Hitomi.la**의 기본 언어는 한국어입니다. 작품 상세에서 **태그 여러 개 선택**을 누르고 두 개 이상 고른 뒤 검색하면 모두 일치하는 작품을 찾습니다. 사이트 검색창에 여러 조건을 직접 입력할 수도 있습니다.
- **Hitomi.la**에서는 검색 제안 옆 화살표로 태그를 이어 붙인 뒤 검색할 수 있습니다. 한글을 조합하는 동안에는 제안 요청을 보내지 않습니다.
- 사이트 목록에서 접근성 글자 크기를 쓰거나 이용 제한 상태인 사이트를 볼 때는 조작 버튼을 이름 아래에 표시합니다.
- **야x콘(ydc)**은 목록과 동영상 재생을, **야x닷컴(yas)**은 격리된 웹 플레이어에서 영상 보기 기능을 제공합니다. 빌드 98의 야x닷컴 플러그인 0.1.10에서는 첫 화면에 목록이 비는 문제와 다음 페이지를 불러오지 못하는 문제를 수정했습니다. 빌드 99에서는 사이트 확인, 재생 준비, 실제 재생, 시간 초과를 구분해 표시합니다. 이용 가능 여부는 사이트와 네트워크 상태에 따라 달라집니다.

## 관련 문서

Apple과 Android의 도구 및 빌드 명령은 [개발 안내](docs/DEVELOPMENT.md)에 있습니다. 다른 플랫폼은 [Windows](docs/windows/DEVELOPMENT.md), [Linux](docs/linux/DEVELOPMENT.md), [Web](docs/web/DEVELOPMENT.md) 문서를 참고하세요. 위의 한국어 화면 변경은 Apple 클라이언트를 대상으로 합니다.

## 출처와 이용 범위

원작은 [twobirdsfly/Hentai-Park v0.17.1](https://github.com/twobirdsfly/Hentai-Park/tree/v0.17.1)이며, 이 브랜치는 기존 한국어판의 사이트 기능을 네이티브 앱으로 이식한 프리뷰입니다. 프로젝트는 [GNU Affero General Public License v3](LICENSE)를 따릅니다. 콘텐츠는 각 외부 사이트에서 제공합니다. 현지 법률이 허용하는 성인만 이용하세요.

원작 프로젝트 안내 · [简体中文](https://github.com/twobirdsfly/Hentai-Park/blob/v0.17.1/README.md) · [繁體中文](docs/i18n/zh-Hant/README.md) · [日本語](docs/i18n/ja/README.md) · [English](docs/i18n/en/README.md) · [Español](docs/i18n/es/README.md) · [Русский](docs/i18n/ru/README.md) · [العربية](docs/i18n/ar/README.md)
