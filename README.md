# Super Wispr

Hold-to-talk AI dictation for macOS: hold **⌃⇧A** (customizable in Settings), speak, release — cleaned-up text is pasted at your cursor in any app.

## How it works

1. Hold **⌃⇧A** → records mic audio (16 kHz mono WAV) with a live waveform indicator in the bottom-right of the screen.
2. Release → audio goes to **ElevenLabs Scribe v2** (`POST /v1/speech-to-text`, `model_id=scribe_v2`) for transcription.
3. Transcript goes to **Gemini 3.5 Flash** (`generateContent`, `thinking_level: minimal`) to strip filler words and fix punctuation without changing your wording.
4. The result is pasted at your cursor (Cmd+V synthesized via CGEvent; previous clipboard restored).

If cleanup fails or its key is missing, the raw transcript is pasted instead — never a crash.

## Setup

1. Build & launch: `./build.sh && open "Super Wispr.app"`
2. Grant three permissions when prompted (System Settings → Privacy & Security):
   - **Microphone** — to record audio.
   - **Accessibility** — to type the finished text into other apps.
   - **Input Monitoring** — required separately from Accessibility for the app to detect your held shortcut system-wide (macOS treats "watch keystrokes" and "control other apps" as distinct grants).
3. Menu bar mic icon → **Settings…** → paste your ElevenLabs and Gemini API keys (stored in the macOS Keychain).
4. Optional: Settings → Dictation Shortcut → **Change…** to record a different shortcut (modifiers + key like ⌃⇧A, or modifiers alone like fn).

## Using your iPhone as the microphone

Super Wispr can record from your iPhone's mic via Apple's built-in **Continuity Microphone** (macOS Ventura+/iOS 16+, no extra app) — Settings → **Microphone** lists every available input, including "iPhone Microphone" when your phone is nearby, unlocked, on the same Apple ID, with Wi-Fi + Bluetooth on. Click it to select it; the list auto-refreshes as your phone connects/disconnects.

## Menu bar

- **Clean up my speech** — toggle Gemini cleanup (on by default) to compare cleaned vs raw.
- **History…** — everything you've dictated, with a toggle to view raw (uncleaned) transcripts, per-row copy, and Clear.
- **Settings…** — API keys, dictation shortcut recorder, and editable cleanup instructions (with Reset to Default).

## Tech notes

- Native Swift (AppKit + SwiftUI), zero dependencies, built with SwiftPM: `swift build -c release`, then `build.sh` assembles and signs `Super Wispr.app`.
- Shortcut watched via a `CGEventTap` (needs both Accessibility and Input Monitoring) that swallows the combo so it never leaks into the focused app; supports modifier+key and modifier-only shortcuts.
- Recording via `AVAudioRecorder` with metering for the waveform.
- History stored at `~/Library/Application Support/SuperWispr/history.json`; API keys in the Keychain only.
- **Signing**: `build.sh` signs with a local self-signed identity named "Super Wispr Local Dev" (created once, trusted for code signing only) instead of ad-hoc (`-s -`). Ad-hoc signing gives the app a new identity on every build, which makes macOS silently revoke Accessibility/Input Monitoring grants each rebuild. The stable identity keeps the app's identity constant, so permission grants persist across rebuilds. If `security find-identity -v -p codesigning` doesn't show "Super Wispr Local Dev", the script falls back to ad-hoc signing and you'll need to re-grant permissions after each rebuild.
- Check whether the hotkey tap is active any time via: `/usr/bin/log show --predicate 'process == "SuperWispr"' --style compact --last 1m | grep hotkey` — look for "hotkey tap active".
