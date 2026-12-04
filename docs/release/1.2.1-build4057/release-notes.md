## PhotoID Studio 1.2.1 — Android

- 修复部分常用规格选中原图后无法进入制作的问题，保留规格原有文件大小要求。
- 优化系统大字体下的首页布局、自定义规格显示及状态栏可读性。
- 改善可选语义模型的加载、失败提示和重试体验。
- 调整模型下载源优先级，保留断点续传和文件校验；照片与查询仍在本机处理。
- 保留人工选图、拍照入口及原有冷启动动画。

这是 Android 安装包更新。iOS App Store 审核另行推进，此 Release 不代表 iOS 已上架或审核通过。

下载 `app-release.apk` 安装；使用原正式签名。安装器内部版本码为 4057，以兼容此前带 ABI 偏移的分架构包（arm64 为 2055，x86_64 为 4055）。显示版本为 1.2.1，旧版 1.2.0 可通过应用内检查更新发现本版本。更新不是强制的。

## English

Fixes adopting source photos with common sizes, improves enlarged-text layout and status-bar readability, and adds clearer recovery for optional model downloads. Verified model-source fallback and resume remain available. Manual selection, camera entry, and the original launch animation are preserved.

Android release only. iOS App Store review is handled separately. Photos and semantic queries are processed locally; the optional model requires a consented download.
