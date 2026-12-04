import OpenGymCore
import SwiftUI

/// One row of the workout list: what the exercise is, how far along it is, and whether it is
/// the one up now.
struct UnitRow: View {
    let unit: [Int]
    let current: Bool
    @Environment(GymStore.self) private var store
    @Environment(ExerciseCatalog.self) private var catalog

    var body: some View {
        let entries = unit.compactMap { store.active?.entries[safe: $0] }
        let sets = entries.flatMap(\.sets)
        let done = sets.filter(\.isDone).count
        let finished = !sets.isEmpty && done == sets.count
        HStack(spacing: 12) {
            if let first = entries.first { ExerciseThumb(exerciseId: first.id, size: 52) }
            VStack(alignment: .leading, spacing: 3) {
                if entries.count > 1 { SupersetLabel() }
                ForEach(Array(entries.enumerated()), id: \.offset) { _, e in
                    Text(catalog.name(e.id)).font(.headline).lineLimit(2)
                }
                Text("\(done) / \(sets.count) sets").font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            if finished {
                Image(systemName: "checkmark.circle.fill").font(.title2).foregroundStyle(Color.accentColor)
                    .accessibilityLabel(Text("Done"))
            } else if current {
                Text("Now").font(.caption.weight(.semibold))
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background(Color.accentColor.opacity(0.15), in: .capsule)
                    .foregroundStyle(Color.accentColor)
            }
        }
        .padding(.vertical, 4)
    }
}

/// The exercise full screen: its demo as big as the clip allows, its sets, and Previous / Next to
/// move through the session without going back to the list.
struct ExerciseUnitView: View {
    @State var unit: Int
    @Environment(GymStore.self) private var store
    @Environment(WorkoutSession.self) private var session
    @Environment(TodayRouter.self) private var router

    var body: some View {
        if let a = store.active, let entries = a.units[safe: unit] {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if entries.count > 1 { SupersetLabel() }
                    ForEach(entries, id: \.self) { i in
                        ExerciseBlockView(entry: i, showDemo: true, compact: entries.count > 1)
                    }
                }
                .padding(.horizontal)
                .padding(.bottom, 24)
                .frame(maxWidth: 720)
                .frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(Text("\(unit + 1) of \(a.units.count)"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar(.hidden, for: .tabBar)
            .safeAreaInset(edge: .bottom) { bottomBar(count: a.units.count) }
            .onAppear { focus(entries) }
            .onChange(of: unit) { focus(store.active?.units[safe: unit] ?? []) }
        } else {
            // The exercise was removed: back to the list, by taking this screen (and only this
            // screen) off the path. A plain dismiss here could close whatever is on screen instead,
            // such as the summary after Finish.
            Color.clear.onAppear {
                if let i = router.path.lastIndex(of: .sessionUnit(unit)) { router.path.removeSubrange(i...) }
            }
        }
    }

    private func bottomBar(count: Int) -> some View {
        VStack(spacing: 8) {
            if session.rest != nil || session.hold != nil { TimerBar() }
            HStack {
                Button { withAnimation { unit -= 1 } } label: { Label("Previous", systemImage: "chevron.backward") }
                    .disabled(unit <= 0)
                    .accessibilityIdentifier("unit.previous")
                Spacer()
                Button { withAnimation { unit += 1 } } label: {
                    Label("Next", systemImage: "chevron.forward").labelStyle(TrailingIconLabelStyle())
                }
                .disabled(unit >= count - 1)
                .accessibilityIdentifier("unit.next")
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
        }
        .padding(.horizontal)
        .padding(.bottom, 6)
    }

    /// The exercise on screen is the session's current one, so rest timers and guided mode follow it.
    private func focus(_ entries: [Int]) {
        guard let first = entries.first, let a = store.active, !entries.contains(a.cur) else { return }
        store.setCurrent(first)
    }
}
