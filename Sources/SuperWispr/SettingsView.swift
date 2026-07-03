import SwiftUI

struct SettingsView: View {
    @State private var elevenLabsKey = ""
    @State private var geminiKey = ""
    @State private var instructions = ""
    @State private var loaded = false
    @StateObject private var shortcutRecorder = ShortcutRecorderModel()
    @StateObject private var microphone = MicrophoneSettingsModel()

    var body: some View {
        ScrollView {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Microphone")
                    .font(.headline)
                Text("Recording uses whichever input is selected here. An iPhone appears automatically as “iPhone Microphone” when it's nearby, unlocked, on the same Apple ID with Wi-Fi + Bluetooth on (macOS Continuity Microphone) — no extra app needed.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                VStack(spacing: 0) {
                    ForEach(microphone.devices) { device in
                        Button {
                            microphone.select(device)
                        } label: {
                            HStack {
                                Image(systemName: device.id == microphone.selectedID ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(device.id == microphone.selectedID ? Color.accentColor : .secondary)
                                Text(device.name)
                                    .font(.system(size: 13))
                                if device.isContinuityMic {
                                    Tag(text: "iPhone", color: .blue)
                                }
                                Spacer()
                            }
                            .padding(.vertical, 5)
                            .padding(.horizontal, 8)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                    if microphone.devices.isEmpty {
                        Text("No input devices found.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .padding(8)
                    }
                }
                .background(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(Color.secondary.opacity(0.3), lineWidth: 1)
                )

                Button("Refresh") { microphone.refresh() }
                    .controlSize(.small)
            }

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                Text("API Keys")
                    .font(.headline)
                Text("Stored securely in the macOS Keychain — never written to a file.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                LabeledField(label: "ElevenLabs (Scribe v2 transcription)") {
                    SecureField("xi-…", text: $elevenLabsKey)
                        .onChange(of: elevenLabsKey) { newValue in
                            guard loaded else { return }
                            KeychainStore.set(newValue, account: KeychainStore.elevenLabsAccount)
                        }
                }
                LabeledField(label: "Google Gemini (speech cleanup)") {
                    SecureField("AI…", text: $geminiKey)
                        .onChange(of: geminiKey) { newValue in
                            guard loaded else { return }
                            KeychainStore.set(newValue, account: KeychainStore.geminiAccount)
                        }
                }
            }

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                Text("Dictation Shortcut")
                    .font(.headline)
                HStack(spacing: 10) {
                    Text(shortcutRecorder.recording ? "Press keys…" : shortcutRecorder.display)
                        .font(.system(size: 13, weight: .semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5)
                        .background(
                            RoundedRectangle(cornerRadius: 6)
                                .fill(shortcutRecorder.recording
                                      ? Color.accentColor.opacity(0.18)
                                      : Color.secondary.opacity(0.12))
                        )
                    Button(shortcutRecorder.recording ? "Cancel (esc)" : "Change…") {
                        shortcutRecorder.recording ? shortcutRecorder.cancel() : shortcutRecorder.begin()
                    }
                    .controlSize(.small)
                    Button("Reset to ⌃⇧A") {
                        shortcutRecorder.reset()
                    }
                    .controlSize(.small)
                    .disabled(shortcutRecorder.recording)
                }
                Text("Hold it to talk, release to paste. Use modifiers + a key (e.g. ⌃⇧A) or modifiers alone (e.g. fn, or ⌃⌥).")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Cleanup Instructions")
                        .font(.headline)
                    Spacer()
                    Button("Reset to Default") {
                        instructions = AppState.defaultCleanupInstructions
                        AppState.shared.cleanupInstructions = instructions
                    }
                    .controlSize(.small)
                }
                Text("Sent to Gemini as the system instruction, word-for-word.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                TextEditor(text: $instructions)
                    .font(.system(size: 12, design: .monospaced))
                    .frame(minHeight: 220)
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .stroke(Color.secondary.opacity(0.3), lineWidth: 1)
                    )
                    .onChange(of: instructions) { newValue in
                        guard loaded else { return }
                        AppState.shared.cleanupInstructions = newValue
                    }
            }

        }
        .padding(20)
        }
        .frame(width: 520, height: 640)
        .onAppear {
            microphone.refresh()
            guard !loaded else { return }
            elevenLabsKey = KeychainStore.get(KeychainStore.elevenLabsAccount) ?? ""
            geminiKey = KeychainStore.get(KeychainStore.geminiAccount) ?? ""
            instructions = AppState.shared.cleanupInstructions
            loaded = true
        }
    }
}

private struct Tag: View {
    let text: String
    let color: Color

    var body: some View {
        Text(text)
            .font(.system(size: 9, weight: .semibold))
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Capsule().fill(color.opacity(0.18)))
            .foregroundStyle(color)
    }
}

private struct LabeledField<Content: View>: View {
    let label: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)
            content
                .textFieldStyle(.roundedBorder)
        }
        .padding(.top, 6)
    }
}
