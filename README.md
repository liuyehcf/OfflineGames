# 口袋游乐场 · OfflineGames

一个使用 SwiftUI 开发的离线 iOS 小游戏合集，现含六个游戏，支持 iPhone 和 iPad（iOS 17+）。没有账号、服务器或第三方依赖。所有游戏规则、纸牌发牌和 AI 决策均在本机运行，进度保存在设备上。

![游戏大厅和五个游戏的模拟器界面](docs/preview.png)

## 游戏

- **数独**：三档难度、本机生成唯一解、候选数笔记、撤销、擦除、每题三次提示、计时和自动存档。难度按空格数量划分。
- **四国军棋**：参考 QQ 经典四国军棋界面的迷彩标题栏、橄榄色牌桌、四色立体矩形棋子和双字棋名。头像分布在四方座位，蓝白铁路、土黄色公路、圆形行营，红框表示选棋或可攻击目标。棋子沿实际公路/铁路路线移动，默认每步 0.5 秒；顶部「速度」滑动条可调整为 0.1–2 秒并保存。起点、落点与路径保留到下一手，交战明确显示吃掉敌子、进攻失利或同归于尽，AI 等动画与结果展示完成后再行动。129 个站点、每军 25 枚棋子、玩家与 AI 队友对抗两名 AI。支持合法布阵交换、暗棋、道路、铁路、弯道、工兵转弯、营地保护、大本营、排雷、炸弹、司令阵亡亮旗、夺旗和无棋可走判负。AI 使用启发式策略，只根据自身棋子与已公开信息评估目标；连续 300 步无战斗判和棋。
- **俄罗斯方块**：10×20 棋盘、七种方块随机袋、旋转与边缘位置调整、落点预览、暂存、下移、快速落下、消行计分、等级加速、暂停、最高分和自动存档。
- **斗地主**：底部横向叠放手牌，牌点与花色露在左上角；点击抬牌、横滑批量选择或取消，支持等待 AI 时预选。牌桌和操作按钮固定显示，地主与农民使用独立绘制的角色头像。支持三人 AI 对局、叫分、全部常用牌型、提示、炸弹/王炸翻倍、春天/反春天和自动存档。各牌型有中文报牌和出牌动画，炸弹、飞机、王炸有专属效果。52 条报牌语音和 10 种音效随 App 打包，完全离线，右上角扬声器按钮可静音。
- **蜘蛛纸牌**：与经典纸牌一致的 Windows XP 蓝色标题栏、灰色菜单、绿色牌桌和传统牌面。十列、104 张牌，提供单/双/四花色；左下显示收齐的牌组，右下是五组发牌堆。支持点击或拖动同花色连续牌组、自动翻牌、K 到 A 自动收组、撤销、提示、计分和自动存档。游戏菜单可更换牌背，放大按钮可扩大手机上的牌面。

- **纸牌（Klondike）**：Windows XP 风格的蓝色标题栏、灰色菜单、绿色牌桌和传统 52 张牌面。七列红黑交替降序排列，同花色 A 到 K 收入四个收牌区。支持翻一张/翻三张、手动或自动翻开暗牌、点击/拖动整组牌、双击收牌、撤销、提示、自动完成、标准计分和胜利落牌动画。默认翻三张、手动翻暗牌；进度和选项保存在本机。

蜘蛛纸牌预览：[XP 风格蜘蛛牌桌](docs/spider-xp.png)。

经典纸牌预览：[XP 风格牌桌](docs/solitaire-xp.png) · [胜利落牌动画](docs/solitaire-victory.png)。

军棋交战反馈：[吃子、进攻失利与同归于尽](docs/military-results.png)。

新版军棋预览：[QQ 风格军棋牌桌](docs/military-qq.png)。

军棋界面参考：[QQ 四国军棋官方介绍与截图](https://qqgame.qq.com/app/gamedetail_87.shtml)。布局库和原有对局存档继续使用。

军棋布局库内置十个固定经典布局：双喜临门、午夜风铃、飞花逐月、飘香一剑、于无声处、河东狮吼、乌龙摆尾、三节阵、狼来了、雾山重剑。玩家和 AI 均使用固定预设，不随机排阵。可交换棋子、命名保存、再次载入、更新同名布局或删除。新一局默认使用最后选用或保存的布局。棋子位置来自 [边锋游戏公开布阵资料](http://old3w.gameabc.com/subjects/5/223.html)，预设说明按各布局的兵力和雷型整理。

斗地主新版界面：[叠放手牌与角色头像](docs/doudizhu-hand.png) · [炸弹、飞机和王炸特效](docs/doudizhu-effects.png)。

## 运行

已在 Xcode 27.2（iOS 27.2 SDK）验证构建与测试；项目使用 Swift 5 语言模式，最低支持 iOS 17。用 Xcode 16.2 或更新版本打开 `OfflineGames.xcodeproj`，选择 `OfflineGames` scheme 和 iOS 模拟器，点击 Run。真机运行时在 Signing & Capabilities 中选择自己的 Apple Development Team。

手机以竖屏游玩；iPad 支持旋转。军棋棋盘可放大后双向滚动。退出游戏、进入后台后保存进度；俄罗斯方块、军棋和斗地主会暂停。

## 结构

`ArcadeView.swift` 是大厅，`Shared/` 提供主题、通用控件与本机存档，`Cards/` 提供纸牌模型和基础牌面，`Doudizhu/` 提供斗地主叠牌、头像、动画和音频播放，`Audio/` 保存打包音效，各游戏目录包含独立规则模型和 SwiftUI 界面。`OfflineGamesApp.swift` 使用 SwiftUI 应用生命周期，不依赖主 storyboard。

## 验证

下方示例使用新 Mac 上已安装的 iPhone 17 / iOS 27.2 模拟器。可通过 `xcrun simctl list devices available` 查看其他可用设备，按实际设备替换 `-destination`。

`OfflineGamesTests` 覆盖题目唯一性、笔记和存档、方块碰撞和消行、军棋布阵、铁路、战斗、胜负和 AI 合法走法。`CardGamesTests` 还覆盖全部经典布局、布局保存、斗地主牌型及完整对局、蜘蛛纸牌的三种花色、移动、收牌和撤销。测试使用独立的 UserDefaults 存储，不影响游戏进度。

`OfflineGamesUITests` 覆盖大厅入口、数独输入后重启恢复、方块落下与暂停、军棋真实点击吃子及自定义布局保存恢复、斗地主叫分、出牌、首末张点击、抬牌、滑动选择、静音保存与牌型效果、蜘蛛纸牌发牌、撤销、点击和拖动整组牌。

```sh
xcodebuild -project OfflineGames.xcodeproj -scheme OfflineGames \
  -destination 'platform=iOS Simulator,name=iPhone 17,OS=27.2' \
  CODE_SIGNING_ALLOWED=NO test
```

斗地主音频素材可在 macOS 上通过 `python3 Scripts/generate-doudizhu-audio.py` 重新生成；需要系统自带的 Tingting 中文语音和 afconvert。App 播放时使用已打包的 WAV 文件，不调用语音合成或网络。

经典纸牌图案使用 public-domain 的传统扑克牌素材，来源见 `OfflineGames/ClassicCards/NOTICE.txt`；可用 `python3 Scripts/fetch-klondike-cards.py` 重新下载。
斗地主报牌音频采用牌桌称呼：J=勾，Q=圈，K=凯，A=尖；牌面继续显示字母。只重新生成这些录音可运行 `python3 Scripts/generate-doudizhu-audio.py --letters-only`。
