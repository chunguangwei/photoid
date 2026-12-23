---
layout: default
title: PortraitSet App Store
---

# PortraitSet · 人像集 2.0.0（4067）

应用标识为 `cn.wcg.portraitset`，面向 iPhone，最低 iOS 15.5。App Store 版本字段须与包内 2.0.0 一致。免费，主类别为摄影与录像。当前选择 147 个地区，中国大陆及欧盟 27 国不供应，关闭新地区自动加入。GitHub Android 发布与 Apple 审核相互独立。

## 商店与送审

- [支持页](https://chunguangwei.github.io/photoid/) 和 [隐私政策](https://chunguangwei.github.io/photoid/privacy-policy) 均提供中英文。使用对应语言的六张 iPhone 实际界面截图。审核附件使用 52 秒流程演示，标注录自较早测试构建、输入样本由脚本提供。未展示系统分享操作。
- 不需要账号。选尺寸后批量选择两张以上人像，对比预计裁剪清晰度，选定一张，编辑并存入清单，增加另一尺寸，核对成片文件并导出 ZIP。基础流程无需额外下载。可选文字排序需用户确认下载约 287 MB 模型。
- 如实说明此前未上架的 PhotoID Studio 与本项目的关联。对比和多份交付已存在于 4065。应用不签发证件、不保证受理，文件检查仅用于技术参考。
- 分级按实际功能填写。应用无社交发布、聊天、广告、赌博、购买、自由网页浏览或医疗指导。系统选片和系统分享只处理用户指定的内容。内容版权按随包素材、演示授权和第三方组件实际情况确认，保留许可证。
- iOS 通过系统网络功能下载模型，无自研加密。包内 ITSAppUsesNonExemptEncryption 为 false。若库或用途改变，应重新核实。

## 数据与权限

相机用于拍摄，图库读权限用于展示授权范围并滑选，写权限用于导出。系统设置可撤销。人脸位置、角度和数量用于本地筛选和裁剪，无身份识别。要求截图由 Apple Vision 在本机识别。文件提供方和分享目标由用户选择。

[Google ML Kit 的 iOS 数据说明](https://developers.google.com/ml-kit/ios-data-disclosure) 列出安装级标识符、API 事件和配置、设备与应用信息、延迟和错误码。App 隐私申报须考虑 SDK 的分析与诊断用途。逐项核对标识符、产品交互、性能和其他诊断数据的用途、关联方式以及是否追踪。安装级标识符与广告标识符用途不同。应用不使用广告定向或跨应用追踪。不可仅凭照片在本机处理就勾选“不收集数据”。

[Apple 隐私详情](https://developer.apple.com/app-store/app-privacy-details/) · [审核指南](https://developer.apple.com/app-store/review/guidelines/) · [操作与历史验收](studio-2.md)
