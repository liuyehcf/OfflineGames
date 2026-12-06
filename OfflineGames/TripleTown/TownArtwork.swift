import SwiftUI

struct TownObjectView: View {
    var kind: TownKind?
    var superObject = false
    var body: some View {
        Canvas { context, size in
            var context = context
            context.scaleBy(x: size.width / 100, y: size.height / 100)
            let painter = TownPainter(context: context)
            painter.draw(kind, superObject: superObject)
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
}

private final class TownPainter {
    var c: GraphicsContext
    init(context: GraphicsContext) { c = context }
    private let ink = Color(red: 0.16, green: 0.20, blue: 0.12)
    private let trunk = Color(red: 0.48, green: 0.29, blue: 0.15)
    func shape(_ points: [CGPoint], _ color: Color, edge: Color? = nil, line: CGFloat = 1.8) {
        var path = Path(); guard let first = points.first else { return }; path.move(to: first)
        for point in points.dropFirst() { path.addLine(to: point) }; path.closeSubpath()
        c.fill(path, with: .color(color)); if let edge { c.stroke(path, with: .color(edge), lineWidth: line) }
    }
    func poly(_ xy: [(CGFloat, CGFloat)], _ color: Color, edge: Color? = nil) { shape(xy.map { CGPoint(x: $0.0, y: $0.1) }, color, edge: edge) }
    func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ color: Color, radius: CGFloat = 3, edge: Color? = nil) {
        let p = Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: radius)
        c.fill(p, with: .color(color)); if let edge { c.stroke(p, with: .color(edge), lineWidth: 1.8) }
    }
    func oval(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ color: Color) { c.fill(Path(ellipseIn: CGRect(x: x, y: y, width: w, height: h)), with: .color(color)) }
    func line(_ xy: [(CGFloat, CGFloat)], _ color: Color, width: CGFloat = 2) {
        var p = Path(); guard let first = xy.first else { return }; p.move(to: .init(x: first.0, y: first.1))
        for point in xy.dropFirst() { p.addLine(to: .init(x: point.0, y: point.1)) }
        c.stroke(p, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
    }
    func shadow() { oval(18, 80, 64, 12, .black.opacity(0.17)) }
    func leaf(_ x: CGFloat, _ y: CGFloat, _ size: CGFloat, _ color: Color) {
        oval(x, y + 5, size, size * 0.82, Color(red: 0.13, green: 0.32, blue: 0.09))
        oval(x, y, size, size * 0.83, color)
        oval(x + size * 0.18, y + size * 0.12, size * 0.48, size * 0.25, .white.opacity(0.13))
    }
    func window(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat = 10, _ h: CGFloat = 14) {
        box(x, y, w, h, Color(red: 0.33, green: 0.52, blue: 0.59), radius: 1.5, edge: .white.opacity(0.8))
        line([(x + w / 2, y),(x + w / 2,y + h)], .white.opacity(0.65), width: 1)
    }
    func home(_ tier: Int, x: CGFloat = 16, y: CGFloat = 12, width: CGFloat = 68, height: CGFloat = 74) {
        let roof = tier == 1 ? Color(red: 0.69, green: 0.23, blue: 0.12) : Color(red: 0.76, green: 0.27, blue: 0.15)
        let wall = tier == 1 ? Color(red: 0.83, green: 0.66, blue: 0.37) : Color(red: 0.93, green: 0.88, blue: 0.68)
        let roofY = y + height * 0.31, base = y + height
        box(x + 6, roofY, width - 14, height * 0.65, wall, radius: 3, edge: ink)
        poly([(x+width-23,roofY),(x+width-8,roofY+4),(x+width-8,base),(x+width-23,base)], Color(red: 0.72, green: 0.63, blue: 0.42))
        poly([(x,roofY+3),(x+width*0.47,y),(x+width,roofY+3),(x+width*0.85,roofY+10),(x+width*0.43,y+10),(x+9,roofY+10)], roof, edge: ink)
        line([(x+8,roofY+4),(x+width*0.47,y+5),(x+width-8,roofY+4)], .orange.opacity(0.5))
        box(x+width*0.36,base-23,14,23,trunk,radius: 6,edge: ink)
        oval(x+width*0.36+9,base-12,2,2,.yellow)
        window(x+13,base-24,9,11)
        if tier >= 2 { window(x+width-22,base-25,8,11); box(x+width-22,y+2,8,14,.gray, radius: 1) }
        if tier >= 3 { window(x+23,roofY+11,10,12); window(x+width-34,roofY+11,10,12); box(x+8,base-3,width-17,5,.white.opacity(0.75),radius:1) }
    }
    func castle(_ floating: Bool = false, triple: Bool = false) {
        if floating {
            oval(9,76,80,17,.white.opacity(0.9)); oval(17,69,28,20,.white); oval(44,73,39,17,.white)
            poly([(30,76),(67,76),(53,92),(45,91)], Color(red: 0.59, green: 0.49, blue: 0.32))
        }
        let wall = Color(red: 0.80, green: 0.85, blue: 0.78), dark = Color(red: 0.44, green: 0.55, blue: 0.53)
        box(24,43,53,36,wall,edge: ink); box(61,44,16,35,dark,radius:0)
        for x in [CGFloat(16), CGFloat(65)] {
            box(x,28,20,53,wall,edge: ink)
            poly([(x-3,29),(x+10,9),(x+24,29)],Color(red: 0.22, green: 0.46, blue: 0.59),edge: ink)
            window(x+6,38,8,16)
        }
        box(42,57,15,25,trunk,radius:7,edge:ink)
        for x in stride(from: CGFloat(35), through: 59, by: 12) { box(x,36,9,12,wall,radius:1,edge:ink) }
        if triple {
            box(40,23,18,31,wall,edge:ink)
            poly([(36,23),(49,3),(63,23)],Color(red:0.57,green:0.23,blue:0.49),edge:ink)
            window(45,31,8,12); line([(49,4),(49,-2)],.yellow,width:2)
            oval(7,64,25,17,.white); oval(65,65,28,16,.white)
        }
    }
    func church(_ cathedral: Bool) {
        let wall = Color(red: 0.92, green: 0.89, blue: 0.72)
        box(23,46,57,34,wall,edge:ink)
        poly([(18,48),(49,30),(86,49),(77,56),(49,41),(25,56)],Color(red:0.29,green:0.46,blue:0.57),edge:ink)
        box(37,28,24,54,wall,edge:ink)
        poly([(33,28),(49,8),(65,28)],Color(red:0.30,green:0.40,blue:0.52),edge:ink)
        line([(49,0),(49,12)],.yellow,width:3); line([(44,5),(54,5)],.yellow,width:3)
        window(44,35,10,12); box(42,59,14,23,trunk,radius:7,edge:ink)
        if cathedral {
            for x in [CGFloat(17),CGFloat(68)] {
                box(x,34,17,48,wall,edge:ink); poly([(x-3,34),(x+8,14),(x+20,34)],Color(red:0.34,green:0.35,blue:0.54),edge:ink)
                window(x+4,43,8,14)
            }
        }
    }
    func bear(_ ninja: Bool) {
        let fur = ninja ? Color(red:0.22,green:0.24,blue:0.26) : Color(red:0.80,green:0.62,blue:0.34)
        oval(24,63,50,23,fur); oval(21,72,20,13,trunk); oval(59,72,20,13,trunk)
        oval(18,19,23,25,fur); oval(59,19,23,25,fur)
        box(20,24,61,47,fur,radius:14,edge:ink)
        if ninja {
            box(22,39,57,16,Color(red:0.71,green:0.15,blue:0.20),radius:4)
            poly([(80,39),(94,30),(86,47),(98,51),(79,49)],.red,edge:ink)
            oval(31,44,8,5,.white); oval(61,44,8,5,.white)
        } else {
            oval(30,40,6,8,ink); oval(63,40,6,8,ink)
            oval(38,50,26,21,Color(red:0.95,green:0.82,blue:0.51))
            oval(45,52,11,8,trunk); line([(51,59),(51,64),(46,66)],ink,width:1.5)
            oval(25,53,9,5,.orange.opacity(0.35)); oval(67,53,9,5,.orange.opacity(0.35))
        }
    }
    func chest(_ large: Bool) {
        let wood = large ? Color(red:0.46,green:0.22,blue:0.47) : trunk
        box(16,44,69,38,wood,radius:5,edge:ink)
        box(16,30,69,29,wood,radius:11,edge:ink)
        box(23,32,8,48,.yellow.opacity(0.9),radius:2); box(69,32,8,48,.yellow.opacity(0.9),radius:2)
        line([(17,58),(83,58)],ink,width:2); box(43,51,16,19,.yellow,radius:3,edge:ink)
        oval(49,55,4,6,trunk)
        if large { oval(33,20,13,12,.yellow); oval(49,17,14,14,.yellow); oval(62,23,13,11,.yellow) }
    }
    func draw(_ kind: TownKind?, superObject: Bool) {
        guard let kind else { return }
        shadow()
        switch kind {
        case .grass:
            for (x,y) in [(CGFloat(25),CGFloat(56)),(CGFloat(43),CGFloat(45)),(CGFloat(60),CGFloat(57))] {
                poly([(x-8,y+26),(x-6,y+3),(x+1,y+15),(x+7,y-2),(x+8,y+25)],Color(red:0.35,green:0.61,blue:0.18),edge:Color(red:0.16,green:0.35,blue:0.10))
                line([(x,y+7),(x,y+23)],.yellow.opacity(0.35),width:1.2)
            }
        case .bush:
            leaf(17,54,40,Color(red:0.24,green:0.52,blue:0.14)); leaf(42,51,39,Color(red:0.40,green:0.62,blue:0.18)); leaf(33,43,37,Color(red:0.39,green:0.64,blue:0.18))
        case .tree:
            box(44,48,13,34,trunk,radius:4,edge:ink)
            leaf(15,19,47,Color(red:0.29,green:0.51,blue:0.13)); leaf(44,22,43,Color(red:0.43,green:0.61,blue:0.19)); leaf(32,7,44,Color(red:0.44,green:0.62,blue:0.19))
        case .hut: home(1, y:28, height:57)
        case .house: home(2, y:17, height:69)
        case .mansion: home(3)
        case .castle: castle()
        case .floatingCastle: castle(true)
        case .tripleCastle: castle(true,triple:true)
        case .bear: bear(false)
        case .ninja: bear(true)
        case .tombstone:
            box(28,32,44,49,Color(red:0.62,green:0.67,blue:0.60),radius:14,edge:ink)
            box(35,38,30,35,Color(red:0.75,green:0.79,blue:0.71),radius:9)
            line([(50,46),(50,64)],.gray,width:4); line([(42,53),(58,53)],.gray,width:4)
            oval(20,77,17,9,Color(red:0.24,green:0.46,blue:0.14)); oval(65,74,8,8,.orange)
        case .church: church(false)
        case .cathedral: church(true)
        case .chest: chest(false)
        case .largeChest: chest(true)
        case .rock:
            poly([(22,72),(28,50),(55,45),(79,65),(72,83),(30,84)],Color(red:0.62,green:0.65,blue:0.59),edge:ink)
            poly([(28,51),(55,46),(62,62),(22,73)],Color(red:0.78,green:0.79,blue:0.71))
        case .mountain:
            poly([(10,83),(40,17),(56,30),(68,24),(91,83)],Color(red:0.53,green:0.58,blue:0.50),edge:ink)
            poly([(40,18),(28,48),(39,44),(45,51),(56,31)],Color(red:0.91,green:0.92,blue:0.84))
            poly([(56,32),(44,83),(90,83),(69,25)],Color(red:0.38,green:0.43,blue:0.39))
        case .crystal:
            poly([(30,17),(62,12),(84,48),(56,84),(19,52)],Color(red:0.35,green:0.78,blue:0.87),edge:ink)
            poly([(30,17),(46,44),(19,52)],Color(red:0.70,green:0.93,blue:0.94))
            poly([(62,12),(46,44),(84,48)],Color(red:0.43,green:0.63,blue:0.91))
            poly([(46,44),(56,84),(84,48)],Color(red:0.42,green:0.42,blue:0.78))
            line([(31,20),(45,42),(61,16)],.white.opacity(0.8),width:2)
        case .bot:
            box(24,30,53,47,Color(red:0.34,green:0.52,blue:0.54),radius:11,edge:ink)
            box(31,36,39,20,Color(red:0.13,green:0.21,blue:0.22),radius:5)
            oval(37,42,8,8,.yellow); oval(57,42,8,8,.yellow)
            box(34,62,30,6,.gray,radius:2); line([(51,30),(51,17)],ink,width:3); oval(46,9,10,10,.red)
            box(14,54,10,24,.gray,radius:4); box(78,54,10,24,.gray,radius:4)
            box(27,76,15,10,.gray,radius:3); box(60,76,15,10,.gray,radius:3)
        }
        if superObject {
            for (x,y) in [(CGFloat(18),CGFloat(20)),(CGFloat(78),CGFloat(18))] {
                line([(x-4,y),(x+4,y)],.yellow,width:2.5); line([(x,y-4),(x,y+4)],.yellow,width:2.5)
            }
            oval(65,65,21,21,Color(red:0.97,green:0.78,blue:0.20))
            line([(70,75),(81,75)],.white,width:2.5); line([(75,70),(75,81)],.white,width:2.5)
        }
    }
}

struct TownForest: View {
    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin:.zero,size:size)),with:.color(Color(red:0.25,green:0.39,blue:0.21)))
            for row in 0..<Int(size.height / 12)+1 {
                for col in 0..<Int(size.width / 12)+1 where (row * 7 + col * 3) % 5 == 0 {
                    let point = CGRect(x:CGFloat(col)*12,y:CGFloat(row)*12,width:2,height:2)
                    context.fill(Path(ellipseIn:point),with:.color(.black.opacity(0.05)))
                }
            }
            for i in 0..<16 {
                let x = CGFloat(i) * size.width / 15, h = CGFloat(35 + i * 17 % 45)
                var p = Path(); p.move(to:.init(x:x-32,y:size.height)); p.addLine(to:.init(x:x,y:size.height-h)); p.addLine(to:.init(x:x+32,y:size.height)); p.closeSubpath()
                context.fill(p,with:.color(Color(red:0.11,green:0.22,blue:0.12).opacity(0.7)))
            }
        }.allowsHitTesting(false)
    }
}
