# 2026-12-04 GitHub 发布确认

- 已发布：[PhotoID Studio v1.2.1](https://github.com/chunguangwei/photoid/releases/tag/v1.2.1)，为 GitHub latest，非 draft/prerelease。
- 标签指向合并提交 e7ac86690f646a6d8381593f220ffa3e70a719bc；编译功能源码为99c593e，合并树与验证分支完全一致。
- APK：1.2.1 / 4057，cn.wcg.photoid，167,501,337 字节；SHA-256 `1a933ab58434b0b09b9ebdf8b5cf507ac25b5396d9aaaeffc67ce2a3f0e1486c`。
- 签名与公开1.2.0一致，仅支持 ARM32/64；两种架构的 Flutter 与 ONNX 库完整。
- 最终正式包覆盖升级成功，UID与首次安装时间保留，启动60秒后仍存活，无该进程原生致命崩溃。
- 自动回归264项、原生6项通过；线上版本解析另1项通过：1.2.0收到1.2.1更新，1.2.1不重复提示。
- APK、SHA256SUMS、iOS真实演示视频均已上传；GitHub返回的资源大小和SHA-256与本机逐一一致。

本轮只验证 Android15/ARM64 模拟器，没有 Android 真机。原先会启动崩溃的候选包仅保存在 diagnostics，未公开分发。

## App Store 独立进度

原应用1.2.0（55）仍是被拒／问题未解决，未处于审核队列。修复构建1.2.0（56）已由Xcode成功上传，尚待网页核对处理完成状态、关联构建、上传中英文截图及更新审核说明，再重新送审。没有发送重复申诉、没有新建App或更换Bundle ID。

正式中英文截图与结构化文案已准备，见 [build56材料](../1.2-build56/screenshots-and-video.md) 和 [元数据草稿](../1.2-build56/appstore-metadata.json)。Mac锁屏阻止网页继续操作，已请求用户解锁。清理用XCTest重连超时，正式App中新生成的一条项目样本制作记录 a2637e0ec990934f584d13b894ffc4d7 待恢复自动化后删除；之前导入系统相册的8张样本已全部删除。

## App Store 后续确认（同日 16:15）

用户解锁后已完成原应用重新送审。iOS 1.2.0（56）已显示「等待审核」，并已更新双语截图、商店文案、副标题和审核备注。Android 保持已发布的 1.2.1（4057）。详见[送审确认](../1.2-build56/resubmitted-2026-12-04.md)。前述锁屏是当时状态，现已解除；设备清理待办仍单独保留。
