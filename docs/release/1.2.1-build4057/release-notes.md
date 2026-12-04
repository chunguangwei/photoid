## PhotoID Studio 1.2.1 — Android

- 修复部分常用规格选中原图后无法进入制作的问题。
- 优化大字体下的首页布局、自定义规格显示及状态栏可读性。
- 改善可选语义模型的加载、下载重试和恢复体验，保留断点续传及文件校验。
- 修复部分 Android CPU 环境中的模型预热及推理退出问题。
- 保留人工选图、拍照入口及原有冷启动动画。

下载 `app-release.apk` 安装。支持 Android 8.0 及以上、ARM32/ARM64；不支持 x86/x86_64。沿用原正式签名，已验证由正式 1.2.0 覆盖升级至 1.2.1。内部版本码为 4057，应用内旧版检查更新可识别本版本。

验证：264 项自动回归及 6 项 Android 原生集成测试通过，另验证最终正式包的签名、完整运行库、覆盖升级和启动稳定性。原生测试环境为 Android15/ARM64 模拟器；本轮没有连接 Android 真机。

这是 Android 更新。iOS 的原应用审核另行推进，此 Release 不代表 iOS 已上架或审核通过。[iOS 1.2.0（56）真实流程演示](https://github.com/chunguangwei/photoid/releases/download/v1.2.1/review-flow-ios-build56.mp4)使用授权项目素材，包含实际的查询排序与制作导出；照片和查询在设备本机处理。

## English

Fixes preparing photos with common specifications, improves enlarged-text layout and download recovery, and addresses model-startup compatibility. Manual selection, camera entry, and the original launch animation remain available.

Android 8+ on ARM32/ARM64 only. Signed with the existing release key and tested as an in-place upgrade from 1.2.0. Validation includes 264 automated tests, 6 native integration tests on an Android15 ARM64 emulator, and final signed-package checks. No physical Android device was connected for this release.

The optional semantic model is downloaded after consent; photos and query text are processed locally. iOS App Store review is separate and remains pending resolution.
