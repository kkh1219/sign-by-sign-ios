import AVFoundation
import Foundation
import SignBySignCore
import SignBySignContent

struct StudyMediaLocator {
    let catalog: BundledCatalogRepository
    let personalPhotosURL: URL?

    func photoURL(for reference: PhotoReference) -> URL? {
        switch reference {
        case .bundled(let path): return catalog.resourceURL(for: path)
        case .personal(let name):
            guard name == URL(fileURLWithPath: name).lastPathComponent,
                  name != ".", name != "..", !name.contains("\\"),
                  let personalPhotosURL else { return nil }
            let url = personalPhotosURL.appendingPathComponent(name)
            return FileManager.default.fileExists(atPath: url.path) ? url : nil
        }
    }

    func audioURL(for path: String) -> URL? { catalog.resourceURL(for: path) }
}

enum StudyAudioError: Error { case unavailable }

final class NativePronunciationPlayer: NSObject, PronunciationPlaying {
    private let audioURL: (String) -> URL?
    private var player: AVAudioPlayer?
    private let synthesizer = AVSpeechSynthesizer()

    init(audioURL: @escaping (String) -> URL?) {
        self.audioURL = audioURL
    }

    func play(_ card: SignCard) throws {
        player?.stop()
        synthesizer.stopSpeaking(at: .immediate)
        switch card.audio {
        case .bundled(let path):
            guard let url = audioURL(path) else { throw StudyAudioError.unavailable }
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio,
                                                            options: [.duckOthers])
            try AVAudioSession.sharedInstance().setActive(true)
            let next = try AVAudioPlayer(contentsOf: url)
            guard next.play() else { throw StudyAudioError.unavailable }
            player = next
        case .synthesizedKorean:
            guard let voice = AVSpeechSynthesisVoice(language: "ko-KR") else {
                throw StudyAudioError.unavailable
            }
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio,
                                                            options: [.duckOthers])
            try AVAudioSession.sharedInstance().setActive(true)
            let utterance = AVSpeechUtterance(string: card.korean)
            utterance.voice = voice
            synthesizer.speak(utterance)
        }
    }
}
