# Build56 正式应用截图与审核演示

2026-12-04 已从安装在 iPhone 13 / iOS 27.2.1 的正式应用 `cn.wcg.idphoto` 1.2.0（56）采集。素材不是 widget 渲染，也没有改绘应用界面、检测结果或模型排序。

## 商店截图

原始图片与设备记录：[assets/screenshots/build56](../../../assets/screenshots/build56/manifest.json)。中英文各 6 张，按文件名 01–06 排序：

| 顺序 | 实际内容 | 中文标题 | English title |
|---|---|---|---|
| 01 | 首页及人工制作入口 | 从一批照片里挑原图 | Find a starting photo in a batch |
| 02 | 常用尺寸与自定义入口 | 选常用尺寸，也能自定义 | Choose a common or custom size |
| 03 | 批量相册或本地文件夹入口 | 相册多选，或选择文件夹 | Select photos or a folder |
| 04 | 真实分析后的候选与参考分组 | 对照人脸与裁切参考 | Compare face and crop references |
| 05 | 实际端侧语义查询及排序 | 用描述给照片排序 | Describe it. Rank your batch. |
| 06 | 正式应用中模型已安装状态 | 模型可选，照片本机处理 | Optional model. Local processing. |

输出目录 `assets/screenshots/build56/store/{en,zh}/{63,65,69}/`。尺寸为 1206×2622、1242×2688、1320×2868，PNG/RGB，无透明通道。按 [Apple 截图规格](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications/) 准备；63 对应 Dynamic Island medium（必需），65/69 供已有大屏槽位使用。真实采集设备仍是 iPhone13，标题画布不构成其他设备的实机验收。App Store Connect 上传接受状态需另行核对，不填写未经采集的 iPad 截图。

## 连续审核演示

正式应用原生录屏剪取为 `build/releases/1.2.0-56/formal-evidence/review-flow-ios-build56.mp4`，从批次分析结果开始，连续展示两次查询、不同排序、选择原图、进入制作、文件检查和保存任务。仅裁头尾，没有拼接结果。原始 XCTest 录制保留在本机，不公开包含文件选择器其他位置名称的完整录制。

两次真实输入为 `a plain blue background` 与 `a portrait photo of a person`：前者把 Blank.jpg 排第一，后者把人像排第一；基础裁切/人脸提示保留。仅使用 5 张已有授权的项目文件（肖像、小图、模糊图、同人并排图、无人物蓝图），没有读取私人相册。这是查询影响排序的流程证据，不是多场景相关性基准，也不能作为“其他应用没有此能力”的依据。肖像来源与许可见 [素材许可](../../../assets/demo/LICENSE.md)。

## 待操作

- 在原 App Store 记录中用本套截图替换旧图，核对每个语言及旧的大屏槽位，不混用 build55 的 Wi-Fi-only 画面。
- 关联处理完成的 build56，填入准确审核说明及演示链接，再更新审核。
- iPad 兼容模式尚无实机测试结果，不声称已验收或原生适配。
