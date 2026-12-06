import SwiftUI

struct ArcadeView: View {
    @StateObject private var sudoku: SudokuGame
    @StateObject private var tetris: TetrisGame
    @StateObject private var military: MilitaryGame
    @StateObject private var doudizhu: DoudizhuGame
    @StateObject private var spider: SpiderGame
    @StateObject private var klondike: KlondikeGame
    @StateObject private var town: TripleTownGame
    @StateObject private var runner: TempleRunGame
    @AppStorage("haptics") private var haptics = true
    @Environment(\.scenePhase) private var scenePhase

    init() {
        var defaults = UserDefaults.standard
        var militaryFixture: MilitaryState?
        var tetrisFixture: TetrisState?
        var spiderFixture: SpiderState?
        var doudizhuFixture: DoudizhuState?
        var klondikeFixture: KlondikeState?
        var townFixture: TownState?
        var runnerFixture: RunState?
        #if DEBUG
        if let suite = ProcessInfo.processInfo.environment["OFFLINE_GAMES_UI_TEST_STORAGE"],
           let testDefaults = UserDefaults(suiteName: suite) {
            defaults = testDefaults
            if let fixture = ProcessInfo.processInfo.environment["OFFLINE_GAMES_UI_TEST_TETRIS_STATE"] {
                tetrisFixture = try? JSONDecoder().decode(TetrisState.self, from: Data(fixture.utf8))
            }
            if let fixture = ProcessInfo.processInfo.environment["OFFLINE_GAMES_UI_TEST_MILITARY_STATE"] {
                militaryFixture = try? JSONDecoder().decode(MilitaryState.self, from: Data(fixture.utf8))
            }
            if let fixture = ProcessInfo.processInfo.environment["OFFLINE_GAMES_UI_TEST_SPIDER_STATE"] {
                spiderFixture = try? JSONDecoder().decode(SpiderState.self, from: Data(fixture.utf8))
            }
            if let fixture = ProcessInfo.processInfo.environment["OFFLINE_GAMES_UI_TEST_DOUDIZHU_STATE"] {
                doudizhuFixture = try? JSONDecoder().decode(DoudizhuState.self, from: Data(fixture.utf8))
            }
            if let fixture = ProcessInfo.processInfo.environment["OFFLINE_GAMES_UI_TEST_RUNNER_STATE"] {
                runnerFixture = try? JSONDecoder().decode(RunState.self, from: Data(fixture.utf8))
            }
            if let fixture = ProcessInfo.processInfo.environment["OFFLINE_GAMES_UI_TEST_TOWN_STATE"] {
                townFixture = try? JSONDecoder().decode(TownState.self, from: Data(fixture.utf8))
            }
            if let fixture = ProcessInfo.processInfo.environment["OFFLINE_GAMES_UI_TEST_KLONDIKE_STATE"] {
                klondikeFixture = try? JSONDecoder().decode(KlondikeState.self, from: Data(fixture.utf8))
            }
        }
        #endif
        _sudoku = StateObject(wrappedValue: SudokuGame(defaults: defaults))
        _tetris = StateObject(wrappedValue: TetrisGame(defaults: defaults, initialState: tetrisFixture))
        _military = StateObject(wrappedValue: MilitaryGame(defaults: defaults, initialState: militaryFixture))
        _doudizhu = StateObject(wrappedValue: DoudizhuGame(defaults: defaults, initialState: doudizhuFixture))
        _spider = StateObject(wrappedValue: SpiderGame(defaults: defaults, initialState: spiderFixture))
        _klondike = StateObject(wrappedValue: KlondikeGame(defaults: defaults, initialState: klondikeFixture))
        _town = StateObject(wrappedValue: TripleTownGame(defaults: defaults, initialState: townFixture))
        _runner = StateObject(wrappedValue: TempleRunGame(defaults: defaults, initialState: runnerFixture))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    HStack {
                        Label("飞行模式，快乐在线", systemImage: "airplane")
                            .font(.caption.weight(.semibold)).foregroundStyle(ArcadeStyle.green)
                            .padding(.horizontal, 12).padding(.vertical, 8)
                            .background(ArcadeStyle.green.opacity(0.09), in: Capsule())
                        Spacer()
                        Button { haptics.toggle() } label: {
                            Image(systemName: haptics ? "iphone.radiowaves.left.and.right" : "iphone.slash")
                                .font(.title3).foregroundStyle(ArcadeStyle.ink)
                                .frame(width: 44, height: 44).background(.white, in: Circle())
                        }
                        .accessibilityLabel(haptics ? "关闭震动" : "开启震动")
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        Text("口袋游乐场").font(.system(size: 36, weight: .heavy, design: .rounded))
                        Text("把无聊留在地面。")
                            .font(.title3).foregroundStyle(.secondary)
                    }
                    HStack(spacing: 16) {
                        Label("完全离线", systemImage: "wifi.slash")
                        Label("自动存档", systemImage: "checkmark.circle")
                        Label("随时开玩", systemImage: "play.fill")
                    }.font(.caption).foregroundStyle(.secondary).padding(.vertical, 4)

                    NavigationLink { SudokuView(game: sudoku) } label: {
                        gameCard(title: "数独", subtitle: "一格一格，找回专注", tag: "逻辑 · 3 种难度", color: ArcadeStyle.purple,
                                 status: sudoku.hasProgress ? "继续上次挑战" : "开始挑战", illustration: .sudoku)
                    }.accessibilityIdentifier("game.sudoku")
                    NavigationLink { MilitaryView(game: military) } label: {
                        gameCard(title: "四国军棋", subtitle: "与 AI 并肩，运筹帷幄", tag: "策略 · 双人组队", color: ArcadeStyle.green,
                                 status: military.state.phase == .playing ? "继续对局" : "进入战场", illustration: .military)
                    }.accessibilityIdentifier("game.military")
                    NavigationLink { TetrisView(game: tetris) } label: {
                        gameCard(title: "俄罗斯方块", subtitle: "旋转、落下、再来一局", tag: "街机 · 无限挑战", color: ArcadeStyle.orange,
                                 status: "最高分 \(tetris.highScore)", illustration: .tetris)
                    }.accessibilityIdentifier("game.tetris")
                    NavigationLink { DoudizhuView(game: doudizhu) } label: {
                        gameCard(title: "斗地主", subtitle: "叫地主，和 AI 斗智斗勇", tag: "扑克 · 三人对局", color: ArcadeStyle.orange,
                                 status: "累计积分 \(doudizhu.points)", illustration: .poker)
                    }.accessibilityIdentifier("game.doudizhu")
                    NavigationLink { SpiderView(game: spider) } label: {
                        gameCard(title: "蜘蛛纸牌", subtitle: "熟悉的纸牌，安静的乐趣", tag: "经典 · 三种花色难度", color: ArcadeStyle.green,
                                 status: "\(spider.state.mode.name) · \(spider.state.completed.count) / 8 组", illustration: .spider)
                    }.accessibilityIdentifier("game.spider")
                    NavigationLink { KlondikeView(game: klondike) } label: {
                        gameCard(title: "纸牌", subtitle: "那片熟悉的绿色桌面", tag: "Windows XP · 经典接龙", color: ArcadeStyle.green,
                                 status: "得分 \(klondike.state.score)", illustration: .solitaire)
                    }.accessibilityIdentifier("game.klondike")

                    NavigationLink { TripleTownView(game: town) } label: {
                        gameCard(title: "Triple Town", subtitle: "三个相邻，长成一座城", tag: "三重镇 · 经典合成", color: ArcadeStyle.green,
                                 status: town.state.position.turns > 0 ? "继续建设 · \(town.state.position.score.formatted()) 分" : "开始建设", illustration: .town)
                    }.accessibilityIdentifier("game.town")

                    NavigationLink { TempleRunView(game: runner) } label: {
                        gameCard(title: "神庙逃亡", subtitle: "夺走神像，逃离丛林", tag: "Temple Run · 初代跑酷", color: ArcadeStyle.orange,
                                 status: "最高 \(runner.profile.bestScore.formatted()) 分", illustration: .runner)
                    }.accessibilityIdentifier("game.runner")

                    HStack {
                        Image(systemName: "cloud.sun")
                        Text("没有网络，也有好时光。")
                    }.font(.footnote).foregroundStyle(.secondary).frame(maxWidth: .infinity).padding(.vertical, 8)
                }.padding(22).frame(maxWidth: 650).frame(maxWidth: .infinity)
            }
            .background(ArcadeStyle.background.ignoresSafeArea())
            .foregroundStyle(ArcadeStyle.ink)
            .navigationTitle("大厅")
            .toolbar(.hidden, for: .navigationBar)
        }
        .tint(ArcadeStyle.purple)
        .preferredColorScheme(.light)
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { sudoku.save(); tetris.pause(); military.save(); doudizhu.paused = true; doudizhu.save(); spider.save(); klondike.save(); town.save(); runner.pause() }
        }
    }

    private func gameCard(title: String, subtitle: String, tag: String, color: Color, status: String, illustration: CardArt.Kind) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 10) {
                Text(tag).font(.caption.weight(.medium)).foregroundStyle(color)
                Text(title).font(.system(size: 25, weight: .bold, design: .rounded)).foregroundStyle(ArcadeStyle.ink)
                Text(subtitle).font(.subheadline).foregroundStyle(.secondary)
                HStack(spacing: 6) {
                    Text(status).font(.caption.weight(.semibold))
                    Image(systemName: "arrow.up.right").font(.caption.weight(.bold))
                }.foregroundStyle(color).padding(.top, 6)
            }
            Spacer(minLength: 0)
            CardArt(kind: illustration, color: color).frame(width: 92, height: 108)
        }
        .padding(22).frame(maxWidth: .infinity, minHeight: 176, alignment: .leading)
        .background(.white, in: RoundedRectangle(cornerRadius: 24))
        .overlay(RoundedRectangle(cornerRadius: 24).stroke(color.opacity(0.1), lineWidth: 1))
    }
}

struct CardArt: View {
    enum Kind { case sudoku, military, tetris, poker, spider, solitaire, town, runner }
    let kind: Kind
    let color: Color

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 20).fill(color.opacity(0.07)).rotationEffect(.degrees(8))
            switch kind {
            case .sudoku:
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 3), count: 3), spacing: 3) {
                    ForEach(0..<9) { i in
                        Text(["1", "", "3", "", "5", "", "7", "", "9"][i])
                            .font(.system(size: 18, weight: .bold, design: .rounded))
                            .frame(height: 25).frame(maxWidth: .infinity)
                            .background(color.opacity(i % 2 == 0 ? 0.15 : 0.05), in: RoundedRectangle(cornerRadius: 4))
                    }
                }.padding(10)
            case .military:
                VStack(spacing: 6) {
                    Image(systemName: "flag.checkered.2.crossed").font(.system(size: 32))
                    HStack(spacing: 4) {
                        Text("司"); Text("工"); Text("旗")
                    }.font(.system(size: 15, weight: .bold)).padding(8).background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: 7))
                }
            case .tetris:
                let cells = [2, 6, 7, 10, 14, 15, 17, 18, 19]
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 3), count: 4), spacing: 3) {
                    ForEach(0..<20) { i in
                        RoundedRectangle(cornerRadius: 3).fill(cells.contains(i) ? color : color.opacity(0.04)).frame(height: 15)
                    }
                }.padding(12)
            case .poker:
                ZStack {
                    CardFace(card: .init(id: 0, rank: 17, suit: 1)).frame(width: 46, height: 65).rotationEffect(.degrees(-14)).offset(x: -12, y: -5)
                    CardFace(card: .init(id: 1, rank: 14, suit: 0)).frame(width: 46, height: 65).rotationEffect(.degrees(10)).offset(x: 13, y: 8)
                }
            case .runner:
                TempleRunEmblem().frame(width:70,height:80)
            case .town:
                ZStack {
                    TownObjectView(kind: .tree).frame(width: 54, height: 66).offset(x: -20, y: -13)
                    TownObjectView(kind: .house).frame(width: 65, height: 75).offset(x: 15, y: 12)
                }
            case .spider, .solitaire:
                ZStack {
                    XPCardView(card: .init(id: 0, rank: 13, suit: 1), faceUp: false).frame(width: 42, height: 61).rotationEffect(.degrees(-13)).offset(x: -12, y: -6)
                    XPCardView(card: .init(id: 1, rank: kind == .spider ? 13 : 1, suit: 0)).frame(width: 42, height: 61).rotationEffect(.degrees(10)).offset(x: 13, y: 8)
                }
            }
        }.foregroundStyle(color).rotationEffect(.degrees(-6))
        .accessibilityHidden(true)
    }
}
