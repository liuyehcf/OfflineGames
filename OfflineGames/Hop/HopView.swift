import SwiftUI
import AVFoundation

struct HopView: View {
    @ObservedObject var game: HopGame
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss
    @StateObject private var audio = GameCueBank<HopCue>(prefix:"hop_")
    @AppStorage("hop.sound") private var sound = true
    @State private var rules = false
    @State private var restart = false
    @GestureState private var touching = false
    private var now: Double { ProcessInfo.processInfo.systemUptime }
    private var resting: Bool { scenePhase == .active && !rules && !restart && !game.state.over && game.chargeStart == nil && game.flight == nil }

    var body: some View {
        ZStack {
            TimelineView(.animation(minimumInterval:1/60,paused:game.chargeStart == nil && game.flight == nil && game.arrival == nil)) { _ in
                let time = now
                let stage=HopStage(state:game.state,flight:game.flight,arrival:game.arrival,chargeStart:game.chargeStart,reduced:reduceMotion)
                Canvas { ctx,size in stage.draw(ctx,size:size,time:time) }
            }.ignoresSafeArea().contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance:0).updating($touching) { _,down,_ in down = true }
                    .onChanged { _ in beginCharge() }.onEnded { _ in lift() })
                .onChange(of:touching) { _,down in if !down && game.chargeStart != nil { interrupt() } }
                .accessibilityElement(children:.ignore).accessibilityLabel("跳台，按住蓄力后松手").accessibilityIdentifier("hop.stage")
                .accessibilityAction { if game.chargeStart != nil { lift() } else { beginCharge() } }
            VStack {
                HStack(alignment:.center) {
                    Text("\(game.state.score)").font(.system(size:39,weight:.heavy,design:.monospaced)).monospacedDigit().accessibilityIdentifier("hop.score")
                    Spacer()
                    HStack(spacing:0) {
                        Button { sound.toggle();if !sound { audio.stop() } } label: { Image(systemName:sound ? "speaker.wave.2" : "speaker.slash").frame(width:44,height:40) }
                            .accessibilityLabel(sound ? "关闭音效" : "开启音效").accessibilityIdentifier("hop.sound")
                        Menu {
                            Button("玩法说明") { interrupt(); rules=true };Button("重新开始") { interrupt(); restart=true }
                            Button("返回大厅") { interrupt();dismiss() }
                        } label: { Image(systemName:"ellipsis").frame(width:44,height:40) }.accessibilityLabel("游戏菜单")
                    }.background(.white.opacity(0.55),in:Capsule())
                }
                Spacer()
                if !game.state.over { Text(game.state.jumps==0 ? "按住蓄力，松手起跳" : game.message).font(.footnote.weight(.semibold)).opacity(0.65).allowsHitTesting(false) }
            }.foregroundStyle(Color(red:0.28,green:0.26,blue:0.29)).padding(.horizontal,22).padding(.vertical,9)
            if game.state.over {
                VStack(spacing:14) { Text("这次跳了 \(game.state.jumps) 个平台").font(.headline); Text("\(game.state.score) 分").font(.largeTitle.bold()); Text("最高 \(game.state.best) 分").font(.caption); Button("再跳一次") { game.restart() }.buttonStyle(.borderedProminent).accessibilityIdentifier("hop.retry") }
                    .padding(26).background(.regularMaterial,in:RoundedRectangle(cornerRadius:20))
            }
        }.toolbar(.hidden,for:.navigationBar)
        .onAppear { if sound { audio.prepare() } }
        .sheet(isPresented:$rules) { RulesSheet(title:"跳一跳",rules:["按住跳台画面蓄力，松手起跳。按得越久跳得越远；落在原平台不计分，落空则结束。", "跳到下一块得 1 分。连续跳中中心依次得 2、4、6 分，单跳最高 32 分。", "遇到井盖、魔方、便利店或唱片，站稳后稍等两秒会有额外奖励。每座平台只能领一次。", "中途退出或切到后台会回到最近一次站稳的位置。"] ) }
        .confirmationDialog("重新开始本局？最高分将保留。",isPresented:$restart) { Button("重新开始",role:.destructive) { game.restart() } }
        .task(id:game.flight?.start) {
            guard let f = game.flight else { return }
            do { try await Task.sleep(for:.seconds(max(0,f.duration-(now-f.start)))) } catch { return }
            guard game.flight == f else { return }; game.land(f)
            audio.play(f.landing == .miss ? .fall : f.landing == .next && game.state.streak>0 ? .center : .land,enabled:sound)
        }
        .task(id:game.arrival?.time) {
            guard let a=game.arrival else { return }
            do { try await Task.sleep(for:.seconds(HopArrival.duration)) } catch { return }; game.finishArrival(a)
        }
        .task(id:"\(game.current.id)-\(resting)") {
            guard resting, game.current.kind.bonus>0, !game.state.bonusClaimed else { return }
            let id = game.current.id
            do { try await Task.sleep(for:.seconds(2)) } catch { return }; let prior=game.state.score; game.claimBonus(on:id)
            if game.state.score>prior { audio.play(.bonus,enabled:sound) }
        }
        .onChange(of:scenePhase) { _,phase in if phase != .active { interrupt() } }
        .onReceive(NotificationCenter.default.publisher(for:AVAudioSession.interruptionNotification)) { note in
            if (note.userInfo?[AVAudioSessionInterruptionTypeKey] as? NSNumber)?.uintValue == AVAudioSession.InterruptionType.began.rawValue { interrupt() }
        }
        .onDisappear { interrupt() }
    }
    private func beginCharge() {
        if !rules && !restart && scenePhase == .active && game.press(at:now) { audio.play(.charge,enabled:sound) }
    }
    private func lift() {
        guard game.chargeStart != nil else { return }
        audio.stop();game.release(at:now);audio.play(.lift,enabled:sound)
    }
    private func interrupt() { audio.stop();game.interrupt() }
}
