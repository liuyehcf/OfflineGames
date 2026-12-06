import Foundation
import SceneKit
import UIKit
import Testing
@testable import OfflineGames

@Suite(.serialized)
@MainActor
struct TempleRunTests {
    private func storage() -> UserDefaults { UserDefaults(suiteName:"TempleRunTests.\(UUID().uuidString)")! }
    private func game() -> TempleRunGame {
        let game=TempleRunGame(defaults:storage());game.start(seed:7)
        game.state.hazards=[];game.state.coins=[];game.state.pickups=[];return game
    }
    private func advance(_ game:TempleRunGame,_ seconds:Double) { for _ in 0..<Int(seconds*60) { game.tick(1.0/60) } }
    private func hazard(_ kind:RunHazardKind,_ lane:Int=0) -> RunHazard { .init(id:999,kind:kind,distance:20,lane:lane) }
    @Test func originalMeshesHaveSkinningTexturesAndMeasuredActionClips() throws {
        let asset=try #require(RunGLBAsset(name:"run_guy"))
        #expect(asset.nodes.count > 35)
        #expect(abs(Double(try #require(asset.clips["Jump"]).duration)-0.5)<0.001)
        var skins=0,vertices=0
        asset.root.enumerateChildNodes { node,_ in
            if node.skinner != nil { skins += 1 }
            vertices += node.geometry?.sources(for:.vertex).first?.vectorCount ?? 0
        }
        #expect(skins > 0);#expect(vertices > 900)
        #expect(try #require(asset.named("Bip01")).position.y > 4)
        let scenery=try #require(RunGLBAsset(name:"run_scenery"))
        let cliff=try #require(scenery.named("cliff"))
        #expect(abs(cliff.scale.x-0.1)<0.0001);#expect(cliff.position.x>70)
        let track=try #require(RunGLBAsset(name:"run_base"));#expect(track.named("straight_a") != nil)
        var triangles=0;track.root.enumerateChildNodes { node,_ in triangles += node.geometry?.elements.reduce(0) { $0+$1.primitiveCount } ?? 0 }
        #expect(triangles > 1000)
    }
    @Test func frameUpdateProcessingTimeIsMeasuredAfterAssetsAreLoaded() {
        let game=game(),world=TempleWorld();world.update(game,time:0)
        let start=ProcessInfo.processInfo.systemUptime
        for frame in 0..<120 { game.state.distance=24+Double(frame)/60*13;world.update(game,time:Double(frame)/60) }
        let mean=(ProcessInfo.processInfo.systemUptime-start)/120*1000
        print(String(format:"RUNNER_FRAME_CPU_MEAN_MS %.3f",mean))
        #expect(mean.isFinite)
    }
    @Test func cameraKeepsTheHorizonLevelAcrossSixteenConsecutiveTurns() {
        let game=game(),world=TempleWorld()
        var segments:[RunSegment]=[],start=RunPoint(x:0,z:0),heading=0.0
        for index in 0..<18 {
            let turn:RunTurn=index<8 ? .right : .left
            let piece=RunSegment(id:index+1,start:start,distance:Double(index)*60,length:60,heading:heading,turn:turn)
            segments.append(piece);start=piece.point(piece.end);heading += Double(turn.rawValue) * .pi/2
        }
        game.state.segments=segments;game.state.power = .boost;game.state.powerTime=100
        var maximumRoll=Float(0),minimumUp=Float(1)
        for frame in 0..<2300 {
            game.tick(1.0/60);world.update(game,time:Double(frame)/60)
            maximumRoll=max(maximumRoll,abs(world.camera.simdWorldTransform.columns.0.y))
            minimumUp=min(minimumUp,world.camera.simdWorldTransform.columns.1.y)
        }
        #expect(game.state.phase == .running);#expect((game.state.turnsMade ?? 0)>=16)
        #expect(maximumRoll<0.001);#expect(minimumUp>0.95)
    }
    @Test func alternateExitKeepsVisibleSectionAndCoinInstances() throws {
        let game=game(),world=TempleWorld(),corner=game.segment.end
        game.state.segments[0].junction=true;game.state.distance=corner-4
        game.state.coins=[.init(id:9001,distance:corner+4,lane:0)]
        world.update(game,time:0)
        let id=game.state.segments[1].id
        let road=try #require(world.scene.rootNode.childNode(withName:"run.section.\(id)",recursively:true))
        let coin=try #require(world.scene.rootNode.childNode(withName:"run.coin.9001",recursively:true))
        let before=coin.position.x
        game.swipe(game.segment.turn == .left ? .right : .left);world.update(game,time:0.1)
        #expect(road === world.scene.rootNode.childNode(withName:"run.section.\(id)",recursively:true))
        #expect(coin === world.scene.rootNode.childNode(withName:"run.coin.9001",recursively:true))
        #expect(abs(before-coin.position.x)>7.9)
    }
    @Test func cachedTrackActuallyRendersStoneAboveTheWater() throws {
        let game=game(),world=TempleWorld();world.update(game,time:0)
        let camera=SCNNode(); camera.camera=SCNCamera(); camera.camera?.usesOrthographicProjection=true
        camera.camera?.orthographicScale=0.8; camera.position=SCNVector3(0,6,-15)
        camera.look(at:SCNVector3(0,0,-15),up:SCNVector3(0,0,-1),localFront:SCNVector3(0,0,-1))
        world.scene.rootNode.addChildNode(camera)
        let renderer=SCNRenderer(device:nil,options:nil);renderer.scene=world.scene;renderer.pointOfView=camera
        // Check rendered pixels, not just node names: a flattened imported mesh
        // can retain its name/bounds while its visible triangles disappear.
        let image=try #require(renderer.snapshot(atTime:0,with:CGSize(width:96,height:96),antialiasingMode:.none).cgImage)
        let context=try #require(CGContext(data:nil,width:96,height:96,bitsPerComponent:8,bytesPerRow:384,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue))
        context.draw(image,in:CGRect(x:0,y:0,width:96,height:96));let bytes=try #require(context.data).assumingMemoryBound(to:UInt8.self)
        var sandstone=0
        for pixel in 0..<(96*96) {
            let i=pixel*4, r=Int(bytes[i]), g=Int(bytes[i+1]), b=Int(bytes[i+2])
            if r>g && g>b && r-b>24 { sandstone += 1 }
        }
        #expect(sandstone>96*96/3)
    }
    @Test func upgradedCoinsRenderGoldRedAndBlueForTheirFaceValues() throws {
        let game=game();game.profile.upgrades["coinValue"]=5;game.state.distance=2100
        game.state.segments=[.init(id:1,start:.init(x:0,z:0),distance:2000,length:240,heading:0,turn:.right)]
        let ids=[100,102,103]
        game.state.coins=ids.enumerated().map { .init(id:$0.element,distance:2101+Double($0.offset),lane:0,height:0.5) }
        let world=TempleWorld();world.update(game,time:0)
        let scene=SCNScene();scene.background.contents=UIColor(white:0.1,alpha:1)
        for (index,id) in ids.enumerated() {
            let coin=try #require(world.scene.rootNode.childNode(withName:"run.coin.\(id)",recursively:true)).clone()
            coin.scale=SCNVector3(0.2,0.2,0.2);coin.position=SCNVector3(Float(index-1)*2,0,0);coin.eulerAngles=SCNVector3Zero
            scene.rootNode.addChildNode(coin)
        }
        let camera=SCNNode();camera.camera=SCNCamera();camera.camera?.usesOrthographicProjection=true
        camera.camera?.orthographicScale=1;camera.position=SCNVector3(0,0,8);scene.rootNode.addChildNode(camera)
        let renderer=SCNRenderer(device:nil,options:nil);renderer.scene=scene;renderer.pointOfView=camera;renderer.autoenablesDefaultLighting=true
        let image=try #require(renderer.snapshot(atTime:0,with:CGSize(width:600,height:200),antialiasingMode:.multisampling4X).cgImage)
        let context=try #require(CGContext(data:nil,width:600,height:200,bitsPerComponent:8,bytesPerRow:2400,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue))
        context.draw(image,in:CGRect(x:0,y:0,width:600,height:200))
        let bytes=try #require(context.data).assumingMemoryBound(to:UInt8.self)
        var channels=Array(repeating:[0.0,0.0,0.0],count:3),counts=[0,0,0]
        for y in 0..<200 { for x in 0..<600 {
            let offset=(y*600+x)*4,r=Double(bytes[offset]),g=Double(bytes[offset+1]),b=Double(bytes[offset+2])
            if max(r,g,b)-min(r,g,b)>40,max(r,g,b)>60 {
                let column=x/200;channels[column][0] += r;channels[column][1] += g;channels[column][2] += b;counts[column] += 1
            }
        } }
        #expect(counts.allSatisfy { $0>100 })
        #expect(channels[0][1]>channels[0][0]*0.65);#expect(channels[0][2]<channels[0][0]*0.5)
        #expect(channels[1][0]>channels[1][2]*1.4)
        #expect(channels[2][2]>channels[2][0]*1.4)
    }
    @Test func swipeFiresOnMovementAndNeverRepeatsOnRelease() {
        var input=RunSwipeTracker(start:CGPoint(x:100,y:100))
        #expect(input.move(to:CGPoint(x:100,y:88),width:375)==nil)
        #expect(input.move(to:CGPoint(x:100,y:60),width:375)=="jump")
        #expect(input.move(to:CGPoint(x:100,y:20),width:375)==nil)
        #expect(input.dispatched)
    }
    @Test func tiltCalibratesOnItsFirstValidSampleAndDoesNotDrift() {
        var input=RunTiltInput()
        #expect(input.value(x:0.12,y:-0.6,z:-0.7,orientation:0,sensitivity:1)==0)
        #expect(input.value(x:0.12,y:-0.6,z:-0.7,orientation:0,sensitivity:1)==0)
        #expect(input.value(x:0.25,y:-0.6,z:-0.7,orientation:0,sensitivity:1)>0)
        #expect(input.value(x:0.0,y:-0.6,z:-0.7,orientation:0,sensitivity:1)<0)
        #expect(input.value(x:0.6,y:0.2,z:-0.7,orientation:1,sensitivity:1)==0)
    }
    @Test func jumpingMatchesTheOriginalClipPlaybackRatio() {
        let game=game();game.jump();advance(game,0.35);#expect(game.jumpHeight>1.95)
        advance(game,0.4);#expect(game.state.action == .run)
    }
    @Test func continuousMovementAcceleratesAndPausingFreezesTheWholeRun() {
        let game=game();let speed=game.speed;advance(game,1)
        #expect(game.state.distance > 7);#expect(game.speed > speed)
        game.pause();let distance=game.state.distance;game.tick(1);game.jump();game.slide();game.moveSide(1)
        #expect(game.state.distance == distance);#expect(game.state.action == .run)
        game.resume();advance(game,0.5);#expect(game.state.distance > distance)
    }
    @Test func chasersBehindTheStartingLineHaveTheirOwnWorldPositions() {
        let game=game();let (point,heading)=game.trackPoint(at:-5)
        #expect(point.x == 0);#expect(point.z == 5);#expect(heading == 0)
    }
    @Test func generatedPathsConnectAndTurnAtRightAnglesWithSafeSpacing() {
        let game=game()
        for (a,b) in zip(game.state.segments,game.state.segments.dropFirst()) {
            #expect(a.point(a.end) == b.start);#expect(a.end == b.distance)
            #expect(abs(abs(b.heading-a.heading)-Double.pi/2) < 0.00001)
        }
        let populated=TempleRunGame(defaults:storage());populated.start(seed:8)
        for segment in populated.state.segments {
            let hazards=populated.state.hazards.filter { $0.distance >= segment.distance && $0.distance < segment.end }
            for h in hazards { #expect(h.distance-segment.distance >= 15);#expect(segment.end-h.distance >= 17) }
            for (a,b) in zip(hazards,hazards.dropFirst()) { #expect(b.distance-a.distance >= 16) }
        }
    }
    @Test func correctCornerSwipeIsBufferedAndMissedOrWrongTurnsFail() {
        let game=game();let first=game.segment
        game.state.distance=first.end-1;game.swipe(first.turn);game.tick(0.2)
        #expect(game.state.phase == .running);#expect(game.state.distance > first.end)
        let missed=self.game();missed.state.distance=missed.segment.end-0.1;missed.tick(0.25);#expect(missed.state.phase == .dead)
        let wrong=self.game();wrong.state.distance=wrong.segment.end-1;wrong.swipe(wrong.segment.turn == .left ? .right : .left);#expect(wrong.state.phase == .dead)
    }
    @Test func approachingCornerSwipesAndSlightlyLateSwipesReachTheActualExit() {
        for direction in [RunTurn.left,.right] {
            let game=game();game.state.segments[0].turn=direction
            game.state.segments[1].heading=Double(direction.rawValue) * .pi/2
            let end=game.segment.end
            game.state.distance=end-game.speed*0.7;game.preferTilt=true
            game.swipe(direction)
            #expect(game.state.turnIntent == direction);#expect(game.state.chaseTime == 0)
            #expect(game.state.distance<end)
            advance(game,1)
            #expect(game.state.phase == .running);#expect(game.state.turnsMade == 1)
            #expect(game.state.lastTurn == direction)
            #expect(abs(game.state.cameraHeading-Double(direction.rawValue) * .pi/2)<0.01)
        }
        let late=game();let turn=late.segment.turn
        late.state.distance=late.segment.end-0.01;late.tick(0.04)
        #expect(late.state.phase == .running);late.swipe(turn);late.tick(0.1)
        #expect(late.state.turnsMade == 1);#expect(late.state.phase == .running)
    }
    @Test func lastFractionBeforeACornerCannotSkipItsTurnCheck() {
        let turned=game(),end=turned.segment.end,turn=turned.segment.turn
        turned.state.distance=end-0.0005
        #expect(turned.segment.end == end)
        turned.swipe(turn);turned.tick(0.04)
        #expect(turned.state.turnsMade == 1);#expect(turned.state.phase == .running)
        let missed=game();missed.state.distance=missed.segment.end-0.0005
        missed.tick(0.2);#expect(missed.state.phase == .dead)
    }
    @Test func multiValueCoinRowsKeepGoldAndAwardTheShownFaceValues() {
        let game=game();game.profile.upgrades["coinValue"]=5;game.state.distance=2100
        game.state.segments=[.init(id:1,start:.init(x:0,z:0),distance:0,length:3000,heading:0,turn:.right)]
        game.state.coins=(0..<4).map { .init(id:100+$0,distance:2101+Double($0)*0.65,lane:0,height:0.5) }
        advance(game,0.5)
        #expect(game.state.collected == 4);#expect(game.state.coinsEarned == 7)
    }
    @Test func bothJunctionExitsRerouteTheConnectedCourseAndSurviveSaving() {
        let defaults=storage()
        let game=TempleRunGame(defaults:defaults);game.start(seed:7)
        game.state.hazards=[];game.state.coins=[];game.state.pickups=[]
        let end=game.segment.end
        game.state.segments[0].junction=true;game.state.distance=end-6
        let other:RunTurn=game.segment.turn == .left ? .right : .left
        game.swipe(other);advance(game,0.8)
        #expect(game.state.phase == .running);#expect(game.state.lastTurn == other)
        #expect(game.state.trackRevision == 1)
        for (a,b) in zip(game.state.segments,game.state.segments.dropFirst()) {
            #expect(a.point(a.end) == b.start)
            #expect(abs(b.heading-a.heading-Double(a.turn.rawValue) * .pi/2)<0.001)
        }
        game.save()
        let restored=TempleRunGame(defaults:defaults)
        #expect(restored.state.phase == .paused)
        #expect(restored.state.trackRevision == 1);#expect(restored.state.lastTurn == other)
        #expect(restored.segment.heading == game.segment.heading)
    }
    @Test func originalObstacleArtHasNoVisibleCollisionBoxesAndCoinsHaveTheirTexture() throws {
        let game=game();game.state.distance=16
        game.state.hazards=[.init(id:100,kind:.largeRoot,distance:30,lane:0),.init(id:101,kind:.gate,distance:54,lane:0)]
        game.state.coins=[.init(id:102,distance:20,lane:0,height:0.5)]
        game.state.pickups=[.init(id:103,distance:24,kind:.magnet,height:2.5)]
        let world=TempleWorld();world.update(game,time:1)
        #expect(world.scene.rootNode.childNode(withName:"run.track.jump_over_a",recursively:true) != nil)
        #expect(world.scene.rootNode.childNode(withName:"run.track.slide_under_a",recursively:true) != nil)
        let coin=try #require(world.scene.rootNode.childNode(withName:"run.coin.102",recursively:true))
        var textured=0,helpers=0
        coin.enumerateChildNodes { node,_ in if node.geometry?.firstMaterial?.diffuse.contents is UIImage { textured += 1 } }
        world.scene.rootNode.enumerateChildNodes { node,_ in
            if node.geometry != nil,node.name?.lowercased().contains("collider") == true { helpers += 1 }
        }
        #expect(textured>0);#expect(helpers == 0)
        for name in ["run_yellow","run_red","run_blue"] {
            let mesh=try #require(RunGLBAsset(name:name)),bounds=mesh.root.boundingBox
            #expect(bounds.max.x-bounds.min.x>3.2)
            #expect(bounds.max.y-bounds.min.y>3.2)
        }
        for kind in RunPower.allCases {
            let asset=try #require(RunGLBAsset(name:"run_pickup_"+kind.rawValue))
            var vertices=0;asset.root.enumerateChildNodes { node,_ in vertices += node.geometry?.sources(for:.vertex).first?.vectorCount ?? 0 }
            #expect(vertices>=4)
        }
    }
    @Test func generatedCoinsFormDenseRowsAndPickupsStayAwayFromHazards() {
        let game=TempleRunGame(defaults:storage());game.start(seed:23)
        var adjacentPairs=0
        for (a,b) in zip(game.state.coins,game.state.coins.dropFirst()) where abs(b.distance-a.distance-0.65)<0.001 {
            #expect(a.lane == b.lane);adjacentPairs += 1
        }
        #expect(adjacentPairs>30)
        for pickup in game.state.pickups {
            #expect(!game.state.hazards.contains { abs($0.distance-pickup.distance)<8 })
            #expect(pickup.height == 2.5)
        }
        for (a,b) in zip(game.state.pickups,game.state.pickups.dropFirst()) { #expect(b.distance-a.distance>=300) }
    }
    @Test func elevatedPowerupsNeedAJumpAndLandingOnTheBrokenSideFalls() {
        let walking=game();walking.state.pickups=[.init(id:1,distance:3,kind:.magnet,height:2.5)]
        advance(walking,0.5);#expect(walking.state.power == nil)
        let jumping=game();jumping.state.pickups=walking.state.pickups;jumping.jump();advance(jumping,0.5)
        #expect(jumping.state.power == .magnet)
        let ledge=game();ledge.state.hazards=[.init(id:2,kind:.brokenPath,distance:10,lane:1)]
        ledge.state.distance=8;ledge.state.lateral = -0.8;ledge.state.targetLateral = -0.8
        advance(ledge,0.3);#expect(ledge.state.phase == .running)
        ledge.steer(0.8);advance(ledge,0.4);#expect(ledge.state.phase == .dead)
    }
    @Test func straightRoadTouchSteersButOriginalTiltSwipeStumbles() {
        let game=game();game.preferTilt=false;game.swipe(.right);advance(game,0.5);#expect(game.state.lateral > 0.75)
        game.steer(20);#expect(game.state.targetLateral == 0.8)
        game.preferTilt=true;game.swipe(.left);#expect(game.state.chaseTime > 0)
    }
    @Test func oneSmallRootStumblesAndTwoWhileChasedLose() {
        let game=game();game.collide(hazard(.smallRoot));#expect(game.state.phase == .running);#expect(game.state.chaseTime == 8)
        game.collide(hazard(.smallRoot));#expect(game.state.phase == .dead)
        let recovered=self.game();recovered.collide(hazard(.smallRoot));recovered.state.segments[0].length=1000;advance(recovered,8.2);recovered.collide(hazard(.smallRoot));#expect(recovered.state.phase == .running)
    }
    @Test func steeringAroundSmallRootsDoesNotRequireJumping() {
        let game=game();game.state.lateral=0.8;game.collide(hazard(.smallRoot));#expect(game.state.chaseTime == 0)
        game.collide(hazard(.brokenPath,-1));#expect(game.state.phase == .running)
    }
    @Test func jumpTimingClearsLargeRootsAndGapsButNotTheLowGate() {
        let game=game();game.jump();game.state.actionTime=0.35
        #expect(game.jumpHeight > 1.95);game.collide(hazard(.largeRoot));game.collide(hazard(.gap));#expect(game.state.phase == .running)
        game.collide(hazard(.gate));#expect(game.state.phase == .dead)
    }
    @Test func slideClearsGateAndFireButCannotClearTheGap() {
        let game=game();game.slide();game.collide(hazard(.gate));game.collide(hazard(.fire));#expect(game.state.phase == .running)
        game.collide(hazard(.gap));#expect(game.state.phase == .dead)
    }
    @Test func actionDurationsEndAndLongFrameDoesNotSkipAcrossTheMap() {
        let game=game();game.jump();advance(game,1);#expect(game.state.action == .run)
        let before=game.state.distance;game.tick(30);#expect(game.state.distance-before < 10)
    }
    @Test func coinsRequireLateralAlignmentAndAreNeverCountedTwice() {
        let game=game();game.state.coins=[.init(id:1,distance:1,lane:1)];advance(game,0.5);#expect(game.state.coinsEarned == 0)
        game.state.lateral=0.8;game.state.targetLateral=0.8;game.state.coins.append(.init(id:2,distance:game.state.distance+1,lane:1))
        advance(game,0.5);#expect(game.state.coinsEarned == 1);advance(game,0.5);#expect(game.state.coinsEarned == 1)
    }
    @Test func magnetCollectsAcrossThePathAndItsUpgradeMultipliesCoins() {
        let game=game();game.profile.upgrades["magnet"]=3;game.apply(.magnet)
        game.state.coins=[.init(id:1,distance:1,lane:-1),.init(id:2,distance:1.1,lane:1)]
        advance(game,0.5);#expect(game.state.collected == 2);#expect(game.state.coinsEarned == 4)
    }
    @Test func coinValuesRespectOriginalDistanceThresholdUpgrades() {
        let game=game();#expect(game.coinValue(at:10000) == 1)
        game.profile.upgrades["coinValue"]=1;#expect(game.coinValue(at:1499) == 1);#expect(game.coinValue(at:1500) == 2)
        game.profile.upgrades["coinValue"]=3;#expect(game.coinValue(at:2999) == 2);#expect(game.coinValue(at:3000) == 3)
        game.profile.upgrades["coinValue"]=5;#expect(game.coinValue(at:2000) == 3)
    }
    @Test func protectionAvoidsHazardsAndBoostAutomaticallyTakesTurns() {
        let game=game();game.apply(.shield)
        for kind in RunHazardKind.allCases { game.collide(hazard(kind)) };#expect(game.state.phase == .running)
        let boosted=self.game();boosted.apply(.boost);boosted.state.distance=boosted.segment.end-0.1;boosted.tick(0.1);#expect(boosted.state.phase == .running)
    }
    @Test func megaCoinUpgradeAddsItsFullAward() {
        let game=game();game.apply(.megaCoin);#expect(game.state.coinsEarned == 50)
        game.profile.upgrades["megaCoin"]=5;game.apply(.megaCoin);#expect(game.state.coinsEarned == 200)
    }
    @Test func resurrectionRequiresAdvanceActivationAndConsumesOnlyOneWing() {
        let game=game();game.armWings();#expect(game.profile.wings == 0);#expect(game.state.wingTime == 30)
        game.collide(hazard(.largeRoot));#expect(game.state.phase == .running);#expect(game.state.revives == 1);#expect(game.protected)
        game.state.powerTime=0;game.state.power=nil;game.collide(hazard(.largeRoot));#expect(game.state.phase == .dead)
    }
    @Test func bankAndBestScoreAreRecordedOnceAndSurviveRelaunch() {
        let defaults=storage(),game=TempleRunGame(defaults:defaults);game.start(seed:3);game.state.coinsEarned=12
        game.collide(hazard(.largeRoot));#expect(game.profile.wallet == 12)
        game.collide(hazard(.largeRoot));#expect(game.profile.wallet == 12)
        let restored=TempleRunGame(defaults:defaults);#expect(restored.profile.wallet == 12);#expect(restored.state.phase == .dead)
    }
    @Test func restartingBankedAnUnfinishedRunWithoutLosingItsCoins() {
        let game=game();game.state.coinsEarned=7;game.pause();game.start(seed:9)
        #expect(game.profile.wallet == 7);#expect(game.state.coinsEarned == 0)
    }
    @Test func savedLiveRunResumesPausedWithIdenticalObjectsAndRandomState() {
        let defaults=storage(),game=TempleRunGame(defaults:defaults);game.start(seed:123);game.jump();game.tick(0.2);game.save()
        let restored=TempleRunGame(defaults:defaults)
        #expect(restored.state.phase == .paused);#expect(restored.state.distance == game.state.distance)
        #expect(restored.state.random.seed == game.state.random.seed);#expect(restored.state.coins.count == game.state.coins.count)
        #expect(restored.state.action == .jump)
    }
    @Test func upgradesHeroesAndWingsUseOnlyTheLocalWallet() {
        let game=game();#expect(!game.buyWings());game.profile.wallet=12000
        #expect(game.buyHero(.scarlett));#expect(game.profile.wallet == 2000);#expect(game.profile.hero == .scarlett)
        #expect(game.upgrade("magnet"));#expect(game.profile.upgrades["magnet"] == 2)
        #expect(game.buyWings());#expect(game.profile.wallet == 500)
        #expect(!game.upgrade("unknown"))
    }
    @Test func objectivesIncreaseTheOriginalTenTimesMultiplier() {
        let game=game();#expect(game.multiplier == 10);game.state.distance=501;game.tick(0.01)
        #expect(game.profile.goals.contains("distance500"));#expect(game.multiplier > 10)
    }
}
