import SwiftUI

enum TowerCue:String,CaseIterable { case release, align, thud, miss, roof }

private enum TowerConfirmation: Identifiable {
    case discard, replace(Int)
    var id:Int { switch self { case .discard: -1;case .replace(let lot):lot } }
}

struct TowerView: View {
    @ObservedObject var game:TowerGame
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduced
    @StateObject private var audio=GameCueBank<TowerCue>(prefix:"tower_")
    @AppStorage("tower.sound") private var sound=true
    @State private var help=false
    @State private var confirmation:TowerConfirmation?
    @State private var inspected:Int?
    private var now:Double { ProcessInfo.processInfo.systemUptime }
    private let navy=Color(red:0.12,green:0.22,blue:0.36)
    var body:some View {
        ZStack {
            LinearGradient(colors:[Color(red:0.76,green:0.88,blue:0.91),Color(red:0.98,green:0.92,blue:0.74)],startPoint:.top,endPoint:.bottom).ignoresSafeArea()
            switch game.screen {
            case .home:
                ScrollView { VStack(spacing:16) {
                    ZStack(alignment:.bottomLeading) {
                        Canvas { ctx,size in
                            var preview=TowerRun(kind:.blue,cityMode:false);preview.height=5
                            preview.floors=(1...5).map { TowerFloor(number:$0,x:Double($0%2)*0.055) }
                            TowerStage(run:preview,time:0.45,reduced:true).draw(ctx,size)
                        }
                        Text("一 键 施 工").font(.caption2.bold()).foregroundStyle(.white).padding(6).background(navy,in:Capsule()).padding(8)
                    }.frame(height:140).clipShape(RoundedRectangle(cornerRadius:12))
                    Text("都市摩天楼").font(.system(size:32,weight:.black,design:.rounded));Text("CITY  BLOXX").font(.system(.caption,design:.monospaced).bold()).tracking(3)
                    Text("最高 \(game.state.bestHeight) 层   ·   最多 \(game.state.bestResidents) 人入住").font(.subheadline)
                    if game.state.run != nil || game.state.pending != nil {
                        Button(game.state.pending != nil ? "为新楼选址" : "继续上次施工") { game.resume(at:now) }.accessibilityIdentifier("tower.resume")
                        Button("放弃这一栋",role:.destructive) { confirmation = .discard }
                    } else {
                        Button("快速叠楼") { _=game.start(.blue,city:false,at:now) }.accessibilityIdentifier("tower.quick")
                        Button("建设城市 · \(game.state.city.population) 人") { game.openCity() }.accessibilityIdentifier("tower.city")
                    }
                }.padding(24).frame(maxWidth:520).frame(maxWidth:.infinity) }.scrollBounceBehavior(.basedOnSize)
            case .city,.placement: city
            case .construction,.paused,.result:
                if let r=game.state.run {
                    TimelineView(.animation(minimumInterval:1/60,paused:game.screen != .construction)) { _ in
                        let t=game.elapsed(at:now)
                        Canvas { ctx,size in TowerStage(run:r,time:t,reduced:reduced).draw(ctx,size) }
                    }.contentShape(Rectangle()).onTapGesture { release() }
                    .accessibilityElement(children:.ignore).accessibilityLabel("点击松开吊钩").accessibilityAddTraits(.isButton).accessibilityAction { release() }.accessibilityIdentifier("tower.stage")
                    TowerStatus(run:r,playing:game.screen == .construction,elapsed:{ game.elapsed(at:now) })
                        .padding(.horizontal,10).padding(.vertical,7).allowsHitTesting(false)
                    if game.screen != .construction {
                        VStack(spacing:12) {
                            Text(game.screen == .paused ? "施工暂停" : r.roof ? "新楼封顶" : "施工结束").font(.title.bold())
                            Text("\(r.height) 层 · \(r.residents) 位居民").accessibilityIdentifier("tower.summary")
                            if game.screen == .paused {
                                Button("继续施工") { game.resume(at:now) }.accessibilityIdentifier("tower.continue")
                                Button("放弃这一栋",role:.destructive) { confirmation = .discard }
                            } else { Button(r.cityMode && r.height>0 ? "到地图选址" : "完成") { game.finish() }.accessibilityIdentifier("tower.finish") }
                        }.padding(22).background(.regularMaterial,in:RoundedRectangle(cornerRadius:16))
                    }
                }
            }
        }.buttonStyle(.borderedProminent).tint(navy)
        .navigationTitle("都市摩天楼").navigationBarTitleDisplayMode(.inline).toolbar(.visible,for:.navigationBar)
        .toolbar {
            if game.screen == .construction { Button { game.pause(at:now);audio.stop() } label:{Image(systemName:"pause.fill")}.accessibilityLabel("暂停施工").accessibilityIdentifier("tower.pause") }
            Menu {
                Button(sound ? "关闭音效" : "开启音效") { sound.toggle();if !sound {audio.stop()} }
                Button("玩法说明") { game.pause(at:now);audio.stop();help=true }
                Button("摩天楼主菜单") { game.home(at:now);audio.stop() }
                Button("返回游戏大厅") { game.home(at:now);audio.stop();dismiss() }
            } label:{Image(systemName:"ellipsis.circle")}.accessibilityLabel("摩天楼菜单")
        }
        .sheet(isPresented:$help) { RulesSheet(title:"都市摩天楼",rules:["看准吊臂摆动，轻点场地或按键盘 5 释放楼层。楼块至少压住下层约一半才会落稳；落点越偏，楼身晃动越大。错过楼顶三次结束施工。", "快速叠楼不限层数。完美对齐可延长连击时间，在计时条消失前继续落层能吸引更多居民。", "建设城市：蓝、红、绿、金四种楼分别叠到 10、20、30、40 层，再吊上屋顶。成功封顶奖励人口；提前用完机会，可安置已建成的楼层。", "在 5×5 地图选址：蓝楼不限；红楼旁要有蓝楼；绿楼旁要有红、蓝楼；金楼旁要有红、绿、蓝楼。只计算上下左右四邻。替换旧楼时总人口按差额更新。", "离开或进入后台自动暂停施工，当前楼、连击剩余时间和城市都保存在本机。"] ) }
        .alert(item:$confirmation) { choice in
            switch choice {
            case .discard:
                return Alert(title:Text("放弃当前这栋楼？"),message:Text("已入住的城市建筑不会改变。"),primaryButton:.destructive(Text("确认放弃")) { game.discard() },secondaryButton:.cancel(Text("取消")))
            case .replace(let lot):
                return Alert(title:Text("替换地块\(lot+1)上的旧楼？"),message:Text("新楼居民将迁入，旧楼居民将迁出。"),primaryButton:.destructive(Text("替换")) { _=game.place(at:lot) },secondaryButton:.cancel(Text("取消")))
            }
        }
        .task(id:game.screen == .construction ? game.state.run?.drop?.id : nil) {
            guard game.screen == .construction,let d=game.state.run?.drop else { return }
            let remaining=max(0,d.time+d.duration-game.elapsed(at:now))
            do { try await Task.sleep(for:.seconds(remaining)) } catch { return }
            if game.settle(d,at:now),let r=game.state.run { audio.play(d.miss ? .miss : r.roof ? .roof : r.chain>0 ? .align : .thud,enabled:sound);ArcadeStyle.feedback(d.miss ? .medium : .light) }
        }
        .background { if game.screen == .construction { Button("放下楼层") { release() }.keyboardShortcut("5",modifiers:[]).opacity(0).accessibilityHidden(true) } }
        .onAppear { if sound { audio.prepare() } }
        .onChange(of:phase) { _,p in if p != .active { game.pause(at:now);audio.stop() } }
        .onDisappear { game.home(at:now);audio.stop() }
    }
    private func release() { if game.release(at:now) { audio.play(.release,enabled:sound) } }
    private var city:some View {
        ScrollView { VStack(spacing:12) {
            Text("城市人口  \(game.state.city.population)").font(.title2.bold()).accessibilityIdentifier("tower.population")
            if let b=game.state.pending { Text("将\(b.kind.name)（\(b.residents)人）放在亮起的地块").font(.subheadline.bold()) }
            else if let i=inspected {
                Text(game.state.city.lots[i].map { "地块 \(i+1) · \($0.kind.name) · \($0.floors) 层 · \($0.residents) 人" } ?? "地块 \(i+1) · 待开发空地").font(.subheadline)
            } else { Text("市政规划图 · 选择一种建筑开始施工").font(.subheadline) }
            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:5),count:5),spacing:5) {
                ForEach(0..<25,id:\.self) { i in
                    let lot=game.state.city.lots[i],legal=game.state.pending.map { game.state.city.permits($0.kind,at:i) } ?? false
                    Button {
                        if game.state.pending == nil { inspected=i;return }
                        guard legal else { return };if lot != nil { confirmation = .replace(i) } else { _=game.place(at:i) }
                    } label:{ VStack(spacing:1) {
                        TowerLotDrawing(building:lot,highlighted:legal).frame(height:36)
                        Text(lot.map { "\($0.residents)人" } ?? "\(i+1)").font(.caption2.monospacedDigit())
                    }.frame(maxWidth:.infinity,minHeight:41).foregroundStyle(navy)
                        .background(legal ? Color(red:0.99,green:0.87,blue:0.41) : Color(red:0.77,green:0.84,blue:0.56))
                        .overlay { Rectangle().strokeBorder(navy.opacity(0.55),lineWidth:1).allowsHitTesting(false) } }
                    .buttonStyle(.plain).disabled(game.state.pending != nil && !legal).accessibilityLabel("地块\(i+1)，\(lot?.kind.name ?? "空地")").accessibilityIdentifier("tower.lot.\(i)")
                }
            }.padding(6).background(Color(red:0.31,green:0.38,blue:0.36))
            if game.state.pending == nil {
                ForEach(TowerKind.allCases,id:\.self) { kind in
                    Button { _=game.start(kind,city:true,at:now) } label:{ HStack { Image(systemName:"building.2.fill").foregroundStyle(kind.wall);Text(kind.name);Spacer();Text(game.state.city.population<kind.unlock ? "\(kind.unlock) 人解锁" : "\(kind.goal) 层").font(.caption) } }.disabled(!game.canBuild(kind)).accessibilityIdentifier("tower.build."+kind.rawValue)
                }
            } else { Button("放弃待安置楼房",role:.destructive) {confirmation = .discard} }
            Button("返回主菜单") { game.home(at:now) }.buttonStyle(.bordered)
        }.padding(14).frame(maxWidth:500).frame(maxWidth:.infinity) }
    }
}

private struct TowerStatus: View {
    let run:TowerRun, playing:Bool, elapsed:()->Double
    private let ink=Color(red:0.14,green:0.19,blue:0.24)
    private let gold=Color(red:1,green:0.82,blue:0.33)
    private let paper=Color(red:1,green:0.95,blue:0.77)

    var body:some View {
        VStack(spacing:5) {
            if playing && run.comboEnd>0 {
                TimelineView(.periodic(from:.now,by:0.08)) { _ in
                    let left=min(1,max(0,(run.comboEnd-elapsed())/5))
                    if left>0 {
                        HStack(spacing:4) {
                            Image(systemName:"star.fill").foregroundStyle(gold)
                            ZStack(alignment:.leading) {
                                Rectangle().fill(ink.opacity(0.7)).frame(width:126,height:7)
                                Rectangle().fill(gold).frame(width:126*left,height:5)
                            }.overlay { Rectangle().strokeBorder(paper,lineWidth:1) }
                            Text("×\(run.chain)").foregroundStyle(paper)
                        }.font(.system(.caption2,design:.monospaced).bold())
                            .padding(.horizontal,6).padding(.vertical,4).background(ink)
                            .accessibilityElement(children:.ignore).accessibilityLabel("连击倒计时")
                    }
                }
            }
            Spacer(minLength:0)
            HStack(alignment:.bottom,spacing:5) {
                Label(run.cityMode ? "\(run.height)/\(run.kind.goal) 层" : "\(run.height) 层",systemImage:"building.fill")
                    .padding(.horizontal,6).padding(.vertical,3).background(paper).foregroundStyle(ink)
                    .overlay { Rectangle().strokeBorder(ink,lineWidth:1) }
                    .accessibilityElement(children:.ignore).accessibilityLabel("\(run.height) 层").accessibilityIdentifier("tower.height")
                VStack(spacing:1) {
                    ForEach((0..<3).reversed(),id:\.self) { i in
                        Rectangle().fill(i<run.lives ? run.kind.trim : ink)
                            .frame(width:9,height:6).overlay { Rectangle().strokeBorder(ink,lineWidth:1) }
                    }
                }.accessibilityElement(children:.ignore).accessibilityLabel("剩余 \(run.lives) 次机会")
                Spacer(minLength:0)
                Label("\(run.residents)",systemImage:"person.fill").padding(.horizontal,6).padding(.vertical,3)
                    .background(ink).foregroundStyle(paper).overlay { Rectangle().strokeBorder(gold,lineWidth:1) }
                    .accessibilityLabel("\(run.residents) 位居民")
            }.font(.system(.caption,design:.monospaced).bold())
            Text(run.message).font(.caption2.bold()).multilineTextAlignment(.center).lineLimit(2)
                .foregroundStyle(paper).padding(.horizontal,6).padding(.vertical,3).background(ink)
        }
    }
}
