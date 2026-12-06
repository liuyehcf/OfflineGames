import SwiftUI
import AVFoundation

struct TempleRunView: View {
    @ObservedObject var game:TempleRunGame
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    init(game:TempleRunGame) {
        self.game=game
        #if DEBUG
        if ProcessInfo.processInfo.environment["OFFLINE_GAMES_UI_TEST_RUNNER_BUTTONS"] == "1" { _showButtons=AppStorage(wrappedValue:true,"templeRun.testButtons") }
        #endif
    }
    @State private var shop=false
    @State private var help=false
    @State private var restart=false
    @AppStorage("templeRun.buttons") private var showButtons=false
    private let gold=Color(red:0.98,green:0.83,blue:0.33)
    var body:some View {
        ZStack {
                    TempleRunSceneView(game:game).ignoresSafeArea()
                        .overlay {
                    RunSwipeInput { input in
                        switch input {
                        case "jump":game.jump()
                        case "slide":game.slide()
                        case "left":game.swipe(.left)
                        case "right":game.swipe(.right)
                        default:game.armWings()
                        }
                    }.allowsHitTesting(game.state.phase == .running)
                }
                    .accessibilityElement(children:.ignore).accessibilityLabel("神庙逃亡三维场景").accessibilityValue(sceneDescription).accessibilityIdentifier("runner.scene")
        GeometryReader { geometry in
            let landscape=geometry.size.width > geometry.size.height
            ZStack {
                VStack(spacing:8) {
                    hud
                    HStack(alignment:.top) {
                        if game.state.phase == .running {
                            VStack(alignment:.leading,spacing:6) {
                                if game.turnDistance < game.turnPreviewDistance {
                                    Label("\(game.segment.junction == true ? "左右均可转弯" : game.segment.turn == .left ? "左转" : "右转") · \(game.state.turnIntent != nil ? "已准备" : game.turnDistance <= game.turnWindow ? "现在滑动" : "即将到达")",systemImage:game.segment.junction == true ? "arrow.left.and.right" : game.segment.turn == .left ? "arrow.turn.up.left" : "arrow.turn.up.right")
                                        .font(.system(size:22,weight:.heavy,design:.rounded)).foregroundStyle(game.turnDistance <= game.turnWindow ? .white : gold)
                                        .padding(10).background(.black.opacity(0.52),in:RoundedRectangle(cornerRadius:9)).accessibilityIdentifier("runner.turn")
                                }
                                if game.state.chaseTime > 0 { Label("猴子追近了！",systemImage:"exclamationmark.triangle.fill").font(.caption.bold()).foregroundStyle(.orange).padding(8).background(.black.opacity(0.45),in:Capsule()) }
                                if let power=game.state.power,game.state.powerTime > 0 { Text("\(power.name) · \(Int(game.state.powerTime)) 秒").font(.caption.bold()).padding(8).background(.black.opacity(0.45),in:Capsule()) }
                            }
                            Spacer()
                            Button { game.armWings() } label: {
                                VStack(spacing:3) { Image(systemName:"bird.fill").font(.title2);Text(game.state.wingTime > 0 ? "\(Int(game.state.wingTime)) 秒" : "×\(game.profile.wings)").font(.caption.bold()) }.foregroundStyle(game.state.wingTime > 0 ? .cyan : gold).padding(10).background(.black.opacity(0.5),in:RoundedRectangle(cornerRadius:9))
                            }.disabled(game.profile.wings == 0 || game.state.wingTime > 0).accessibilityLabel("启用复活之翼").accessibilityIdentifier("runner.wings")
                        }
                    }
                    Spacer(minLength:0)
                    if game.state.phase == .running {
                        if showButtons { Text(game.state.message).font(.system(size:landscape ? 11 : 13,weight:.semibold)).foregroundStyle(.white)
                            .padding(.horizontal,12).padding(.vertical,6).background(.black.opacity(0.42),in:Capsule()).lineLimit(1).accessibilityIdentifier("runner.message") }
                        if showButtons { controls(landscape:landscape) }
                    }
                }.padding(.horizontal,landscape ? 16 : 12).padding(.top,4).padding(.bottom,8)
                if game.state.phase != .running { menu(landscape:landscape) }
            }
        }
        }.background(.black).toolbar(.hidden,for:.navigationBar)
            .sheet(isPresented:$shop) { shopView }
            .sheet(isPresented:$help) { rules }
            .confirmationDialog("重新探索会结束当前这一局",isPresented:$restart,titleVisibility:.visible) { Button("重新探索",role:.destructive) { game.start() } }
            .onDisappear { game.pause();RunAudio.shared.stop() }
            .onChange(of:scenePhase) { _,phase in if phase != .active { game.pause();RunAudio.shared.stop() } }
            .onChange(of:game.soundEvent?.id) { _,_ in if let event=game.soundEvent { RunAudio.shared.play(event.name,enabled:game.sounds) } }
            .onChange(of:game.sounds) { _,value in if !value { RunAudio.shared.stop() } }
    }
    private var sceneDescription:String {
        var text=game.state.action == .jump ? "跳跃" : game.state.action == .slide ? "滑行" : "奔跑"
        if game.state.targetLateral > 0.4 { text += "，向右移位" }
        if game.state.targetLateral < -0.4 { text += "，向左移位" }
        if let turn=game.state.lastTurn { text += turn == .left ? "，已左转" : "，已右转" }
        text += "，已通过 \(game.state.turnsMade ?? 0) 个路口"
        return text
    }
    private var hud:some View {
        HStack(alignment:.top,spacing:8) {
            HStack(alignment:.top,spacing:5) {
                Button { game.pause();dismiss() } label: { Image(systemName:"house.fill").frame(width:30,height:36) }.accessibilityLabel("返回大厅")
                VStack(spacing:4) {
                    TempleRunEmblem().frame(width:44,height:44)
                    ProgressView(value:Double(game.state.bonusMeter),total:100).tint(gold).frame(width:44)
                }
            }.foregroundStyle(gold)
            Spacer()
            VStack(alignment:.trailing,spacing:4) {
                Text(game.score.formatted()).font(.system(size:22,weight:.bold,design:.serif)).foregroundStyle(gold).monospacedDigit().accessibilityIdentifier("runner.score")
                    .padding(.horizontal,12).padding(.vertical,4).background(Image(uiImage:UIImage(named:"run_frame.png") ?? UIImage()).resizable())
                Label(game.state.coinsEarned.formatted(),systemImage:"square.fill").font(.system(size:14,weight:.bold,design:.serif)).foregroundStyle(gold).accessibilityIdentifier("runner.coins")
                Text("\(Int(game.state.distance)) 米 · ×\(game.multiplier)").font(.system(size:10)).foregroundStyle(gold.opacity(0.75)).accessibilityIdentifier("runner.distance")
                HStack(spacing:14) {
                    Button { game.toggleSounds() } label: { Image(systemName:game.sounds ? "speaker.wave.2.fill" : "speaker.slash.fill").frame(width:25,height:30) }.accessibilityLabel(game.sounds ? "关闭音效" : "开启音效")
                    Button { game.pause() } label: { Image(systemName:"pause.fill").frame(width:28,height:30) }.disabled(game.state.phase != .running).accessibilityLabel("暂停跑酷").accessibilityIdentifier("runner.pause")
                }.foregroundStyle(gold)
            }
        }.shadow(color:.black,radius:1,x:1,y:1)
    }
    private func controls(landscape:Bool) -> some View {
        HStack(spacing:10) {
            control(game.turnDistance <= game.turnPreviewDistance ? "左转" : "左移","arrow.left",landscape:landscape) { game.directionalButton(.left) }.accessibilityIdentifier("runner.left")
            control("跳跃","arrow.up",landscape:landscape) { game.jump() }.accessibilityIdentifier("runner.jump")
            control("下滑","arrow.down",landscape:landscape) { game.slide() }.accessibilityIdentifier("runner.slide")
            control(game.turnDistance <= game.turnPreviewDistance ? "右转" : "右移","arrow.right",landscape:landscape) { game.directionalButton(.right) }.accessibilityIdentifier("runner.right")
        }.frame(maxWidth:560).frame(maxWidth:.infinity)
    }
    private func control(_ title:String,_ icon:String,landscape:Bool,action:@escaping ()->Void) -> some View {
        Button(action:action) {
            HStack(spacing:5) { Image(systemName:icon);Text(title) }.font(.system(size:landscape ? 13 : 15,weight:.bold))
                .foregroundStyle(gold).frame(maxWidth:.infinity,minHeight:landscape ? 40 : 49)
                .background(.black.opacity(0.52),in:RoundedRectangle(cornerRadius:10))
                .overlay(RoundedRectangle(cornerRadius:10).stroke(gold.opacity(0.45),lineWidth:1).allowsHitTesting(false))
        }.buttonStyle(.plain)
    }
    private func menu(landscape:Bool) -> some View {
        ZStack {
            Color.black.opacity(0.35).ignoresSafeArea().allowsHitTesting(false)
            VStack(spacing:landscape ? 8 : 14) {
                if !landscape { TempleRunEmblem().frame(width:100,height:110) }
                Text("TEMPLE RUN").font(.system(size:landscape ? 29 : 37,weight:.black,design:.serif)).foregroundStyle(gold).shadow(color:.black,radius:3,x:0,y:2)
                Text(game.state.phase == .dead ? "探索结束" : game.state.phase == .paused ? "古庙休息站" : "神庙逃亡").font(.headline).foregroundStyle(.white)
                if game.state.phase == .dead {
                    Text(game.state.deathReason).font(.subheadline).foregroundStyle(.white.opacity(0.9)).multilineTextAlignment(.center).accessibilityIdentifier("runner.result")
                    Text("\(Int(game.state.distance)) 米 · \(game.score.formatted()) 分 · \(game.state.coinsEarned) 金币").font(.caption.bold()).foregroundStyle(gold)
                } else { Text(game.preferTilt ? "倾斜移位 · 上滑跳跃 · 下滑滑行 · 转角左右滑动" : "左右移位 · 上滑跳跃 · 下滑滑行 · 转角左右滑动").font(.caption).foregroundStyle(.white.opacity(0.8)).multilineTextAlignment(.center) }
                Button { if game.state.phase == .paused { game.resume() } else { game.start() } } label: {
                    Text(game.state.phase == .paused ? "继续奔跑" : "开始逃亡").font(.system(size:20,weight:.heavy,design:.rounded)).foregroundStyle(Color(red:0.20,green:0.13,blue:0.05))
                        .frame(width:240,height:48).background(gold.gradient,in:RoundedRectangle(cornerRadius:11)).shadow(color:.black.opacity(0.35),radius:4,y:3)
                }.buttonStyle(.plain).accessibilityIdentifier("runner.start")
                HStack(spacing:20) {
                    Button("升级商店") { shop=true }.accessibilityIdentifier("runner.shop")
                    Button("操作说明") { help=true }.accessibilityIdentifier("runner.help")
                    if game.state.phase == .paused { Button("重新开始") { restart=true } }
                }.font(.system(size:13,weight:.semibold)).foregroundStyle(gold)
                Text("最高 \(game.profile.bestScore.formatted()) 分 · \(Int(game.profile.bestDistance)) 米").font(.caption).foregroundStyle(.white.opacity(0.65))
            }.padding(landscape ? 16 : 24).frame(maxWidth:460).background(.black.opacity(0.58),in:RoundedRectangle(cornerRadius:18))
                .overlay(RoundedRectangle(cornerRadius:18).stroke(gold.opacity(0.45),lineWidth:2).allowsHitTesting(false)).padding(.horizontal,20)
        }
    }
    private var shopView:some View {
        NavigationStack {
            ScrollView {
                VStack(spacing:16) {
                    Label("\(game.profile.wallet.formatted()) 金币",systemImage:"dollarsign.circle.fill").font(.title2.bold()).foregroundStyle(.brown).accessibilityIdentifier("runner.wallet")
                    Toggle("显示底部操作按钮",isOn:$showButtons).padding().background(.white,in:RoundedRectangle(cornerRadius:10))
                    Toggle("倾斜设备控制横向移动",isOn:Binding(get:{game.preferTilt},set:{_ in game.toggleTilt()})).padding().background(.white,in:RoundedRectangle(cornerRadius:10))
                    VStack(alignment:.leading,spacing:8) {
                        HStack { Text("倾斜灵敏度");Spacer();Text(String(format:"%.2f",game.tiltSensitivity)) }
                        Slider(value:Binding(get:{game.tiltSensitivity},set:{game.tiltSensitivity=$0;game.save()}),in:0.5...1.8)
                    }.padding().background(.white,in:RoundedRectangle(cornerRadius:10))
                    Text("关闭倾斜后，直道上的左右滑动可以移位；底部按钮可单独开启。").font(.caption).foregroundStyle(.secondary)
                    ForEach(RunPower.allCases,id:\.self) { power in upgradeRow(power.name,key:power.rawValue) }
                    upgradeRow("金币价值",key:"coinValue")
                    HStack {
                        Label("复活之翼 ×\(game.profile.wings)",systemImage:"bird.fill").font(.headline)
                        Spacer()
                        Button("500 金币") { _=game.buyWings() }.buttonStyle(.borderedProminent).tint(.brown).disabled(game.profile.wallet<500)
                    }.padding().background(.white,in:RoundedRectangle(cornerRadius:10))
                    Text("探险家").font(.title3.bold()).frame(maxWidth:.infinity,alignment:.leading)
                    ForEach(RunHero.allCases,id:\.self) { hero in
                        HStack {
                            Image(systemName:game.profile.hero == hero ? "checkmark.seal.fill" : "person.fill").foregroundStyle(.brown)
                            Text(hero.name).font(.subheadline.bold());Spacer()
                            Button(game.profile.unlocked.contains(hero) ? "使用" : "\(hero.cost) 金币") { _=game.buyHero(hero) }.buttonStyle(.bordered).tint(.brown)
                                .disabled(!game.profile.unlocked.contains(hero) && game.profile.wallet<hero.cost)
                        }.padding().background(.white,in:RoundedRectangle(cornerRadius:10))
                    }
                    Text("探索目标 · \(game.profile.goals.count) / \(RunGoal.all.count)").font(.title3.bold()).frame(maxWidth:.infinity,alignment:.leading)
                    ForEach(RunGoal.all) { goal in
                        HStack {
                            Image(systemName:game.profile.goals.contains(goal.id) ? "checkmark.circle.fill" : "circle").foregroundStyle(.brown)
                            Text(goal.title).font(.subheadline);Spacer();Text(goal.text).font(.caption).foregroundStyle(.secondary)
                        }.padding(.vertical,6)
                    }
                }.padding(20)
            }.background(Color(red:0.94,green:0.90,blue:0.75)).navigationTitle("古庙商店").navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement:.confirmationAction) { Button("完成") { shop=false } } }
        }.presentationDetents([.large])
    }
    private func upgradeRow(_ title:String,key:String) -> some View {
        HStack {
            VStack(alignment:.leading,spacing:5) { Text(title).font(.headline);Text("等级 \(game.profile.upgrades[key] ?? 0) / 5").font(.caption).foregroundStyle(.secondary) }
            Spacer()
            if let cost=game.upgradeCost(key) { Button("\(cost) 金币") { _=game.upgrade(key) }.buttonStyle(.borderedProminent).tint(.brown).disabled(game.profile.wallet<cost) }
            else { Text("已满级").font(.caption.bold()).foregroundStyle(.brown) }
        }.padding().background(.white,in:RoundedRectangle(cornerRadius:10))
    }
    private var rules:some View {
        RulesSheet(title:"逃离神庙",rules:[
            "夺走神像后，角色会自动向前跑。越跑越快；错过转角、落入断桥或撞上大型障碍都会结束探索。所有进度和金币保存在本机。",
            "向上滑动跳跃，向下滑动钻过横木。倾斜手机可以横向移位、拾取金币和绕开小树根或塌陷的半边道路；底部按钮可在商店中开启，用来辅助移位。转角靠近时左右滑动，金色箭头会提示方向。",
            "小树根或过早转弯会绊倒，并让恶魔猴子追近；八秒内再绊倒会被抓住。大树根和断桥需要跳跃，低横木需要下滑，火焰可以跳跃或下滑通过。",
            "金币磁铁能吸引道路上的金币；隐身护盾保护你通过障碍，但仍要手动转弯；加速冲刺会自动通过转角。超级金币一次奖励更多金币。完成目标会让初始 10 倍得分倍率逐步提高。",
            "复活之翼需要提前启用：双击屏幕或点击羽翼图标，在三十秒内遭遇危险会复活并获得短暂保护。初始提供一枚复活之翼；商店只使用游戏内金币。",
            "金币价值升级后，较远处会出现红色双倍币和蓝色三倍币。每收集一百枚金币填满一次奖励槽，绊倒会清空当前进度。商店可升级能力、购买复活之翼和解锁七位探险家。",
            "返回大厅、打开商店或进入后台会暂停。下次进入可以继续这一局；也可以重新探索。"
        ])
    }
}

struct TempleRunEmblem:View {
    var body:some View {
        Image(uiImage:UIImage(named:"run_idol.png") ?? UIImage()).resizable().scaledToFit().clipShape(RoundedRectangle(cornerRadius:8)).allowsHitTesting(false).accessibilityHidden(true)
    }
}
private final class RunAudio {
    static let shared=RunAudio()
    private var players:[String:AVAudioPlayer]=[:]
    private var current:AVAudioPlayer?
    func play(_ name:String,enabled:Bool) {
        guard enabled else { return }
        if players[name] == nil,let url=Bundle.main.url(forResource:"run_"+name,withExtension:"wav"),let player=try? AVAudioPlayer(contentsOf:url) {
            player.volume=0.45;player.prepareToPlay();players[name]=player
        }
        current?.stop();current=players[name];current?.currentTime=0;current?.play()
    }
    func stop() { current?.stop() }
}
