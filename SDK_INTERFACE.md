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

## Changes since 0.2.0

New:
- **Guided (breathing) sessions:** `startGuidedSession` (§3, *Guided
  sessions*), on firmware with `.guidedSession`. The unit plays a program of
  inhale windows as one session. Its progress is in `session.guided`, and its
  program and breaths are in the stored session record.
- **The other Wave's battery:** `partnerBatteryLevel` (§3), on firmware with
  Evara Secondary. `EvaraSimulatedUnit.partnerBatteryLevel` simulates one.
- **The MVP-9 monitoring rules** (the requirement of 4 December), on firmware
  with `.monitorMVP9`, each in §3, *Monitoring*:
  - **Local time for the sleep window**, on firmware with `.localTime`: the SDK
    sends it by itself. `setLocalTime` overrides it for a test, and answers an
    `EvaraLocalTime`. `EvaraMonitorStatus.localUTCOffsetMinutes` reports it.
  - **The capture's tag:** `EvaraCapture.tag`, decided at the capture's end.
  - **What the Processing Core takes, in its order:** `EvaraCoreFeed`.
  - **Accelerometer values in g:** `EvaraCaptureStream.valuesInG`.
  - **New keys:** `activeEnterSections` and `activeExitSections`, and the
    sleep window's (`sleepOnsetStartMin`, `morningEarliestStartMin`,
    `morningFallbackStartMin`, `sleepOnsetRestS`, `sleepOnsetPresleepS`).
  - **Retired commands and keys:** `clearReadingCooldown` and
    `holdCapturesAfterActivity` are deprecated, and so are the keys MVP-9
    firmware ignores (`cooldownPostActivityS`, the dwells, the
    minimal-activity profile's).
  - **The waking capture:** `EvaraCaptureProfile.waking`.
  - **Codable:** captures, states and waveform sessions now are.

Guided sessions and the partner's battery change nothing an app built
against 0.2.0 does. `EvaraSessionState` gains
`guided`, `EvaraSessionRecord` gains `programID` and `breathsPlayed`, and
`EvaraFeatures` gains `.guidedSession` (and, for MVP-9, `.localTime` and
`.monitorMVP9`). An app that does not know guided
sessions may still see one another app started: its `setting.speed`, and its
record's speeds, read 0.

**What can break an app built against 0.2.0**, all from MVP-9:
- **New enum cases:** `EvaraMonitorState.awake` and
  `EvaraMonitorRecord.captureTag`, `EvaraMonitorChangeReason.localTimeNeeded`
  and `EvaraCaptureIssue.tagMissing`. An exhaustive `switch` without a
  `default` no longer compiles: add one.
- **Threshold labels 0xFF00–0xFFFF are the firmware's:** `setMonitorConfig`
  refuses them with `.invalidArgument` before sending. Use a label below 0xFF00.
- **Codable:** captures and their records, monitor states, postures and state
  intervals, session records and waveform sessions now are. An app's own
  `Codable` extension on one of them no longer compiles: remove it.

**MVP-9 firmware needs this SDK:** a unit with `.monitorMVP9` never detects
sleep until a phone has sent it local time. SDK 0.2.0 doesn't.

## Changes since 0.1.0

New: sessions and favourites, power off / factory reset / ship mode,
`setTime`, storage and sensors, monitoring, `sync(until:)` and sync over
L2CAP, decoded record payloads, monitoring assembly, `acceptsNewPhone`, and
reconnecting after a lost link. From the interface review: sync resume by
cursor (`sync(after:)`), `syncBatches` (a stream of batches, cancellable), a
stable identity per wrist (`unitID`), the unit's clock at every connection
(`helloClock`, and with `.helloTolerance` what the unit did with Hello's time:
`timeSet.action`), keeping the link across an app relaunch, and an incremental
`EvaraMonitorAssembler`, and a simulated unit for building without hardware
(`addSimulatedDevice`, `removeSimulatedDevice`). Each is below.

**What can break an app built against 0.1.0:**

- **New enum cases** in `EvaraDeviceEvent` (`.sessionChanged`,
  `.monitorChanged`, `.sensorChanged`) and `EvaraGoodbyeReason` (`.shipMode`,
  `.factoryReset`). An exhaustive `switch` without a `default` no longer
  compiles: add one.
- **`EvaraCommandError` is a struct, like `URLError`** (§6). `throw` and
  `catch EvaraCommandError.busy` read as before; a `switch` goes over
  `error.code` and needs a `default`. `==` compares the payload too, so test a
  kind of error with `error.code == .x`. As an `NSError`, its code is
  `code.rawValue` (it was the case's position). The cases that carried a value are now
  fields: `catch EvaraCommandError.timeChangeErasesRecords(let backwards)`
  becomes `catch let error as EvaraCommandError where error.code ==
  .timeChangeErasesRecords` and `error.backwards`; likewise `monitorKey` and
  `detail`. `.unknownStatus(n)` is gone: an unknown status is its own code,
  `error.code.rawValue == n`.
- **`EvaraTarget` and `EvaraSyncKind` are open structs**, like `EvaraWave`: a
  value newer than the SDK keeps its number instead of reading as `.hub`.
  `allCases` is still there; a `switch` needs a `default`. `init(rawValue:)`
  no longer fails, so drop a `!` or `if let` around it.
- **`sync`'s `onBatch` is gone.** For records as they arrive, use
  `syncBatches` (§3): a stream whose batches each carry their resume cursor.
- **`record.id` includes the wrist** where the firmware gives one
  (`unitID-boot-seq`, from firmware with unit IDs). Records stored before keep
  the old form (`h-boot-seq`): match old and new on `record.legacyID`.
- **No longer public:** `EvaraUUIDs`, `org_bluetooth_service`,
  `org_bluetooth_characteristic` and `authorizationRawValue` (read
  `CBManager.authorization`).
- **`EvaraTarget.allCases` includes `.pair`**, which LED and vibration commands
  refuse with `.invalidArgument`. Build their target pickers from
  `EvaraTarget.feedbackTargets`.
- **A unit's `BUSY` outside a sync is now `.busy`**, not `.syncInProgress`
  (which a sync still reports).
- **The SDK now reconnects** to a known device whose link was lost, and after
  `.goodbye(.factoryReset)` stops reconnecting, as after `.bondRemoved`.
- **`EvaraBTSDK` and `EvaraDevice` are `@MainActor`** (`emitLog` excepted:
  it may be called from any queue). Create and read them on
  the main actor (a SwiftUI `App` or view already is). Code that touched them
  from a background queue no longer compiles; 0.1.0 promised main-queue
  changes but did not keep that promise for `connectionState` and the lists.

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
pairing prompt, and then a person must press the button on either Wave within
25 s (its top light comes on) to accept the phone. A pair with a phone already
accepts no other: check `acceptsNewPhone` before connecting. After that, the SDK remembers the device and reconnects to it
by itself whenever Bluetooth is on (`autoConnectKnownDevices`).

**Capabilities.** Every connection starts with the unit's `EvaraWelcome`: its
firmware, whether it is the hub of a pair, which command families it implements
(`features`), and exactly which LED effects, LED groups, vibration patterns,
waveforms and sync kinds it has. Check it before sending a command; a unit
refuses what it does not have.

**Threading.** `EvaraBTSDK` and `EvaraDevice` are `@MainActor`: every
property, list and state change happens on the main actor, so SwiftUI observes
them directly. Commands are `async`; from a task off the main actor, `await`
them as usual.

---

## 2. `EvaraBTSDK`

```swift
@MainActor final class EvaraBTSDK: NSObject, ObservableObject
```

### Creating it

```swift
let sdk = EvaraBTSDK()
```

The SDK uses CoreBluetooth state restoration, keyed by the app's bundle
identifier, so an app with the `bluetooth-central` background mode is
relaunched for its devices. A link still up at relaunch is **kept** where the
unit last said `.helloAgain`: the SDK says Hello again on it, and a session or
effect the phone started carries on (the unit ends those when a link drops).
It also stops any sync the old process left running. A kept link that is not
set up within a few seconds is replaced, as it is on firmware without the
feature.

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
| `autoConnectKnownDevices` | `Bool` | Default `true`: reconnect to known devices when Bluetooth powers on, and whenever a working link is lost (not when the app disconnects, and not after a setup that failed, such as a refused pairing). Setting it `false` stops future reconnects; `disconnect(_:)` cancels one already waiting. |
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

### A simulated unit

```swift
@discardableResult func addSimulatedDevice(_ unit: EvaraSimulatedUnit? = nil) -> EvaraDevice
func removeSimulatedDevice(_ id: UUID)
```

A Wave in software, for the iOS Simulator (which has no Bluetooth), previews
and tests. It is listed with the scanned devices and connects like one
(`device.isSimulated` is `true`), and it answers through the SDK's own command
channel and sync, so app code runs as it does against hardware: the Welcome
and `helloClock`, LED and vibration with their end events, sessions and
favourites, `setTime`, and `sync` / `syncBatches` with cursors over the
records it holds, and a battery for the other Wave if it is given one
(`partnerBatteryLevel`, read when it connects; it models no other Wave
beyond that). Storage, sensors, monitoring commands and power are refused
`.unsupported`. It is never remembered, and stays listed (a scan does not
drop it) until `removeSimulatedDevice` disconnects it and takes it out of
every list, or the app quits. `removeSimulatedDevice` ignores a real device
and an unknown id.

```swift
let unit = EvaraSimulatedUnit(name: "Test Wave", clockOffset: 2, records: myRecords)
sdk.addSimulatedDevice(unit)
unit.pressButton()        // a strength step, or the first favourite: .sessionChanged
unit.append(record)       // the next sync returns it
```

---

## 3. `EvaraDevice`

```swift
@MainActor final class EvaraDevice: NSObject, ObservableObject, Identifiable
```

| Property | Type | Meaning |
|---|---|---|
| `id` | `UUID` | Stable for this app and device. |
| `name` | `String?` | The advertised name (`@Published`). |
| `displayName` | `String` | A name fit to show, whatever is known. |
| `rssi` | `Int?` | Signal strength in dBm (`@Published`). |
| `connectionState` | `ConnectionState` | `.disconnected`, `.connecting`, `.configuring`, `.configured` (`@Published`). Commands need `.configured`. |
| `connectionFailure` | `EvaraConnectionFailure?` | Why the last attempt failed (`@Published`). |
| `acceptsNewPhone` | `Bool?` | From the advertisement: `true` while the pair has no phone and can pair this one, `false` once another phone is bonded (the unit then refuses this one without a word); `nil` until known (`@Published`). |
| `welcome` | `EvaraWelcome?` | The unit's capabilities; set once `.configured`. |
| `unitID` | `UInt64?` | This wrist for good (`welcome.unitID`): store this, not `id`, which is per phone. nil before `.configured` and from firmware before unit IDs. |
| `helloClock` | `EvaraHelloClock?` | The unit's clock at this connection's Hello (`.helloTime`): `offset` (seconds, positive = fast), `timeSet`, `sentAt`, and `notAppliedBackwards` when the unit kept its own clock because Hello's time was an hour or more behind it — apply it only with `setTime(confirmErase: true)`, which erases every record, after a person agrees. With `.helloTolerance`, `timeSet.action` says whether Hello's time was `.applied`, left alone `.withinTolerance` (5 s), or `.heldForCapture` until a capture or Manual recording ends; `notAppliedBackwards` is nil in all three. A Hello that leaves the clock alone means the next `offset` counts from the last time it was set. Set by `.configured`. |
| `setupFailure` | `String?` | Why setup stopped short of `.configured`. |
| `batteryLevel` | `Int?` | Percent. |
| `partnerBatteryLevel` | `Int?` | The other Wave's battery, percent, through this one. nil before `.configured`, while there is no other Wave or the two are apart, until it has said, and from firmware without it. The SDK asks for a fresh value every minute; like `batteryLevel`, it changes rarely. |
| `manufacturerName`, `modelNumber`, `firmwareRevision` | `String?` | Device Information. |
| `status` | `EvaraStatus?` | Hub and partner-link flags. |
| `heartbeatCounter` | `UInt32?` | Increments while the unit runs. |
| `session` | `EvaraSessionState?` | The last session state the unit gave: from a session command's answer or a `.sessionChanged` event. Read on reaching `.configured`. |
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
          after: EvaraSyncCursor? = nil,
          since: Date? = nil,
          until: Date? = nil) async throws -> EvaraSyncResult
func syncBatches(_ kind: EvaraSyncKind,
                 after: EvaraSyncCursor? = nil,
                 since: Date? = nil,
                 until: Date? = nil) -> AsyncThrowingStream<EvaraSyncBatch, Error>
func stopSync(_ kind: EvaraSyncKind? = nil) async throws
```

Reads the records the unit has stored. A sync never erases anything.
`since` and `until` filter `.processed` records by time, both inclusive; `nil`
leaves that end open. A record whose time the unit never knew is returned only
when there is no `after`, `since` or `until`, or on a resume whose cursor was
lost (`cursorLost`) with no `until`. A sync with `until` set never
clears the unit's `isDataReady`.

**To stay current, resume from the cursor.** Every result and batch carries an
`EvaraSyncCursor` (opaque, `Codable`): save it with the records and pass it as
`after` next time, and the unit sends exactly what came after, whatever its
clock did. A cursor it can no longer honour (its store erased or overwritten,
another Wave's) is no error: it sends from its oldest record and sets
`cursorLost`, so the app can say records may be missing. On firmware without
`.syncCursor` the cursor is nil and `after` is ignored: pass `since` as well,
from the newest record received **less a minute** (a backward clock correction
can date new records just before ones already synced). Either way,
de-duplicate across syncs on `record.id` (one sync's records already are).

```swift
for try await batch in device.syncBatches(.processed, after: saved, since: fallback) {
    try store.append(batch.records, cursor: batch.cursor)   // together
}
```

`syncBatches` yields a batch per frame with new records, each with the cursor
to resume from after it, then a last batch (`isLast`, possibly empty) with
`wasStopped` and `cursorLost`. Saving each batch with its cursor means a sync
that fails halfway loses nothing that arrived. Batches arrive off the main
actor. **Leaving the loop, or cancelling its task, stops the sync on the
unit**, as cancelling the task awaiting `sync` does (`wasStopped`). A sync
answered BUSY just after an earlier one was abandoned is retried for a moment
before it throws `.syncInProgress`.

Known limits, firmware side: a resume by cursor does not send the diagnostics
of a boot whose clock was never set (ticket FW-85; a resume by time did not
either). A unit whose chip was erased can repeat a record's
`(unitID, boot, seq)` (FW-86); a factory reset cannot.

The SDK picks the pipe itself. When the unit offers it
(`welcome.supports(.syncL2CAPDelimited)`), a sync runs over an L2CAP channel,
which carries everything, sample blocks included. Otherwise it runs over GATT
notifications, which cannot carry a PPG sample block at iOS's MTU: a sync that
reaches one ends early with `.mtuTooSmall`, after everything before it was
delivered.

Each `EvaraRecord` decodes its own payload: `sampleBlock` (an
`EvaraSampleBlock`: sensor, flags, `seq`, `samples[i][channel]` and
`sampleMicros(i)`/`sampleDate(i)`), `monitorRecord` (an `EvaraMonitorRecord`:
`.stateChange`, `.captureStart`, `.captureEnd`, `.ppgEvent`, `.session`,
`.recording`, `.captureChannels`, `.captureEDA`) and `diagnostic`. Each is nil
for a record of another type or a version the SDK does not know. Date samples
by their block's times, never by the record's `date`, which is when the unit
stored it. The same decoders are public initializers, for payloads an app
stored itself: `EvaraSampleBlock(payload:)`,
`EvaraMonitorRecord(type:payload:)`, `EvaraDiagnostic(payload:)`.
`stopSync` ends a running sync, whose `sync` call then returns with
`wasStopped == true`.

An app that stores records can keep them as they are (`EvaraRecord` is
`Codable`) or rebuild them later with
`EvaraRecord(seq:boot:timeMs:typeID:isTimeKnown:isFromPartner:isTimeClamped:unitID:payload:)`,
and pass them to the decoders, `EvaraMonitorAssembly` or
`EvaraMonitorAssembler`. `record.type` is
the record's `EvaraRecordType` (`.diagnostic`, `.accelBlock` … `.batteryBlock`,
`.stateChange` … `.captureEDA`, `.test`; `isSampleBlock`, `name`).

```swift
func forgetPhone() async throws
```

Asks the unit to delete its pairing with this phone; it then reports
`.goodbye(.bondRemoved)` and disconnects. iOS keeps its own half of the
pairing until the user removes it in Settings › Bluetooth, and until then the
unit cannot be paired again.

### Sessions

Needs `welcome.supports(.sessions)`. A session is one waveform playing at a
speed and a strength (each a step, 1–5) for a duration. There is **one session
per pair**, started by the phone or by a press on either Wave's button, and
starting one replaces whatever is running. Every session command answers with
the session as it now is, and the unit sends `.sessionChanged` for every change
the phone did not ask for, so `device.session` is always the app's view.

```swift
@discardableResult func startSession(_ setting: EvaraWaveSetting,
                                     duration: TimeInterval = 0,
                                     target: EvaraTarget = .hub) async throws -> EvaraSessionState
@discardableResult func adjustSession(speed: Int? = nil, strength: Int? = nil) async throws -> EvaraSessionState
@discardableResult func stopSession() async throws -> EvaraSessionState
@discardableResult func getSession() async throws -> EvaraSessionState
```

`duration` is in seconds; `0` runs until stopped, the link drops, or the unit's
cap (`session.capSeconds`, readable before starting). `target` `.hub` is this
Wave alone; `.pair` is both Waves in step (`welcome.supportsPairTarget`).
`adjustSession` changes the running session; `nil` leaves a value as it is.
`stopSession` succeeds when nothing is running.

A session the phone started stops when the link drops; one started on a
Wave's button runs on. A button press that starts a session when none was
running, or steps its speed or strength, is not reported as an event by
today's firmware: call `getSession()` when that matters.

#### Guided sessions

Needs `welcome.supports(.guidedSession)`. A guided (breathing) session plays
pulses only inside a program's inhale windows and is silent on the exhale and
holds. The unit times every pulse itself, so a program is one session and one
session record, however many breaths it has.

```swift
@discardableResult func startGuidedSession(_ program: EvaraGuidedProgram,
                                           wave: EvaraWave,
                                           strength: Int,
                                           target: EvaraTarget = .hub) async throws -> EvaraSessionState
```

A program plays its `stages` in order, `rounds` times (1–10). A stage is
`cycles` breaths of `cycleMs` each, and every breath has one or two inhale
windows (`EvaraGuidedWindow`). A window plays `pulses` pulses (1–16) at its own
`speed` step (1–5). They start `startMs` into the breath and end, every pulse
included, within `lengthMs`. All times are whole milliseconds. A program has
at most four stages (`EvaraGuidedProgram.maxStages`), and `leadMs` (0–10000)
delays the first breath. `programID` is the app's own: the unit echoes it and
stores it, and never interprets it. It is 1 or more: the unit refuses 0.

```swift
// Clear: 13 breaths of 9 s, a 2 s inhale with two pulses and a 1 s top-up with one.
let clear = EvaraGuidedProgram(programID: 6, stages: [
    EvaraGuidedStage(cycleMs: 9000, cycles: 13, windows: [
        EvaraGuidedWindow(startMs: 0, lengthMs: 2000, pulses: 2, speed: 1),
        EvaraGuidedWindow(startMs: 2000, lengthMs: 1000, pulses: 1, speed: 1)])])
try await device.startGuidedSession(clear, wave: .focus1, strength: 3, target: .pair)
```

- **Wave and strength.** `wave` is one of the steady waves: `.calm`,
  `.presleep1`, `.focus1` or `.energize1`. The others change tempo and are
  refused. `strength` is a step, 1–5. `adjustSession(strength:)` changes it
  from the next breath, so a breath keeps one level: of two changes within
  one breath, the last lands. The answer shows the strength playing now, and
  `.sessionChanged` follows when the new one lands. `adjustSession(speed:)`
  is refused, as each window has its own speed.
- **Hands.** Pulses are numbered across the whole session. On `.pair` the
  left Wave plays the even ones and the right Wave the odd ones, so a breath
  with an odd number of pulses starts on the other hand the next time. A Wave
  playing without a joined partner plays every pulse: on `.hub`, with a
  partner that declined, or in the moments before the partner joins. The
  partner joins about 1.5 s after a `.pair` start, and up to 8 s while the two
  wait for a good clock round: a `leadMs` lets it join before the first
  breath.
- **Its end.** The session ends by itself after `program.lengthMs` with
  `.duration`. Like any session this phone starts, it also ends when the link
  drops. `stopSession()` stops it.
- **Progress.** `session.guided` (`EvaraGuidedState`) carries `programID`,
  `windowNumber` and `breathNumber` (counted from 1 over the whole program),
  and when the first inhale starts: `firstInhaleDate` by the unit's clock, and
  `firstInhaleIn` (seconds from when the unit built the state), the one to
  line a countdown up with as the state arrives (it does not count down).
  The window and breath numbers move without an event: read them with
  `getSession()`. For a guided session `setting.speed` is 0 and
  `durationSeconds` is the program's length, rounded up.
- **Refusals.** Without `.guidedSession` it throws `.unsupported` and sends
  nothing: an older unit would play a plain session instead. The SDK throws
  `.invalidArgument` for a program the wire cannot carry: no stage or more
  than four, a breath with no window or more than two, or a value outside its
  field (a negative `leadMs` or `rounds` included). It never clamps. The
  unit refuses `.invalidArgument` for a value outside the ranges above, and
  for:
  - `programID` 0;
  - a zero `cycleMs`, `cycles` or `lengthMs`;
  - a window whose last pulse runs past `startMs + lengthMs`;
  - a window past its breath (`startMs + lengthMs > cycleMs`);
  - windows not ascending, or overlapping;
  - less than 50 ms of motor rest between pulses, including across the end of
    a breath;
  - a program longer than the session cap (`session.capSeconds`).

  On `.pair`, a partner whose firmware plays pair sessions but not guided
  ones is `.partnerUnsupported`.

  A refusal changes nothing: a session already running plays on.
- **Its record.** The stored SESSION record (`EvaraSessionRecord`, in
  `EvaraWaveformSession.record`) carries `programID` and `breathsPlayed`, the
  breaths whose first inhale started. Both are 0 for any other session.

### Favourites

Needs `welcome.supports(.favourites)`. Two slots, `0` and `1`: what the Wave's
button plays. They persist on the Wave the phone is connected to.

```swift
func getFavourites() async throws -> [EvaraFavourite]
@discardableResult func setFavourite(slot: Int, to setting: EvaraWaveSetting) async throws -> [EvaraFavourite]
```

Both return both slots, ordered by slot.

### Clock and power

```swift
@discardableResult func setTime(_ date: Date = Date(), confirmErase: Bool = false) async throws -> EvaraTimeSet
func powerOff() async throws
func factoryReset() async throws
func enterShipMode() async throws
```

Connecting already sends the phone's time. `setTime` sends it again and returns
the unit's clock as it was, so `previousTime` against the phone's clock is the
unit's drift. `setTime` always applies a time it accepts (`action` is
`.applied` with `.helloTolerance`); only Hello has the tolerance. **A time an
hour or more behind the unit's is refused** with
`.timeChangeErasesRecords(backwards:)`, and nothing changes. Calling again with
`confirmErase: true` applies it **and erases every record on the unit**: show
the user the duration and the cost, and never confirm automatically.

`powerOff` switches **both** Waves off, keeping the time
(`welcome.supports(.powerOff)`); the unit answers, then
`.goodbye(.powerOff)`. A Wave comes back on when lifted off its charger or held
for 2 s off it.

`factoryReset` **erases both Waves**: every bond (this phone's included), their
pairing with each other, the favourites, the clock and every stored record
(`welcome.supports(.factoryReset)`). Calling it is the confirmation the unit
asks for, so ask the user first, and sync anything worth keeping. It can take
about 2 s to answer, then `.goodbye(.factoryReset)`. The SDK stops
reconnecting to the device; the user must remove it in Settings › Bluetooth
before pairing again. `.noPartner` means nothing was erased on either Wave; `.busy` means nothing was erased on this one (the partner may already be resetting).

`enterShipMode` is not implemented by any firmware yet
(`welcome.supports(.shipMode)` is false, and it throws `.unsupported`).

### Storage and sensors

```swift
func getStorage() async throws -> EvaraStorageLayout
func setStorage(_ shares: [EvaraStorageShare], layoutID: UInt32) async throws
func getSensors() async throws -> [EvaraSensorInfo]
@discardableResult func configureSensor(_ sensor: EvaraSensorKind, mode: EvaraSensorMode,
                                        rateMilliHz: UInt32 = 0) async throws -> EvaraSensorInfo
```

`getStorage` reads the whole store layout. It throws `.unsupportedByDevice`
when the unit has no store and `.busy` while it is erasing one (or the layout
kept changing while it was read); poll on `.busy`. Use `stream.isEmpty` (`files == 0`) to tell an empty stream, and
`oldestFileDate`/`newestFileDate` rather than the raw file names, which can be
uptimes.

**`setStorage` erases every record in the store**, every stream, even for a
change to one file duration. Read the layout with `getStorage`, show it to the
user, get their confirmation against those figures, then send every stream
exactly once with the `layoutID` you read. On `.staleState` the layout moved:
read it and ask again. Never retry automatically.

`getSensors` needs `welcome.supports(.sensors)` and lists every sensor the
firmware knows, with `isPresent` for the ones this unit has.
`configureSensor` turns a sensor `.off` or has it `.log` (blocks stored for a
sync); read `rateMilliHz` from the answer, it is the rate applied. Streaming is
not built in any firmware yet and throws `.unsupported`. While monitoring is
enabled it owns the accelerometer, PPG and GSR, and configuring them throws
`.busy`.

### Monitoring

Needs `welcome.supports(.monitor)`. The unit classifies the wearer's state and
posture, takes captures when the state allows, and stores what it concluded as
records; `.monitorChanged` events say when to sync.

```swift
func getMonitorConfig() async throws -> EvaraMonitorConfig
@discardableResult func setMonitorConfig(_ values: [EvaraMonitorKey: Int32],
                                         thresholdVersion: UInt32,
                                         restoreDefaults: Bool = false) async throws -> EvaraMonitorConfigResult
func getMonitorStatus() async throws -> EvaraMonitorStatus
func getMonitorInfo() async throws -> EvaraMonitorInfo

@discardableResult func setLocalTime(_ timeZone: TimeZone = .current) async throws -> EvaraLocalTime

@available(*, deprecated) @discardableResult func clearReadingCooldown(captureID: UInt32 = 0) async throws -> EvaraMonitorStatus
@available(*, deprecated) @discardableResult func holdCapturesAfterActivity(endingAt end: Date? = nil) async throws -> EvaraMonitorStatus
@discardableResult func guidedSessionStarted(plannedLength: TimeInterval? = nil) async throws -> EvaraMonitorStatus
@discardableResult func guidedSessionEnded() async throws -> EvaraMonitorStatus
@discardableResult func captureNow(_ profile: EvaraCaptureProfile? = nil) async throws -> EvaraMonitorStatus
@discardableResult func cancelCapture() async throws -> EvaraMonitorStatus
@discardableResult func startManualRecording() async throws -> EvaraMonitorStatus
@discardableResult func stopManualRecording() async throws -> EvaraMonitorStatus
```

`setMonitorConfig` is a patch, all or nothing: at most 11 values, and values
that must change together go in one call. `thresholdVersion` is the app's
label (1–0xFEFF) for the values in force afterwards, which the unit stamps on
what it records; `0` is accepted only when every value is its default.
0xFF00–0xFFFF are the firmware's own labels for its defaults: firmware with
`.monitorMVP9` stamps 0xFF09 where older firmware stamped 0. The SDK refuses
them as an app's label (`.invalidArgument`, before sending). A
refused call throws `.unsupportedMonitorKey(key)` or `.invalidMonitorValue(key)`
naming the first offender, and nothing is applied.

Every command answers with the status as it now stands. `captureNow`,
`cancelCapture` and the Manual recording are test tools.

**When to sync:** on `.dataReady`, after `.captureFinished`, at once on
`.woke`, and on `.fellAsleep`. `.fellAsleep` is how SLEEP's start reaches the
phone.

#### The MVP-9 rules (`.monitorMVP9`)

Firmware with `welcome.supports(.monitorMVP9)` follows the requirement of
4 December.
- **States:** `.awake`, `.active`, `.sleep` and `.notWorn`. `.resting` and
  `.minimalActivity` are no longer states: they are each capture's tag.
- **Sleep:** only between 23:00 and 05:00 local. It ends at the MORNING
  confirmation, at the 10:00 fallback, or when the Wave is taken off.
- **ACTIVE:** starts when 96 of the last 120 five-second sections are MOVING,
  and ends when at most 11 of the last 60 are.
- **Retired commands:** `clearReadingCooldown` and `holdCapturesAfterActivity`
  answer OK and change nothing, and the post-activity key is ignored. They
  still work on older firmware.

The bit describes the firmware now, not the records a store holds: a store
kept across an update holds both kinds, so judge each capture by its own
records.

**Local time.** The sleep window and the 10:00 fallback are local times, so
the unit needs the wearer's offset. Its clock and every record stay in UTC.
- **What the SDK sends by itself:**
  - Hello carries the phone's offset on every connection. An older unit skips
    it.
  - On a unit with `.localTime`, a `SetLocalTime` after each Welcome adds the
    next daylight-saving change, which the unit then applies itself, even with
    the phone away.
  - It is sent again when the phone's time zone changes, and when the unit asks
    (`.localTimeNeeded`).
- **Without an offset**, a unit never starts SLEEP. It doesn't guess.
- **`setLocalTime(_:)` overrides it,** for example to put 23:00 a minute away on
  a desk with `TimeZone(secondsFromGMT:)`. The override lasts until the next
  connection or zone change. It throws `.unsupported`, sending nothing,
  without `.localTime`.
- **Reading it back:** `EvaraMonitorStatus.localUTCOffsetMinutes` is the offset
  the unit uses, or nil when it has none.

**The capture's tag.** `EvaraCapture.tag` is `.resting` (no MOVING section among
its own 36) or `.minimalActivity` (at least one).
- **On MVP-9 firmware** it comes from the capture's `CAPTURE_TAG` record
  (`tagRecord`), which carries the moving mask: `isMoving(section:)`.
- **If that record is missing**, the tag is nil and the capture gets the issue
  `.tagMissing`.
- **On older firmware** it is the START's state, which was the tag then.
- **Waking captures** start with profile `.waking`; sleep captures keep
  `.sleep`.

A held night's captures are saved whole, streams included: at most a few
megabytes a night.

**What the Processing Core takes.** `EvaraCoreFeed` turns what the assembler
hands back into the batches to send, in the requirement's order. It is
`Codable`: save it with the assembler, so a held night survives a relaunch.
Its rules are MVP-9's. On older firmware, which sleeps at any hour, a nap
counts as a night.

```swift
var feed = EvaraCoreFeed()          // includesNotWorn: false; calendar: nil, the phone's as it is
let final = assembler.add(batch.records)
for coreBatch in feed.add(final, assembler: assembler) { send(coreBatch) }
// and from any wake-up with no sync:
for coreBatch in feed.release() { send(coreBatch) }
// after assembler.reset() (cursorLost, or the unit's store erased):
feed.reset()
```

- **One story, however the syncs split it.** Everything is taken in record
  time, and never past the start of a capture the assembler still holds open.
  The same records give the same batches in one sync or many.
  - SLEEP's start and end are the exception: they are sent at once, ahead of
    a capture still open.
  - A capture still running at onset is held with the night.
  - Rarely, a change point between that capture's start and the onset follows
    the SLEEP's start in its own batch.
- **Intervals.** Only ACTIVE, SLEEP and, if asked, NOT WORN. NOT WORN is off by
  default until wear detection is specified.
  - **Merging:** a posture change or a repeated state merges into the open
    interval. A new `threshold_version` splits it.
  - **Open intervals:** one still open is held until it ends. SLEEP is the
    exception: its start is sent at onset.
  - **Midnight:** ACTIVE and NOT WORN are split at local midnight
    (`continuesFromPreviousDay`, `continuesIntoNextDay`). The split waits
    until the records are 10 minutes past midnight, since NOT WORN is dated
    back. SLEEP is never split.
  - **A night trip:** an ACTIVE stretch inside SLEEP before 05:00
    (`isInsideSleep`) is passed on inside it, and the SLEEP goes on. It is the
    one case where intervals overlap.
- **Batches.**
  - **`.reading`:** each completed capture while awake (END OK, poor ones
    included, never a Manual segment), with the intervals and sessions that
    ended since the last batch. At onset, a `.reading` with no capture sends
    the day's last intervals and sessions.
  - **`.sleepStarted`:** at onset, with SLEEP's start, still open.
  - **`.sleepEnded`:** SLEEP's end alone, at once: the MORNING confirmation, the
    10:00 fallback, a take-off, the charger or a power-off. If new thresholds
    split the SLEEP, it carries every part.
  - **Holding the night:** from onset everything is held, because a sync at
    03:00 returns the night so far.
  - **MORNING opens** at SLEEP's end. After a take-off, the charger or a
    power-off in the night, it opens instead at the first sign of the wearer
    awake at or after 05:00: a change point, or a waking capture. Back on
    before 05:00, the night goes on.
  - **Releasing the night:** it goes with the first waking capture that starts
    once MORNING is open (`includesNight`), or alone as `.nightReleased` at
    10:00 local after the onset. Captures and sessions repeated by an
    overlapping sync are sent once.
- **Time.** Midnight, 05:00 and 10:00 come from `calendar` (by default the
  phone's, following it across time zones).
  - **`add`** goes by the records' time: up to the newest record, and never
    past a capture still open.
  - **`release(now:)`** goes by the phone's clock, for the 10:00 release only.
    It is refused while anything from before 10:00 is still to come, such as a
    capture still open.

#### Assembling what a sync returned

```swift
let assembly = EvaraMonitorAssembly(records: allRecordsHeld, unitID: device.unitID)
assembly.captures        // [EvaraCapture], ascending by id
assembly.stateIntervals  // [EvaraStateInterval]
assembly.sessions        // [EvaraWaveformSession]
assembly.recordings      // [EvaraManualRecording]
assembly.unmatchedEnds   // [EvaraCaptureEnd]: an END whose START is not held
```

A Manual recording's segments are captures of profile `.manual`;
`recordings` groups them by their RECORDING records with the recording's
start, stop (and `stopReason`), pauses and `segmentIDs`, and checks every cut:
consecutive segment numbers, the next segment starting at the previous one's
END millisecond, and each stream running on one period across it.
`unattributedSegmentIDs` lists segments whose recording is not in the records.

Assemble one wrist at a time: pass `unitID` when the records come from more
than one Wave (each was hub in turn). Records from firmware before unit IDs
have none: assemble those without `unitID`.

#### Keeping up, sync by sync

```swift
var assembler = EvaraMonitorAssembler(unitID: device.unitID)   // Codable: save it
for try await batch in device.syncBatches(.processed, after: saved) {
    let final = assembler.add(batch.records)   // an EvaraMonitorAssembly of what just became final
    store(final, batch.cursor, assembler)
}
assembler.pending   // what is still open: a capture under way, the current state
```

`EvaraMonitorAssembler` hands back each part once, when no record still to
come can change it, and keeps only what the open parts need, so an app need
not hold every record to assemble the newest. A capture is final a minute
after its END, a state interval when the next change arrives, a Manual
recording once it has stopped and its segments are final. Fed a whole history
in sync order, what it hands back adds up to `EvaraMonitorAssembly` of that
history exactly. `finish()` hands back everything still open.

Pass every record you hold, across syncs, in the order received; duplicates
are removed. A capture's `outcome` follows the firmware's discard rules: only
`.segment` (END status OK) has `streams`, each trimmed by sample time to the
capture's window (`ppg_<emitter>`, `ppg_ambient`, `touch`, `accelerometer`,
`eda`). Which streams a capture has comes from its own records, never from
what else the sync holds. A stream keeps its values flat (`values`, `channels`
per sample, `sample(i)`), with `timesMicros` from the blocks' own headers.
`.incomplete` (no END yet, or an END dated before its START) is to be held,
never passed on. `issues` lists what the SDK's checks found on an OK capture:
gaps, lost blocks, a run restarting, a timestamp step at a block boundary
(`maxChainStepErrorMicros` per stream), optical streams whose times differ,
count and rate mismatches, short streams, a length off plan (a Manual segment
only when it runs long), an ambient the blocks lack, the unit's own loss
flags, LED-change events that disagree with the END, an event naming a stream
the capture lacks, or an EDA run with no usable scale.
State intervals are in time order, from each change point's effective start
(its time less its backdate), clamped so none overlaps the one before
(`startWasClamped`). Undated records are ignored, and one wrist is assembled at
a time: `fromPartner` (default `false`, the hub, which is all a sync returns
today) picks which. On a unit without the L2CAP pipe, a capture's PPG blocks
cannot be synced (see `sync`).

| Type | Fields |
|---|---|
| `EvaraCapture` | `id` (its start, UTC seconds), `start` (`EvaraCaptureStart`), `startDate`, `end` (`EvaraCaptureEnd?`), `endDate`, `outcome`, `channels`, `eda`, `tagRecord` (`EvaraCaptureTag?`), `tag`, `ppgEvents`, `streams`, `issues`, `profileName` (`NN_120`/`NN_300`), `durationSeconds`. `Codable`. |
| `EvaraCapture.Outcome` | `.segment` (OK: pass it on), `.dropped`, `.cancelled(status:)`, `.fault(status:)`, `.incomplete` (hold it), `.unknown(status:)` |
| `EvaraCaptureStream` | `name`, `sensor`, `channels`, `timesMicros`, `values`, `count`, `sample(_:)`, `valuesInG` (the accelerometer's, ÷ 1000), `nominalRateHz`, `unitMeasuredRateHz`, `measuredRateHz`, `maxChainStepErrorMicros` |
| `EvaraCaptureTag` | `tag`, `movingSections`, `sections`, `captureID`, `movingMask`, `isMoving(section:)`, `flags`, `movingMADMgX10` |
| `EvaraCoreInterval` | `state` (`.active`, `.sleep`, `.notWorn`), `start`, `end` (nil only for a SLEEP sent at onset), `thresholdVersion`, `isInsideSleep`, `continuesFromPreviousDay`, `continuesIntoNextDay` |
| `EvaraCoreBatch` | `kind` (`.reading`, `.sleepStarted`, `.sleepEnded`, `.nightReleased`), `captures`, `intervals`, `sessions`, `includesNight` |
| `EvaraCoreFeed` | `init(includesNotWorn:calendar:)`, `add(_:open:now:)`, `release(now:)`, `isHoldingNight`, `heldCaptureCount`. `Codable`. |
| `EvaraCaptureIssue` | `.gapBefore`, `.blockMissing`, `.runRestart`, `.chainStep`, `.channelTimesDiffer`, `.countMismatch`, `.streamShort`, `.rateMismatch`, `.durationOffPlan`, `.unitFlaggedLoss`, `.channelsMismatch`, `.ledChangesMismatch`, `.ledCodeEndMismatch`, `.eventStreamUnknown`, `.edaNoScale`, `.tagMissing` |
| `EvaraStateInterval` | `state`, `posture`, `start`, `end` (nil: still open), `thresholdVersion`, `change`, `startWasClamped` |
| `EvaraWaveformSession` | `start`, `end`, `record` (`EvaraSessionRecord`; a guided session's carries `programID` and `breathsPlayed`) |
| `EvaraManualRecording` | `id`, `start`, `end`, `stopReason`, `segmentIDs`, `pauses` (`start`, `reason`, `end`), `records`, `issues` (`EvaraRecordingIssue`: `.segmentMissing`, `.cutNotContiguous`, `.cutWithoutEnd`, `.cutGap`, `.cutRepeat`) |

`EvaraCaptureIssue`, `EvaraRecordingIssue` and `EvaraMonitorRecord` gain cases
as the firmware and its reference decoder grow: switch on them with a
`default`.

---

## 4. Capabilities: `EvaraWelcome`

| Property | Type | Meaning |
|---|---|---|
| `protocolVersion` | `UInt32` | The unit's protocol version. |
| `firmware` | `String` | Firmware version. |
| `pairID` | `Data` | Identifies the pair; empty until partnered. Stable until unpaired or factory reset, and the same again if the same two Waves pair again. |
| `unitID` | `UInt64?` | This wrist: the chip's factory ID, unchanged by resets, reflashes or a new phone. nil from firmware before unit IDs. |
| `partnerUnitID` | `UInt64?` | The other Wave's `unitID`; nil with no partner, or one not heard from yet. |
| `isHub` | `Bool` | This unit is the hub the phone talks to. |
| `isPartnerLinked` | `Bool` | The partner wrist is connected to it. |
| `partnerCanRelayFeedback` | `Bool` | `.partner` commands can be relayed. |
| `supportsPartnerTarget` | `Bool` | `.partner` is a valid target. |
| `supportsPairTarget` | `Bool` | A session may name `.pair` (both Waves). Read at connection. |
| `features` | `EvaraFeatures` | What this firmware implements: the command families `.sessions`, `.favourites`, `.sensors`, `.shipMode`, `.factoryReset`, `.powerOff`, `.monitor`, `.syncL2CAPDelimited`; and behaviours an app codes for: `.sessionEvents` (`.sessionChanged` reports every change this phone did not make, so no polling), `.syncCursor` (resume by cursor; clamped record times), `.helloAgain` (the link is kept across a relaunch), `.helloTime` (`helloClock`), `.helloTolerance` (a Hello within 5 s of the unit's clock leaves it alone, and a larger step during a capture is held until it ends; `EvaraTimeSet.action`), `.guidedSession` (`startGuidedSession`), `.localTime` (local time for the sleep window; the SDK sends it), `.monitorMVP9` (the unit runs the MVP-9 rules). |
| `waves` | `[EvaraWave]` | The waveforms this unit plays. Empty: no motor. |
| `hasStorage` | `Bool` | `false` when the unit reported no data store at connection. |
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
func supports(_ feature: EvaraFeatures) -> Bool
func supports(_ wave: EvaraWave) -> Bool
```

---

## 5. Values and events

| Type | Values |
|---|---|
| `EvaraTarget` | `.hub` (the unit the phone is connected to), `.partner` (relayed to the other wrist), `.pair` (both Waves; sessions only). `EvaraTarget.feedbackTargets` lists the two an LED or vibration command accepts. An open type, like `EvaraWave`. |
| `EvaraWave` | `.calm`, `.presleep1`, `.presleep2`, `.focus1`, `.focus2`, `.energize1`, `.energize2`. An open type: a waveform newer than the SDK has a `rawValue` and a generic `name`. |
| `EvaraWaveSetting` | `wave`, `speed` and `strength` (each `EvaraWaveSetting.steps`, 1–5) |
| `EvaraSessionState` | `isRunning`, `setting`, `target`, `durationSeconds`, `elapsedSeconds`, `capSeconds`, `source` (`.phone`, `.button`), `endReason` (`.duration`, `.stoppedByPhone`, `.stoppedByButton`, `.phoneLost`, `.partnerLost`, `.safetyCap`, `.lowBattery`, `.fault`, `.unknown(Int)`; nil while running, if none has ended, or if the unit went off or reset), `guided` (nil unless guided) |
| `EvaraGuidedProgram` | `programID`, `rounds`, `stages`, `leadMs`, `lengthMs`; `maxStages`, `maxWindows` |
| `EvaraGuidedStage` | `cycleMs`, `cycles`, `windows` |
| `EvaraGuidedWindow` | `startMs`, `lengthMs`, `pulses`, `speed` |
| `EvaraGuidedState` | `programID`, `windowNumber`, `breathNumber`, `firstInhaleDate`, `firstInhaleIn` |
| `EvaraFavourite` | `slot`, `setting` |
| `EvaraStorageLayout` | `capacityKB`, `blockBytes`, `streams`, `layoutID` |
| `EvaraStorageStream` | `stream`, `allocKB`, `fileSeconds`, `usedKB`, `files`, `isEmpty`, `oldestFileName`/`newestFileName`, `oldestFileDate`/`newestFileDate` (nil for an uptime name) |
| `EvaraStorageShare` | `stream`, `allocKB`, `fileSeconds`; `init(stream:allocKB:fileSeconds:)`, or `init(_:)` from a row read |
| `EvaraDataStream` | `.ppg`, `.accel`, `.temperature`, `.diagnostics`, `.gsr`, `.results`. An open type. |
| `EvaraSensorKind` | `.accel`, `.ppg`, `.gsr`, `.temperature`, `.battery`; in sample blocks also `.ppgStream2`, `.ppgStream3`, `.touch`. An open type. GSR is the firmware's name for the sensor whose capture stream is EDA. |
| `EvaraSensorMode` | `.off`, `.stream`, `.log`, `.streamAndLog`, `.unknown(Int)`; `EvaraSensorMode.requestable` lists the four an app can ask for |
| `EvaraSensorInfo` | `sensor`, `isPresent`, `channels`, `modes`, `ratesMilliHz`, `mode`, `rateMilliHz`, `supports(_:)` |
| `EvaraMonitorKey` | Every tunable, as a static member named after the firmware's key (`.enable`, `.captureDurationS`, `.ppgRateHz`, …); `name` gives the firmware's spelling. An open type: keys newer than the SDK keep their number. |
| `EvaraMonitorConfig` | `thresholdVersion`, `values` (by key) |
| `EvaraMonitorStatus` | `isEnabled`, `state`, `posture`, `stateSince`, `wornSince`, `isAsleep`, `isCaptureActive`, `captureID`, the cooldowns, capture counts, `isDataReady`, `sensors`, the Manual recording's state, the wear reading, and `localUTCOffsetMinutes` |
| `EvaraLocalTime` | `isKnown`, `utcOffsetMinutes`, `nextChange`, `nextUTCOffsetMinutes`, `source` (`.none`, `.hello`, `.setLocalTime`, `.scheduled`, `.restored`, `.unknown(Int)`) |
| `EvaraMonitorInfo` | The once-per-device facts: accelerometer range and resolution, the PPG front end's settings, LED wavelengths and currents, the EDA unit, and the rates and ranges the keys accept |
| `EvaraMonitorState` | `.resting`, `.minimalActivity`, `.active`, `.notWorn`, `.sleep`, `.awake` (`.monitorMVP9`), `.unknown(Int)` |
| `EvaraMonitorChange` | `reason` (`EvaraMonitorChangeReason`), `state`, `posture`, `since`, `isDataReady`, `captureID` |
| `EvaraMonitorConfigResult` | `applied`, `thresholdVersion` |
| `EvaraPosture` | `.unknown`, `.lying`, `.upright`, `.other(Int)` |
| `EvaraCaptureStreams`, `EvaraRecordingLEDs` | Option sets: `.ppg`, `.accel`, `.eda`; `.green`, `.red`, `.infrared`, `.touch` |
| `EvaraRecordingState` | `.off`, `.starting`, `.recording`, `.pausedNotWorn`, `.pausedFault`, `.unknown(Int)` |
| `EvaraTouchVerdict`, `EvaraTouchSource` | `.none`, `.skin`, `.off`; `.none`, `.channel`, `.infrared` (each with `.unknown(Int)`) |
| `EvaraCaptureProfile` | `.resting`, `.minimalActivity`, `.sleep`, `.test`, `.manual`, `.waking` (`.monitorMVP9`). An open type. |
| `EvaraMonitorChangeReason` | `.state`, `.captureFinished`, `.woke`, `.fellAsleep`, `.dataReady`, `.recording`, `.localTimeNeeded` (the SDK answers it), `.unknown(Int)` |
| `EvaraSampleBlock` | `sensor`, `flags` (`.gapBefore`, `.clockUnset`, `.firstOfRun`), `channels`, `seq`, `firstSampleMicros`, `spanMicros`, `samples`, `count`, `sampleMicros(_:)`, `sampleDate(_:)` |
| `EvaraDiagnostic` | `event` (`.boot`, `.clock`, `.store`, `.held`, `.erased`, `.captureLost`, `.blocksRefused`, `.blocksLost`, `.localTime`; open, with `name`), `flags`, `uptimeMs`, `a`, `b` |
| `EvaraTimeSet` | `deviceTime`, `previousTime` (nil if the unit did not know the time), `previousSource` (`.notSet`, `.phone`, `.restored`, `.unknown(Int)`), `uptime`, `action` (nil without `.helloTolerance`) |
| `EvaraTimeAction` | `.applied`, `.withinTolerance`, `.heldForCapture`, `.refusedBackwards`, `.notGiven`, `.unknown(Int)` |
| `EvaraLEDEffect` | `.on`, `.blink`, `.pulse`, `.sweep`. Timing is the firmware's, so every app feels the same. |
| `EvaraSyncKind` | `.processed` (records the unit derived), `.raw` (everything buffered, undecoded). An open type. |
| `EvaraRecord` | `seq`, `boot`, `timeMs`, `date`, `isTimeKnown`, `typeID`, `isFromPartner`, `isTimeClamped` (the unit's clock had stepped back, so the time is held at the record before: late, not true), `unitID`, `payload`, `id` (`unitID-boot-seq`, or `h-boot-seq` without a unit ID), `legacyID`. `Codable`. |
| `EvaraSyncResult` | `syncID`, `kind`, `records`, `frames`, `wasStopped`, `cursor`, `cursorLost` |
| `EvaraSyncBatch` | `records`, `cursor`, `cursorLost`, `isLast`, `wasStopped` |
| `EvaraSyncCursor` | Opaque (`data`), `Codable`, meaningful only to the unit that sent it |
| `EvaraHelloClock` | `timeSet`, `sentAt`, `offset`, `notAppliedBackwards` |
| `EvaraSimulatedUnit` | `name`, `unitID`, `clockOffset`, `batteryLevel`, `partnerBatteryLevel`, `records`, `latency`; `append(_:)`, `pressButton()` |
| `EvaraStatus` | `version`, `isHub`, `isPartnerLinked` |
| `EvaraConnectionFailure` | `.pairingInformationRemoved` (the unit forgot this phone: remove it in Settings › Bluetooth and pair again), `.other(String)`; `message` describes either |

`EvaraDeviceEvent`, from `device.events`:

| Event | Meaning |
|---|---|
| `.effectEnded(feedback:target:reason:)` | An LED effect or vibration ended. `reason`: `.duration`, `.patternDone`, `.safetyCap`, `.replaced`, `.partnerLost`, `.unknown(Int)` |
| `.partnerChanged(connected:feedbackCapable:)` | The partner wrist connected or disconnected. |
| `.sessionChanged(EvaraSessionState)` | The session changed for a reason other than this phone's request: a button, its duration, the cap, the battery, the partner. `device.session` follows a moment later; read the state carried by the event in the handler. Every such change is reported where `welcome.supports(.sessionEvents)`; on older firmware, poll `getSession`. |
| `.monitorChanged(EvaraMonitorChange)` | A nudge from monitoring: `reason` is `.state`, `.captureFinished`, `.woke`, `.fellAsleep`, `.dataReady` or `.recording`. Sync on `.dataReady`, after `.captureFinished`, at once on `.woke`, and on `.fellAsleep`. |
| `.sensorChanged(EvaraSensorInfo)` | A sensor changed by the unit's own decision. Not sent by today's firmware. |
| `.goodbye(EvaraGoodbyeReason)` | The unit is about to disconnect: `.powerOff`, `.lowBattery`, `.reboot`, `.bondRemoved`, `.shipMode`, `.factoryReset`, `.unknown(Int)`. After `.bondRemoved` or `.factoryReset` the SDK stops reconnecting to the device. |
| `.unrecognised` | An event newer than this SDK. |

---

## 6. Errors: `EvaraCommandError`

Shaped like `URLError`: a struct whose `code` is an open set, so a status a
newer firmware adds arrives as its own code rather than breaking a `switch`.

```swift
do {
    try await device.startSession(setting)
} catch EvaraCommandError.busy {             // matches the code, whatever it carries
    // try again shortly
} catch let error as EvaraCommandError {
    switch error.code {
    case .lowBattery: ...
    default: print(error.localizedDescription)   // always needed
    }
}
```

`error.code.rawValue` is stable, and is also the `NSError` code. Positive codes
are the unit's status numbers (one this SDK has no name for keeps its number;
the SDK raises a few itself, such as `.notReady`); negative codes are the SDK's
own. `error.code.name` is for logs.
Three fields carry detail: `backwards` (`.timeChangeErasesRecords`),
`monitorKey` (`.unsupportedMonitorKey`, `.invalidMonitorValue`) and `detail`
(`.writeFailed`).

| Code | Meaning |
|---|---|
| `.notConnected` | The device is not connected. |
| `.notReady` | Setup has not finished, or the unit's clock or store is not ready (a test capture needs the time set). |
| `.timeout` | The unit did not answer in time. |
| `.writeFailed` | Bluetooth refused the write; `detail` says why. |
| `.unexpectedResponse`, `.malformed` | The exchange was garbled. |
| `.unsupported` | This firmware does not have the command, or the value (a waveform, a target). |
| `.unsupportedByDevice` | This unit lacks the hardware (no LEDs, no motor). |
| `.invalidArgument` | A value was out of range, such as an LED group the unit does not have. |
| `.unsupportedPattern` | No such vibration pattern on this unit. |
| `.syncInProgress` | A sync is already running. |
| `.busy` | Something is under way on the unit (a reset waiting for the partner, a sensor monitoring owns). Try again shortly. |
| `.notRunning` | Nothing is running for the command to act on (`adjustSession` with no session). |
| `.lowBattery` | The unit will not start the motor on this battery. |
| `.staleState` | The unit's state moved since it was read; read it again. |
| `.confirmationRequired` | The unit needs a person to confirm a destructive command. Nothing changed. |
| `.unsupportedMonitorKey`, `.invalidMonitorValue` | `setMonitorConfig` refused `monitorKey` (nil: the label). Nothing was applied. |
| `.timeChangeErasesRecords` | `setTime` would move the clock back `backwards` seconds, erasing every record. Nothing changed. |
| `.noPartner`, `.partnerTimeout`, `.partnerUnsupported` | The other Wave is absent, silent or too old: a `.partner` command, a `.pair` session or a factory reset could not reach it. |
| `.noChannel`, `.mtuTooSmall` | Sync transport problems. |
| `.internalError` | The unit failed; its own log says why. |
| any other | A status newer than this SDK: `code.rawValue` is the unit's number. |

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

@MainActor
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

    func handle(_ event: EvaraDeviceEvent) {
        switch event {
        case .sessionChanged(let state): print("Session: \(state)")
        case .goodbye(let reason): print("Unit leaving: \(reason)")
        // Firmware adds events: an exhaustive switch over today's cases stops
        // compiling when this SDK learns a new one.
        default: break
        }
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
