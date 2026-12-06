import SwiftUI

private func hopColor(_ rgb: Int) -> Color {
    Color(red:Double(rgb>>16)/255,green:Double(rgb>>8 & 255)/255,blue:Double(rgb & 255)/255)
}

struct HopStage {
    let state: HopState, flight: HopFlight?, arrival: HopArrival?, chargeStart: Double?, reduced: Bool
    private func shape(_ points: [CGPoint]) -> Path {
        Path { path in guard let first=points.first else { return }; path.move(to:first);for p in points.dropFirst() { path.addLine(to:p) };path.closeSubpath() }
    }
    private func oval(_ p:CGPoint,_ rx:Double,_ ry:Double) -> Path { Path(ellipseIn:CGRect(x:p.x-rx,y:p.y-ry,width:rx*2,height:ry*2)) }
    func draw(_ ctx: GraphicsContext, size:CGSize, time:Double) {
        let current=state.pads[state.pads.count-3], target=state.pads[state.pads.count-2]
        let scale=min(size.width/6.4,size.height/4.7,115), ground = -0.66
        let charge=min(1,max(0,(time-(chargeStart ?? time))/1.15))
        let progress=min(1,max(0,(time-(arrival?.time ?? time))/HopArrival.duration))
        let bounce=arrival == nil || reduced ? 0 : sin(.pi*progress*2)*exp(-4*progress)
        var center=(current.center+target.center)*0.5, pawn=state.standing, h=0.0, spin=0.0
        if let a=arrival, !reduced { let t=progress*progress*(3-2*progress); center=a.previousCenter+(center-a.previousCenter)*t }
        if let f=flight {
            let t=min(1,max(0,(time-f.start)/0.5));pawn=f.from+(f.to-f.from)*t
            h=4*t*(1-t)*(0.95+min(0.7,(f.to-f.from).length*0.21));spin=reduced ? 0 : 2*Double.pi*t*((f.to.x-f.from.x) >= (f.to.z-f.from.z) ? 1 : -1)
            if t==1 && f.landing == .miss { h = -pow(min(1,max(0,(time-f.start-0.5)/0.25)),2)*1.8 }
        }
        let palette=[0xE2D5D1,0xF5EDBA,0xD4E5DB,0xD8DBED],bg=hopColor(palette[(current.id/10)%4])
        ctx.fill(Path(CGRect(origin:.zero,size:size)),with:.color(bg))
        func project(_ p:HopPoint,_ y:Double) -> CGPoint {
            let d=p-center
            return CGPoint(x:size.width/2+(d.x-d.z)*scale*0.75,y:size.height*0.54-(d.x+d.z)*scale*0.405-y*scale)
        }
        // Project the directional shadow onto the floor first. All top faces are
        // then drawn over it; no shadow floats on top of a nearer platform.
        let pads=state.pads.filter { $0.id<=target.id }
        for pad in pads {
            let c=project(pad.center,ground), r=pad.radius, shift=CGPoint(x:-0.56*scale,y:0.20*scale)
            if pad.kind.round {
                ctx.fill(oval(.init(x:c.x+shift.x*0.62,y:c.y+shift.y*0.62),scale*(r*1.06+0.19),scale*r*0.62),with:.color(.black.opacity(0.15)))
            } else {
                let pts=[(-r,-r),(r,-r),(r,r),(-r,r)].map { project(pad.center+HopPoint(x:$0.0,z:$0.1),ground) }
                let back=pts.map { CGPoint(x:$0.x+shift.x,y:$0.y+shift.y) }
                ctx.fill(shape([pts[1],pts[0],back[0],back[3],back[2],pts[2]]),with:.color(.black.opacity(0.15)))
            }
        }
        let compression=flight == nil ? 0.24*charge+0.12*bounce : 0
        for pad in pads.reversed() {
            let isNew=arrival != nil && arrival!.gained>0 && pad.id==target.id && !reduced
            let top=(pad.id==current.id ? -compression : 0)+(isNew ? 0.65*pow(1-progress,3) : 0)
            func pt(_ x:Double,_ z:Double,_ y:Double) -> CGPoint { project(pad.center+HopPoint(x:x,z:z),y) }
            let r=pad.radius, bottom=ground+max(0,top), c=pt(0,0,top), corners=[(-r,-r),(r,-r),(r,r),(-r,r)]
            func ring(_ y:Double) -> [CGPoint] { corners.map { pt($0.0,$0.1,y) } }
            func faces(_ high:Double,_ low:Double,_ left:Int,_ right:Int) {
                let a=ring(high),b=ring(low);ctx.fill(shape([a[3],a[0],b[0],b[3]]),with:.color(hopColor(left)));ctx.fill(shape([a[0],a[1],b[1],b[0]]),with:.color(hopColor(right)))
            }
            func topQuad(_ x:Double,_ z:Double,_ w:Double,_ d:Double,_ color:Color) {
                ctx.fill(shape([pt(x,z,top),pt(x+w,z,top),pt(x+w,z+d,top),pt(x,z+d,top)]),with:.color(color))
            }
            func drum(_ high:Double,_ low:Double,_ radius:Double,_ cap:Int,_ side:Int) {
                let a=pt(0,0,high),b=pt(0,0,low),rx=radius*1.061*scale,ry=radius*0.573*scale
                let shade=GraphicsContext.Shading.linearGradient(Gradient(colors:[hopColor(side),hopColor(cap),hopColor(side)]),startPoint:CGPoint(x:a.x-rx,y:0),endPoint:CGPoint(x:a.x+rx,y:0))
                ctx.fill(oval(b,rx,ry),with:shade);ctx.fill(Path(CGRect(x:a.x-rx,y:a.y,width:rx*2,height:max(0,b.y-a.y))),with:shade);ctx.fill(oval(a,rx,ry),with:.color(hopColor(cap)))
            }
            switch pad.kind {
            case .block:
                let tint=[(0xF6EFE5,0xC4BDB2,0xDED8CD),(0xF4D963,0xB7A94B,0xDEC450),(0xD9D9E8,0xABA6BD,0xC3BFD2)][pad.id%3]
                faces(top,bottom,tint.1,tint.2);faces(top-(top-bottom)*0.32,top-(top-bottom)*0.67,0x9D998F,0xB1ACA5);ctx.fill(shape(ring(top)),with:.color(hopColor(tint.0)))
            case .disc:
                if pad.id%3 == 0 { drum(top-0.12,bottom,r*0.61,0xCCC6C6,0xA9A4AD); drum(top,top-0.15,r,0xF6F3ED,0xD8D4CD) }
                else { drum(top,bottom,r,0x70AE71,0x447F55);ctx.fill(oval(pt(r*0.35,r*0.38,top),r*scale*0.11,r*scale*0.065),with:.color(hopColor(0x488853))) }
            case .drain:
                faces(top,bottom,0x50565C,0x69747A);faces(top-0.22,top-0.28,0xDCB633,0xF2CD4B);ctx.fill(shape(ring(top)),with:.color(hopColor(0x788087)))
                drum(top+0.025,top,r*0.9,0x535A61,0x444950)
                for i in -2...2 { for j in -2...2 where i*i+j*j<6 {ctx.fill(oval(pt(Double(i)*r*0.25,Double(j)*r*0.25,top+0.03),0.028*scale,0.018*scale),with:.color(.black.opacity(0.53))) } }
            case .cube:
                faces(top,bottom,0x343538,0x3D4041);ctx.fill(shape(ring(top)),with:.color(hopColor(0x424343)))
                let w=2*r/3,dy=(top-bottom)/3,inks=[0xF9CE48,0xDE643F,0x67A976,0x629BD4,0xE4E8E0,0xF49A46]
                for i in 0..<3 { for j in 0..<3 {
                    let x = -r+w*Double(i),z = -r+w*Double(j),y=top-dy*Double(j)
                    topQuad(x+0.018,z+0.018,w-0.036,w-0.036,hopColor(inks[(i+j*3+pad.id)%6]))
                    ctx.fill(shape([pt(x+0.02,-r,y-0.014),pt(x+w-0.02,-r,y-0.014),pt(x+w-0.02,-r,y-dy+0.014),pt(x+0.02,-r,y-dy+0.014)]),with:.color(hopColor(inks[(i*2+j+2)%6])))
                    ctx.fill(shape([pt(-r,x+0.02,y-0.014),pt(-r,x+w-0.02,y-0.014),pt(-r,x+w-0.02,y-dy+0.014),pt(-r,x+0.02,y-dy+0.014)]),with:.color(hopColor(inks[(i+j*2+3)%6])))
                } }
            case .shop:
                faces(top,bottom,0xD4C3AC,0xEEE0C7);ctx.fill(shape(ring(top)),with:.color(hopColor(0xADE0CF)))
                for i in 0..<5 {
                    let x = -r+2*r*Double(i)/5, w=2*r/5
                    ctx.fill(shape([pt(x,-r,top-0.08),pt(x+w,-r,top-0.08),pt(x+w,-r-0.11,top-0.23),pt(x,-r-0.11,top-0.23)]),with:.color(hopColor(i%2==0 ? 0xD25D52 : 0xFFEDD8)))
                    ctx.fill(shape([pt(x+0.035,-r,top-0.26),pt(x+w-0.035,-r,top-0.26),pt(x+w-0.035,-r,bottom+0.06),pt(x+0.035,-r,bottom+0.06)]),with:.color(hopColor(0x50767C)))
                }
            case .music:
                drum(top,bottom,r,0x494457,0x2F2C37)
                for ratio in [0.85,0.69,0.55] { ctx.stroke(oval(c,r*scale*1.061*ratio,r*scale*0.573*ratio),with:.color(.white.opacity(0.23)),lineWidth:1) }
                ctx.fill(oval(c,r*scale*0.32,r*scale*0.17),with:.color(hopColor(0xDF7966)));ctx.fill(oval(c,2,1),with:.color(.black))
            }
        }
        let support=pads.first(where:{$0.contains(pawn)}),level=support == nil ? ground : support?.id==current.id ? -compression : 0
        let foot=project(pawn,h-compression),shadow=project(pawn,level)
        ctx.fill(oval(.init(x:shadow.x-scale*(0.13+max(0,h)*0.26),y:shadow.y+0.05*scale),scale*0.22,scale*0.09),with:.color(.black.opacity(max(0.08,0.24-max(0,h)*0.07))))
        if let began=chargeStart,!reduced {
            let held=max(0,time-began)
            for i in 0..<6 {
                let t=(held*2.7+Double(i)/6).truncatingRemainder(dividingBy:1),a=Double(i)*2.4+held
                let p=CGPoint(x:foot.x+cos(a)*scale*0.48*(1-t),y:foot.y-scale*(0.16+0.24*t)+sin(a)*scale*0.11*(1-t))
                ctx.fill(oval(p,scale*0.020,scale*0.016),with:.color(.white.opacity(sin(t * .pi)*0.86)))
            }
        }
        var g=ctx;g.translateBy(x:foot.x,y:foot.y);g.scaleBy(x:scale,y:scale)
        if spin != 0 { g.translateBy(x:0,y:-0.40);g.rotate(by:.radians(spin));g.translateBy(x:0,y:0.40) }
        g.scaleBy(x:1+charge*0.25+bounce*0.08,y:1-charge*0.42-bounce*0.13)
        var body=Path();body.move(to:.init(x:-0.182,y:-0.055));body.addQuadCurve(to:.init(x:-0.111,y:-0.48),control:.init(x:-0.135,y:-0.29));body.addQuadCurve(to:.init(x:0.117,y:-0.48),control:.init(x:0,y:-0.61));body.addQuadCurve(to:.init(x:0.182,y:-0.055),control:.init(x:0.137,y:-0.28));body.addQuadCurve(to:.init(x:-0.182,y:-0.055),control:.init(x:0,y:0.054));body.closeSubpath()
        g.fill(body,with:.linearGradient(Gradient(colors:[hopColor(0x26243C),hopColor(0x4F486B),hopColor(0x302C47)]),startPoint:.init(x:-0.18,y:0),endPoint:.init(x:0.18,y:-0.08)))
        g.fill(oval(.init(x:0,y:-0.735),0.148,0.148),with:.radialGradient(Gradient(colors:[hopColor(0x79718E),hopColor(0x413B59),hopColor(0x252338)]),center:.init(x:0.046,y:-0.79),startRadius:0,endRadius:0.195))
        if let a=arrival,a.gained>0,progress<1 { ctx.draw(Text("+\(a.gained)").font(.headline.bold()).foregroundStyle(.white.opacity(1-progress)),at:.init(x:foot.x,y:foot.y-scale*(1.1+0.25*progress))) }
    }
}
