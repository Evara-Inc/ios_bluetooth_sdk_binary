# EvaraBluetoothSDK for iOS — interface

The public API of `EvaraBluetoothSDK`: what an app calls to find, pair with,
and control Evara wearables. `import EvaraBluetoothSDK` is the only import an
app needs.

> **Source of truth.** This file lives in the SDK source repository and is
> copied into the binary repository, `Evara-Inc/ios_bluetooth_sdk_binary`, on
> every release. Read the copy at the tag you depend on: it describes exactly
> that version.

Requirements: iOS 15+. Adding the package is covered in the binary repo's
README.

---

## 1. Concepts

**The SDK object.** Create one `EvaraBTSDK` for the life of the app and keep
it. It owns the Bluetooth central and every `EvaraDevice`.

**Three lists.** The SDK publishes the devices an app shows, each in at most
one list at a time, moving between them as their state changes:

| List | Contains |
|---|---|
| `connectedDevices` | Fully set up: services read, encrypted, and the Hello/Welcome handshake done. Commands work. |
| `pairedDevices` | Devices this app has connected to before that are not connected now — listed whether or not they are in range. |
| `scannedDevices` | Advertising Evara devices found by a scan that are not paired. Empty until a scan finds something. |

**Pairing.** The first connection to a unit pairs with it; iOS shows its
pairing prompt. After that, the SDK remembers the device and reconnects to it
by itself whenever Bluetooth is on (`autoConnectKnownDevices`).

**Capabilities.** Every connection starts with the unit's `EvaraWelcome`: its
firmware, whether it is the hub of a pair, and exactly which LED effects, LED
groups, vibration patterns and sync kinds it has. Check it before sending a
command; a unit refuses what it does not have.

**Threading.** Published properties change on the main queue, so SwiftUI can
observe them directly. Commands are `async` and may be called from any task.

---

## 2. `EvaraBTSDK`

```swift
final class EvaraBTSDK: NSObject, ObservableObject
```

### Creating it

```swift
let sdk = EvaraBTSDK()
```

The SDK uses CoreBluetooth state restoration, keyed by the app's bundle
identifier, so an app with the `bluetooth-central` background mode is
relaunched for its devices.

### State

| Property | Type | Meaning |
|---|---|---|
| `bluetoothState` | `CBManagerState` | The radio's state as CoreBluetooth reports it. |
| `bluetoothAvailable` | `Bool` | `true` once the radio is powered on and the app is authorised. Start scans from this, not from launch. |
| `isScanning` | `Bool` | A scan this SDK started is running. |
| `connectedDevices` | `[EvaraDevice]` | See §1. |
| `pairedDevices` | `[EvaraDevice]` | See §1. |
| `scannedDevices` | `[EvaraDevice]` | See §1. |
| `knownDeviceIDs` | `[UUID]` | Every device this app has fully connected to. |
| `autoConnectKnownDevices` | `Bool` | Default `true`. Set `false` before Bluetooth powers on to stop reconnecting automatically. |
| `logSubject` | `PassthroughSubject<(EvaraLogLevel, String), Never>` | The SDK's diagnostic log. |

All of these except `knownDeviceIDs`, `autoConnectKnownDevices` and
`logSubject` are `@Published`.

### Scanning

```swift
@discardableResult func startScan() -> Bool
func stopScan()
```

`startScan()` finds devices advertising the Evara service and returns `false`,
without scanning, if Bluetooth is not available. It does not retry by itself:
observe `$bluetoothAvailable` and call it once that is `true`. A scan runs
until `stopScan()`; stop it when the user is done choosing.

### Connecting

```swift
func connect(_ id: UUID)
func disconnect(_ id: UUID)
func forgetKnownDevice(_ id: UUID)
```

`connect` works for a scanned or a paired device; the device's
`connectionState` reports progress. `forgetKnownDevice` stops reconnecting to a
device and removes it from `pairedDevices`. It does not remove the iOS
pairing; only the user can, in Settings › Bluetooth.

---

## 3. `EvaraDevice`

```swift
final class EvaraDevice: NSObject, ObservableObject, Identifiable
```

| Property | Type | Meaning |
|---|---|---|
| `id` | `UUID` | Stable for this app and device. |
| `name` | `String?` | The advertised name (`@Published`). |
| `displayName` | `String` | A name fit to show, whatever is known. |
| `rssi` | `Int?` | Signal strength in dBm (`@Published`). |
| `connectionState` | `ConnectionState` | `.disconnected`, `.connecting`, `.configuring`, `.configured` (`@Published`). Commands need `.configured`. |
| `connectionFailure` | `EvaraConnectionFailure?` | Why the last attempt failed (`@Published`). |
| `welcome` | `EvaraWelcome?` | The unit's capabilities; set once `.configured`. |
| `setupFailure` | `String?` | Why setup stopped short of `.configured`. |
| `batteryLevel` | `Int?` | Percent. |
| `manufacturerName`, `modelNumber`, `firmwareRevision` | `String?` | Device Information. |
| `status` | `EvaraStatus?` | Hub and partner-link flags. |
| `heartbeatCounter` | `UInt32?` | Increments while the unit runs. |
| `events` | `AnyPublisher<EvaraDeviceEvent, Never>` | What the unit reports on its own (§5). |

### Commands

Every command throws `EvaraCommandError` (§6). They need
`connectionState == .configured`; one runs at a time per device, and the next
waits for the previous to be answered.

```swift
func showLED(_ effect: EvaraLEDEffect,
             rgb: UInt32 = 0xFFFFFF,
             duration: TimeInterval = 0,
             target: EvaraTarget = .hub,
             groups: UInt32 = 0) async throws
```

Shows an LED effect, replacing whatever is running on that unit. The LEDs are
white: the brightness is `max(R, G, B)` of `rgb`, so `0x000000` is off.
`duration` is in seconds; `0` runs until stopped, the link drops, or the
unit's cap (`welcome.ledCapMs`). `groups` selects LED groups as a bitmask of
`welcome.ledGroups`; `0` lights all of them.

```swift
func stopLED(target: EvaraTarget = .hub) async throws
func startVibration(pattern: UInt32, target: EvaraTarget = .hub) async throws
func stopVibration(target: EvaraTarget = .hub) async throws
```

`pattern` is an id from `welcome.vibrationPatterns`. The stop commands
succeed even when nothing is running.

```swift
func sync(_ kind: EvaraSyncKind,
          since: Date? = nil,
          onBatch: (([EvaraRecord]) -> Void)? = nil) async throws -> EvaraSyncResult
func stopSync(_ kind: EvaraSyncKind? = nil) async throws
```

Reads the records the unit has stored. A sync never erases anything.
`since` filters `.processed` records by time (inclusive); `nil` is everything.
`onBatch` receives records as they arrive. `stopSync` ends a running sync,
whose `sync` call then returns with `wasStopped == true`.

```swift
func forgetPhone() async throws
```

Asks the unit to delete its pairing with this phone; it then reports
`.goodbye(.bondRemoved)` and disconnects. iOS keeps its own half of the
pairing until the user removes it in Settings › Bluetooth, and until then the
unit cannot be paired again.

---

## 4. Capabilities: `EvaraWelcome`

| Property | Type | Meaning |
|---|---|---|
| `protocolVersion` | `UInt32` | The unit's protocol version. |
| `firmware` | `String` | Firmware version. |
| `pairID` | `Data` | Identifies the pair; empty until partnered. |
| `isHub` | `Bool` | This unit is the hub the phone talks to. |
| `isPartnerLinked` | `Bool` | The partner wrist is connected to it. |
| `partnerCanRelayFeedback` | `Bool` | `.partner` commands can be relayed. |
| `supportsPartnerTarget` | `Bool` | `.partner` is a valid target. |
| `clockWasAlreadySet` | `Bool` | `false` if this connection set the unit's clock. |
| `ledEffects` | `[EvaraLEDEffect]` | Empty: no LEDs. |
| `ledSupportsColour` | `Bool` | `false`: white only. |
| `ledGroups` | `UInt32` | Bitmask of addressable LED groups; `0`: none. |
| `ledGroupCount` | `Int` | Number of bits in `ledGroups`. |
| `ledCapMs` | `UInt32` | Longest LED effect. |
| `vibrationPatterns` | `[UInt32]` | Empty: no motor. |
| `vibrationCatalogueVersion` | `UInt32` | Version of the pattern catalogue. |
| `vibrationCapMs` | `UInt32` | Longest vibration. |
| `syncKinds` | `[EvaraSyncKind]` | What `sync` can read. |
| `syncPSM`, `maxSyncFrameBytes` | `UInt32` | Transport details. |

```swift
func supports(_ effect: EvaraLEDEffect) -> Bool
func supports(_ kind: EvaraSyncKind) -> Bool
func supportsVibrationPattern(_ id: UInt32) -> Bool
func supportsLEDGroup(_ index: Int) -> Bool
```

---

## 5. Values and events

| Type | Values |
|---|---|
| `EvaraTarget` | `.hub` (the unit the phone is connected to), `.partner` (relayed to the other wrist) |
| `EvaraLEDEffect` | `.on`, `.blink`, `.pulse`, `.sweep`. Timing is the firmware's, so every app feels the same. |
| `EvaraSyncKind` | `.processed` (records the unit derived), `.raw` (everything buffered, undecoded) |
| `EvaraRecord` | `seq`, `boot`, `timeMs`, `date`, `isTimeKnown`, `typeID`, `isFromPartner`, `payload`, `id` |
| `EvaraSyncResult` | `syncID`, `kind`, `records`, `frames`, `wasStopped` |
| `EvaraStatus` | `version`, `isHub`, `isPartnerLinked` |
| `EvaraConnectionFailure` | `.pairingInformationRemoved` (the unit forgot this phone: remove it in Settings › Bluetooth and pair again), `.other(String)`; `message` describes either |

`EvaraDeviceEvent`, from `device.events`:

| Event | Meaning |
|---|---|
| `.effectEnded(feedback:target:reason:)` | An LED effect or vibration ended. `reason`: `.duration`, `.patternDone`, `.safetyCap`, `.replaced`, `.partnerLost`, `.unknown(Int)` |
| `.partnerChanged(connected:feedbackCapable:)` | The partner wrist connected or disconnected. |
| `.goodbye(EvaraGoodbyeReason)` | The unit is about to disconnect: `.powerOff`, `.lowBattery`, `.reboot`, `.bondRemoved`, `.unknown(Int)` |
| `.unrecognised` | An event newer than this SDK. |

---

## 6. Errors: `EvaraCommandError`

| Case | Meaning |
|---|---|
| `.notConnected` | The device is not connected. |
| `.notReady` | Connected, but setup has not finished. |
| `.timeout` | The unit did not answer in time. |
| `.writeFailed(String)` | Bluetooth refused the write. |
| `.unexpectedResponse`, `.malformed` | The exchange was garbled. |
| `.unsupported` | This firmware does not have the command. |
| `.unsupportedByDevice` | This unit lacks the hardware (no LEDs, no motor). |
| `.invalidArgument` | A value was out of range, such as an LED group the unit does not have. |
| `.unsupportedPattern` | No such vibration pattern on this unit. |
| `.syncInProgress` | A sync is already running. |
| `.noPartner`, `.partnerTimeout`, `.partnerUnsupported` | A `.partner` command could not be relayed. |
| `.noChannel`, `.mtuTooSmall` | Sync transport problems. |
| `.internalError` | The unit failed; its own log says why. |
| `.unknownStatus(Int)` | A status newer than this SDK. |

`EvaraCommandError` is a `LocalizedError`, so `localizedDescription` gives a
readable message.

---

## 7. Logging

`logSubject` publishes `(EvaraLogLevel, String)` for every step the SDK takes.
`EvaraLogLevel` is `.verbose`, `.debug`, `.info`, `.warning` or `.error`.
Include the log when reporting a problem.

---

## 8. Example

```swift
import EvaraBluetoothSDK
import Combine

final class Wearables: ObservableObject {
    let sdk = EvaraBTSDK()
    private var subscriptions = Set<AnyCancellable>()

    init() {
        // Scan once Bluetooth is ready.
        sdk.$bluetoothAvailable
            .filter { $0 }
            .first()
            .sink { [sdk] _ in sdk.startScan() }
            .store(in: &subscriptions)
    }

    func pulse(_ device: EvaraDevice) async {
        guard let welcome = device.welcome, welcome.supports(.pulse) else { return }
        do {
            try await device.showLED(.pulse, duration: 3)
        } catch let error as EvaraCommandError {
            print("Show LED failed: \(error.localizedDescription)")
        } catch {}
    }
}
```
