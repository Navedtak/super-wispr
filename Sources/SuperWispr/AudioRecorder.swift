import AVFoundation
import Foundation

/// Records the microphone to a 16 kHz / 16-bit / mono WAV file — the format
/// ElevenLabs recommends for lowest speech-to-text latency — and reports
/// audio levels ~30x/second for the waveform indicator.
final class AudioRecorder {
    private var recorder: AVAudioRecorder?
    private var meterTimer: Timer?
    private var startTime: Date?
    private(set) var currentURL: URL?

    var onLevel: ((Float) -> Void)?

    var isRecording: Bool { recorder?.isRecording ?? false }

    func start() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("superwispr-\(UUID().uuidString).wav")
        let settings: [String: Any] = [
            AVFormatIDKey: Int(kAudioFormatLinearPCM),
            AVSampleRateKey: 16_000.0,
            AVNumberOfChannelsKey: 1,
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsFloatKey: false,
            AVLinearPCMIsBigEndianKey: false,
        ]
        let r = try AVAudioRecorder(url: url, settings: settings)
        r.isMeteringEnabled = true
        r.prepareToRecord()
        guard r.record() else {
            throw NSError(domain: "SuperWispr", code: 1,
                          userInfo: [NSLocalizedDescriptionKey: "Could not start the audio recorder."])
        }
        recorder = r
        currentURL = url
        startTime = Date()

        let timer = Timer(timeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
            guard let self, let r = self.recorder else { return }
            r.updateMeters()
            let db = r.averagePower(forChannel: 0) // -160...0 dB
            let level = max(0, min(1, (db + 50) / 50))
            self.onLevel?(level)
        }
        RunLoop.main.add(timer, forMode: .common)
        meterTimer = timer
    }

    /// Stops recording and returns the file plus how long it ran.
    func stop() -> (url: URL, duration: TimeInterval)? {
        meterTimer?.invalidate()
        meterTimer = nil
        guard let r = recorder, let url = currentURL, let started = startTime else { return nil }
        r.stop()
        recorder = nil
        currentURL = nil
        startTime = nil
        return (url, Date().timeIntervalSince(started))
    }

    /// Stops and throws away the recording.
    func cancel() {
        if let (url, _) = stop() {
            try? FileManager.default.removeItem(at: url)
        }
    }
}
