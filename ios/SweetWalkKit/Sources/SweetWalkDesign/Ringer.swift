#if os(iOS)
import AVFoundation
import SweetWalkCore

/// Plays the app's sounds. The switch on the side of the phone turns them off, and somebody's music or podcast goes on under them.
public actor Ringer {
    public static let shared = Ringer()
    /// The ones that are ready. Each is kept until it's played again, because one that's let go of stops.
    private var players: [Chime: AVAudioPlayer] = [:]
    private var isSet = false

    /// Reads them all, so the first one isn't late.
    public func getReady() { for chime in Chime.allCases where chime != .yes && players[chime] == nil { players[chime] = Self.player(chime, 0) } }
    public func play(_ chime: Chime, minutes: Int = 0) {
        if !isSet { isSet = true; try? AVAudioSession.sharedInstance().setCategory(.ambient) }
        // A yes sounds different for every walk.
        if chime == .yes || players[chime] == nil { players[chime] = Self.player(chime, minutes) }
        guard let player = players[chime] else { return }
        player.currentTime = 0; player.play()
    }
    /// A tap on the screen that skips to the end is the end of the sound too.
    public func stop(_ chime: Chime) { players[chime]?.stop() }

    private static func player(_ chime: Chime, _ minutes: Int) -> AVAudioPlayer? {
        guard chime == .yes else { return file(chime.rawValue, "m4a").flatMap { try? AVAudioPlayer(contentsOf: $0) } }
        guard let tick = samples("tick"), let pair = samples("pair") else { return nil }
        return try? AVAudioPlayer(data: Chime.file(Chime.yes(minutes, tick: tick, pair: pair)))
    }
    private static func samples(_ name: String) -> [Int16]? { file(name, "pcm").flatMap { try? Data(contentsOf: $0) }.map(Chime.samples) }
    private static func file(_ name: String, _ kind: String) -> URL? { Bundle.module.url(forResource: "Sounds/" + name, withExtension: kind) }
}
#endif
