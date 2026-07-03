import SwiftUI
import AppKit

struct HistoryView: View {
    @EnvironmentObject var store: HistoryStore
    @State private var showRaw = false

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Toggle("Show raw (uncleaned) transcripts", isOn: $showRaw)
                    .toggleStyle(.switch)
                    .controlSize(.small)
                Spacer()
                Button("Settings…") {
                    WindowManager.shared.showSettings()
                }
                .controlSize(.small)
                Button("Clear History") {
                    store.clear()
                }
                .controlSize(.small)
                .disabled(store.entries.isEmpty)
            }
            .padding(12)

            Divider()

            if store.entries.isEmpty {
                Spacer()
                VStack(spacing: 8) {
                    Image(systemName: "mic.slash")
                        .font(.system(size: 28))
                        .foregroundStyle(.secondary)
                    Text("Nothing yet — hold \(HotkeyStore.current.display) and speak.")
                        .foregroundStyle(.secondary)
                }
                Spacer()
            } else {
                List(store.entries) { entry in
                    HistoryRow(entry: entry, showRaw: showRaw)
                        .padding(.vertical, 4)
                }
                .listStyle(.inset)
            }
        }
        .frame(minWidth: 460, minHeight: 320)
    }
}

private struct HistoryRow: View {
    let entry: HistoryEntry
    let showRaw: Bool

    private var displayText: String {
        showRaw ? entry.raw : entry.pasted
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Text(entry.date.formatted(date: .abbreviated, time: .shortened))
                    .font(.caption)
                    .foregroundStyle(.secondary)

                if showRaw {
                    Tag(text: "raw", color: .orange)
                } else if entry.cleaned != nil {
                    Tag(text: "cleaned", color: .green)
                } else {
                    Tag(text: "raw — no cleanup", color: .gray)
                }

                Spacer()

                Button {
                    let pb = NSPasteboard.general
                    pb.clearContents()
                    pb.setString(displayText, forType: .string)
                } label: {
                    Image(systemName: "doc.on.doc")
                }
                .buttonStyle(.borderless)
                .help("Copy this text")
            }
            Text(displayText)
                .font(.system(size: 13))
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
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
