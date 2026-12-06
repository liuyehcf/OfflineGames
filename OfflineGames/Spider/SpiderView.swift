import SwiftUI
import Combine

struct SpiderView: View {
    @ObservedObject var game: SpiderGame
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var rules = false
    @State private var newGame = false
    @State private var zoom = false
    private let gray = Color(red: 0.93, green: 0.92, blue: 0.89)
    private let green = Color(red: 0, green: 0.5, blue: 0)
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 7) {
                Image(systemName: "suit.spade.fill").foregroundStyle(.white)
                Text("蜘蛛纸牌").font(.system(size: 15, weight: .bold)).foregroundStyle(.white)
                Spacer()
                Button { game.paused = true; game.save(); dismiss() } label: {
                    Image(systemName: "xmark").font(.system(size: 12, weight: .bold)).foregroundStyle(.white)
                        .frame(width: 25, height: 25).background(LinearGradient(colors: [.orange, .red], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 4))
                        .overlay(RoundedRectangle(cornerRadius: 4).stroke(.white.opacity(0.7), lineWidth: 1).allowsHitTesting(false))
                }.accessibilityLabel("返回大厅")
            }.padding(.horizontal, 8).padding(.vertical, 6)
                .background(LinearGradient(colors: [Color(red: 0.22, green: 0.56, blue: 0.95), Color(red: 0.02, green: 0.22, blue: 0.76)], startPoint: .top, endPoint: .bottom))
                .zIndex(30)

            HStack(spacing: 12) {
                Menu {
                    Button("新游戏") { newGame = true }
                    Button("撤销") { game.undo() }.disabled(game.state.history.isEmpty)
                    Button("提示") { game.hint() }.disabled(game.state.won)
                    Button("发牌") { game.dealRow() }.disabled(game.state.stock.isEmpty || game.state.won)
                    Divider()
                    Button(game.paused ? "继续" : "暂停") { game.paused.toggle(); game.save() }
                    Menu("纸牌背面") {
                        Button("蓝色花纹") { game.setBack(.blue) }
                        Button("红色花纹") { game.setBack(.red) }
                        Button("山丘") { game.setBack(.landscape) }
                    }
                } label: { Text("游戏(G)").foregroundStyle(.black).frame(width: 62, height: 32).contentShape(Rectangle()) }
                    .accessibilityIdentifier("spider.menu")
                Button { rules = true } label: { Text("帮助(H)").foregroundStyle(.black).frame(width: 62, height: 32).contentShape(Rectangle()) }
                Spacer(minLength: 0)
                Text(game.state.mode.name).font(.system(size: 11)).foregroundStyle(.secondary).accessibilityIdentifier("spider.mode")
                Button { zoom.toggle() } label: { Text(zoom ? "缩小" : "放大").foregroundStyle(.black).frame(width: 36, height: 32).contentShape(Rectangle()) }
                    .accessibilityLabel(zoom ? "缩小牌桌" : "放大牌桌").accessibilityIdentifier("spider.zoom")
            }.font(.system(size: 13)).padding(.horizontal, 9).frame(height: 32).background(gray)
                .overlay(alignment: .bottom) { Rectangle().fill(.gray.opacity(0.4)).frame(height: 1).allowsHitTesting(false) }
                .zIndex(20)

            GeometryReader { geometry in
                let width = geometry.size.width
                let pileWidth = min(56, width * 0.095, max(28, geometry.size.height * 0.16))
                let pileHeight = pileWidth * 1.45
                ZStack {
                    green
                    VStack(spacing: 0) {
                        ScrollView([.horizontal, .vertical]) {
                            SpiderTable(game: game, width: width * (zoom ? 1.65 : 1), minimumHeight: geometry.size.height - pileHeight - 18)
                        }.frame(maxHeight: .infinity).contentShape(Rectangle())
                        HStack(alignment: .bottom, spacing: 10) {
                            completedPiles(cardWidth: pileWidth)
                            Spacer(minLength: 0)
                            stockPiles(cardWidth: pileWidth)
                        }.frame(height: pileHeight).padding(.horizontal, 8).padding(.bottom, 8).padding(.top, 5)
                    }
                    if game.state.won && !reduceMotion { KlondikeVictory() }
                    if game.paused {
                        Color.black.opacity(0.18)
                        VStack(spacing: 14) {
                            Text("蜘蛛纸牌已暂停").font(.headline)
                            XPButton(title: "继续") { game.paused = false }
                        }.frame(width: 230).padding(24).background(gray)
                            .overlay(Rectangle().stroke(.white, lineWidth: 2).allowsHitTesting(false))
                    }
                    if game.state.won {
                        VStack(spacing: 12) {
                            Text("恭喜，你赢了！").font(.system(size: 16, weight: .bold))
                            Text("得分：\(game.state.score)    步数：\(game.state.moves)").font(.caption)
                            XPButton(title: "再玩一局") { game.newGame(game.state.mode) }
                        }.padding(24).background(gray).overlay(Rectangle().stroke(.white, lineWidth: 2).allowsHitTesting(false))
                    }
                    if newGame {
                        Color.black.opacity(0.2).contentShape(Rectangle()).onTapGesture { newGame = false }
                        VStack(spacing: 12) {
                            Text("新游戏 · 选择难度").font(.system(size: 15, weight: .bold))
                            Text("将替换当前牌局").font(.system(size: 12)).foregroundStyle(.secondary)
                            ForEach(SpiderMode.allCases, id: \.self) { mode in
                                XPButton(title: mode.name) { game.newGame(mode); newGame = false }
                            }
                            XPButton(title: "取消") { newGame = false }
                        }.padding(22).background(gray)
                            .overlay(Rectangle().stroke(.white, lineWidth: 2).allowsHitTesting(false))
                    }
                }.clipped().contentShape(Rectangle())
            }
            HStack(spacing: 6) {
                Text(game.state.message).font(.system(size: 11)).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading).accessibilityIdentifier("spider.message")
                Text("得分: \(game.state.score)").accessibilityIdentifier("spider.score")
                Divider().frame(height: 15)
                Text("步数: \(game.state.moves)").accessibilityIdentifier("spider.moves")
                Divider().frame(height: 15)
                Text(ArcadeStyle.clock(game.state.elapsed))
            }.font(.system(size: 11)).monospacedDigit().foregroundStyle(.black).padding(.horizontal, 7).padding(.vertical, 8).background(gray)
                .overlay(alignment: .top) { Rectangle().fill(.white).frame(height: 1).allowsHitTesting(false) }
        }.frame(maxWidth: 950).frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(gray.ignoresSafeArea())
            .overlay(Rectangle().stroke(Color(red: 0.04, green: 0.25, blue: 0.75), lineWidth: 2).allowsHitTesting(false))
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $rules) {
                RulesSheet(title: "蜘蛛纸牌怎么玩", rules: ["Windows XP 风格的经典蜘蛛纸牌：104 张牌、十列、五次发牌。新游戏可选择单花色、双花色或四花色。", "列内按降序接牌，不要求同花色。一起移动的牌必须同花色且连续降序；空列可以放任意牌或一组牌。", "点击一组牌，再点击目标列即可移动，也可长按拖动。移动后露出的暗牌会自动翻开；同花色 K 到 A 的完整序列会自动收走，收齐八组即获胜。", "右下角的背面牌堆用于发牌，每次给十列各发一张。必须先填满空列才能发牌。左下角显示已收齐的牌组。游戏菜单可撤销、提示、暂停或更换牌背；右侧放大按钮适合手机精确选牌。", "初始 500 分，每次移动或发牌扣 1 分，收齐一组加 100 分。返回大厅或切入后台会保存当前进度。"])
            }
            .onReceive(timer) { _ in if scenePhase == .active && !rules && !newGame { game.tick() } }
            .onAppear { game.paused = false }
            .onDisappear { game.paused = true; game.save() }
            .onChange(of: scenePhase) { _, phase in if phase != .active { game.paused = true; game.save() } }
    }

    private func completedPiles(cardWidth: CGFloat) -> some View {
        ZStack(alignment: .bottomLeading) {
            ForEach(Array(game.state.completed.enumerated()), id: \.offset) { index, run in
                if let king = run.first {
                    XPCardView(card: king).frame(width: cardWidth, height: cardWidth * 1.45).offset(x: CGFloat(index) * cardWidth * 0.62)
                }
            }
            if game.state.completed.isEmpty { Text("已收齐 0 / 8 组").font(.system(size: 11)).foregroundStyle(.white.opacity(0.6)).padding(.bottom, 3) }
        }.frame(width: cardWidth * 5.5, height: cardWidth * 1.45, alignment: .bottomLeading)
            .accessibilityElement(children: .ignore).accessibilityLabel("已收齐 \(game.state.completed.count) / 8 组")
            .accessibilityIdentifier("spider.completed")
    }
    private func stockPiles(cardWidth: CGFloat) -> some View {
        let count = game.state.stock.count / 10
        return ZStack(alignment: .bottomLeading) {
            ForEach(0..<count, id: \.self) { index in
                XPCardView(card: .init(id: 0, rank: 1, suit: 0), faceUp: false, back: game.back)
                    .frame(width: cardWidth, height: cardWidth * 1.45).offset(x: CGFloat(index) * cardWidth * 0.2)
            }
            if count == 0 { RoundedRectangle(cornerRadius: 4).stroke(.white.opacity(0.25), lineWidth: 1).frame(width: cardWidth, height: cardWidth * 1.45) }
        }.frame(width: cardWidth * 1.8, height: cardWidth * 1.45, alignment: .bottomLeading)
            .contentShape(Rectangle()).onTapGesture { game.dealRow() }
            .accessibilityElement(children: .ignore).accessibilityAddTraits(.isButton)
            .accessibilityLabel("发牌").accessibilityValue("剩余 \(count) 组")
            .accessibilityAction { game.dealRow() }.accessibilityIdentifier("spider.deal")
    }
}

struct SpiderTable: View {
    @ObservedObject var game: SpiderGame
    let width: CGFloat
    var minimumHeight: CGFloat = 0
    @State private var dragSource: SpiderSelection?
    @State private var dragTranslation = CGSize.zero
    private var unit: CGFloat { max(1, min(90, (width - 52) / 10, max(30, minimumHeight * 0.34))) }
    private var step: CGFloat { (width - 16 - unit) / 9 }
    private var tableHeight: CGFloat { max(minimumHeight, (0..<10).map { height(column: $0, unit: unit) }.max()! + 16) }
    var body: some View {
        ZStack(alignment: .topLeading) {
            HStack(alignment: .top, spacing: step - unit) {
                ForEach(0..<10) { column in
                    ZStack(alignment: .top) {
                        Rectangle().fill(.clear).contentShape(Rectangle()).onTapGesture { game.tap(column: column) }
                            .zIndex(-100).accessibilityAddTraits(.isButton)
                            .accessibilityLabel("第 \(column + 1) 列").accessibilityIdentifier("spider.column.\(column)")
                        if game.state.columns[column].isEmpty {
                            RoundedRectangle(cornerRadius: 4).stroke(.white.opacity(0.25), lineWidth: 1).frame(height: unit * 1.45).allowsHitTesting(false)
                        }
                        if game.hintedColumn == column {
                            RoundedRectangle(cornerRadius: 4).stroke(.yellow, lineWidth: 2).frame(height: unit * 1.45).allowsHitTesting(false)
                        }
                        ForEach(Array(game.state.columns[column].enumerated()), id: \.element.id) { index, card in
                            cardView(card, column: column, index: index, unit: unit)
                                .offset(y: offset(column: column, index: index, unit: unit)).zIndex(Double(index))
                        }
                    }.frame(width: unit, height: max(minimumHeight - 16, height(column: column, unit: unit)), alignment: .top)

                }
            }.padding(8).frame(width: width, alignment: .topLeading)
            if let source = dragSource {
                draggedRun(source).offset(x: 8 + CGFloat(source.column) * step + dragTranslation.width,
                                         y: 8 + offset(column: source.column, index: source.index, unit: unit) + dragTranslation.height)
                    .shadow(color: .black.opacity(0.35), radius: 4, x: 2, y: 4).allowsHitTesting(false).accessibilityHidden(true)
            }
        }.frame(width: width, height: tableHeight, alignment: .topLeading).coordinateSpace(name: "spider.table")
            .onChange(of: width) { _, _ in dragSource = nil; dragTranslation = .zero }
            .onChange(of: game.paused) { _, paused in if paused { dragSource = nil; dragTranslation = .zero } }
    }
    @ViewBuilder private func cardView(_ card: PlayingCard, column: Int, index: Int, unit: CGFloat) -> some View {
        let choice = SpiderSelection(column: column, index: index)
        let view = XPCardView(card: card, faceUp: game.state.faceUp.contains(card.id), selected: game.selected?.column == column && index >= (game.selected?.index ?? Int.max), back: game.back)
            .frame(width: unit, height: unit * 1.45).contentShape(Rectangle())
            .accessibilityElement(children: .ignore).accessibilityAddTraits(.isButton)
            .accessibilityLabel(game.state.faceUp.contains(card.id) ? "第 \(column + 1) 列，\(card.name)" : "第 \(column + 1) 列，暗牌")
            .accessibilityValue(game.selected == choice ? "已选择" : "")
            .accessibilityAction { game.tap(column: column, index: index) }.accessibilityIdentifier("spider.card.\(card.id)")
        if game.canLift(choice) {
            view.highPriorityGesture(DragGesture(minimumDistance: 0, coordinateSpace: .named("spider.table"))
                .onChanged { value in
                    guard !game.paused, !game.state.won else { return }
                    if dragSource == nil, hypot(value.translation.width, value.translation.height) >= 5 {
                        dragSource = choice; game.selected = nil
                    }
                    if dragSource == choice { dragTranslation = value.translation }
                }
                .onEnded { value in
                    if let source = dragSource {
                        if value.location.y >= 8, value.location.y <= tableHeight - 8 {
                            for target in 0..<10 {
                                let x = 8 + CGFloat(target) * step
                                if (x...(x + unit)).contains(value.location.x) { _ = game.move(source, to: target); break }
                            }
                        }
                        dragSource = nil; dragTranslation = .zero
                    } else if hypot(value.translation.width, value.translation.height) < 5 {
                        game.tap(column: column, index: index)
                    }
                })
        } else { view.onTapGesture { game.tap(column: column, index: index) } }
    }
    private func draggedRun(_ source: SpiderSelection) -> some View {
        ZStack(alignment: .topLeading) {
            ForEach(Array(game.state.columns[source.column].enumerated()).filter { $0.offset >= source.index }, id: \.element.id) { index, card in
                XPCardView(card: card, back: game.back).frame(width: unit, height: unit * 1.45)
                    .offset(y: offset(column: source.column, index: index, unit: unit) - offset(column: source.column, index: source.index, unit: unit))
            }
        }.frame(width: unit, height: height(column: source.column, unit: unit) - offset(column: source.column, index: source.index, unit: unit), alignment: .topLeading)
    }

    private func offset(column: Int, index: Int, unit: CGFloat) -> CGFloat {
        game.state.columns[column].prefix(index).reduce(0) { $0 + (game.state.faceUp.contains($1.id) ? max(16, unit * 1.45 * 0.3) : max(6, unit * 1.45 * 0.1)) }
    }
    private func height(column: Int, unit: CGFloat) -> CGFloat { offset(column: column, index: max(0, game.state.columns[column].count - 1), unit: unit) + unit * 1.45 }
}
