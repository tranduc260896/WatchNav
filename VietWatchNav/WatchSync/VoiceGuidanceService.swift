import Foundation
import AVFoundation

/// Speaks Vietnamese turn-by-turn prompts using iOS built-in TTS.
/// Configures `.playback` with `.duckOthers` so guidance continues while the iPhone screen is locked.
final class VoiceGuidanceService {
    var isEnabled: Bool = true
    private let synthesizer = AVSpeechSynthesizer()

    func activateAudioSession() {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .voicePrompt, options: [.duckOthers, .mixWithOthers, .interruptSpokenAudioAndMixWithOthers])
            try session.setActive(true)
        } catch {
            print("[VoiceGuidanceService] Audio session error: \(error.localizedDescription)")
        }
    }

    func deactivateAudioSession() {
        synthesizer.stopSpeaking(at: .immediate)
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    func speak(_ text: String) {
        guard isEnabled, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: "vi-VN")
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 1.02
        utterance.volume = 1.0
        synthesizer.speak(utterance)
    }
}
