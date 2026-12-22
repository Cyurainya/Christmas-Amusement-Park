import AppKit
import AVFoundation
import QuartzCore

/// Shared playback for park music, ambience, and interaction cues.
@MainActor
final class ParkAudio: NSObject {
    static let volumeChoices: [(String, Float)] = [("轻声（15%）", 0.15), ("轻柔（25%）", 0.25), ("清晰（40%）", 0.40)]
    private static let cueLevels: [String: Float] = [
        "carousel-start": 0.8,
        "coaster-whoosh": 0.7,
        "cups-click": 0.75,
        "shop-bell": 0.8,
        "shop-sparkle": 0.75,
        "horse-step": 0.9,
        "penguin-chirp": 0.8
    ]
    private let defaults: UserDefaults
    private let silentOutput: Bool
    private var music: AVAudioPlayer?
    private var cheer: AVAudioPlayer?
    private var ambience: AVAudioPlayer?
    private var cues = [String: AVAudioPlayer]()
    private var timer: Timer?
    private var lastTick = CACurrentMediaTime()
    private var lastCheer = -Double.infinity
    private var wantsMusic = false
    private var sceneVisible = true
    private var awake = true
    private(set) var loadError: String?
    private(set) var muted: Bool
    private(set) var volume: Float
    private var musicFade = Fade()
    private var cheerFade = Fade()
    private var ambienceFade = Fade()
    private var wantsAmbience: Bool
    #if DEBUG
    private var lastCue: String?
    #endif

    private struct Fade {
        var gain: Float = 0
        var from: Float = 0
        var target: Float = 0
        var elapsed = 0.0
        var duration = 0.0
        var active: Bool { elapsed < duration }

        mutating func to(_ value: Float, over duration: Double) {
            from = gain
            target = value
            elapsed = 0
            self.duration = duration
        }

        mutating func advance(_ dt: Double) {
            elapsed = min(duration, elapsed + dt)
            let t = duration > 0 ? Float(elapsed / duration) : 1
            let smooth = t * t * (3 - 2 * t)
            gain = from + (target - from) * smooth
        }
    }

    init(defaults: UserDefaults = .standard, silentOutput: Bool = false) {
        self.defaults = defaults
        self.silentOutput = silentOutput
        muted = defaults.bool(forKey: "park.audio.muted")
        let stored = defaults.object(forKey: "park.audio.volume") as? NSNumber
        let value = stored?.floatValue ?? 0.25
        volume = value.isFinite ? min(0.4, max(0.0, value)) : 0.25
        wantsAmbience = defaults.bool(forKey: "park.audio.ambience")
        super.init()
        do {
            music = try Self.player("carousel.caf")
            cheer = try Self.player("coaster.caf")
            ambience = try Self.player("ambience.caf")
            for name in Self.cueLevels.keys {
                cues[name] = try Self.player("\(name).caf")
            }
            music?.numberOfLoops = -1
            cheer?.numberOfLoops = 0
            ambience?.numberOfLoops = -1
            for player in [music, cheer, ambience].compactMap({ $0 }) {
                player.volume = 0
                player.prepareToPlay()
            }
            for player in cues.values {
                player.volume = 0
                player.prepareToPlay()
            }
        } catch {
            loadError = error.localizedDescription
            NSLog("Unable to load park audio: %@", error.localizedDescription)
        }
    }

    private static func player(_ name: String) throws -> AVAudioPlayer {
        let bundled = Bundle.main.resourceURL!.appendingPathComponent("ChristmasPlayground_ChristmasPlaygroundApp.bundle/Audio/\(name)")
        let url = FileManager.default.fileExists(atPath: bundled.path)
            ? bundled : Bundle.module.resourceURL!.appendingPathComponent("Audio/\(name)")
        return try AVAudioPlayer(contentsOf: url)
    }

    private var audible: Bool { sceneVisible && awake && !muted && volume > 0 }

    func carousel(running: Bool) {
        wantsMusic = running
        if running { playCue("carousel-start") }
        refreshMusic()
    }

    func coaster(running: Bool, now: Double = CACurrentMediaTime()) {
        guard running else {
            cheerFade.to(0, over: 0.18)
            startTimer()
            return
        }
        // Rapid toggles never stack voices or repeatedly retrigger screams.
        guard audible, now - lastCheer >= 3.5, let cheer else { return }
        lastCheer = now
        playCue("coaster-whoosh")
        cheer.stop()
        cheer.currentTime = 0
        cheer.volume = 0
        cheerFade = Fade()
        cheerFade.to(volume, over: 0.12)
        cheer.play()
        startTimer()
    }

    func setMuted(_ value: Bool) {
        muted = value
        defaults.set(value, forKey: "park.audio.muted")
        refreshMusic()
        refreshAmbience()
        silenceOrAdjustCheer()
        refreshCues()
    }

    func setVolume(_ value: Float) {
        guard value.isFinite else { return }
        volume = min(0.4, max(0, value))
        defaults.set(volume, forKey: "park.audio.volume")
        refreshMusic()
        silenceOrAdjustCheer()
        refreshAmbience()
        refreshCues()
    }

    func playCupClick() { playCue("cups-click") }
    func playShopBell() { playCue("shop-bell") }
    func playShopSparkle() { playCue("shop-sparkle") }
    func playHorseStep() { playCue("horse-step") }
    func playPenguinChirp() { playCue("penguin-chirp") }

    var ambienceEnabled: Bool { wantsAmbience }

    func setAmbience(_ value: Bool) {
        wantsAmbience = value
        defaults.set(value, forKey: "park.audio.ambience")
        refreshAmbience()
    }

    func setSceneVisible(_ value: Bool) {
        sceneVisible = value
        refreshMusic()
        refreshAmbience()
        refreshCues()
        if !value { stopCheer() }
    }

    func setAwake(_ value: Bool) {
        awake = value
        refreshCues()
        if value {
            refreshMusic()
            refreshAmbience()
        }
        else {
            // Sleep has no guaranteed run-loop time for a fade.
            music?.pause()
            music?.volume = 0
            musicFade = Fade()
            ambience?.pause()
            ambience?.volume = 0
            ambienceFade = Fade()
            stopCheer()
            timer?.invalidate()
            timer = nil
        }
    }

    func shutdown() {
        timer?.invalidate()
        timer = nil
        music?.stop()
        cheer?.stop()
        ambience?.stop()
        for player in cues.values { player.stop() }
        musicFade = Fade()
        cheerFade = Fade()
        ambienceFade = Fade()
    }

    private func refreshMusic() {
        let gain = audible && wantsMusic ? volume : 0
        musicFade.to(gain, over: gain > 0 ? 1.1 : 0.5)
        if gain > 0, music?.isPlaying == false { music?.play() }
        startTimer()
    }

    private func refreshAmbience() {
        let gain = audible && wantsAmbience ? volume * 0.35 : 0
        ambienceFade.to(gain, over: gain > 0 ? 1.4 : 0.5)
        if gain > 0, ambience?.isPlaying == false { ambience?.play() }
        startTimer()
    }

    private func playCue(_ name: String) {
        guard audible, let player = cues[name], let level = Self.cueLevels[name] else { return }
        player.currentTime = 0
        player.volume = silentOutput ? 0 : volume * level
        guard player.play() else {
            NSLog("Unable to play park cue: %@", name)
            return
        }
        #if DEBUG
        lastCue = name
        #endif
    }

    private func refreshCues() {
        for (name, player) in cues {
            if !audible { player.stop() }
            player.volume = silentOutput || !audible ? 0 : volume * (Self.cueLevels[name] ?? 0)
        }
    }

    private func silenceOrAdjustCheer() {
        // Unmuting never replays a missed, one-shot cue.
        if cheer?.isPlaying == true {
            cheerFade.to(audible ? volume : 0, over: 0.15)
            startTimer()
        }
    }

    private func stopCheer() {
        cheer?.stop()
        cheer?.currentTime = 0
        cheer?.volume = 0
        cheerFade = Fade()
    }

    private func startTimer() {
        guard timer == nil else { return }
        lastTick = CACurrentMediaTime()
        let tick = Timer(timeInterval: 1.0 / 50, target: self, selector: #selector(update), userInfo: nil, repeats: true)
        RunLoop.main.add(tick, forMode: .common)
        timer = tick
    }

    @objc private func update() {
        let now = CACurrentMediaTime()
        advance(min(0.1, max(0, now - lastTick)))
        lastTick = now
    }

    private func advance(_ dt: Double) {
        musicFade.advance(dt)
        cheerFade.advance(dt)
        ambienceFade.advance(dt)
        music?.volume = silentOutput ? 0 : musicFade.gain
        cheer?.volume = silentOutput ? 0 : cheerFade.gain
        ambience?.volume = silentOutput ? 0 : ambienceFade.gain
        if musicFade.target == 0 && !musicFade.active { music?.pause() }
        if cheerFade.target == 0 && !cheerFade.active { stopCheer() }
        if ambienceFade.target == 0 && !ambienceFade.active { ambience?.pause() }
        if !musicFade.active && !cheerFade.active && !ambienceFade.active {
            timer?.invalidate()
            timer = nil
        }
    }
}

#if DEBUG
extension ParkAudio {
    static func check() {
        let suite = "ChristmasPlayground.AudioCheck.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let audio = ParkAudio(defaults: defaults, silentOutput: true)
        defer { audio.shutdown() }
        precondition(audio.loadError == nil, audio.loadError ?? "")
        precondition(audio.music!.duration > 20 && audio.cheer!.duration > 2 && audio.cheer!.duration < 4)
        precondition(audio.music!.numberOfLoops == -1 && audio.cheer!.numberOfLoops == 0)
        precondition(audio.ambience!.numberOfLoops == -1 && audio.cues.count == 7)
        precondition(!audio.ambienceEnabled)
        for (name, player) in audio.cues {
            let file = try! AVAudioFile(forReading: player.url!)
            let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length))!
            try! file.read(into: buffer)
            let samples = buffer.floatChannelData![0]
            var peak: Float = 0
            for frame in 0..<Int(buffer.frameLength) { peak = max(peak, abs(samples[frame])) }
            precondition(peak > 0.35 && peak < 0.8, "Cue level out of range: \(name)")
            precondition(player.play(), "Unable to start playback: \(name)")
            player.stop()
        }
        precondition(audio.musicFade.gain == 0 && audio.cheerFade.gain == 0)
        let park = Park(audio: audio)
        for (ride, cue) in [(Ride.cups, "cups-click"), (.ice, "penguin-chirp"), (.sleigh, "horse-step")] {
            audio.lastCue = nil
            park.press(ride.center)
            precondition(audio.lastCue == cue, "Missing click cue: \(cue)")
            audio.setMuted(true)
            audio.lastCue = nil
            park.press(ride.center)
            precondition(audio.lastCue == nil && audio.cues[cue]!.volume == 0)
            audio.setMuted(false)
        }
        for ride in [Ride.bakery, .hut] {
            park.press(ride.center)
            precondition(audio.lastCue == "shop-bell")
            park.advance(0.5)
            park.press(park.shop.scenePoint(forProduct: 0))
            precondition(audio.lastCue == "shop-sparkle")
            park.shop.close()
            park.advance(0.5)
        }
        park.press(Ride.carousel.center)
        precondition(audio.lastCue == "carousel-start")
        audio.advance(1.2)
        precondition(abs(audio.musicFade.gain - 0.25) < 0.001)
        park.press(Ride.carousel.center)
        audio.advance(0.6)
        precondition(audio.musicFade.gain < 0.001)
        park.press(Ride.carousel.center)
        audio.advance(1.2)
        audio.setMuted(true)
        audio.advance(0.6)
        precondition(audio.musicFade.gain < 0.001)
        audio.coaster(running: true, now: 1)
        precondition(audio.lastCheer == -Double.infinity)
        audio.setMuted(false)
        audio.advance(1.2)
        precondition(abs(audio.musicFade.gain - 0.25) < 0.001 && audio.lastCheer == -Double.infinity)
        let rail = CGPoint(x: 970, y: 470)
        park.press(rail)
        precondition(audio.lastCue == "coaster-whoosh")
        audio.advance(0.2)
        precondition(audio.lastCheer.isFinite && audio.cheerFade.gain > 0)
        let trigger = audio.lastCheer
        park.press(rail)
        audio.advance(0.3)
        precondition(audio.cheerFade.gain < 0.001)
        park.press(rail)
        precondition(audio.lastCheer == trigger && audio.cheerFade.gain < 0.001)
        audio.coaster(running: true, now: trigger + 4)
        precondition(audio.lastCheer == trigger + 4 && audio.cheerFade.target == audio.volume)
        audio.setSceneVisible(false)
        audio.advance(0.6)
        precondition(audio.musicFade.gain < 0.001 && audio.cheerFade.gain == 0)
        audio.setSceneVisible(true)
        audio.advance(1.2)
        precondition(abs(audio.musicFade.gain - 0.25) < 0.001 && audio.cheerFade.gain == 0)
        audio.setAwake(false)
        precondition(audio.musicFade.gain == 0 && audio.cheerFade.gain == 0)
        audio.setAwake(true)
        audio.advance(1.2)
        precondition(abs(audio.musicFade.gain - 0.25) < 0.001)
        audio.setVolume(0.15)
        audio.advance(1.2)
        precondition(abs(audio.musicFade.gain - 0.15) < 0.001)
        audio.setMuted(true)
        audio.setAmbience(true)
        precondition(audio.ambienceFade.target == 0)
        audio.setMuted(false)
        precondition(audio.ambienceFade.target > 0)
        audio.setAmbience(false)
        precondition(audio.ambienceFade.target == 0)
        audio.setMuted(true)
        let restored = ParkAudio(defaults: defaults, silentOutput: true)
        precondition(restored.muted && restored.volume == 0.15 && !restored.ambienceEnabled)
        restored.shutdown()
        audio.shutdown()
        precondition(audio.musicFade.gain == 0 && audio.cheerFade.gain == 0)
        print("Audio checks passed with muted output: packaged cues, ambience controls, loop settings, fades, cooldown, mute, volume persistence, hide/show, sleep/wake and shutdown")
    }
}
#endif
