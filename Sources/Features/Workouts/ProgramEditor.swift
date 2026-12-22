import SwiftUI
import SwiftData

// Редакторы работают с черновиком: отмена ничего не меняет в базе.

struct ItemDraft: Identifiable, Hashable {
    var id = UUID()
    var exerciseID: UUID
    var name: String = ""
    var sets = 3
    var reps = 10
    var rest = 120
    var group = 0
}

struct DayDraft: Identifiable, Hashable {
    var id = UUID()
    var name: String
    var items: [ItemDraft] = []

    init(name: String) { self.name = name }

    init(_ d: ProgramDay) {
        id = d.uid
        name = d.name
        items = d.orderedItems.map { ItemDraft(id: $0.uid, exerciseID: $0.exerciseID, sets: $0.sets, reps: $0.reps, rest: $0.restSeconds, group: $0.supersetGroup) }
    }

    func copyWithNewIDs() -> DayDraft {
        var c = self
        c.id = UUID()
        c.items = items.map { var i = $0; i.id = UUID(); return i }
        return c
    }

    /// Обновляет существующий день или создаёт новый.
    func save(_ context: ModelContext, program: Program?, order: Int?) {
        let all = (try? context.fetch(FetchDescriptor<ProgramDay>())) ?? []
        let day: ProgramDay
        if let found = all.first(where: { $0.uid == id }) {
            day = found
            day.name = name
            let keep = Set(items.map(\.id))
            for old in day.items where !keep.contains(old.uid) {
                day.items.removeAll { $0.uid == old.uid }
                context.delete(old)
            }
        } else {
            day = ProgramDay(uid: id, name: name)
            context.insert(day)
            day.program = program
        }
        if let order { day.order = order }
        for (n, i) in items.enumerated() {
            if let t = day.items.first(where: { $0.uid == i.id }) {
                t.order = n; t.exerciseID = i.exerciseID; t.sets = i.sets; t.reps = i.reps; t.restSeconds = i.rest; t.supersetGroup = i.group
            } else {
                let t = TemplateItem(uid: i.id, order: n, exerciseID: i.exerciseID, sets: i.sets, reps: i.reps, restSeconds: i.rest, supersetGroup: i.group)
                context.insert(t)
                t.day = day
            }
        }
    }
}

struct ProgramDraft: Identifiable, Hashable {
    var id = UUID()
    var name = ""
    var detail = ""
    var days: [DayDraft] = []

    init() { days = [DayDraft(name: "День 1")] }

    init(_ p: Program) {
        id = p.uid
        name = p.name
        detail = p.detail
        days = p.orderedDays.map(DayDraft.init)
    }

    func copyWithNewIDs() -> ProgramDraft {
        var c = self
        c.id = UUID()
        c.days = days.map { $0.copyWithNewIDs() }
        return c
    }

    func save(_ context: ModelContext, order: Int) {
        let all = (try? context.fetch(FetchDescriptor<Program>())) ?? []
        let p: Program
        if let found = all.first(where: { $0.uid == id }) {
            p = found
            p.name = name
            p.detail = detail
            let keep = Set(days.map(\.id))
            for old in p.days where !keep.contains(old.uid) {
                p.days.removeAll { $0.uid == old.uid }
                context.delete(old)
            }
        } else {
            p = Program(uid: id, name: name, detail: detail, order: order, isActive: all.allSatisfy { !$0.isActive })
            context.insert(p)
        }
        for (n, d) in days.enumerated() { d.save(context, program: p, order: n) }
    }
}

struct ProgramEditorView: View {
    @State var draft: ProgramDraft
    @Environment(\.dismiss) private var dismiss
    @Environment(SessionController.self) private var session

    var body: some View {
        NavigationStack {
            List {
                Section("Программа") {
                    TextField("Название", text: $draft.name)
                    TextField("Описание, если нужно", text: $draft.detail, axis: .vertical).lineLimit(2...4)
                }
                .listRowBackground(Theme.bgSurface)
                Section {
                    ForEach($draft.days) { $day in
                        NavigationLink { DayEditorView(draft: $day) } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(day.name.isEmpty ? "Без названия" : day.name).foregroundStyle(Theme.textPrimary)
                                Text(Fmt.count(day.items.count, "упражнение", "упражнения", "упражнений")).font(.footnote).foregroundStyle(Theme.textSecondary)
                            }
                        }
                    }
                    .onMove { draft.days.move(fromOffsets: $0, toOffset: $1) }
                    .onDelete { draft.days.remove(atOffsets: $0) }
                    Button { draft.days.append(DayDraft(name: "День \(draft.days.count + 1)")) } label: { Label("Добавить день", systemImage: "plus") }
                } header: { Text("Дни") } footer: {
                    Text("Удерживайте день, чтобы переставить. Смахните влево, чтобы удалить.")
                }
                .listRowBackground(Theme.bgSurface)
            }
            .duneForm()
            .navigationTitle("Программа")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Отмена") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Сохранить") {
                        draft.save(session.context, order: 100)
                        session.save()
                        dismiss()
                    }
                    .disabled(draft.name.trimmingCharacters(in: .whitespaces).isEmpty || draft.days.isEmpty)
                }
            }
        }
        .interactiveDismissDisabled()
    }
}

struct TemplateEditorSheet: View {
    @State var draft: DayDraft
    @Environment(\.dismiss) private var dismiss
    @Environment(SessionController.self) private var session

    var body: some View {
        NavigationStack {
            DayEditorView(draft: $draft)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Отмена") { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Сохранить") {
                            draft.save(session.context, program: nil, order: nil)
                            session.save()
                            dismiss()
                        }
                        .disabled(draft.name.trimmingCharacters(in: .whitespaces).isEmpty || draft.items.isEmpty)
                    }
                }
        }
        .interactiveDismissDisabled()
    }
}

struct DayEditorView: View {
    @Binding var draft: DayDraft
    @Environment(SessionController.self) private var session
    @Environment(AppSettings.self) private var settings
    @State private var picking = false

    var body: some View {
        List {
            Section("Название") { TextField("Например, «Верх A»", text: $draft.name) }
                .listRowBackground(Theme.bgSurface)
            Section {
                ForEach($draft.items) { $item in
                    ItemDraftRow(item: $item, exercise: session.exercise(item.exerciseID), isLinked: isLinked(item)) { toggleLink(item) }
                }
                .onMove { draft.items.move(fromOffsets: $0, toOffset: $1); cleanGroups() }
                .onDelete { draft.items.remove(atOffsets: $0); cleanGroups() }
                Button { picking = true } label: { Label("Добавить упражнения", systemImage: "plus") }
            } header: { Text("Упражнения") }
            .listRowBackground(Theme.bgSurface)
        }
        .duneForm()
        .navigationTitle(draft.name.isEmpty ? "День" : draft.name)
        .navigationBarTitleDisplayMode(.inline)
        .duneSheet(isPresented: $picking) {
            ExercisePickerSheet(multiple: true) { list in
                draft.items += list.map { ItemDraft(exerciseID: $0.uid, name: $0.name, reps: $0.tracking == .timed ? 45 : 10, rest: settings.data.defaultRest) }
            }
        }
    }

    private func isLinked(_ item: ItemDraft) -> Bool {
        guard item.group != 0, let i = draft.items.firstIndex(where: { $0.id == item.id }), i + 1 < draft.items.count else { return false }
        return draft.items[i + 1].group == item.group
    }

    private func toggleLink(_ item: ItemDraft) {
        guard let i = draft.items.firstIndex(where: { $0.id == item.id }), i + 1 < draft.items.count else { return }
        if isLinked(item) {
            let fresh = (draft.items.map(\.group).max() ?? 0) + 1
            let old = item.group
            for n in (i + 1)..<draft.items.count where draft.items[n].group == old { draft.items[n].group = fresh }
        } else {
            let g = item.group != 0 ? item.group : (draft.items.map(\.group).max() ?? 0) + 1
            let other = draft.items[i + 1].group
            draft.items[i].group = g
            draft.items[i + 1].group = g
            if other != 0 { for n in draft.items.indices where draft.items[n].group == other { draft.items[n].group = g } }
        }
        cleanGroups()
    }

    private func cleanGroups() {
        for i in draft.items.indices where draft.items[i].group != 0 {
            let g = draft.items[i].group
            let left = i > 0 && draft.items[i - 1].group == g
            let right = i + 1 < draft.items.count && draft.items[i + 1].group == g
            if !left && !right { draft.items[i].group = 0 }
        }
    }
}

private struct ItemDraftRow: View {
    @Binding var item: ItemDraft
    let exercise: Exercise?
    let isLinked: Bool
    let onLink: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(exercise?.name ?? "Удалённое упражнение").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.textPrimary)
                Spacer()
                if item.group > 0 { SupersetTag(group: item.group) }
                Button(action: onLink) {
                    Image(systemName: isLinked ? "link.circle.fill" : "link.circle").font(.title3)
                }
                .buttonStyle(.borderless)
                .accessibilityLabel(isLinked ? "Разорвать суперсет" : "Суперсет со следующим")
            }
            HStack(spacing: 8) {
                menu("Подходы", "\(item.sets)", Array(1...10), \.sets) { "\($0)" }
                menu(exercise?.tracking == .timed ? "Секунды" : "Повторы", "\(item.reps)",
                     exercise?.tracking == .timed ? Array(stride(from: 10, through: 180, by: 5)) : Array(1...30), \.reps) { "\($0)" }
                menu("Отдых", Fmt.clock(item.rest), Array(stride(from: 0, through: 300, by: 15)), \.rest) { Fmt.clock($0) }
            }
        }
        .padding(.vertical, 4)
    }

    private func menu(_ title: String, _ value: String, _ options: [Int], _ key: WritableKeyPath<ItemDraft, Int>, label: @escaping (Int) -> String) -> some View {
        Menu {
            Picker(title, selection: Binding(get: { item[keyPath: key] }, set: { item[keyPath: key] = $0 })) {
                ForEach(options, id: \.self) { Text(label($0)).tag($0) }
            }
        } label: {
            VStack(spacing: 2) {
                Text(value).font(.subheadline.weight(.semibold)).monospacedDigit().foregroundStyle(Theme.textPrimary)
                Text(title).font(.caption2).foregroundStyle(Theme.textSecondary)
            }
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(Theme.bgSecondary, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .duneMenu()
    }
}
