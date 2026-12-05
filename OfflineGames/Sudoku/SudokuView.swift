import SwiftUI
import Combine

struct SudokuView: View {
    @ObservedObject var game: SudokuGame
    @Environment(\.scenePhase) private var scenePhase
    @State private var showingRules = false
    @State private var showingNewGame = false
    @State private var paused = false
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                HStack(spacing: 10) {
                    StatPill(label: "难度", value: game.state.difficulty.rawValue)
                    StatPill(label: "用时", value: ArcadeStyle.clock(game.state.elapsed))
                        .accessibilityElement(children: .combine).accessibilityIdentifier("sudoku.timer")
                    StatPill(label: "已填", value: "\(game.filled) / 81")
                }
                if game.state.completed {
                    Label("挑战完成！你填好了整个世界。", systemImage: "checkmark.seal.fill")
                        .font(.headline).foregroundStyle(ArcadeStyle.green).padding(12)
                }
                ZStack {
                    board
                    if paused || game.generating {
                        RoundedRectangle(cornerRadius: 12).fill(ArcadeStyle.background)
                        VStack(spacing: 16) {
                            if game.generating { ProgressView(); Text("正在生成唯一解题目…") }
                            else { Image(systemName: "pause.circle").font(.largeTitle); Button("继续游戏") { paused = false } }
                        }.font(.headline)
                    }
                }.aspectRatio(1, contentMode: .fit)

                HStack(spacing: 8) {
                    ArcadeButton(title: "撤销", icon: "arrow.uturn.backward") { game.undo() }.disabled(game.state.history.isEmpty)
                    ArcadeButton(title: "擦除", icon: "eraser") { game.erase() }
                    ArcadeButton(title: game.noteMode ? "笔记已开" : "笔记", icon: game.noteMode ? "pencil.circle.fill" : "pencil") { game.noteMode.toggle() }
                    ArcadeButton(title: "提示 \(3 - game.state.hintsUsed)", icon: "lightbulb") { game.hint() }.disabled(game.state.hintsUsed >= 3)
                }.disabled(paused || game.generating || game.state.completed)
                HStack(spacing: 4) {
                    ForEach(1...9, id: \.self) { number in
                        Button { game.enter(number) } label: {
                            VStack(spacing: 5) {
                                Text("\(number)").font(.system(size: 25, weight: .semibold, design: .rounded))
                                Text("\(max(0, 9 - game.state.values.filter { $0 == number }.count))").font(.system(size: 10))
                            }
                            .foregroundStyle(ArcadeStyle.purple).frame(maxWidth: .infinity, minHeight: 62)
                            .background(.white, in: RoundedRectangle(cornerRadius: 10))
                        }.buttonStyle(.plain).accessibilityIdentifier("sudoku.number.\(number)")
                    }
                }.disabled(paused || game.generating || game.state.completed)
                Text(game.noteMode ? "笔记模式：记录候选数字，再次点击可取消。" : "每行、每列、每个九宫格填入 1–9，不能重复。")
                    .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
                Button("开始新题") { showingNewGame = true }.font(.subheadline.weight(.semibold)).padding(8)
            }.padding(18).frame(maxWidth: 560).frame(maxWidth: .infinity)
        }
        .background(ArcadeStyle.background.ignoresSafeArea())
        .navigationTitle("数独").navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button { paused.toggle(); game.save() } label: { Image(systemName: paused ? "play" : "pause") }.accessibilityLabel(paused ? "继续" : "暂停")
                Button { showingRules = true } label: { Image(systemName: "questionmark.circle") }.accessibilityLabel("数独规则")
            }
        }
        .confirmationDialog("选择新题难度（会替换当前进度）", isPresented: $showingNewGame, titleVisibility: .visible) {
            ForEach(SudokuDifficulty.allCases, id: \.self) { difficulty in
                Button(difficulty.rawValue) { paused = false; game.newGame(difficulty) }
            }
        }
        .sheet(isPresented: $showingRules) {
            RulesSheet(title: "数独怎么玩", rules: ["在空格填入 1–9，使每行、每列、每个 3×3 宫内的数字各出现一次。题目由本机生成，并保证只有一个解。", "点击格子，再点击底部数字。原始题目数字不可修改；重复的数字会标红。", "笔记可以记录候选数字。撤销恢复上一步的数字和笔记。每题有 3 次提示，可填入选中格子的正确答案。", "难度按留出的空格数量区分。暂停、离开页面或切入后台会停止计时，进度保存在本机。"])
        }
        .onReceive(timer) { _ in if scenePhase == .active && !paused && !showingRules && !showingNewGame { game.tick() } }
        .onDisappear { game.save() }
    }

    private var board: some View {
        GeometryReader { geometry in
            let side = geometry.size.width / 9
            ZStack {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 9), spacing: 0) {
                    ForEach(0..<81) { i in
                        Button { game.selected = i; ArcadeStyle.feedback() } label: {
                            ZStack {
                                cellColor(i)
                                if game.state.values[i] != 0 {
                                    Text("\(game.state.values[i])")
                                        .font(.system(size: side * 0.53, weight: game.state.givens[i] != 0 ? .bold : .medium, design: .rounded))
                                        .foregroundStyle(game.isConflict(i) ? Color.red : game.state.givens[i] != 0 ? ArcadeStyle.ink : ArcadeStyle.purple)
                                } else {
                                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 3), spacing: 0) {
                                        ForEach(1...9, id: \.self) { digit in
                                            Text(game.state.notes[i] & (1 << digit) != 0 ? "\(digit)" : " ")
                                                .font(.system(size: side * 0.22)).foregroundStyle(ArcadeStyle.purple)
                                        }
                                    }.padding(3)
                                }
                            }.frame(height: side)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("第 \(i / 9 + 1) 行，第 \(i % 9 + 1) 列，\(game.state.values[i] == 0 ? "空格" : String(game.state.values[i]))")
                        .accessibilityIdentifier("sudoku.cell.\(i)")
                    }
                }
                Path { path in
                    for i in 0...9 {
                        let position = CGFloat(i) * side
                        path.move(to: CGPoint(x: position, y: 0)); path.addLine(to: CGPoint(x: position, y: geometry.size.width))
                        path.move(to: CGPoint(x: 0, y: position)); path.addLine(to: CGPoint(x: geometry.size.width, y: position))
                    }
                }.stroke(ArcadeStyle.ink.opacity(0.12), lineWidth: 0.5).allowsHitTesting(false)
                Path { path in
                    for i in stride(from: 0, through: 9, by: 3) {
                        let position = CGFloat(i) * side
                        path.move(to: CGPoint(x: position, y: 0)); path.addLine(to: CGPoint(x: position, y: geometry.size.width))
                        path.move(to: CGPoint(x: 0, y: position)); path.addLine(to: CGPoint(x: geometry.size.width, y: position))
                    }
                }.stroke(ArcadeStyle.ink.opacity(0.55), lineWidth: 1.5).allowsHitTesting(false)
            }.clipShape(RoundedRectangle(cornerRadius: 10))
        }
    }

    private func cellColor(_ i: Int) -> Color {
        if game.selected == i { return ArcadeStyle.purple.opacity(0.23) }
        if let selected = game.selected {
            if game.state.values[i] != 0 && game.state.values[i] == game.state.values[selected] { return ArcadeStyle.purple.opacity(0.15) }
            if SudokuGenerator.peers(of: selected).contains(i) { return ArcadeStyle.purple.opacity(0.05) }
        }
        return .white
    }
}
