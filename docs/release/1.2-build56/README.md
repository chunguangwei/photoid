# 1.2.0（56）设计修复候选

2026-12-04。沿用原 PhotoID Studio 应用与 Bundle ID `cn.wcg.idphoto`，营销版本仍为 1.2.0，构建号升至 56。已通过开发签名原位更新至连接的 iPhone 13 并启动；尚未上传或提交 App Store 审核。不得把既有 build55 的安装包当作本次新包。

## 已实现

- 移除系统字体的全局 130% 限制。窄屏大字模式下，首页功能入口转为单列并按内容伸展。
- 修复英文自定义规格底色选择器在 320pt、200% 字体下横向溢出的问题。
- 模型管理明确区分初始化中、存储失败和正常状态；初始化失败可重试，未就绪前不提供无效下载按钮。下载和删除失败给出就近提示；错误内容支持辅助技术动态播报。
- 模型下载/进度/已装大小统一使用十进制 MB。移除没有实际网络限制作用的“仅 Wi-Fi”开关，保留真实的连接建议。
- 修复内置常用规格进入制作失败：记录校验支持规格库的最大 10 MB，全部 33 项可原样保存、重新读取；超过上限仍拒绝。
- 人工选图、拍照、现有制作能力及原有 5 秒可跳过冷启动动画保留。没有新建应用、换 Bundle ID、增加内置示例或更换 API 域名。

## 文案与图示

- [英文审核说明草稿](review-notes-en.txt)
- [英文商店文案](store-copy-en.txt)
- [中文商店文案](store-copy-zh.txt)
- [截图与连续演示采集说明](screenshots-and-video.md)
- 工程视觉渲染：项目根目录 `build/design-review-2026-12-04/`，通过 `test/tools/capture_design_fixes.dart` 生成。它们是 widget 工程图，包含故障注入状态，不是真机截图，也不是可直接上传的商店素材。

已留存的工程对照：[200% 英文功能入口](ui-review/home-tools-large-en.png)、[200% 中文功能入口](ui-review/home-tools-large-zh.png)、[模型错误恢复](ui-review/model-error-en.png)。

推广文本限制按 [Apple 平台版本信息](https://developer.apple.com/help/app-store-connect/reference/app-information/platform-version-information/) 核对：不超过 170 字符；描述不超过 4000 字符。文案区分随包抠图模型与用户确认后下载的可选语义模型，不再使用无法证实的竞品排他性比较。

历史 build55 送审稿保持原样，当前候选以本目录为准。`integration_test/enhanced_capture_test.dart` 的查询已改为符合现有肖像素材的描述；该脚本本轮未在设备执行，也不能以同一人物的变体批次单独证明语义区分能力。

## 验证与限制

具体命令与最终结果见 [验证记录](verification.md)。已通过自动回归及工程渲染的项目，与以下尚未完成的项严格区分：

1. **iOS 构建已恢复。** 将此前保留的 ONNX Runtime 1.30.0 SDK 固定为经清单校验的本地依赖，保持原规格校验码与版本。已成功归档并导出 App Store IPA，包内版本 1.2.0（56）、Bundle ID `cn.wcg.idphoto`、分发 profile 与签名已核对。详见[构建恢复](native-build-recovery.md)。已安装，未上传。
2. **真机验收进行中。** iPhone 13 已从 build55 原位更新至 build56，无卸载操作；安装与启动结果已核对。独立 QA App（`cn.wcg.idphoto.qa`）的原生人脸/HEIC/资源限制和处理导出共 3 项集成测试已通过，可视流程因未处于前台被跳过，不能计作通过。iPhone 镜像连接失败，用户已授权 Xcode/Flutter 自动测试；iPad 实机不可用，当前 Xcode 目录没有 Simulator 应用。现有 Google ML Kit 依赖另有 Apple Silicon 模拟器架构限制。未把 widget 测试冒充 iPhone/iPad 验收。
3. **最终商店截图与连续演示未补录。** 需要可正常操作的最终设备构建，按采集说明补拍。

## 下一步

打包与原位安装已完成，继续用独立 QA App 完成设备验收并补录真实素材。最后核对 App Store Connect 是否有新的书面回复，再决定提交时机。App Store 分发 IPA 不直接用作普通 USB 开发安装包。

2026-12-04 审核页面仍是 build55 被拒、8 条消息，Apple 最后回复 11 月 26 日，我们最后回复 11 月 27 日。本轮没有发送新消息、创建新申诉或重复送审。上述修复不代表已经解除 4.3，也不保证通过审核。
