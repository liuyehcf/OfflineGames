import Foundation
import Testing
@testable import OfflineGames

@MainActor
struct RunnerFrameTests {
    @Test func populatedCourseCrossingsAndAlternateExits() {
        let defaults = UserDefaults(suiteName: "RunnerFrameTests.\(UUID())")!
        let game = TempleRunGame(defaults: defaults)
        game.start(seed: 19)
        game.state.power = .boost; game.state.powerTime = 3600
        let world = TempleWorld(); world.update(game, time: 0)
        var all: [Double] = [], detours: [Double] = [], checkpoints: [Double] = []
        for frame in 1...3600 {
            let start = ProcessInfo.processInfo.systemUptime
            let detour = game.segment.junction == true && game.turnDistance < 7 && game.state.turnIntent == nil
            if detour { game.swipe(game.segment.turn == .left ? .right : .left) }
            game.tick(1.0/60); world.update(game, time: Double(frame)/60)
            let ms = (ProcessInfo.processInfo.systemUptime-start)*1000
            all.append(ms)
            if detour { detours.append(ms) }
            if frame % 300 == 0 || frame % 300 == 1 { checkpoints.append(ms) }
        }
        all.sort()
        print(String(format: "RUNNER_CPU_MS p95 %.2f p99 %.2f max %.2f worst_detour %.2f checkpoint_near_5s %.2f", all[3420], all[3564], all.last!, detours.max() ?? 0, checkpoints.max() ?? 0))
        #expect(!detours.isEmpty); #expect(game.state.distance > 1500); #expect(game.state.phase == .running)
    }
}
