import SwiftUI

struct XiangqiView: View {
    @ObservedObject var game: XiangqiGame
    @State private var library = false
    @State private var restarting = false
    private let ink = Color(red:0.27,green:0.16,blue:0.08)

    var body: some View {
        GeometryReader { geo in
            let wide = geo.size.width > geo.size.height
            let width = max(1, min(wide ? geo.size.width*0.59 : geo.size.width-20,
                                   wide ? (geo.size.height-8)*0.9 : (geo.size.height-152)*0.9, 600))
            Group {
                if wide { HStack(spacing:16) { board.frame(width:width,height:width/0.9); ScrollView { controls } } }
                else { VStack(spacing:12) { board.frame(width:width,height:width/0.9); controls } }
            }.padding(.horizontal,8).frame(maxWidth:.infinity,maxHeight:.infinity)
        }
        .background(Color(red:0.97,green:0.94,blue:0.86).ignoresSafeArea())
        .navigationTitle("象棋残局").navigationBarTitleDisplayMode(.inline).toolbar(.visible,for:.navigationBar)
        .toolbar { Button("选局") { library = true }.accessibilityIdentifier("endgame.library") }
        .sheet(isPresented:$library) {
            NavigationStack {
                List {
                    ForEach([("character","字形排局"),("easy","入门"),("medium","进阶"),("hard","挑战")],id:\.0) { key, title in
                        let items = game.puzzles.filter { $0.group == key }
                        if !items.isEmpty {
                            Section(title) { ForEach(items) { p in
                                Button { game.choose(p.id); library = false } label: {
                                    HStack { VStack(alignment:.leading) { Text(p.name).font(.headline); Text(p.source).font(.caption).foregroundStyle(.secondary) }; Spacer(); if game.solved(p.id) { Image(systemName:"checkmark.seal.fill").foregroundStyle(.green) } }
                                }.foregroundStyle(ink).accessibilityIdentifier("endgame.puzzle."+p.id)
                            } }
                        }
                    }
                }.navigationTitle("残局谱 · \(game.puzzles.count) 局")
                .toolbar { Button("完成") { library = false } }
            }
        }
        .confirmationDialog("从初始局面重新开始？",isPresented:$restarting) { Button("重摆此局",role:.destructive) { game.restart() } }
    }

    private var controls: some View {
        VStack(spacing:7) {
            Text(game.puzzle?.name ?? "未能加载棋谱").font(.title3.bold()).foregroundStyle(ink)
            Text("\(game.puzzle?.source ?? "") · 第 \(game.ply/2+1) 回合").font(.caption).foregroundStyle(.secondary)
            Text(game.message).font(.subheadline).multilineTextAlignment(.center).frame(minHeight:24).accessibilityIdentifier("endgame.message")
            HStack {
                ArcadeButton(title:"悔棋",icon:"arrow.uturn.backward",compact:true) { game.undo() }.disabled(game.ply == 0)
                ArcadeButton(title:"提示",icon:"lightbulb",compact:true) { game.hint() }.disabled(game.finished).accessibilityIdentifier("endgame.hint")
                ArcadeButton(title:"重摆",icon:"arrow.clockwise",compact:true) { restarting = true }
            }
        }.frame(maxWidth:520)
    }

    private var board: some View {
        GeometryReader { geo in
            let d = geo.size.width/9
            ZStack {
                RoundedRectangle(cornerRadius:9).fill(Color(red:0.91,green:0.75,blue:0.49))
                Canvas { ctx, _ in
                    func point(_ x: Int,_ y: Int) -> CGPoint { .init(x:(CGFloat(x)+0.5)*d,y:(CGFloat(y)+0.5)*d) }
                    var lines = Path()
                    func line(_ x: Int,_ y: Int,_ xx: Int,_ yy: Int) { lines.move(to:point(x,y)); lines.addLine(to:point(xx,yy)) }
                    for r in 0..<10 { line(0,r,8,r) }
                    for c in 0..<9 { line(c,0,c,4); line(c,5,c,9) }
                    line(0,4,0,5); line(8,4,8,5)
                    for r in [0,7] { line(3,r,5,r+2); line(5,r,3,r+2) }
                    ctx.stroke(lines,with:.color(ink),lineWidth:1.1)
                    ctx.draw(Text("楚 河　　　 汉 界").font(.system(size:d*0.43,weight:.semibold,design:.serif)).foregroundStyle(ink),at:.init(x:4.5*d,y:5*d))
                }.allowsHitTesting(false)
                if let position = game.board {
                    ForEach(0..<90,id:\.self) { i in
                        let p = position.cells[i], hint = game.hintMove?.to == i
                        let marked = game.lastMove?.to == i || game.lastMove?.from == i
                        Button { game.tap(i) } label: {
                            ZStack {
                                if p != "." {
                                    Circle().fill(Color(red:1,green:0.9,blue:0.67)).shadow(radius:1,y:1)
                                    Circle().strokeBorder(p.isUppercase ? Color.red : ink,lineWidth:1.3).padding(2)
                                    Text(XiangqiBoard.glyph(p)).font(.system(size:d*0.57,weight:.bold,design:.serif)).foregroundStyle(p.isUppercase ? Color(red:0.7,green:0.12,blue:0.09) : ink)
                                }
                                if game.selected == i || hint { Circle().strokeBorder(Color.teal,lineWidth:3) }
                                else if marked { Circle().strokeBorder(Color.orange,lineWidth:2) }
                                if hint { Circle().fill(.teal).frame(width:d*0.19,height:d*0.19) }
                            }.frame(width:d*0.9,height:d*0.9).frame(width:d,height:d).contentShape(Rectangle())
                        }.buttonStyle(.plain).position(x:(CGFloat(i%9)+0.5)*d,y:(CGFloat(i/9)+0.5)*d)
                        .accessibilityLabel("\(Array("abcdefghi")[i%9])\(9-i/9) \(p == "." ? "空位" : (p.isUppercase ? "红" : "黑")+XiangqiBoard.glyph(p))")
                        .accessibilityIdentifier("endgame.cell.\(i)")
                    }
                }
            }
        }
    }
}
