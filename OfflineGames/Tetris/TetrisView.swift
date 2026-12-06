import SwiftUI
import Combine

extension Polyomino {
    var color: Color {
        switch self {
        case .i: Color(red: 0.24, green: 0.73, blue: 0.82)
        case .o: Color(red: 0.95, green: 0.75, blue: 0.26)
        case .t: ArcadeStyle.purple
        case .s: Color(red: 0.37, green: 0.73, blue: 0.46)
        case .z: Color(red: 0.91, green: 0.37, blue: 0.40)
        case .j: Color(red: 0.29, green: 0.48, blue: 0.87)
        case .l: Color(red: 0.95, green: 0.56, blue: 0.27)
        case .t5, .i5, .v5: Color(red: 0.24, green: 0.78, blue: 0.91)
        case .u5, .p5, .p5Mirror: Color(red: 0.98, green: 0.76, blue: 0.26)
        case .l5, .l5Mirror, .y5, .y5Mirror: Color(red: 0.96, green: 0.35, blue: 0.31)
        case .n5, .n5Mirror, .w5: Color(red: 0.29, green: 0.75, blue: 0.31)
        case .f5, .f5Mirror, .x5: Color(red: 0.42, green: 0.47, blue: 0.93)
        case .z5, .z5Mirror: Color(red: 0.75, green: 0.38, blue: 0.86)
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
            let landscape = geometry.size.width > geometry.size.height
            ScrollView {
                if landscape {
                    HStack(alignment: .top, spacing: 20) {
                        gameBoard(height: max(1, min(500, geometry.size.height - 20)))
                        VStack(spacing: 14) {
                            compactStats
                            HStack(alignment: .top, spacing: 14) { previews; controls(landscape: true) }
                            Text("左右滑动移动 · 点击旋转 · 下滑快速落下").font(.caption).foregroundStyle(.secondary)
                        }.frame(maxWidth: 450)
                    }.padding(10).frame(maxWidth: .infinity)
                } else {
                    VStack(spacing: 14) {
                        stats
                        HStack(alignment: .top, spacing: 14) { gameBoard(height: boardHeight(geometry)); previews }
                        controls(landscape: false)
                        Text("左右滑动移动 · 点击旋转 · 下滑快速落下").font(.caption).foregroundStyle(.secondary)
                    }.padding(16).frame(maxWidth: 560).frame(maxWidth: .infinity)
                }
            }
        }
        .background(ArcadeStyle.background.ignoresSafeArea())
        .navigationTitle("俄罗斯方块").navigationBarTitleDisplayMode(.inline).toolbar(.visible, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .principal) {
                VStack(spacing: 1) {
                    Text("俄罗斯方块").font(.subheadline.bold())
                    Text("\(game.state.mode.title) · \(game.state.width)×\(game.state.height)").font(.caption2).foregroundStyle(.secondary).accessibilityIdentifier("tetris.mode")
                }
            }
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button { if game.paused { game.resume() } else { game.pause() } } label: { Image(systemName: game.paused ? "play" : "pause") }.accessibilityLabel(game.paused ? "继续" : "暂停")
                Button { game.pause(); showingRestart = true } label: { Image(systemName: "arrow.counterclockwise") }.accessibilityLabel("重新开始")
                Button { game.pause(); showingRules = true } label: { Image(systemName: "questionmark.circle") }.accessibilityLabel("方块规则")
            }
        }
        .confirmationDialog("重新开始会替换本局进度", isPresented: $showingRestart, titleVisibility: .visible) {
            ForEach(TetrisMode.allCases.reversed(), id: \.self) { mode in
                Button("\(mode.title) · \(mode.width)×\(mode.height)", role: .destructive) { game.newGame(mode) }
            }
        }
        .sheet(isPresented: $showingRules) {
            RulesSheet(title: "俄罗斯方块怎么玩", rules: ["视频玩法使用 12×16 棋盘，混合四格和五格方块，包括五格 T、U、Z 等形状。经典玩法使用 10×20 棋盘和七种四格方块，可在重新开始菜单切换。移动和旋转下落的方块，填满整行即可消除，堆到顶部游戏结束。", "点击棋盘或旋转按钮可顺时针旋转；左右滑动或点击方向键移动；下滑或点击「落到底」立即落下。轮廓显示落点。", "暂存可以换出当前方块，每个方块落地前只能暂存一次。视频玩法混合 7 种四格和 18 种五格朝向类型，按随机袋生成，右侧预览接下来的三个方块。消行后上方各行整体下移，空隙不会让单格自行散落。", "视频玩法每消一行得 100 分；经典玩法一次消除 1 / 2 / 3 / 4 行，分别获得 100 / 300 / 500 / 800 × 当前等级的分数。每消除 10 行提升一级，下移和快速落下也会得分。", "返回大厅、查看规则或切入后台会自动暂停。本局进度和最高分保存在设备上。"])
        }
        .onReceive(timer) { _ in if scenePhase == .active && !showingRules && !showingRestart { game.tick(0.05) } }
        .onAppear { game.presentationEnabled = true }
        .onDisappear { game.presentationEnabled = false; game.pause() }
        .onChange(of: scenePhase) { _, phase in if phase != .active { game.pause() } }
    }

    private var compactStats: some View {
        HStack {
            Text("得分 \(game.state.score)")
            Spacer()
            Text("等级 \(game.state.level)")
            Spacer()
            Text("消行 \(game.state.lines)")
        }.font(.system(size: 13, weight: .semibold)).foregroundStyle(ArcadeStyle.orange)
    }
    private var stats: some View {
        HStack(spacing: 8) {
            StatPill(label: "得分", value: "\(game.state.score)", tint: ArcadeStyle.orange)
            StatPill(label: "等级", value: "\(game.state.level)", tint: ArcadeStyle.orange)
            StatPill(label: "消行", value: "\(game.state.lines)", tint: ArcadeStyle.orange)
        }

    }
    private func gameBoard(height: CGFloat) -> some View {
        ZStack {
            TetrisBoard(game: game)
                .gesture(DragGesture(minimumDistance: 12)
                    .onChanged { value in
                        let cell = height / CGFloat(game.state.height)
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
        }.frame(width: height * CGFloat(game.state.width) / CGFloat(game.state.height), height: height)

    }
    private var previews: some View {
        VStack(spacing: 12) {
            VStack(spacing: 6) {
                Text("暂存").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                Button { game.hold() } label: { PiecePreview(kind: game.state.held).frame(height: 40) }
                    .disabled(game.state.usedHold || game.paused || game.state.gameOver)
                    .opacity(game.state.usedHold ? 0.4 : 1).accessibilityLabel("暂存方块")
            }.padding(6).background(.white, in: RoundedRectangle(cornerRadius: 10))
            VStack(spacing: 8) {
                Text("接下来").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                ForEach(Array(game.state.queue.prefix(3).enumerated()), id: \.offset) { _, kind in
                    PiecePreview(kind: kind).frame(height: 28)
                }
            }.padding(6).background(.white, in: RoundedRectangle(cornerRadius: 10))
            Text("最高分 \(game.highScore)").font(.caption2).foregroundStyle(.secondary)
        }.frame(width: 80)
    }
    private func controls(landscape: Bool) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: landscape ? 3 : 5), spacing: 8) {
            ArcadeButton(title: "左移", icon: "arrow.left", tint: ArcadeStyle.orange, compact: landscape) { game.move(-1) }.accessibilityIdentifier("tetris.left")
            ArcadeButton(title: "旋转", icon: "arrow.clockwise", tint: ArcadeStyle.orange, compact: landscape) { game.rotate() }
            ArcadeButton(title: "右移", icon: "arrow.right", tint: ArcadeStyle.orange, compact: landscape) { game.move(1) }
            ArcadeButton(title: "下移", icon: "arrow.down", tint: ArcadeStyle.orange, compact: landscape) { game.softDrop() }
            ArcadeButton(title: "落到底", icon: "arrow.down.to.line", tint: ArcadeStyle.orange, compact: landscape) { game.hardDrop() }.accessibilityIdentifier("tetris.drop")
        }.disabled(!game.acceptsInput)
    }
    private func boardHeight(_ geometry: GeometryProxy) -> CGFloat {
        min(500, max(240, geometry.size.height - 205), max(180, (min(geometry.size.width, 560) - 130) * CGFloat(game.state.height) / CGFloat(game.state.width)))
    }
}

struct PiecePreview: View {
    let kind: Polyomino?
    var body: some View {
        GeometryReader { geometry in
            let unit = max(3, min(geometry.size.width / CGFloat(max(4, kind?.size ?? 4)), geometry.size.height / CGFloat(max(2, (kind?.cells(rotation: 0).map(\.y).max() ?? 1) + 1))))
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
            let unit = size.width / CGFloat(game.state.width)
            context.fill(Path(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: 12), with: .color(Color(red: 0.02, green: 0.07, blue: 0.18)))
            for y in 0..<game.state.height {
                for x in 0..<game.state.width {
                    let rect = CGRect(x: CGFloat(x) * unit + 1, y: CGFloat(y) * unit + 1, width: unit - 2, height: unit - 2)
                    let value = (game.clearPresentation?.board ?? game.state.board)[y * game.state.width + x]
                    let color = Polyomino(rawValue: value)?.color ?? .white.opacity(0.035)
                    context.fill(Path(roundedRect: rect, cornerRadius: 2), with: .color(color))
                    if value != 0 {
                        var bevel = Path(); bevel.move(to: .init(x: rect.minX + 1, y: rect.maxY - 1))
                        bevel.addLine(to: .init(x: rect.minX + 1, y: rect.minY + 1)); bevel.addLine(to: .init(x: rect.maxX - 1, y: rect.minY + 1))
                        context.stroke(bevel, with: .color(.white.opacity(0.5)), lineWidth: 2)
                        context.fill(Path(CGRect(x: rect.minX + 2, y: rect.maxY - 3, width: max(1, rect.width - 2), height: 2)), with: .color(.black.opacity(0.25)))
                    }
                }
            }
            if !game.state.gameOver && game.clearPresentation == nil {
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
            if let clear = game.clearPresentation {
                let progress = min(1, clear.elapsed / TetrisClearPresentation.duration)
                for row in clear.rows {
                    let rect = CGRect(x: 0, y: CGFloat(row) * unit, width: size.width, height: unit)
                    context.fill(Path(rect), with: .color(clear.kind.color.opacity(0.55)))
                    let sweep = CGRect(x: CGFloat(progress) * (size.width + unit * 3) - unit * 3, y: rect.minY, width: unit * 3, height: unit)
                    context.fill(Path(sweep.intersection(rect)), with: .color(.white.opacity(0.9)))
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(game.state.mode.title)，\(game.state.width)×\(game.state.height) 方块棋盘，得分 \(game.state.score)，已消除 \(game.state.lines) 行")
        .accessibilityValue("当前方块第 \(game.state.current.y + 2) 行")
        .accessibilityIdentifier("tetris.board")
    }
}
