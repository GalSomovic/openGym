import AVFoundation
import UIKit

/// Chimes and spoken cues that play over whatever music is already going. The audio session
/// is only active while a cue sounds, always with `.mixWithOthers` so the music never stops.
/// Chimes play at full level on top of the music without touching it; only speech adds
/// `.duckOthers`, which dips the music (by the amount iOS chooses) while the words are said.
/// Deactivating with `.notifyOthersOnDeactivation` brings it straight back up.
@MainActor
final class CuePlayer: NSObject, AVSpeechSynthesizerDelegate {
    /// openGym's `sound` setting.
    var enabled = true
    /// Speak cues ("Rest over", "Set 2 of 4") as well as chiming.
    var voice = true

    /// Nothing audio is created until the first cue: touching the audio graph at launch blocks on
    /// the system audio service (a stuck service would take the whole app down), and anything
    /// audio that exists before the app has set its resting mode can stop the user's music.
    private lazy var engine = AVAudioEngine()
    private lazy var node = AVAudioPlayerNode()
    private var wired = false
    private lazy var speech: AVSpeechSynthesizer = {
        let s = AVSpeechSynthesizer()
        s.delegate = self
        return s
    }()
    private var pending = 0
    /// Utterances still to finish: the music stays dipped only while one is.
    private var speaking = 0
    private var releaseTask: Task<Void, Never>?

    private func wireIfNeeded() {
        guard !wired else { return }
        wired = true
        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: Self.format)
    }

    private static let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!

    /// The short tick when a set is checked off.
    func tick() { tones([(1040, 0.12)]) }
    /// Rest over: three rising notes, like openGym's finish chime.
    func restOver() { tones([(880, 0.15), (1100, 0.15), (1320, 0.3)], gap: 0.03) }
    /// The last seconds of a rest or a hold.
    func countdown() { tones([(660, 0.08)]) }
    /// Workout finished.
    func finished() { tones([(880, 0.15), (1100, 0.15), (1320, 0.35)], gap: 0.03) }

    func say(_ text: String) {
        guard enabled, voice, !text.isEmpty else { return }
        guard acquire(duck: true) else { return }
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: Self.speechLanguage)
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 1.05
        utterance.volume = 1
        pending += 1
        speaking += 1
        speech.speak(utterance)
    }

    /// The voice speaks the language the app is shown in (not just the phone's first language,
    /// which GymFree may not be translated into), in the user's own regional variant when they
    /// have one: en-GB, pt-PT, zh-CN for Simplified Chinese.
    static var speechLanguage: String? {
        guard let app = Bundle.main.preferredLocalizations.first else { return nil }
        let appLocale = Locale(identifier: app)
        let match = Locale.preferredLanguages.map(Locale.init(identifier:))
            .first { $0.language.languageCode == appLocale.language.languageCode }
        let locale = match ?? appLocale
        guard let code = locale.language.languageCode?.identifier else { return app }
        if let region = locale.region?.identifier { return "\(code)-\(region)" }
        return code == "zh" ? "zh-CN" : code
    }

    private func tones(_ notes: [(Double, Double)], gap: Double = 0.02) {
        guard enabled, acquire(duck: speaking > 0) else { return }
        let buffer = Self.render(notes, gap: gap)
        do {
            wireIfNeeded()
            if !engine.isRunning { try engine.start() }
            pending += 1
            node.scheduleBuffer(buffer) { [weak self] in
                Task { @MainActor in self?.done() }
            }
            node.play()
        } catch {
            release()
        }
    }

    /// Sine notes with a soft attack and release, so they do not click.
    private static func render(_ notes: [(Double, Double)], gap: Double) -> AVAudioPCMBuffer {
        let rate = format.sampleRate
        let total = notes.reduce(0) { $0 + $1.1 + gap }
        let frames = AVAudioFrameCount(total * rate)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames)!
        buffer.frameLength = frames
        let data = buffer.floatChannelData![0]
        var at = 0
        for (freq, dur) in notes {
            let n = Int(dur * rate)
            for i in 0..<n where at + i < Int(frames) {
                let t = Double(i) / rate
                let env = min(1, t / 0.01) * min(1, (dur - t) / 0.06)
                data[at + i] = Float(sin(2 * .pi * freq * t) * 0.8 * max(0, env))
            }
            at += n + Int(gap * rate)
        }
        return buffer
    }

    private func acquire(duck: Bool) -> Bool {
        releaseTask?.cancel()
        do {
            let session = AVAudioSession.sharedInstance()
            let options: AVAudioSession.CategoryOptions = duck ? [.mixWithOthers, .duckOthers] : [.mixWithOthers]
            if session.category != .playback || session.categoryOptions != options {
                try session.setCategory(.playback, mode: duck ? .voicePrompt : .default, options: options)
            }
            try session.setActive(true)
            return true
        } catch {
            return false
        }
    }

    private func done() {
        pending = max(0, pending - 1)
        if pending == 0 { release() }
    }

    /// A moment after the last cue, so back-to-back cues do not pump the music up and down.
    private func release() {
        releaseTask?.cancel()
        releaseTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(350))
            guard !Task.isCancelled, let self, self.pending == 0 else { return }
            if self.wired { self.engine.pause() }
            // Deactivating fails while audio is still draining; a session left active would keep
            // the music dipped, so try again a few times before settling.
            for _ in 0..<4 {
                do {
                    try AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
                    break
                } catch {
                    try? await Task.sleep(for: .milliseconds(250))
                    guard !Task.isCancelled, self.pending == 0 else { return }
                }
            }
            Self.mixWithMusic()
        }
    }

    /// Back to the resting mode when the app comes forward, unless a cue is sounding: another app
    /// or a failed switch at launch may have left a mode that stops music.
    func keepMixing() {
        if pending == 0 { Self.mixWithMusic() }
    }

    /// The app's resting audio mode: mixes with whatever music is playing and never stops it, so
    /// the silent demo videos can play over it. Set at launch and again after every cue.
    static func mixWithMusic() {
        let session = AVAudioSession.sharedInstance()
        guard session.category != .ambient else { return }
        try? session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in self.spoke() }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor in self.spoke() }
    }

    private func spoke() {
        speaking = max(0, speaking - 1)
        done()
    }
}
