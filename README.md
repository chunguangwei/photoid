# 智能证件照 PhotoID

> **[PhotoID 2 · 2.0.0（4065）预发布版](https://github.com/chunguangwei/photoid/releases/tag/v2.0.0-rc.1)** · iOS 和 Android 共用新的工作室、双图对比和制作清单。详见[体验路径与验收范围](docs/studio-2.md)。已发布的 [Android 1.2.1](docs/release/1.2.1-build4057/README.md) 和 [iOS 1.2.0（56）送审记录](docs/release/1.2-build56/resubmitted-2026-12-04.md) 保持独立。

**English** | [中文](#中文)

## English

PhotoID 2 is available as an Android pre-release and iOS source. The shared Flutter interface adds side-by-side comparison and recent projects. The signed APK upgrades the stable Android app in place. Export important projects before upgrading.

PhotoID prepares portrait files on your device: find candidates against task requirements, choose a source manually, adjust crops and backgrounds, control JPEG size, and check the actual files. Photo processing stays local; sharing, file providers and SDK technical diagnostics follow the privacy policy.

### Features

The [local photo finder](docs/photo-finder.md) supports common or custom sizes, batches of library photos and local folders, face/crop-resolution references, and optional on-device semantic ranking. **Manual Files, Photos and camera selection remain available.** The original skippable brand intro is preserved.

Android 1.2.1 (4057) includes the latest fixes; see [release verification](docs/release/1.2.1-build4057/README.md). The [application tasks and file delivery](docs/release/1.1-build49/README.md) workflow remains available: saved requirements, read-only file checks, multiple outputs and ZIP delivery. iOS App Store approval is still pending resolution of the existing 4.3 rejection; the current iPhone build is 1.2.0 (56).


Version 1.0.0 adds a custom-requirements workspace, accessible glass navigation, original JPEG + JSON file checks export, and reliability fixes. [Download Android](https://github.com/chunguangwei/photoid/releases/latest) · [Review and release preparation](docs/release/1.0-build48/README.md).


- 🏠 **Custom requirements workspace** — create reusable specifications, use quick actions, and browse common sizes; floating glass navigation respects contrast and iOS Reduce Transparency
- 📷 **Capture or import** — shoot directly in the app (front/back camera switch with a portrait outline guide) or pick an existing photo
- ✂️ **Hair-level cutout & five background colors** — on-device MODNet matting keeps fine hair strands; the photo is pre-cropped to the head-and-shoulders region before inference so full-body shots no longer leave patches of ground or scenery behind. Switch between blue / white / red / gray / dark-blue **instantly** (no re-processing), with a per-spec recommended default
- 🎯 **Auto framing & cropping** — locates the real hairline from the matte for composition; pads with the background color instead of cutting off the head or shoulders. Pinch/drag to fine-tune, ratio always locked
- 💆 **Retouch & clarity (two independent sliders, both reset to 0 on every entry — the app never reuses your last strength)** — face-only edge-preserving surface blur removes pores, fine lines and blemishes while keeping eyelids, lips and nose wings crisp (edges are found by *local gradient*, so a blemish is smoothed out but a feature outline is not), plus even skin tone, brightening & warming for a healthier complexion and subtle slimming; clarity sharpens luminance only (no color fringing) and adds punch via an S-curve and vibrance
- ✅ **Compliance check** — format, file size (KB), pixel size, aspect ratio, background color, head ratio, head centering, and eyes-open checks against built-in specs
- 📁 **Original file delivery** — share the actual JPEG and a JSON report of dimensions, bytes and advisory checks
- 🎓 **Custom file naming** — files get an auto-generated name by default; rename freely (e.g. student IDs) for easy archiving
- 📚 **33+ built-in specs** — one-inch, two-inch, visa, exam and more, plus custom spec creation
- 🗜️ **KB resize tool** — recompress any photo into a target file-size range
- 🖼️ **My Album** — browse and manage saved ID photos locally
- 🌐 **Bilingual UI** — 中文 / English, switchable in-app
- 🌙 **Dark mode & adaptive UI** — full light/dark themes follow the system; confirmation dialogs render Cupertino-style on iOS; global text scaling is clamped (0.85–1.3) so large-font accessibility settings never break layouts
- 🔄 **In-app self-update (Android)** — GitHub Release based OTA update check; iOS international release is being prepared
- 🔒 **100% local processing** — no account, no upload, no watermark, works offline

ML Kit processes photos locally, but its SDK may transmit diagnostic and usage metrics. GitHub update checks also use the network. See the [privacy policy](docs/privacy-policy.md).

[Current UI render previews](docs/ui-preview-2026-10-21/README.md) (not device screenshots).

### Screenshots

These screenshots show the previous release; current UI previews and native verification limits are documented in the release preparation notes.
| Home | Edit | Result |
| --- | --- | --- |
| ![Home](assets/screenshots/home.png) | ![Edit](assets/screenshots/edit.png) | ![Result](assets/screenshots/result.png) |

### Tech Stack

- **Flutter 3.47.2** (Dart) — cross-platform UI
- **MODNet (ONNX Runtime)** — hair-level portrait matting, on-device inference
- **Google ML Kit** — Face Detection, on-device inference
- **image** + custom raw-buffer operators — compositing, resizing, retouching
- **gal / http / package_info_plus** — gallery saving, GitHub Release update check, version info
- Built-in spec library (`assets/photo_specs.json`) with 33+ specs describing dimensions and compliance rules

### Quick Start

```bash
git clone https://github.com/chunguangwei/photoid.git
cd photoid
flutter pub get
flutter run
```

See [docs/development.md](docs/development.md) for architecture, build, test and release details.

### Platform Support

- Android 8.0 (API 26)+ on ARM32 / ARM64
- iOS 17.0+ for the current build56 review candidate

### Release Signing

Since v0.2.0, release builds are signed with a dedicated release keystore
(configured via the gitignored `android/key.properties`; without it the build
falls back to the debug signature, which must never be distributed). The
in-app updater only installs APKs signed with the **same** key — losing the
keystore means existing users can no longer upgrade and must reinstall.
**Back up the keystore file and its passwords.** Users coming from a
differently-signed build also need one uninstall/reinstall.

### License

Non-Commercial License — free for personal use; **commercial use requires the author's written permission: please contact chunguangwee@gmail.com.** See [LICENSE](LICENSE).

### Disclaimer

Compliance results are advisory only. The final acceptance of an ID photo is always determined by the reviewing authority. Verify against the official requirements of the target institution before submitting.

---

## 中文

PhotoID 是一款**纯端侧**的 AI 证件照制作应用。支持拍摄或从相册导入照片，自动完成智能抠图换底、基于人脸检测的自动构图裁剪、合规检测，并以自定义文件名保存（默认自动生成）——**全部在本地处理，照片不会上传到任何服务器**。

### 功能特性

[按尺寸本机找照片](docs/photo-finder.md)支持常用或自定义尺寸、相册批量照片和文件夹导入，提供人脸及裁切分辨率参考，以及可选的端侧语义排序。**保留人工“文件”、图库和拍照入口，以及原有冷启动动画。**

Android 1.2.1（4057）包含本轮修复，修复与验证结果见[版本记录](docs/release/1.2.1-build4057/README.md)。原有[报名任务与文件交付](docs/release/1.1-build49/README.md)保留：已有文件检查、规格记录、多份成片和 ZIP 导出。iOS 原 1.2.0（55）的 4.3 拒绝仍待解决，iPhone 已安装 1.2.0（56），尚未重新送审。


v1.0.0 新增自定义规格工作台、玻璃导航、JPEG + JSON 文件交付及稳定性修复。[下载 Android](https://github.com/chunguangwei/photoid/releases/latest) · [送审与发布准备](docs/release/1.0-build48/README.md)。


- 🏠 **自定义规格工作台**——突出可复用的报名要求、快捷工具和常用规格，浮动玻璃导航适配高对比度及 iOS 减少透明度
- 📷 **拍摄 / 上传**——应用内直接拍摄（支持前后置切换与人像轮廓参考框），或从相册导入现有照片
- ✨ **发丝级抠图 · 五色换底**——端侧 MODNet 抠图保留发丝细节；抠图前先粗裁到头肩范围，全身照不再残留大块地面或景物。蓝 / 白 / 红 / 灰 / 深蓝**秒切**（无需重新生成），规格自带推荐默认色
- 🎯 **自动构图裁剪**——从抠图掩码定位真实发际线构图；画幅不够时用底色补边，不会切掉头顶或肩膀。支持双指缩放 / 拖动微调，比例始终锁定
- 💆 **美颜 · 清晰度双滑杆（每次进入都从 0 开始，不记忆上次强度）**——美颜只作用于人脸：边缘保护表面模糊磨掉毛孔细纹与色斑痘印（靠局部梯度识别五官轮廓，磨得干净又不糊五官）、匀肤、提亮暖肤改善气色、轻度瘦脸；清晰度作用于整图：只锐化明暗不动色彩（无彩色描边）+ S 曲线通透 + 智能鲜艳度
- ✅ **合规检测**——格式、文件大小（KB）、像素尺寸、宽高比例、底色、头部占比、居中、睁眼逐项校验
- 📁 **原始文件交付**——导出实际 JPEG 与 JSON 报告，包含像素、字节数及参考检测结果
- 🎓 **自定义文件名**——默认自动生成文件名，可改为学号等任意名称，便于归档管理
- 📚 **33+ 内置规格**——一寸、二寸、签证、考试报名等，支持自定义规格
- 🗜️ **改 KB 工具**——任意照片重新压缩到目标大小范围
- 🖼️ **我的相册**——本地浏览与管理已保存的证件照
- 🌐 **中英双语**——中文 / English，应用内切换
- 🌙 **深色模式与双端适配**——亮/暗主题跟随系统；iOS 确认弹窗自动切换 Cupertino 风格；全局字体缩放受控（0.85–1.3），系统大字体不撑破布局
- 🔄 **Android 自升级**——基于 GitHub Release 的更新检查；iOS 海外版筹备中
- 🔒 **全部本地处理**——无需账号、不上传、无水印，离线可用

照片在本地处理，但 ML Kit SDK 可能发送诊断与使用指标，GitHub 更新检查也会联网。详见[隐私政策](docs/privacy-policy.md)。

[新版 UI 渲染预览](docs/ui-preview-2026-10-21/README.md)（非真机截图）。

### 应用截图

以下为上一版截图；新版 UI 预览及真机验证范围见发布准备记录。
| 首页 | 编辑 | 结果页 |
| --- | --- | --- |
| ![首页](assets/screenshots/home.png) | ![编辑](assets/screenshots/edit.png) | ![结果页](assets/screenshots/result.png) |

### 技术栈

- **Flutter 3.47.2**（Dart）——跨平台 UI 框架
- **MODNet（ONNX Runtime）**——发丝级人像抠图，端侧推理
- **Google ML Kit**——Face Detection 人脸检测，端侧推理
- **image** 包 + 自研原始缓冲区算子——合成、缩放、精修
- **gal / http / package_info_plus**——相册保存、GitHub Release 更新检查、版本信息
- 内置规格库（`assets/photo_specs.json`），含 33+ 条规格，描述各证件照尺寸与合规规则

### 快速开始

```bash
git clone https://github.com/chunguangwei/photoid.git
cd photoid
flutter pub get
flutter run
```

架构、构建、测试与发布流程详见 [docs/development.md](docs/development.md)。

### 平台支持

- Android 8.0（API 26）及以上
- iOS 15.5 及以上

### 发布签名

自 v0.2.0 起，release 构建使用专用正式 keystore 签名（通过 gitignored 的
`android/key.properties` 配置；缺该文件时回退 debug 签名，**绝不可用于分发**）。
应用内自升级只接受**同签名**覆盖安装——keystore 丢失意味着老用户无法再升级，
只能卸载重装。**务必备份 keystore 文件及其密码**；从其他签名版本升级的用户
同样需要卸载重装一次。

### 许可证

本项目采用非商业许可证：个人使用免费；**商业使用需获得作者书面授权，请联系 chunguangwee@gmail.com。** 详见 [LICENSE](LICENSE)。

### 免责声明

合规检测结果仅供参考，证件照最终是否合格以官方审核为准。请在提交前自行核对待办机构的官方要求。
