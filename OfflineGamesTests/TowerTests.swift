import Foundation
import Testing
@testable import OfflineGames

@Suite(.serialized) @MainActor
struct TowerTests {
    private func store()->UserDefaults { UserDefaults(suiteName:"Tower.\(UUID())")! }
    private func dropTime(_ r:TowerRun, after t:Double, error:Double=0) throws -> Double {
        try #require((0..<1000).lazy.map { t+Double($0)*0.008 }.first { abs(r.crane(at:$0)-r.top(at:$0+TowerRun.fallDuration)-error)<0.028 })
    }
    @Test func fullFloorsSwayOnOffsetsAndThreeMissesEndQuickPlay() throws {
        var r=TowerRun(kind:.blue,cityMode:false);let first=r.release(at:0), duplicate=r.release(at:0.01);#expect(first && !duplicate);r.resolve(try #require(r.drop))
        let t=try dropTime(r,after:0.5,error:0.45);let released=r.release(at:t);#expect(released);r.resolve(try #require(r.drop))
        #expect(r.height==2 && r.instability>0.15);#expect(abs(r.floors[1].x-r.floors[0].x)>0.38)
        var now=t+1
        for life in [2,1,0] {
            let fail=try dropTime(r,after:now,error:0.90);let dropped=r.release(at:fail);#expect(dropped);let d=try #require(r.drop);#expect(d.miss);r.resolve(d);r.resolve(d)
            #expect(r.height==2 && r.lives==life);now=fail+1
        }
        let afterFinish=r.release(at:now);#expect(r.finished && !afterFinish)
    }
    @Test func narrowFloorsKeepClearanceInPortraitAndLandscape() {
        let portrait=CGSize(width:402,height:730), landscape=CGSize(width:780,height:310)
        #expect(abs(TowerStage.floorWidth(in:portrait)/portrait.width-0.16)<0.001)
        #expect(abs(TowerStage.floorWidth(in:landscape)/landscape.height-0.18)<0.001)
    }
    @Test func firstDropIsForgivingButLaterFloorsNeedNearlyHalfOverlap() throws {
        var r=TowerRun(kind:.blue,cityMode:false)
        let t=0.84
        #expect(abs(r.crane(at:t))>1)
        let released=r.release(at:t);#expect(released)
        let first=try #require(r.drop);#expect(!first.miss);r.resolve(first)
        for direction in [-1.0,1.0] {
            var inside=r,outside=r
            let hit=try dropTime(inside,after:1.3,error:direction*0.53)
            let miss=try dropTime(outside,after:1.3,error:direction*0.61)
            let releasedInside=inside.release(at:hit), releasedOutside=outside.release(at:miss)
            #expect(releasedInside && releasedOutside)
            #expect(inside.drop?.miss==false && outside.drop?.miss==true)
        }
    }
    @Test func savedDropKeepsItsOriginalJudgementAcrossTheCalibration() throws {
        let defaults=store()
        var r=TowerRun(kind:.blue,cityMode:false)
        r.height=1;r.floors=[.init(number:1,x:0)];r.clock=1.1
        let d=TowerDrop(id:UUID(),time:1,x:0.67,miss:false)
        r.drop=d
        var old=TowerSave();old.run=r
        LocalSave.write(old,key:"tower.city.v1",defaults:defaults)
        let restored=TowerGame(defaults:defaults);restored.resume(at:10)
        #expect(restored.state.run?.drop==d)
        #expect(restored.settle(d,at:10.3))
        #expect(restored.state.run?.height==2 && restored.state.run?.lives==3)
    }
    @Test func centreDropsExtendATimedComboButItsBonusExpires() throws {
        var r=TowerRun(kind:.blue,cityMode:false);_=r.release(at:0);r.resolve(try #require(r.drop))
        let hit=try dropTime(r,after:0.4);_=r.release(at:hit);r.resolve(try #require(r.drop));#expect(r.chain==1)
        let end=r.comboEnd, next=try dropTime(r,after:hit+0.5);_=r.release(at:next);r.resolve(try #require(r.drop));#expect(r.chain==2 && r.comboEnd>end)
        let late=try dropTime(r,after:r.comboEnd+1,error:0.45);_=r.release(at:late);r.resolve(try #require(r.drop));#expect(r.chain==0)
    }
    @Test func placementRequiresDistinctOrthogonalNeighboursNotCornersOrWraparound() {
        var c=TowerCity();let lot:(TowerKind)->TowerLot={.init(kind:$0,floors:10,residents:50,roof:true)}
        c.lots[4]=lot(.blue);#expect(!c.permits(.red,at:5));#expect(!c.permits(.red,at:8));#expect(c.permits(.red,at:9))
        c.lots[7]=lot(.red);c.lots[11]=lot(.blue);#expect(c.permits(.green,at:12));#expect(!c.permits(.gold,at:12));c.lots[13]=lot(.green);#expect(c.permits(.gold,at:12))
        #expect(TowerKind.allCases.map(\.goal)==[10,20,30,40]);#expect(!c.permits(.blue,at:25))
    }
    @Test func roofPlacementAndCityPopulationArePersistedExactlyOnce() throws {
        let defaults=store(),g=TowerGame(defaults:defaults);g.openCity();#expect(!g.start(.red,city:true,at:0));#expect(g.start(.blue,city:true,at:0))
        var now=0.0
        for _ in 0..<11 {
            let r=try #require(g.state.run), release=try dropTime(r,after:now)
            #expect(g.release(at:release));let d=try #require(g.state.run?.drop);now=release+d.duration+0.001;#expect(g.settle(d,at:now));now += 0.05
        }
        #expect(g.state.run?.roof==true && g.state.run?.height==10);g.finish();let waiting=try #require(g.state.pending)
        let restored=TowerGame(defaults:defaults);restored.resume(at:1000);#expect(restored.screen == .placement)
        #expect(restored.place(at:12));#expect(!restored.place(at:13));#expect(restored.state.city.population==waiting.residents)
        #expect(restored.canBuild(.red));#expect(TowerGame(defaults:defaults).state.city.lots[12]==waiting)
    }
    @Test func cityReplacementUsesThePopulationDifferenceAndKeepsTheTowerOnAnInvalidLot() {
        let d=store();var saved=TowerSave();saved.city.lots[0] = .init(kind:.blue,floors:10,residents:43,roof:true)
        saved.city.lots[1] = .init(kind:.red,floors:18,residents:120,roof:false)
        saved.pending = .init(kind:.red,floors:20,residents:163,roof:true)
        LocalSave.write(saved,key:"tower.city.v1",defaults:d);let g=TowerGame(defaults:d);g.openCity()
        #expect(!g.place(at:24));#expect(g.state.pending != nil && g.state.city.population == 163)
        #expect(g.place(at:1));#expect(g.state.city.population == 206);#expect(g.state.city.lots[1]?.roof == true)
    }
    @Test func leavingDuringAFallFreezesClockAndResumesWithoutDoubleCounting() throws {
        let defaults=store(),g=TowerGame(defaults:defaults);_=g.start(.blue,city:false,at:10);_=g.release(at:10.1)
        let d=try #require(g.state.run?.drop);g.pause(at:10.2);#expect(!g.settle(d,at:900));let restored=TowerGame(defaults:defaults)
        restored.resume(at:1000);#expect(!restored.settle(d,at:1000.1));#expect(restored.settle(d,at:1000.35));#expect(!restored.settle(d,at:1000.8));#expect(restored.state.bestHeight==1)
        restored.discard();#expect(restored.state.bestHeight==1 && restored.state.run==nil)
    }
}
