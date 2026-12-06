import Foundation

struct RunTiltInput {
    private var zero:Double?
    private var orientation=0
    mutating func reset() { zero=nil }
    mutating func value(x:Double,y:Double,z:Double,orientation:Int,sensitivity:Double)->Double {
        let horizontal:Double,vertical:Double
        switch orientation {
        case 1:horizontal=y;vertical=x
        case 2:horizontal = -y;vertical = -x
        default:horizontal=x;vertical = -y
        }
        let roll=atan2(horizontal,max(0.12,abs(vertical)))
        if self.orientation != orientation { self.orientation=orientation;zero=nil }
        guard let zero else { self.zero=roll;return 0 }
        let delta=roll-zero,deadZone=0.012
        guard abs(delta)>deadZone else { return 0 }
        let normalized=(abs(delta)-deadZone)/(0.32-deadZone) * (delta<0 ? -1 : 1) * sensitivity
        return max(-TempleRunGame.laneSpacing,min(TempleRunGame.laneSpacing,normalized*TempleRunGame.laneSpacing))
    }
}
