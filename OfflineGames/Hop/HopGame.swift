import Combine
import Foundation

struct HopPoint: Codable, Equatable {
    var x: Double, z: Double
    static func + (l: Self, r: Self) -> Self { .init(x:l.x+r.x,z:l.z+r.z) }
    static func - (l: Self, r: Self) -> Self { .init(x:l.x-r.x,z:l.z-r.z) }
    static func * (l: Self, r: Double) -> Self { .init(x:l.x*r,z:l.z*r) }
    var length: Double { hypot(x,z) }
}
enum HopTile: String, Codable, CaseIterable {
    case block, disc, shop, cube, drain, music
    var bonus: Int { switch self { case .shop: 15; case .cube: 10; case .drain: 5; case .music: 30; default: 0 } }
    var round: Bool { self == .disc || self == .drain || self == .music }
}
struct HopPad: Codable, Identifiable, Equatable {
    let id: Int, center: HopPoint, radius: Double, kind: HopTile
    func contains(_ p: HopPoint) -> Bool {
        let v = p-center
        return kind.round ? v.length <= radius : max(abs(v.x),abs(v.z)) <= radius
    }
}
struct HopState: Codable {
    var pads: [HopPad]
    var standing: HopPoint
    var score = 0, streak = 0, best = 0, jumps = 0
    var bonusClaimed = false, over = false
    var seed: UInt64
    mutating func appendPad() {
        func fraction(_ n: inout UInt64) -> Double {
            n = n &* 6364136223846793005 &+ 1442695040888963407
            return Double(n >> 11) / 9007199254740992
        }
        let last = pads.last!, distance = 1.9+fraction(&seed)*1.45
        let delta = fraction(&seed)<0.5 ? HopPoint(x:distance,z:0) : HopPoint(x:0,z:distance)
        let kind: HopTile = last.id%4 == 3 ? [.shop,.cube,.drain,.music][Int(fraction(&seed)*4)] : fraction(&seed)<0.5 ? .block : .disc
        pads.append(.init(id:last.id+1,center:last.center+delta,radius:0.54+fraction(&seed)*0.18,kind:kind))
    }
    static func fresh(seed: UInt64, best: Int) -> Self {
        let origin = HopPoint(x:0,z:0)
        var s = Self(pads:[.init(id:0,center:origin,radius:0.78,kind:.block),.init(id:1,center:.init(x:2.4,z:0),radius:0.66,kind:.disc)],standing:origin,best:best,seed:seed)
        s.appendPad(); return s
    }
}
struct HopFlight: Equatable {
    enum Landing { case same, next, miss }
    let start: Double, from: HopPoint, to: HopPoint, landing: Landing
    var duration: Double { landing == .miss ? 0.75 : 0.5 }
}

struct HopArrival: Equatable {
    let time: Double, previousCenter: HopPoint, gained: Int
    static let duration = 0.36
}

final class HopGame: ObservableObject {
    @Published private(set) var state: HopState
    @Published private(set) var chargeStart: Double?
    @Published private(set) var flight: HopFlight?
    @Published private(set) var arrival: HopArrival?
    @Published private(set) var message = "按住任意位置蓄力，松手跳向下一块平台。"
    private let defaults: UserDefaults
    var current: HopPad { state.pads[state.pads.count-3] }
    var target: HopPad { state.pads[state.pads.count-2] }
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let saved = LocalSave.read(HopState.self,key:"hop.v1",defaults:defaults), (3...4).contains(saved.pads.count) { state = saved }
        else { state = .fresh(seed:.random(in:1...UInt64.max),best:0) }
    }
    func restart() {
        arrival = nil; flight = nil; chargeStart = nil; state = .fresh(seed:.random(in:1...UInt64.max),best:state.best)
        message = "按住蓄力，松手起跳。"; save()
    }
    @discardableResult func press(at now: Double) -> Bool {
        guard !state.over, chargeStart == nil, flight == nil else { return false }; chargeStart = now; return true
    }
    func release(at now: Double) {
        guard let start = chargeStart, !state.over, flight == nil else { return }; chargeStart = nil
        let delta = target.center-state.standing
        let length = min(4.6,max(0,now-start)*4)
        let to = state.standing+delta*(length/max(0.001,delta.length))
        let landing: HopFlight.Landing = target.contains(to) ? .next : current.contains(to) ? .same : .miss
        flight = .init(start:now,from:state.standing,to:to,landing:landing)
    }
    func land(_ f: HopFlight) {
        guard flight == f else { return }; flight = nil
        let previous=(current.center+target.center)*0.5, score=state.score
        switch f.landing {
        case .miss: state.over = true; message = "落空了"; ArcadeStyle.feedback(.medium)
        case .same: state.standing = f.to; message = "还在原地，下一跳再蓄久一点。"
        case .next:
            let center = (f.to-target.center).length <= target.radius*0.26
            state.streak = center ? min(state.streak+1,16) : 0
            let points = center ? 2*state.streak : 1
            state.score += points; state.jumps += 1; state.best = max(state.best,state.score)
            state.standing = f.to; state.bonusClaimed = false; state.appendPad()
            if state.pads.count>4 { state.pads.removeFirst() }
            message = center ? "正中！连续 \(state.streak) 次 · +\(points)" : "站稳了 · +1"
            ArcadeStyle.feedback(center ? .medium : .light)
        }
        if f.landing != .miss { arrival = .init(time:f.start+f.duration,previousCenter:previous,gained:state.score-score) }
        save()
    }
    func finishArrival(_ a: HopArrival) { if arrival == a { arrival=nil } }
    func claimBonus(on id: Int) {
        guard current.id == id, !state.over, flight == nil, chargeStart == nil, !state.bonusClaimed, current.kind.bonus>0 else { return }
        let bonus = current.kind.bonus; state.score += bonus; state.best = max(state.score,state.best)
        state.bonusClaimed = true; message = "平台彩蛋 · +\(bonus)"; save(); ArcadeStyle.feedback()
    }
    func interrupt() { arrival = nil; flight = nil; chargeStart = nil; save() }
    func save() { LocalSave.write(state,key:"hop.v1",defaults:defaults) }
}
