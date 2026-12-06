import SwiftUI
import SceneKit
import Testing
@testable import OfflineGames

private final class RunFrameProbe:NSObject,SCNSceneRendererDelegate,@unchecked Sendable {
    private let lock=NSLock()
    private var stamps:[Double]=[]
    func renderer(_ renderer:SCNSceneRenderer,didRenderScene scene:SCNScene,atTime time:TimeInterval) {
        lock.lock();stamps.append(CACurrentMediaTime());lock.unlock()
    }
    func readings()->[Double] { lock.lock();defer{ lock.unlock() };return stamps }
}

@MainActor struct RunSurfaceTests {
    @Test func measureVisibleSurfaceAndItsRenderTarget() async throws {
        let scene=try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window=UIWindow(windowScene:scene), game=TempleRunGame(defaults:UserDefaults(suiteName:"Surface.\(UUID())")!)
        game.start(seed:19);game.state.power = .boost;game.state.powerTime=120
        window.windowLevel = .normal+1;window.rootViewController=UIHostingController(rootView:TempleRunSceneView(game:game).ignoresSafeArea());window.isHidden=false
        defer { window.isHidden=true;window.rootViewController=nil }
        try await Task.sleep(for:.seconds(1))
        func surface(_ v:UIView)->SCNView? { if let v=v as? SCNView { return v };for child in v.subviews { if let found=surface(child) { return found } };return nil }
        let view=try #require(surface(window)),probe=RunFrameProbe();view.delegate=probe
        try await Task.sleep(for:.seconds(10))
        let scale=view.contentScaleFactor,aa=view.antialiasingMode,stamps=probe.readings(),viewport=view.bounds.size
        #expect(stamps.count>40);#expect(game.state.distance>100)
        let intervals=zip(stamps.dropFirst(),stamps).map { ($0.0-$0.1)*1000 }.sorted()
        guard !intervals.isEmpty else { return }
        print(String(format:"RUN_PRESENT intervals=%d p50=%.2f p95=%.2f p99=%.2f over25ms=%d scale=%.2f AA=%d native=%.2f",intervals.count,intervals[intervals.count/2],intervals[intervals.count*95/100],intervals[intervals.count*99/100],intervals.filter { $0>25 }.count,scale,aa.rawValue,scene.screen.scale))
        view.delegate=nil;game.pause();window.isHidden=true;window.rootViewController=nil
        // Same point viewport, actual view's pixel density and MSAA, deterministic
        // camera samples. Includes the cost of drawing the 3D scene and readback.
        let course=TempleRunGame(defaults:UserDefaults(suiteName:"Pixels.\(UUID())")!);course.start(seed:19);course.state.power = .boost;course.state.powerTime=120
        let world=TempleWorld(),renderer=SCNRenderer(device:nil,options:nil);renderer.scene=world.scene;renderer.pointOfView=world.camera
        let pixels=CGSize(width:(viewport.width*scale).rounded(),height:(viewport.height*scale).rounded());var times:[Double]=[]
        for i in 0..<100 {
            course.tick(0.1);world.update(course,time:Double(i)/10);let start=CACurrentMediaTime()
            autoreleasepool { _=renderer.snapshot(atTime:Double(i)/10,with:pixels,antialiasingMode:aa) }
            if i>=12 { times.append((CACurrentMediaTime()-start)*1000) }
        }
        times.sort();print(String(format:"RUN_DEVICE_DRAW %dx%d median=%.2f p95=%.2f max=%.2f",Int(pixels.width),Int(pixels.height),times[times.count/2],times[times.count*95/100],times.last!))
    }
}
