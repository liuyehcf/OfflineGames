import SwiftUI
import AVFoundation

struct TripleTownView: View {
    @ObservedObject var game: TripleTownGame
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("tripleTown.sounds") private var sounds = true
    @State private var showBook = false
    @State private var showShop = false
    @State private var restart = false
    @State private var hovered: Int?
    @State private var started = Date()
    private let panel = Color(red: 0.13, green: 0.24, blue: 0.14)
    private let cream = Color(red: 0.96, green: 0.91, blue: 0.73)
    private var goal: Int { [20000, 50000, 100000, 200000, 500000, 1000000].first { $0 > game.state.position.score } ?? max(1000000, game.state.position.score + 100000) }

    var body: some View {
        GeometryReader { geometry in
            let landscape = geometry.size.width > geometry.size.height
            let side = max(1, min(700, geometry.size.width - 24, geometry.size.height - (landscape ? 76 : 278)))
            VStack(spacing: 10) {
                header
                if landscape {
                    HStack(alignment: .top, spacing: 16) {
                        board(side: side)
                        ScrollView {
                            VStack(spacing: 12) { score; supply; controls; message; quickGuide }
                        }.frame(maxWidth: 430, maxHeight: side)
                    }.frame(maxWidth: .infinity)
                } else {
                    score
                    supply
                    board(side: side)
                    message
                    controls
                    Spacer(minLength: 0)
                }
            }.padding(.horizontal, 12).padding(.bottom, 8)
                .frame(maxWidth: 1100).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }.background(TownForest().ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showBook) { TownFieldGuide() }
            .sheet(isPresented: $showShop) { shop }
            .confirmationDialog("开始新小镇会替换当前棋盘，金币会保留", isPresented: $restart, titleVisibility: .visible) {
                Button("开始新小镇", role: .destructive) { game.newGame() }
            }
            .task(id: game.event?.id) {
                guard let event = game.event else { return }
                started = Date(); TownAudio.shared.play(event.sound, enabled: sounds)
                do { try await Task.sleep(for: .seconds(reduceMotion ? 0.12 : 0.48)) } catch { return }
                game.finishEvent(event.id)
            }
            .onAppear { game.presentationEnabled = true; game.paused = false }
            .onDisappear { game.presentationEnabled = false; game.finishEvent(); game.save(); TownAudio.shared.stop() }
            .onChange(of: scenePhase) { _, phase in if phase != .active { game.paused = true; game.finishEvent(); game.save() } }
            .onChange(of: sounds) { _, enabled in if !enabled { TownAudio.shared.stop() } }
    }
    private var header: some View {
        HStack(spacing: 10) {
            Button { game.save(); dismiss() } label: { Image(systemName: "house.fill").font(.title3).frame(width: 38, height: 42) }.accessibilityLabel("返回大厅")
            VStack(alignment: .leading, spacing: 1) {
                Text("Triple Town").font(.system(size: 26, weight: .heavy, design: .rounded))
                Text("三重镇 · 一块草地，长成一座城").font(.system(size: 11, weight: .medium))
            }
            Spacer(minLength: 0)
            Button { sounds.toggle() } label: { Image(systemName: sounds ? "speaker.wave.2.fill" : "speaker.slash.fill").frame(width: 36, height: 42) }.accessibilityLabel(sounds ? "关闭音效" : "开启音效")
            Button { showBook = true } label: { Image(systemName: "questionmark.circle.fill").frame(width: 36, height: 42) }.accessibilityLabel("三重镇怎么玩")
        }.foregroundStyle(cream).padding(.top, 4)
    }
    private var score: some View {
        HStack(spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(game.state.position.score.formatted()).font(.system(size: 29, weight: .heavy, design: .rounded)).monospacedDigit().accessibilityIdentifier("town.score")
                Text("分").font(.caption)
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: 3) {
                    Text("最高 \(game.highScore.formatted())").font(.system(size: 10))
                    Text("第 \(game.state.position.turns + 1) 回合").font(.system(size: 10)).accessibilityIdentifier("town.turn")
                }
            }.padding(10).background(panel, in: RoundedRectangle(cornerRadius: 7))
            VStack(alignment: .leading, spacing: 5) {
                Text("下一目标 \(goal.formatted())").font(.system(size: 10, weight: .bold))
                ProgressView(value: Double(max(0, game.state.position.score)), total: Double(goal)).tint(.yellow)
                Text("空地 \(game.emptyCount) / 35").font(.system(size: 10)).accessibilityIdentifier("town.emptyCount")
            }.padding(10).frame(width: 135).background(panel, in: RoundedRectangle(cornerRadius: 7))
        }.foregroundStyle(cream)
    }
    private var supply: some View {
        HStack(spacing: 8) {
            TownObjectView(kind: game.current).frame(width: 47, height: 51)
            VStack(alignment: .leading, spacing: 4) {
                Text(game.current == .bot ? "选择要拆除的物件" : "放置\(game.current.name)").font(.system(size: 14, weight: .bold)).accessibilityIdentifier("town.current")
                Text("无限回合 · 按住预览，松开落子").font(.system(size: 10)).foregroundStyle(cream.opacity(0.7))
            }
            Spacer(minLength: 0)
            Button { showShop = true } label: {
                VStack(spacing: 4) {
                    Label(game.state.position.coins.formatted(), systemImage: "dollarsign.circle.fill").font(.system(size: 15, weight: .bold))
                    Text("商店").font(.system(size: 10))
                }.frame(minWidth: 78, minHeight: 46).foregroundStyle(cream).background(panel, in: RoundedRectangle(cornerRadius: 7))
            }.buttonStyle(.plain).accessibilityIdentifier("town.shop")
        }.foregroundStyle(cream).padding(.horizontal, 4)
    }
    private var message: some View {
        let preview = hovered.flatMap { game.preview($0) }
        return Text(preview?.text ?? game.state.position.message)
            .font(.system(size: 12, weight: .medium)).foregroundStyle(cream).lineLimit(2)
            .frame(maxWidth: .infinity, minHeight: 35, alignment: .leading).padding(.horizontal, 10).padding(.vertical, 4)
            .background(panel.opacity(0.7), in: RoundedRectangle(cornerRadius: 7)).accessibilityIdentifier("town.message")
    }
    private var controls: some View {
        HStack(spacing: 8) {
            control("撤销", "arrow.uturn.backward", disabled: !game.canUndo) { game.undo() }.accessibilityIdentifier("town.undo")
            control("图鉴", "book.closed") { showBook = true }.accessibilityIdentifier("town.guide")
            control("新小镇", "arrow.counterclockwise") { restart = true }.accessibilityIdentifier("town.restart")
        }
    }
    private func control(_ title: String, _ symbol: String, disabled: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: symbol).font(.system(size: 13, weight: .bold)).foregroundStyle(cream)
                .frame(maxWidth: .infinity, minHeight: 40).background(panel, in: RoundedRectangle(cornerRadius: 7))
                .overlay(RoundedRectangle(cornerRadius: 7).stroke(.white.opacity(0.10), lineWidth: 1).allowsHitTesting(false))
        }.buttonStyle(.plain).disabled(disabled).opacity(disabled ? 0.45 : 1)
    }
    private var quickGuide: some View {
        HStack(spacing: 4) {
            TownObjectView(kind: .grass); Image(systemName: "arrow.right"); TownObjectView(kind: .bush); Image(systemName: "arrow.right"); TownObjectView(kind: .tree); Image(systemName: "arrow.right"); TownObjectView(kind: .hut)
        }.frame(height: 55).foregroundStyle(cream.opacity(0.6)).padding(.horizontal, 6).background(panel.opacity(0.5), in: RoundedRectangle(cornerRadius: 7))
    }
    private func board(side: CGFloat) -> some View {
        let unit = max(1, (side - 8) / 6)
        let preview = hovered.flatMap { game.preview($0) }
        return ZStack(alignment: .topLeading) {
            Color(red: 0.39, green: 0.50, blue: 0.26)
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(unit - 1), spacing: 1), count: 6), spacing: 1) {
                ForEach(0..<36) { index in
                    ZStack {
                        RoundedRectangle(cornerRadius: unit * 0.12)
                            .fill(index == 0 ? Color(red:0.55,green:0.43,blue:0.25) : game.board[index] == nil ? Color(red:0.57,green:0.62,blue:0.36).opacity((index / 6 + index % 6) % 2 == 0 ? 0.68 : 0.50) : Color(red:0.67,green:0.67,blue:0.42).opacity(0.75))
                            .padding(unit * 0.045)
                        if index == 0 {
                            Circle().fill(Color(red:0.57,green:0.37,blue:0.17)).padding(unit * 0.12)
                                .overlay(Circle().stroke(Color(red:0.79,green:0.61,blue:0.32),lineWidth:3).padding(unit * 0.18).allowsHitTesting(false))
                            TownObjectView(kind: game.state.position.stored).padding(unit * 0.12)
                            if game.state.position.stored == nil { Image(systemName:"tray.fill").font(.system(size:unit * 0.36)).foregroundStyle(cream.opacity(0.7)).allowsHitTesting(false) }
                        } else {
                            let tile = game.board[index]
                            TownObjectView(kind: tile?.kind, superObject: tile?.superObject ?? false).padding(unit * 0.025)
                                .opacity(!reduceMotion && game.event?.animals.contains(where: { $0.to == index }) == true ? 0 : 1)
                        }
                        if preview?.cells.contains(index) == true {
                            RoundedRectangle(cornerRadius: unit * 0.1).stroke(.yellow, lineWidth: 2).padding(2).allowsHitTesting(false)
                            if game.board[index] == nil { TownObjectView(kind: preview?.result, superObject: preview?.superObject ?? false).opacity(0.45).allowsHitTesting(false) }
                        }
                    }.frame(width: max(1, unit - 1), height: max(1, unit - 1)).contentShape(Rectangle())
                        .accessibilityElement(children: .ignore).accessibilityAddTraits(.isButton)
                        .accessibilityLabel(index == 0 ? "仓库，\(game.state.position.stored?.name ?? "空")" : "第 \(index / 6 + 1) 行第 \(index % 6 + 1) 列，\(game.board[index].map { ($0.superObject ? "超级" : "") + $0.kind.name } ?? "空地")")
                        .accessibilityValue(index == 0 ? game.state.position.stored?.rawValue ?? "empty" : game.board[index]?.kind.rawValue ?? "empty")
                        .accessibilityAction { if index == 0 { game.store() } else { _ = game.play(index) } }
                        .accessibilityIdentifier("town.cell.\(index)")
                }
            }.padding(4)
            if let event = game.event, !reduceMotion { effect(event, side: side) }
            if game.paused || game.state.position.finished {
                Color.black.opacity(0.45)
                VStack(spacing: 12) {
                    Text(game.paused ? "小镇休息中" : "小镇建满了！").font(.system(size:23,weight:.heavy,design:.rounded))
                    Text(game.paused ? "随时回来，继续建设。" : "\(game.state.position.score.formatted()) 分 · \(game.state.position.turns) 回合").font(.subheadline)
                    control(game.paused ? "继续建设" : "开始新小镇", game.paused ? "play.fill" : "leaf.fill") {
                        if game.paused { game.paused = false } else { restart = true }
                    }.frame(width: 170)
                    if !game.paused, game.canUndo { Button("撤销最后一步") { game.undo() }.font(.subheadline.bold()).foregroundStyle(cream) }
                }.foregroundStyle(cream).frame(width: side, height: side)
            }
        }.frame(width: side, height: side).clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius:10).stroke(Color(red:0.16,green:0.28,blue:0.13),lineWidth:3).allowsHitTesting(false))
            .gesture(DragGesture(minimumDistance:0)
                .onChanged { value in
                    guard game.canAct else { return }
                    hovered = index(at:value.location, unit:unit, side:side)
                }
                .onEnded { value in
                    guard game.canAct else { hovered = nil; return }
                    if let target = index(at:value.location, unit:unit, side:side) {
                        if target == 0 { game.store() } else { _ = game.play(target) }
                    }
                    hovered = nil
                }, including: game.canAct ? .all : .subviews)
            .accessibilityElement(children:.contain).accessibilityIdentifier("town.board")
            .onChange(of:side) { _,_ in hovered = nil }
    }
    private func index(at point: CGPoint, unit: CGFloat, side: CGFloat) -> Int? {
        guard point.x >= 4, point.y >= 4, point.x < side-4, point.y < side-4 else { return nil }
        let col = Int((point.x - 4) / unit), row = Int((point.y - 4) / unit)
        guard (0..<6).contains(col), (0..<6).contains(row) else { return nil }; return row * 6 + col
    }
    private func effect(_ event: TownEvent, side: CGFloat) -> some View {
        TimelineView(.animation(minimumInterval:1.0/30)) { time in
            let progress = min(1, max(0, time.date.timeIntervalSince(started) / 0.48))
            ZStack(alignment: .topLeading) {
            Canvas { context, size in
                let unit = (side - 8) / 6
                func center(_ cell:Int) -> CGPoint { CGPoint(x:4 + (CGFloat(cell % 6)+0.5)*unit, y:4 + (CGFloat(cell / 6)+0.5)*unit) }
                for merge in event.merges {
                    let end = center(merge.anchor)
                    for cell in merge.cells where cell != merge.anchor {
                        let from = center(cell), x = from.x + (end.x-from.x)*progress, y = from.y + (end.y-from.y)*progress
                        let rect = CGRect(x:x-3,y:y-3,width:6,height:6)
                        context.fill(Path(ellipseIn:rect),with:.color(.yellow.opacity(1-progress)))
                    }
                    let ring = CGRect(x:end.x-unit*progress*0.55,y:end.y-unit*progress*0.55,width:unit*progress*1.1,height:unit*progress*1.1)
                    context.stroke(Path(ellipseIn:ring),with:.color(.yellow.opacity(1-progress)),lineWidth:2)
                }
                if let anchor = event.anchor, event.delta != 0 {
                    let point = center(anchor)
                    let label = Text("\(event.delta > 0 ? "+" : "")\(event.delta)").font(.system(size:16,weight:.heavy,design:.rounded)).foregroundStyle(event.delta > 0 ? .yellow : .red)
                    context.opacity = 1-progress
                    context.draw(context.resolve(label),at:.init(x:point.x,y:point.y-unit*0.3-unit*progress*0.6))
                }
            }
                ForEach(Array(event.animals.enumerated()), id: \.offset) { _, move in
                    let unit = (side - 8) / 6
                    let eased = progress * progress * (3 - 2 * progress)
                    let from = CGPoint(x: 4 + (CGFloat(move.from % 6) + 0.5) * unit, y: 4 + (CGFloat(move.from / 6) + 0.5) * unit)
                    let to = CGPoint(x: 4 + (CGFloat(move.to % 6) + 0.5) * unit, y: 4 + (CGFloat(move.to / 6) + 0.5) * unit)
                    TownObjectView(kind: move.kind).frame(width: unit - 1, height: unit - 1)
                        .position(x: from.x + (to.x - from.x) * eased, y: from.y + (to.y - from.y) * eased)
                }
            }
        }.frame(width:side,height:side).allowsHitTesting(false).accessibilityHidden(true)
    }
    private var shop: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    Label("\(game.state.position.coins.formatted()) 金币",systemImage:"dollarsign.circle.fill").font(.title2.bold()).foregroundStyle(.brown)
                    Text("每个小镇有固定库存，开启新小镇后补充。宝箱和结束奖励可以获得金币。").font(.footnote).foregroundStyle(.secondary)
                    ForEach(TownShopItem.all) { item in
                        HStack(spacing: 12) {
                            TownObjectView(kind:item.kind).frame(width:65,height:70)
                            VStack(alignment:.leading,spacing:6) {
                                Text(item.kind.name).font(.headline)
                                Text("库存 \(game.state.position.stock[item.id] ?? 0) · \(item.price) 金币").font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button("取用") { if game.buy(item) { showShop = false } }.buttonStyle(.borderedProminent).tint(.brown)
                                .disabled(!game.canAct || game.state.position.coins < item.price || (game.state.position.stock[item.id] ?? 0) == 0).accessibilityIdentifier("town.buy.\(item.id)")
                        }.padding(10).background(.white,in:RoundedRectangle(cornerRadius:12))
                    }
                }.padding(20)
            }.background(Color(red:0.94,green:0.92,blue:0.81)).navigationTitle("小镇商店").navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement:.confirmationAction) { Button("完成") { showShop = false } } }
        }.presentationDetents([.large])
    }
}

struct TownFieldGuide: View {
    @Environment(\.dismiss) private var dismiss
    private let chains: [[TownKind]] = [[.grass,.bush,.tree,.hut,.house,.mansion,.castle,.floatingCastle,.tripleCastle],[.tombstone,.church,.cathedral,.chest,.largeChest],[.rock,.mountain,.largeChest]]
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment:.leading,spacing:22) {
                    Text("三个相邻，长成一座城").font(.title2.bold())
                    Text("点击空地放入当前物件。上下左右相连的三个同类会合成，新的物件留在最后落子的位置；它还可以继续连锁升级。斜着相邻不算。按住棋盘可预览，松开后落子。")
                    ForEach(Array(chains.enumerated()),id:\.offset) { _,chain in
                        LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:8),count:3),spacing:8) {
                            ForEach(chain,id:\.self) { kind in
                                VStack(spacing:3) {
                                    TownObjectView(kind:kind).frame(height:80)
                                    Text(kind.name).font(.caption.bold())
                                    Text("\(kind.points.formatted()) 分").font(.caption2).foregroundStyle(.secondary)
                                    if kind == .tripleCastle { Text("需要 4 座浮空城堡").font(.system(size:9)).foregroundStyle(.brown) }
                                }.padding(6).background(.white,in:RoundedRectangle(cornerRadius:9))
                            }
                        }
                    }
                    explanation("超级物件", "四个或更多同类一起合成时，灌木、大树、小屋、房屋、豪宅和城堡会带上金色标记，得分翻倍；升级时仍算一个物件。三重城堡需要四座浮空城堡，建成后还能继续建设其他地方。")
                    explanation("把熊围起来", "熊每回合走到一格相邻空地。一群连通的熊都没有出口时，会一起变成墓碑；相连的三个或更多墓碑可合成教堂。围熊合成的教堂优先落在这组里最后放下的熊的原格；如果原格后来放过别的物件或已被占用，就留在这只熊的墓碑格。忍者熊可以跳到任何空地，机器人可以击败它。棋盘填满后会先处理熊与连锁合成，再判断小镇是否结束。")
                    explanation("水晶与机器人", "水晶会选择能合成最终价值最高建筑的组合；没有组合时变成岩石。机器人可以拆除物件，拆房子会扣分，城堡系列扣分更重；击败熊会留下墓碑，开山会留下小宝箱。")
                    explanation("仓库与宝箱", "左上角是仓库，点击可以暂存或交换当前物件；存放物件不消耗回合、不移动熊，也不参与合成。点击宝箱可收取金币，不消耗当前物件。商店库存每个小镇只补充一次。")
                    explanation("每一局都能更好", "草地 5 分、灌木 20 分、大树 100 分；放置和每次合成都得分。没有时间限制，回合无限。退出或切到后台会自动存档，撤销会恢复棋盘、仓库、下一件、熊的位置和金币。")
                }.padding(20)
            }.background(Color(red:0.94,green:0.92,blue:0.81)).navigationTitle("三重镇图鉴").navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement:.confirmationAction) { Button("完成") { dismiss() } } }
        }.presentationDetents([.large])
    }
    private func explanation(_ title:String,_ text:String) -> some View {
        VStack(alignment:.leading,spacing:8) { Text(title).font(.headline).foregroundStyle(.brown); Text(text).font(.subheadline).foregroundStyle(.secondary) }
    }
}

private final class TownAudio {
    static let shared = TownAudio()
    private var player: AVAudioPlayer?
    func play(_ name:String,enabled:Bool) {
        guard enabled, let url=Bundle.main.url(forResource:"town_"+name,withExtension:"wav") else { return }
        player = try? AVAudioPlayer(contentsOf:url); player?.volume=0.4; player?.play()
    }
    func stop() { player?.stop() }
}
