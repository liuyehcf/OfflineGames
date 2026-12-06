import SwiftUI

private extension Color {
    init(tower rgb: UInt32) {
        self.init(red:Double(rgb >> 16)/255,green:Double((rgb >> 8) & 255)/255,blue:Double(rgb & 255)/255)
    }
}

extension TowerKind {
    var wall:Color {
        switch self {
        case .blue: Color(tower:0x329cb7)
        case .red: Color(tower:0xb23c2d)
        case .green: Color(tower:0x75a52e)
        case .gold: Color(tower:0xcc8826)
        }
    }
    var trim:Color {
        switch self {
        case .blue: Color(tower:0xa3e1d4)
        case .red: Color(tower:0xff9850)
        case .green: Color(tower:0xc8e769)
        case .gold: Color(tower:0xffd266)
        }
    }
}

struct TowerStage {
    let run: TowerRun, time: Double, reduced: Bool
    private static let spriteWidth = 32.0, spriteHeight = 29.0

    // Early Java footage: roughly 29–31 sprite pixels across a 190-pixel screen crop.
    // Height caps the scale in landscape so there is still room to release and watch the drop.
    static func floorWidth(in size:CGSize) -> Double { min(size.width*0.16,size.height*0.18) }

    func draw(_ context:GraphicsContext,_ size:CGSize) {
        let scale=Self.floorWidth(in:size)/Self.spriteWidth
        guard scale>0 else { return }
        var ctx=context
        ctx.scaleBy(x:scale,y:scale)
        let p=TowerPaint(context:ctx),w=size.width/scale,h=size.height/scale
        let fw=Self.spriteWidth,fh=Self.spriteHeight
        let step=min(1,max(0,(time-run.landedAt)/0.26))
        let movesCamera=run.landedAt>=0 && !run.roof && !reduced
        let blend=movesCamera ? step*step*(3-2*step) : 1
        let levels=Double(run.height)-(run.height>0 ? 1-blend : 0)
        let lift=max(0,levels*fh-h*0.28),ground=h*0.87+lift
        let previousX=run.floors.dropLast().last?.x ?? 0
        let cx=w/2-(previousX+(run.topX-previousX)*blend)*fw
        let landing=ground-Double(run.height)*fh
        landscape(p,width:w,height:h,ground:ground,lift:lift,levels:levels)

        for f in run.floors {
            let y=ground-Double(f.number-1)*fh
            if y>0 && y<h+fh {
                floor(p,x:cx+(f.x+run.sway(f.number,at:time))*fw,y:y,roof:false)
            }
        }
        if run.roof { floor(p,x:cx+run.top(at:time)*fw,y:landing,roof:true) }
        guard !run.finished else { return }

        let pivot=CGPoint(x:cx+run.topX*fw,y:-2+max(0,1.5-levels)*h*0.072)
        let restY=max(h*0.41,landing-h*0.28)
        let craneX=run.crane(at:time)
        func swing(_ x:Double) -> Double { max(-1,min(1,(x-run.topX)/run.swingAmplitude)) }
        func height(_ s:Double) -> Double { restY-s*s*7 }
        let s=swing(craneX),hook=CGPoint(x:cx+craneX*fw,y:height(s)-fh-5)
        crane(p,pivot:pivot,hook:hook,width:w,holding:run.drop==nil)

        if let d=run.drop {
            let t=min(1,max(0,(time-d.time)/TowerRun.fallDuration)), start=height(swing(d.x))
            let beyond=max(0,time-d.time-TowerRun.fallDuration)
            let side=d.x>=run.top(at:d.time+TowerRun.fallDuration) ? 1.0 : -1.0
            let x=d.x+(d.miss ? side*beyond*2.4 : 0)
            let y=start+(landing-start)*t*t+(d.miss ? pow(beyond/0.47,1.65)*h*0.67 : 0)
            let angle=swing(d.x)*0.23*(1-t)+(d.miss ? side*beyond*4 : 0)
            floor(p,x:cx+x*fw,y:y,roof:run.hoistingRoof,angle:angle)
        } else {
            floor(p,x:hook.x,y:height(s),roof:run.hoistingRoof,angle:s*0.23)
        }
        if run.landedAt>=0,time-run.landedAt<0.9,!reduced {
            let t=max(0,(time-run.landedAt)/0.9), x=cx+run.top(at:time)*fw
            let side=run.height.isMultiple(of:2) ? 1.0 : -1.0
            resident(p,x:x+side*(67-48*t),y:landing+8-28*sin(t * .pi/2),blue:side>0)
            if run.chain>0 { spark(p,x:x-side*(15+13*t),y:landing+4*(1-t)-16*t,opacity:1-t) }
        }
    }

    private func crane(_ p:TowerPaint,pivot:CGPoint,hook:CGPoint,width:Double,holding:Bool) {
        let gold=Color(tower:0xe2a34f),edge=Color(tower:0x655041),cable=Color(tower:0x1d3149)
        if pivot.y>=0 {
            let reach=min(width-pivot.x,54)
            p.rect(pivot.x-4,pivot.y-4,reach+8,5,edge)
            p.rect(pivot.x-3,pivot.y-4,reach+6,2,gold)
            for i in 0..<6 {
                let x=pivot.x+Double(i)*8
                p.line(x,pivot.y-9,x+6,pivot.y-3,gold,1)
            }
            p.rect(pivot.x-3,pivot.y-2,6,5,Color(tower:0xf2c46b))
        }
        p.line(pivot.x,pivot.y,hook.x,hook.y,cable,1.7)
        p.rect(hook.x-2,hook.y-1,4,4,Color(tower:0x9e9b8d))
        p.line(hook.x,hook.y+1,hook.x-1,hook.y+4,Color(tower:0xe6d0a0),1.3)
        p.line(hook.x-1,hook.y+4,hook.x+2,hook.y+5,cable,1.5)
        if holding { p.rect(hook.x-2,hook.y+4,4,2,gold) }
    }

    private func floor(_ p:TowerPaint,x:Double,y:Double,roof:Bool,angle:Double=0) {
        var g=p.context
        g.translateBy(x:x,y:y-Self.spriteHeight)
        g.rotate(by:.radians(angle))
        g.translateBy(x:0,y:Self.spriteHeight)
        let tile=TowerPaint(context:g),trim=run.kind.trim,wall=run.kind.wall
        let edge=Color(tower:0x242834),glass=Color(tower:0x214359)
        if roof {
            tile.poly([(-16,-3),(-16,-8),(-3,-28),(3,-28),(16,-8),(16,-3)],edge)
            tile.poly([(-14,-7),(0,-25),(14,-7)],wall)
            tile.poly([(0,-25),(14,-7),(5,-7)],.black.opacity(0.32))
            tile.rect(-15,-7,30,5,trim);tile.rect(-16,-2,32,2,edge)
            return
        }
        tile.rect(-16,-29,32,29,edge)
        tile.rect(-15,-27,30,26,wall)
        tile.rect(12,-26,3,24,.black.opacity(0.25))
        tile.rect(-15,-28,30,3,trim)
        tile.rect(-15,-26,2,24,trim.opacity(0.72))
        tile.rect(-15,-5,30,3,trim)
        tile.rect(-13,-24,26,2,.black.opacity(0.28))
        for wx in [-11.0,2.0] {
            tile.rect(wx,-22,10,16,edge)
            tile.rect(wx+1,-21,8,13,glass)
            tile.rect(wx+1,-21,7,2,Color(tower:0x93c1d4))
            tile.rect(wx+1,-17,8,1,Color(tower:0x6299b1))
            tile.rect(wx+2,-20,2,10,Color(tower:0x6299b1))
            tile.rect(wx,-8,10,1,trim)
        }
        tile.rect(-12,-2,24,1,.black.opacity(0.36))
    }

    private func landscape(_ p:TowerPaint,width w:Double,height h:Double,ground:Double,lift:Double,levels:Double) {
        let sky=Gradient(colors:[Color(tower:0x79b6e4),Color(tower:0x8fcae9),Color(tower:0x67aadd)])
        let night=min(1,max(0,(levels-35)/88))
        p.context.fill(Path(CGRect(x:0,y:0,width:w,height:h)),with:.linearGradient(sky,startPoint:.zero,endPoint:.init(x:0,y:h)))
        let highAir=min(1,max(0,(levels-9)/22))
        if highAir>0 { p.rect(0,0,w,h,Color(tower:0x427fcf).opacity(highAir*0.52)) }
        if night>0 {
            let space=Gradient(colors:[Color(tower:0x292244).opacity(night),Color(tower:0x273863).opacity(night)])
            p.context.fill(Path(CGRect(x:0,y:0,width:w,height:h)),with:.linearGradient(space,startPoint:.zero,endPoint:.init(x:0,y:h)))
            for i in 0..<21 {
                let x=Double((i*83+48)%223)/223*w,y=Double((i*71+19)%199)/199*h
                p.rect(x,y,i%5==0 ? 2 : 1,1,Color(tower:0xdde4fc).opacity(night*0.70))
            }
        }
        if night<0.9 {
            let drift=min(h*0.75,lift*0.12)
            for i in 0..<5 {
                let x=(Double(i)*0.29+0.13).truncatingRemainder(dividingBy:1)*w,y=(0.25+Double((i*3)%5)*0.13)*h+drift
                let fade=(1-night)*0.8
                p.rect(x-12,y+1,24,2,Color(tower:0xb9ddeb).opacity(fade))
                p.rect(x-9,y-1,17,2,Color(tower:0xe3f1ed).opacity(fade))
                p.rect(x-3,y-3,6,2,Color(tower:0xf1f7ef).opacity(fade))
            }
            skyline(p,width:w,height:h,ground:ground,lift:lift,levels:levels)
        }
        if ground<h {
            p.rect(0,ground-2,w,4,Color(tower:0x6f983f))
            p.rect(0,ground+2,w,5,Color(tower:0xa0b65f))
            p.rect(0,ground+7,w,h-ground,Color(tower:0x7d7850))
            p.rect(w*0.26,ground,w*0.48,4,Color(tower:0xc2bea1))
            p.rect(w*0.26,ground+4,w*0.48,2,Color(tower:0x5d6254))
            for i in 0..<5 { p.rect(w*(0.10+0.18*Double(i)),ground+12,7,1,Color(tower:0xa79a6d)) }
        }
    }

    private func skyline(_ p:TowerPaint,width w:Double,height h:Double,ground:Double,lift:Double,levels:Double) {
        let fade=1-min(1,max(0,(levels-14)/23))
        guard fade>0 else { return }
        let base=ground-min(lift*0.22,h*0.24)
        let distant=[0x78a9bf,0x98bed0,0x67a1c0,0x85b3ca].map { Color(tower:UInt32($0)).opacity(fade*0.85) }
        let near=[0x71959d,0x8daeb0,0x7e9397,0x99b3b3].map { Color(tower:UInt32($0)).opacity(fade) }
        for i in 0..<13 {
            let x=(Double(i)*0.081-0.02)*w, top=base-h*(0.28+Double((i*17)%11)*0.057)
            p.rect(x,top,w*0.045,base-top,distant[i%4])
            p.rect(x+w*0.036,top,w*0.009,base-top,Color(tower:0xc8e0df).opacity(fade*0.44))
        }
        for i in 0..<7 {
            let x=(Double(i)*0.151-0.023)*w, bw=w*(0.064+Double((i*3)%4)*0.018)
            let towerH=h*(0.17+Double((i*5+3)%9)*0.057), y=base-towerH
            p.rect(x,y,bw,towerH,near[i%4])
            p.rect(x+bw*0.14,y-5,bw*0.66,6,near[i%4])
            if i.isMultiple(of:2) { p.rect(x+bw*0.42,y-17,2,12,near[i%4]) }
            for j in 0..<3 { p.rect(x+3+Double(j)*bw*0.20,y+5,2,towerH*0.85,Color(tower:0xe3ece2).opacity(fade*0.19)) }
        }
    }

    private func resident(_ p:TowerPaint,x:Double,y:Double,blue:Bool) {
        let canopy=Color(tower:blue ? 0x23558a : 0xa13735),line=Color(tower:0x5b5454)
        p.poly([(x-6,y-8),(x-3,y-11),(x+3,y-11),(x+6,y-8)],canopy)
        p.line(x-6,y-8,x,y-2,line,0.65);p.line(x+6,y-8,x,y-2,line,0.65)
        p.rect(x-1,y-3,2,2,Color(tower:0xf6ce84));p.rect(x-1,y-1,2,4,canopy)
        p.line(x-1,y+3,x-2,y+5,line,0.8);p.line(x+1,y+3,x+2,y+5,line,0.8)
    }

    private func spark(_ p:TowerPaint,x:Double,y:Double,opacity:Double) {
        let gold=Color(tower:0xffdc6b).opacity(opacity)
        p.rect(x-3,y-1,7,2,gold);p.rect(x-1,y-3,2,7,gold)
    }
}

private struct TowerPaint {
    let context:GraphicsContext

    func rect(_ x:Double,_ y:Double,_ w:Double,_ h:Double,_ color:Color) {
        context.fill(Path(CGRect(x:x,y:y,width:w,height:h)),with:.color(color))
    }
    func poly(_ points:[(Double,Double)],_ color:Color) {
        var path=Path();path.addLines(points.map { CGPoint(x:$0.0,y:$0.1) });path.closeSubpath()
        context.fill(path,with:.color(color))
    }
    func line(_ x:Double,_ y:Double,_ endX:Double,_ endY:Double,_ color:Color,_ width:Double) {
        var path=Path();path.move(to:.init(x:x,y:y));path.addLine(to:.init(x:endX,y:endY))
        context.stroke(path,with:.color(color),lineWidth:width)
    }
}
