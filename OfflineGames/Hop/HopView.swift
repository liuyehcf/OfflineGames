import SwiftUI

struct HopView: View {
    @ObservedObject var game: HopGame
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var rules = false
    @State private var restart = false
    @GestureState private var touching = false
    private var now: Double { ProcessInfo.processInfo.systemUptime }
    private var resting: Bool { scenePhase == .active && !rules && !restart && !game.state.over && game.chargeStart == nil && game.flight == nil }

    var body: some View {
        ZStack {
            LinearGradient(colors:[Color(red:0.92,green:0.97,blue:0.96),Color(red:0.78,green:0.87,blue:0.88)],startPoint:.top,endPoint:.bottom).ignoresSafeArea()
            TimelineView(.animation(minimumInterval:1/60,paused:game.chargeStart == nil && game.flight == nil)) { _ in
                let time = now
                Canvas { ctx, size in draw(ctx,size,time) }
            }.contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance:0).updating($touching) { _,down,_ in down = true }
                    .onChanged { _ in game.press(at:now) }.onEnded { _ in game.release(at:now) })
                .onChange(of:touching) { _,down in if !down && game.chargeStart != nil { game.interrupt() } }
                .accessibilityElement(children:.ignore).accessibilityLabel("跳台，按住蓄力后松手").accessibilityIdentifier("hop.stage")
                .accessibilityAction { if game.chargeStart != nil { game.release(at:now) } else { game.press(at:now) } }
            VStack {
                HStack(alignment:.firstTextBaseline) {
                    Text("\(game.state.score)").font(.system(size:38,weight:.heavy,design:.rounded)).monospacedDigit().accessibilityIdentifier("hop.score")
                    Spacer(); Label("最高 \(game.state.best)",systemImage:"trophy.fill").font(.subheadline.bold())
                }; Spacer()
                Text(game.message).font(.subheadline.bold()).multilineTextAlignment(.center).padding(8)
            }.foregroundStyle(ArcadeStyle.ink).padding(.horizontal,22).allowsHitTesting(false)
            if game.state.over {
                VStack(spacing:14) { Text("这次跳了 \(game.state.jumps) 个平台").font(.headline); Text("\(game.state.score) 分").font(.largeTitle.bold()); Button("再跳一次") { game.restart() }.buttonStyle(.borderedProminent).accessibilityIdentifier("hop.retry") }
                    .padding(26).background(.regularMaterial,in:RoundedRectangle(cornerRadius:20))
            }
        }.navigationTitle("跳一跳").navigationBarTitleDisplayMode(.inline).toolbar(.visible,for:.navigationBar)
        .toolbar {
            Button { game.interrupt(); rules = true } label: { Image(systemName:"questionmark.circle") }.accessibilityLabel("跳一跳规则")
            Button { game.interrupt(); restart = true } label: { Image(systemName:"arrow.clockwise") }.accessibilityLabel("重新开始")
        }
        .sheet(isPresented:$rules) { RulesSheet(title:"跳一跳",rules:["按住跳台画面蓄力，松手起跳。按得越久跳得越远；落在原平台不计分，落空则结束。", "跳到下一块得 1 分。连续跳中中心依次得 2、4、6 分，单跳最高 32 分。", "遇到井盖、魔方、便利店或唱片，站稳后稍等两秒会有额外奖励。每座平台只能领一次。", "中途退出或切到后台会回到最近一次站稳的位置。"] ) }
        .confirmationDialog("重新开始本局？最高分将保留。",isPresented:$restart) { Button("重新开始",role:.destructive) { game.restart() } }
        .task(id:game.flight?.start) {
            guard let f = game.flight else { return }
            do { try await Task.sleep(for:.seconds(max(0,f.duration-(now-f.start)))) } catch { return }
            game.land(f)
        }
        .task(id:"\(game.current.id)-\(resting)") {
            guard resting, game.current.kind.bonus>0, !game.state.bonusClaimed else { return }
            let id = game.current.id
            do { try await Task.sleep(for:.seconds(2)) } catch { return }; game.claimBonus(on:id)
        }
        .onChange(of:scenePhase) { _,phase in if phase != .active { game.interrupt() } }.onDisappear { game.interrupt() }
    }

    private func draw(_ ctx: GraphicsContext,_ size: CGSize,_ time: Double) {
        let current = game.current, target = game.target, flight = game.flight
        var center = (current.center+target.center)*0.5, pawn = game.state.standing, height = 0.0, angle = 0.0
        let charge = min(1,max(0,(time-(game.chargeStart ?? time))/1.15))
        if let f = flight {
            let t = min(1,max(0,(time-f.start)/0.5))
            pawn = f.from+(f.to-f.from)*t; height = 4*t*(1-t)*1.35
            if !reduceMotion { angle = 2*Double.pi*t*(f.to.x>f.from.x ? 1 : -1) }
            if t == 1 && f.landing == .miss { height = -pow(min(1,(time-f.start-0.5)/0.25),2)*2 }
            if f.landing == .next, let following = game.state.pads.last {
                let end = (target.center+following.center)*0.5
                center = center+(end-center)*(t*t*(3-2*t))
            }
        }
        let scale = min(size.width/5.7,size.height/4.8,100)
        func project(_ p: HopPoint,_ h: Double = 0) -> CGPoint {
            let d = p-center
            return CGPoint(x:size.width/2+(d.x-d.z)*scale*0.74,y:size.height*0.57-(d.x+d.z)*scale*0.37-h*scale)
        }
        func polygon(_ points: [CGPoint]) -> Path { Path { p in guard let first = points.first else { return }; p.move(to:first); for point in points.dropFirst() { p.addLine(to:point) }; p.closeSubpath() } }
        func ellipse(_ c: CGPoint,_ rx: CGFloat,_ ry: CGFloat) -> Path { Path(ellipseIn:.init(x:c.x-rx,y:c.y-ry,width:2*rx,height:2*ry)) }
        for pad in game.state.pads.reversed() where pad.id <= target.id || flight?.landing == .next {
            let r = pad.radius, h = pad.id == current.id ? -0.18*charge : 0, c = project(pad.center,h)
            let color: Color = switch pad.kind { case .disc: .teal; case .shop: .orange; case .cube: .blue; case .drain: .gray; case .music: .indigo; case .block: .mint }
            let offsets = [(-r,-r),(r,-r),(r,r),(-r,r)]
            let top = offsets.map { project(pad.center+HopPoint(x:$0.0,z:$0.1),h) }
            let base = offsets.map { project(pad.center+HopPoint(x:$0.0,z:$0.1),-0.42) }
            ctx.fill(ellipse(project(pad.center+HopPoint(x:0.1,z:-0.13),-0.48),r*scale*1.08,r*scale*0.50),with:.color(.black.opacity(0.1)))
            if pad.kind.round {
                let rx = r*scale*1.047, ry = r*scale*0.523, bottom = project(pad.center,-0.42)
                ctx.fill(ellipse(bottom,rx,ry),with:.color(color)); ctx.fill(Path(CGRect(x:c.x-rx,y:c.y,width:2*rx,height:bottom.y-c.y)),with:.color(color))
                ctx.fill(ellipse(c,rx,ry),with:.color(color)); ctx.fill(ellipse(c,rx,ry),with:.color(.white.opacity(0.42)))
                ctx.stroke(ellipse(c,rx*0.42,ry*0.42),with:.color(.white.opacity(0.85)),lineWidth:2)
            } else {
                ctx.fill(polygon([top[0],top[1],base[1],base[0]]),with:.color(color)); ctx.fill(polygon([top[3],top[0],base[0],base[3]]),with:.color(color)); ctx.fill(polygon([top[3],top[0],base[0],base[3]]),with:.color(.black.opacity(0.16)))
                ctx.fill(polygon(top),with:.color(color)); ctx.fill(polygon(top),with:.color(.white.opacity(0.48)))
                let mark = top.map { CGPoint(x:c.x+($0.x-c.x)*0.35,y:c.y+($0.y-c.y)*0.35) }
                ctx.stroke(polygon(mark),with:.color(.white.opacity(0.9)),lineWidth:2)
            }
            if pad.kind.bonus>0 {
                let symbol = switch pad.kind { case .shop: "storefront.fill"; case .music: "music.note"; case .drain: "circle.grid.3x3.fill"; default: "square.grid.3x3.fill" }
                ctx.draw(ctx.resolve(Image(systemName:symbol)),in:.init(x:c.x-10,y:c.y-6,width:20,height:12))
            }
        }
        let base = project(pawn,height-0.18*charge), width = scale*(0.24+0.08*charge), body = scale*(0.49-0.23*charge)
        ctx.fill(ellipse(project(pawn),width*0.9,width*0.36),with:.color(.black.opacity(0.18)))
        var local = ctx; local.translateBy(x:base.x,y:base.y-body*0.55); local.rotate(by:.radians(angle)); local.translateBy(x:0,y:body*0.55)
        let dark = Color(red:0.18,green:0.16,blue:0.28)
        local.fill(Path(roundedRect:CGRect(x:-width/2,y:-body,width:width,height:body),cornerRadius:width*0.39),with:.color(dark))
        local.fill(ellipse(.init(x:0,y:-body-width*0.39),width*0.49,width*0.49),with:.color(dark))
        local.fill(ellipse(.init(x:-width*0.15,y:-body-width*0.55),width*0.10,width*0.07),with:.color(.white.opacity(0.75)))
    }
}
