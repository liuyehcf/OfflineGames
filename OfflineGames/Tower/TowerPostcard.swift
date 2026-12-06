import SwiftUI

// Small city-map sprites use the same façade colors and pitched roofs as the
// construction view. Silhouettes track height even when several lots share a color.
struct TowerLotDrawing: View {
    let building:TowerLot?
    var highlighted=false
    var body:some View {
        Canvas { ctx,size in
            let u=min(size.width/58,size.height/48); var g=ctx
            g.translateBy(x:size.width/2,y:size.height-u*10);g.scaleBy(x:u,y:u)
            func face(_ points:[CGPoint],_ color:Color) { var p=Path();p.addLines(points);p.closeSubpath();g.fill(p,with:.color(color)) }
            func rect(_ x:Double,_ y:Double,_ w:Double,_ h:Double,_ color:Color) {g.fill(Path(CGRect(x:x,y:y,width:w,height:h)),with:.color(color))}
            face([.init(x:-27,y:0),.init(x:-4,y:-9),.init(x:27,y:-3),.init(x:5,y:8)],highlighted ? .yellow : Color(red:0.54,green:0.73,blue:0.43))
            if let b=building {
                let h=min(29.0,8+Double(b.floors)*0.5)
                face([.init(x:-15,y:-2),.init(x:7,y:3),.init(x:7,y:3-h),.init(x:-15,y:-2-h)],b.kind.wall)
                face([.init(x:7,y:3),.init(x:18,y:-2),.init(x:18,y:-2-h),.init(x:7,y:3-h)],b.kind.wall)
                face([.init(x:7,y:3),.init(x:18,y:-2),.init(x:18,y:-2-h),.init(x:7,y:3-h)],.black.opacity(0.22))
                face([.init(x:-15,y:-2-h),.init(x:-4,y:-7-h),.init(x:18,y:-2-h),.init(x:7,y:3-h)],.white.opacity(0.85))
                if b.roof { face([.init(x:-15,y:-2-h),.init(x:0,y:-12-h),.init(x:7,y:3-h)],.brown);face([.init(x:7,y:3-h),.init(x:0,y:-12-h),.init(x:18,y:-2-h)],.orange) }
                for row in 0..<max(1,Int(h/6)) { for c in 0..<3 { rect(-12+Double(c)*6,-h+Double(row)*5+Double(c),3.5,2.8,(c+row)%3==0 ? .yellow : Color(red:0.15,green:0.32,blue:0.46)) } }
            } else {
                for x in [-10.0,9.0] { rect(x,-4,1.6,5,.brown);g.fill(Path(ellipseIn:.init(x:x-3,y:-9,width:7,height:8)),with:.color(.green.opacity(0.72))) }
            }
        }.accessibilityHidden(true)
    }
}
