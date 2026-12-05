import SwiftUI

struct SpiderView: View {
    @ObservedObject var game: SpiderGame
    @Environment(\.scenePhase) private var scenePhase
    @State private var rules = false
    @State private var newGame = false
    @State private var zoom = false
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()
    var body: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(spacing: 14) {
                    HStack(spacing: 8) {
                        StatPill(label: "得分", value: "\(game.state.score)", tint: ArcadeStyle.green)
                        StatPill(label: "步数", value: "\(game.state.moves)", tint: ArcadeStyle.green)
                            .accessibilityElement(children: .combine).accessibilityIdentifier("spider.moves")
                        StatPill(label: "用时", value: ArcadeStyle.clock(game.state.elapsed), tint: ArcadeStyle.green)
                    }
                    HStack {
                        Text("\(game.state.mode.name) · 已收齐 \(game.state.completed.count) / 8 组").font(.subheadline.weight(.semibold))
                        Spacer()
                        Button { zoom.toggle() } label: { Image(systemName: zoom ? "minus.magnifyingglass" : "plus.magnifyingglass") }.accessibilityLabel(zoom ? "缩小棋盘" : "放大棋盘")
                    }
                    let width = min(geometry.size.width - 32, 900)
                    ScrollView([.horizontal, .vertical]) {
                        SpiderTable(game: game, width: width * (zoom ? 1.65 : 1))
                            .padding(.top, 6)
                            .frame(minHeight: max(300, geometry.size.height - 310), alignment: .topLeading)
                    }.frame(height: max(300, geometry.size.height - 310))
                        .background(ArcadeStyle.green.opacity(0.11), in: RoundedRectangle(cornerRadius: 16))
                        .overlay {
                            if game.paused {
                                RoundedRectangle(cornerRadius: 16).fill(ArcadeStyle.background.opacity(0.95))
                                Button("继续游戏") { game.paused = false }.font(.headline)
                            }
                        }
                    Text(game.state.message).font(.subheadline).frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12).background(.white, in: RoundedRectangle(cornerRadius: 12)).accessibilityIdentifier("spider.message")
                    HStack(spacing: 8) {
                        ArcadeButton(title: "撤销", icon: "arrow.uturn.backward", tint: ArcadeStyle.green) { game.undo() }.disabled(game.state.history.isEmpty).accessibilityIdentifier("spider.undo")
                        ArcadeButton(title: "提示", icon: "lightbulb", tint: ArcadeStyle.green) { game.hint() }.disabled(game.state.won).accessibilityIdentifier("spider.hint")
                        ArcadeButton(title: "发牌 \(game.state.stock.count / 10)", icon: "rectangle.stack", tint: ArcadeStyle.green) { game.dealRow() }.disabled(game.state.stock.isEmpty || game.state.won).accessibilityIdentifier("spider.deal")
                    }.disabled(game.paused)
                    Text("点击一组牌，再点击目标列 · 也可以长按拖动")
                        .font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    if game.state.won { Button("再来一局") { game.newGame(game.state.mode) }.font(.headline) }
                }.padding(16).frame(maxWidth: 932).frame(maxWidth: .infinity)
            }
        }.background(ArcadeStyle.background.ignoresSafeArea())
        .navigationTitle("蜘蛛纸牌").navigationBarTitleDisplayMode(.inline).toolbar(.visible, for: .navigationBar)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button { game.paused.toggle(); game.save() } label: { Image(systemName: game.paused ? "play" : "pause") }.accessibilityLabel(game.paused ? "继续" : "暂停")
                Button { newGame = true } label: { Image(systemName: "arrow.counterclockwise") }.accessibilityLabel("新一局")
                Button { rules = true } label: { Image(systemName: "questionmark.circle") }.accessibilityLabel("蜘蛛纸牌规则")
            }
        }
        .confirmationDialog("新一局会替换当前进度，选择花色难度", isPresented: $newGame, titleVisibility: .visible) {
            ForEach(SpiderMode.allCases, id: \.self) { mode in Button(mode.name) { game.newGame(mode) } }
        }
        .sheet(isPresented: $rules) {
            RulesSheet(title: "蜘蛛纸牌怎么玩", rules: ["经典 Windows 玩法：两副牌共 104 张，十列牌，剩余 50 张分五轮发出。单花色较容易，双花色和四花色更有挑战。", "牌可以按降序接到大一点的牌下方，不要求同花色。移动多张时，整组必须同花色且连续降序，例如 ♠8、♠7、♠6。空列可以放任意牌或一组牌。", "每当形成同花色 K 到 A 的 13 张完整序列，会自动收走。收齐全部八组就获胜。移动后，露出的暗牌会自动翻开。", "点击起始牌，再点击目标列即可移动；也可以长按拖动。发牌时每列补一张，所有空列必须先填上。", "初始 500 分，每次移动或发牌扣 1 分，收齐一组加 100 分。撤销会恢复牌面与得分。提示标出一个可用走法；返回大厅或切入后台会停止计时并保存进度。"])
        }
        .onReceive(timer) { _ in if scenePhase == .active && !rules && !newGame { game.tick() } }
        .onDisappear { game.save() }
    }
}

struct SpiderTable: View {
    @ObservedObject var game: SpiderGame
    let width: CGFloat
    var body: some View {
            let unit = (width - 9 * 3) / 10
            HStack(alignment: .top, spacing: 3) {
                ForEach(0..<10) { column in
                    ZStack(alignment: .top) {
                        RoundedRectangle(cornerRadius: 5).stroke(game.hintedColumn == column ? Color.orange : ArcadeStyle.green.opacity(0.3), lineWidth: game.hintedColumn == column ? 2 : 1)
                            .frame(width: unit, height: unit * 1.4).contentShape(Rectangle())
                            .onTapGesture { game.tap(column: column) }.accessibilityAddTraits(.isButton)
                            .accessibilityLabel("第 \(column + 1) 列空位").accessibilityIdentifier("spider.column.\(column)")
                        ForEach(Array(game.state.columns[column].enumerated()), id: \.element.id) { index, card in
                            cardView(card, column: column, index: index, unit: unit)
                                .offset(y: offset(column: column, index: index, unit: unit))
                                .zIndex(Double(index))
                        }
                    }.frame(width: unit, height: height(column: column, unit: unit), alignment: .top)
                        .dropDestination(for: String.self) { items, _ in
                            guard let item = items.first, item.hasPrefix("spider:") else { return false }
                            let parts = item.split(separator: ":")
                            guard parts.count == 3, let from = Int(parts[1]), let index = Int(parts[2]) else { return false }
                            return game.move(.init(column: from, index: index), to: column)
                        }
                }
            }
            .frame(width: width, height: (0..<10).map { height(column: $0, unit: unit) }.max() ?? unit * 1.4, alignment: .top)
    }
    @ViewBuilder private func cardView(_ card: PlayingCard, column: Int, index: Int, unit: CGFloat) -> some View {
        let choice = SpiderSelection(column: column, index: index)
        let view = CardFace(card: card, faceUp: game.state.faceUp.contains(card.id), selected: game.selected?.column == column && index >= (game.selected?.index ?? Int.max))
            .frame(width: unit, height: unit * 1.4).contentShape(Rectangle())
            .onTapGesture { game.tap(column: column, index: index) }
            .accessibilityElement(children: .ignore).accessibilityAddTraits(.isButton)
            .accessibilityLabel(game.state.faceUp.contains(card.id) ? "第 \(column + 1) 列，\(card.name)" : "第 \(column + 1) 列，暗牌")
            .accessibilityValue(game.selected == choice ? "已选择" : "")
            .accessibilityAction { game.tap(column: column, index: index) }.accessibilityIdentifier("spider.card.\(card.id)")
        if game.canLift(choice) { view.draggable("spider:\(column):\(index)") }
        else { view }
    }
    private func offset(column: Int, index: Int, unit: CGFloat) -> CGFloat {
        game.state.columns[column].prefix(index).reduce(0) { $0 + (game.state.faceUp.contains($1.id) ? max(20, unit * 0.46) : max(9, unit * 0.2)) }
    }
    private func height(column: Int, unit: CGFloat) -> CGFloat {
        offset(column: column, index: max(0, game.state.columns[column].count - 1), unit: unit) + unit * 1.4
    }
}
