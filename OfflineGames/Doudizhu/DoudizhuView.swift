import SwiftUI

struct DoudizhuView: View {
    @ObservedObject var game: DoudizhuGame
    @Environment(\.scenePhase) private var scenePhase
    @State private var rules = false
    @State private var restart = false
    @State private var effect: DoudizhuPlayEvent?

    var body: some View {
        GeometryReader { geometry in
            let landscape = geometry.size.width > geometry.size.height
            let compact = geometry.size.height < 650
            VStack(spacing: landscape ? 5 : compact ? 9 : 13) {
                HStack(spacing: 8) {
                    Label(game.state.landlord == nil ? "叫分中" : "底分 \(game.state.highestBid)", systemImage: "suit.spade.fill")
                    Spacer(minLength: 0)
                    Label("逆时针 · 你 → 右家 → 左家", systemImage: "arrow.counterclockwise")
                        .font(.system(size: 11, weight: .semibold)).accessibilityIdentifier("doudizhu.direction")
                    Spacer(minLength: 0)
                    Text("×\(game.state.multiplier)").fontWeight(.bold)
                    Label("\(game.points)", systemImage: "trophy.fill")
                }.font(.caption).foregroundStyle(ArcadeStyle.ink).padding(.horizontal, 4)
                table(landscape: landscape, compact: compact)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                if landscape {
                    HStack(alignment: .bottom, spacing: 12) {
                        hand(compact: true, landscape: true)
                        controls(landscape: true).frame(width: 170).padding(.bottom, 8)
                    }
                } else {
                    message
                    controls(landscape: false)
                    hand(compact: compact, landscape: false)
                }
            }.padding(.horizontal, 12).padding(.top, landscape ? 4 : 10)
                .frame(maxWidth: 1000).frame(maxWidth: .infinity, maxHeight: .infinity)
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
            RulesSheet(title: "斗地主怎么玩", rules: ["按逆时针轮流操作：你 → 右家 → 左家 → 你。各家旁边保留最近一次出牌、叫分或「不出」，高亮头像表示当前轮次。电脑每步等待 2.5 秒。一副 54 张牌，三人各 17 张，留 3 张底牌。依次叫 0–3 分，最高分者为地主并拿到底牌；地主先出。三家不叫则重新发牌。", "地主独自对抗两名农民。任意一人先出完手牌，其阵营获胜。你可以扮演地主或农民，另外两家由本机 AI 控制。", "牌型包括单张、对子、三张、三带一、三带二、顺子、连对、飞机及带单/带对、四带二、四带两对、炸弹和王炸。顺子、连对、飞机不包含 2 和大小王。", "普通牌必须与上家牌型、张数一致，点数更大。炸弹可压普通牌，王炸最大。两家连续不出，上一位出牌者重新领出。飞机带单可带对子，但翅膀不能与主干同点数。", "手牌从大到小横向叠放。点击选中后抬牌，再次点击取消；横向滑动可批量选择或取消。等待 AI 时也可提前选牌。「重选」清空选择，「提示」选择一组合法牌，再点击「出牌」。", "每种牌型有对应动画与中文报牌，炸弹、飞机、王炸另有专属音效。右上角扬声器按钮可静音，设置保存在本机。炸弹、王炸、春天或反春天使倍数翻倍；地主得失是单个农民的两倍。"])
        }
        .task(id: "\(game.state.actionNumber)-\(game.state.phase.rawValue)-\(game.state.currentPlayer)-\(game.paused)-\(scenePhase == .active)") {
            guard game.state.currentPlayer != 0, !game.paused, scenePhase == .active, game.state.phase != .finished else { return }
            do { try await Task.sleep(for: .seconds(DoudizhuGame.aiDelay)) } catch { return }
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
    private var message: some View {
        Text(game.state.message).font(.system(size: 12)).foregroundStyle(.secondary)
            .lineLimit(2).frame(maxWidth: .infinity, minHeight: 28, alignment: .leading)
            .padding(.horizontal, 6).accessibilityIdentifier("doudizhu.message")
    }
    private var turnLabel: String {
        if game.paused { return "对局已暂停" }
        if game.state.phase == .finished { return game.state.message }
        return "轮到\(DoudizhuGame.names[game.state.currentPlayer])\(game.state.phase == .bidding ? "叫分" : "出牌")"
    }
    private func table(landscape: Bool, compact: Bool) -> some View {
        VStack(spacing: landscape ? 4 : 8) {
            Text(turnLabel).font(.system(size: 12, weight: .bold)).foregroundStyle(.yellow)
                .accessibilityIdentifier("doudizhu.turn")
            if landscape {
                HStack(spacing: 6) {
                    opponent(2, compact: true)
                    seatAction(2, rowHeight: 48)
                    VStack(spacing: 4) {
                        bottomCards(compact: true)
                        seatAction(0, rowHeight: 45)
                    }.frame(maxWidth: .infinity)
                    seatAction(1, rowHeight: 48)
                    opponent(1, compact: true)
                }.frame(maxHeight: .infinity)
            } else {
                HStack(alignment: .top, spacing: 10) {
                    opponent(2, compact: compact)
                    Spacer(minLength: 0)
                    bottomCards(compact: compact)
                    Spacer(minLength: 0)
                    opponent(1, compact: compact)
                }
                HStack(alignment: .top, spacing: 12) {
                    seatAction(2, rowHeight: compact ? 58 : 74)
                    seatAction(1, rowHeight: compact ? 58 : 74)
                }
                seatAction(0, rowHeight: compact ? 58 : 78)
                Spacer(minLength: 0)
            }
        }.padding(landscape ? 8 : 12)
            .background(LinearGradient(colors: [Color(red: 0.15, green: 0.42, blue: 0.35), Color(red: 0.08, green: 0.29, blue: 0.27)], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 20))
            .overlay(RoundedRectangle(cornerRadius: 20).stroke(.white.opacity(0.2), lineWidth: 1).padding(4).allowsHitTesting(false))
            .overlay { if let effect { DoudizhuPlayEffect(event: effect).id(effect.id).allowsHitTesting(false) } }
            .clipShape(RoundedRectangle(cornerRadius: 20))
    }
    private func bottomCards(compact: Bool) -> some View {
        VStack(spacing: 3) {
            Text("底牌").font(.caption2).foregroundStyle(.white.opacity(0.7))
            HStack(spacing: 4) {
                ForEach(game.state.bottom) { card in
                    DoudizhuCardFace(card: card, cornerWidth: 12, faceUp: game.state.phase != .bidding)
                        .frame(width: compact ? 22 : 29, height: compact ? 32 : 43)
                }
            }
        }
    }
    private func seatAction(_ player: Int, rowHeight: CGFloat) -> some View {
        let action = game.action(for: player)
        return VStack(spacing: 4) {
            Text(player == 0 ? "你" : player == 1 ? "右家" : "左家")
                .font(.system(size: 10)).foregroundStyle(.white.opacity(0.65))
            if let action {
                if action.kind == .play {
                    Text(action.title).font(.system(size: 11, weight: .semibold)).foregroundStyle(.white)
                    DoudizhuPlayedRow(cards: action.cards).frame(height: rowHeight)
                } else {
                    Text(action.title).font(.system(size: action.kind == .pass ? 22 : 16, weight: .bold))
                        .foregroundStyle(action.kind == .pass ? Color.yellow : Color.white)
                        .frame(height: rowHeight + 17)
                }
            } else {
                Text(game.state.currentPlayer == player ? "正在思考…" : "等待操作")
                    .font(.caption).foregroundStyle(.white.opacity(0.55)).frame(height: rowHeight + 17)
            }
        }.frame(maxWidth: .infinity)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(DoudizhuGame.names[player])：\(action?.title ?? "等待操作")\(action?.cards.map(\.name).joined(separator: "，") ?? "")")
            .accessibilityValue(action?.kind.rawValue ?? "waiting")
            .accessibilityIdentifier("doudizhu.action.\(player)")
    }
    private func hand(compact: Bool, landscape: Bool) -> some View {
        VStack(spacing: 2) {
            HStack(spacing: 8) {
                DoudizhuAvatar(landlord: game.state.landlord.map { $0 == 0 }, player: 0, active: game.state.currentPlayer == 0)
                    .frame(width: landscape ? 24 : 34, height: landscape ? 24 : 34).accessibilityIdentifier("doudizhu.avatar.0")
                Text("你的手牌 · \(game.state.hands[0].count) 张").font(.subheadline.bold()).accessibilityIdentifier("doudizhu.handCount")
                Text(game.state.landlord == nil ? "等待叫分" : game.state.landlord == 0 ? "地主" : "农民").font(.caption2).foregroundStyle(.secondary)
                Spacer(minLength: 0)
                Text(game.state.phase == .finished ? "本局结束" : game.state.phase == .bidding ? "先叫分" : game.selected.isEmpty ? "点击或横滑选牌" : "已选 \(game.selected.count) 张")
                    .font(.caption2).foregroundStyle(game.selected.isEmpty ? .secondary : ArcadeStyle.orange)
                    .accessibilityIdentifier("doudizhu.selectionCount")
            }.padding(.horizontal, 4)
            DoudizhuHand(cards: game.state.hands[0], selected: $game.selected, enabled: game.state.phase == .playing && !game.paused, compact: compact, short: landscape) {
                DoudizhuAudio.shared.select(enabled: game.soundsEnabled)
            }.frame(height: landscape ? 104 : compact ? 128 : 158)
        }
    }
    private func opponent(_ player: Int, compact: Bool) -> some View {
        VStack(spacing: 3) {
            DoudizhuAvatar(landlord: game.state.landlord.map { $0 == player }, player: player, active: game.state.currentPlayer == player)
                .frame(width: compact ? 40 : 58, height: compact ? 40 : 58).accessibilityIdentifier("doudizhu.avatar.\(player)")
            Text("\(player == 1 ? "右家" : "左家") · \(game.state.landlord == nil ? "AI" : game.state.landlord == player ? "地主" : "农民")")
                .font(.system(size: 10, weight: .semibold)).foregroundStyle(.white)
            Text("\(game.state.hands[player].count) 张").font(.caption2.bold()).foregroundStyle(game.state.hands[player].count <= 2 ? .yellow : .white.opacity(0.75))
        }.frame(width: compact ? 56 : 75)
    }
    @ViewBuilder private func controls(landscape: Bool) -> some View {
        if game.paused { action("继续对局", color: ArcadeStyle.orange, landscape: landscape) { game.paused = false } }
        else if game.state.phase == .bidding {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: landscape ? 2 : 4), spacing: 8) {
                ForEach(0...3, id: \.self) { value in
                    action(value == 0 ? "不叫" : "\(value) 分", color: value == 3 ? ArcadeStyle.orange : ArcadeStyle.purple, landscape: landscape) { game.bid(value) }
                        .disabled(game.state.currentPlayer != 0 || (value != 0 && value <= game.state.highestBid)).accessibilityIdentifier("doudizhu.bid.\(value)")
                }
            }
        } else if game.state.phase == .playing {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: landscape ? 2 : 4), spacing: 8) {
                action("不出", color: .gray, landscape: landscape) { game.pass() }.disabled(game.state.lastPattern == nil || game.state.currentPlayer != 0).accessibilityIdentifier("doudizhu.pass")
                action("重选", color: ArcadeStyle.green, landscape: landscape) { game.selected = [] }.disabled(game.selected.isEmpty).accessibilityIdentifier("doudizhu.clear")
                action("提示", color: ArcadeStyle.purple, landscape: landscape) { game.hint() }.disabled(game.state.currentPlayer != 0).accessibilityIdentifier("doudizhu.hint")
                action("出牌", color: ArcadeStyle.orange, landscape: landscape) { game.playSelected() }.disabled(game.selected.isEmpty || game.state.currentPlayer != 0).accessibilityIdentifier("doudizhu.play")
            }
        } else { action("再来一局", color: ArcadeStyle.orange, landscape: landscape) { game.newGame() } }
    }
    private func action(_ title: String, color: Color, landscape: Bool, _ perform: @escaping () -> Void) -> some View {
        Button(action: perform) {
            Text(title).font(.system(size: landscape ? 14 : 16, weight: .bold, design: .rounded)).lineLimit(1).minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity, minHeight: landscape ? 36 : 44).foregroundStyle(.white)
                .background(color.gradient, in: Capsule()).shadow(color: color.opacity(0.15), radius: 3, y: 2)
        }.buttonStyle(.plain)
    }
}
