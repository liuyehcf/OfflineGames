import AVFoundation

extension DoudizhuPattern {
    var voiceKey: String {
        switch kind {
        case .single, .pair, .triple: "\(kind.rawValue)_\(rank)"
        default: kind.rawValue
        }
    }
    var effectKey: String {
        switch kind {
        case .single: "single"
        case .pair: "pair"
        case .triple, .tripleSingle, .triplePair: "triple"
        case .straight: "straight"
        case .pairStraight: "pair_straight"
        case .tripleStraight, .airplaneSingles, .airplanePairs: "plane"
        case .fourSingles, .fourPairs: "four"
        case .bomb: "bomb"
        case .rocket: "rocket"
        }
    }
    var announcement: String {
        let rankText = PlayingCard(id: 0, rank: rank, suit: 0).rankText
        return switch kind {
        case .single: rankText
        case .pair: "对\(rankText)"
        case .triple: "三个\(rankText)"
        default: kind.name
        }
    }
}

@MainActor
final class DoudizhuAudio {
    static let shared = DoudizhuAudio()
    private var players: [String: AVAudioPlayer] = [:]
    private var currentVoice: AVAudioPlayer?
    private var currentEffect: AVAudioPlayer?
    private var configured = false

    func play(_ pattern: DoudizhuPattern, enabled: Bool) {
        guard enabled else { return }
        configure()
        currentVoice?.stop(); currentEffect?.stop()
        currentEffect = player("ddz_fx_\(pattern.effectKey)"); currentEffect?.volume = 0.38
        currentVoice = player("ddz_voice_\(pattern.voiceKey)"); currentVoice?.volume = 0.8
        currentEffect?.currentTime = 0; currentVoice?.currentTime = 0
        currentEffect?.play(); currentVoice?.play()
    }
    func select(enabled: Bool) {
        guard enabled else { return }
        configure()
        let sound = player("ddz_fx_select"); sound?.volume = 0.18; sound?.currentTime = 0; sound?.play()
    }
    func stop() { players.values.forEach { $0.stop() } }
    private func configure() {
        guard !configured else { return }
        // Ambient audio respects the device's silent switch and other audio.
        do { try AVAudioSession.sharedInstance().setCategory(.ambient, options: .mixWithOthers); configured = true }
        catch { return }
    }
    private func player(_ name: String) -> AVAudioPlayer? {
        if let cached = players[name] { return cached }
        guard let url = Bundle.main.url(forResource: name, withExtension: "wav"), let sound = try? AVAudioPlayer(contentsOf: url) else { return nil }
        sound.prepareToPlay(); players[name] = sound; return sound
    }
}
