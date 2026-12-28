# 微光漫游 · WalkQuest

面向 iOS 和 visionOS 的短时运动应用。用户可以按可用时间调整运动计划，跟随计时完成动作。系统按秒累计当天的运动时长，首次达到每日目标时推进剧情。

## 运行

在 macOS 上使用 Xcode 打开 `WalkQuest.xcodeproj`，安装对应平台的模拟器运行时，选择方案后按 ⌘R。

- `WalkQuest` 用于 iPhone 模拟器。
- `WalkQuestSpatial` 用于 Apple Vision Pro 模拟器，支持独立的运动陪伴窗口。

## 代码与测试

`Shared/` 包含运动计划、进度结算、剧情逻辑与 Core ML 意图分类模型。两个平台的界面分别位于 `iOS/` 和 `visionOS/`。

在项目根目录运行 `zsh run-checks.zsh` 执行本地检查。测试代码位于 `Tests/` 和 `UITests/`。

## 作者

[qiying-tongji](https://github.com/qiying-tongji)
