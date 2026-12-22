import SwiftUI
import SwiftData

enum WorkoutsSection: Hashable { case programs, templates, exercises }

struct WorkoutsHubView: View {
    @Environment(Router.self) private var router
    @Environment(SessionController.self) private var session
    @State private var editingProgram: ProgramDraft?
    @State private var editingTemplate: DayDraft?
    @State private var editingExercise: ExerciseDraft?

    var body: some View {
        @Bindable var router = router
        NavigationStack {
            VStack(spacing: 0) {
                DuneSegments(items: [(.programs, "Программы"), (.templates, "Шаблоны"), (.exercises, "Упражнения")], selection: $router.workouts)
                    .padding(.horizontal, Theme.gutter)
                    .padding(.vertical, 8)
                switch router.workouts {
                case .programs: ProgramsList(editing: $editingProgram)
                case .templates: TemplatesList(editing: $editingTemplate)
                case .exercises: ExerciseLibrary()
                }
            }
            .duneScreen()
            .navigationTitle("Тренировки")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(action: create) { Image(systemName: "plus") }.accessibilityLabel(createLabel)
                }
            }
            .navigationDestination(for: ExerciseRoute.self) { ExerciseDetailView(id: $0.id) }
            .navigationDestination(for: UUID.self) { WorkoutDetailView(id: $0) }
            .duneSheet(item: $editingProgram) { ProgramEditorView(draft: $0) }
            .duneSheet(item: $editingTemplate) { TemplateEditorSheet(draft: $0) }
            .duneSheet(item: $editingExercise) { ExerciseEditorView(draft: $0) { _ in } }
        }
    }

    private var createLabel: String {
        switch router.workouts {
        case .programs: return "Новая программа"
        case .templates: return "Новый шаблон"
        case .exercises: return "Новое упражнение"
        }
    }

    private func create() {
        switch router.workouts {
        case .programs: editingProgram = ProgramDraft()
        case .templates: editingTemplate = DayDraft(name: "Новый шаблон")
        case .exercises: editingExercise = ExerciseDraft()
        }
    }
}

// MARK: - Программы

private struct ProgramsList: View {
    @Binding var editing: ProgramDraft?
    @Query(sort: \Program.order) private var programs: [Program]
    @Environment(SessionController.self) private var session
    @State private var deleting: Program?

    init(editing: Binding<ProgramDraft?>) { _editing = editing }

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 14) {
                if programs.isEmpty {
                    EmptyState(kind: .workouts, title: "Программ нет", message: "Соберите свою: дни, упражнения, подходы и отдых.")
                }
                ForEach(programs, id: \.uid) { p in
                    ProgramCard(program: p, onActivate: { activate(p) }, onEdit: { editing = ProgramDraft(p) },
                                onDuplicate: { duplicate(p) }, onDelete: { deleting = p })
                }
            }
            .padding(.horizontal, Theme.gutter)
            .padding(.vertical, 8)
        }
        .confirmationDialog("Удалить программу «\(deleting?.name ?? "")»?", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }), titleVisibility: .visible) {
            Button("Удалить", role: .destructive) {
                if let p = deleting { session.context.delete(p); session.save() }
                deleting = nil
            }
        } message: { Text("Записанные тренировки останутся в истории.") }
    }

    private func activate(_ p: Program) {
        for x in programs { x.isActive = x.uid == p.uid && !p.isActive }
        session.save()
    }

    private func duplicate(_ p: Program) {
        var d = ProgramDraft(p).copyWithNewIDs()
        d.name = p.name + " (копия)"
        d.save(session.context, order: (programs.map(\.order).max() ?? 0) + 1)
        session.save()
    }
}

private struct ProgramCard: View {
    let program: Program
    let onActivate: () -> Void
    let onEdit: () -> Void
    let onDuplicate: () -> Void
    let onDelete: () -> Void
    @Environment(SessionController.self) private var session
    @Environment(\.duneAccent) private var accent

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(program.name).font(.serif(.title3)).foregroundStyle(Theme.textPrimary)
                    if !program.detail.isEmpty { Text(program.detail).font(.footnote).foregroundStyle(Theme.textSecondary) }
                }
                Spacer(minLength: 8)
                Menu {
                    Button(action: onEdit) { Label("Изменить", systemImage: "pencil") }
                    Button(action: onDuplicate) { Label("Дублировать", systemImage: "plus.square.on.square") }
                    Button(role: .destructive, action: onDelete) { Label("Удалить", systemImage: "trash") }
                } label: { MenuDots() }.duneMenu()
            }
            VStack(spacing: 0) {
                ForEach(program.orderedDays, id: \.uid) { d in
                    NavigationLink { DayDetailView(day: d) } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(d.name).font(.subheadline.weight(.medium)).foregroundStyle(Theme.textPrimary)
                                Text(Fmt.count(d.items.count, "упражнение", "упражнения", "упражнений")).font(.caption).foregroundStyle(Theme.textSecondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Theme.textTertiary)
                        }
                        .padding(.vertical, 10)
                    }
                    .buttonStyle(DuneRowButton())
                    if d.uid != program.orderedDays.last?.uid { Hairline() }
                }
            }
            Button(action: onActivate) {
                Label(program.isActive ? "Активная программа" : "Сделать активной", systemImage: program.isActive ? "checkmark.circle.fill" : "circle")
            }
            .buttonStyle(DuneSecondaryButton(compact: true, tint: program.isActive ? accent : Theme.textPrimary))
        }
        .duneCard()
    }
}

struct MenuDots: View {
    var body: some View {
        Image(systemName: "ellipsis")
            .font(.body.weight(.medium))
            .foregroundStyle(Theme.textSecondary)
            .frame(width: 36, height: 24)
            .contentShape(Rectangle().inset(by: -10))
            .accessibilityLabel("Действия")
    }
}

struct DayDetailView: View {
    let day: ProgramDay
    @Environment(SessionController.self) private var session
    @State private var editing: DayDraft?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                MusclePreview(day: day)
                LazyVStack(spacing: 0) {
                    ForEach(day.orderedItems, id: \.uid) { item in
                        NavigationLink(value: ExerciseRoute(id: item.exerciseID)) { TemplateItemRow(item: item) }
                            .buttonStyle(DuneRowButton())
                        if item.uid != day.orderedItems.last?.uid { Hairline() }
                    }
                }
                .duneCard()
            }
            .padding(Theme.gutter)
        }
        .duneScreen()
        .safeAreaInset(edge: .bottom) {
            Button { session.start(day: day) } label: {
                Label(session.active == nil ? "Начать тренировку" : "Вернуться к текущей", systemImage: "play.fill")
            }
            .buttonStyle(DunePrimaryButton())
            .padding(.horizontal, Theme.gutter)
            .padding(.vertical, 10)
            .background(Theme.bgPrimary)
        }
        .navigationTitle(day.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Изменить") { editing = DayDraft(day) } } }
        .duneSheet(item: $editing) { TemplateEditorSheet(draft: $0) }
    }
}

private struct MusclePreview: View {
    let day: ProgramDay
    @Environment(SessionController.self) private var session
    var body: some View {
        let load = compute()
        HStack(spacing: 20) {
            MuscleMapIllustration(side: .front, load: load).frame(height: 170)
            MuscleMapIllustration(side: .back, load: load).frame(height: 170)
            VStack(alignment: .leading, spacing: 6) {
                ForEach(load.sorted { $0.value > $1.value }.prefix(5), id: \.key) { m, _ in
                    Text(m.title).font(.footnote).foregroundStyle(Theme.textSecondary)
                }
            }
            Spacer(minLength: 0)
        }
        .duneCard()
    }
    private func compute() -> [Muscle: Double] {
        var out: [Muscle: Double] = [:]
        for i in day.items {
            guard let e = session.exercise(i.exerciseID) else { continue }
            out[e.primary, default: 0] += Double(i.sets)
            for m in e.secondary { out[m, default: 0] += Double(i.sets) * 0.4 }
        }
        let top = max(1, out.values.max() ?? 1)
        return out.mapValues { $0 / top }
    }
}

struct TemplateItemRow: View {
    let item: TemplateItem
    @Environment(SessionController.self) private var session
    var body: some View {
        let e = session.exercise(item.exerciseID)
        HStack(spacing: 12) {
            Capsule().fill(e?.primary.group.color ?? Theme.borderSubtle).frame(width: 4, height: 34)
            VStack(alignment: .leading, spacing: 2) {
                Text(e?.name ?? "Удалённое упражнение").font(.subheadline.weight(.medium)).foregroundStyle(Theme.textPrimary)
                Text("\(item.sets) × \(item.reps)\(e?.tracking == .timed ? " с" : "") · отдых \(Fmt.clock(item.restSeconds))")
                    .font(.caption).monospacedDigit().foregroundStyle(Theme.textSecondary)
            }
            Spacer()
            if item.supersetGroup > 0 { SupersetTag(group: item.supersetGroup) }
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Theme.textTertiary)
        }
        .padding(.vertical, 10)
    }
}

struct SupersetTag: View {
    let group: Int
    var body: some View {
        Text("Суперсет " + (UnicodeScalar(UInt32(64 + min(max(group, 1), 26))).map { String(Character($0)) } ?? ""))
            .font(.caption2.weight(.semibold))
            .foregroundStyle(Theme.series[2])
            .padding(.horizontal, 8).padding(.vertical, 3)
            .background(Theme.series[2].opacity(0.16), in: Capsule())
    }
}

// MARK: - Шаблоны

private struct TemplatesList: View {
    @Binding var editing: DayDraft?
    @Query(sort: \ProgramDay.createdAt, order: .reverse) private var days: [ProgramDay]
    @Environment(SessionController.self) private var session

    init(editing: Binding<DayDraft?>) { _editing = editing }

    var body: some View {
        let own = days.filter { $0.program == nil }
        ScrollView {
            LazyVStack(spacing: 14) {
                if own.isEmpty {
                    EmptyState(kind: .workouts, title: "Шаблонов пока нет", message: "Создайте шаблон здесь или сохраните его из итогов тренировки.") {
                        Button("Создать шаблон") { editing = DayDraft(name: "Новый шаблон") }.buttonStyle(DunePrimaryButton(compact: true))
                    }
                }
                ForEach(own, id: \.uid) { d in
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(alignment: .top) {
                            NavigationLink { DayDetailView(day: d) } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(d.name).font(.serif(.title3)).foregroundStyle(Theme.textPrimary)
                                    Text(d.orderedItems.compactMap { session.exercise($0.exerciseID)?.name }.joined(separator: ", "))
                                        .font(.footnote).foregroundStyle(Theme.textSecondary).lineLimit(2).multilineTextAlignment(.leading)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .buttonStyle(DuneRowButton())
                            Menu {
                                Button { editing = DayDraft(d) } label: { Label("Изменить", systemImage: "pencil") }
                                Button {
                                    var copy = DayDraft(d).copyWithNewIDs()
                                    copy.name = d.name + " (копия)"
                                    copy.save(session.context, program: nil, order: 0)
                                    session.save()
                                } label: { Label("Дублировать", systemImage: "plus.square.on.square") }
                                Button(role: .destructive) { session.context.delete(d); session.save() } label: { Label("Удалить", systemImage: "trash") }
                            } label: { MenuDots() }.duneMenu()
                        }
                        Button { session.start(day: d) } label: { Label("Начать", systemImage: "play.fill") }
                            .buttonStyle(DunePrimaryButton(compact: true))
                    }
                    .duneCard()
                }
            }
            .padding(.horizontal, Theme.gutter)
            .padding(.vertical, 8)
        }
    }
}
