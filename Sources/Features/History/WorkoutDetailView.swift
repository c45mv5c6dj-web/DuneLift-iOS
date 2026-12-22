import SwiftUI

struct WorkoutDetailView: View {
    let id: UUID
    @Environment(\.dismiss) private var dismiss
    @Environment(SessionController.self) private var session
    @Environment(TrainingIndex.self) private var index
    @Environment(AppSettings.self) private var settings
    @State private var editing: EditTarget?
    @State private var confirmDelete = false
    @State private var confirmCopy = false

    private struct EditTarget: Identifiable { let workout: Workout; var id: UUID { workout.uid } }

    var body: some View {
        let record = index.snapshot.byID[id]
        ScrollView {
            if let r = record { content(r) }
        }
        .duneScreen()
        .navigationTitle(record?.name ?? "Тренировка")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button { if let w = session.workout(id) { editing = EditTarget(workout: w) } } label: { Label("Изменить", systemImage: "pencil") }
                    Button { confirmCopy = true } label: { Label("Дублировать", systemImage: "plus.square.on.square") }
                    if let r = record {
                        Button { session.saveTemplate(from: r, name: r.name) } label: { Label("Сохранить как шаблон", systemImage: "square.stack") }
                    }
                    Button(role: .destructive) { confirmDelete = true } label: { Label("Удалить", systemImage: "trash") }
                } label: { Image(systemName: "ellipsis.circle") }
                .accessibilityLabel("Действия")
            }
        }
        .duneCover(item: $editing) { target in
            ActiveWorkoutView(workout: target.workout, mode: .edit) {
                editing = nil
                Task { await session.finishEditing(target.workout) }
            }
        }
        .confirmationDialog("Удалить тренировку?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Удалить", role: .destructive) {
                dismiss()
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(400))
                    await session.deleteWorkout(id)
                }
            }
        } message: { Text("Рекорды и графики пересчитаются без неё.") }
        .confirmationDialog("Дублировать тренировку?", isPresented: $confirmCopy, titleVisibility: .visible) {
            Button("Начать сейчас с теми же упражнениями") { if let r = record { session.start(repeating: r) } }
            Button("Скопировать запись на сегодня") { Task { await session.duplicateWorkout(id) } }
        }
    }

    private func content(_ r: SessionRecord) -> some View {
        let unit = settings.unit
        return LazyVStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 14) {
                Text("\(Fmt.fullDay(r.date)), \(Fmt.time(r.date))").font(.serif(.headline)).foregroundStyle(Theme.textPrimary)
                HStack(alignment: .top, spacing: 12) {
                    Metric(title: "Тоннаж", value: Fmt.tonnage(r.tonnage, unit))
                    Metric(title: "Подходы", value: "\(r.workingSets)")
                    Metric(title: "Время", value: Fmt.duration(r.duration))
                }
                if !r.notes.isEmpty { Text(r.notes).font(.subheadline).foregroundStyle(Theme.textSecondary) }
            }
            .duneCard()
            ForEach(r.exercises) { e in
                VStack(alignment: .leading, spacing: 10) {
                    NavigationLink(value: ExerciseRoute(id: e.exerciseID)) {
                        CardHeader(title: e.name) { Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Theme.textTertiary) }
                    }
                    .buttonStyle(DuneRowButton())
                    VStack(spacing: 8) {
                        ForEach(Array(e.sets.enumerated()), id: \.element.id) { i, s in setLine(s, in: e, at: i, unit: unit) }
                    }
                }
                .duneCard()
            }
            ShareCardButton(title: "Поделиться картинкой", key: r,
                            card: WorkoutShareCard(summary: SessionSummary(record: r, previous: nil, prs: index.snapshot.prs.filter { $0.sessionID == r.id }), unit: unit))
                .buttonStyle(DuneSecondaryButton())
        }
        .padding(Theme.gutter)
    }

    private func setLine(_ s: SetRecord, in e: ExerciseRecord, at i: Int, unit: WeightUnit) -> some View {
        let ordinal = e.sets.prefix(i + 1).filter { $0.kind.isWorking }.count
        return HStack(spacing: 12) {
            Text(s.kind == .normal ? "\(ordinal)" : s.kind.letter)
                .font(.footnote.weight(.bold)).foregroundStyle(s.kind.color)
                .frame(width: 28, height: 26)
                .background(Theme.bgSecondary, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .accessibilityLabel(s.kind.title)
            Text(e.tracking == .timed ? "\(s.reps) с" : (s.weight > 0 ? "\(Fmt.weightU(s.weight, unit)) × \(s.reps)" : "\(s.reps) повт"))
                .font(.body.weight(.medium)).foregroundStyle(Theme.textPrimary)
            if let rpe = s.rpe, settings.data.effort != .off {
                Text("\(settings.data.effort.title) \(settings.data.effort.label(rpe))").font(.footnote).foregroundStyle(Theme.textSecondary)
            }
            Spacer(minLength: 0)
            if let kinds = index.snapshot.setPRs[s.id] { PRBadge(kinds: kinds) }
        }
        .monospacedDigit()
    }
}
