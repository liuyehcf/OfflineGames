import SwiftUI

struct DoudizhuView: View {
    @ObservedObject var game: DoudizhuGame
    @Environment(\.scenePhase) private var scenePhase
    @State private var rules = false
    @State private var restart = false
    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                HStack(spacing: 8) {
                    StatPill(label: "身份", value: game.state.landlord == nil ? "叫分中" : game.state.landlord == 0 ? "地主" : "农民", tint: ArcadeStyle.orange)
                    StatPill(label: "倍数", value: "×\(game.state.multiplier)", tint: ArcadeStyle.orange)
                    StatPill(label: "累计积分", value: "\(game.points)", tint: ArcadeStyle.orange)
                }
                HStack(spacing: 12) {
                    ForEach(1...2, id: \.self) { player in
                        VStack(spacing: 6) {
                            HStack { Image(systemName: "person.fill"); Text(DoudizhuGame.names[player]); if game.state.landlord == player { Text("地主").foregroundStyle(ArcadeStyle.orange) } }.font(.subheadline.bold())
                            Text("剩余 \(game.state.hands[player].count) 张").font(.caption).foregroundStyle(.secondary)
                            if game.state.phase == .bidding && game.state.bids[player] >= 0 { Text(game.state.bids[player] == 0 ? "不叫" : "\(game.state.bids[player]) 分").font(.caption) }
                        }.frame(maxWidth: .infinity).padding(14)
                            .background(game.state.currentPlayer == player ? ArcadeStyle.orange.opacity(0.12) : .white, in: RoundedRectangle(cornerRadius: 16))
                    }
                }
                VStack(spacing: 10) {
                    Text(game.state.phase == .bidding ? "底牌 · 叫分结束后揭晓" : "底牌").font(.caption).foregroundStyle(.secondary)
                    HStack(spacing: 5) { ForEach(game.state.bottom) { card in CardFace(card: card, faceUp: game.state.phase != .bidding).frame(width: 36, height: 49) } }
                    if let pattern = game.state.lastPattern, let player = game.state.lastPlayer {
                        Text("\(DoudizhuGame.names[player]) · \(pattern.kind.name)").font(.subheadline.bold())
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 3), count: 8), spacing: 4) {
                            ForEach(game.state.lastCards) { card in CardFace(card: card).frame(height: 52) }
                        }
                    } else { Text(game.state.phase == .playing ? "本轮自由出牌" : "你可以不叫，或叫 1 / 2 / 3 分").font(.footnote).foregroundStyle(.secondary).padding(.vertical, 5) }
                }.frame(maxWidth: .infinity).padding(14).background(.white.opacity(0.7), in: RoundedRectangle(cornerRadius: 16))
                Text(game.state.message).font(.subheadline).frame(maxWidth: .infinity, alignment: .leading).padding(12)
                    .background(ArcadeStyle.orange.opacity(0.08), in: RoundedRectangle(cornerRadius: 12)).accessibilityIdentifier("doudizhu.message")
                HStack {
                    Text("你的手牌 · \(game.state.hands[0].count) 张").font(.subheadline.bold()).accessibilityIdentifier("doudizhu.handCount")
                    Spacer()
                    if game.state.phase != .finished { Text(game.state.currentPlayer == 0 ? "轮到你" : "AI 思考中…").font(.caption).foregroundStyle(ArcadeStyle.orange) }
                }
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 5), count: 7), spacing: 7) {
                    ForEach(game.state.hands[0]) { card in
                        CardFace(card: card, selected: game.selected.contains(card.id)).frame(height: 64)
                            .contentShape(Rectangle()).onTapGesture { game.toggle(card) }
                            .accessibilityElement(children: .ignore).accessibilityAddTraits(.isButton)
                            .accessibilityLabel(card.name).accessibilityValue(game.selected.contains(card.id) ? "已选中" : "未选中")
                            .accessibilityAction { game.toggle(card) }.accessibilityIdentifier("doudizhu.card.\(card.id)")
                    }
                }
                if game.paused {
                    Button("继续对局") { game.paused = false }.font(.headline).padding(12)
                } else if game.state.phase == .bidding {
                    HStack(spacing: 8) {
                        ForEach(0...3, id: \.self) { value in
                            Button(value == 0 ? "不叫" : "\(value) 分") { game.bid(value) }
                                .font(.headline).frame(maxWidth: .infinity, minHeight: 50)
                                .background(.white, in: RoundedRectangle(cornerRadius: 12))
                                .disabled(game.state.currentPlayer != 0 || (value != 0 && value <= game.state.highestBid))
                                .accessibilityIdentifier("doudizhu.bid.\(value)")
                        }
                    }
                } else if game.state.phase == .playing {
                    HStack(spacing: 8) {
                        ArcadeButton(title: "不出", icon: "hand.raised", tint: ArcadeStyle.orange) { game.pass() }.disabled(game.state.lastPattern == nil).accessibilityIdentifier("doudizhu.pass")
                        ArcadeButton(title: "提示", icon: "lightbulb", tint: ArcadeStyle.orange) { game.hint() }.accessibilityIdentifier("doudizhu.hint")
                        ArcadeButton(title: "出牌", icon: "paperplane.fill", tint: ArcadeStyle.orange) { game.playSelected() }.disabled(game.selected.isEmpty).accessibilityIdentifier("doudizhu.play")
                    }.disabled(game.state.currentPlayer != 0)
                } else { Button("再来一局") { game.newGame() }.font(.headline).padding(12) }
            }.padding(16).frame(maxWidth: 620).frame(maxWidth: .infinity)
        }.background(ArcadeStyle.background.ignoresSafeArea())
        .navigationTitle("斗地主").navigationBarTitleDisplayMode(.inline).toolbar(.visible, for: .navigationBar)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button { game.paused.toggle(); game.save() } label: { Image(systemName: game.paused ? "play" : "pause") }.accessibilityLabel(game.paused ? "继续" : "暂停")
                Button { game.paused = true; restart = true } label: { Image(systemName: "arrow.counterclockwise") }.accessibilityLabel("重新发牌")
                Button { game.paused = true; rules = true } label: { Image(systemName: "questionmark.circle") }.accessibilityLabel("斗地主规则")
            }
        }
        .confirmationDialog("重新发牌会替换本局", isPresented: $restart, titleVisibility: .visible) { Button("重新发牌", role: .destructive) { game.newGame() } }
        .sheet(isPresented: $rules) {
            RulesSheet(title: "斗地主怎么玩", rules: ["一副 54 张牌，三人各 17 张，留 3 张底牌。依次叫 0–3 分，最高分者为地主并拿到底牌；地主先出。三家不叫则重新发牌。", "地主独自对抗两名农民。任意一人先出完手牌，其阵营获胜。你可以扮演地主或农民，另外两家由本机 AI 控制。", "牌型包括单张、对子、三张、三带一、三带二、顺子、连对、飞机及带单/带对、四带二、四带两对、炸弹和王炸。顺子、连对、飞机不包含 2 和大小王。", "普通牌必须与上家牌型、张数一致，点数更大。炸弹可压普通牌，王炸最大。两家连续不出，上一位出牌者重新领出。飞机带单可带对子，但翅膀不能与主干同点数。", "点击手牌多选，再点击「出牌」。提示会选择一组合法牌，可自行调整。炸弹、王炸、春天或反春天使倍数翻倍；叫分作为基础分，地主得失是单个农民的两倍。积分仅保存在本机。"])
        }
        .task(id: "\(game.state.actionNumber)-\(game.state.phase.rawValue)-\(game.state.currentPlayer)-\(game.paused)-\(scenePhase == .active)") {
            guard game.state.currentPlayer != 0, !game.paused, scenePhase == .active, game.state.phase != .finished else { return }
            do { try await Task.sleep(for: .milliseconds(650)) } catch { return }
            if !Task.isCancelled { game.playAI() }
        }
        .onAppear { game.paused = false }
        .onDisappear { game.paused = true; game.save() }
        .onChange(of: scenePhase) { _, phase in if phase != .active { game.paused = true; game.save() } }
        .onChange(of: rules) { _, value in if !value { game.paused = false } }
        .onChange(of: restart) { _, value in if !value { game.paused = false } }
    }
}
