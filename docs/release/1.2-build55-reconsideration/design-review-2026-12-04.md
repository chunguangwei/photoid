# PhotoID Studio — Apple 设计复查（2026-12-04）

## Summary

评级：需改进。现有视觉基础可以保留，优先修复大字体与模型失败恢复，再改善功能证据；没有发现需要全面重做液态玻璃的依据。

范围：当前源码、仓库既有英文首页/加强版截图、模型管理页和相关测试；按 apple-design 的无障碍、布局、排版、颜色、iOS/iPadOS、跨平台、加载、启动、机器学习、写作与 Liquid Glass 参考核对。截图是既有素材，不代表本次重新进行了真机全流程验收。未修改业务代码或启动动画，未上传构建、重提审核或发送消息。

## 审核状态：独立检查

2026-12-04 通过已登录 Chrome 实际打开 App Store Connect 的提交详情。1.2.0（55）仍为“已拒绝 / 4.3.0 Design: Spam”，提交显示“问题未解决”。消息仍为 8 条；Apple 最新消息为 11 月 26 日 12:11，我们最新回复为 11 月 27 日 09:56。没有新增回复。这个结论只覆盖 App Store Connect 页面，不覆盖邮箱或支持案例后台。

本次发现的设计问题不能认定为 Apple 4.3 的实际原因。Apple 尚未指出具体相似对象或代码段；改视觉风格不能保证通过。继续使用现有 App 记录，避免通过换 Bundle ID 重复提交同一产品。政策依据：[App Review Guidelines §4.3](https://developer.apple.com/app-store/review/guidelines/#spam)。

## Critical

### C1 — 全局限制大字体，无障碍偏好无法生效

- 证据：`lib/main.dart:91–97` 将 MediaQuery 的 textScaler 限制在 0.85–1.3。系统要求 200% 时，页面最多得到 130%。这是源码确认的问题。
- 影响：需要大字的用户无法获得自己设置的字号；现有 1.3 倍布局测试不能证明 2 倍可用。
- 修正：去掉全局上限，逐页以可变高度、Wrap/Flexible 和滚动适配；尤其复查 `lib/pages/home_page.dart:314` 附近的双列卡片及 `lib/pages/photo_finder_page.dart:767` 的固定高结果卡。后两处是风险位置，尚未证实实际溢出。
- 验收：中英文、明暗模式、窄屏及 200% 字号，能读完整关键标签并操作主按钮；实机还需系统最大辅助字号和 VoiceOver。
- 依据：`accessibility.md › Vision`：“Support larger text sizes.” 同段建议至少 200%；这是设计指导，不应表述为一项单独的必拒规则。

## Improvements

### High — 模型存储初始化失败后形成无提示死路

- 证据：`lib/pages/embedding_model_page.dart:26–37` 将初始化错误记为 `access`，但界面只显示 `download` 和 `wifi` 错误（约 138–149 行）。`model-download` 按钮仅依据 `_busy` 禁用（约 169 行），`_store == null` 时点击直接返回。
- 影响：目录访问或创建失败时，页面仍呈现未安装状态，用户可以反复点击下载，却没有原因和恢复路径。此问题是条件触发，正常下载路径不一定遇到。
- 修正：明确区分加载中、可下载和初始化失败；失败时显示就近说明与“重试”，下载入口在 store 就绪前不可用；删除失败也需要可恢复提示。
- 依据：`writing.md › Best practices`：“Write clear error messages.” 要说明用户如何修复；`loading.md › Best practices`：“Show something as soon as possible.”

### High — 差异化功能的截图证据不够清楚（设计判断）

- 证据：`assets/screenshots/raw/04_enhanced-en.png` 的查询为 “office photo in a business suit”，首屏显示毛衣人像及其模糊版本。静态图能说明结果列表，却无法说明语义查询改变了排序，也没有清楚展示目标规格如何影响挑选。
- 修正：使用有授权的混合照片批次，真实录制“选规格 → 批量导入 → 本地分析 → 可选语义排序 → 选图制作”的短流程；展示实际有效的查询和结果，不手工伪造排序、不增加内置示例入口。保留人工选图入口。
- 依据：`layout.md › Visual hierarchy`：“Order content by relative importance.” 具体截图证据质量和审核说服力属于本次判断，不能据此断言模型不准或这就是拒审原因。

### Medium — 本地审核说明的“内置”措辞与下载事实冲突

- 证据：`docs/release/next-photo-finder/review-notes-en-build55.txt:5` 正确说明一次性下载，但第 7 行又写 “bundled EmbeddingGemma 2 model”。第 12 行还存在没有竞品证据的排他性功能说法。
- 修正：统一为“可选下载后在设备本地运行”；分清基础检测与加强版模型。删除无法证实的竞品绝对化比较，描述可复现的工作流程即可。
- 边界：此处确认的是仓库草稿；本次没有核对线上审核备注字段是否仍使用相同原文。
- 依据：`writing.md › Getting started` 要求保持术语一致；`writing.md › Getting started`：“Be clear.”

### Low — 模型体积采用两套单位，却都标为 MB

- 证据：`lib/pages/embedding_model_page.dart:91` 按 1024² 换算，`lib/l10n/app_en.arb:571` 写约 287 MB，`:585` 又将二进制换算值标为 MB，因此安装后约 274 MB 看起来与下载承诺不一致。
- 修正：统一十进制 MB，或明确标注 MiB；下载、进度、安装后体积采用同一口径。
- 依据：`writing.md › Best practices`：“Build language patterns.”

## Craft notes

首页已经把 AI 找照片放在首个业务入口，这是正确的。仍可缩短大标题与品牌眉题占用，将首屏的注意力更多留给“选规格、找照片、继续制作”。这属于中优先级的设计判断：保留简洁蓝白配色、安静的工具风格，不为差异化叠加装饰。

不建议把内容卡片全部做成玻璃。当前 `GlassSurface` 自述为 Flutter 近似材质，不是 Apple 原生 Liquid Glass；把玻璃用于导航、把照片与参数留在稳定内容面上更合适。参考 `liquid-glass.md › The two layers` 及 `Cross-platform translation › Flutter`。

## What works well

- `lib/widgets/glass_surface.dart:21–60` 在减少透明度或高对比度时采用不透明表面；`lib/services/glass_preferences.dart` 有 iOS 偏好读取和变更监听。源码已覆盖对应状态，仍需实机确认系统切换效果。
- 主题按明暗模式配置语义色。已知主色与按钮文字的实色对比度计算为：浅色 #215FBF / 白色约 6.08:1；深色 #9EC5FF / #0B2C58 约 7.84:1。这不等于整款 App 所有文字都已通过对比度验证。
- 加强版是可选能力，有下载确认、体积说明、暂停和删除入口；普通选图与制作能力继续可用。
- 当前启动动画按用户既有要求保留；没有为本次复查创造或替换动效。

## Platform notes 与验收边界

`ios/Runner.xcodeproj/project.pbxproj:527,664,720` 的设备族为 1，当前按 iPhone 产品检查。不能仅凭这一配置就认定 iPad 有问题，也不能把宽窗口 widget 测试当成 iPad Air 实机验收。

在下一次提交前，应补一次 iPad 兼容运行测试：照片多选、文件目录授权、模型下载/恢复、结果预览与键盘遮挡、编辑、保存及分享。另补 VoiceOver 阅读顺序、系统最大字体、减少动态效果、减少透明度和高对比度。上述实机项本轮未验证，不计为已发现故障。

## 建议顺序

1. 修复 C1 和模型初始化失败恢复，补最小回归验证。
2. 统一模型文案与体积单位；使用真实结果重做功能证据。
3. 完成 iPhone / iPad 兼容与无障碍实机验收。
4. 有实质修复和证据后再决定是否提交新构建；当前先保留已发出的书面澄清，避免无变化重复送审。

## 本轮验证记录

代码检查确认 C1 的 scaler 上限、模型页 `access` 错误未渲染，以及空 store 时按钮直接返回。已在 `/tmp/photoid_design_audit_test.dart` 编写两个诊断用例，尝试与现有 finder / enhanced / preset 测试一起执行；Flutter 在工具自身的 `dart pub get --example` 阶段持续等待约两分钟，尚未进入测试运行，随后停止本次进程。因此本报告没有宣称测试通过、运行时重现或完成新包实机测试。诊断脚本没有放入项目测试套件。

只新增本报告；保留工作区已有 Xcode 配置与其他未提交文件，不作提交、推送或上架操作。
