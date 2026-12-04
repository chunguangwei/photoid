# App Store 实时状态核对（2026-12-04）

通过已登录的 App Store Connect 原应用页面只读核对：

- App ID：6811734521，原提交 ID：490a7db7-2fcc-4468-9b22-1f50b7276ff0。
- 分发侧 iOS 1.2.0 状态为「被拒绝」；提交侧为「问题未解决」。构建为 1.2.0（55），拒绝项 4.3.0 Design: Spam。当前不是 Waiting for Review 或 In Review。
- 审核消息共 8 条，Apple 最后回复 2026-11-26 12:11；开发者最后留言 2026-11-27 09:56。本轮没有发现新审核消息。
- TestFlight 的 1.2.0 下仅见 build55，未见 build56。TestFlight 的「准备提交」是测试分发状态，不能解读为 App Store 正在审核。
- 未操作取消提交、删除、新建应用、发送消息或重新送审。

## 推进方式

先核对现有支持 case 是否属于正式 App Review Board 申诉。App Store Connect 的审核消息不能证明站外 case 是否有邮件回复；本轮未访问支持邮箱，也不能认定站外 case 已关闭。

如果只是普通支持 case，可在原 case 内继续书面跟进，明确要求关联到原提交并说明需澄清的具体功能/4.3 判断。避免新增多个重复 case。如果是仍在处理的正式申诉，重新送审会关闭该申诉，因此先确认其状态，再决定送审时机。

新版继续沿用原应用与 Bundle ID，补齐正式构建的真实截图、连续流程证据和准确审核说明，再替换构建、更新审核。修复本身、修改版本号或换 UI 不保证解除 4.3。

本次安卓发布版本为 1.2.1（4057）。iPhone 已装 1.2.0（56），App Store 仍是原 1.2.0（55）被拒记录；三个状态分别记录，不应混淆。未自动将安卓新版本写入 App Store 记录。

参考：[联系 App Review](https://developer.apple.com/help/app-review/after-submitting-for-review/contact-app-review/)、[审核状态及申诉期间重新提交](https://developer.apple.com/help/app-review/after-submitting-for-review/review-status/)。

## 支持门户补充核对

同日通过 Apple Developer「近期案例」只读查看，103025127621 仍列为 App 审核／App 审核状态的普通开发者支持案例，可见电子邮件联系记录日期为 11 月 26、27、30 日；旧案例 102996084798 也仍列出。此列表展示联系事件，没有回复正文或正式申诉受理状态，不能把事件日期当作收到实质回复的证明。本轮没有新建 case 或再次发送邮件。现有本地发送记录说明此前追加的是开发者支持邮件，未提交新的 App Review Board 申诉；若之后未另外提交正式申诉，则不应把这个普通支持 case 当作必须一直等待的审核队列。

## 同日 16:15 后续操作

以上为操作前的历史快照。用户解锁后已完成 build56 关联、双语素材和审核说明更新，并重新提交。最终状态为 1.2.0（56）「等待审核」，提交 ID 沿用原记录。见[实际送审确认](resubmitted-2026-12-04.md)。
