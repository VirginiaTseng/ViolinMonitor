# ViolinMonitor — 里程碑 1

一个最小可运行的 iOS App：麦克风 → Apple SoundAnalysis 自带分类器 → 实时显示「小提琴」置信度。
目的是先验证**整个项目风险最高的一环：系统模型到底能不能听出你的小提琴**。

## 技术栈
- **SwiftUI**（界面）
- **AVAudioEngine**（麦克风 PCM 流）
- **SoundAnalysis** 系统框架 + 自带分类器 `.version1`，盯标签 `violin_fiddle`
- **零外部依赖**，无需 CocoaPods / SPM / 模型文件

## 在真机上运行（模拟器测不了麦克风，必须用真机）
1. 用 Xcode 打开 `ViolinMonitor.xcodeproj`
2. 左侧选中工程 → TARGETS: ViolinMonitor → **Signing & Capabilities**
   - **Team** 选你的 Apple 开发者账号
   - 如提示 bundle id 冲突，把 `com.example.ViolinMonitor` 改成你自己的（如 `com.你的名字.ViolinMonitor`）
3. iPhone 用数据线连上，顶部设备选你的手机
4. ⌘R 运行；首次会弹麦克风授权，点允许
5. 点「开始监测」，对着手机拉一段小提琴 —— 圆圈应变绿、置信度条上升

> 「当前最响」那行是调试信息：能看到系统每帧认为最像的声音类别，方便你判断它把小提琴听成了什么。

## 文件
- `ViolinMonitorApp.swift` — App 入口
- `ContentView.swift` — 界面（指示器 + 置信度条 + 开始/停止）
- `SoundMonitor.swift` — 核心：录音采集 + 分类 + 迟滞判定

## 迟滞参数（在 `SoundMonitor.swift`）
- `enterThreshold = 0.40` 高于它判为「听到小提琴」
- `exitThreshold = 0.25` 低于它才判为「结束」
- 测试时如果太迟钝/太敏感，调这两个值。

## 下一步（里程碑 2 起）
2. 状态机 + 计时：实时显示「本次已持续 X 秒」
3. 命中才录片段 + SQLite 落库
4. 每日总时长统计 UI（日历 / 柱状图）
5. 后台保活（iOS 前台音频会话 + 审核文案）
