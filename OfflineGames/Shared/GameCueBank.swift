import AVFoundation
import Combine

@MainActor final class GameCueBank<Cue:RawRepresentable & Hashable & CaseIterable>: ObservableObject where Cue.RawValue == String {
    let prefix:String
    init(prefix:String) { self.prefix=prefix }
    private var players: [Cue:AVAudioPlayer] = [:]
    private(set) var active: Cue?

    func prepare() {
        guard players.isEmpty else { return }
        try? AVAudioSession.sharedInstance().setCategory(.ambient,options:.mixWithOthers)
        for cue in Cue.allCases {
            guard let url=Bundle.main.url(forResource:prefix+cue.rawValue,withExtension:"wav"),let player=try? AVAudioPlayer(contentsOf:url) else { continue }
            player.volume = 0.7; player.prepareToPlay(); players[cue]=player
        }
    }
    func play(_ cue:Cue, enabled:Bool) {
        guard enabled else { stop(); return }
        stop(); prepare()
        guard let player=players[cue] else { return }
        player.currentTime=0; if player.play() { active=cue }
    }
    func stop() {
        if let active,let player=players[active] { player.stop();player.currentTime=0 }
        active=nil
    }
}
