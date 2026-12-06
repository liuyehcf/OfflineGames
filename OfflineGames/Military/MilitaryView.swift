import SwiftUI

struct MilitaryView: View {
    @ObservedObject var game: MilitaryGame
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dismiss) private var dismiss
    @State private var showingRules = false
    @State private var showingRestart = false
    @State private var showingLog = false
    @State private var zoom = false
    @State private var showingLayouts = false
    @State private var savingLayout = false
    @State private var layoutTitle = ""
    @State private var showingAnimationSettings = false

    var body: some View {
        GeometryReader { geometry in
            let landscape = geometry.size.width > geometry.size.height
            let side = max(1, landscape ? min(720, geometry.size.height - 52, geometry.size.width * 0.58) : min(geometry.size.width - 16, max(240, min(720, geometry.size.height - 305))))
            VStack(spacing: 8) {
                header
                if landscape {
                    HStack(alignment: .top, spacing: 8) {
                        boardPanel(side: side)
                        ScrollView {
                            VStack(spacing: 8) { heading; statusPanel; controls; logPanel }
                        }.frame(maxWidth: .infinity)
                    }.padding(.horizontal, 8)
                } else {
                    heading
                    boardPanel(side: side)
                    statusPanel
                    controls
                    logPanel
                }
            }.padding(.bottom, 8).frame(maxWidth: 1100).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }.background(QQArmyStyle.table)
            .background(Color(red: 0.64, green: 0.67, blue: 0.47).ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .confirmationDialog("重新布阵会替换当前对局", isPresented: $showingRestart, titleVisibility: .visible) { Button("重新布阵", role: .destructive) { game.newGame() } }
        .sheet(isPresented: $showingRules) {
            RulesSheet(title: "四国军棋怎么玩", rules: [
                "你控制下方橙色部队，与上方绿色 AI 队友组队，对抗左右两方 AI。依次轮流行棋。仅己方棋子的身份可见，AI 按暗棋信息选择走法。",
                "每方 25 枚：司令、军长各 1；师长、旅长、团长、营长各 2；连长、排长、工兵、地雷各 3；炸弹 2、军旗 1。点击两枚己方棋子交换布阵；军旗必须在大本营，地雷在后两排，炸弹不能在第一排。",
                "公路走一步。铁路可沿线走多步，中途不能穿过棋子。四角的弧形铁路连接相邻两家边路，普通棋子也可通过；只有工兵可在直角岔口转弯。行营中的棋子不能被攻击，也不能吃队友的棋子。",
                "司令 > 军长 > 师长 > 旅长 > 团长 > 营长 > 连长 > 排长 > 工兵。同级同归于尽；炸弹与非军旗棋子同归于尽；工兵可排雷，其他棋子碰地雷阵亡。",
                "军旗、地雷及进入大本营的棋子不能移动。司令阵亡时亮旗；夺旗或无棋可走的一方出局。对方两军出局时获胜，连续 300 步无战斗判和棋。返回大厅或切入后台会停止 AI 并保存。"
            ])
        }
        .sheet(isPresented: $showingLog) { RulesSheet(title: "本局战报", rules: game.state.log.isEmpty ? ["尚未发生行棋。"] : game.state.log.map(QQArmyStyle.message)) }
        .sheet(isPresented: $showingLayouts) { ArmyLayoutsView(game: game) }
        .sheet(isPresented: $showingAnimationSettings) {
            NavigationStack {
                VStack(alignment: .leading, spacing: 20) {
                    HStack {
                        Text("每步移动用时").font(.headline)
                        Spacer()
                        Text(String(format: "%.1f 秒", game.moveDuration)).font(.title2.bold()).monospacedDigit().accessibilityIdentifier("military.animationDuration")
                    }
                    Slider(value: Binding(get: { game.moveDuration }, set: { game.setMoveDuration($0) }), in: 0.1...2, step: 0.1)
                        .accessibilityLabel("走棋动画用时").accessibilityValue(String(format: "%.1f 秒", game.moveDuration)).accessibilityIdentifier("military.animationSpeed")
                    HStack { Text("更快 · 0.1 秒"); Spacer(); Text("更慢 · 2 秒") }.font(.caption).foregroundStyle(.secondary)
                    Text("交战后会短暂停留显示结果。设置保存在本机，调整后从下一步生效。").font(.subheadline).foregroundStyle(.secondary)
                    Button("恢复默认 0.5 秒") { game.setMoveDuration(0.5) }
                    Spacer()
                }.padding(24).navigationTitle("走棋动画").navigationBarTitleDisplayMode(.inline)
                    .toolbar { ToolbarItem(placement: .confirmationAction) { Button("完成") { showingAnimationSettings = false } } }
            }.presentationDetents([.medium]).tint(.orange)
        }
        .alert("保存自定义布局", isPresented: $savingLayout) {
            TextField("布局名称", text: $layoutTitle)
            Button("保存") { game.saveLayout(named: layoutTitle) }
            Button("取消", role: .cancel) { }
        } message: { Text("同名布局会更新，下次布阵默认使用保存的布局。") }
        .task(id: "\(game.state.phase.rawValue)-\(game.state.ply)-\(game.state.currentPlayer)-\(game.paused)-\(game.isPresenting)-\(scenePhase == .active)") {
            #if DEBUG
            if ProcessInfo.processInfo.environment["OFFLINE_GAMES_UI_TEST_MILITARY_FREEZE_AI"] == "1" { return }
            #endif
            guard !game.isPresenting, game.state.phase == .playing, game.state.currentPlayer != 0, !game.paused, scenePhase == .active else { return }
            do { try await Task.sleep(for: .milliseconds(350)) } catch { return }
            if !Task.isCancelled { game.playAI() }
        }
        .task(id: game.presentation?.id) {
            guard let presentation = game.presentation else { return }
            do {
                try await Task.sleep(for: .seconds(presentation.duration))
                game.arrivePresentation(presentation.id)
                try await Task.sleep(for: .seconds(MilitaryGame.resultDisplayDuration))
            } catch { return }
            if !Task.isCancelled { game.finishPresentation(presentation.id) }
        }
        .onAppear { game.presentationEnabled = true; game.paused = false }
        .onDisappear { game.presentationEnabled = false; game.finishPresentation(); game.paused = true; game.save() }
        .onChange(of: game.paused) { _, paused in if paused { game.finishPresentation() } }
        .onChange(of: scenePhase) { _, phase in if phase != .active { game.paused = true; game.save() } }
        .onChange(of: showingRules) { _, presented in if !presented { game.paused = false } }
        .onChange(of: showingLog) { _, presented in if !presented { game.paused = false } }
        .onChange(of: showingRestart) { _, presented in if !presented { game.paused = false } }
        .onChange(of: showingAnimationSettings) { _, presented in if !presented { game.paused = false } }
    }
    private var header: some View {
        HStack(spacing: 8) {
            Image(systemName: "flag.fill").foregroundStyle(QQArmyStyle.gold)
            Text("四国军棋").font(.system(size: 15, weight: .bold)).foregroundStyle(.white)
            Spacer()
            Button { game.paused = true; showingAnimationSettings = true } label: { Text("速度").font(.system(size: 11)).foregroundStyle(QQArmyStyle.gold) }.accessibilityIdentifier("military.animationSettings")
            Button { game.paused = true; showingRules = true } label: { Text("帮助").font(.system(size: 11)).foregroundStyle(QQArmyStyle.gold) }
            Button { game.paused = true; showingRestart = true } label: { Text("重开").font(.system(size: 11)).foregroundStyle(QQArmyStyle.gold) }.accessibilityLabel("重新布阵")
            Button { game.paused = true; game.save(); dismiss() } label: { Image(systemName: "xmark").foregroundStyle(.white).font(.system(size: 13)).frame(width: 24, height: 24) }.accessibilityLabel("返回大厅")
        }.padding(.horizontal, 10).padding(.vertical, 7).background(ArmyCamouflage())

    }

    private var heading: some View {
        HStack {
            Text(game.state.phase == .deployment ? "调度棋子" : game.isPresenting ? "第 \(game.presentation!.record.number) 手" : game.state.phase == .finished ? "对局结束" : "第 \(game.state.ply + 1) 手")
                .font(.system(size: 12, weight: .bold)).foregroundStyle(QQArmyStyle.gold)
            Spacer()
            Text("四暗 · 对家组队").font(.system(size: 11)).foregroundStyle(.white.opacity(0.6))
            Button { zoom.toggle() } label: { Text(zoom ? "缩小" : "放大").font(.system(size: 12)).foregroundStyle(QQArmyStyle.gold).padding(.horizontal, 9).padding(.vertical, 5).background(QQArmyStyle.panel) }
                .accessibilityIdentifier("military.zoom")
        }.padding(.horizontal, 8)

    }

    private func boardPanel(side: CGFloat) -> some View {
        ScrollView([.horizontal, .vertical]) {
            MilitaryBoardView(game: game).frame(width: side * (zoom ? 1.7 : 1), height: side * (zoom ? 1.7 : 1))
        }.frame(width: side, height: side).background(QQArmyStyle.table)
            .overlay(Rectangle().stroke(QQArmyStyle.border, lineWidth: 1).allowsHitTesting(false))
            .overlay {
                if game.paused {
                    QQArmyStyle.table.opacity(0.96)
                    VStack(spacing: 12) {
                        Text("对局已暂停").font(.headline).foregroundStyle(.white)
                        ArmyControl(title: "继续对局", prominent: true) { game.paused = false }.frame(width: 130)
                    }
                }
            }

    }

    private var statusPanel: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(game.state.phase == .deployment ? "布阵方案：\(game.layoutName)" : game.isPresenting ? (game.hasArrived ? "本步结果" : "\(QQArmyStyle.names[game.presentation!.record.actor])正在行棋…") : game.state.phase == .finished ? "对局结束" : game.state.currentPlayer == 0 ? "轮到你行棋" : "\(QQArmyStyle.names[game.state.currentPlayer])准备行棋")
                    .font(.system(size: 13, weight: .bold)).foregroundStyle(QQArmyStyle.gold)
                Spacer()
                if let piece = game.selectedPiece, piece.owner == 0 { Text("已选：\(piece.kind.name)").font(.system(size: 12)).foregroundStyle(.white) }
            }
            if let turn = game.isPresenting && !game.hasArrived ? game.presentation?.previousTurn : game.state.lastTurn {
                HStack(spacing: 6) {
                    Image(systemName: turn.outcome.symbol).foregroundStyle(turn.outcome.color)
                    Text("上一手：\(turn.capturedFlag ? "夺取军旗" : turn.outcome.title)").foregroundStyle(turn.outcome.color)
                }.font(.system(size: 13, weight: .bold))
                    .accessibilityElement(children: .combine).accessibilityIdentifier("military.moveResult").accessibilityValue(turn.outcome.rawValue)
                Text("\(QQArmyStyle.names[turn.actor])\(turn.defender.map { " → " + QQArmyStyle.names[$0] } ?? "") · \(turn.outcome.detail)")
                    .font(.system(size: 11)).foregroundStyle(.white.opacity(0.7)).lineLimit(1)
            } else if game.isPresenting {
                Text(String(format: "本步移动 %.1f 秒，抵达后显示结果", game.presentation!.duration)).font(.system(size: 11)).foregroundStyle(.white.opacity(0.7))
            } else {
                Text(QQArmyStyle.message(game.state.message)).font(.system(size: 11)).foregroundStyle(.white.opacity(0.7)).lineLimit(2)
            }
        }.frame(maxWidth: .infinity, minHeight: 48, alignment: .leading).padding(.horizontal, 10).padding(.vertical, 6)
            .background(QQArmyStyle.panel).overlay(Rectangle().stroke(QQArmyStyle.border.opacity(0.6), lineWidth: 0.5).allowsHitTesting(false))
            .padding(.horizontal, 8)

    }

    private var controls: some View {
        HStack(spacing: 7) {
            if game.state.phase == .deployment {
                ArmyControl(title: "布局库") { showingLayouts = true }.accessibilityIdentifier("military.layouts")
                ArmyControl(title: "保存布局") { layoutTitle = ""; savingLayout = true }.accessibilityIdentifier("military.saveLayout")
                ArmyControl(title: "开始对局", prominent: true) { game.begin() }.accessibilityIdentifier("military.start")
            } else if game.state.phase == .finished {
                ArmyControl(title: "再来一局", prominent: true) { game.newGame() }
            } else {
                ArmyControl(title: game.paused ? "继续" : "暂停") { game.paused.toggle(); game.save() }
                ArmyControl(title: "战报") { game.paused = true; showingLog = true }
                ArmyControl(title: "重新布阵") { game.paused = true; showingRestart = true }
            }
        }.padding(.horizontal, 8)

    }

    private var logPanel: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("战况记录").font(.system(size: 11, weight: .bold)).foregroundStyle(QQArmyStyle.gold)
            if game.state.log.isEmpty {
                Text("点击两枚己方棋子交换位置。军旗放大本营，地雷放后两排，炸弹不能放在第一排。")
                    .font(.system(size: 11)).foregroundStyle(.white.opacity(0.55)).lineLimit(3)
            } else {
                ForEach(Array(game.state.log.prefix(3).enumerated()), id: \.offset) { _, event in
                    Text(QQArmyStyle.message(event)).font(.system(size: 11)).foregroundStyle(.white.opacity(0.65)).lineLimit(1)
                }
            }
            Spacer(minLength: 0)
        }.padding(8).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).background(QQArmyStyle.panel.opacity(0.5)).padding(.horizontal, 8)
    }

}
