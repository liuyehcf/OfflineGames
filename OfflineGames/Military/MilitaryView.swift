import SwiftUI

enum ArmyColors {
    static let players: [Color] = [Color(red: 0.79, green: 0.27, blue: 0.25), Color(red: 0.23, green: 0.43, blue: 0.76),
                                  Color(red: 0.73, green: 0.53, blue: 0.14), ArcadeStyle.purple]
}

struct MilitaryView: View {
    @ObservedObject var game: MilitaryGame
    @Environment(\.scenePhase) private var scenePhase
    @State private var showingRules = false
    @State private var showingRestart = false
    @State private var showingLog = false
    @State private var zoom = false
    @State private var showingLayouts = false
    @State private var savingLayout = false
    @State private var layoutTitle = ""

    var body: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(spacing: 16) {
                    HStack(spacing: 8) {
                        ForEach(0..<4) { player in
                            VStack(spacing: 5) {
                                HStack(spacing: 4) {
                                    Circle().fill(ArmyColors.players[player]).frame(width: 7, height: 7)
                                    Text(["你", "敌方", "队友", "敌方"][player]).font(.caption.weight(.semibold))
                                }
                                Text(game.state.eliminated[player] ? "出局" : "\(game.state.pieces.filter { $0.owner == player }.count) 枚")
                                    .font(.caption2).foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity).padding(.vertical, 10)
                            .background(game.state.currentPlayer == player && game.state.phase == .playing ? ArmyColors.players[player].opacity(0.12) : .white, in: RoundedRectangle(cornerRadius: 12))
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(game.state.currentPlayer == player && game.state.phase == .playing ? ArmyColors.players[player] : .clear, lineWidth: 1.5))
                        }
                    }
                    HStack {
                        Label(game.state.phase == .deployment ? "布阵阶段" : game.state.phase == .finished ? "对局结束" : "第 \(game.state.ply + 1) 手", systemImage: "flag.checkered")
                            .font(.subheadline.weight(.semibold))
                        Spacer()
                        Button { zoom.toggle() } label: { Label(zoom ? "缩小" : "放大", systemImage: zoom ? "minus.magnifyingglass" : "plus.magnifyingglass") }
                            .font(.caption.weight(.semibold)).accessibilityIdentifier("military.zoom")
                    }
                    let side = min(geometry.size.width - 32, 620)
                    ScrollView([.horizontal, .vertical]) {
                        MilitaryBoardView(game: game).frame(width: side * (zoom ? 1.7 : 1), height: side * (zoom ? 1.7 : 1))
                    }
                    .frame(width: side, height: side)
                    .background(Color.white.opacity(0.65), in: RoundedRectangle(cornerRadius: 18))
                    .overlay {
                        if game.paused {
                            RoundedRectangle(cornerRadius: 18).fill(ArcadeStyle.background.opacity(0.95))
                            VStack(spacing: 12) {
                                Image(systemName: "pause.circle").font(.largeTitle)
                                Button("继续对局") { game.paused = false }.font(.headline)
                            }
                        }
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        if game.state.phase == .playing && !game.paused {
                            Text(game.state.currentPlayer == 0 ? "轮到你行棋" : "\(MilitaryGame.playerNames[game.state.currentPlayer])正在思考…")
                                .font(.subheadline.bold()).foregroundStyle(ArmyColors.players[game.state.currentPlayer])
                        }
                        Text(game.state.message).font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    }.frame(maxWidth: .infinity, alignment: .leading).padding(14).background(.white, in: RoundedRectangle(cornerRadius: 14))

                    if game.state.phase == .deployment {
                        VStack(spacing: 10) {
                            HStack(spacing: 10) {
                                ArcadeButton(title: "布局库", icon: "square.grid.3x3", tint: ArcadeStyle.green) { showingLayouts = true }.accessibilityIdentifier("military.layouts")
                                ArcadeButton(title: "保存布局", icon: "square.and.arrow.down", tint: ArcadeStyle.green) { layoutTitle = ""; savingLayout = true }.accessibilityIdentifier("military.saveLayout")
                            }
                            Button { game.begin() } label: {
                                Label("开始对局", systemImage: "play.fill").font(.headline)
                                    .frame(maxWidth: .infinity, minHeight: 62).foregroundStyle(.white)
                                    .background(ArcadeStyle.green, in: RoundedRectangle(cornerRadius: 14))
                            }.accessibilityIdentifier("military.start")
                        }
                    } else if game.state.phase == .finished {
                        Button("再来一局") { game.newGame() }.font(.headline).padding(12)
                    } else {
                        HStack(spacing: 10) {
                            ArcadeButton(title: game.paused ? "继续" : "暂停", icon: game.paused ? "play" : "pause", tint: ArcadeStyle.green) { game.paused.toggle(); game.save() }
                            ArcadeButton(title: "战报", icon: "list.bullet.rectangle", tint: ArcadeStyle.green) { game.paused = true; showingLog = true }
                        }
                    }
                    Text("红金组队 vs 蓝紫组队 · 暗棋 · 点击放大可精确选棋")
                        .font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
                }.padding(16).frame(maxWidth: 652).frame(maxWidth: .infinity)
            }
        }
        .background(ArcadeStyle.background.ignoresSafeArea())
        .navigationTitle("四国军棋").navigationBarTitleDisplayMode(.inline).toolbar(.visible, for: .navigationBar)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button { game.paused = true; showingRestart = true } label: { Image(systemName: "arrow.counterclockwise") }.accessibilityLabel("重新布阵")
                Button { game.paused = true; showingRules = true } label: { Image(systemName: "questionmark.circle") }.accessibilityLabel("军棋规则")
            }
        }
        .confirmationDialog("重新布阵会替换当前对局", isPresented: $showingRestart, titleVisibility: .visible) {
            Button("重新布阵", role: .destructive) { game.newGame() }
        }
        .sheet(isPresented: $showingRules) {
            RulesSheet(title: "四国军棋怎么玩", rules: [
                "你控制下方红军，与对面的金方 AI 组队，对抗左右两方 AI。依次轮流行棋。仅己方棋子的身份可见，AI 也按暗棋信息选择走法。",
                "每方 25 枚：司令、军长各 1；师长、旅长、团长、营长各 2；连长、排长、工兵、地雷各 3；炸弹 2、军旗 1。布阵时点击两枚红棋交换；军旗必须在大本营，地雷在后两排，炸弹不能在第一排。",
                "公路走一步。铁路可沿线走多步，中途不能穿过棋子。四个角的弧形铁路连接相邻两家的边路，普通棋子也可通过；只有工兵可在直角岔口转弯。营地内的棋子不会被攻击，也不能吃队友的棋子。",
                "司令 > 军长 > 师长 > 旅长 > 团长 > 营长 > 连长 > 排长 > 工兵。同级相遇同归于尽；炸弹与非军旗棋子同归于尽；工兵可排雷，其他棋子碰地雷阵亡。",
                "军旗和地雷不能移动；任何棋子进入大本营后不能再移动。司令阵亡时亮出军旗。夺取军旗或使某方无棋可走，该方出局，其余棋子移除。对方两军全部出局时获胜。",
                "连续 300 步无战斗判和棋。返回大厅或切入后台会停止 AI 并保存棋局；你的部队出局后，可以继续观看 AI 队友作战。"
            ])
        }
        .sheet(isPresented: $showingLog) {
            RulesSheet(title: "本局战报", rules: game.state.log.isEmpty ? ["尚未发生行棋。"] : game.state.log)
        }
        .sheet(isPresented: $showingLayouts) { ArmyLayoutsView(game: game) }
        .alert("保存自定义布局", isPresented: $savingLayout) {
            TextField("布局名称", text: $layoutTitle)
            Button("保存") { game.saveLayout(named: layoutTitle) }
            Button("取消", role: .cancel) { }
        } message: { Text("同名布局会更新。保存后，下次布阵默认使用此布局。") }
        .task(id: "\(game.state.phase.rawValue)-\(game.state.ply)-\(game.state.currentPlayer)-\(game.paused)-\(scenePhase == .active)") {
            guard game.state.phase == .playing, game.state.currentPlayer != 0, !game.paused, scenePhase == .active else { return }
            do { try await Task.sleep(for: .milliseconds(650)) } catch { return }
            guard !Task.isCancelled else { return }
            game.playAI()
        }
        .onAppear { game.paused = false }
        .onDisappear { game.paused = true; game.save() }
        .onChange(of: scenePhase) { _, phase in if phase != .active { game.paused = true; game.save() } }
        .onChange(of: showingRules) { _, presented in if !presented { game.paused = false } }
        .onChange(of: showingLog) { _, presented in if !presented { game.paused = false } }
        .onChange(of: showingRestart) { _, presented in if !presented { game.paused = false } }
    }
}

struct MilitaryBoardView: View {
    @ObservedObject var game: MilitaryGame

    var body: some View {
        GeometryReader { geometry in
            let unit = geometry.size.width / 17
            let pieces = Dictionary(uniqueKeysWithValues: game.state.pieces.map { ($0.position, $0) })
            let destinations = game.destinations
            ZStack {
                Canvas { context, _ in
                    func center(_ p: ArmyPosition) -> CGPoint { CGPoint(x: (CGFloat(p.x) + 0.5) * unit, y: (CGFloat(p.y) + 0.5) * unit) }
                    for station in game.board.stations {
                        let a = station.position
                        for b in game.board.roads[a] ?? [] where a.y * 17 + a.x < b.y * 17 + b.x {
                            var path = Path(); path.move(to: center(a))
                            if let curve = game.board.curveDirections(from: a, to: b) {
                                let start = center(a), end = center(b), handle = unit * 0.25
                                path.addCurve(to: end,
                                              control1: CGPoint(x: start.x + CGFloat(curve.incoming.x) * handle, y: start.y + CGFloat(curve.incoming.y) * handle),
                                              control2: CGPoint(x: end.x - CGFloat(curve.outgoing.x) * handle, y: end.y - CGFloat(curve.outgoing.y) * handle))
                            } else { path.addLine(to: center(b)) }
                            if game.board.rails[a]?.contains(b) == true {
                                context.stroke(path, with: .color(ArcadeStyle.green.opacity(0.45)), lineWidth: max(2, unit * 0.1))
                                context.stroke(path, with: .color(.white.opacity(0.9)), style: StrokeStyle(lineWidth: 1, dash: [2, 3]))
                            } else { context.stroke(path, with: .color(ArcadeStyle.ink.opacity(0.16)), lineWidth: 1) }
                        }
                    }
                }.allowsHitTesting(false)
                ForEach(game.board.stations, id: \.position) { station in
                    let piece = pieces[station.position]
                    let highlighted = destinations.contains(station.position)
                        ZStack {
                            if station.isCamp {
                                Circle().fill(ArcadeStyle.green.opacity(0.1))
                                Circle().stroke(ArcadeStyle.green.opacity(0.45), lineWidth: 1)
                            } else {
                                RoundedRectangle(cornerRadius: unit * 0.17).fill(station.isHeadquarters ? ArcadeStyle.orange.opacity(0.1) : Color.white)
                                RoundedRectangle(cornerRadius: unit * 0.17).stroke(ArcadeStyle.ink.opacity(0.2), lineWidth: station.isHeadquarters ? 1.5 : 0.5)
                            }
                            if let piece {
                                RoundedRectangle(cornerRadius: unit * 0.16).fill(ArmyColors.players[piece.owner])
                                Text(piece.owner == 0 || piece.revealed ? piece.kind.shortName : "?")
                                    .font(.system(size: unit * 0.61, weight: .bold, design: .rounded)).foregroundStyle(.white)
                            } else if station.isCamp {
                                Text("营").font(.system(size: unit * 0.43)).foregroundStyle(ArcadeStyle.green.opacity(0.6))
                            } else if station.isHeadquarters {
                                Image(systemName: "flag").font(.system(size: unit * 0.4)).foregroundStyle(ArcadeStyle.orange.opacity(0.5))
                            }
                            if highlighted {
                                RoundedRectangle(cornerRadius: unit * 0.17).fill((piece == nil ? ArcadeStyle.green : Color.red).opacity(0.24))
                                if piece != nil {
                                    Image(systemName: "scope").font(.system(size: unit * 0.8, weight: .bold)).foregroundStyle(.white)
                                } else { Circle().fill(ArcadeStyle.green).frame(width: unit * 0.28, height: unit * 0.28) }
                            }
                            if piece?.id == game.selected && piece != nil {
                                RoundedRectangle(cornerRadius: unit * 0.17).stroke(.yellow, lineWidth: 2.5)
                            }
                        }.frame(width: unit * 0.87, height: unit * 0.87)
                    .frame(width: unit, height: unit)
                    .contentShape(Rectangle())
                    .onTapGesture { game.tap(station.position) }
                    .accessibilityElement(children: .ignore)
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { game.tap(station.position) }
                    .position(x: (CGFloat(station.position.x) + 0.5) * unit, y: (CGFloat(station.position.y) + 0.5) * unit)
                    .accessibilityLabel(accessibilityLabel(station, piece: piece))
                    .accessibilityValue(highlighted ? (piece == nil ? "可移动到此处" : "可攻击") : piece?.id == game.selected && piece != nil ? "已选择" : "")
                    .accessibilityIdentifier("military.cell.\(station.position.x).\(station.position.y)")
                }
            }
        }
    }

    private func accessibilityLabel(_ station: ArmyStation, piece: ArmyPiece?) -> String {
        if let piece { return "\(MilitaryGame.playerNames[piece.owner])，\(piece.owner == 0 || piece.revealed ? piece.kind.name : "暗棋")，位置 \(station.position.x), \(station.position.y)" }
        return "\(station.isCamp ? "营地" : station.isHeadquarters ? "大本营" : "空站")，位置 \(station.position.x), \(station.position.y)"
    }
}
