[한국어](../../../README.md) · [简体中文](../zh-Hans/README.md) · [繁體中文](README.md) · [日本語](../ja/README.md) · [English](../en/README.md) · [Español](../es/README.md) · [Русский](../ru/README.md) · [العربية](../ar/README.md)

> **選擇安裝版本** · [Park Swift · iPhone、iPad 和 Mac](https://github.com/starrysccandy/Hentai-Park/blob/preview/ko-native/README.md#install-swift) (`preview/ko-native`) · [原有 Flutter 版 · iOS 和 Android](#install-source) (`main`)
>
> 兩個版本都需要從原始碼建置。若要在 iOS 上同時安裝，請使用不同的 Bundle Identifier。下載連結指向原作者的發行頁面。
>
> 兩個版本在各自的分支上維護。YAS 播放修正已合入 Park Swift 分支，並在 iPhone 上使用組建 107 驗證了播放功能。[修正提交 `9b967e0`](https://github.com/starrysccandy/Hentai-Park/commit/9b967e002541f58bd3ab642f159c65b8ad6261f5)

<p align="center"><img src="../../images/banner.svg" alt="HentaiPark · 18+" width="100%"></p>

<p align="center"><strong>成人內容聚合用戶端。探索、閱讀、觀看與收藏，一站完成。</strong></p>

<p align="center">匯聚本子、裏番、JAV、寫真、影片、小說與遊戲，跨站搜尋、閱讀播放與內容管理，一站完成。</p>

<p align="center">
  <a href="https://github.com/twobirdsfly/Hentai-Park/releases/latest"><img src="https://img.shields.io/github/v/release/twobirdsfly/Hentai-Park?label=Upstream&amp;color=C96442" alt="下載原版"></a>
  <img src="https://img.shields.io/badge/18%2B-Adult_content-C96442" alt="18+">
  <img src="https://img.shields.io/badge/Android_7.0%2B-333333" alt="Android 7.0+">
</p>

<p align="center"><a href="#build-92">本版變更</a> · <a href="#install-source">從原始碼安裝</a> · <a href="https://github.com/twobirdsfly/Hentai-Park/releases/latest">下載原版</a> · <a href="#screenshots">產品展示</a> · <a href="#features">功能</a> · <a href="#faq">常見問題</a> · <a href="https://github.com/starrysccandy/Hentai-Park/issues">回報</a></p>

> **18+** 僅限成年人在當地法律允許的範圍內使用。內容來自第三方網站；HentaiPark 不託管原站內容。

<a id="build-92"></a>

## starrysccandy 版 · iOS 組建 92

本版以 [HentaiPark v0.15.6](https://github.com/twobirdsfly/Hentai-Park/tree/v0.15.6) 為基礎。**下載連結指向原專案的發行版。** [從原始碼安裝](#install-source)

- **收藏站點**。在「發現 → 全部站點 → 查看全部」點選站點旁的 ☆。「收藏的站點」會依加入順序顯示，點選名稱即可開啟，點選 ★ 可取消收藏。
- **Hitomi.la** 的熱門榜與最新作品預設顯示韓文作品。點選搜尋建議旁的 ↖ 繼續加入標籤，或在作品詳情中多選標籤。搜尋結果會同時符合所有選取的條件。
- **YAS 與 YDC**。YAS 在 App 內開啟網頁播放器，偵測到影片後只顯示播放器。YDC 支援搜尋、排序及 HLS 與 MP4 播放。
- **外掛更新**。啟動 App 或切回前景時，不再詢問是否刪除已停止發布的官方外掛。手動檢查更新時仍可確認刪除。
- **iOS 相容性**。修正了 Xcode 27.1 的編譯問題，以及 WebKit 將外掛 API 版本或資源大小以浮點數傳回時的驗證問題。

<a id="install-source"></a>

## 從原始碼安裝

[macOS · Web](#build-macos) · [iOS · IPA](#build-ios) · [Android · APK](#build-android) · [Windows · EXE / ZIP](#build-windows)

使用 Git 複製本儲存庫一次。已有本機副本時，在包含 `pubspec.yaml` 的目錄下執行對應平台的指令即可。Windows 與 Web 使用獨立的用戶端，功能與 Flutter 版略有不同。

```sh
git clone --branch main --single-branch https://github.com/starrysccandy/Hentai-Park.git Hentai-Park-Flutter
cd Hentai-Park-Flutter
```

<a id="build-macos"></a>

### macOS · Web

在 Mac 上，`main` 分支提供網頁版。若要使用原生 Mac 應用程式，請選擇 Park Swift。請準備 **Node.js 24.x（至少 24.22.3）** 和 **pnpm 10.33.2**。Web 版不支援使用 Node.js 26 建置。

```sh
pnpm --dir clients/web install --frozen-lockfile
pnpm --dir clients/web build
pnpm --dir clients/web --filter @hentai-park/browser-worker exec playwright install chromium
pnpm --dir clients/web start
```

保持終端機開啟，在同一部 Mac 上開啟 `http://127.0.0.1:8787`。按 `Ctrl+C` 停止，下次只需執行 `pnpm --dir clients/web start`。本機資料儲存在 `clients/web/data/`。

<a id="build-ios"></a>

### 在 Mac 上建置此版本的 iOS App

在 Mac 上安裝 Git、[Flutter 和 iOS 開發工具](https://docs.flutter.dev/platform-integration/ios/setup)、Python 3 與 Node.js。組建 92 已使用 Flutter 3.47.7、Xcode 27.1、CocoaPods 1.17.0 和 Node.js 26 驗證。可執行 `flutter doctor -v` 檢查 Xcode 和 CocoaPods 設定。

```sh
flutter pub get
flutter build ios --release --no-codesign --build-number=92 --no-pub
IOS_SIGNED=false node tools/platform_build.mjs package ios arm64
(cd test/distribution && shasum -a 256 -c *.ipa.sha256)
```

**建置結果** 位於 `test/distribution/`，包含未簽署的 IPA 和 SHA-256 校驗檔。最後一條指令顯示 `OK` 即代表檢查通過。檔名中的 `87` 取自 `pubspec.yaml`，以上指令產生的 App 內部組建編號為 `92`。

**實機安裝** 需要先簽署 IPA。若要直接從原始碼執行，請以 `open ios/Runner.xcworkspace` 開啟 Xcode，在 [Runner 簽署設定](https://docs.flutter.dev/deployment/ios)確認 Team 和 Bundle Identifier，選取連接的裝置後執行。

[建置與封裝詳情](../../DEVELOPMENT.md#ios-构建)

<a id="build-android"></a>

### Android 7.0+ · APK

依照 [Android 環境設定說明](https://docs.flutter.dev/platform-integration/android/setup)準備 Flutter 3.47.7、JDK 17、Android SDK 36 和 Platform-Tools，將 `adb` 加入 PATH。開啟手機的 USB 偵錯，連接並授權這部電腦。

```sh
flutter pub get
flutter build apk --debug
adb install -r build/app/outputs/flutter-apk/app-debug.apk
```

最後一條指令會在已連接的裝置安裝偵錯版 APK。如果現有 App 使用不同的簽署金鑰，請先備份資料再解除安裝。建置[正式版 APK](https://docs.flutter.dev/deployment/android) 需在 `android/key.properties` 設定自己的簽署金鑰。

<a id="build-windows"></a>

### Windows 10 / 11 · x64 / ARM64

.NET 10 SDK · Windows SDK 10.0.19041.0+ · Node.js 22+ · WebView2 Evergreen Runtime · Inno Setup 6 (EXE)

在 Windows 的 PowerShell 中執行以下指令。ARM64 電腦請將 `x64` 改為 `arm64`。

```powershell
node clients/windows/scripts/package-release.mjs package x64
```

執行 `test/distribution/` 中名稱包含 `-setup` 的 `.exe` 安裝程式。免安裝版請完整解壓縮 `-portable` ZIP，再開啟 `HentaiPark.exe`。如果只需要 ZIP，可省略 Inno Setup 並在指令最後加上 `--skip-installer`。

## 原版下載與平台

**[下載修改版](https://github.com/starrysccandy/Hentai-Park/blob/main/README.md#download)**

**[下載原版](https://github.com/twobirdsfly/Hentai-Park/releases/latest)**

**日常使用建議選擇 Android 手機版。** 目前只有 Android 手機版的功能、介面顯示與操作體驗經過實機測試。Windows 與 iOS 版仍缺少部分 Android 版功能。

- **Android 7.0+** — 多數 Android 手機和平板可選 `arm64-v8a`。
- Windows 提供 x64 與 ARM64 安裝程式及可攜式 ZIP。
- iOS 支援 iOS 15 及以上系統，IPA 安裝前需要簽署，功能差異見[平台說明](PLATFORMS.md#ios)。
- Web 版目前僅供展示與試用，暫不建議作為日常使用的主要用戶端。可[自行架設](../../../clients/web/DEPLOYMENT.md)，每個執行個體供一人使用，遠端存取需要 HTTPS 與存取憑證。各平台不會自動同步。

[平台說明與安裝方式](PLATFORMS.md)

<a id="screenshots"></a>

## 產品展示

https://github.com/user-attachments/assets/165f1524-9084-4437-bebb-fa9e23ebd316

## 快速上手

1. 在「發現」選擇內容分類並瀏覽網站，或搜尋作品、標籤、連結與番號。
2. 開啟作品閱讀或播放，將作品加入「收藏」，需要離線時選擇下載。
3. 從首頁「繼續看 → 全部」接著看，在「收藏 → 更新」查看新章節。

需要登入或代理的網站，可在「我的 → 站點」與「我的 → 網路」中設定。

<a id="features"></a>

## 功能概覽

| 功能 | 使用體驗 |
| --- | --- |
| 跨站搜尋 | 依二次元、三次元與媒體類型篩選，跨站搜尋，貼上連結或番號直達作品。 |
| 閱讀與觀看 | 吃瓜圖文與影片；漫畫捲動、翻頁與雙頁閱讀；影片選集、倍速與續播；小說書籤、標註與朗讀。 |
| 收藏與追更 | 分組整理收藏、保留進度、查看新章節，訂閱作者、頻道與關鍵字。 |
| 線上遊戲 | 免安裝遊玩網頁遊戲，可切換全螢幕與虛擬按鍵。 |
| 離線與匯出 | 下載漫畫、影片、音聲、小說、貼文與文章附件及遊戲資源；匯入匯出 CBZ，將已完成的圖集章節匯出 PDF。 |
| 榜單與反搜 | 瀏覽本子、裏番與 JAV 榜單，以圖片尋找作品線索。 |
| 作品資料 | 瀏覽、搜尋與篩選作品資料，查看榜單原站詳情，選擇詳情與搜尋站點。 |
| 原站互動資訊 | 查看支援網站的留言、回覆與圖片，在支援的直播間顯示彈幕。 |
| 翻譯與過濾 | 翻譯標題、章節名稱、簡介、標籤、評論、內文、文字字幕和彈幕；優先使用目前語言詞包，依標籤封鎖內容。 |
| 隱私與備份 | 應用程式鎖、無痕瀏覽、封面模糊及支援平台上的防截圖；備份收藏、進度、訂閱與設定。 |

## 支援的站點與服務

[查看完整站點清單、排行榜與圖片反搜服務](SITES.md)

**第三方外掛**由各自的作者獨立發布與維護。README 中推薦的儲存庫僅供參考，安裝外掛或更新前，請自行評估其安全性。

<a id="faq"></a>

## 必要限制與常見問題

酒館會將訊息、角色設定、使用者人格及符合條件的世界書內容傳送至所選的 OpenAI 相容服務，可能產生費用。書庫備份未加密，可能含已儲存的角色與對話。新版 Web 匯出會排除模型連線、參數和金鑰。舊備份可能含有這些資料，升級後舊檔案中的金鑰仍然存在，請妥善保管。參見[酒館與世界書](SITES.md)。

各網站的閱讀、播放、留言、訂閱與下載能力不同，以應用程式內顯示為準。網站更新可能要求先升級應用程式。

圖片反搜會將圖片傳送至所選服務；本機反搜歷史未加密。手動登入時密碼與 Cookie 可見，請留意螢幕分享。

**網站打不開或內容不可用？**

先檢查網路，再依提示登入、完成年齡確認或網站驗證。部分地區可能需要 VPN 或代理；內容與權限由原站決定。 可自動處理的生日驗證僅在本機已確認成年後填寫固定日期 1999-12-31，不讀取真實生日。

**留言和彈幕可以發送嗎？**

留言、回覆與直播彈幕僅供閱讀。部分遊戲資源需要回覆解鎖時，會先顯示回覆內容，經你確認後才發送。

**如何保留收藏和進度？**

在「我的 → 備份」匯出或還原 .parkbak。還原會合併資料，不包含下載檔案；可選擇攜帶 Cookie 等網站登入與確認狀態供其他裝置使用，過期或綁定裝置的工作階段可能需要重新驗證。備份未加密，請妥善保管。 線上遊戲存檔不包含在 .parkbak 中；遊戲內的單獨匯入匯出僅涵蓋 localStorage，不含 IndexedDB，匯出檔案未加密。

**如何回報問題？**

透過 Issues 提供應用程式版本、網站與重現步驟。請隱藏帳號、Cookie、Token、備份及完整簽名連結。

[日誌說明](DIAGNOSTICS.md)

## Star History

<a href="https://www.star-history.com/#twobirdsfly/Hentai-Park&amp;Date">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="https://api.star-history.com/svg?repos=twobirdsfly/Hentai-Park&amp;type=Date&amp;theme=dark">
    <source media="(prefers-color-scheme: light)" srcset="https://api.star-history.com/svg?repos=twobirdsfly/Hentai-Park&amp;type=Date">
    <img alt="Star 數量隨日期變化" src="https://api.star-history.com/svg?repos=twobirdsfly/Hentai-Park&amp;type=Date">
  </picture>
</a>

---

[AGPL-3.0 · 授權條款](../../../LICENSE) · [第三方聲明](../../licenses/README.md) · [平台說明](PLATFORMS.md)
