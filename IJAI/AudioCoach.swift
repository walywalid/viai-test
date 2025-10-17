import Foundation
import Combine

final class AudioCoach: ObservableObject {
    static let shared = AudioCoach()
    private init() {}

    // Enable/disable voice prompts from SettingsView
    @Published var enabled: Bool = true

    private var lastKmAnnounced: Int = -1

    func reset() { lastKmAnnounced = -1 }

    func tick(distKm: Double, pace: Double) {
        guard enabled else { return }
        let km = Int(distKm.rounded(.down))
        if km > lastKmAnnounced {
            lastKmAnnounced = km
            // TODO: hook AVSpeechSynthesizer if you want actual speech.
            // Example:
            // speak("Kilometer \(km). Pace \(String(format: "%.1f", pace)) minutes per kilometer.")
        }
    }

    // If you add TTS later:
    // private let tts = AVSpeechSynthesizer()
    // private func speak(_ s: String) { tts.stopSpeaking(at: .immediate); tts.speak(AVSpeechUtterance(string: s)) }
}
