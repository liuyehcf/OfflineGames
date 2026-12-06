import SwiftUI
import UIKit

struct RunSwipeInput: UIViewRepresentable {
    var action: (String)->Void
    func makeUIView(context:Context)->RunSwipeView { RunSwipeView() }
    func updateUIView(_ view:RunSwipeView,context:Context) { view.action=action }
    func sizeThatFits(_ proposal:ProposedViewSize,uiView:RunSwipeView,context:Context)->CGSize? { CGSize(width:proposal.width ?? 0,height:proposal.height ?? 0) }
}
struct RunSwipeTracker {
    var start=CGPoint.zero
    var dispatched=false
    mutating func move(to point:CGPoint,width:CGFloat)->String? {
        guard !dispatched else { return nil }
        let dx=point.x-start.x,dy=point.y-start.y,threshold=max(26,min(42,width*0.085))
        guard max(abs(dx),abs(dy))>=threshold else { return nil }
        dispatched=true
        return abs(dx)>abs(dy) ? dx<0 ? "left" : "right" : dy<0 ? "jump" : "slide"
    }
}
final class RunSwipeView:UIView {
    var action:((String)->Void)?
    private var tracker=RunSwipeTracker()
    override init(frame:CGRect) { super.init(frame:frame);backgroundColor = .clear;isAccessibilityElement=false;isMultipleTouchEnabled=false }
    required init?(coder:NSCoder) { fatalError() }
    override func touchesBegan(_ touches:Set<UITouch>,with event:UIEvent?) {
        guard let touch=touches.first else { return };tracker=RunSwipeTracker(start:touch.location(in:self))
    }
    override func touchesMoved(_ touches:Set<UITouch>,with event:UIEvent?) { detect(touches.first) }
    override func touchesEnded(_ touches:Set<UITouch>,with event:UIEvent?) {
        detect(touches.first)
        if !tracker.dispatched,touches.first?.tapCount == 2 { action?("wings") }
    }
    override func touchesCancelled(_ touches:Set<UITouch>,with event:UIEvent?) { tracker.dispatched=true }
    private func detect(_ touch:UITouch?) {
        guard let touch,let input=tracker.move(to:touch.location(in:self),width:bounds.width) else { return }
        action?(input)
    }
}
