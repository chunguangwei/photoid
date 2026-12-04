# Build 56 验证记录（2026-12-04）

## 自动验证

| 检查 | 结果 |
|---|---|
| `flutter test --no-pub --no-version-check --reporter expanded` | 264 项全部通过，0 失败（新增状态栏及内置规格回归） |
| `dart analyze lib` | No issues found |
| `dart analyze test` | No issues found |
| `dart analyze integration_test` | No issues found |
| `flutter test test/tools/capture_design_fixes.dart --no-pub --no-version-check` | 1 个工程渲染用例通过，12 张中英文工程图已生成并检查关键图 |
| `git diff --check` | 无空白错误 |
| Pub 锁文件 | 恢复原始内容，`git diff --exit-code -- pubspec.lock` 通过；没有依赖版本升级 |
| 恢复锁文件后重跑 | 不设置镜像环境变量，以默认 `flutter test --no-pub --no-version-check test/accessibility_text_test.dart` 重跑，3 项通过 |
| 商店文案 | EN/ZH 推广文本均不超过 170 字符，描述均不超过 4000 字符 |

测试恢复期间使用 `PUB_HOSTED_URL=https://pub.flutter-io.cn` 下载缺失的 Pub 包，并以锁文件与校验值保持版本；项目与 Flutter 工具自身的临时锁文件 URL 改动已恢复。没有引入新依赖。已存在的 Xcode 配置及其他未提交文件保留，未并入本次修复。

`flutter analyze` 的 LSP 初始化在此含中文路径环境报 `FormatException: Unterminated string`，所以改用 SDK 的 `dart analyze`。整个仓库的 `dart analyze` 另外列出 18 条既有 ONNX 插件/示例目录 info；本次应用、测试及集成测试三个目录单独检查均无问题，没有将全仓库描述为零提示。

## 回归覆盖

- 全局缩放：生产 `PhotoIdApp` 在系统 200% 字号下将 16pt 文本正确放大为 32pt；修复前为 20.8pt。
- 首页：320pt 宽度、200% 字号下中英文功能标签不截断，主入口可读。
- 页面：中英文、明暗模式下，首页、规格详情、自定义规格、KB 工具、设置、找照片设置和模型页的 200% 字号布局检查。
- 模型：初始化过程中不提供下载；存储失败显示错误与重试；重试成功恢复下载入口；已装 287,000,000 字节显示 287 MB；删除失败后保留模型、提示原因并恢复操作。
- 下载：真实 loopback HTTP 源中途断流，页面显示错误并保留断点；点击续传后文件 SHA 校验与原子发布成功，模型变为 ready，下载字节为 `abc`。
- 既有人工选图、取消、过期任务阻止采用、模型开关、制作与导出相关测试继续通过。

全局字体、存储失败、MB 单位、删除失败和英文首页截断均先观察到预期测试失败，再修复通过。扩大 200% 页面覆盖后又观察到自定义底色下拉框横向溢出 61px，补 `isExpanded` 后对应 27 项审核回归通过。没有修改测试期望以掩盖布局错误。

## 独立复核

`design_fix_final_review` 只读检查了本次代码与文案，未发现 Critical/Important 回归。提出下载错误页面缺少直接 widget 覆盖的 minor，随后已用真实断流→续传测试补足。之后发现的自定义下拉框问题通过 RED→GREEN 验证，没有再次派发重复复核。

## 可视化与设备边界

`ui-review/` 中的图片来自 Flutter widget 工程渲染，使用测试字体和临时数据；错误图通过存储异常注入生成。它们用于审查布局与错误恢复，不能作为原生相册、模型识别质量、真机性能或 App Store 最终截图的证据。

- 工程图正常字号与 200% 字号已检查：功能卡片文字完整，重试按钮可达，模型页错误提示不覆盖操作。
- USB 识别到 iPhone 13，iPad Air 实机不可用。
- iPhone 镜像连接/重试均提示无法连接；未改变用户的账户或网络设置。
- `/Applications/Xcode.app/Contents/Developer/Applications` 不存在，无法用 Simulator 应用操作；原生构建还报告现有 Google ML Kit 模拟器 arm64 限制。
- **未完成**：原生相册滑动多选、目录授权、真实模型排序、iPad 兼容模式、VoiceOver、系统最大辅助字号、最终商店截图/视频。

## iOS 构建

执行 `flutter build ios --debug --no-pub --no-codesign`：首次发现原生插件链接仍指向已失效的 Pub 缓存；运行 `flutter pub get --offline` 后链接已刷新。

第二次构建在 CocoaPods 下载 `onnxruntime-c` 1.30.0 时失败：

```text
curl: (60) SSL: no alternative certificate subject name matches target host name 'download.onnxruntime.ai'
```

官方 podspec 的源为 `https://download.onnxruntime.ai/pod-archive-onnxruntime-c-1.30.0.zip`。检查其 DNS CDN 别名 `onnxruntimepackages.azureedge.net` 对应路径返回 404；GitHub 发布元数据访问亦未取得可验证的替代归档。未使用 `curl -k`、跳过 TLS、替换未知二进制或擅自改变依赖版本。

以上为最初构建尝试的阻塞记录。随后已用经清单校验的原 1.30.0 本地 SDK 恢复构建，并修复 Release 全局 FFI 符号被裁剪的问题。最终 IPA 的签名、分发 profile 和 `OrtGetApiBase` 导出均已核对；另增加 5 项构建缓存测试，通过 260 项 Flutter 回归。详情与最终 SHA-256 见[构建恢复记录](native-build-recovery.md)。正式 iPhone 已原位更新 build56，独立 QA 原生和模型测试结果见[真机验收](device-verification.md)。尚未上传或送审，其余设备验收继续进行。

## 冷启动后状态栏（真机发现）

2026-12-04 启用设备 UI 自动化后，独立 XCTest 已实际启动并截图。在浅色首页发现状态栏继续沿用启动页白色文字；进入带 AppBar 的页面才恢复深色。给 HomePage 增加随明暗主题变化的系统栏样式，启动页内部原有样式及 5 秒动画不变。

先在真实 SystemChrome 样式回归中观察到浅色分支失败（预期 `Brightness.light`，实际 `Brightness.dark`），修复后明暗两项通过，完整测试数升为 262，变更文件分析无问题。依据 apple-design `references/hig/status-bars.md` 的 Best practices，状态栏必须保持可读。还需补最终真机截图，并重新归档包含该修复的正式 IPA；之前记录的 IPA 哈希对应本次状态栏修复前候选。

## 内置规格采用失败（真机发现）

真机从相册导入、筛选后，选择“一寸”并点击“用这张制作”，原先错误地提示原文件改变，无法进入编辑。发现内置规格中 29/33 项采用最大 10240 KB，而 ApplicationTaskStore 校验误限最大 2048 KB；创建制作记录时拒绝所选规格。

新增通过生产 SpecLibrary 加载全部 33 项的来源采用、规格原样保存及重新读取测试，先观察到 `Invalid output requirements` 失败；将存储层最大值对齐内置规格的 10 MB 后通过。另验证超过 10 MB 的规格仍被拒绝且不产生记录。最小文件大小、像素、比例、原图 30 MB 与解码资源限制不变。完整 264 项通过，相关文件分析无问题。

修复后真机按同一路径实际采用 PhotoKit 样本、进入编辑、MODNet 抠图、生成蓝底一寸照、显示文件检测通过并存入制作记录。拉回 QA 文件确认 JPEG 为 295×413、74286 字节，记录为 ready，maxFileKb 仍为 10240。还需重新归档包含此修复的最终 IPA；状态栏修复前及仅含状态栏修复的包都不应继续送审。

模型下载线路经过真机实测后调整为 ModelScope 优先，HF 镜像与源站备用；原有 SHA-256 与断点逻辑不变。配置调整后完整 264 项再次通过。实际暂停、续传、完成和清理证据见[真机验收](device-verification.md)。

## 最终归档核验（源码 d1b2a7b）

1.2.0（56）App Store IPA：77,664,466 字节，SHA-256 `8ad43241dddc65949de500c0fc9ded0cd720e7134819d50e1c968742f46f8b65`。codesign strict/deep、正式分发 profile、Bundle ID、版本、ONNX 动态导出均通过；未包含 XCTest、QA 相册助手和错误记录标识。最低 iOS 17.0、设备族 `[1]`。此前 `974784...` 等包是历史候选，已归档到 diagnostics，不应上传。

最后一次原生 XCTest 会话 `final-evidence.xcresult` 正常结束，1 项控制用例、0 失败；流程结果另由实际页面及保存文件核对，而非把控制器结束等同功能断言。264 项 Dart 回归通过，独立代码复核的 24 项相关测试通过。相册样本删除后可见数为 0。整理后的英文录屏是连续原生画面，仅裁头尾，未拼接或重排结果。正式 App Store 截图及 iPad 真机验收仍未完成。

## 正式应用补录与上传（12 月 4 日）

Xcode 上传原归档 1.2.0（56）成功，日志返回 Upload succeeded / EXPORT SUCCEEDED；此操作没有重新提交 App Review。正式应用已下载并校验可选语义模型，实测同一 5 张项目文件的两种查询改变排序，原有参考分组保留；进入制作后存储 295×413 JPEG，任务 ready=true。该记录保存在 a2637e0ec990934f584d13b894ffc4d7，清理需恢复 UI 自动化连接后仅删除此测试记录。

正式截图中英文各 6 张，商店尺寸 1206×2622 / 1242×2688 / 1320×2868，共 36 张 PNG，RGB 无透明；已检查图片内容和尺寸。正式原生录屏截取头尾，内部结果未剪接重排。新一轮清理控制器启动遇到 XCTest 启用自动化模式超时，不能计为通过。Mac 锁屏另阻止 App Store Connect 的截图上传、构建关联与重新送审；已向用户请求解锁。
