import SwiftUI
import EvaraBluetoothSDK

/// Play a waveform on the unit: start, adjust, stop; and the favourites its
/// button plays.
///
/// What is shown is `device.session`, the last state the unit gave, never a
/// copy kept here. The unit reports most changes it makes itself (its duration
/// ending, a low battery) as `.sessionChanged`, where it `supports(.sessionEvents)`;
/// a press on the Wave's button that starts a session or steps it is not yet
/// reported, so Refresh asks the unit (`getSession`).
struct SessionScreen: View {
    @ObservedObject var device: EvaraDevice
    @State private var setting = EvaraWaveSetting(wave: .calm, speed: 3, strength: 3)
    @State private var favourites: [EvaraFavourite] = []
    @State private var message = ""
    @State private var favouritesMessage = ""

    /// The waveforms this unit plays: it refuses any other.
    private var waves: [EvaraWave] { device.welcome?.waves ?? [] }

    var body: some View {
        Form {
            Section("Now") {
                if let session = device.session, session.isRunning, let playing = session.setting {
                    Text(Self.describe(playing))
                    Text("\(session.elapsedSeconds) s of \(session.durationSeconds) s"
                         + (session.source.map { ", started by \($0)" } ?? ""))
                        .font(.caption).foregroundStyle(.secondary)
                } else {
                    Text("Nothing playing")
                    if let ended = device.session?.endReason {
                        Text("The last one ended: \(String(describing: ended))")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                Button("Refresh") { run { try await device.getSession() } }
            }

            Section("Setting") {
                Picker("Wave", selection: $setting.wave) {
                    ForEach(waves) { Text($0.name).tag($0) }
                }
                // Steps, not levels: what a step drives the motor at is the unit's.
                Stepper("Speed \(setting.speed)", value: $setting.speed, in: EvaraWaveSetting.steps)
                Stepper("Strength \(setting.strength)", value: $setting.strength, in: EvaraWaveSetting.steps)
            }

            Section {
                // Starting replaces whatever is playing. Ten minutes, or until
                // stopped, the link drops, or the unit's cap (`capSeconds`).
                Button("Start for 10 minutes") { run { try await device.startSession(setting, duration: 600) } }
                // The wave cannot change mid-session; speed and strength can.
                Button("Apply speed and strength") {
                    run { try await device.adjustSession(speed: setting.speed, strength: setting.strength) }
                }
                .disabled(device.session?.isRunning != true)
                Button("Stop", role: .destructive) { run { try await device.stopSession() } }
            } footer: {
                if !message.isEmpty { Text(message) }
            }

            if device.welcome?.supports(.favourites) == true {
                Section {
                    ForEach(0..<2) { slot in
                        HStack {
                            Text("\(slot + 1): " + (favourites.first { $0.slot == slot }?.setting.map(Self.describe) ?? "empty"))
                            Spacer()
                            Button("Save the setting") {
                                updateFavourites { try await device.setFavourite(slot: slot, to: setting) }
                            }
                            .buttonStyle(.borderless)
                        }
                    }
                } header: {
                    Text("Favourites")
                } footer: {
                    Text(favouritesMessage.isEmpty
                         ? "What the Wave's button plays. Kept on the Wave this phone is connected to."
                         : favouritesMessage)
                }
            }
        }
        .navigationTitle("Session")
        .onAppear {
            // Start from what is playing, so Apply never jumps a running session
            // back to a default; else from the first wave this unit plays.
            if let playing = device.session?.setting, device.session?.isRunning == true {
                setting = playing
            } else if let first = waves.first, !waves.contains(setting.wave) {
                setting.wave = first
            }
            if device.welcome?.supports(.favourites) == true {
                updateFavourites { try await device.getFavourites() }
            }
        }
        .onReceive(device.events.receive(on: DispatchQueue.main)) { event in
            if case let .sessionChanged(state) = event {
                message = state.isRunning ? "Changed on the unit" : "Ended" + (state.endReason.map { ": \($0)" } ?? "")
            }
        }
    }

    /// Every session command answers with the session as it now is, which
    /// `device.session` already shows; only a refusal needs saying.
    private func run(_ command: @escaping () async throws -> EvaraSessionState) {
        Task { @MainActor in
            do {
                _ = try await command()
                message = ""
            } catch {
                message = error.localizedDescription
            }
        }
    }

    /// Both favourite commands answer with both slots.
    private func updateFavourites(_ command: @escaping () async throws -> [EvaraFavourite]) {
        Task { @MainActor in
            do {
                favourites = try await command()
                favouritesMessage = ""
            } catch {
                favouritesMessage = error.localizedDescription
            }
        }
    }

    private static func describe(_ setting: EvaraWaveSetting) -> String {
        "\(setting.wave.name) · speed \(setting.speed) · strength \(setting.strength)"
    }
}
