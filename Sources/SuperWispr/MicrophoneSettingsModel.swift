import CoreAudio
import Foundation

@MainActor
final class MicrophoneSettingsModel: ObservableObject {
    @Published var devices: [AudioInputDevice] = []
    @Published var selectedID: AudioDeviceID?

    init() {
        refresh()
        watchForDeviceChanges()
    }

    func refresh() {
        devices = MicrophoneManager.listInputDevices()
        selectedID = MicrophoneManager.defaultInputDeviceID
    }

    func select(_ device: AudioInputDevice) {
        guard MicrophoneManager.setDefaultInputDevice(device.id) else { return }
        selectedID = device.id
    }

    /// Continuity Microphone devices appear/disappear as the iPhone comes in
    /// and out of range, so listen for the system device list changing.
    private func watchForDeviceChanges() {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDevices,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &address, DispatchQueue.main) { [weak self] _, _ in
            self?.refresh()
        }
    }
}
