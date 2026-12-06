import SwiftUI
import SceneKit
import CoreMotion

struct TempleRunSceneView: UIViewRepresentable {
    @ObservedObject var game: TempleRunGame
    func makeCoordinator() -> Coordinator { Coordinator(game:game) }
    func makeUIView(context:Context) -> SCNView {
        let view=SCNView(frame:.zero)
        view.scene=context.coordinator.world.scene;view.pointOfView=context.coordinator.world.camera
        view.backgroundColor = .black;view.antialiasingMode = .multisampling4X
        view.preferredFramesPerSecond=60;view.isPlaying=true;view.rendersContinuously=true
        view.isAccessibilityElement=false
        context.coordinator.start(view);return view
    }
    func updateUIView(_ view:SCNView,context:Context) {
        context.coordinator.game=game
        if game.state.phase != .running && game.state.phase != .ready { context.coordinator.world.update(game,time:CACurrentMediaTime()) }
        view.isPlaying=game.state.phase != .paused && game.state.phase != .dead
        view.rendersContinuously=view.isPlaying
    }
    static func dismantleUIView(_ view:SCNView,coordinator:Coordinator) { coordinator.stop() }
    @MainActor final class Coordinator: NSObject {
        var game: TempleRunGame
        let world=TempleWorld()
        weak var view: SCNView?
        private var link: CADisplayLink?
        private var lastTime=0.0
        #if DEBUG
        private let frozen=ProcessInfo.processInfo.environment["OFFLINE_GAMES_UI_TEST_RUNNER_FREEZE"] == "1"
        #endif
        private let motion=CMMotionManager()
        private var tilt=RunTiltInput()
        private var lastPhase:RunPhase = .ready
        private var lastOrientation:UIInterfaceOrientation = .unknown
        init(game:TempleRunGame) { self.game=game }
        func start(_ view:SCNView) {
            self.view=view
            let link=CADisplayLink(target:self,selector:#selector(frame(_:)))
            link.preferredFrameRateRange=CAFrameRateRange(minimum:30,maximum:60,preferred:60)
            link.add(to:.main,forMode:.common);self.link=link
            world.update(game,time:0)
        }
        func stop() { link?.invalidate();link=nil;motion.stopDeviceMotionUpdates() }
        @objc private func frame(_ link:CADisplayLink) {
            let delta=lastTime == 0 ? 1.0/60 : link.timestamp-lastTime;lastTime=link.timestamp
            let orientation=view?.window?.windowScene?.interfaceOrientation ?? .portrait
            if lastPhase != game.state.phase || lastOrientation != orientation { tilt.reset() }
            if game.state.phase == .running,game.preferTilt,motion.isDeviceMotionAvailable {
                if !motion.isDeviceMotionActive { motion.deviceMotionUpdateInterval=1.0/60;motion.startDeviceMotionUpdates() }
                if let sample=motion.deviceMotion {
                    let axis=orientation == .landscapeLeft ? 1 : orientation == .landscapeRight ? 2 : 0
                    game.steer(tilt.value(x:sample.gravity.x,y:sample.gravity.y,z:sample.gravity.z,orientation:axis,sensitivity:game.tiltSensitivity),fromMotion:true)
                }
            } else if motion.isDeviceMotionActive { motion.stopDeviceMotionUpdates() }
            lastPhase=game.state.phase;lastOrientation=orientation
            #if DEBUG
            if !frozen { game.tick(delta) }
            #else
            game.tick(delta)
            #endif
            if game.state.phase == .running || game.state.phase == .ready { world.update(game,time:link.timestamp) }
        }
    }
}

@MainActor final class TempleWorld {
    let scene=SCNScene()
    let camera=SCNNode()
    private let world=SCNNode()
    private var runner=SCNNode()
    private var runnerAsset:RunGLBAsset?
    private var monkeys:[(SCNNode,RunGLBAsset)]=[]
    private var sections:[Int:SCNNode]=[:]
    private var objects:[Int:SCNNode]=[:]
    // Detached prototypes share immutable meshes/materials with their clones.
    // A track revision only changes transforms, not the local geometry.
    private var prototypes: [String:SCNNode] = [:]
    private lazy var sparkImage = sparkTexture()
    private var session:UUID?
    private var hero:RunHero?
    private var trackRevision=0
    private let base=RunGLBAsset(name:"run_base",flipTextureCoordinates:true)
    private let scenery=RunGLBAsset(name:"run_scenery",flipTextureCoordinates:true)
    private let obstacles=RunGLBAsset(name:"run_obstacles",flipTextureCoordinates:true)
    private let coins=[RunGLBAsset(name:"run_yellow"),RunGLBAsset(name:"run_red"),RunGLBAsset(name:"run_blue")]
    private let powerups: [RunPower:RunGLBAsset] = Dictionary(uniqueKeysWithValues:RunPower.allCases.compactMap { kind in
        RunGLBAsset(name:"run_pickup_"+kind.rawValue).map { (kind,$0) }
    })
    private let coinImage=UIImage(named:"run_coin_texture.png")
    private let wallImage=UIImage(named:"run_wall.jpg")
    private let treeImage=UIImage(named:"run_tree.jpg")
    private let lightImage=UIImage(named:"run_lightmap.jpg")
    private var protection=SCNNode()
    init() {
        scene.rootNode.addChildNode(world)
        camera.camera=SCNCamera();camera.camera?.fieldOfView=40.1;camera.camera?.zFar=110;camera.camera?.zNear=0.05
        camera.camera?.wantsHDR=false;scene.rootNode.addChildNode(camera)
        scene.background.contents=UIColor(red:0.08,green:0.16,blue:0.16,alpha:1)
        scene.fogColor=UIColor(red:0.08,green:0.16,blue:0.16,alpha:1);scene.fogStartDistance=18;scene.fogEndDistance=80
        let ambient=SCNNode();ambient.light=SCNLight();ambient.light?.type = .ambient;ambient.light?.intensity=1000;scene.rootNode.addChildNode(ambient)
        let sun=SCNNode();sun.light=SCNLight();sun.light?.type = .directional;sun.light?.intensity=400;sun.eulerAngles=SCNVector3(-0.9,-0.4,0);scene.rootNode.addChildNode(sun)
    }
    private func paint(_ root:SCNNode,image:UIImage?,lightmap:Bool=false) {
        func apply(_ n:SCNNode) {
            guard let geometry=n.geometry else { return }
            let m=SCNMaterial();m.lightingModel = .constant;m.diffuse.contents=image ?? UIColor.brown;m.isDoubleSided=true
            m.diffuse.wrapS = .repeat;m.diffuse.wrapT = .repeat
            if lightmap { m.multiply.contents=lightImage;m.multiply.mappingChannel=1 }
            geometry.materials=[m]
        }
        apply(root);root.enumerateChildNodes { node,_ in apply(node) }
    }
    private func part(_ asset:RunGLBAsset?,_ name:String,image:UIImage?,floor:Float=0,center:Bool=false)->SCNNode? {
        if let prototype=prototypes[name] { return prototype.clone() }
        guard let source=asset?.named(name) else { return nil }
        let root=SCNNode(),copy=source.clone();root.addChildNode(copy);paint(root,image:image)
        if center {
            let bounds=root.boundingBox
            copy.position.x -= (bounds.min.x+bounds.max.x)*0.5
            copy.position.z -= (bounds.min.z+bounds.max.z)*0.5
            copy.position.y -= bounds.min.y
        } else { copy.position.y -= floor }
        prototypes[name]=root
        return root.clone()
    }
    private func box(_ w:CGFloat,_ h:CGFloat,_ l:CGFloat,color:UIColor,position:SCNVector3)->SCNNode {
        let node=SCNNode(geometry:SCNBox(width:w,height:h,length:l,chamferRadius:0));let m=SCNMaterial();m.diffuse.contents=color;m.lightingModel = .constant;node.geometry?.materials=[m];node.position=position;return node
    }
    private func waterTexture()->UIImage {
        UIGraphicsImageRenderer(size:CGSize(width:256,height:256)).image { r in
            UIColor(red:0.03,green:0.22,blue:0.18,alpha:1).setFill();r.fill(CGRect(x:0,y:0,width:256,height:256))
            for y in stride(from:0,to:256,by:7) {
                let path=UIBezierPath()
                for x in stride(from:0,through:256,by:5) {
                    let py=CGFloat(y)+CGFloat(sin(Double(x)*0.05+Double(y)*0.13))*4
                    if x==0 { path.move(to:CGPoint(x:CGFloat(x),y:py)) } else { path.addLine(to:CGPoint(x:CGFloat(x),y:py)) }
                }
                UIColor(red:0.25,green:0.46,blue:0.34,alpha:0.5).setStroke();path.lineWidth=2;path.stroke()
            }
        }
    }
    private func position(_ game:TempleRunGame,_ distance:Double,_ lateral:Double=0,_ height:Float=0)->SCNVector3 {
        let (p,h)=game.trackPoint(at:distance);return SCNVector3(Float(p.x+cos(h)*lateral),height,Float(p.z+sin(h)*lateral))
    }
    // The exported pack also contains invisible colliders and path markers.
    // Only the art belongs in the scene. Keep the authored tree and road scale.
    private func trackArt(_ name:String)->SCNNode? {
        if let prototype=prototypes[name] { return prototype.clone() }
        guard let source=obstacles?.named(name) else { return nil }
        let root=SCNNode(),copy=source.clone();root.name="run.track."+name;root.addChildNode(copy)
        var helpers:[SCNNode]=[]
        copy.enumerateChildNodes { node,_ in
            let name=node.name?.lowercased() ?? ""
            if ["collider","inv_fill","path_","dummy"].contains(where:{ name.contains($0) }) { helpers.append(node) }
        }
        helpers.forEach { $0.removeFromParentNode() }
        copy.enumerateChildNodes { node,_ in
            guard let geometry=node.geometry else { return }
            var ancestor:SCNNode?=node,isTree=false
            while let current=ancestor,current !== root {
                if current.name?.lowercased().contains("tree") == true { isTree=true }
                ancestor=current.parent
            }
            let material=SCNMaterial();material.lightingModel = .constant;material.isDoubleSided=true
            material.diffuse.contents=isTree ? treeImage : wallImage
            node.geometry=geometry.copy() as? SCNGeometry;node.geometry?.materials=[material]
        }
        // The GLB pack advances along +Z, while our course advances along -Z.
        root.eulerAngles.y = .pi
        prototypes[name]=root
        return root.clone()
    }
    private func section(_ segment:RunSegment,game:TempleRunGame)->SCNNode {
        let root=SCNNode();root.name="run.section.\(segment.id)"
        root.position=SCNVector3(Float(segment.start.x),0,Float(segment.start.z));root.eulerAngles.y = -Float(segment.heading)
        let start=segment.distance == 0 ? 0.0 : 3.0,end=max(start,segment.length-3)
        func straight(_ from:Double,_ to:Double) {
            var offset=from
            while offset < to-0.01 {
                let length=min(6,to-offset),center=offset+length/2
                let name=["straight_a","straight_b","straight_c","straight_d","straight_e"][Int(offset/6)%5]
                if let road=part(base,name,image:wallImage,floor:1.66) {
                    road.scale.z=Float(length/6);road.position.z = -Float(center);root.addChildNode(road)
                }
                offset += length
            }
        }
        var cursor=start
        let hazards=game.state.hazards.filter { $0.distance>=segment.distance+start && $0.distance<segment.distance+end }.sorted { $0.distance<$1.distance }
        for item in hazards {
            let local=item.distance-segment.distance
            straight(cursor,max(cursor,local-3))
            let name:String
            switch item.kind {
            case .smallRoot:name=item.lane<0 ? "stumble_b" : "stumble_a"
            case .largeRoot:name="jump_over_a"
            case .gate:name="slide_under_a"
            case .fire:name="jump_or_slide_a"
            case .gap:name="gap_small_a"
            case .brokenPath:name=item.lane == 0 ? "gap_small_a" : item.lane>0 ? "ledge_left_b" : "ledge_right_a"
            }
            if let art=trackArt(name) {
                art.position.z = -Float(local-3);root.addChildNode(art)
                if item.kind == .fire { addFire(to:art) }
            }
            cursor=max(cursor,local+6*(item.kind == .brokenPath ? 1.5 : 0.5))
            if item.kind == .brokenPath,item.lane != 0,let extensionPiece=trackArt(name) {
                extensionPiece.position.z = -Float(local+3);root.addChildNode(extensionPiece)
            }
        }
        straight(cursor,end)
        if let corner=trackArt(segment.junction == true ? "junction_a" : segment.turn == .left ? "turn_left_a" : "turn_right_a") {
            corner.position.z = -Float(segment.length-3);root.addChildNode(corner)
        }
        // A T junction visibly offers both exits. The unselected exit continues
        // beyond the junction; choosing it rebuilds the future route and objects.
        if segment.junction == true {
            let opposite = -Double(segment.turn.rawValue)
            if let road=part(base,"straight_a",image:wallImage,floor:1.66) {
                road.name="unusedExit";road.eulerAngles.y = .pi/2;road.position=SCNVector3(Float(opposite*6),0,-Float(segment.length));root.addChildNode(road)
            }
        }
        for offset in stride(from:0.0,to:segment.length,by:18.0) {
            for side in [-Float(1),Float(1)] {
                if let cliff=part(scenery,"cliff\(Int(offset/18)%3 == 0 ? "" : String(Int(offset/18)%3+1))",image:treeImage,center:true) {
                    cliff.scale=SCNVector3(1.8,1,1.8);cliff.position=SCNVector3(side*5,-7,-Float(offset+3));root.addChildNode(cliff)
                }
                if let tree=part(scenery,"treeAlone\(Int(offset/18)%4 == 0 ? "" : String(Int(offset/18)%4+1))",image:treeImage,center:true) {
                    tree.scale=SCNVector3(0.55,0.55,0.55);tree.position=SCNVector3(side*8,-1,-Float(offset+10));root.addChildNode(tree)
                }
                if let vegetation=part(scenery,"overgrowthTemple",image:treeImage,center:true) {
                    vegetation.position=SCNVector3(side*4,-0.5,-Float(offset+3));vegetation.scale=SCNVector3(0.8,0.8,0.8);root.addChildNode(vegetation)
                }
            }
        }
        let water=box(60,0.1,CGFloat(segment.length+20),color:.darkGray,position:SCNVector3(0,-6,-Float(segment.length/2)))
        water.geometry?.firstMaterial?.diffuse.contents=UIImage(named:"run_terrain.jpg") ?? waterTexture()
        water.geometry?.firstMaterial?.diffuse.contentsTransform=SCNMatrix4MakeScale(20,20,1)
        water.geometry?.firstMaterial?.diffuse.wrapS = .repeat;water.geometry?.firstMaterial?.diffuse.wrapT = .repeat
        root.addChildNode(water)
        return root
    }
    private func sparkTexture()->UIImage {
        UIGraphicsImageRenderer(size:CGSize(width:32,height:32)).image { r in
            let colors=[UIColor.white.cgColor,UIColor(red:1,green:0.8,blue:0.25,alpha:0.7).cgColor,UIColor.clear.cgColor] as CFArray
            if let gradient=CGGradient(colorsSpace:CGColorSpaceCreateDeviceRGB(),colors:colors,locations:[0,0.25,1]) {
                r.cgContext.drawRadialGradient(gradient,startCenter:CGPoint(x:16,y:16),startRadius:0,endCenter:CGPoint(x:16,y:16),endRadius:16,options:[])
            }
        }
    }
    private func sparkle()->SCNParticleSystem {
        let particles=SCNParticleSystem();particles.birthRate=12;particles.particleLifeSpan=0.8
        particles.particleSize=0.09;particles.particleSizeVariation=0.04;particles.particleVelocity=0.25
        particles.spreadingAngle=180;particles.emitterShape=SCNSphere(radius:0.65)
        particles.particleImage=sparkImage;particles.blendMode = .additive;particles.isLightingEnabled=false
        return particles
    }
    private func addFire(to root:SCNNode) {
        for side in [-Float(1),Float(1)] {
            let emitter=SCNNode();emitter.position=SCNVector3(side*1.8,1.35,3)
            emitter.eulerAngles.z=side * .pi/2
            let fire=sparkle();fire.birthRate=140;fire.particleLifeSpan=0.23;fire.particleVelocity=10
            fire.particleVelocityVariation=1.5;fire.particleSize=0.24;fire.spreadingAngle=8
            fire.emitterShape=SCNSphere(radius:0.08);fire.particleColor=UIColor.orange
            emitter.addParticleSystem(fire);root.addChildNode(emitter)
        }
    }
    private func coin(_ item:RunCoin,game:TempleRunGame)->SCNNode {
        let value=game.coinValue(for:item), key="coin.\(value)"
        let root=SCNNode(); root.name="run.coin.\(item.id)"
        if prototypes[key] == nil, let copy=coins[value-1]?.root.clone() {
            copy.enumerateChildNodes { node,_ in
                guard let geometry=node.geometry else { return }
                let material=SCNMaterial();material.lightingModel = .blinn
                material.diffuse.contents=coinImage;material.diffuse.intensity=0.85
                material.specular.contents=UIColor(white:0.35,alpha:1);material.shininess=0.6
                material.isDoubleSided=true
                node.geometry=geometry.copy() as? SCNGeometry;node.geometry?.materials=[material]
            }
            prototypes[key]=copy
        }
        if let prototype=prototypes[key] { root.addChildNode(prototype.clone());root.scale=SCNVector3(0.085,0.085,0.085) }
        root.position=position(game,item.distance,Double(item.lane)*TempleRunGame.laneSpacing,Float(item.height))
        root.eulerAngles.y = -Float(game.trackPoint(at:item.distance).1)
        return root
    }
    private func pickup(_ item:RunPickup,game:TempleRunGame)->SCNNode {
        let root=SCNNode();root.name="run.pickup."+item.kind.rawValue
        root.position=position(game,item.distance,0,Float(item.height ?? 1.5))
        let key="pickup."+item.kind.rawValue
        if let prototype=prototypes[key] {
            let node=prototype.clone();node.position=root.position;return node
        }
        if let source=powerups[item.kind]?.root {
            let copy=source.clone();copy.scale=SCNVector3(0.7,0.7,0.7);root.addChildNode(copy)
            copy.enumerateChildNodes { node,_ in
                for material in node.geometry?.materials ?? [] {
                    material.lightingModel = .constant;material.isDoubleSided=true
                    if item.kind == .shield,let image=material.diffuse.contents as? UIImage { material.diffuse.contents=invisibilityImage(image) }
                }
            }
        }
        let facing=SCNBillboardConstraint();facing.freeAxes = .Y;root.constraints=[facing]
        let glow=SCNNode(geometry:SCNPlane(width:1.35,height:1.35)),material=SCNMaterial()
        material.diffuse.contents=pickupGlowTexture(item.kind);material.diffuse.intensity=0.28
        material.lightingModel = .constant;material.blendMode = .add;material.isDoubleSided=true;material.writesToDepthBuffer=false
        glow.geometry?.materials=[material];glow.position.z = -0.04;root.addChildNode(glow)
        let sparks=sparkle();sparks.birthRate=8;sparks.particleSize=0.055;sparks.particleSizeVariation=0.015
        root.addParticleSystem(sparks)
        prototypes[key]=root.clone()
        return root
    }
    private func invisibilityImage(_ image:UIImage)->UIImage {
        let format=UIGraphicsImageRendererFormat();format.scale=1
        return UIGraphicsImageRenderer(size:image.size,format:format).image { renderer in
            image.draw(in:CGRect(origin:.zero,size:image.size))
            renderer.cgContext.setBlendMode(.sourceIn)
            let colors=[UIColor(red:0.78,green:0.97,blue:1,alpha:1).cgColor,UIColor(red:0.12,green:0.62,blue:0.96,alpha:1).cgColor] as CFArray
            if let gradient=CGGradient(colorsSpace:CGColorSpaceCreateDeviceRGB(),colors:colors,locations:[0,1]) {
                renderer.cgContext.drawLinearGradient(gradient,start:.zero,end:CGPoint(x:0,y:image.size.height),options:[])
            }
        }
    }
    private func pickupGlowTexture(_ kind:RunPower)->UIImage {
        let format=UIGraphicsImageRendererFormat();format.scale=1
        return UIGraphicsImageRenderer(size:CGSize(width:64,height:64),format:format).image { renderer in
            let color:UIColor=kind == .shield ? .cyan : kind == .boost ? .orange : .yellow
            let colors=[UIColor.white.withAlphaComponent(0.55).cgColor,color.withAlphaComponent(0.16).cgColor,UIColor.clear.cgColor] as CFArray
            if let gradient=CGGradient(colorsSpace:CGColorSpaceCreateDeviceRGB(),colors:colors,locations:[0,0.3,1]) {
                renderer.cgContext.drawRadialGradient(gradient,startCenter:CGPoint(x:32,y:32),startRadius:0,endCenter:CGPoint(x:32,y:32),endRadius:32,options:[])
            }
        }
    }
    private func makeRunner(_ selected:RunHero) {
        runner.removeFromParentNode();runner=SCNNode()
        runnerAsset=RunGLBAsset(name:"run_"+selected.rawValue)
        if let asset=runnerAsset {
            asset.root.scale=SCNVector3(0.085,0.085,0.085);asset.root.position.y=0.46;runner.addChildNode(asset.root)
        }
        protection=SCNNode();protection.position.y=0.75;protection.addParticleSystem(sparkle())
        runner.addChildNode(protection);scene.rootNode.addChildNode(runner)
    }
    func update(_ game:TempleRunGame,time:Double) {
        SCNTransaction.begin();SCNTransaction.disableActions=true
        defer { SCNTransaction.commit() }
        if session != game.state.session {
            session=game.state.session;trackRevision=game.state.trackRevision ?? 0;world.childNodes.forEach { $0.removeFromParentNode() };sections=[:];objects=[:]
            for _ in monkeys.count..<3 {
                if let asset=RunGLBAsset(name:"run_monkey") {
                    let root=SCNNode();asset.root.scale=SCNVector3(0.12,0.12,0.12);root.addChildNode(asset.root);scene.rootNode.addChildNode(root);monkeys.append((root,asset))
                }
            }
            if let temple=part(base,"temple_opening",image:wallImage,floor:1.66) { temple.position.z=6;world.addChildNode(temple) }
        }
        let rerouted = trackRevision != (game.state.trackRevision ?? 0)
        if rerouted {
            trackRevision=game.state.trackRevision ?? 0
            for segment in game.state.segments {
                guard let node=sections[segment.id] else { continue }
                node.position=SCNVector3(Float(segment.start.x),0,Float(segment.start.z));node.eulerAngles.y = -Float(segment.heading)
                node.childNode(withName:"unusedExit",recursively:false)?.position.x = -Float(segment.turn.rawValue)*6
            }
        }
        if hero != game.profile.hero { hero=game.profile.hero;makeRunner(game.profile.hero) }
        let visible=game.state.segments.filter { $0.end > game.state.distance-20 && $0.distance < game.state.distance+75 }
        for segment in visible where sections[segment.id]==nil { let node=section(segment,game:game);world.addChildNode(node);sections[segment.id]=node }
        let ids=Set(visible.map(\.id));for id in Array(sections.keys) where !ids.contains(id) { sections[id]?.removeFromParentNode();sections.removeValue(forKey:id) }
        var wanted=Set<Int>()
        for item in game.state.coins where item.distance>game.state.distance-2 && item.distance<game.state.distance+70 && !game.state.processed.contains(item.id) {
            if rerouted { objects[item.id]?.position=position(game,item.distance,Double(item.lane)*TempleRunGame.laneSpacing,Float(item.height)) };wanted.insert(item.id);if objects[item.id]==nil { let node=coin(item,game:game);world.addChildNode(node);objects[item.id]=node };objects[item.id]?.eulerAngles.y = -Float(game.trackPoint(at:item.distance).1)+Float(time*3.2+Double(item.id%15)*0.08)
        }
        for item in game.state.pickups where item.distance>game.state.distance-2 && item.distance<game.state.distance+70 && !game.state.processed.contains(item.id) {
            if rerouted { objects[item.id]?.position=position(game,item.distance,0,Float(item.height ?? 1.5)) };wanted.insert(item.id);if objects[item.id]==nil { let node=pickup(item,game:game);world.addChildNode(node);objects[item.id]=node };objects[item.id]?.position.y=Float(item.height ?? 1.5)+Float(sin(time*3)*0.07)
        }
        for id in Array(objects.keys) where !wanted.contains(id) { objects[id]?.removeFromParentNode();objects.removeValue(forKey:id) }
        let (p,heading)=game.trackPoint(at:game.state.distance)
        runner.position=position(game,game.state.distance,game.state.lateral,Float(game.jumpHeight));runner.eulerAngles.y = -Float(game.state.turnTime == nil ? heading : game.state.cameraHeading)
        runner.isHidden=game.state.phase == .dead;protection.isHidden = game.state.power != .boost && game.state.wingTime<=0
        runner.opacity=game.state.power == .shield ? 0.32 : 1
        if game.state.action == .jump { runnerAsset?.pose("Jump",time:game.state.actionTime*0.7,loop:false) }
        else if game.state.action == .slide {
            if game.state.actionTime < 0.1 { runnerAsset?.pose("Slide Start",time:game.state.actionTime,loop:false) }
            else { runnerAsset?.pose("Slide Loop",time:game.state.actionTime-0.1) }
        } else if game.state.chaseTime>7.66 { runnerAsset?.pose("Stumble",time:8-game.state.chaseTime,loop:false) }
        else { runnerAsset?.pose("Run",time:game.state.distance/13) }
        for (index,pair) in monkeys.enumerated() {
            pair.0.isHidden=game.state.distance>22 && game.state.chaseTime==0
            if pair.0.isHidden { continue }
            let behind=game.state.chaseTime>0 ? 2.2 : 6.5
            let distance=game.state.distance-behind-Double(index)*0.5
            pair.0.position=position(game,distance,Double(index-1)*0.45);pair.0.eulerAngles.y = -Float(game.trackPoint(at:distance).1)
            pair.1.pose("Run",time:game.state.distance/13+Double(index)*0.04)
        }
        let yaw=game.state.cameraHeading
        camera.position=SCNVector3(Float(p.x-sin(yaw)*6),3.5,Float(p.z+cos(yaw)*6))
        // Use the world's vertical axis. The one-argument look(at:) reuses the
        // camera's current up vector, accumulating roll on consecutive turns.
        camera.look(at:SCNVector3(Float(p.x+sin(yaw)*8),-0.07,Float(p.z-cos(yaw)*8)),up:SCNVector3(0,1,0),localFront:SCNVector3(0,0,-1))
    }
}
