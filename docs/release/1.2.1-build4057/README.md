# Android 1.2.1（4057）发布记录

版本源：`pubspec.yaml` 的 `1.2.1+4057`；GitHub 标签 `v1.2.1`。应用包名仍为 `cn.wcg.photoid`。

## 版本码选择

旧公开版显示版本为 1.2.0。此前本地分架构 APK 的实际版本码为 arm64 2055、x86_64 4055。因此本次通用包使用 4057，避免以 57 的版本码替换较高 ABI 版本码而被 Android 拒绝。后续构建码应继续递增，不能回退到 58。

本次只提供通用 APK 作为 GitHub 应用内更新的下载目标，避免现有升级器优先 arm64 包时把不兼容 ABI 包选给其他架构。AAB 作为渠道发布准备另存，不代表已发布到 Google Play。

## 验证

- 264 项自动回归已通过。
- Android 模拟器：API 35 / Android 15 / arm64。未连接 Android 真机，不能宣称真机通过。
- 最终 APK、AAB、签名一致性、覆盖升级和模拟器原生流程测试：构建完成后补记实际结果。

## iOS 独立状态

本次源代码版本递增，不改变已安装的 iPhone 1.2.0（56），也没有修改 App Store 版本记录。实时页面核对见 [App Store 状态](../1.2-build56/appstore-status-2026-12-04.md)：1.2.0（55）被拒、问题未解决，没有处于排队审核状态。尚未上传 build56 或新 iOS 包。

## 架构打包修复

旧公开 APK 的 arm64、armeabi-v7a 中包含 ONNX 1.30.0，但 x86_64 只带 Flutter 等库而缺少 libonnxruntime.so。新增 `scripts/verify_android_abis.py` 按所有 JNI 目录检查 Flutter、ONNX 库和 ELF 架构：在旧公开包及首次重打包均正确报错。Gradle 显式清除默认 ABI 并仅保留 ARM32/64；最终包必须通过同一检查后再发布。本包不宣称支持 x86_64，4057 的选择也不是对历史 x86_64 包的可用性保证。

## 原生启动兼容性修复

实际安装后发现旧公开包与初始新版均在 Apple Silicon 宿主的 Android15/ARM64 模拟器启动预热时退出。崩溃为 `libonnxruntime.so+0xafa214` 的 SIGILL，反汇编对应 RDSVL；模拟环境报告 SME2，但该指令无法使用。独立启动回归及原有制作测试在修复前均复现退出，因此不能把最初的 `am start Status: ok` 视为应用稳定启动通过。

按 ONNX Runtime 官方会话配置，在 Android 上使用 `mlas.disable_kleidiai=1` 选择更保守的 CPU 内核，覆盖 MODNet 和语义模型；iOS 不设置该配置。没有替换模型或第三方库。FFI 配置参数分配与释放已复核。新增启动/重复分割原生回归，修复后 1 项通过；原有检测、HEIC/资源限制、真实分割与 ZIP 交付、中英文找图 UI 共 4 项通过。最终 release 启动存活与语义向量回归仍按实际结果补记。

依据：[ORT 官方配置键](https://github.com/microsoft/onnxruntime/blob/main/include/onnxruntime/core/session/onnxruntime_session_options_config_keys.h)、[Apple Silicon ARM64 Android 模拟器 RDSVL 问题](https://github.com/google-ai-edge/mediapipe/issues/6293)。当前没有 Android 真机，不将模拟器结果称为真机验收。
