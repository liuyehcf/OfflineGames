import Combine
import Foundation

enum RunPhase: String, Codable { case ready, running, paused, dead }
enum RunAction: String, Codable { case run, jump, slide }
enum RunTurn: Int, Codable { case left = -1, right = 1 }
enum RunHazardKind: String, Codable, CaseIterable { case smallRoot, largeRoot, gate, fire, gap, brokenPath }
enum RunPower: String, Codable, CaseIterable {
    case magnet, shield, boost, megaCoin
    var name: String { switch self { case .magnet: "金币磁铁"; case .shield: "隐身护盾"; case .boost: "加速冲刺"; case .megaCoin: "超级金币" } }
}
enum RunHero: String, Codable, CaseIterable {
    case guy, scarlett, barry, karma, montana, francisco, zack
    var name: String { switch self { case .guy: "Guy Dangerous"; case .scarlett: "Scarlett Fox"; case .barry: "Barry Bones"; case .karma: "Karma Lee"; case .montana: "Montana Smith"; case .francisco: "Francisco Montoya"; case .zack: "Zack Wonder" } }
    var cost: Int { self == .guy ? 0 : [.scarlett,.barry].contains(self) ? 10000 : 25000 }
}
struct RunPoint: Codable, Equatable { var x: Double; var z: Double }
struct RunSegment: Codable, Identifiable {
    var id: Int
    var start: RunPoint
    var distance: Double
    var length: Double
    var heading: Double
    var turn: RunTurn
    var junction: Bool?
    var end: Double { distance + length }
    func point(_ value: Double) -> RunPoint {
        let length = max(0,min(length,value-distance))
        return .init(x:start.x+sin(heading)*length,z:start.z-cos(heading)*length)
    }
}
struct RunHazard: Codable, Identifiable { var id: Int; var kind: RunHazardKind; var distance: Double; var lane: Int }
// One tile is six metres long. These offsets are measured along its path from
// the tile centre, after the asset's +Z to course -Z rotation.
extension RunHazard {
    var mesh: String {
        switch kind {
        case .smallRoot: lane<0 ? "stumble_b" : "stumble_a"
        case .largeRoot: "jump_over_a"
        case .gate: "slide_under_a"
        case .fire: "jump_or_slide_a"
        case .gap: "gap_small_a"
        case .brokenPath: lane == 0 ? "gap_small_a" : lane>0 ? "ledge_left_b" : "ledge_right_a"
        }
    }
    var tileCount: Int { kind == .brokenPath && lane != 0 ? 2 : 1 }
    var tileStart: Double { distance-3 }
    var tileEnd: Double { tileStart+Double(tileCount)*6 }
    var contact: Double {
        switch kind {
        case .gate: distance-1.4
        case .largeRoot: distance-0.2
        case .fire: distance+0.1
        case .smallRoot: distance+(lane<0 ? -0.62 : -0.09)
        default: distance
        }
    }
    var unsupportedSpan: Range<Double>? {
        switch kind {
        case .gap: (distance-1.75)..<(distance+1.75)
        case .brokenPath where lane == 0: (distance-1.75)..<(distance+1.75)
        case .brokenPath: (tileStart+0.25)..<(tileEnd-0.30)
        default: nil
        }
    }
}
struct RunCoin: Codable, Identifiable { var id: Int; var distance: Double; var lane: Int; var height: Double = 1.0 }
struct RunPickup: Codable, Identifiable { var id: Int; var distance: Double; var kind: RunPower; var height: Double? }
struct RunRandom: Codable {
    var seed: UInt64
    mutating func int(_ upper: Int) -> Int {
        seed &+= 0x9E3779B97F4A7C15;var n=seed
        n=(n^(n>>30)) &* 0xBF58476D1CE4E5B9;n=(n^(n>>27)) &* 0x94D049BB133111EB
        return Int((n^(n>>31)) % UInt64(max(1,upper)))
    }
}
struct RunState: Codable {
    var phase: RunPhase = .ready
    var session = UUID()
    var random = RunRandom(seed:1)
    var segments: [RunSegment] = []
    var hazards: [RunHazard] = []
    var coins: [RunCoin] = []
    var pickups: [RunPickup] = []
    var processed: Set<Int> = []
    var serial = 0
    var distance = 0.0
    var elapsed: Double?
    var cameraPreviousHeading: Double?
    var turnTime: Double?
    var lateral = 0.0
    var targetLateral = 0.0
    var action: RunAction = .run
    var actionTime = 0.0
    var slideEndedAt: Double?
    var unsupportedHazard: Int?
    var unsupportedSeconds: Double?
    var chaseTime = 0.0
    var slowTime = 0.0
    var power: RunPower?
    var powerTime = 0.0
    var wingTime = 0.0
    var turnIntent: RunTurn?
    var turnGraceTime: Double?
    var lastTurn: RunTurn?
    var turnsMade: Int?
    var trackRevision: Int?
    var cameraHeading = 0.0
    var collected = 0
    var coinsEarned = 0
    var bonusMeter = 0
    var bonusFills = 0
    var bonusScore = 0
    var trips = 0
    var jumps = 0
    var slides = 0
    var revives = 0
    var powerCounts: [String:Int] = [:]
    var banked = false
    var message = "拿起神像，逃离古庙。"
    var deathReason = ""
}
struct RunProfile: Codable {
    var wallet = 0
    var bestScore = 0
    var bestDistance = 0.0
    var lifetimeCoins = 0
    var lifetimeDistance = 0.0
    var games = 0
    var wings = 1
    var hero: RunHero = .guy
    var unlocked: Set<RunHero> = [.guy]
    var upgrades: [String:Int] = ["magnet":1,"shield":1,"boost":1,"megaCoin":1,"coinValue":0]
    var goals: Set<String> = []
}
struct RunSoundEvent: Identifiable { let id=UUID(); var name:String }
struct RunGoal: Identifiable {
    var id:String
    var title:String
    var text:String
    var metric:String
    var value:Int
    static let all: [RunGoal] = {
        var result:[RunGoal]=[]
        let categories:[(String,String,[Int])] = [("distance","奔跑距离",[500,1000,2500,5000,10000]),("score","本局得分",[25000,50000,100000,250000,500000,1000000,2500000,5000000,10000000]),("coins","收集金币",[100,250,500,750,1000,2500,5000]),("lifetimeCoins","累计金币",[100000,500000,1000000]),("lifetimeDistance","累计距离",[100000,1000000,10000000]),("games","探索次数",[1000,5000,10000]),("heroes","解锁角色",[2,4,6]),("magnet","拾取磁铁",[5,10,20]),("shield","拾取隐身",[5,10,20]),("boost","拾取冲刺",[5,10,20]),("megaCoin","拾取超级金币",[5,10,20])]
        for (metric,title,values) in categories { for value in values { result.append(.init(id:metric+String(value),title:title,text:"\(value.formatted())\(metric.contains("Distance") || metric == "distance" ? " 米" : "")",metric:metric,value:value)) } }
        result += [.init(id:"miser500",title:"不为金币",text:"500 米内不拾取金币",metric:"miser",value:500),.init(id:"miser1000",title:"黄金过敏",text:"1000 米内不拾取金币",metric:"miser",value:1000),.init(id:"steady2500",title:"脚步稳健",text:"2500 米不绊倒",metric:"steady",value:2500),.init(id:"steady5000",title:"稳稳前行",text:"5000 米不绊倒",metric:"steady",value:5000),.init(id:"bonus4",title:"超级奖励",text:"一局填满奖励槽四次",metric:"bonus",value:4),.init(id:"revive1",title:"重获新生",text:"一局复活一次",metric:"revive",value:1),.init(id:"revive2",title:"再次重生",text:"一局复活两次",metric:"revive",value:2),.init(id:"spartan",title:"斯巴达勇士",text:"不拾取道具获得一百万分",metric:"spartan",value:1000000),.init(id:"basic",title:"基础能力",text:"所有能力达到 1 级",metric:"upgrade",value:1),.init(id:"super",title:"超级能力",text:"所有能力达到 5 级",metric:"upgrade",value:5)]
        return result
    }()
}

final class TempleRunGame: ObservableObject {
    // Physics advances at 120 Hz; a HUD subscriber does not need a notification
    // for every individual field assignment inside a simulation substep.
    var state: RunState { willSet { if !advancing { objectWillChange.send() } } }
    private var advancing = false
    private var hudElapsed = 0.0
    private var pruneDistance = 0.0
    private let checkpoints = DispatchQueue(label: "OfflineGames.runner.checkpoints", qos: .utility)
    @Published var profile: RunProfile
    @Published var preferTilt: Bool
    @Published var sounds: Bool
    @Published var tiltSensitivity: Double
    @Published var soundEvent: RunSoundEvent?
    private let defaults: UserDefaults
    private var saveTime = 0.0
    var multiplier:Int { 10 + profile.goals.count }
    var score:Int { (Int(state.distance) + state.coinsEarned + state.bonusScore) * multiplier }
    static let laneSpacing = 0.8
    static let jumpDuration = 0.5 / 0.7
    static let slideDuration = 0.65
    var baseSpeed:Double { min(26,13 + (state.elapsed ?? state.distance / 13) * 0.05) }
    var jumpSpeed:Double { min(28,15 + (state.elapsed ?? state.distance / 13) * 0.045) }
    var speed:Double { state.power == .boost ? 26 : state.slowTime > 0 ? baseSpeed * 0.85 : state.action == .jump ? jumpSpeed : baseSpeed }
    var protected:Bool { state.powerTime > 0 && (state.power == .shield || state.power == .boost) }
    var jumpHeight:Double { state.action == .jump ? max(0,sin(.pi * state.actionTime / Self.jumpDuration) * 2.0) : 0 }
    var segment:RunSegment { state.segments.first { $0.end > state.distance } ?? state.segments.last! }
    var turnDistance:Double { max(0,segment.end-state.distance) }
    // Buffer a swipe while the junction is approaching. The turn itself happens
    // at the visible corner, so an early swipe never moves the runner off the road.
    var turnWindow:Double { max(9,min(18,speed * 0.85)) }
    var turnPreviewDistance:Double { turnWindow + 3 }
    init(defaults:UserDefaults = .standard,initialState:RunState? = nil) {
        self.defaults=defaults
        profile=LocalSave.read(RunProfile.self,key:"templeRun.profile.v1",defaults:defaults) ?? RunProfile()
        #if targetEnvironment(simulator)
        preferTilt=defaults.object(forKey:"templeRun.tilt") as? Bool ?? false
        #else
        preferTilt=defaults.object(forKey:"templeRun.tilt") as? Bool ?? true
        #endif
        tiltSensitivity=defaults.object(forKey:"templeRun.tiltSensitivity") as? Double ?? 1
        sounds=defaults.object(forKey:"templeRun.sounds") as? Bool ?? true
        if let initialState { state=initialState }
        else if var saved=LocalSave.read(RunState.self,key:"templeRun.run.v1",defaults:defaults),!saved.segments.isEmpty {
            if saved.phase == .running { saved.phase = .paused }
            if saved.elapsed == nil {
                saved.elapsed=saved.distance/13
                saved.lateral=max(-Self.laneSpacing,min(Self.laneSpacing,saved.lateral*0.4))
                saved.targetLateral=max(-Self.laneSpacing,min(Self.laneSpacing,saved.targetLateral*0.4))
                if saved.action == .jump { saved.actionTime=min(saved.actionTime,Self.jumpDuration) }
            }
            state=saved
        } else { state=RunState();generate() }
    }
    func save() {
        // Explicit saves (pause, purchases, game over) must be durable on return.
        let snapshot = state, wallet = profile
        checkpoints.sync { write(snapshot, wallet) }
        defaults.set(preferTilt,forKey:"templeRun.tilt");defaults.set(sounds,forKey:"templeRun.sounds");defaults.set(tiltSensitivity,forKey:"templeRun.tiltSensitivity")
    }
    private func write(_ run: RunState, _ wallet: RunProfile) {
        LocalSave.write(run,key:"templeRun.run.v1",defaults:defaults)
        LocalSave.write(wallet,key:"templeRun.profile.v1",defaults:defaults)
    }
    private func checkpoint() {
        let snapshot = state, wallet = profile
        checkpoints.async { self.write(snapshot, wallet) }
    }
    func start(seed:UInt64 = UInt64.random(in:1...UInt64.max)) {
        if state.phase == .running || state.phase == .paused { bankRun() }
        state=RunState();state.random=RunRandom(seed:seed);state.phase = .running;state.elapsed=0;state.message="向上跳跃，向下滑行。转角时左右滑动。"
        pruneDistance=0;generate();profile.games += 1;saveTime=0;save();emit("start")
    }
    func pause() { if state.phase == .running { state.phase = .paused };save() }
    func resume() { if state.phase == .paused { state.phase = .running;saveTime=0 } }
    func toggleTilt() { preferTilt.toggle();save() }
    func toggleSounds() { sounds.toggle();save() }
    func jump() {
        guard state.phase == .running else { return }
        if state.action != .jump { state.action = .jump;state.actionTime=0;state.jumps += 1;emit("jump") }
    }
    func slide() {
        guard state.phase == .running else { return }
        state.action = .slide;state.actionTime=0;state.slides += 1;emit("slide")
    }
    func steer(_ value:Double, fromMotion:Bool = false) {
        guard state.phase == .running else { return }
        let target=max(-Self.laneSpacing,min(Self.laneSpacing,value))
        guard abs(target-state.targetLateral)>0.001 else { return }
        // The scene consumes sensor samples immediately; the HUD refreshes on tick.
        if fromMotion { advancing=true };state.targetLateral=target;if fromMotion { advancing=false }
    }
    func moveSide(_ side:Int) { steer(state.targetLateral + Double(side) * Self.laneSpacing) }
    func swipe(_ direction:RunTurn) {
        guard state.phase == .running else { return }
        if turnDistance <= turnPreviewDistance {
            guard direction == segment.turn || segment.junction == true else {
                // A lane correction while approaching a bend isn't a fall. Only
                // an uncorrected wrong exit at the lip is fatal. Boost auto-turns.
                if state.power != .boost && state.turnIntent == nil {
                    if turnDistance <= 1.05 { die("转错了方向，跌落悬崖。") }
                    else { state.message=segment.turn == .left ? "前面是左弯，向左滑动" : "前面是右弯，向右滑动" }
                }
                return
            }
            if direction != segment.turn { chooseJunctionExit(direction) }
            state.turnIntent=direction;state.message=direction == .left ? "准备左转" : "准备右转";emit("turn")
        } else if !preferTilt { moveSide(direction.rawValue) }
        else { stumble("转弯太早，撞到了石道边缘。") }
    }
    private func chooseJunctionExit(_ direction:RunTurn) {
        guard let index=state.segments.firstIndex(where:{ $0.id == segment.id }) else { return }
        state.segments[index].turn=direction
        for i in (index+1)..<state.segments.count {
            let previous=state.segments[i-1]
            state.segments[i].start=previous.point(previous.end)
            state.segments[i].heading=previous.heading+Double(previous.turn.rawValue) * .pi/2
        }
        state.trackRevision=(state.trackRevision ?? 0)+1
    }
    func directionalButton(_ direction:RunTurn) {
        if turnDistance <= turnPreviewDistance { swipe(direction) } else { moveSide(direction.rawValue) }
    }
    func armWings() {
        guard state.phase == .running,profile.wings > 0,state.wingTime <= 0 else { return }
        profile.wings -= 1;state.wingTime=30;state.message="复活之翼已启用 · 30 秒";emit("power");save()
    }
    @discardableResult func buyWings() -> Bool {
        guard profile.wallet >= 500 else { return false };profile.wallet -= 500;profile.wings += 1;save();return true
    }
    @discardableResult func buyHero(_ hero:RunHero) -> Bool {
        if profile.unlocked.contains(hero) { profile.hero=hero;save();return true }
        guard profile.wallet >= hero.cost else { return false }
        profile.wallet -= hero.cost;profile.unlocked.insert(hero);profile.hero=hero;checkGoals();save();return true
    }
    func upgradeCost(_ name:String) -> Int? {
        let level=profile.upgrades[name] ?? 0
        guard level < 5 else { return nil };return [250,1000,2500,5000,7500][level]
    }
    @discardableResult func upgrade(_ name:String) -> Bool {
        guard RunPower.allCases.map(\.rawValue).contains(name) || name == "coinValue",let cost=upgradeCost(name),profile.wallet >= cost else { return false }
        profile.wallet -= cost;profile.upgrades[name,default:0] += 1;checkGoals();save();return true
    }
    func coinValue(at distance:Double) -> Int {
        let level=profile.upgrades["coinValue"] ?? 0
        if level >= 3,distance >= (level >= 5 ? 2000 : level >= 4 ? 2500 : 3000) { return 3 }
        if level >= 1,distance >= (level >= 2 ? 1000 : 1500) { return 2 }
        return 1
    }
    func coinValue(for coin:RunCoin) -> Int {
        switch coinValue(at:coin.distance) {
        case 2:return coin.id % 3 == 2 ? 2 : 1
        case 3:return coin.id % 4 < 2 ? 1 : coin.id % 4 == 2 ? 2 : 3
        default:return 1
        }
    }
    func trackPoint(at distance:Double) -> (RunPoint,Double) {
        let segment=state.segments.first { $0.end >= distance } ?? state.segments.last!
        if distance < segment.distance {
            let offset=distance-segment.distance
            return (.init(x:segment.start.x+sin(segment.heading)*offset,z:segment.start.z-cos(segment.heading)*offset),segment.heading)
        }
        return (segment.point(distance),segment.heading)
    }
    func tick(_ seconds:Double) {
        guard state.phase == .running,seconds.isFinite,seconds > 0 else { return }
        advancing = true
        defer {
            advancing = false; hudElapsed += min(0.25,seconds)
            if hudElapsed >= 1.0/15 || state.phase != .running { hudElapsed = 0; objectWillChange.send() }
        }
        var remaining=min(0.25,seconds)
        while remaining > 0,state.phase == .running {
            let delta=min(1.0/120,remaining);remaining -= delta;step(delta)
        }
        checkGoals()
        saveTime += min(0.25,seconds)
        if saveTime >= 5 { saveTime=0;checkpoint() }
    }
    private func step(_ delta:Double) {
        let oldDistance=state.distance,currentSegment=segment
        state.elapsed=(state.elapsed ?? 0)+delta
        if state.action != .run {
            state.actionTime += delta
            if state.actionTime >= (state.action == .jump ? Self.jumpDuration : Self.slideDuration) {
                if state.action == .slide { state.slideEndedAt=state.elapsed };state.action = .run;state.actionTime=0
            }
        }
        state.chaseTime=max(0,state.chaseTime-delta);state.slowTime=max(0,state.slowTime-delta);state.wingTime=max(0,state.wingTime-delta)
        if state.powerTime > 0 { state.powerTime=max(0,state.powerTime-delta);if state.powerTime == 0 { state.power=nil } }
        let offset=state.targetLateral-state.lateral
        state.lateral += max(-delta*5,min(delta*5,offset))
        let next=state.distance+speed*delta
        if next >= currentSegment.end {
            if state.turnIntent != currentSegment.turn && state.power != .boost {
                // Allow a swipe arriving just after the frame reaches the corner.
                // Keep the same segment during this short grace period.
                state.distance=currentSegment.end-0.002
                state.turnGraceTime=(state.turnGraceTime ?? 0)+delta
                if (state.turnGraceTime ?? 0) >= 0.12 {
                    state.distance=currentSegment.end;state.turnGraceTime=nil
                    die("错过了转角，跌落悬崖。")
                }
                return
            }
            state.cameraPreviousHeading=state.cameraHeading;state.turnTime=0
            state.lastTurn=currentSegment.turn;state.turnsMade=(state.turnsMade ?? 0)+1
            state.turnIntent=nil;state.turnGraceTime=nil
            state.message="沿着石道继续跑！"
        }
        state.distance=next
        if let previous=state.cameraPreviousHeading,let time=state.turnTime {
            let elapsed=time+delta;state.turnTime=elapsed
            var difference=segment.heading-previous
            while difference > .pi { difference -= .pi*2 };while difference < -.pi { difference += .pi*2 }
            let t=min(1,elapsed/0.28),eased=t*t*(3-2*t)
            state.cameraHeading=previous+difference*eased
            if t>=1 { state.cameraPreviousHeading=nil;state.turnTime=nil }
        } else { state.cameraHeading=segment.heading }
        for pickup in state.pickups where crossed(pickup.distance,from:oldDistance,to:next) && !state.processed.contains(pickup.id) {
            if abs(state.lateral) < 0.5 && abs(jumpHeight+1.1-(pickup.height ?? 1.5)) < 1.0 { state.processed.insert(pickup.id);apply(pickup.kind) }
            else if next > pickup.distance+1 { state.processed.insert(pickup.id) }
        }
        for coin in state.coins where crossed(coin.distance,from:oldDistance,to:next) && !state.processed.contains(coin.id) {
            let magnet=state.power == .magnet
            if magnet || abs(state.lateral-Double(coin.lane)*Self.laneSpacing) < 0.30 && abs((jumpHeight+1)-coin.height) < 1.0 {
                state.processed.insert(coin.id);state.collected += 1
                let level=profile.upgrades[RunPower.magnet.rawValue] ?? 1
                let bonus=magnet ? level >= 5 ? 3 : level >= 3 ? 2 : 1 : 1
                state.coinsEarned += coinValue(for:coin)*bonus;state.bonusMeter += 1
                if state.bonusMeter >= 100 { state.bonusMeter=0;state.bonusFills += 1;state.bonusScore += min(1000,state.bonusFills*250) }
                if state.collected % 3 == 1 { emit("coin") }
            } else if next > coin.distance+1 { state.processed.insert(coin.id) }
        }
        for hazard in state.hazards where !state.processed.contains(hazard.id) {
            if let span = hazard.unsupportedSpan {
                guard next >= span.lowerBound, oldDistance < span.upperBound else { continue }
                if next >= span.upperBound {
                    state.processed.insert(hazard.id); resetFooting(hazard.id)
                } else if lacksFooting(on:hazard) && !protected {
                    if state.unsupportedHazard != hazard.id { state.unsupportedHazard=hazard.id;state.unsupportedSeconds=0 }
                    let timeOverHole=(next-max(oldDistance,span.lowerBound))/max(0.01,speed)
                    state.unsupportedSeconds=(state.unsupportedSeconds ?? 0)+timeOverHole
                    if (state.unsupportedSeconds ?? 0)>=0.075 { resetFooting(hazard.id);collide(hazard) }
                } else { resetFooting(hazard.id) }
            } else {
                guard oldDistance<hazard.contact,next>=hazard.contact else { continue }
                state.processed.insert(hazard.id);collide(hazard)
            }
            if state.phase != .running { break }
        }
        if state.distance > (state.segments.last?.end ?? 0)-300 { generate() }
        if state.distance-pruneDistance >= 80 {
            pruneDistance = state.distance
            let behind=state.distance-35
            state.hazards.removeAll { $0.distance < behind };state.coins.removeAll { $0.distance < behind };state.pickups.removeAll { $0.distance < behind }
            let live=Set(state.hazards.map(\.id)+state.coins.map(\.id)+state.pickups.map(\.id));state.processed.formIntersection(live)
            state.segments.removeAll { $0.end < state.distance-90 }
        }
    }
    private func crossed(_ distance:Double,from old:Double,to new:Double) -> Bool { old < distance+1 && new >= distance-0.8 }
    private func resetFooting(_ id:Int) {
        if state.unsupportedHazard == id { state.unsupportedHazard=nil;state.unsupportedSeconds=nil }
    }
    private func lacksFooting(on hazard:RunHazard) -> Bool {
        if state.action == .jump && (state.actionTime<0.05 || jumpHeight>=0.12) { return false }
        if hazard.kind == .brokenPath && hazard.lane != 0 {
            // A shoe still touching the surviving ledge counts as supported.
            return state.lateral*Double(hazard.lane) > -0.06
        }
        return true
    }
    private var headIsLowered:Bool {
        if state.action == .slide { return true }
        guard state.action == .run, let end=state.slideEndedAt,let now=state.elapsed else { return false }
        return now-end <= 0.075
    }
    func collide(_ hazard:RunHazard) {
        guard state.phase == .running,!protected else { return }
        switch hazard.kind {
        case .smallRoot:
            if abs(state.lateral-Double(hazard.lane)*Self.laneSpacing) < 0.31,jumpHeight < 0.38 { stumble("绊到了树根，猴子追近了！") }
        case .largeRoot: if jumpHeight < 0.65 { die("撞上了巨大的树根。") }
        case .gate: if !headIsLowered { die("撞上横木，记得向下滑行。") }
        case .fire: if !headIsLowered && jumpHeight < 0.80 { die("被火焰困住了。") }
        case .gap: if lacksFooting(on:hazard) { die("没跳过断桥，跌落深渊。") }
        case .brokenPath:
            if lacksFooting(on:hazard) { die("踩到了塌陷的石道。") }
        }
    }
    private func stumble(_ reason:String) {
        guard !protected else { return }
        if state.chaseTime > 0 { die("接连绊倒，被恶魔猴子抓住了。");return }
        state.trips += 1;state.chaseTime=8;state.slowTime=0.33;state.bonusMeter=0;state.message=reason;emit("hit");ArcadeStyle.feedback(.medium)
    }
    private func die(_ reason:String) {
        if state.wingTime > 0 {
            state.wingTime=0;state.revives += 1;state.chaseTime=0;state.bonusMeter=0;state.power = .shield;state.powerTime=3
            state.action = .run;state.actionTime=0;state.lateral=0;state.targetLateral=0;state.turnIntent=nil
            state.message="复活之翼救了你，继续逃亡！";emit("power");checkGoals();save();return
        }
        state.phase = .dead;state.deathReason=reason;state.message=reason
        bankRun()
        checkGoals();profile.bestScore=max(profile.bestScore,score);save();emit("end");ArcadeStyle.feedback(.heavy)
    }
    private func bankRun() {
        guard !state.banked else { return }
        profile.wallet += state.coinsEarned;profile.lifetimeCoins += state.coinsEarned;profile.lifetimeDistance += state.distance
        profile.bestScore=max(profile.bestScore,score);profile.bestDistance=max(profile.bestDistance,state.distance);state.banked=true
    }
    func apply(_ power:RunPower) {
        let level=max(1,profile.upgrades[power.rawValue] ?? 1)
        state.powerCounts[power.rawValue,default:0] += 1
        if power == .megaCoin { state.coinsEarned += 50+25*(level-1);state.message="超级金币！" }
        else {
            state.power=power
            state.powerTime=power == .boost ? Double(250+125*(level-1))/26 : Double(6+level*2)
            state.message=power.name+"已生效！"
        }
        emit("power")
    }
    private func emit(_ name:String) { soundEvent=RunSoundEvent(name:name) }
    private func checkGoals() {
        for goal in RunGoal.all where !profile.goals.contains(goal.id) {
            let value:Int
            switch goal.metric {
            case "distance":value=Int(state.distance)
            case "score":value=score
            case "coins":value=state.coinsEarned
            case "lifetimeCoins":value=profile.lifetimeCoins
            case "lifetimeDistance":value=Int(profile.lifetimeDistance)
            case "games":value=profile.games
            case "heroes":value=profile.unlocked.count
            case "miser":value=state.collected == 0 ? Int(state.distance) : 0
            case "steady":value=state.trips == 0 ? Int(state.distance) : 0
            case "bonus":value=state.bonusFills
            case "revive":value=state.revives
            case "spartan":value=state.powerCounts.values.reduce(0,+) == 0 ? score : 0
            case "upgrade":value=["magnet","shield","boost","megaCoin","coinValue"].map { profile.upgrades[$0] ?? 0 }.min() ?? 0
            default:value=state.powerCounts[goal.metric] ?? 0
            }
            if value >= goal.value { profile.goals.insert(goal.id) }
        }
    }
    private func nextID() -> Int { state.serial += 1;return state.serial }
    private func generate() {
        while (state.segments.last?.end ?? 0) < state.distance+600 {
            let previous=state.segments.last
            let start=previous?.point(previous!.end) ?? .init(x:0,z:0)
            let heading=(previous?.heading ?? 0)+Double(previous?.turn.rawValue ?? 0) * .pi/2
            let distance=previous?.end ?? 0
            let length=previous == nil ? 87.0 : Double(78+6*state.random.int(6))
            let turn:RunTurn=state.random.int(2) == 0 ? .left : .right
            let segment=RunSegment(id:nextID(),start:start,distance:distance,length:length,heading:heading,turn:turn,junction:previous != nil && state.random.int(4) == 0)
            state.segments.append(segment)
            let separation=distance > 900 ? 18.0 : 24.0
            var local=previous == nil ? 27.0 : 24.0
            var ordinal=0
            while local < length-17 {
                let kind:RunHazardKind
                if previous == nil { kind=ordinal == 0 ? .smallRoot : ordinal == 1 ? .gate : .brokenPath }
                else { kind=RunHazardKind.allCases[state.random.int(RunHazardKind.allCases.count)] }
                let lane=kind == .smallRoot || kind == .brokenPath ? (state.random.int(2) == 0 ? -1 : 1) : 0
                state.hazards.append(.init(id:nextID(),kind:kind,distance:distance+local,lane:lane))
                local += separation;ordinal += 1
            }
            // Coins appear in short, continuous runs, with one stable lateral
            // position per run. Leave stretches without coins between the runs.
            var coinStart=previous == nil ? 8.0 : Double(12+6*state.random.int(3))
            while coinStart+9.1 < length-12 {
                var lane=state.random.int(3)-1
                let nearby=state.hazards.filter { $0.distance >= distance+coinStart-4 && $0.distance <= distance+coinStart+13 }
                if let ledge=nearby.first(where:{ $0.kind == .brokenPath }) { lane = -ledge.lane }
                for index in 0..<15 {
                    let d=distance+coinStart+Double(index)*0.65
                    if nearby.contains(where:{ ($0.kind == .gate || $0.kind == .fire || $0.kind == .smallRoot) && abs($0.distance-d)<4 }) { continue }
                    let jumping=nearby.first { ($0.kind == .gap || $0.kind == .largeRoot) && abs($0.distance-d)<4 }
                    let height=jumping.map { 0.5+max(0,cos((d-$0.distance)/4 * .pi/2))*2.0 } ?? 0.5
                    state.coins.append(.init(id:nextID(),distance:d,lane:lane,height:height))
                }
                coinStart += Double(30+6*state.random.int(3))
            }
            let lastPickup=state.pickups.last?.distance ?? -160
            if distance+length/2-lastPickup >= 350 {
                let candidates=stride(from:24.0,to:length-20,by:6.0).filter { offset in
                    !state.hazards.contains { abs($0.distance-distance-offset)<8 }
                }
                if let offset=candidates.first {
                    let d=distance+offset
                    state.coins.removeAll { abs($0.distance-d)<5 }
                    state.pickups.append(.init(id:nextID(),distance:d,kind:RunPower.allCases[state.random.int(4)],height:2.5))
                }
            }
        }
    }
}
