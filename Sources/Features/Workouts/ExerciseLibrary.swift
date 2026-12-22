import SwiftUI
import SwiftData

struct ExerciseFilter: Equatable {
    var query = ""
    var muscle: Muscle?
    var equipment: Equipment?
    var archived = false

    func apply(_ list: [Exercise]) -> [Exercise] {
        let words = query.lowercased().replacingOccurrences(of: "ё", with: "е").split(separator: " ")
        return list.filter { e in
            guard e.isArchived == archived else { return false }
            if let muscle, e.primary != muscle, !e.secondary.contains(muscle) { return false }
            if let equipment, e.equipment != equipment { return false }
            if words.isEmpty { return true }
            let name = (e.name + " " + e.primary.title).lowercased().replacingOccurrences(of: "ё", with: "е")
            return words.allSatisfy { name.contains($0) }
        }
        .sorted { a, b in
            // Точное попадание мышцы важнее вторичного.
            if let muscle, (a.primary == muscle) != (b.primary == muscle) { return a.primary == muscle }
            return a.name.localizedCompare(b.name) == .orderedAscending
        }
    }
}

struct FilterBar: View {
    @Binding var filter: ExerciseFilter
    var showsArchive = true
    var body: some View {
        VStack(spacing: 10) {
            SearchField(prompt: "Название или мышца", text: $filter.query).padding(.horizontal, Theme.gutter)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(Equipment.allCases) { e in
                        Chip(title: e.title, isOn: filter.equipment == e) { filter.equipment = filter.equipment == e ? nil : e }
                    }
                    if showsArchive { Chip(title: "Архив", symbol: "archivebox", isOn: filter.archived) { filter.archived.toggle() } }
                }
                .padding(.horizontal, Theme.gutter)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(Muscle.allCases) { m in
                        Chip(title: m.title, isOn: filter.muscle == m) { filter.muscle = filter.muscle == m ? nil : m }
                    }
                }
                .padding(.horizontal, Theme.gutter)
            }
        }
        .padding(.vertical, 6)
    }
}

struct ExerciseRow: View {
    let exercise: Exercise
    var body: some View {
        HStack(spacing: 12) {
            Capsule().fill(exercise.primary.group.color).frame(width: 4, height: 34)
            VStack(alignment: .leading, spacing: 2) {
                Text(exercise.name).font(.body).foregroundStyle(Theme.textPrimary).lineLimit(2).multilineTextAlignment(.leading)
                Text(exercise.primary.title + " · " + exercise.equipment.title + (exercise.isCustom ? " · своё" : ""))
                    .font(.footnote).foregroundStyle(Theme.textSecondary)
            }
            Spacer(minLength: 0)
        }
        .frame(minHeight: 44)
    }
}

struct ExerciseLibrary: View {
    @Query(sort: \Exercise.name) private var exercises: [Exercise]
    @Environment(SessionController.self) private var session
    @State private var filter = ExerciseFilter()

    var body: some View {
        let list = filter.apply(exercises)
        VStack(spacing: 0) {
            FilterBar(filter: $filter)
            List {
                if list.isEmpty {
                    EmptyState(kind: .search, title: "Ничего не нашлось", message: "Снимите часть фильтров или создайте своё упражнение кнопкой «+».")
                        .listRowBackground(Color.clear).listRowSeparator(.hidden)
                }
                ForEach(list, id: \.uid) { e in
                    NavigationLink(value: ExerciseRoute(id: e.uid)) { ExerciseRow(exercise: e) }
                        .listRowBackground(Theme.bgSurface)
                        .listRowSeparatorTint(Theme.borderSubtle)
                        .swipeActions {
                            Button { e.isArchived.toggle(); session.save() } label: {
                                Label(e.isArchived ? "Вернуть" : "В архив", systemImage: e.isArchived ? "tray.and.arrow.up" : "archivebox")
                            }
                            .tint(Theme.series[2])
                        }
                }
            }
            .listStyle(.insetGrouped)
            .contentMargins(.top, 6, for: .scrollContent)
            .duneForm()
            .scrollDismissesKeyboard(.immediately)
        }
    }
}

/// Выбор упражнений: один или несколько, со своим созданием на месте.
struct ExercisePickerSheet: View {
    let multiple: Bool
    let onPick: ([Exercise]) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(TrainingIndex.self) private var index
    @Query(sort: \Exercise.name) private var exercises: [Exercise]
    @State private var filter = ExerciseFilter()
    @State private var chosen: [UUID] = []
    @State private var creating: ExerciseDraft?

    init(multiple: Bool, onPick: @escaping ([Exercise]) -> Void) {
        self.multiple = multiple
        self.onPick = onPick
    }

    var body: some View {
        let list = filter.apply(exercises)
        NavigationStack {
            VStack(spacing: 0) {
                FilterBar(filter: $filter, showsArchive: false)
                List {
                    if list.isEmpty {
                        EmptyState(kind: .search, title: "Ничего не нашлось", message: "Можно создать такое упражнение.") {
                            Button("Создать упражнение") { creating = ExerciseDraft(name: filter.query) }.buttonStyle(DunePrimaryButton(compact: true))
                        }
                        .listRowBackground(Color.clear).listRowSeparator(.hidden)
                    }
                    ForEach(list, id: \.uid) { e in
                        Button { pick(e) } label: {
                            HStack {
                                ExerciseRow(exercise: e)
                                if multiple {
                                    if let n = chosen.firstIndex(of: e.uid) {
                                        Image(systemName: "\(min(n + 1, 50)).circle.fill").font(.title3).foregroundStyle(.tint)
                                    } else {
                                        Image(systemName: "circle").font(.title3).foregroundStyle(Theme.textTertiary)
                                    }
                                }
                            }
                        }
                        .accessibilityAddTraits(chosen.contains(e.uid) ? .isSelected : [])
                        .listRowBackground(Theme.bgSurface)
                        .listRowSeparatorTint(Theme.borderSubtle)
                    }
                }
                .listStyle(.insetGrouped)
                .contentMargins(.top, 6, for: .scrollContent)
                .duneForm()
                .scrollDismissesKeyboard(.immediately)
            }
            .duneScreen()
            .navigationTitle(multiple ? "Добавить упражнения" : "Выбрать упражнение")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Отмена") { dismiss() } }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { creating = ExerciseDraft(name: filter.query) } label: { Image(systemName: "plus") }.accessibilityLabel("Новое упражнение")
                }
            }
            .safeAreaInset(edge: .bottom) {
                if multiple && !chosen.isEmpty {
                    Button("Добавить \(chosen.count)") { finish(chosen) }
                        .buttonStyle(DunePrimaryButton())
                        .padding(.horizontal, Theme.gutter)
                        .padding(.vertical, 10)
                        .background(Theme.bgPrimary)
                }
            }
            .duneSheet(item: $creating) { d in ExerciseEditorView(draft: d) { pick($0) } }
        }
    }

    private func pick(_ e: Exercise) {
        guard multiple else { finish([e.uid], extra: e); return }
        if let i = chosen.firstIndex(of: e.uid) { chosen.remove(at: i) } else { chosen.append(e.uid) }
    }

    private func finish(_ ids: [UUID], extra: Exercise? = nil) {
        let map = Dictionary(exercises.map { ($0.uid, $0) }, uniquingKeysWith: { a, _ in a })
        let picked = ids.compactMap { map[$0] ?? (extra?.uid == $0 ? extra : nil) }
        onPick(picked)
        dismiss()
    }
}

// MARK: - Редактор упражнения

struct ExerciseDraft: Identifiable {
    var id = UUID()
    var existing: Exercise?
    var name = ""
    var equipment: Equipment = .barbell
    var primary: Muscle = .chest
    var secondary: Set<Muscle> = []
    var tracking: Tracking = .weighted
    var notes = ""

    init(name: String = "") { self.name = name }
    init(_ e: Exercise) {
        existing = e
        name = e.name
        equipment = e.equipment
        primary = e.primary
        secondary = Set(e.secondary)
        tracking = e.tracking
        notes = e.notes
    }
}

struct ExerciseEditorView: View {
    @State var draft: ExerciseDraft
    let onSave: (Exercise) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(SessionController.self) private var session

    var body: some View {
        NavigationStack {
            Form {
                Section("Упражнение") {
                    TextField("Название", text: $draft.name)
                    Picker("Оборудование", selection: $draft.equipment) { ForEach(Equipment.allCases) { Text($0.title).tag($0) } }
                    Picker("Что записывать", selection: $draft.tracking) { ForEach(Tracking.allCases) { Text($0.title).tag($0) } }
                }
                .listRowBackground(Theme.bgSurface)
                Section("Мышцы") {
                    Picker("Основная", selection: $draft.primary) { ForEach(Muscle.allCases) { Text($0.title).tag($0) } }
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Вторичные").foregroundStyle(Theme.textPrimary)
                        FlowLayout {
                            ForEach(Muscle.allCases.filter { $0 != draft.primary }) { m in
                                Chip(title: m.title, isOn: draft.secondary.contains(m)) {
                                    if draft.secondary.contains(m) { draft.secondary.remove(m) } else { draft.secondary.insert(m) }
                                }
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }
                .listRowBackground(Theme.bgSurface)
                Section("Заметка") {
                    TextField("Техника, настройки тренажёра", text: $draft.notes, axis: .vertical).lineLimit(2...6)
                }
                .listRowBackground(Theme.bgSurface)
            }
            .duneForm()
            .navigationTitle(draft.existing == nil ? "Новое упражнение" : "Упражнение")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Отмена") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Сохранить", action: save).disabled(draft.name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }

    private func save() {
        let name = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let secondary = Muscle.allCases.filter { draft.secondary.contains($0) && $0 != draft.primary }
        let e: Exercise
        if let old = draft.existing {
            e = old
            e.name = name
            e.equipment = draft.equipment
            e.primary = draft.primary
            e.secondary = secondary
            e.tracking = draft.tracking
            e.notes = draft.notes
        } else {
            e = Exercise(name: name, equipment: draft.equipment, primary: draft.primary, secondary: secondary, tracking: draft.tracking, notes: draft.notes, isCustom: true)
            session.context.insert(e)
        }
        session.save()
        session.invalidateLibrary()
        let changed = draft.existing != nil
        onSave(e)
        dismiss()
        if changed { Task { await session.reindex() } }
    }
}
