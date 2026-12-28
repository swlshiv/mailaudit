// Armed-ask lapse for the native Reset and Restore (ruling
// armed-reset-takes-the-row). The web's shared `arm` helper in src/app.jsx disarms an armed ask after
// 4000 ms. Arming anything disarms the rest, there is one timer, and a lapse only disarms: it touches
// no ledger, no milestone and no error. VersionsModel takes its sleep the way SyncClient and PressGate
// do, and arming calls sleep(4000).
//
// Red on a6c69d49 (the native parity audit merge): VersionsModel has no timer, so an armed Reset or Restore stays armed until Cancel
// or a second press. The fake sleep is SleepGate (StubURLProtocol.swift): it records each delay and
// returns when the test calls release(). Waits poll the main actor for a capped number of turns and
// never sleep, so the 4 s lapse costs no real time. Fake fixtures only.

import Foundation
import Testing
@testable import ManifestKit

@MainActor
@Suite(.serialized)
struct VersionsAskLapseTests {
    typealias Box = VersionSandbox

    /// The web's lapse, in milliseconds.
    static let lapseMs = 4000
    /// The most main-actor turns a wait takes before it gives up. A wait that holds stops at once.
    static let turnCap = 100_000

    // MARK: the rig

    /// A ledger open in a store, a version store beside it, and a model whose sleep is `gate`.
    private func rig(_ box: Box, _ gate: SleepGate, ledger doc: [String: Any]? = nil)
        throws -> (model: VersionsModel, store: LedgerStore, versions: VersionStore)
    {
        let (store, vs) = try box.open(doc)
        let model = VersionsModel(store: store, versions: vs, sleep: { ms in await gate.sleep(ms) })
        return (model, store, vs)
    }

    /// A saved version of one card. A Restore that ran would change the ledger, so a stray one shows.
    private func oneCardVersion(_ vs: VersionStore) throws -> VersionRecord {
        var doc = try Box.ledger(received: [Box.keyC: 1])
        doc["items"] = try Array(Box.fixtureItems().prefix(1))
        return try vs.put(try Box.bytes(doc), label: "before import", lines: 1, checked: 1)
    }

    /// Waits on the main actor until `holds`. Each turn lets queued work run, and a timer's body hops
    /// back to the main actor, so a lapse shows here. Gives up after `turnCap` turns.
    private func reached(_ holds: () -> Bool) async -> Bool {
        for _ in 0..<Self.turnCap {
            if holds() { return true }
            await Task.yield()
        }
        return holds()
    }

    /// Lets queued work run for a fixed count of turns, before a check that expects nothing to change.
    /// It sees a clear that happens promptly. A timer that never runs is not seen here.
    private func settle() async {
        for _ in 0..<10_000 { await Task.yield() }
    }

    /// Returns every sleep the test still holds, so no continuation is left waiting at the end.
    private func releaseAll(_ gate: SleepGate) {
        for _ in gate.delays { gate.release() }
    }

    // MARK: the lapse

    /// A model built with a longer lapse arms for that long: the UI tests launch the app with `-ManifestUITestAskLapseMs`
    /// so an armed Reset does not lapse under a slow runner's reads, and every other model keeps the web's 4000 ms.
    @Test func aModelBuiltWithALongerLapseArmsForThatLong() async throws {
        let box = try Box()
        defer { box.cleanup() }
        let gate = SleepGate()
        defer { releaseAll(gate) }
        let (store, vs) = try box.open(try Box.ledger())
        let model = VersionsModel(store: store, versions: vs, lapseMs: 30_000, sleep: { ms in await gate.sleep(ms) })

        model.pressReset()

        let armed = await reached { gate.delays == [30_000] }
        #expect(armed, "the timer sleeps the length the model was built with")
        #expect(model.ask != nil, "the Reset ask is armed")
    }


    /// A Reset armed on the full ledger, and on an empty one, lapses after 4000 ms and clears nothing.
    @Test(arguments: [false, true]) func anArmedResetLapsesAndClearsNothing(emptied: Bool) async throws {
        let box = try Box()
        defer { box.cleanup() }
        let gate = SleepGate()
        defer { releaseAll(gate) }
        var doc = try Box.ledger()
        if emptied { doc["items"] = [Any]() }
        let (model, store, vs) = try rig(box, gate, ledger: doc)
        let before = Box.canon(store.snapshot())
        let gen = store.generation
        let cards = emptied ? 0 : Box.cards

        model.pressReset()

        let armed = await reached { gate.delays == [Self.lapseMs] }
        try #require(armed, "arming Reset did not schedule its 4000 ms lapse")
        #expect(model.ask == .reset(cards: cards), "the first press did not arm Reset")
        gate.release()
        let lapsed = await reached { model.ask == nil }
        #expect(lapsed, "the armed Reset did not lapse when its 4000 ms sleep returned")
        #expect(Box.canon(store.snapshot()) == before, "a lapse changed the ledger")
        #expect(store.generation == gen, "a lapse bumped the ledger generation")
        let versions = try vs.list()
        #expect(versions.isEmpty, "a lapse took a milestone")
        #expect(model.error == nil, "a lapse set an error")
    }

    /// A Restore armed on a saved version lapses after 4000 ms and replaces nothing.
    @Test func anArmedRestoreLapsesAndReplacesNothing() async throws {
        let box = try Box()
        defer { box.cleanup() }
        let gate = SleepGate()
        defer { releaseAll(gate) }
        let (model, store, vs) = try rig(box, gate)
        let version = try oneCardVersion(vs)
        let before = Box.canon(store.snapshot())
        let gen = store.generation

        model.pressRestore(version.id)

        let armed = await reached { gate.delays == [Self.lapseMs] }
        try #require(armed, "arming Restore did not schedule its 4000 ms lapse")
        #expect(model.ask == .restore(id: version.id, cards: Box.cards), "the first press did not arm Restore")
        gate.release()
        let lapsed = await reached { model.ask == nil }
        #expect(lapsed, "the armed Restore did not lapse when its 4000 ms sleep returned")
        #expect(Box.canon(store.snapshot()) == before, "a lapse replaced the ledger")
        #expect(store.generation == gen, "a lapse bumped the ledger generation")
        let versions = try vs.list()
        #expect(versions.map(\.id) == [version.id], "a lapse took a milestone or dropped the version")
        #expect(model.error == nil, "a lapse set an error")
    }

    /// The press after a lapse arms Reset again. It schedules a new lapse and performs nothing.
    @Test func aPressAfterALapseArmsAgainAndPerformsNothing() async throws {
        let box = try Box()
        defer { box.cleanup() }
        let gate = SleepGate()
        defer { releaseAll(gate) }
        let (model, store, vs) = try rig(box, gate)
        let before = Box.canon(store.snapshot())

        model.pressReset()
        let armed = await reached { gate.delays == [Self.lapseMs] }
        try #require(armed, "arming Reset did not schedule its 4000 ms lapse")
        gate.release()
        let lapsed = await reached { model.ask == nil }
        try #require(lapsed, "the armed Reset did not lapse when its 4000 ms sleep returned")

        model.pressReset()
        let rearmed = await reached { gate.delays == [Self.lapseMs, Self.lapseMs] }
        try #require(rearmed, "the press after a lapse scheduled no 4000 ms lapse, so it did not arm")
        #expect(model.ask == .reset(cards: Box.cards), "the press after a lapse did not arm Reset")
        #expect(store.items().count == Box.lines, "the press after a lapse cleared the ledger")
        #expect(Box.canon(store.snapshot()) == before, "the press after a lapse changed the ledger")
        let versions = try vs.list()
        #expect(versions.isEmpty, "the press after a lapse took a milestone")
    }

    // MARK: a stale timer never clears a newer ask

    /// A Restore armed after a Reset. The Reset's timer comes back late and must not clear the Restore.
    @Test func aStaleResetTimerNeverClearsANewerRestoreAsk() async throws {
        let box = try Box()
        defer { box.cleanup() }
        let gate = SleepGate()
        defer { releaseAll(gate) }
        let (model, _, vs) = try rig(box, gate)
        let version = try oneCardVersion(vs)

        model.pressReset()
        let first = await reached { gate.delays == [Self.lapseMs] }
        try #require(first, "arming Reset did not schedule its 4000 ms lapse")
        model.pressRestore(version.id)
        let second = await reached { gate.delays == [Self.lapseMs, Self.lapseMs] }
        try #require(second, "arming Restore did not schedule its own 4000 ms lapse")

        gate.release()  // the Reset's timer, now stale
        await settle()
        #expect(model.ask == .restore(id: version.id, cards: Box.cards),
                "the Reset's stale timer cleared the Restore ask that was armed after it")

        gate.release()  // the Restore's own timer
        let lapsed = await reached { model.ask == nil }
        #expect(lapsed, "the Restore's own 4000 ms lapse did not clear its ask")
    }

    /// Reset, Cancel, then Reset again. The first Reset's timer comes back late and must not clear the second.
    @Test func aStaleResetTimerAfterACancelNeverClearsTheNewReset() async throws {
        let box = try Box()
        defer { box.cleanup() }
        let gate = SleepGate()
        defer { releaseAll(gate) }
        let (model, _, _) = try rig(box, gate)

        model.pressReset()
        let first = await reached { gate.delays == [Self.lapseMs] }
        try #require(first, "arming Reset did not schedule its 4000 ms lapse")
        model.cancelAsk()
        model.pressReset()
        let second = await reached { gate.delays == [Self.lapseMs, Self.lapseMs] }
        try #require(second, "re-arming Reset after a Cancel did not schedule a 4000 ms lapse")
        #expect(model.ask == .reset(cards: Box.cards), "the re-armed Reset is not armed")

        gate.release()  // the first Reset's timer, after its Cancel
        await settle()
        #expect(model.ask == .reset(cards: Box.cards),
                "the cancelled Reset's stale timer cleared the Reset armed after the Cancel")

        gate.release()  // the re-armed Reset's own timer
        let lapsed = await reached { model.ask == nil }
        #expect(lapsed, "the re-armed Reset's own 4000 ms lapse did not clear its ask")
    }

    /// Reset, confirm, then Reset again. The confirmed Reset's timer comes back late and must not clear the new arm.
    @Test func aStaleResetTimerAfterAConfirmNeverClearsANewArm() async throws {
        let box = try Box()
        defer { box.cleanup() }
        let gate = SleepGate()
        defer { releaseAll(gate) }
        let (model, store, vs) = try rig(box, gate)

        model.pressReset()
        let first = await reached { gate.delays == [Self.lapseMs] }
        try #require(first, "arming Reset did not schedule its 4000 ms lapse")
        model.pressReset()  // the confirm: performs the Reset
        #expect(model.ask == nil, "the confirm did not spend the ask")
        #expect(store.items().isEmpty, "the confirm did not clear the ledger")
        #expect(try vs.list().count == 1, "the confirm did not take its milestone")

        model.pressReset()  // a new arm, on the emptied ledger
        let second = await reached { gate.delays == [Self.lapseMs, Self.lapseMs] }
        try #require(second, "arming Reset after the confirm did not schedule a 4000 ms lapse")
        #expect(model.ask == .reset(cards: 0), "the Reset after the confirm is not armed")

        gate.release()  // the confirmed Reset's timer, now stale
        await settle()
        #expect(model.ask == .reset(cards: 0), "the confirmed Reset's stale timer cleared the new arm")

        gate.release()  // the new arm's own timer
        let lapsed = await reached { model.ask == nil }
        #expect(lapsed, "the new arm's own 4000 ms lapse did not clear its ask")
    }

    // MARK: a lapse clears only the ask

    /// A failed Restore leaves its error in its row. A later Reset lapses and the error stays.
    @Test func aLapseDoesNotClearAnErrorFromAnEarlierPress() async throws {
        let box = try Box()
        defer { box.cleanup() }
        let gate = SleepGate()
        defer { releaseAll(gate) }
        let (model, _, vs) = try rig(box, gate)
        let damaged = try vs.put(Data("not a ledger".utf8), label: "before import")
        let expected = RowError(site: .version(damaged.id), message: VersionNotice.corrupt)

        model.pressRestore(damaged.id)
        let armed = await reached { gate.delays == [Self.lapseMs] }
        try #require(armed, "arming Restore did not schedule its 4000 ms lapse")
        model.pressRestore(damaged.id)  // performs: the version is not a ledger, so it fails
        #expect(model.error == expected, "the corrupt Restore did not set its error in its row")

        gate.release()  // the Restore's timer, after the press that performed it
        await settle()
        model.pressReset()
        let rearmed = await reached { gate.delays == [Self.lapseMs, Self.lapseMs] }
        try #require(rearmed, "arming Reset did not schedule its 4000 ms lapse")
        gate.release()
        let lapsed = await reached { model.ask == nil }
        #expect(lapsed, "the armed Reset did not lapse")
        #expect(model.error == expected, "the lapse cleared the error from the earlier press")
    }

    // MARK: green control

    /// Green on a6c69d49 and after the fix: a first press arms, and a second press performs. The sleep
    /// is wired in, so the new parameter is in use, and nothing here waits for a lapse.
    @Test func aFirstPressArmsAndASecondPressStillPerforms() async throws {
        let box = try Box()
        defer { box.cleanup() }
        let gate = SleepGate()
        defer { releaseAll(gate) }
        let (model, store, vs) = try rig(box, gate)
        let before = Box.canon(store.snapshot())

        model.pressReset()
        #expect(model.ask == .reset(cards: Box.cards), "the first press did not arm Reset")
        #expect(Box.canon(store.snapshot()) == before, "the arm changed the ledger")

        model.pressReset()
        #expect(model.ask == nil, "the second press did not spend the ask")
        #expect(store.items().isEmpty, "the second press did not clear the ledger")
        let versions = try vs.list()
        #expect(versions.count == 1, "the second press did not take its milestone")
        #expect(model.error == nil, "the second press set an error")
    }
}
