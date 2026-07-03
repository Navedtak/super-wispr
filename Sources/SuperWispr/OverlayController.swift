import AppKit
import SwiftUI

@MainActor
final class OverlayModel: ObservableObject {
    enum Phase {
        case recording
        case processing
        case error(String)
    }

    @Published var phase: Phase = .recording
    @Published var levels: [Float] = OverlayModel.restingLevels

    static let barCount = 26
    static var restingLevels: [Float] { Array(repeating: 0.05, count: barCount) }

    func push(level: Float) {
        var next = levels
        next.removeFirst()
        next.append(max(0.06, level))
        levels = next
    }
}

/// Small floating indicator in the bottom-right corner of the screen.
/// Non-activating, click-through, visible over full-screen apps.
@MainActor
final class OverlayController {
    let model = OverlayModel()
    private var panel: NSPanel?
    private var hideWorkItem: DispatchWorkItem?

    func showRecording() {
        model.levels = OverlayModel.restingLevels
        model.phase = .recording
        show()
    }

    func showProcessing() {
        model.phase = .processing
        show()
    }

    func showError(_ message: String) {
        model.phase = .error(message)
        show()
        autoHide(after: 3.0)
    }

    func hide() {
        hideWorkItem?.cancel()
        hideWorkItem = nil
        panel?.orderOut(nil)
    }

    private func autoHide(after seconds: TimeInterval) {
        hideWorkItem?.cancel()
        let item = DispatchWorkItem { [weak self] in self?.hide() }
        hideWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: item)
    }

    private func show() {
        hideWorkItem?.cancel()
        hideWorkItem = nil
        if panel == nil { panel = makePanel() }
        position()
        panel?.orderFrontRegardless()
    }

    private func makePanel() -> NSPanel {
        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 320, height: 64),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.level = .statusBar
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.contentView = NSHostingView(rootView: OverlayView(model: model))
        return panel
    }

    private func position() {
        guard let panel, let screen = NSScreen.main ?? NSScreen.screens.first else { return }
        let frame = screen.visibleFrame
        panel.setFrameOrigin(NSPoint(
            x: frame.maxX - panel.frame.width - 16,
            y: frame.minY + 16
        ))
    }
}

// MARK: - SwiftUI content

struct OverlayView: View {
    @ObservedObject var model: OverlayModel

    var body: some View {
        VStack {
            Spacer(minLength: 0)
            HStack {
                Spacer(minLength: 0)
                content
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(
                        Capsule()
                            .fill(Color.black.opacity(0.82))
                            .shadow(color: .black.opacity(0.35), radius: 8, y: 2)
                    )
            }
        }
        .padding(6)
        .frame(width: 320, height: 64, alignment: .bottomTrailing)
    }

    @ViewBuilder
    private var content: some View {
        switch model.phase {
        case .recording:
            HStack(spacing: 10) {
                PulsingDot()
                WaveformBars(levels: model.levels)
            }
        case .processing:
            HStack(spacing: 8) {
                ProgressView()
                    .controlSize(.small)
                    .tint(.white)
                Text("Transcribing…")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.white)
            }
        case .error(let message):
            HStack(spacing: 8) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundColor(.yellow)
                Text(message)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.white)
                    .lineLimit(2)
            }
        }
    }
}

struct WaveformBars: View {
    let levels: [Float]

    var body: some View {
        HStack(alignment: .center, spacing: 2.5) {
            ForEach(levels.indices, id: \.self) { i in
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(Color.white.opacity(0.95))
                    .frame(width: 3, height: 4 + CGFloat(levels[i]) * 24)
            }
        }
        .animation(.linear(duration: 0.05), value: levels)
        .frame(height: 30)
    }
}

struct PulsingDot: View {
    @State private var pulsing = false

    var body: some View {
        Circle()
            .fill(Color.red)
            .frame(width: 9, height: 9)
            .opacity(pulsing ? 0.35 : 1.0)
            .animation(.easeInOut(duration: 0.7).repeatForever(autoreverses: true), value: pulsing)
            .onAppear { pulsing = true }
    }
}
