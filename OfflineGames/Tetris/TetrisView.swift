import SwiftUI
import Combine

extension Tetromino {
    var color: Color {
        switch self {
        case .i: Color(red: 0.24, green: 0.73, blue: 0.82)
        case .o: Color(red: 0.95, green: 0.75, blue: 0.26)
        case .t: ArcadeStyle.purple
        case .s: Color(red: 0.37, green: 0.73, blue: 0.46)
        case .z: Color(red: 0.91, green: 0.37, blue: 0.40)
        case .j: Color(red: 0.29, green: 0.48, blue: 0.87)
        case .l: Color(red: 0.95, green: 0.56, blue: 0.27)
        }
    }
}

struct TetrisView: View {
    @ObservedObject var game: TetrisGame
    @Environment(\.scenePhase) private var scenePhase
    @State private var showingRules = false
    @State private var showingRestart = false
    @State private var lastDragX: CGFloat = 0
    private let timer = Timer.publish(every: 0.05, on: .main, in: .common).autoconnect()

    var body: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(spacing: 14) {
                    HStack(spacing: 8) {
                        StatPill(label: "得分", value: "\(game.state.score)", tint: ArcadeStyle.orange)
                        StatPill(label: "等级", value: "\(game.state.level)", tint: ArcadeStyle.orange)
                        StatPill(label: "消行", value: "\(game.state.lines)", tint: ArcadeStyle.orange)
                    }
                    HStack(alignment: .top, spacing: 14) {
                        ZStack {
                            TetrisBoard(game: game)
                                .gesture(DragGesture(minimumDistance: 12)
                                    .onChanged { value in
                                        let cell = boardHeight(geometry) / 20
                                        let delta = value.translation.width - lastDragX
                                        if abs(delta) >= cell {
                                            game.move(delta > 0 ? 1 : -1); lastDragX = value.translation.width
                                        }
                                    }
                                    .onEnded { value in
                                        lastDragX = 0
                                        if value.translation.height > 65 && abs(value.translation.height) > abs(value.translation.width) { game.hardDrop() }
                                        else if value.translation.height < -30 { game.rotate() }
                                    })
                                .onTapGesture { game.rotate() }
                            if game.paused || game.state.gameOver {
                                RoundedRectangle(cornerRadius: 12).fill(ArcadeStyle.ink.opacity(0.90))
                                VStack(spacing: 14) {
                                    Image(systemName: game.state.gameOver ? "flag.checkered" : "pause.circle").font(.system(size: 36))
                                    Text(game.state.gameOver ? "本局结束" : "准备好了吗？").font(.title3.bold())
                                    Text(game.state.gameOver ? "得分 \(game.state.score)" : "让每一块，都恰到好处。")
                                        .font(.caption).foregroundStyle(.white.opacity(0.7))
                                    Button(game.state.gameOver ? "再来一局" : "开始 / 继续") {
                                        if game.state.gameOver { game.newGame() } else { game.resume() }
                                    }
                                    .font(.subheadline.bold()).padding(.horizontal, 22).padding(.vertical, 12)
                                    .background(ArcadeStyle.orange, in: Capsule()).accessibilityIdentifier("tetris.start")
                                }.foregroundStyle(.white)
                            }
                        }.frame(width: boardHeight(geometry) / 2, height: boardHeight(geometry))
                        VStack(spacing: 18) {
                            VStack(spacing: 8) {
                                Text("暂存").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                                Button { game.hold() } label: { PiecePreview(kind: game.state.held).frame(height: 48) }
                                    .disabled(game.state.usedHold || game.paused || game.state.gameOver)
                                    .opacity(game.state.usedHold ? 0.4 : 1).accessibilityLabel("暂存方块")
                            }.padding(8).background(.white, in: RoundedRectangle(cornerRadius: 12))
                            VStack(spacing: 12) {
                                Text("接下来").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                                ForEach(Array(game.state.queue.prefix(3).enumerated()), id: \.offset) { _, kind in
                                    PiecePreview(kind: kind).frame(height: 40)
                                }
                            }.padding(8).background(.white, in: RoundedRectangle(cornerRadius: 12))
                            VStack(spacing: 4) {
                                Image(systemName: "trophy").foregroundStyle(ArcadeStyle.orange)
                                Text("最高分").font(.caption2).foregroundStyle(.secondary)
                                Text("\(game.highScore)").font(.system(.subheadline, design: .rounded, weight: .bold))
                            }.frame(maxWidth: .infinity)
                        }.frame(maxWidth: 90)
                    }
                    HStack(spacing: 8) {
                        ArcadeButton(title: "左移", icon: "arrow.left", tint: ArcadeStyle.orange) { game.move(-1) }.accessibilityIdentifier("tetris.left")
                        ArcadeButton(title: "旋转", icon: "arrow.clockwise", tint: ArcadeStyle.orange) { game.rotate() }
                        ArcadeButton(title: "右移", icon: "arrow.right", tint: ArcadeStyle.orange) { game.move(1) }
                        ArcadeButton(title: "下移", icon: "arrow.down", tint: ArcadeStyle.orange) { game.softDrop() }
                        ArcadeButton(title: "落到底", icon: "arrow.down.to.line", tint: ArcadeStyle.orange) { game.hardDrop() }.accessibilityIdentifier("tetris.drop")
                    }.disabled(game.paused || game.state.gameOver)
                    Text("左右滑动移动 · 点击旋转 · 下滑快速落下")
                        .font(.caption).foregroundStyle(.secondary)
                }.padding(16).frame(maxWidth: 560).frame(maxWidth: .infinity)
            }
        }
        .background(ArcadeStyle.background.ignoresSafeArea())
        .navigationTitle("俄罗斯方块").navigationBarTitleDisplayMode(.inline).toolbar(.visible, for: .navigationBar)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button { if game.paused { game.resume() } else { game.pause() } } label: { Image(systemName: game.paused ? "play" : "pause") }.accessibilityLabel(game.paused ? "继续" : "暂停")
                Button { game.pause(); showingRestart = true } label: { Image(systemName: "arrow.counterclockwise") }.accessibilityLabel("重新开始")
                Button { game.pause(); showingRules = true } label: { Image(systemName: "questionmark.circle") }.accessibilityLabel("方块规则")
            }
        }
        .confirmationDialog("重新开始会替换本局进度", isPresented: $showingRestart, titleVisibility: .visible) {
            Button("重新开始", role: .destructive) { game.newGame() }
        }
        .sheet(isPresented: $showingRules) {
            RulesSheet(title: "俄罗斯方块怎么玩", rules: ["移动和旋转下落的方块，填满整行即可消除。方块堆到顶部，游戏结束。", "点击棋盘或旋转按钮可顺时针旋转；左右滑动或点击方向键移动；下滑或点击「落到底」立即落下。轮廓显示落点。", "暂存可以换出当前方块，每个方块落地前只能暂存一次。七种方块按随机袋生成，右侧预览接下来的三个方块。", "一次消除 1 / 2 / 3 / 4 行，分别获得 100 / 300 / 500 / 800 × 当前等级的分数。每消除 10 行提升一级，下移和快速落下也会得分。", "返回大厅、查看规则或切入后台会自动暂停。本局进度和最高分保存在设备上。"])
        }
        .onReceive(timer) { _ in if scenePhase == .active && !showingRules && !showingRestart { game.tick(0.05) } }
        .onDisappear { game.pause() }
        .onChange(of: scenePhase) { _, phase in if phase != .active { game.pause() } }
    }

    private func boardHeight(_ geometry: GeometryProxy) -> CGFloat {
        min(500, max(300, geometry.size.height - 205), max(200, (min(geometry.size.width, 560) - 130) * 2))
    }
}

struct PiecePreview: View {
    let kind: Tetromino?
    var body: some View {
        GeometryReader { geometry in
            let unit = min(geometry.size.width / 4, geometry.size.height / 2)
            let cells = kind?.cells(rotation: 0) ?? []
            let minX = cells.map(\.x).min() ?? 0, maxX = cells.map(\.x).max() ?? 3
            let minY = cells.map(\.y).min() ?? 0, maxY = cells.map(\.y).max() ?? 1
            ZStack {
                if let kind {
                    ForEach(cells, id: \.self) { point in
                        RoundedRectangle(cornerRadius: 3).fill(kind.color)
                            .frame(width: unit - 2, height: unit - 2)
                            .position(x: geometry.size.width / 2 + CGFloat(point.x * 2 - minX - maxX) * unit / 2,
                                      y: geometry.size.height / 2 + CGFloat(point.y * 2 - minY - maxY) * unit / 2)
                    }
                } else { Image(systemName: "plus").foregroundStyle(.tertiary).position(x: geometry.size.width / 2, y: geometry.size.height / 2) }
            }
        }.accessibilityHidden(true)
    }
}

struct TetrisBoard: View {
    @ObservedObject var game: TetrisGame
    var body: some View {
        Canvas { context, size in
            let unit = size.width / 10
            context.fill(Path(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: 12), with: .color(ArcadeStyle.ink))
            for y in 0..<20 {
                for x in 0..<10 {
                    let rect = CGRect(x: CGFloat(x) * unit + 1, y: CGFloat(y) * unit + 1, width: unit - 2, height: unit - 2)
                    let value = game.state.board[y * 10 + x]
                    context.fill(Path(roundedRect: rect, cornerRadius: 3), with: .color(Tetromino(rawValue: value)?.color ?? .white.opacity(0.035)))
                }
            }
            if !game.state.gameOver {
                for point in game.ghost.cells where point.y >= 0 {
                    let rect = CGRect(x: CGFloat(point.x) * unit + 2, y: CGFloat(point.y) * unit + 2, width: unit - 4, height: unit - 4)
                    context.stroke(Path(roundedRect: rect, cornerRadius: 3), with: .color(game.state.current.kind.color.opacity(0.55)), lineWidth: 1.5)
                }
                for point in game.state.current.cells where point.y >= 0 {
                    let rect = CGRect(x: CGFloat(point.x) * unit + 1, y: CGFloat(point.y) * unit + 1, width: unit - 2, height: unit - 2)
                    context.fill(Path(roundedRect: rect, cornerRadius: 3), with: .color(game.state.current.kind.color))
                    let shine = CGRect(x: rect.minX + 3, y: rect.minY + 2, width: max(1, rect.width - 6), height: 2)
                    context.fill(Path(shine), with: .color(.white.opacity(0.35)))
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("方块棋盘，得分 \(game.state.score)，已消除 \(game.state.lines) 行")
        .accessibilityValue("当前方块第 \(game.state.current.y + 2) 行")
        .accessibilityIdentifier("tetris.board")
    }
}
