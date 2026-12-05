import SwiftUI

struct DoudizhuView: View {
    @ObservedObject var game: DoudizhuGame
    @Environment(\.scenePhase) private var scenePhase
    @State private var rules = false
    @State private var restart = false
    @State private var effect: DoudizhuPlayEvent?

    var body: some View {
        GeometryReader { geometry in
            let compact = geometry.size.height < 650
            VStack(spacing: compact ? 9 : 13) {
                HStack(spacing: 12) {
                    Label(game.state.landlord == nil ? "叫分中" : "底分 \(game.state.highestBid)", systemImage: "suit.spade.fill")
                    Spacer()
                    Text("×\(game.state.multiplier)").fontWeight(.bold)
                    Label("\(game.points)", systemImage: "trophy.fill")
                }.font(.subheadline).foregroundStyle(ArcadeStyle.ink).padding(.horizontal, 8)

                VStack(spacing: compact ? 8 : 16) {
                    HStack(alignment: .top, spacing: 10) {
                        opponent(1, compact: compact)
                        Spacer(minLength: 0)
                        VStack(spacing: 5) {
                            Text("底牌").font(.caption2).foregroundStyle(.white.opacity(0.7))
                            HStack(spacing: 4) {
                                ForEach(game.state.bottom) { card in
                                    DoudizhuCardFace(card: card, cornerWidth: 12, faceUp: game.state.phase != .bidding).frame(width: compact ? 24 : 29, height: compact ? 35 : 43)
                                }
                            }
                        }.padding(.top, 6)
                        Spacer(minLength: 0)
                        opponent(2, compact: compact)
                    }
                    VStack(spacing: 8) {
                        if let pattern = game.state.lastPattern, let player = game.state.lastPlayer {
                            Text("\(DoudizhuGame.names[player]) · \(pattern.announcement)")
                                .font(.subheadline.weight(.semibold)).foregroundStyle(.white)
                                .accessibilityIdentifier("doudizhu.lastPlay")
                            DoudizhuPlayedRow(cards: game.state.lastCards).frame(maxHeight: compact ? 74 : 96)
                                .id(game.state.lastCards.map(\.id)).transition(.scale(scale: 0.85).combined(with: .opacity))
                        } else {
                            Image(systemName: "suit.spade.fill").font(.system(size: compact ? 36 : 52)).foregroundStyle(.white.opacity(0.13))
                            Text(game.state.phase == .bidding ? "最高叫分者成为地主" : "本轮自由出牌").font(.subheadline).foregroundStyle(.white.opacity(0.75))
                        }
                    }.frame(maxWidth: .infinity, maxHeight: .infinity)
                        .animation(.easeOut(duration: 0.2), value: game.state.lastCards.map(\.id))
                }
                .padding(compact ? 12 : 16)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(LinearGradient(colors: [Color(red: 0.15, green: 0.42, blue: 0.35), Color(red: 0.08, green: 0.29, blue: 0.27)], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 24))
                .overlay(RoundedRectangle(cornerRadius: 24).stroke(.white.opacity(0.2), lineWidth: 1).padding(5))
                .overlay { if let effect { DoudizhuPlayEffect(event: effect).id(effect.id) } }
                .clipShape(RoundedRectangle(cornerRadius: 24))

                Text(game.state.message).font(.system(size: compact ? 12 : 13)).foregroundStyle(.secondary)
                    .lineLimit(2).frame(maxWidth: .infinity, minHeight: compact ? 30 : 34, alignment: .leading)
                    .padding(.horizontal, 6).accessibilityIdentifier("doudizhu.message")
                controls
                VStack(spacing: 2) {
                    HStack(spacing: 8) {
                        DoudizhuAvatar(landlord: game.state.landlord.map { $0 == 0 }, player: 0, active: game.state.currentPlayer == 0).frame(width: 34, height: 34).accessibilityIdentifier("doudizhu.avatar.0")
                        VStack(alignment: .leading, spacing: 2) {
                            Text("你的手牌 · \(game.state.hands[0].count) 张").font(.subheadline.bold()).accessibilityIdentifier("doudizhu.handCount")
                            Text(game.state.landlord == nil ? "等待叫分" : game.state.landlord == 0 ? "地主" : "农民").font(.caption2).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text(game.state.phase == .finished ? "本局结束" : game.state.phase == .bidding ? "先叫分，再选牌" : game.selected.isEmpty ? "点击或横滑选牌" : "已选 \(game.selected.count) 张")
                            .font(.caption).foregroundStyle(game.selected.isEmpty ? .secondary : ArcadeStyle.orange)
                            .accessibilityIdentifier("doudizhu.selectionCount")
                    }.padding(.horizontal, 4)
                    DoudizhuHand(cards: game.state.hands[0], selected: $game.selected, enabled: game.state.phase == .playing && !game.paused, compact: compact) {
                        DoudizhuAudio.shared.select(enabled: game.soundsEnabled)
                    }.frame(height: compact ? 128 : 158)
                }
            }.padding(.horizontal, 12).padding(.top, 10)
                .frame(maxWidth: 900).frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(ArcadeStyle.background.ignoresSafeArea())
        .navigationTitle("斗地主").navigationBarTitleDisplayMode(.inline).toolbar(.visible, for: .navigationBar)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button { game.toggleSounds() } label: { Image(systemName: game.soundsEnabled ? "speaker.wave.2" : "speaker.slash") }.accessibilityLabel(game.soundsEnabled ? "关闭音效" : "开启音效").accessibilityIdentifier("doudizhu.sound")
                Button { game.paused.toggle(); game.save() } label: { Image(systemName: game.paused ? "play" : "pause") }.accessibilityLabel(game.paused ? "继续" : "暂停")
                Button { game.paused = true; restart = true } label: { Image(systemName: "arrow.counterclockwise") }.accessibilityLabel("重新发牌")
                Button { game.paused = true; rules = true } label: { Image(systemName: "questionmark.circle") }.accessibilityLabel("斗地主规则")
            }
        }
        .confirmationDialog("重新发牌会替换本局", isPresented: $restart, titleVisibility: .visible) { Button("重新发牌", role: .destructive) { game.newGame() } }
        .sheet(isPresented: $rules) {
            RulesSheet(title: "斗地主怎么玩", rules: ["一副 54 张牌，三人各 17 张，留 3 张底牌。依次叫 0–3 分，最高分者为地主并拿到底牌；地主先出。三家不叫则重新发牌。", "地主独自对抗两名农民。任意一人先出完手牌，其阵营获胜。你可以扮演地主或农民，另外两家由本机 AI 控制。", "牌型包括单张、对子、三张、三带一、三带二、顺子、连对、飞机及带单/带对、四带二、四带两对、炸弹和王炸。顺子、连对、飞机不包含 2 和大小王。", "普通牌必须与上家牌型、张数一致，点数更大。炸弹可压普通牌，王炸最大。两家连续不出，上一位出牌者重新领出。飞机带单可带对子，但翅膀不能与主干同点数。", "手牌从大到小横向叠放。点击选中后抬牌，再次点击取消；横向滑动可批量选择或取消。等待 AI 时也可提前选牌。「重选」清空选择，「提示」选择一组合法牌，再点击「出牌」。", "每种牌型有对应动画与中文报牌，炸弹、飞机、王炸另有专属音效。右上角扬声器按钮可静音，设置保存在本机。炸弹、王炸、春天或反春天使倍数翻倍；地主得失是单个农民的两倍。"])
        }
        .task(id: "\(game.state.actionNumber)-\(game.state.phase.rawValue)-\(game.state.currentPlayer)-\(game.paused)-\(scenePhase == .active)") {
            guard game.state.currentPlayer != 0, !game.paused, scenePhase == .active, game.state.phase != .finished else { return }
            do { try await Task.sleep(for: .milliseconds(1200)) } catch { return }
            if !Task.isCancelled { game.playAI() }
        }
        .task(id: effect?.id) {
            guard let id = effect?.id else { return }
            let duration: Int
            #if DEBUG
            duration = ProcessInfo.processInfo.environment["OFFLINE_GAMES_UI_TEST_EFFECT_PREVIEW"] == "1" ? 5000 : 1150
            #else
            duration = 1150
            #endif
            do { try await Task.sleep(for: .milliseconds(duration)) } catch { return }
            if effect?.id == id { effect = nil }
        }
        .onChange(of: game.lastPlayEvent?.id) { _, _ in
            if let event = game.lastPlayEvent { effect = event; DoudizhuAudio.shared.play(event.pattern, enabled: game.soundsEnabled) }
            else { effect = nil }
        }
        .onChange(of: game.soundsEnabled) { _, value in if !value { DoudizhuAudio.shared.stop() } }
        .onChange(of: game.paused) { _, value in if value { effect = nil; DoudizhuAudio.shared.stop() } }
        .onAppear { game.paused = false }
        .onDisappear { game.paused = true; game.save(); DoudizhuAudio.shared.stop() }
        .onChange(of: scenePhase) { _, phase in if phase != .active { game.paused = true; game.save() } }
        .onChange(of: rules) { _, value in if !value { game.paused = false } }
        .onChange(of: restart) { _, value in if !value { game.paused = false } }
    }
    private func opponent(_ player: Int, compact: Bool) -> some View {
        VStack(spacing: 5) {
            DoudizhuAvatar(landlord: game.state.landlord.map { $0 == player }, player: player, active: game.state.currentPlayer == player)
                .frame(width: compact ? 48 : 62, height: compact ? 48 : 62).accessibilityIdentifier("doudizhu.avatar.\(player)")
            Text(game.state.landlord == nil ? DoudizhuGame.names[player] : game.state.landlord == player ? "地主" : "农民")
                .font(.caption.weight(.semibold)).foregroundStyle(.white)
            Text("\(game.state.hands[player].count) 张").font(.caption2.bold()).foregroundStyle(game.state.hands[player].count <= 2 ? .yellow : .white.opacity(0.75))
        }.frame(width: compact ? 62 : 75)
    }
    @ViewBuilder private var controls: some View {
        if game.paused { action("继续对局", color: ArcadeStyle.orange) { game.paused = false } }
        else if game.state.phase == .bidding {
            HStack(spacing: 8) {
                ForEach(0...3, id: \.self) { value in
                    action(value == 0 ? "不叫" : "\(value) 分", color: value == 3 ? ArcadeStyle.orange : ArcadeStyle.purple) { game.bid(value) }
                        .disabled(game.state.currentPlayer != 0 || (value != 0 && value <= game.state.highestBid)).accessibilityIdentifier("doudizhu.bid.\(value)")
                }
            }
        } else if game.state.phase == .playing {
            HStack(spacing: 8) {
                action("不出", color: .gray) { game.pass() }.disabled(game.state.lastPattern == nil || game.state.currentPlayer != 0).accessibilityIdentifier("doudizhu.pass")
                action("重选", color: ArcadeStyle.green) { game.selected = [] }.disabled(game.selected.isEmpty).accessibilityIdentifier("doudizhu.clear")
                action("提示", color: ArcadeStyle.purple) { game.hint() }.disabled(game.state.currentPlayer != 0).accessibilityIdentifier("doudizhu.hint")
                action("出牌", color: ArcadeStyle.orange) { game.playSelected() }.disabled(game.selected.isEmpty || game.state.currentPlayer != 0).accessibilityIdentifier("doudizhu.play")
            }
        } else { action("再来一局", color: ArcadeStyle.orange) { game.newGame() } }
    }
    private func action(_ title: String, color: Color, _ perform: @escaping () -> Void) -> some View {
        Button(action: perform) {
            Text(title).font(.system(size: 16, weight: .bold, design: .rounded)).lineLimit(1).minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity, minHeight: 44).foregroundStyle(.white)
                .background(color.gradient, in: Capsule()).shadow(color: color.opacity(0.15), radius: 3, y: 2)
        }.buttonStyle(.plain)
    }
}
