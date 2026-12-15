import SwiftUI
import EvaraBluetoothSDK

/// The smallest useful Evara app: find a unit, connect to it, light it, keep
/// its clock right (ClockRow), play a session on it and save favourites
/// (SessionScreen), and read what it recorded (SyncScreen).
///
/// One EvaraBTSDK for the life of the app, created here and handed down.
@main
struct EvaraExampleApp: App {
    @StateObject private var sdk = EvaraBTSDK()

    var body: some Scene {
        WindowGroup {
            DeviceList(sdk: sdk)
        }
    }
}

struct DeviceList: View {
    @ObservedObject var sdk: EvaraBTSDK

    var body: some View {
        NavigationStack {
            List {
                Section("Connected") {
                    ForEach(sdk.connectedDevices) { device in
                        ConnectedRow(device: device)
                        ClockRow(device: device)
                        // Sessions need the firmware's support and a motor.
                        NavigationLink("Session") { SessionScreen(device: device) }
                            .disabled(device.welcome.map { !$0.supports(.sessions) || $0.waves.isEmpty } ?? true)
                        NavigationLink("Sync") { SyncScreen(device: device) }
                    }
                }
                Section("Paired") {
                    ForEach(sdk.pairedDevices) { device in
                        DeviceRow(device: device) { sdk.connect(device.id) }
                    }
                }
                Section("Scanned") {
                    ForEach(sdk.scannedDevices) { device in
                        DeviceRow(device: device) { sdk.connect(device.id) }
                    }
                }
            }
            .navigationTitle("Evara Example")
            .toolbar {
                // A Wave in software: it is listed with the scanned devices and
                // connects like one, so the app runs with no unit at hand, and
                // in the iOS Simulator, which has no Bluetooth. One whose clock
                // is an hour or more ahead of the phone's shows ClockRow's prompt.
                ToolbarItem(placement: .navigationBarLeading) {
                    Menu("Simulated unit") {
                        Button("Add one") { sdk.addSimulatedDevice() }
                        Button("Add one with its clock 2 h ahead") {
                            sdk.addSimulatedDevice(EvaraSimulatedUnit(clockOffset: 2 * 3600))
                        }
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(sdk.isScanning ? "Stop scan" : "Scan") {
                        if sdk.isScanning { sdk.stopScan() } else { sdk.startScan() }
                    }
                    .disabled(!sdk.bluetoothAvailable)
                }
            }
        }
    }
}

struct DeviceRow: View {
    @ObservedObject var device: EvaraDevice
    let onConnect: () -> Void

    var body: some View {
        Button(action: onConnect) {
            HStack {
                VStack(alignment: .leading) {
                    Text(device.displayName)
                    Text(device.rssi.map { "\($0) dBm" } ?? "—")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Text(String(describing: device.connectionState))
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}

/// A connected unit: what it said about itself, and two commands.
struct ConnectedRow: View {
    @ObservedObject var device: EvaraDevice
    @State private var message = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(device.displayName)
            if let welcome = device.welcome {
                Text("Firmware \(welcome.firmware) · battery \(device.batteryLevel.map(String.init) ?? "—")% · "
                     + "\(welcome.ledEffects.count) LED effects · \(welcome.vibrationPatterns.count) vibration patterns")
                    .font(.caption).foregroundStyle(.secondary)
                HStack {
                    // Check the capability before sending: a unit refuses what it lacks.
                    Button("Pulse LED") { run { try await device.showLED(.pulse, duration: 3) } }
                        .disabled(!welcome.supports(.pulse))
                    Button("Vibrate") {
                        guard let pattern = welcome.vibrationPatterns.first else { return }
                        run { try await device.startVibration(pattern: pattern) }
                    }
                    .disabled(welcome.vibrationPatterns.isEmpty)
                }
                .buttonStyle(.bordered)
            }
            if !message.isEmpty {
                Text(message).font(.caption)
            }
        }
        // What the unit reports on its own, such as an effect ending.
        .onReceive(device.events.receive(on: DispatchQueue.main)) { event in
            switch event {
            case let .effectEnded(feedback, _, reason): message = "\(feedback) ended: \(reason)"
            case let .goodbye(reason): message = "Disconnecting: \(reason)"
            default: message = "\(event)"
            }
        }
    }

    /// Every command can fail; EvaraCommandError says why.
    private func run(_ command: @escaping () async throws -> Void) {
        Task { @MainActor in
            do {
                try await command()
                message = "Accepted"
            } catch {
                message = error.localizedDescription
            }
        }
    }
}
