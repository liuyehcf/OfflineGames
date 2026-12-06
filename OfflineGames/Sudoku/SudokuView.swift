import SwiftUI
import Combine

struct SudokuView: View {
    @ObservedObject var game: SudokuGame
    @Environment(\.scenePhase) private var scenePhase
    @State private var showingRules = false
    @State private var showingNewGame = false
    @State private var paused = false
    @State private var highlightedNumber: Int?
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        GeometryReader { geometry in
            let landscape = geometry.size.width > geometry.size.height
            ScrollView {
                if landscape {
                    HStack(alignment: .top, spacing: 18) {
                        boardPanel.frame(width: max(1, min(geometry.size.height - 20, geometry.size.width * 0.47)))
                        VStack(spacing: 10) {
                            compactStats
                            numberPad(landscape: true)
                            actionButtons(landscape: true)
                            newGameButton
                        }.frame(maxWidth: 420)
                    }.padding(10).frame(maxWidth: .infinity)
                } else {
                    VStack(spacing: 16) {
                        stats
                        if game.state.completed { Label("挑战完成！", systemImage: "checkmark.seal.fill").foregroundStyle(ArcadeStyle.green) }
                        boardPanel
                        actionButtons(landscape: false)
                        numberPad(landscape: false)
                        Text(game.noteMode ? "笔记模式：记录候选数字，再次点击可取消。" : "每行、每列、每个九宫格填入 1–9，不能重复。")
                            .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
                        newGameButton
                    }.padding(18).frame(maxWidth: 560).frame(maxWidth: .infinity)
                }
            }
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
            RulesSheet(title: "数独怎么玩", rules: ["在空格填入 1–9，使每行、每列、每个 3×3 宫内的数字各出现一次。题目由本机生成，并保证只有一个解。", "点击格子，再点击底部的大数字填入。点击数字下面的小数量只高亮该数字的所有位置，再点一次取消，不会填数或更改当前格子。原始题目数字不可修改；重复的数字会标红。", "笔记可以记录候选数字。撤销恢复上一步的数字和笔记。每题有 3 次提示，可填入选中格子的正确答案。", "难度按留出的空格数量区分。暂停、离开页面或切入后台会停止计时，进度保存在本机。"])
        }
        .onReceive(timer) { _ in if scenePhase == .active && !paused && !showingRules && !showingNewGame { game.tick() } }
        .onDisappear { game.save() }
        .onChange(of: game.state.givens) { _, _ in highlightedNumber = nil }
    }

    private var compactStats: some View {
        HStack {
            Text(game.state.difficulty.rawValue)
            Spacer()
            Text(ArcadeStyle.clock(game.state.elapsed)).accessibilityIdentifier("sudoku.timer")
            Spacer()
            Text("\(game.filled) / 81")
        }.font(.system(size: 12, weight: .semibold)).foregroundStyle(ArcadeStyle.purple)
    }
    private var stats: some View {
        HStack(spacing: 10) {
            StatPill(label: "难度", value: game.state.difficulty.rawValue)
            StatPill(label: "用时", value: ArcadeStyle.clock(game.state.elapsed))
                .accessibilityElement(children: .combine).accessibilityIdentifier("sudoku.timer")
            StatPill(label: "已填", value: "\(game.filled) / 81")
        }

    }
    private var boardPanel: some View {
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

    }
    private func actionButtons(landscape: Bool) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 4), spacing: 6) {
            ArcadeButton(title: "撤销", icon: "arrow.uturn.backward", compact: landscape) { game.undo() }.disabled(game.state.history.isEmpty)
            ArcadeButton(title: "擦除", icon: "eraser", compact: landscape) { game.erase() }
            ArcadeButton(title: game.noteMode ? "笔记已开" : "笔记", icon: game.noteMode ? "pencil.circle.fill" : "pencil", compact: landscape) { game.noteMode.toggle() }
            ArcadeButton(title: "提示 \(3 - game.state.hintsUsed)", icon: "lightbulb", compact: landscape) { game.hint() }.disabled(game.state.hintsUsed >= 3)
        }.disabled(paused || game.generating || game.state.completed)
    }
    private func numberPad(landscape: Bool) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: landscape ? 3 : 9), spacing: 6) {
            ForEach(1...9, id: \.self) { number in
                let remaining = max(0, 9 - game.state.values.filter { $0 == number }.count)
                VStack(spacing: 0) {
                    Button { highlightedNumber = nil; game.enter(number) } label: {
                        Text("\(number)").font(.system(size: landscape ? 22 : 25, weight: .semibold, design: .rounded))
                            .frame(maxWidth: .infinity, minHeight: landscape ? 26 : 44).contentShape(Rectangle())
                    }.buttonStyle(.plain).disabled(paused || game.generating || game.state.completed).accessibilityIdentifier("sudoku.number.\(number)")
                    Button { highlightedNumber = highlightedNumber == number ? nil : number } label: {
                        Text("\(remaining)").font(.system(size: 10))
                            .frame(maxWidth: .infinity, minHeight: landscape ? 18 : 24).contentShape(Rectangle())
                    }.buttonStyle(.plain)
                        .accessibilityLabel("查看数字 \(number) 的位置，剩余 \(remaining) 个")
                        .accessibilityValue(highlightedNumber == number ? "正在查看" : "")
                        .accessibilityIdentifier("sudoku.count.\(number)").disabled(paused || game.generating)
                }.foregroundStyle(ArcadeStyle.purple)
                    .background(highlightedNumber == number ? ArcadeStyle.purple.opacity(0.15) : .white, in: RoundedRectangle(cornerRadius: 10))
            }
        }
    }
    private var newGameButton: some View {
        Button("开始新题") { showingNewGame = true }.font(.subheadline.weight(.semibold)).padding(4)
    }
    private var board: some View {
        GeometryReader { geometry in
            let side = geometry.size.width / 9
            ZStack {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 9), spacing: 0) {
                    ForEach(0..<81) { i in
                        Button { highlightedNumber = nil; game.selected = i; ArcadeStyle.feedback() } label: {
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
                        .accessibilityValue(highlightedNumber != nil && game.state.values[i] == highlightedNumber ? "已高亮" : game.selected == i ? "已选择" : "")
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
        if let highlightedNumber { return game.state.values[i] == highlightedNumber ? ArcadeStyle.purple.opacity(0.23) : .white }
        if game.selected == i { return ArcadeStyle.purple.opacity(0.23) }
        if let selected = game.selected {
            if game.state.values[i] != 0 && game.state.values[i] == game.state.values[selected] { return ArcadeStyle.purple.opacity(0.15) }
            if SudokuGenerator.peers(of: selected).contains(i) { return ArcadeStyle.purple.opacity(0.05) }
        }
        return .white
    }
}
