## 中文

### 新功能
- Flutter 版的发现页新增最新视频列表。向下滚动可继续加载，列表按各网站的更新顺序混合显示视频。
- 内置 YDC、YAS 和 Hitomi 插件，支持在发现页打开常用网站。
- Swift 试用版的发现页使用各网站的最新视频栏目，滚动到列表末尾时继续加载。

### 修复
- YDC 更新了默认域名，并从详情页读取当前播放器地址。

### 注意事项
- iPhone 和 iPad 的 IPA 需要用适用于设备的方式签名后安装。
- Android 原版和签名不同的版本无法直接覆盖安装。更换安装包之前请先备份应用数据。

## English

### New
- The Flutter Discover tab now lists recent videos from each site's latest feed and loads more as you scroll.
- Bundled YDC, YAS, and Hitomi plugins are available alongside favorite-site shortcuts.
- The Swift preview uses each site's latest video feed in Discover and loads more cards when you reach the end.

### Fixes
- YDC uses the updated default domain and reads the current player address from the detail page.

### Notes
- Sign the IPA for your iPhone or iPad before installing it.
- Android builds signed with a different key cannot replace your existing installation. Back up your app data before switching packages.
