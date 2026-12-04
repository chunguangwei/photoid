# iOS ONNX 构建恢复

## 方案

上游 CocoaPods 归档 `download.onnxruntime.ai/pod-archive-onnxruntime-c-1.30.0.zip` 的证书主机名校验失败，备用官方 CDN 路径也未取得可用文件。本机仍保留上一次正常构建使用的 ONNX Runtime 1.30.0：C SDK 约 243 MiB、Objective-C 包装源码约 128 KiB。

本次固定这份已使用过的本地基线，沿用原始 CocoaPods spec 数据，模型和 ONNX Runtime 版本不变。清单记录 97 个 SDK 文件/链接及文件 SHA-256；SDK 包内版本标明 1.30.0，XCFramework 包含 iPhone arm64 切片。许可证保留在依赖缓存内。

**来源边界：** 清单的 SHA-256 用于固定和复验本地基线，没有将其描述为从本次远端下载独立取得的官方签名或归档校验值。没有关闭 TLS 校验，没有下载未知替代二进制。

## 复现

首次从已有且与清单一致的 Pods 备份准备缓存：

```sh
python3 scripts/prepare_ios_ort.py --from-pods ios/Pods
```

也可以将同一份缓存备份恢复到 `ios/.ort-cache/1.30.0/`，然后验证：

```sh
python3 scripts/prepare_ios_ort.py
```

校验通过后，Podfile 自动使用 `.ort-cache/1.30.0/onnxruntime-c` 和 `onnxruntime-objc` 两个本地依赖；Podfile.lock 记录相对路径，版本保持 1.30.0。缓存若损坏或缺文件会明确拒绝使用，不能修改清单来让未知文件通过。缓存和大型二进制不提交 Git。

```sh
pod install --project-directory=ios --no-repo-update
flutter build ipa --release --no-pub --build-number=56 --export-method=app-store
```

本机原有 Xcode Team、签名与 Bundle ID 配置保留。归档成功后还需检查 IPA 的版本、签名、分发 profile，并完成设备验收；`build ipa` 不等于已上传 App Store。

## 移机与 CI

新机器必须先取得与清单一致的 SDK 缓存备份并验证，或在官方源恢复后重新验证同版本来源。Git 仓库本身不包含这 243 MiB SDK。不要在只有 Pods 一份 SDK 时先清空 Pods/缓存。

## 自动验证

`python3 -m unittest discover -s test/build_tools -v` 覆盖缓存准备、原始 Pods 不变、文件篡改拒绝、缺文件不发布半成品、外部符号链接拒绝、Podspec 版本篡改拒绝。Podfile 调用同一校验器，在依赖解析前校验当前缓存。

## 2026-12-04 实际结果

- `pod install --no-repo-update` 成功。两个 ONNX Pod 的规格校验码与原锁文件一致，均为 1.30.0；只有依赖来源切为相对本地路径。
- `flutter build ipa --release --no-pub --build-number=56 --export-method=app-store` 最终成功。最终归档约 38.7 秒，IPA 导出约 40.1 秒。
- 最终产物：`build/releases/1.2.0-56/photoid.ipa`，77,664,549 字节。
- SHA-256：`903119485fb2030812c87187eab3c3badc28026ef3c5355b2d52e5abd71a58f9`。
- 包内版本 1.2.0（56），Bundle ID `cn.wcg.idphoto`，Team `CCTFP9X3SW`，最低系统 iOS 17.0（沿用现有 Xcode 配置）。
- `codesign --verify --deep --strict` 通过；分发 profile 无设备名单、非全设备分发，`get-task-allow=false`，App ID 正确，profile 到期时间为 2027-11-11。未含 XCTest / integration_test framework。
- 离线依赖备份：`build/dependencies/onnxruntime-local-1.30.0.zip`；SHA-256 `4bfa3e9e58d4b689316c1e706cf05349972336e513f247702536fe76a3dd6264`。已解压到临时目录并重新通过清单校验，包括内部符号链接。移机或清理 build 前应另存备份。
- 离线缓存部分的独立只读代码复核未发现 Critical/Important 或可行动 Minor 问题；后续 FFI 符号修复通过实际归档与 IPA 的 RED→GREEN 检查。

## Release FFI 符号检查

初次成功签名导出后，补充检查发现 `_OrtGetApiBase` 不在全局导出表中，而既有 build55 保留此符号。Dart 的 `DynamicLibrary.process()` 依赖这个入口；仅能生成 IPA 不能证明该运行库可以加载。初次包及其校验记录已移出候选目录，放在 `build/diagnostics/ort-symbol-stripped/`，不得用于送审。

链接器保留参数已加入共享的 `ios/Flutter/OnnxRuntime.xcconfig`，由 Debug 与 Release 引入。仅设置链接参数仍不足以通过归档后的检查：实际 Release 设置显示 `STRIP_STYLE=all`。随后依照 [Flutter FFI 的符号清理说明](https://docs.flutter.dev/platform-integration/legacy-ffi-plugin#stripping-symbols)，改为 `non-global`，保留全局 FFI 符号。Team、签名、最低系统及模型版本未改变。

新增产物检查：

```sh
python3 scripts/verify_ios_ort_export.py path/to/Runner.app
```

此命令针对真实 Mach-O 全局导出表运行：build55 为阳性对照；最初 build56 明确失败；最终 build56 归档及从最终 IPA 解出的应用均通过。最终 IPA 同时通过严格签名和分发 profile 检查。它确认入口符号可被查找，不代替真机模型推理、照片授权与交互验收。

本次完成打包与分发签名检查，未安装到手机、未上传 App Store、未重新送审。真机与 iPad 验收仍是后续步骤。
