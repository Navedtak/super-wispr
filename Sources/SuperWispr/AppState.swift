import AppKit
import AVFoundation

/// Central controller: hold-to-talk lifecycle, transcription, cleanup, paste, history.
@MainActor
final class AppState {
    static let shared = AppState()

    static let defaultCleanupInstructions = """
    You clean up raw speech-to-text transcripts for a dictation app. Output ONLY the cleaned text,
    with no preamble, quotes, or commentary.

    DO: remove filler words and verbal tics (um, uh, like, you know, sort of, I mean); remove false
    starts and self-corrections, keeping only the final thing the speaker landed on; fix
    capitalization, spelling, and punctuation; fix obvious grammar slips.

    DO NOT: add any idea, fact, detail, or word the speaker did not say; remove real content
    (facts, names, numbers, requests); summarize, shorten, or expand; change the speaker's tone,
    wording, or level of formality. Keep their voice. Keep the length about the same.
    If something is ambiguous or clearly misheard, leave it as-is rather than guessing.
    """

    let recorder = AudioRecorder()
    let overlay = OverlayController()

    private var isRecording = false

    /// Set by the app delegate; the shortcut recorder pauses it while capturing.
    weak var hotkeyMonitor: HotkeyMonitor?

    /// Lets the status bar swap its icon while recording.
    var onRecordingStateChange: ((Bool) -> Void)?

    var cleanupEnabled: Bool {
        get { UserDefaults.standard.object(forKey: "cleanupEnabled") as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: "cleanupEnabled") }
    }

    var cleanupInstructions: String {
        get {
            let stored = UserDefaults.standard.string(forKey: "cleanupInstructions")
            return (stored?.isEmpty == false) ? stored! : Self.defaultCleanupInstructions
        }
        set { UserDefaults.standard.set(newValue, forKey: "cleanupInstructions") }
    }

    // MARK: - Hold-to-talk

    func hotkeyDown() {
        guard !isRecording else { return }

        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized:
            break
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .audio) { _ in }
            return
        default:
            Permissions.showMicAlert()
            return
        }

        do {
            recorder.onLevel = { [weak self] level in
                self?.overlay.model.push(level: level)
            }
            try recorder.start()
            isRecording = true
            onRecordingStateChange?(true)
            overlay.showRecording()
        } catch {
            overlay.showError("Couldn’t start recording")
            NSLog("SuperWispr: recorder start failed: \(error)")
        }
    }

    func hotkeyUp() {
        guard isRecording else { return }
        isRecording = false
        onRecordingStateChange?(false)

        guard let (url, duration) = recorder.stop() else {
            overlay.hide()
            return
        }
        // An accidental quick tap of the shortcut isn't dictation.
        guard duration >= 0.3 else {
            overlay.hide()
            try? FileManager.default.removeItem(at: url)
            return
        }

        overlay.showProcessing()
        Task { await process(audioURL: url) }
    }

    // MARK: - Pipeline

    private func process(audioURL: URL) async {
        defer { try? FileManager.default.removeItem(at: audioURL) }

        guard let elevenLabsKey = KeychainStore.get(KeychainStore.elevenLabsAccount),
              !elevenLabsKey.isEmpty else {
            overlay.showError("Add your ElevenLabs API key in Settings")
            WindowManager.shared.showSettings()
            return
        }

        let raw: String
        do {
            raw = try await ElevenLabsClient.transcribe(audioURL: audioURL, apiKey: elevenLabsKey)
        } catch {
            NSLog("SuperWispr: transcription failed: \(error.localizedDescription)")
            overlay.showError("Transcription failed")
            return
        }

        guard !raw.isEmpty else {
            overlay.showError("No speech detected")
            return
        }

        // Cleanup is best-effort: any failure (or missing key) falls back to the raw text.
        var cleaned: String?
        if cleanupEnabled,
           let geminiKey = KeychainStore.get(KeychainStore.geminiAccount),
           !geminiKey.isEmpty {
            do {
                cleaned = try await GeminiClient.clean(
                    transcript: raw,
                    instructions: cleanupInstructions,
                    apiKey: geminiKey
                )
            } catch {
                NSLog("SuperWispr: cleanup failed, pasting raw text: \(error.localizedDescription)")
            }
        }

        HistoryStore.shared.add(raw: raw, cleaned: cleaned)

        guard Permissions.accessibilityGranted else {
            overlay.showError("Enable Accessibility to paste (text saved to History)")
            Permissions.showAccessibilityAlert()
            return
        }

        Paster.paste(cleaned ?? raw)
        overlay.hide()
    }
}
