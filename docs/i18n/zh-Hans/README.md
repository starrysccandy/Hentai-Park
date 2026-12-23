[한국어](../../../README.md) · [简体中文](README.md) · [繁體中文](../zh-Hant/README.md) · [日本語](../ja/README.md) · [English](../en/README.md) · [Español](../es/README.md) · [Русский](../ru/README.md) · [العربية](../ar/README.md)

> **选择安装版本** · [Park Swift · iPhone、iPad 和 Mac](https://github.com/starrysccandy/Hentai-Park/blob/preview/ko-native/README.md#install-swift) (`preview/ko-native`) · [原有 Flutter 版 · iOS 和 Android](#install-source) (`main`)
>
> 两个版本都需要从源码构建。在 iOS 上同时安装时，请使用不同的 Bundle Identifier。下载链接指向原作者的发布页。
>
> 两个版本在各自的分支上维护。YAS 播放修复已合入 Park Swift 分支，并在 iPhone 上使用构建 107 验证了播放。[修复提交 `9b967e0`](https://github.com/starrysccandy/Hentai-Park/commit/9b967e002541f58bd3ab642f159c65b8ad6261f5)

<p align="center"><img src="../../images/banner.svg" alt="HentaiPark · 18+" width="100%"></p>

<p align="center"><strong>成人内容聚合客户端。发现、阅读、观看与收藏，一站完成。</strong></p>

<p align="center">汇聚本子、里番、JAV、写真、视频、小说与游戏，跨站检索与内容管理贯穿阅读、观看和收藏。</p>

<p align="center">
  <a href="https://github.com/twobirdsfly/Hentai-Park/releases/latest"><img src="https://img.shields.io/github/v/release/twobirdsfly/Hentai-Park?label=Upstream&amp;color=C96442" alt="原版下载"></a>
  <img src="https://img.shields.io/badge/18%2B-Adult_content-C96442" alt="18+">
  <img src="https://img.shields.io/badge/Android_7.0%2B-333333" alt="Android 7.0+">
</p>

<p align="center"><a href="#build-92">本版改动</a> · <a href="#install-source">从源码安装</a> · <a href="https://github.com/twobirdsfly/Hentai-Park/releases/latest">原版下载</a> · <a href="#screenshots">产品演示</a> · <a href="#features">功能</a> · <a href="#faq">常见问题</a> · <a href="https://github.com/starrysccandy/Hentai-Park/issues">反馈</a></p>

> **18+** 仅限成年人在当地法律允许的范围内使用。内容来自第三方站点；HentaiPark 不托管原站内容。

<a id="build-92"></a>

## starrysccandy 版 · iOS 构建 92

**[한국어로 보기 · 즐겨찾는 사이트, Hitomi.la 다중 태그 검색, 야x콘(ydc), 야x닷컴(yas)](../../../README.md#build-92) · [Mac · iOS · Android · Windows 설치 방법](../../../README.md#install-source)**

本版基于 [HentaiPark v0.15.6](https://github.com/twobirdsfly/Hentai-Park/tree/v0.15.6)。**下载链接指向原项目的发行版。** [从源码安装](#install-source)

- **收藏站点**。在「发现 → 全部站点 → 查看全部」点站点旁的 ☆。「收藏的站点」按添加顺序显示，点名称即可进入，点 ★ 可取消收藏。
- **Hitomi.la**。热门榜和最新作品默认显示韩文作品。点搜索建议旁的 ↖ 继续添加标签，或在作品详情中多选标签。结果同时满足所有已选条件。
- **YAS 和 YDC**。YAS 在应用内打开网页播放器，检测到视频后只显示播放器。YDC 支持搜索、排序以及 HLS 和 MP4 播放。
- **插件更新**。启动应用或切回前台时不再询问是否删除已停止分发的官方插件。手动检查更新时仍可确认删除。
- **iOS 兼容性**。修复了 Xcode 27.1 的编译问题，以及 WebKit 将插件接口版本和资源大小作为浮点数传回时的校验问题。

<a id="install-source"></a>

## 从源码安装

[macOS · Web](#build-macos) · [iOS · IPA](#build-ios) · [Android · APK](#build-android) · [Windows · EXE / ZIP](#build-windows)

用 Git 克隆本仓库一次。已有本地副本时，在含有 `pubspec.yaml` 的目录执行对应平台的命令即可。Windows 和 Web 使用独立的客户端，功能与 Flutter 版有所不同。

```sh
git clone --branch main --single-branch https://github.com/starrysccandy/Hentai-Park.git Hentai-Park-Flutter
cd Hentai-Park-Flutter
```

<a id="build-macos"></a>

### macOS · Web

在 Mac 上，`main` 分支提供网页版。如需原生 Mac 应用，请选择 Park Swift。请准备 **Node.js 24.x（至少 24.22.3）** 和 **pnpm 10.33.2**。Web 构建不支持 Node.js 26。

```sh
pnpm --dir clients/web install --frozen-lockfile
pnpm --dir clients/web build
pnpm --dir clients/web --filter @hentai-park/browser-worker exec playwright install chromium
pnpm --dir clients/web start
```

保持终端开启，在同一台 Mac 上打开 `http://127.0.0.1:8787`。按 `Ctrl+C` 停止，下次只需运行 `pnpm --dir clients/web start`。本地数据保存在 `clients/web/data/`。

<a id="build-ios"></a>

### 在 Mac 上构建本版 iOS 应用

在 Mac 上安装 Git、[Flutter 和 iOS 开发工具](https://docs.flutter.dev/platform-integration/ios/setup)、Python 3 与 Node.js。构建 92 使用 Flutter 3.47.7、Xcode 27.1、CocoaPods 1.17.0 和 Node.js 26 验证通过。可运行 `flutter doctor -v` 检查 Xcode 和 CocoaPods 配置。

```sh
flutter pub get
flutter build ios --release --no-codesign --build-number=92 --no-pub
IOS_SIGNED=false node tools/platform_build.mjs package ios arm64
(cd test/distribution && shasum -a 256 -c *.ipa.sha256)
```

**构建产物** 位于 `test/distribution/`，包括未签名的 IPA 和 SHA-256 校验文件。最后一条命令显示 `OK` 即校验通过。文件名中的 `87` 来自 `pubspec.yaml`，上述命令生成的应用内部构建号为 `92`。

**真机安装** 需要先给 IPA 签名。也可以从源码直接运行。执行 `open ios/Runner.xcworkspace` 打开 Xcode，在 [Runner 签名设置](https://docs.flutter.dev/deployment/ios)中确认 Team 和 Bundle Identifier，选择已连接的设备后运行。

[构建与打包详情](../../DEVELOPMENT.md#ios-构建)

<a id="build-android"></a>

### Android 7.0+ · APK

按 [Android 环境配置说明](https://docs.flutter.dev/platform-integration/android/setup)准备 Flutter 3.47.7、JDK 17、Android SDK 36 和 Platform-Tools，将 `adb` 加入 PATH。在手机上启用 USB 调试，连接并授权这台电脑。

```sh
flutter pub get
flutter build apk --debug
adb install -r build/app/outputs/flutter-apk/app-debug.apk
```

最后一条命令将调试 APK 安装到已连接的设备。如果现有应用使用不同的签名密钥，请先备份数据再卸载。构建[正式版 APK](https://docs.flutter.dev/deployment/android) 需要在 `android/key.properties` 中配置自己的签名密钥。

<a id="build-windows"></a>

### Windows 10 / 11 · x64 / ARM64

.NET 10 SDK · Windows SDK 10.0.19041.0+ · Node.js 22+ · WebView2 Evergreen Runtime · Inno Setup 6 (EXE)

在 Windows 的 PowerShell 中执行以下命令。ARM64 电脑请将 `x64` 换成 `arm64`。

```powershell
node clients/windows/scripts/package-release.mjs package x64
```

运行 `test/distribution/` 中名称包含 `-setup` 的 `.exe` 安装程序。便携版需完整解压 `-portable` ZIP，然后打开 `HentaiPark.exe`。若只需 ZIP，可省去 Inno Setup 并在命令末尾加上 `--skip-installer`。

## 原版下载与平台

**[下载修改版](https://github.com/starrysccandy/Hentai-Park/blob/main/README.md#download)**

**[原版下载](https://github.com/twobirdsfly/Hentai-Park/releases/latest)**

**日常使用推荐 Android 手机版。** 目前仅 Android 手机版的功能、界面显示和交互体验经过实机测试。Windows 和 iOS 版尚未具备 Android 版的全部功能。

- **Android 7.0+** — 多数 Android 手机和平板选择 `arm64-v8a`。
- Windows 提供 x64 和 ARM64 安装程序与便携 ZIP。
- iOS 支持 iOS 15 及以上系统，IPA 安装前需要签名，功能差异见[平台说明](../../PLATFORMS.md#ios)。
- Web 演示版仅供试用，暂不建议作为日常使用的主客户端。可[自行部署](../../../clients/web/DEPLOYMENT.md)，每个实例供一人使用，远程访问需要 HTTPS 和实例凭据。各端没有自动同步。

[平台说明与安装方法](../../PLATFORMS.md)

<a id="screenshots"></a>

## 产品演示

https://github.com/user-attachments/assets/165f1524-9084-4437-bebb-fa9e23ebd316

## 快速上手

1. 在「发现」选择内容分类，浏览站点，或搜索作品、标签、链接与番号。
2. 打开作品阅读或播放；将作品加入「收藏」，需要离线时选择下载。
3. 从主页「继续看 → 全部」接着看，在「收藏 → 更新」查看新章节。

需要登录或代理的站点，可在「我的 → 站点」与「我的 → 网络」中设置。

<a id="features"></a>

## 功能概览

| 功能 | 使用体验 |
| --- | --- |
| 跨站检索 | 按二次元、三次元和媒体类型筛选，多站搜索；粘贴链接或番号直达作品。 |
| 阅读与观看 | 吃瓜图文与视频；漫画滚动、翻页与双页阅读；视频选集、倍速和续播；小说书签、标注与朗读。 |
| 收藏与追更 | 分组整理收藏，保留阅读进度，查看新章节，订阅作者、频道与关键词。 |
| 在线游戏 | 免下载安装包游玩网页游戏，可切换全屏与虚拟按键。 |
| 离线与导出 | 下载漫画、视频、音声、小说、帖子与文章附件和游戏资源；导入导出 CBZ，将已完成的图集章节导出 PDF。 |
| 榜单与反搜 | 浏览本子、里番与 JAV 榜单，用图片查找作品线索。 |
| 作品资料 | 浏览、搜索与筛选作品资料，查看榜单原站详情，选择详情与搜索站点。 |
| 原站互动信息 | 查看支持站点的评论、回复与图片，在支持的直播间显示弹幕。 |
| 翻译与过滤 | 翻译标题、章节名、简介、标签、评论、正文、文本字幕和弹幕；当前语言词包优先，按标签屏蔽内容。 |
| 隐私与备份 | 应用锁、无痕浏览、封面模糊，以及支持平台上的防截屏；备份收藏、进度、订阅与设置。 |

## 支持的站点与服务

[查看完整站点清单、排行榜与图片反搜服务](../../SITES.md)

**第三方插件**由各自的作者独立发布和维护。README 中的仓库推荐仅供参考，安装插件或更新前，请自行判断其安全性。

<a id="faq"></a>

## 必要限制与常见问题

酒馆会把消息、角色设定、用户人格及匹配的世界书内容发送给所选的 OpenAI 兼容服务，可能产生费用。书库备份未加密，可含已保存的角色和会话。新版 Web 导出会排除模型连接、参数和密钥。旧备份可能含有这些数据，升级后旧文件中的密钥仍然存在，请妥善保管。参见[酒馆与世界书](../../SITES.md)。

不同站点提供的阅读、播放、评论、订阅和下载能力各不相同，以应用内实际显示为准。站点更新可能要求先升级应用。

图片反搜会将图片发送至所选服务；本机反搜历史未加密。手动登录时密码与 Cookie 可见，请留意屏幕分享。

**站点打不开或内容不可用？**

先检查网络，再按应用提示登录、完成年龄确认或站点验证。部分地区可能需要 VPN 或代理；内容与权限由原站决定。 可自动处理的生日验证只在本机已确认成年后填写固定日期 1999-12-31，不读取真实生日。

**评论和弹幕可以发送吗？**

评论、回复与直播弹幕仅供阅读。部分游戏资源站需要回复解锁时，会先显示回复内容，经你确认后才发送。

**如何保留收藏和进度？**

在「我的 → 备份」导出或恢复 .parkbak。恢复会合并数据，不包含下载文件；可选择携带 Cookie 等站点登录与确认状态，供其他设备复用，过期或绑定设备的会话可能需要重新验证。备份未加密，请妥善保管。 在线游戏存档不包含在 .parkbak 中；游戏内单独导入导出仅覆盖 localStorage，不含 IndexedDB，导出文件未加密。

**如何反馈问题？**

通过 Issues 提供应用版本、站点名称和复现步骤。请隐藏账号、Cookie、Token、备份文件与完整签名链接。

[日志说明](../../DIAGNOSTICS.md)

## Star History

<a href="https://www.star-history.com/#twobirdsfly/Hentai-Park&amp;Date">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="https://api.star-history.com/svg?repos=twobirdsfly/Hentai-Park&amp;type=Date&amp;theme=dark">
    <source media="(prefers-color-scheme: light)" srcset="https://api.star-history.com/svg?repos=twobirdsfly/Hentai-Park&amp;type=Date">
    <img alt="Star 数量随日期变化" src="https://api.star-history.com/svg?repos=twobirdsfly/Hentai-Park&amp;type=Date">
  </picture>
</a>

---

[AGPL-3.0 · 许可证](../../../LICENSE) · [第三方声明](../../licenses/README.md) · [平台说明](../../PLATFORMS.md)
