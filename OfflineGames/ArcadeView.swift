import SwiftUI

struct ArcadeView: View {
    @StateObject private var sudoku: SudokuGame
    @StateObject private var tetris: TetrisGame
    @StateObject private var military: MilitaryGame
    @StateObject private var doudizhu: DoudizhuGame
    @StateObject private var spider: SpiderGame
    @StateObject private var klondike: KlondikeGame
    @StateObject private var town: TripleTownGame
    @StateObject private var endgame: XiangqiGame
    @StateObject private var tower: TowerGame
    @StateObject private var hop: HopGame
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
        var towerFixture: TowerSave?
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
            if let fixture = ProcessInfo.processInfo.environment["OFFLINE_GAMES_UI_TEST_TOWER_STATE"] {
                towerFixture = try? JSONDecoder().decode(TowerSave.self,from:Data(fixture.utf8))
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
        _endgame = StateObject(wrappedValue: XiangqiGame(defaults: defaults))
        _tower = StateObject(wrappedValue: TowerGame(defaults:defaults,initialState:towerFixture))
        _hop = StateObject(wrappedValue: HopGame(defaults: defaults))
        _runner = StateObject(wrappedValue: TempleRunGame(defaults: defaults, initialState: runnerFixture))
    }

    var body: some View {
        NavigationStack {
            GeometryReader { geometry in
                let landscape=geometry.size.width>geometry.size.height
                let columns=Array(repeating:GridItem(.flexible(),spacing:16),count:landscape ? 6 : geometry.size.width>=600 ? 4 : 3)
                ScrollView {
                    VStack(spacing:landscape ? 12 : 22) {
                        HStack(alignment:.center) {
                            VStack(alignment:.leading,spacing:5) {
                                Text("口袋游乐场").font(.system(size:landscape ? 26 : 32,weight:.heavy,design:.rounded))
                                Text("把无聊留在地面。").font(landscape ? .caption : .subheadline).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button { haptics.toggle() } label: {
                                Image(systemName:haptics ? "iphone.radiowaves.left.and.right" : "iphone.slash")
                                    .font(.title3).foregroundStyle(ArcadeStyle.ink)
                                    .frame(width:44,height:44).background(.white,in:Circle())
                            }
                            .accessibilityLabel(haptics ? "关闭震动" : "开启震动")
                            .accessibilityIdentifier("arcade.haptics")
                        }
                        if !landscape {
                            HStack(spacing:16) {
                                Label("完全离线",systemImage:"wifi.slash")
                                Label("自动存档",systemImage:"checkmark.circle")
                                Label("随时开玩",systemImage:"play.fill")
                            }.font(.caption).foregroundStyle(.secondary).frame(maxWidth:.infinity,alignment:.leading)
                        }
                        LazyVGrid(columns:columns,alignment:.center,spacing:landscape ? 10 : 18) {
                            NavigationLink { SudokuView(game: sudoku) } label: {
                                gameTile(title:"数独",color:ArcadeStyle.purple,status:sudoku.hasProgress ? "继续上次挑战" : "开始挑战",illustration:.sudoku,compact:landscape)
                            }.accessibilityIdentifier("game.sudoku")
                            NavigationLink { MilitaryView(game: military) } label: {
                                gameTile(title:"四国军棋",color:ArcadeStyle.green,status:military.state.phase == .playing ? "继续对局" : "进入战场",illustration:.military,compact:landscape)
                            }.accessibilityIdentifier("game.military")
                            NavigationLink { TetrisView(game: tetris) } label: {
                                gameTile(title:"俄罗斯方块",color:ArcadeStyle.orange,status:"最高分 \(tetris.highScore)",illustration:.tetris,compact:landscape)
                            }.accessibilityIdentifier("game.tetris")
                            NavigationLink { DoudizhuView(game: doudizhu) } label: {
                                gameTile(title:"斗地主",color:ArcadeStyle.orange,status:"累计积分 \(doudizhu.points)",illustration:.poker,compact:landscape)
                            }.accessibilityIdentifier("game.doudizhu")
                            NavigationLink { SpiderView(game: spider) } label: {
                                gameTile(title:"蜘蛛纸牌",color:ArcadeStyle.green,status:"\(spider.state.mode.name) · \(spider.state.completed.count) / 8 组",illustration:.spider,compact:landscape)
                            }.accessibilityIdentifier("game.spider")
                            NavigationLink { KlondikeView(game: klondike) } label: {
                                gameTile(title:"纸牌",color:ArcadeStyle.green,status:"得分 \(klondike.state.score)",illustration:.solitaire,compact:landscape)
                            }.accessibilityIdentifier("game.klondike")
                            NavigationLink { TripleTownView(game: town) } label: {
                                gameTile(title:"三重镇",color:ArcadeStyle.green,status:town.state.position.turns > 0 ? "继续建设 · \(town.state.position.score.formatted()) 分" : "开始建设",illustration:.town,compact:landscape)
                            }.accessibilityIdentifier("game.town")
                            NavigationLink { TempleRunView(game: runner) } label: {
                                gameTile(title:"神庙逃亡",color:ArcadeStyle.orange,status:"最高 \(runner.profile.bestScore.formatted()) 分",illustration:.runner,compact:landscape)
                            }.accessibilityIdentifier("game.runner")
                            NavigationLink { XiangqiView(game: endgame) } label: {
                                gameTile(title:"象棋残局",color:ArcadeStyle.orange,status:"古谱解局",illustration:.endgame,compact:landscape)
                            }.accessibilityIdentifier("game.endgame")
                            NavigationLink { HopView(game: hop) } label: {
                                gameTile(title:"跳一跳",color:ArcadeStyle.purple,status:"按住蓄力，松手起跳",illustration:.hop,compact:landscape)
                            }.accessibilityIdentifier("game.hop")
                            NavigationLink { TowerView(game:tower) } label: {
                                gameTile(title:"都市摩天楼",color:ArcadeStyle.orange,status:"吊起楼层，建设城市",illustration:.tower,compact:landscape)
                            }.accessibilityIdentifier("game.tower")
                        }.buttonStyle(.plain).accessibilityElement(children:.contain).accessibilityIdentifier("arcade.grid")
                        if !landscape {
                            Label("没有网络，也有好时光。",systemImage:"cloud.sun")
                                .font(.footnote).foregroundStyle(.secondary).padding(.top,4)
                        }
                    }.padding(.horizontal,20).padding(.vertical,landscape ? 12 : 22)
                        .frame(maxWidth:760).frame(maxWidth:.infinity)
                }
                .background(ArcadeStyle.background.ignoresSafeArea())
                .foregroundStyle(ArcadeStyle.ink)
            }
            .navigationTitle("大厅").toolbar(.hidden,for:.navigationBar)
        }
        .tint(ArcadeStyle.purple)
        .preferredColorScheme(.light)
        .onChange(of:scenePhase) { _,phase in
            if phase != .active { sudoku.save();tetris.pause();military.save();doudizhu.paused=true;doudizhu.save();spider.save();klondike.save();town.save();runner.pause() }
        }
    }

    private func gameTile(title:String,color:Color,status:String,illustration:CardArt.Kind,compact:Bool)->some View {
        let size:CGFloat=compact ? 60 : 72
        return VStack(spacing:9) {
            CardArt(kind:illustration,color:color).frame(width:92,height:108)
                .scaleEffect(size/112).frame(width:size,height:size)
                .background(LinearGradient(colors:[.white,color.opacity(0.18)],startPoint:.topLeading,endPoint:.bottomTrailing),in:RoundedRectangle(cornerRadius:17,style:.continuous))
                .clipShape(RoundedRectangle(cornerRadius:17,style:.continuous))
                .overlay(RoundedRectangle(cornerRadius:17,style:.continuous).stroke(.white.opacity(0.85),lineWidth:1))
                .shadow(color:color.opacity(0.12),radius:5,x:0,y:3)
            Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(ArcadeStyle.ink)
                .multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.85)
                .frame(maxWidth:.infinity,minHeight:20)
        }.frame(maxWidth:.infinity,minHeight:compact ? 99 : 116).contentShape(Rectangle())
            .accessibilityElement(children:.ignore).accessibilityLabel(title).accessibilityHint(status)
    }
}

struct CardArt: View {
    enum Kind { case sudoku, military, tetris, poker, spider, solitaire, town, runner, endgame, hop, tower }
    let kind: Kind
    let color: Color

    var body: some View {
        ZStack {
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
                    CardFace(card: .init(id: 0, rank: 13, suit: 1)).frame(width: 46, height: 65).rotationEffect(.degrees(-14)).offset(x: -12, y: -5)
                    CardFace(card: .init(id: 1, rank: 14, suit: 0)).frame(width: 46, height: 65).rotationEffect(.degrees(10)).offset(x: 13, y: 8)
                }
            case .endgame:
                Text("帥").font(.system(size:41,weight:.bold,design:.serif)).foregroundStyle(.red)
                    .frame(width:60,height:60).background(.orange.opacity(0.22),in:Circle()).overlay(Circle().strokeBorder(.brown,lineWidth:2))
            case .tower:
                TowerLotDrawing(building:.init(kind:.blue,floors:30,residents:100,roof:true)).frame(width:80,height:84)
            case .hop:
                Image(systemName:"figure.jumprope").font(.system(size:44,weight:.semibold)).foregroundStyle(ArcadeStyle.purple)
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
        }.foregroundStyle(color)
        .accessibilityHidden(true)
    }
}
