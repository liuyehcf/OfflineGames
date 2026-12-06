import SwiftUI
import Combine
import UIKit

struct KlondikeView: View {
    @ObservedObject var game: KlondikeGame
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var rules = false
    @State private var options = false
    @State private var newGame = false
    @State private var optionDraw = KlondikeDraw.three
    @State private var optionFlip = false
    @State private var showVictory = false
    @State private var showWinDialog = false
    private let gray = Color(red: 0.93, green: 0.92, blue: 0.89)
    private let green = Color(red: 0, green: 0.5, blue: 0)
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 7) {
                Image(systemName: "suit.spade.fill").foregroundStyle(.white)
                Text("纸牌").font(.system(size: 15, weight: .bold)).foregroundStyle(.white)
                Spacer()
                Button { game.paused = true; game.save(); dismiss() } label: {
                    Image(systemName: "xmark").font(.system(size: 12, weight: .bold)).foregroundStyle(.white)
                        .frame(width: 25, height: 25).background(LinearGradient(colors: [.orange, .red], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 4))
                        .overlay(RoundedRectangle(cornerRadius: 4).stroke(.white.opacity(0.7), lineWidth: 1))
                }.accessibilityLabel("返回大厅")
            }.padding(.horizontal, 8).padding(.vertical, 6)
                .background(LinearGradient(colors: [Color(red: 0.22, green: 0.56, blue: 0.95), Color(red: 0.02, green: 0.22, blue: 0.76)], startPoint: .top, endPoint: .bottom))
                .zIndex(30)
            HStack(spacing: 20) {
                Menu {
                    Button("新游戏") { newGame = true }
                    Button("撤销") { game.undo() }.disabled(game.state.history.isEmpty)
                    Button("提示") { game.hint() }
                    Button("自动完成") { game.autoFinish() }.disabled(!game.canAutoFinish)
                    Divider()
                    Button(game.paused ? "继续" : "暂停") { game.paused.toggle(); game.save() }
                    Button("选项…") { optionDraw = game.state.draw; optionFlip = game.state.autoFlip; options = true }
                    Menu("纸牌背面") {
                        Button("蓝色花纹") { game.state.back = .blue; game.save() }
                        Button("红色花纹") { game.state.back = .red; game.save() }
                        Button("山丘") { game.state.back = .landscape; game.save() }
                    }
                } label: { Text("游戏(G)").foregroundStyle(.black).frame(width: 62, height: 32).contentShape(Rectangle()) }.accessibilityIdentifier("klondike.menu")
                Button { rules = true } label: { Text("帮助(H)").foregroundStyle(.black).frame(width: 62, height: 32).contentShape(Rectangle()) }
                Spacer()
                Text(game.state.draw == .three ? "翻三张" : "翻一张").font(.caption2).foregroundStyle(.secondary)
            }.font(.system(size: 13)).padding(.horizontal, 9).frame(height: 32).background(gray)
                .overlay(alignment: .bottom) { Rectangle().fill(.gray.opacity(0.4)).frame(height: 1).allowsHitTesting(false) }
                .zIndex(20)
            GeometryReader { geometry in
                ZStack(alignment: .topLeading) {
                    green
                    KlondikeTable(game: game, width: geometry.size.width, minimumHeight: geometry.size.height)
                    if showVictory && !reduceMotion { KlondikeVictory() }
                    if game.paused {
                        Color.black.opacity(0.18)
                        VStack(spacing: 14) {
                            Text("纸牌已暂停").font(.headline)
                            XPButton(title: "继续") { game.paused = false }
                        }.frame(width: 220).padding(24).background(gray)
                            .overlay(Rectangle().stroke(.white, lineWidth: 2).allowsHitTesting(false)).frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                    if game.state.won && showWinDialog {
                        VStack(spacing: 10) {
                            Text("恭喜，你赢了！").font(.system(size: 16, weight: .bold))
                            Text("得分：\(game.state.score)    用时：\(ArcadeStyle.clock(game.state.elapsed))").font(.caption)
                            XPButton(title: "再玩一局") { showVictory = false; game.newGame() }
                            XPButton(title: "欣赏动画") { showWinDialog = false }
                        }.padding(20).background(gray).overlay(Rectangle().stroke(.white, lineWidth: 2).allowsHitTesting(false))
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }.clipped().contentShape(Rectangle())
                    .overlay {
                        if game.state.won && !showWinDialog {
                            Color.clear.contentShape(Rectangle()).onTapGesture { showWinDialog = true }
                        }
                    }
            }
            HStack(spacing: 5) {
                Text(game.state.message).lineLimit(1).font(.system(size: 11)).frame(maxWidth: .infinity, alignment: .leading).accessibilityIdentifier("klondike.message")
                Text("得分: \(game.state.score)").font(.system(size: 12)).monospacedDigit().accessibilityIdentifier("klondike.score")
                Divider().frame(height: 15)
                Text("时间: \(ArcadeStyle.clock(game.state.elapsed))").font(.system(size: 12)).monospacedDigit()
            }.foregroundStyle(.black).padding(.horizontal, 7).padding(.vertical, 8).background(gray)
                .overlay(alignment: .top) { Rectangle().fill(.white).frame(height: 1).allowsHitTesting(false) }
        }.frame(maxWidth: 950).frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(gray.ignoresSafeArea()).overlay(Rectangle().stroke(Color(red: 0.04, green: 0.25, blue: 0.75), lineWidth: 2).allowsHitTesting(false))
            .toolbar(.hidden, for: .navigationBar)
            .confirmationDialog("开始新游戏会替换当前牌局", isPresented: $newGame, titleVisibility: .visible) {
                Button("新游戏", role: .destructive) { showVictory = false; game.newGame() }
            }
            .sheet(isPresented: $rules) {
                RulesSheet(title: "纸牌怎么玩", rules: ["Windows XP 的经典 Klondike 纸牌：52 张牌、七列、四个收牌区。默认每次翻三张，可在游戏菜单的选项中改为翻一张。", "列内按 K 到 A 降序、红黑交替接牌，可以移动满足条件的整组明牌。空列只能放 K 或以 K 开头的一组牌。", "收牌区从 A 开始，按同花色升序收到 K。四个花色全部收齐就获胜。点击一张或一组牌，再点击目标位置。双击可收的顶牌可自动送到收牌区。", "翻牌区只有最上面的一张牌可用。牌堆用完后可以重新翻回。露出暗牌时点击翻开，可在选项中开启自动翻牌。所有牌都已露出且翻牌堆用完时，可从游戏菜单自动完成。", "标准计分：翻开暗牌 +5，翻牌区移入列 +5，送入收牌区 +10，从收牌区返回列 −15。撤销扣 2 分，计时每 10 秒扣 2 分，得分最低为 0。翻一张时每次重新翻回扣 100 分；翻三张从第四遍开始每遍扣 20 分。", "原版风格的随机发牌可能遇到无解牌局，可撤销尝试其他走法或开始新局。进度、选项和纸牌背面保存在本机。"])
            }
            .sheet(isPresented: $options) {
                NavigationStack {
                    Form {
                        Section("翻牌") {
                            Picker("每次翻牌", selection: $optionDraw) {
                                Text("翻一张").tag(KlondikeDraw.one); Text("翻三张").tag(KlondikeDraw.three)
                            }.pickerStyle(.segmented)
                        }
                        Section("操作") { Toggle("自动翻开露出的暗牌", isOn: $optionFlip) }
                        Section { Text("应用选项将开始新游戏。默认保留 XP 风格的手动翻牌。").font(.footnote).foregroundStyle(.secondary) }
                    }.navigationTitle("纸牌选项").navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) { Button("取消") { options = false } }
                            ToolbarItem(placement: .confirmationAction) { Button("应用") { showVictory = false; game.newGame(draw: optionDraw, autoFlip: optionFlip); options = false } }
                        }
                }.presentationDetents([.medium])
            }
            .onReceive(timer) { _ in if scenePhase == .active && !rules && !options && !newGame { game.tick() } }
            .task(id: game.state.won) {
                guard game.state.won else { return }
                do { try await Task.sleep(for: .seconds(6)) } catch { return }
                if game.state.won { showWinDialog = true }
            }
            .onChange(of: game.state.won) { _, won in showVictory = won; showWinDialog = false }
            .onAppear { game.paused = false; if game.state.won { showWinDialog = true } }
            .onDisappear { game.save() }
            .onChange(of: scenePhase) { _, phase in if phase != .active { game.paused = true; game.save() } }
    }
}

struct KlondikeTable: View {
    @ObservedObject var game: KlondikeGame
    let width: CGFloat
    let minimumHeight: CGFloat
    private var cardWidth: CGFloat { max(1, min(90, (width - 46) / 7, max(36, minimumHeight * 0.25))) }
    private var cardHeight: CGFloat { cardWidth * 1.45 }
    private var step: CGFloat { (width - 16 - cardWidth) / 6 }

    var body: some View {
        ScrollView(.vertical) {
            VStack(spacing: 20) {
                ZStack(alignment: .topLeading) {
                    slot(symbol: game.state.waste.isEmpty && game.state.stock.isEmpty ? "xmark" : "arrow.clockwise")
                        .overlay { if !game.state.stock.isEmpty { XPCardBack(style: game.state.back).padding(3).background(.white, in: RoundedRectangle(cornerRadius: 4)).allowsHitTesting(false) } }
                        .contentShape(Rectangle()).onTapGesture { game.drawCards() }
                        .accessibilityElement(children: .ignore).accessibilityAddTraits(.isButton)
                        .accessibilityLabel("翻牌堆").accessibilityValue("剩余 \(game.state.stock.count) 张")
                        .accessibilityAction { game.drawCards() }.accessibilityIdentifier("klondike.stock")
                    ForEach(Array(game.state.waste.suffix(game.state.draw == .three ? 3 : 1).enumerated()), id: \.element.id) { index, card in
                        let source = KlondikeSource.waste
                        if card.id == game.state.waste.last?.id {
                            interactiveCard(card, source: source, faceUp: true).offset(x: step + CGFloat(index) * cardWidth * 0.22)
                        } else {
                            XPCardView(card: card).frame(width: cardWidth, height: cardHeight).offset(x: step + CGFloat(index) * cardWidth * 0.22).allowsHitTesting(false).accessibilityHidden(true)
                        }
                    }
                    ForEach(0..<4) { index in
                        ZStack {
                            if let card = game.state.foundations[index].last { interactiveCard(card, source: .foundation(index), faceUp: true) }
                            else { slot(symbol: "A").contentShape(Rectangle()).onTapGesture { game.tapFoundation(index) } }
                        }
                            .frame(width: cardWidth, height: cardHeight)
                            .overlay { if game.hintTarget == .foundation(index) { RoundedRectangle(cornerRadius: 4).stroke(.yellow, lineWidth: 3).allowsHitTesting(false) } }
                            .offset(x: CGFloat(index + 3) * step)
                            .accessibilityAddTraits(.isButton).accessibilityLabel("收牌区 \(index + 1)")
                            .accessibilityElement(children: .contain)
                            .accessibilityIdentifier("klondike.foundation.\(index)")

                    }
                }.frame(width: max(1, width - 16), height: cardHeight, alignment: .topLeading)
                HStack(alignment: .top, spacing: step - cardWidth) {
                    ForEach(0..<7) { column in
                        ZStack(alignment: .top) {
                            Rectangle().fill(.clear).contentShape(Rectangle()).onTapGesture { game.tapTableau(column) }
                                .zIndex(-100)
                                .accessibilityAddTraits(.isButton).accessibilityLabel("第 \(column + 1) 列")
                                .accessibilityIdentifier("klondike.column.\(column)")
                            if game.hintTarget == .tableau(column) { RoundedRectangle(cornerRadius: 4).stroke(.yellow, lineWidth: 2).frame(height: cardHeight).allowsHitTesting(false) }
                            ForEach(Array(game.state.tableau[column].enumerated()), id: \.element.id) { index, card in
                                interactiveCard(card, source: .tableau(column, index), faceUp: game.state.faceUp.contains(card.id))
                                    .offset(y: offset(column, index: index)).zIndex(Double(index))
                            }
                        }.frame(width: cardWidth, height: max(minimumHeight - cardHeight - 40, height(column)), alignment: .top)

                    }
                }
            }.padding(8).frame(width: width, alignment: .topLeading)
        }
    }
    private func slot(symbol: String) -> some View {
        RoundedRectangle(cornerRadius: 4).stroke(.black.opacity(0.5), lineWidth: 1).background(.black.opacity(0.06))
            .frame(width: cardWidth, height: cardHeight)
            .overlay {
                if symbol == "A" { Text("A").font(.system(size: cardWidth * 0.65, weight: .regular, design: .serif)).foregroundStyle(.white.opacity(0.4)) }
                else { Image(systemName: symbol).font(.system(size: cardWidth * 0.48)).foregroundStyle(.white.opacity(0.6)) }
            }
    }
    @ViewBuilder private func interactiveCard(_ card: PlayingCard, source: KlondikeSource, faceUp: Bool) -> some View {
        let selected: Bool = {
            if source == game.selected { return true }
            if case .tableau(let column, let index) = source, case .tableau(let origin, let first) = game.selected { return column == origin && index >= first }
            return false
        }()
        let view = XPCardView(card: card, faceUp: faceUp, selected: selected, back: game.state.back)
            .frame(width: cardWidth, height: cardHeight).contentShape(Rectangle())
            .overlay { KlondikeCardInput(tap: { tap(source) }, collect: { _ = game.sendToFoundation(source) }) }
            .accessibilityElement(children: .ignore).accessibilityAddTraits(.isButton)
            .accessibilityLabel(cardLabel(card, source: source, faceUp: faceUp))
            .accessibilityValue(selected ? "已选择" : faceUp ? "明牌" : "未翻开")
            .accessibilityAction { tap(source) }.accessibilityAction(named: "收牌") { game.sendToFoundation(source) }
            .accessibilityIdentifier("klondike.card.\(card.id)")
        view
    }
    private func tap(_ source: KlondikeSource) {
        switch source { case .waste: game.tapWaste(); case .tableau(let column, let index): game.tapTableau(column, index: index); case .foundation(let index): game.tapFoundation(index) }
    }
    private func cardLabel(_ card: PlayingCard, source: KlondikeSource, faceUp: Bool) -> String {
        let name = faceUp ? card.name : "暗牌"
        switch source {
        case .waste: return "翻牌区顶牌，\(name)"
        case .tableau(let column, _): return "第 \(column + 1) 列，\(name)"
        case .foundation(let index): return "收牌区 \(index + 1)，\(name)"
        }
    }
    private func offset(_ column: Int, index: Int) -> CGFloat {
        game.state.tableau[column].prefix(index).reduce(0) { $0 + (game.state.faceUp.contains($1.id) ? max(17, cardHeight * 0.3) : max(6, cardHeight * 0.1)) }
    }
    private func height(_ column: Int) -> CGFloat { offset(column, index: max(0, game.state.tableau[column].count - 1)) + cardHeight }
}

private struct KlondikeCardInput: UIViewRepresentable {
    var tap: () -> Void
    var collect: () -> Void
    func makeUIView(context: Context) -> KlondikeTapButton {
        let button = KlondikeTapButton(type: .custom)
        button.backgroundColor = .clear
        button.isAccessibilityElement = false
        button.addTarget(button, action: #selector(KlondikeTapButton.pressed(_:event:)), for: .touchUpInside)
        return button
    }
    func updateUIView(_ button: KlondikeTapButton, context: Context) {
        button.tap = tap; button.collect = collect
    }
    func sizeThatFits(_ proposal: ProposedViewSize, uiView: KlondikeTapButton, context: Context) -> CGSize? {
        CGSize(width: proposal.width ?? 0, height: proposal.height ?? 0)
    }
}

private final class KlondikeTapButton: UIButton {
    var tap: (() -> Void)?
    var collect: (() -> Void)?
    private var previousTouchTime: TimeInterval?
    @objc func pressed(_ sender: UIButton, event: UIEvent) {
        let touch = event.allTouches?.first
        let timestamp = touch?.timestamp ?? ProcessInfo.processInfo.systemUptime
        let repeated = previousTouchTime.map { timestamp - $0 < 0.4 } ?? false
        if (touch?.tapCount ?? 1) >= 2 || repeated {
            previousTouchTime = nil; collect?()
        } else {
            previousTouchTime = timestamp; tap?()
        }
    }
}
