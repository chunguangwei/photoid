---
layout: default
title: PhotoID Studio Support
---

> **当前开发版 1.2.0（51）**：按用户反馈简化为“选尺寸 → 选一批照片 → 点一张开始制作”，移除面向用户的示例入口。常用 33 个规格和自定义输入直接可用，主流程不再要求建任务；原有记录和高级工具保留。见 [简版交互说明](release/next-photo-finder/ux-1.2.0-build51.md)。build50 材料为历史，不能作为本版最终上架素材。

# PhotoID Studio / 智能证件照

Prepare portrait files on your device: custom dimensions and KB limits, background replacement, cropping, advisory checks, and original JPEG with JSON report export.

在本机按自定义像素与 KB 要求准备照片，支持换底、裁剪、参考检测及 JPEG 与 JSON 报告导出。

PhotoID Studio is an independent photo-preparation tool. It is not affiliated with a government agency, does not issue documents, and does not guarantee acceptance. Confirm current requirements with the receiving organization.

本应用与政府机构无关，不出具官方证件，不保证照片被接收。请核对接收机构最新要求。

## Next update / 下一版开发准备

A task-aware local photo finder can review a selected folder or file batch with on-device face detection and crop estimates. Manual photo selection stays available. This feature is in development; see [capabilities and limits](photo-finder) and [release preparation](release/next-photo-finder/).

下一版开发新增按任务要求在本机找照片，可从所选目录或多文件中查看人脸检测、原因和裁剪像素估计，保留人工选图。尚未发布，详见[能力与边界](photo-finder)及[发布准备](release/next-photo-finder/)。

## Support / 支持

Email / 邮箱：[chunguangwee@gmail.com](mailto:chunguangwee@gmail.com)

For help, include your app version, device/system version, and steps to reproduce. Do not send identity documents or personal photos in a public issue.

反馈时请提供应用版本、设备系统版本及复现步骤，不要在公开 Issue 上传证件或个人照片。

- [Privacy policy / 隐私政策](privacy-policy)
- [Source and issues / 源码与问题反馈](https://github.com/chunguangwei/photoid)
- [Android releases / Android 下载](https://github.com/chunguangwei/photoid/releases/latest)

Photo processing runs locally. Google ML Kit may send technical diagnostics and usage metrics; see the privacy policy for details.

照片在本地处理，Google ML Kit 可发送技术诊断与使用指标，详见隐私政策。

## 当前发布与审核进度

- [Android 1.2.1 发布确认与校验](release/1.2.1-build4057/published-2026-12-04.md)
- [iOS build56 正式截图及演示](release/1.2-build56/screenshots-and-video.md)
- [App Store 实时状态核对](release/1.2-build56/appstore-status-2026-12-04.md)
