import Testing
import AVFoundation
@testable import OfflineGames

@Suite(.serialized) @MainActor
struct ArcadeFeelTests {
    private func runner(_ kind:RunHazardKind, lane:Int=0, distance:Double) -> TempleRunGame {
        let game=TempleRunGame(defaults:UserDefaults(suiteName:"Feel.\(UUID())")!);game.start(seed:41)
        game.state.distance=distance;game.state.hazards=[.init(id:901,kind:kind,distance:20,lane:lane)];game.state.coins=[];game.state.pickups=[]
        return game
    }
    @Test func slidingPastTheActualCrossbarCannotCauseALateHit() {
        let clear=runner(.gate,distance:18.5);clear.slide();clear.state.actionTime=0.63
        clear.tick(0.24);#expect(clear.state.distance>21);#expect(clear.state.phase == .running)
        let clipped=runner(.gate,distance:18.48);clipped.slide();clipped.state.actionTime=0.648
        clipped.tick(0.08);#expect(clipped.state.phase == .running)
        let standing=runner(.gate,distance:18.5);standing.tick(0.08);#expect(standing.state.phase == .dead);#expect(standing.state.distance<19)
        let expired=runner(.gate,distance:18.5);expired.state.elapsed=3;expired.state.slideEndedAt=2.8;expired.tick(0.08);#expect(expired.state.phase == .dead)
    }
    @Test func gapEdgesGiveFootSupportButRunningThroughTheMiddleStillFalls() {
        let landing=runner(.gap,distance:21.45);landing.jump();landing.state.actionTime=0.69
        landing.tick(0.18);#expect(landing.state.phase == .running)
        let takeoff=runner(.gap,distance:18.4);takeoff.tick(0.025);takeoff.jump();takeoff.tick(0.25);takeoff.tick(0.2);#expect(takeoff.state.phase == .running)
        for elapsed in [0.0,300.0] { let fall=runner(.gap,distance:17.9);fall.state.elapsed=elapsed;fall.tick(0.25);#expect(fall.state.phase == .dead) }
    }
    @Test func aBriefEdgeCorrectionIsSafeButNotRunningOnAir() {
        for lane in [-1,1] {
            let saved=runner(.brokenPath,lane:lane,distance:17.32);saved.steer(-0.8*Double(lane));saved.tick(0.2);#expect(saved.state.phase == .running)
            let miss=runner(.brokenPath,lane:lane,distance:20);miss.steer(Double(lane)*0.8);miss.tick(0.18);#expect(miss.state.phase == .dead)
        }
        let legacy=runner(.brokenPath,lane:0,distance:23.1);legacy.tick(0.18);#expect(legacy.state.phase == .running)
        #expect(legacy.state.hazards[0].tileEnd == 23);#expect(legacy.state.hazards[0].tileCount == 1)
    }
    @Test func lowButClearJumpAndApproachCorrectionsAreNotFatal() {
        let low=runner(.largeRoot,distance:19.71);low.jump();low.state.actionTime=0.08;low.tick(0.06);#expect(low.state.phase == .running)
        let hit=runner(.largeRoot,distance:19.71);hit.tick(0.06);#expect(hit.state.phase == .dead)
        let turn=runner(.fire,distance:24);let correct=turn.segment.turn, opposite:RunTurn=correct == .left ? .right : .left
        turn.state.distance=turn.segment.end-6;turn.swipe(opposite);#expect(turn.state.phase == .running);turn.swipe(correct);turn.tick(0.25);turn.tick(0.25);#expect(turn.state.turnsMade == 1)
        let auto=runner(.gate,distance:28);auto.apply(.boost);auto.state.distance=auto.segment.end-0.5;auto.swipe(auto.segment.turn == .left ? .right : .left);auto.tick(0.12);#expect(auto.state.phase == .running)
    }
    @Test func aCorrectSwipeOnTheFirstVisibleApproachPromptIsNotLostAsALaneChange() {
        for tilt in [false,true] {
            let g=runner(.smallRoot,distance:0);g.preferTilt=tilt
            let end=g.segment.end, direction=g.segment.turn
            g.state.distance=end-g.turnPreviewDistance+0.05; g.swipe(direction)
            #expect(g.state.turnIntent == direction);#expect(g.state.targetLateral == 0);#expect(g.state.trips == 0)
            for _ in 0..<90 { g.tick(1.0/60) }
            #expect(g.state.phase == .running && g.state.distance>end && g.state.turnsMade==1)
        }
    }
    @Test func renderBudgetIgnoresOneHitchAndRecoversOnlyAfterSustainedHeadroom() {
        var budget=RunRenderBudget(native:3);#expect(budget.scale == 2)
        _=budget.sample(0.6,fps:60);#expect(budget.scale == 2)
        for _ in 0..<160 { _=budget.sample(1.0/30,fps:60) };#expect(budget.scale == 1.5)
        for _ in 0..<300 { _=budget.sample(1.0/60,fps:60) };#expect(budget.scale == 1.5)
        for _ in 0..<750 { _=budget.sample(1.0/60,fps:60) };#expect(budget.scale == 2)
        #expect(RunRenderBudget.simulationDelta(0.25) == 0.05);#expect(RunRenderBudget.simulationDelta(1.0/30)==1.0/30)
    }
    @Test func offlineChargeContainsDistinctRisingBeatsAndCanBeStopped() throws {
        for cue in HopCue.allCases {
            let url=try #require(Bundle.main.url(forResource:"hop_"+cue.rawValue,withExtension:"wav"));let f=try AVAudioFile(forReading:url);#expect(f.length>1000)
            guard cue == .charge else { continue }
            let buffer=try #require(AVAudioPCMBuffer(pcmFormat:f.processingFormat,frameCapacity:AVAudioFrameCount(f.length)));try f.read(into:buffer)
            let samples=try #require(buffer.floatChannelData)[0], rate=f.processingFormat.sampleRate
            func rms(_ t:Double)->Double { let i=Int(t*rate);return sqrt((0..<160).reduce(0.0){ $0+pow(Double(samples[i+$1]),2) }/160) }
            func crossings(_ t:Double)->Int { let i=Int(t*rate);return (1..<Int(0.035*rate)).filter { samples[i+$0-1]<=0 && samples[i+$0]>0 }.count }
            for i in 0..<10 { let t=Double(i)*0.112;#expect(rms(t+0.018)>rms(t+0.103)*2) }
            #expect(crossings(0.91)>crossings(0.015)*2)
        }
        let bank=GameCueBank<HopCue>(prefix:"hop_");bank.play(.charge,enabled:true);#expect(bank.active == .charge);bank.stop();#expect(bank.active == nil);bank.play(.charge,enabled:false);#expect(bank.active == nil)
    }
}
