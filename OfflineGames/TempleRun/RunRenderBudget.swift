import UIKit
import SceneKit

// Only the 3D drawable is scaled. HUD, touch coordinates and Core Motion stay
// in native points. Separate overload/recovery windows avoid resizing per hitch.
struct RunRenderBudget {
    private(set) var scale: CGFloat
    private let maximum: CGFloat
    private let minimum: CGFloat
    private var seconds = 0.0, lateSeconds = 0.0
    private var busyWindows = 0, quietWindows = 0
    init(native: CGFloat) {
        maximum = min(native,2.0); minimum = min(native,1.5); scale = maximum
    }
    mutating func sample(_ dt: Double, fps: Int) -> CGFloat? {
        guard dt > 0, dt < 0.2 else { return nil }
        seconds += dt
        if dt > 1.45/Double(fps) { lateSeconds += dt }
        guard seconds >= 1 else { return nil }
        let ratio = lateSeconds/seconds; seconds = 0; lateSeconds = 0
        busyWindows = ratio > 0.20 ? busyWindows+1 : 0
        quietWindows = ratio < 0.04 ? quietWindows+1 : 0
        let old = scale
        if busyWindows >= 2 { scale=max(minimum,scale-0.25);busyWindows=0 }
        if quietWindows >= 8 { scale=min(maximum,scale+0.25);quietWindows=0 }
        return old == scale ? nil : scale
    }
    static func simulationDelta(_ elapsed: Double) -> Double { min(max(0,elapsed),1.0/20) }
}

final class RunSurface: SCNView {
    private var budget: RunRenderBudget?
    override func didMoveToWindow() {
        super.didMoveToWindow()
        guard let screen = window?.windowScene?.screen else { return }
        budget = RunRenderBudget(native:screen.scale); applyScale()
    }
    override func layoutSubviews() { applyScale(); super.layoutSubviews() }
    func observeFrame(_ seconds:Double) {
        if budget?.sample(seconds,fps:preferredFramesPerSecond) != nil { applyScale();setNeedsLayout() }
    }
    private func applyScale() {
        if let scale=budget?.scale,abs(contentScaleFactor-scale)>0.01 { contentScaleFactor=scale }
    }
}
