import SwiftUI

extension TowerKind {
    var wall:Color { switch self { case .blue: Color(red:0.26,green:0.59,blue:0.82);case .red: Color(red:0.84,green:0.37,blue:0.33);case .green:Color(red:0.30,green:0.65,blue:0.45);case .gold:Color(red:0.86,green:0.65,blue:0.21) } }
}

struct TowerStage {
    let run: TowerRun, time: Double, reduced: Bool
    func draw(_ g:GraphicsContext,_ size:CGSize) {
        let w=size.width,h=size.height, unit=min(w*0.29,h*0.215,156), fh=unit*0.42
        let lift=min(1,max(0,(time-run.landedAt)/0.26)), smooth=lift*lift*(3-2*lift)
        let levels=Double(run.height)-(run.landedAt<0 || reduced ? 0 : 1-smooth)
        let ground=h*0.84 + max(0,levels-2.2)*fh, cx=w/2-run.topX*unit
        let night=min(1,Double(run.height)/65)
        let top=Color(red:0.32-night*0.24,green:0.66-night*0.51,blue:0.89-night*0.53)
        g.fill(Path(CGRect(origin:.zero,size:size)),with:.linearGradient(Gradient(colors:[top,Color(red:0.89-night*0.45,green:0.91-night*0.52,blue:0.86-night*0.36)]),startPoint:.zero,endPoint:.init(x:0,y:h)))
        func rect(_ x:Double,_ y:Double,_ width:Double,_ height:Double,_ color:Color) { g.fill(Path(CGRect(x:x,y:y,width:width,height:height)),with:.color(color)) }
        func poly(_ ps:[CGPoint],_ color:Color) { var p=Path();p.addLines(ps);p.closeSubpath();g.fill(p,with:.color(color)) }
        func line(_ a:CGPoint,_ b:CGPoint,_ color:Color,_ width:Double) { var p=Path();p.move(to:a);p.addLine(to:b);g.stroke(p,with:.color(color),lineWidth:width) }
        func dot(_ x:Double,_ y:Double,_ d:Double,_ color:Color) { g.fill(Path(ellipseIn:.init(x:x-d/2,y:y-d/2,width:d,height:d)),with:.color(color)) }
        dot(w*0.78,h*0.18,unit*0.48,.yellow.opacity(0.66))
        for i in 0..<5 {
            let x=(Double(i)*w*0.31+36).truncatingRemainder(dividingBy:w+20),y=(0.13+Double(i%3)*0.15)*h
            for k in 0..<3 { dot(x+Double(k)*15,y-Double(k%2)*6,Double(24+k*4),.white.opacity(0.48)) }
        }
        for layer in 0..<2 {
            let bw=w/(layer==0 ? 13 : 9), baseline=h*(layer==0 ? 0.83 : 0.90)+min(h*0.25,levels*fh*0.10)
            for i in 0..<Int(ceil(w/bw))+1 {
                let height=h*(0.055+Double((i*7+layer*3)%11)*0.011),x=Double(i)*bw-bw*0.3
                rect(x,baseline-height,bw*0.96,height,Color(red:0.30,green:0.45,blue:0.57).opacity(layer==0 ? 0.22 : 0.39))
                for k in 0..<3 { rect(x+3+Double(k)*bw/4,baseline-height+5,bw*0.1,3,.white.opacity(0.32)) }
            }
        }
        if ground<h+4 { rect(0,ground,w,unit*0.10,Color(red:0.44,green:0.57,blue:0.38));rect(0,ground+unit*0.10,w,max(0,h-ground),Color(red:0.34,green:0.37,blue:0.40)) }
        func floor(_ x:Double,_ y:Double,_ number:Int,roof:Bool) {
            let x0=cx+x*unit-unit/2, dy=unit*0.065, side=unit*0.13, wall=run.kind.wall
            if roof {
                poly([.init(x:x0-2,y:y),.init(x:x0+unit/2,y:y-fh*0.95),.init(x:x0+unit+2,y:y)],Color(red:0.68,green:0.24,blue:0.21))
                poly([.init(x:x0+unit+2,y:y),.init(x:x0+unit/2,y:y-fh*0.95),.init(x:x0+unit/2+side,y:y-fh-dy),.init(x:x0+unit+side,y:y-dy)],.brown)
                rect(x0,y-3,unit,4,.yellow);return
            }
            rect(x0,y-fh,unit,fh,wall)
            poly([.init(x:x0+unit,y:y),.init(x:x0+unit+side,y:y-dy),.init(x:x0+unit+side,y:y-fh-dy),.init(x:x0+unit,y:y-fh)],wall)
            poly([.init(x:x0+unit,y:y),.init(x:x0+unit+side,y:y-dy),.init(x:x0+unit+side,y:y-fh-dy),.init(x:x0+unit,y:y-fh)],.black.opacity(0.23))
            poly([.init(x:x0,y:y-fh),.init(x:x0+side,y:y-fh-dy),.init(x:x0+unit+side,y:y-fh-dy),.init(x:x0+unit,y:y-fh)],Color(red:0.92,green:0.87,blue:0.68))
            rect(x0,y-fh,unit,fh*0.12,.white.opacity(0.76));rect(x0,y-3,unit,3,.black.opacity(0.22))
            for i in 0..<4 {
                let wx=x0+(0.065+Double(i)*0.235)*unit, wy=y-fh*0.74, ww=unit*0.15, wh=fh*0.46
                rect(wx-1,wy-1,ww+2,wh+2,.white.opacity(0.76));rect(wx,wy,ww,wh,(number+i)%3==0 ? Color(red:1,green:0.82,blue:0.40) : Color(red:0.15,green:0.29,blue:0.43));rect(wx+ww/2,wy,1,wh,.white.opacity(0.6));rect(wx-2,wy+wh,ww+4,2,.white.opacity(0.88))
            }
        }
        for f in run.floors { let y=ground-Double(f.number-1)*fh; if y<h+fh && y > -fh {floor(f.x+run.sway(f.number,at:time),y,f.number,roof:false)} }
        let landing=ground-Double(run.height)*fh, hookY=max(0.15*h,landing-unit*1.18)
        if run.roof { floor(run.top(at:time),landing,run.height+1,roof:true) }
        let pivot=CGPoint(x:w/2+unit*0.08,y:hookY-unit*1.42), craneX=run.crane(at:time)
        let tilt=(craneX-run.topX)/1.04, hook=CGPoint(x:cx+craneX*unit,y:hookY-abs(tilt)*abs(tilt)*unit*0.18)
        let yellow=Color(red:0.97,green:0.74,blue:0.24), steel=Color(red:0.22,green:0.25,blue:0.28)
        line(.init(x:w,y:pivot.y),pivot,yellow,8);line(.init(x:w,y:pivot.y-16),.init(x:pivot.x,y:pivot.y-16),yellow,4)
        var tx=pivot.x;while tx<w {line(.init(x:tx,y:pivot.y),.init(x:tx+12,y:pivot.y-16),yellow,3);tx+=18}
        line(pivot,hook,steel,2);dot(hook.x,hook.y,unit*0.078,yellow)
        if let d=run.drop {
            let t=min(1,max(0,(time-d.time)/TowerRun.fallDuration));let start=hookY-pow((d.x-run.topX)/1.04,2)*unit*0.18+unit*0.19+fh
            let beyond=max(0,time-d.time-TowerRun.fallDuration)
            let y=start+(landing-start)*t*t+(d.miss ? pow(beyond/0.47,1.65)*h*0.68 : 0)
            let x=d.x+(d.miss ? beyond*(d.x>=run.top(at:d.time+TowerRun.fallDuration) ? 1.2 : -1.2) : 0)
            floor(x,y,run.height+1,roof:run.hoistingRoof)
        } else if !run.finished {
            let y=hook.y+unit*0.19
            line(hook,.init(x:hook.x-unit*0.38,y:y),steel,1.6);line(hook,.init(x:hook.x+unit*0.38,y:y),steel,1.6)
            floor(craneX,y+fh,run.height+1,roof:run.hoistingRoof)
        }
        if run.landedAt>=0,time-run.landedAt<0.75,!reduced {
            let t=max(0,(time-run.landedAt)/0.75),x=cx+run.top(at:time)*unit-(1-t)*unit*0.95,y=landing+(1-t)*unit*0.45-sin(t*Double.pi)*unit*0.38
            dot(x,y-8,7,.orange);rect(x-3,y-4,6,8,.red);line(.init(x:x-3,y:y+4),.init(x:x-5,y:y+8),steel,2);line(.init(x:x+2,y:y+4),.init(x:x+4,y:y+8),steel,2)
        }
    }
}
