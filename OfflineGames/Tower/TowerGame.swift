import Foundation
import Combine

enum TowerKind: String, Codable, CaseIterable {
    case blue, red, green, gold
    var name: String { switch self { case .blue: "蓝色公寓"; case .red: "红色写字楼"; case .green: "绿色商厦"; case .gold: "金色大厦" } }
    var tier: Int { Self.allCases.firstIndex(of:self)! }
    var goal: Int { (tier+1)*10 }
    var unlock: Int { [0,30,120,360][tier] }
}
struct TowerLot: Codable, Equatable { let kind: TowerKind; let floors, residents: Int; let roof: Bool }
struct TowerCity: Codable {
    static let side = 5
    var lots = Array<TowerLot?>(repeating:nil,count:25)
    var population: Int { lots.compactMap { $0?.residents }.reduce(0,+) }
    func permits(_ kind:TowerKind, at i:Int) -> Bool {
        guard lots.indices.contains(i) else { return false }
        let neighbours=lots.indices.filter { abs($0%5-i%5)+abs($0/5-i/5)==1 }.compactMap { lots[$0]?.kind }
        return TowerKind.allCases.prefix(kind.tier).allSatisfy(neighbours.contains)
    }
}
struct TowerFloor: Codable, Equatable { let number: Int; let x: Double }
struct TowerDrop: Identifiable, Codable, Equatable {
    let id: UUID
    let time, x: Double
    let miss: Bool
    var duration: Double { miss ? 0.83 : TowerRun.fallDuration }
}
struct TowerRun: Codable {
    static let fallDuration = 0.36
    // Horizontal distances are in whole floor widths. A landing needs 44% overlap.
    static let landingTolerance = 0.56
    let kind: TowerKind, cityMode: Bool
    var height=0, lives=3, residents=0, chain=0
    var clock=0.0, comboEnd=0.0, instability=0.0, landedAt = -1.0
    var swingPhase=0.0, swingSince=0.0
    var floors:[TowerFloor]=[]
    var drop:TowerDrop?
    var roof=false, finished=false
    var message="看准吊臂，轻点放下楼层"
    var topX:Double { floors.last?.x ?? 0 }
    var hoistingRoof:Bool { cityMode && height >= kind.goal }
    func sway(_ floor:Int, at t:Double) -> Double {
        let amplitude=min(0.47,Double(height)*0.006 + instability*0.32)
        return sin(t*(1.8+instability*0.45))*amplitude*min(1,Double(floor)/Double(max(1,height)))
    }
    var swingAmplitude:Double { 1.12 + min(0.22,Double(height)*0.006) }
    func crane(at t:Double) -> Double {
        topX + sin(swingAngle(at:t))*swingAmplitude
    }
    private func swingAngle(at t:Double) -> Double { swingPhase+(t-swingSince)*(1.85+min(0.95,Double(height)*0.019)) }
    func top(at t:Double) -> Double { topX+sway(height,at:t) }
    mutating func release(at t:Double) -> Bool {
        guard !finished,drop == nil else { return false }
        let x=crane(at:t), offset=x-top(at:t+Self.fallDuration)
        drop=TowerDrop(id:UUID(),time:t,x:x,miss:height>0 && abs(offset)>Self.landingTolerance)
        return true
    }
    mutating func resolve(_ falling:TowerDrop) {
        guard !finished, drop?.id == falling.id else { return }
        drop=nil
        let hit=falling.time+Self.fallDuration
        if falling.miss {
            lives -= 1;chain=0;comboEnd=0;message=lives==0 ? "施工结束" : "楼层落空 · 还有 \(lives) 次机会";finished = lives==0;return
        }
        let offset=height==0 ? 0 : falling.x-top(at:hit), perfect=height>0 && abs(offset)<=0.085
        let accuracy=max(0,1-abs(offset)/Self.landingTolerance)
        if hit>=comboEnd { chain=0 }
        if perfect { comboEnd=min(hit+5,max(hit,comboEnd)+2.4) }
        if hit<comboEnd { chain=min(12,chain+1) }
        let add=(kind.tier+1)*(2+Int((Double(height+1)*0.4+4)*accuracy)) + (chain>0 ? 2*chain : 0)
        landedAt=hit;residents += add
        if hoistingRoof { roof=true;finished=true;residents += kind.goal;message="封顶成功 · 欢迎入住！";return }
        let fixedX=height==0 ? falling.x : topX+(perfect ? 0 : offset)
        swingPhase=swingAngle(at:hit).truncatingRemainder(dividingBy:2 * .pi);swingSince=hit
        instability=min(1,instability*0.78+abs(offset)*0.47);height += 1
        floors.append(.init(number:height,x:fixedX));if floors.count>16 { floors.removeFirst() }
        message=perfect ? "完美对齐！连击 ×\(chain)　+\(add) 人" : "第 \(height) 层　+\(add) 人入住"
        if hoistingRoof { message="目标高度已到！下一吊放置屋顶" }
    }
}
struct TowerSave: Codable {
    var city=TowerCity(), bestHeight=0, bestResidents=0
    var run:TowerRun?
    var pending:TowerLot?
}
enum TowerScreen { case home, city, construction, paused, result, placement }

final class TowerGame: ObservableObject {
    @Published private(set) var state:TowerSave
    @Published private(set) var screen:TowerScreen = .home
    private let defaults:UserDefaults
    private var startedAt:Double?
    init(defaults:UserDefaults = .standard, initialState:TowerSave? = nil) {
        self.defaults=defaults
        if let initialState,initialState.city.lots.count==25 { state=initialState }
        else if let saved=LocalSave.read(TowerSave.self,key:"tower.city.v1",defaults:defaults), saved.city.lots.count==25 { state=saved }
        else { state=TowerSave() }
    }
    func elapsed(at now:Double) -> Double { (state.run?.clock ?? 0)+max(0,now-(startedAt ?? now)) }
    func openCity() { screen=state.pending == nil ? .city : .placement }
    func home(at now:Double) { pause(at:now);screen = .home }
    func canBuild(_ kind:TowerKind) -> Bool {
        state.city.population>=kind.unlock && state.city.lots.indices.contains { state.city.permits(kind,at:$0) }
    }
    @discardableResult func start(_ kind:TowerKind,city:Bool,at now:Double) -> Bool {
        guard state.run == nil,state.pending == nil, !city || canBuild(kind) else { return false }
        state.run=TowerRun(kind:kind,cityMode:city);screen = .construction;startedAt=now;save();return true
    }
    func resume(at now:Double) {
        guard let r=state.run else { if state.pending != nil { screen = .placement };return }
        if r.finished { screen = .result; return }
        guard screen != .construction else { return };screen = .construction;startedAt=now
    }
    func pause(at now:Double) {
        guard screen == .construction else { return }
        let t=elapsed(at:now);state.run?.clock=t;startedAt=nil;screen = .paused;save()
    }
    @discardableResult func release(at now:Double) -> Bool {
        guard screen == .construction else { return false };let t=elapsed(at:now)
        return state.run?.release(at:t) ?? false
    }
    @discardableResult func settle(_ drop:TowerDrop,at now:Double) -> Bool {
        let t=elapsed(at:now)
        guard screen == .construction,state.run?.drop?.id == drop.id,t+0.0001>=drop.time+drop.duration else { return false }
        state.run?.resolve(drop);state.run?.clock=t;startedAt=now
        guard let r=state.run else { return false }
        if !r.cityMode { state.bestHeight=max(state.bestHeight,r.height);state.bestResidents=max(state.bestResidents,r.residents) }
        if r.finished { startedAt=nil;screen = .result }; save();return true
    }
    func finish() {
        guard let r=state.run,r.finished else { return }
        if r.cityMode && r.height>0 { state.pending = .init(kind:r.kind,floors:r.height,residents:r.residents,roof:r.roof) }
        state.run=nil;screen=state.pending != nil ? .placement : r.cityMode ? .city : .home;save()
    }
    @discardableResult func place(at cell:Int) -> Bool {
        guard screen == .placement,let b=state.pending,state.city.permits(b.kind,at:cell) else { return false }
        state.city.lots[cell]=b;state.pending=nil;screen = .city;save();return true
    }
    func discard() { let city=state.run?.cityMode == true || state.pending != nil;state.run=nil;state.pending=nil;startedAt=nil;screen=city ? .city : .home;save() }
    func save() { LocalSave.write(state,key:"tower.city.v1",defaults:defaults) }
}
