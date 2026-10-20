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

#if DEBUG
final class UnavailablePronunciationPlayer: PronunciationPlaying {
    func play(_ card: SignCard) throws { throw StudyAudioError.unavailable }
}
#endif

final class NativePronunciationPlayer: NSObject, PronunciationPlaying,
                                       AVAudioPlayerDelegate, AVSpeechSynthesizerDelegate {
    private let audioURL: (String) -> URL?
    private var player: AVAudioPlayer?
    private let synthesizer = AVSpeechSynthesizer()
    private var currentSpeech: AVSpeechUtterance?

    init(audioURL: @escaping (String) -> URL?) {
        self.audioURL = audioURL
        super.init()
        synthesizer.delegate = self
    }

    func play(_ card: SignCard) throws {
        stopCurrent()
        switch card.audio {
        case .bundled(let path):
            guard let url = audioURL(path) else { throw StudyAudioError.unavailable }
            do {
                try activateAudioSession()
                let next = try AVAudioPlayer(contentsOf: url)
                next.delegate = self
                guard next.play() else { throw StudyAudioError.unavailable }
                player = next
            } catch {
                deactivateAudioSession()
                throw error
            }
        case .synthesizedKorean:
            guard let voice = AVSpeechSynthesisVoice(language: "ko-KR") else {
                throw StudyAudioError.unavailable
            }
            do { try activateAudioSession() }
            catch {
                deactivateAudioSession()
                throw error
            }
            let utterance = AVSpeechUtterance(string: card.korean)
            utterance.voice = voice
            currentSpeech = utterance
            synthesizer.speak(utterance)
        }
    }

    private func activateAudioSession() throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
        try session.setActive(true)
    }

    private func deactivateAudioSession() {
        try? AVAudioSession.sharedInstance().setActive(false, options: [.notifyOthersOnDeactivation])
    }

    private func stopCurrent() {
        player?.stop()
        player = nil
        currentSpeech = nil
        synthesizer.stopSpeaking(at: .immediate)
        deactivateAudioSession()
    }

    func audioPlayerDidFinishPlaying(_ finished: AVAudioPlayer, successfully flag: Bool) {
        guard player === finished else { return }
        player = nil
        deactivateAudioSession()
    }

    func audioPlayerDecodeErrorDidOccur(_ failed: AVAudioPlayer, error: Error?) {
        guard player === failed else { return }
        player = nil
        deactivateAudioSession()
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer,
                           didFinish utterance: AVSpeechUtterance) {
        guard currentSpeech === utterance else { return }
        currentSpeech = nil
        deactivateAudioSession()
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer,
                           didCancel utterance: AVSpeechUtterance) {
        guard currentSpeech === utterance else { return }
        currentSpeech = nil
        deactivateAudioSession()
    }
}
