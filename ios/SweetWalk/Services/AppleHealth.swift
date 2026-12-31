import SweetWalkCore
import Foundation
import HealthKit

/// The real Apple Health, and the only file that knows it. Which walks go in there, when and with what is decided in `SweetWalkCore.Health`, and this only does it.
/// What was measured is in Health already, saved there by the phone or the watch. Those very samples are put with the walk, and nothing new is ever made of them, so no day's total goes up.
/// How much it was is only looked at for whoever has turned that on, in `sums`, and nothing about any of this is written down or sent.
struct AppleHealth: Health {
    /// It takes the right that a copy is signed with, the same way as signing in with Apple, and a device with Health on it.
    static var mine: AppleHealth? { here(isSigned: AppleSignIn.isHere, hasHealth: HKHealthStore.isHealthDataAvailable()) }
    static func here(isSigned: Bool, hasHealth: Bool) -> AppleHealth? { isSigned && hasHealth ? AppleHealth() : nil }
    /// All that iOS is asked for. Putting a sample with a walk takes the same right as saving one.
    static var reads: Set<HKQuantityType> { Set(Measure.allCases.map(\.type)) }
    static var shares: Set<HKSampleType> { Set(reads.map { $0 as HKSampleType } + [HKObjectType.workoutType()]) }
    private let store = HKHealthStore()

    func leave() async -> Lets.Leave {
        await Errand.ask { [store] in switch store.authorizationStatus(for: .workoutType()) { case .sharingAuthorized: .yes; case .sharingDenied: .no; default: .unasked } }
    }
    func ask() async { try? await store.requestAuthorization(toShare: Self.shares, read: Self.reads) }

    func ask(toRead what: Set<Measure>) async { try? await store.requestAuthorization(toShare: [], read: Set(what.map(\.type))) }

    /// Asking for a kind that nobody has been asked about fails for all of them, so it's only ever for those that are needed.
    func measured(_ what: [Measure], on walk: Workout) async -> [Measured]? {
        let then = HKQuery.predicateForSamples(withStart: walk.from, end: walk.to)
        return try? await samples(what, then).map { sample in
            Measured(id: sample.uuid, Measure.allCases.first { $0.type == sample.quantityType }!, by: sample.sourceRevision.source.bundleIdentifier, from: sample.startDate, to: sample.endDate, isTyped: sample.metadata?[HKMetadataKeyWasUserEntered] as? Bool == true)
        }
    }
    private func samples(_ what: [Measure], _ which: NSPredicate) async throws -> [HKQuantitySample] {
        try await HKSampleQueryDescriptor(predicates: what.map { .quantitySample(type: $0.type, predicate: which) }, sortDescriptors: [SortDescriptor(\.startDate)]).result(for: store)
    }

    /// The one place that looks at how much something was.
    func sums(of these: [Measured]) async -> [Measure: Double]? {
        let what = Measure.allCases.filter { m in these.contains { $0.what == m } }
        guard let all = try? await samples(what, HKQuery.predicateForObjects(with: Set(these.map(\.id)))) else { return nil }
        return all.reduce(into: [:]) { sums, sample in if let m = what.first(where: { $0.type == sample.quantityType }) { sums[m, default: 0] += sample.quantity.doubleValue(for: m.unit) } }
    }

    func put(_ walk: Workout, with these: [Measured]) async -> Bool {
        // Somebody can allow the walk and not everything that goes with it.
        let allowed = await Errand.ask { [store] in walk.measures.filter { store.authorizationStatus(for: $0.type) == .sharingAuthorized } }, ids = Set(these.filter { allowed.contains($0.what) }.map(\.id))
        guard let samples = ids.isEmpty ? [] : try? await samples(allowed, HKQuery.predicateForObjects(with: ids)) else { return false }
        if !samples.isEmpty, await build(walk, samples) { return true }
        return await build(walk, [])
    }
    /// A workout that's over already. Health knows it by the walk's own number, and a second one with that number takes the place of the first.
    private func build(_ walk: Workout, _ samples: [HKQuantitySample]) async -> Bool {
        let kind = HKWorkoutConfiguration(); kind.locationType = .outdoor
        kind.activityType = switch walk.way { case .foot: .walking; case .run: .running; case .bike: .cycling }
        let builder = HKWorkoutBuilder(healthStore: store, configuration: kind, device: .local())
        do {
            try await builder.beginCollection(at: walk.from)
            try await builder.addMetadata([HKMetadataKeySyncIdentifier: walk.id.uuidString, HKMetadataKeySyncVersion: Int(Date.now.timeIntervalSince1970)])
            if !samples.isEmpty { try await builder.addSamples(samples) }
            try await builder.endCollection(at: walk.to)
            // With the phone locked there's nothing to show for it, and it's in there all the same.
            _ = try await builder.finishWorkout(); return true
        } catch { builder.discardWorkout(); return false }
    }
}
extension Measure {
    var unit: HKUnit { switch self { case .steps: .count(); case .distance: .meter(); case .energy: .kilocalorie() } }
    var type: HKQuantityType { switch self { case .steps: HKQuantityType(.stepCount); case .distance: HKQuantityType(.distanceWalkingRunning); case .energy: HKQuantityType(.activeEnergyBurned) } }
}
