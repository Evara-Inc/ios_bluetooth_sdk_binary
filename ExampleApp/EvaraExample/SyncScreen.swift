import SwiftUI
import EvaraBluetoothSDK

/// Read the records the unit has stored, and only the new ones next time.
///
/// A sync never erases anything on the unit. Each batch carries the cursor to
/// resume from after it; the next sync passes it as `after`, and a unit that
/// `supports(.syncCursor)` sends exactly what came since. Older firmware gives
/// no cursor, so `since` goes too: it filters by time instead. A real app
/// stores each batch's records and cursor together, durably, keyed by
/// `device.unitID`; this screen keeps them in memory.
struct SyncScreen: View {
    @ObservedObject var device: EvaraDevice
    @State private var records: [EvaraRecord] = []
    @State private var ids = Set<String>()
    @State private var cursor: EvaraSyncCursor?
    @State private var syncing: Task<Void, Never>?
    @State private var message = ""

    var body: some View {
        List {
            Section {
                Group {
                    Button("Sync new records") { sync(fromTheStart: false) }
                    Button("Sync everything") { sync(fromTheStart: true) }
                }
                .disabled(syncing != nil)
                // Leaving the loop, or cancelling its task, stops the sync on the unit.
                Button("Stop", role: .destructive) { syncing?.cancel() }
                    .disabled(syncing == nil)
            } footer: {
                if !message.isEmpty { Text(message) }
            }

            Section(records.count > 50 ? "\(records.count) records · the newest 50" : "\(records.count) records") {
                ForEach(records.suffix(50).reversed(), id: \.id) { record in
                    VStack(alignment: .leading) {
                        Text(record.type.name)
                        // A record whose time the unit never knew has no date.
                        Text(record.date.map { $0.formatted(date: .abbreviated, time: .standard) } ?? "Time unknown")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
        }
        .navigationTitle("Sync")
        .onDisappear { syncing?.cancel() }
    }

    private func sync(fromTheStart: Bool) {
        guard syncing == nil else { return }
        if fromTheStart {
            // In memory this is harmless. With a durable store, keep the old
            // cursor until the new sync has delivered its first batch.
            records = []
            ids = []
            cursor = nil
        }
        let after = cursor
        // For firmware without cursors: the newest record less a minute, since
        // a clock corrected backwards can date new records just before it.
        let since = fromTheStart ? nil : records.compactMap(\.date).max()?.addingTimeInterval(-60)
        message = "Syncing…"
        syncing = Task { @MainActor in
            defer { syncing = nil }
            var received = 0
            do {
                for try await batch in device.syncBatches(.processed, after: after, since: since) {
                    // Records and the cursor after them, together: a sync that
                    // fails halfway loses nothing that arrived. De-duplicate on
                    // `id`: a resume by time, or one the unit could not honour
                    // (below), can repeat records.
                    let new = batch.records.filter { ids.insert($0.id).inserted }
                    records.append(contentsOf: new)
                    cursor = batch.cursor ?? cursor
                    received += new.count
                    message = "\(received) new records…"
                    if batch.isLast {
                        // wasStopped: the sync was ended before the unit had
                        // sent everything (here, by the SDK, not by Stop).
                        message = batch.wasStopped ? "Ended early after \(received) new records" : "\(received) new records"
                        // Its store was erased, or the cursor was another Wave's:
                        // it sent from its oldest record instead.
                        if batch.cursorLost { message += ". The unit could not resume from the last sync: records may be missing." }
                    }
                }
                // Cancelling ends the loop without a last batch.
                if Task.isCancelled { message = "Stopped after \(received) new records" }
            } catch {
                message = error.localizedDescription
            }
        }
    }
}
