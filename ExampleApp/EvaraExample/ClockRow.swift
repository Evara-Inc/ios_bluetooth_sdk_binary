import SwiftUI
import EvaraBluetoothSDK

/// The unit's clock. Connecting sends the phone's time, and the unit sets its
/// clock to it, with one exception the app must handle: a time an hour or more
/// BEHIND the unit's is refused, because setting a clock back that far erases
/// every record the unit holds. Only a person can agree to that: say what it
/// costs, and never confirm in code.
struct ClockRow: View {
    @ObservedObject var device: EvaraDevice
    /// Set while asking. `backwards` is how far, nil when the unit did not say.
    @State private var settingBack: SetBack?
    /// What the last Set did. Once set, what happened at connection is old news.
    @State private var result = ""

    private struct SetBack { let backwards: TimeInterval? }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if !result.isEmpty {
                Text(result).font(.caption)
            } else if let hello = device.helloClock {
                if let back = hello.notAppliedBackwards {
                    // The unit kept its own clock. Its records are dated by it,
                    // and new ones will be too until it is set.
                    Text("The unit's clock is \(Self.describe(back)) ahead of this phone's. It was left alone: setting it back erases the unit's records.")
                        .font(.caption).foregroundStyle(.red)
                } else if let offset = hello.offset {
                    Text("The unit's clock was \(Self.drifted(offset)) at connection")
                        .font(.caption).foregroundStyle(.secondary)
                }
                if hello.timeSet.action == .heldForCapture {
                    // With `.helloTolerance`: a capture is recording, so the unit
                    // applies this phone's time when it ends. Set applies it now.
                    Text("It takes this phone's time when its capture ends.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            Button("Set the unit's clock to this phone's") { setTime(confirmErase: false) }
                .buttonStyle(.bordered)
        }
        .alert("Set the unit's clock back?", isPresented: Binding(
            get: { settingBack != nil },
            set: { if !$0 { settingBack = nil } }
        ), presenting: settingBack) { _ in
            Button("Set it and erase the records", role: .destructive) { setTime(confirmErase: true) }
            Button("Cancel", role: .cancel) {}
        } message: { back in
            Text("This moves it back \(back.backwards.map(Self.describe) ?? "an hour or more") and erases every record on the unit. Sync first to keep them.")
        }
    }

    private func setTime(confirmErase: Bool) {
        Task { @MainActor in
            do {
                let now = Date()
                let set = try await device.setTime(now, confirmErase: confirmErase)
                // The clock as it was, against the time sent: the unit's drift.
                // Only a step back of an hour or more erases, confirmed or not.
                if let before = set.previousTime {
                    let drift = before.timeIntervalSince(now)
                    result = "Set. It was \(Self.drifted(drift))"
                        + (drift >= 3600 ? ", and its records were erased." : ".")
                } else {
                    result = "Set. It did not know the time before."
                }
            } catch let error as EvaraCommandError where error.code == .timeChangeErasesRecords {
                // Refused, and nothing changed: ask.
                settingBack = SetBack(backwards: error.backwards)
            } catch {
                result = error.localizedDescription
            }
        }
    }

    /// "0.3 s fast", "2 hours slow".
    private static func drifted(_ seconds: TimeInterval) -> String {
        let size = abs(seconds) < 60 ? String(format: "%.1f s", abs(seconds)) : describe(abs(seconds))
        return size + (seconds >= 0 ? " fast" : " slow")
    }

    private static func describe(_ seconds: TimeInterval) -> String {
        Duration.seconds(seconds).formatted(.units(allowed: [.hours, .minutes], width: .wide))
    }
}
