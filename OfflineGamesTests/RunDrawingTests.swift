import Foundation
import SceneKit
import Testing
@testable import OfflineGames

@MainActor
struct RunDrawingTests {
    // Same camera, distance samples, pixel count and MSAA for both versions.
    // Snapshot waits for the rendered image; this includes readback, not just tick().
    @Test func populatedSceneDrawsAlongSeededCourse() {
        let game = TempleRunGame(defaults: UserDefaults(suiteName:"RunnerDraw.\(UUID())")!)
        game.start(seed:19); game.state.power = .boost; game.state.powerTime = 120
        let world = TempleWorld(), renderer = SCNRenderer(device:nil,options:nil)
        renderer.scene = world.scene; renderer.pointOfView = world.camera
        var times:[Double] = [], draws:[Int] = []
        for frame in 0..<108 {
            game.tick(0.1); world.update(game,time:Double(frame)/10)
            let t = ProcessInfo.processInfo.systemUptime
            autoreleasepool { _ = renderer.snapshot(atTime:Double(frame)/10,with:CGSize(width:540,height:960),antialiasingMode:.multisampling4X) }
            let ms = (ProcessInfo.processInfo.systemUptime-t)*1000
            if frame>=12 {
                times.append(ms)
                draws.append(renderer.nodesInsideFrustum(of:world.camera).compactMap { $0.geometry?.elementCount }.reduce(0,+))
            }
        }
        times.sort(); draws.sort()
        print(String(format:"RUN_DRAW_540x960_4X_MS median %.2f p95 %.2f max %.2f visibleElementsMedian %d",times[times.count/2],times[Int(Double(times.count)*0.95)],times.last!,draws[draws.count/2]))
        #expect(draws[draws.count/2]>0); #expect(game.state.phase == .running)
    }
}
