import Foundation
import Observation
import OpenGymCore

/// The exercise catalogue, read from the engine once and kept for every screen that names an
/// exercise. Searches go to the engine and come back as ids into it.
@MainActor
@Observable
final class ExerciseCatalog {
    private(set) var all: [ExerciseBrief] = []
    private(set) var bodyParts: [String] = []
    private(set) var muscleNames: [String: String] = [:]
    @ObservationIgnored private var byId: [String: ExerciseBrief] = [:]
    @ObservationIgnored private let store: GymStore

    init(store: GymStore) {
        self.store = store
        reload()
        // Names come back from the engine in its language: read them again when it changes.
        NotificationCenter.default.addObserver(forName: GymStore.languageDidChange, object: store, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.reload() }
        }
    }

    /// Again after custom exercises change.
    func reload() {
        all = store.catalogue()
        byId = Dictionary(all.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        bodyParts = store.bodyParts()
        // Muscle slugs and catalogue words, translated (library.js labels).
        muscleNames = store.labels()
    }

    subscript(id: String) -> ExerciseBrief? { byId[id] }

    func name(_ id: String) -> String { byId[id]?.displayName ?? id }

    /// "Chest · Barbell": the target muscle (or body part) and the equipment, translated.
    func subtitle(_ e: ExerciseBrief) -> String {
        [e.tg ?? e.bp, e.eq].compactMap { $0 }.map(muscleName).joined(separator: " · ")
    }

    /// A muscle slug or a catalogue word (muscle, body part, equipment), translated and capitalised.
    func muscleName(_ key: String) -> String { (muscleNames[key] ?? key).capitalizedWords }
}
