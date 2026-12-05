# 口袋游乐场 · OfflineGames

一个使用 SwiftUI 开发的离线 iOS 小游戏合集，支持 iPhone 和 iPad（iOS 17+）。没有账号、服务器或第三方依赖。数独题目、军棋 AI 和方块随机序列均在本机运行，进度保存在设备上。

![游戏大厅、数独、四国军棋和俄罗斯方块的模拟器界面](docs/preview.png)

## 游戏

- **数独**：三档难度、本机生成唯一解、候选数笔记、撤销、擦除、每题三次提示、计时和自动存档。难度按空格数量划分。
- **四国军棋**：129 个站点、每军 25 枚棋子、玩家与 AI 队友对抗两名 AI。支持合法布阵交换、暗棋、道路、铁路、弯道、工兵转弯、营地保护、大本营、排雷、炸弹、司令阵亡亮旗、夺旗和无棋可走判负。AI 使用启发式策略，只根据自身棋子与已公开信息评估目标；连续 300 步无战斗判和棋。
- **俄罗斯方块**：10×20 棋盘、七种方块随机袋、旋转与边缘位置调整、落点预览、暂存、下移、快速落下、消行计分、等级加速、暂停、最高分和自动存档。

## 运行

用 Xcode 16.2 或更新版本打开 `OfflineGames.xcodeproj`，选择 `OfflineGames` scheme 和 iOS 模拟器，点击 Run。真机运行时在 Signing & Capabilities 中选择自己的 Apple Development Team。

手机以竖屏游玩；iPad 支持旋转。军棋棋盘可放大后双向滚动。退出游戏、进入后台后保存进度；俄罗斯方块和军棋会暂停。

## 结构

`ArcadeView.swift` 是大厅，`Shared/` 提供主题、通用控件与本机存档，`Sudoku/`、`Military/`、`Tetris/` 各自包含独立规则模型和 SwiftUI 界面。`OfflineGamesApp.swift` 使用 SwiftUI 应用生命周期，不依赖主 storyboard。

## 验证

`OfflineGamesTests` 覆盖题目唯一性、笔记和存档、方块碰撞和消行、军棋布阵、铁路、战斗、胜负和 AI 合法走法。测试使用独立的 UserDefaults 存储，不影响游戏进度。

`OfflineGamesUITests` 覆盖大厅入口、数独输入后重启恢复、方块落下与暂停、军棋从布阵到 AI 轮流行棋。

```sh
xcodebuild -project OfflineGames.xcodeproj -scheme OfflineGames \
  -destination 'platform=iOS Simulator,name=iPhone 16 Pro' \
  CODE_SIGNING_ALLOWED=NO test
```
