import SwiftUI
import SwiftData
import UIKit
import UniformTypeIdentifiers

struct SettingsView: View {
    @Environment(AppSettings.self) private var settings
    @State private var showCards = false

    var body: some View {
        @Bindable var settings = settings
        NavigationStack {
            Form {
                Section("Оформление") {
                    Picker("Тема", selection: $settings.data.theme) { ForEach(ThemeMode.allCases) { Text($0.title).tag($0) } }
                    HStack {
                        Text("Акцент")
                        Spacer()
                        ForEach(AccentChoice.allCases) { a in
                            Button { settings.data.accent = a } label: {
                                Circle().fill(a.color).frame(width: 28, height: 28)
                                    .overlay { if settings.data.accent == a { Image(systemName: "checkmark").font(.system(size: 12, weight: .bold)).foregroundStyle(Theme.onAccent) } }
                                    .padding(4)
                                    .overlay { if settings.data.accent == a { Circle().strokeBorder(a.color, lineWidth: 1.5) } }
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(a.title)
                            .accessibilityAddTraits(settings.data.accent == a ? .isSelected : [])
                        }
                    }
                    Button { showCards = true } label: { row("Карточки главной", "\(settings.data.cards.filter(\.isOn).count) из \(settings.data.cards.count)") }
                    NavigationLink("Генератор обоев") { WallpaperGeneratorView() }
                }
                .listRowBackground(Theme.bgSurface)

                Section("Веса") {
                    Picker("Единицы", selection: Binding(get: { settings.data.unit }, set: { settings.setUnit($0) })) {
                        ForEach(WeightUnit.allCases) { Text($0.title).tag($0) }
                    }
                    Picker("Гриф", selection: $settings.data.barWeight) {
                        ForEach(barOptions, id: \.self) { Text("\(Fmt.num($0, 2)) \(settings.unit.title)").tag($0) }
                    }
                    Picker("Малый шаг кнопок", selection: $settings.data.stepSmall) {
                        ForEach([0.5, 1, 1.25, 2, 2.5, 5], id: \.self) { Text(Fmt.num($0, 2)).tag($0) }
                    }
                    Picker("Большой шаг кнопок", selection: $settings.data.stepBig) {
                        ForEach([2.5, 5, 10, 20], id: \.self) { Text(Fmt.num($0, 2)).tag($0) }
                    }
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Блины в зале")
                        FlowLayout {
                            ForEach(settings.unit == .kg ? SettingsData.kgAll : SettingsData.lbAll, id: \.self) { p in
                                Chip(title: Fmt.num(p, 2), isOn: settings.data.plates.contains(p)) { toggle(p) }
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }
                .listRowBackground(Theme.bgSurface)

                Section("Тренировка") {
                    Picker("Формула 1ПМ", selection: $settings.data.formula) { ForEach(OneRMFormula.allCases) { Text($0.title).tag($0) } }
                    Picker("Усилие", selection: $settings.data.effort) { ForEach(EffortMode.allCases) { Text($0.title).tag($0) } }
                    Picker("Отдых по умолчанию", selection: $settings.data.defaultRest) {
                        ForEach([30, 45, 60, 75, 90, 120, 150, 180, 210, 240, 300], id: \.self) { Text(Fmt.clock($0)).tag($0) }
                    }
                    Toggle("Запускать отдых сам", isOn: $settings.data.autoRest)
                    Toggle("Уведомление об отдыхе", isOn: $settings.data.restNotifications)
                    Toggle("Не гасить экран", isOn: $settings.data.keepAwake)
                }
                .listRowBackground(Theme.bgSurface)

                Section("Цели") {
                    StepperRow(title: "Тренировок в неделю", value: "\(settings.data.weeklyGoal)",
                               onMinus: { settings.data.weeklyGoal = max(1, settings.data.weeklyGoal - 1) },
                               onPlus: { settings.data.weeklyGoal = min(14, settings.data.weeklyGoal + 1) })
                    NavigationLink("Подходы по мышцам") { MuscleGoalsView() }
                    HStack {
                        Text("Целевой вес")
                        DecimalField(placeholder: "не задан", value: Binding(
                            get: { settings.data.targetWeight.map(settings.unit.fromKg) ?? 0 },
                            set: { settings.data.targetWeight = $0 > 0 ? settings.unit.toKg($0) : nil }
                        ), fraction: 1)
                        .multilineTextAlignment(.trailing)
                        Text(settings.unit.title).foregroundStyle(Theme.textSecondary)
                    }
                    NavigationLink("Обхваты") { MeasureKindsView() }
                }
                .listRowBackground(Theme.bgSurface)

                Section {
                    NavigationLink("Данные и бэкап") { DataSettingsView() }
                    row("Версия", Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0")
                } footer: { Text("Все данные хранятся только на этом iPhone. Делайте JSON-бэкап перед переустановкой.") }
                .listRowBackground(Theme.bgSurface)
            }
            .duneForm()
            .scrollDismissesKeyboard(.immediately)
            .navigationTitle("Настройки")
            .duneSheet(isPresented: $showCards) { DashboardCardsEditor() }
            .sensoryFeedback(.selection, trigger: settings.data.accent)
        }
    }

    private var barOptions: [Double] {
        let base: [Double] = settings.unit == .kg ? [7.5, 10, 15, 20, 25] : [15, 25, 35, 45, 55]
        return base.contains(settings.data.barWeight) ? base : (base + [settings.data.barWeight]).sorted()
    }

    private func toggle(_ p: Double) {
        if settings.data.plates.contains(p) { settings.data.plates.removeAll { $0 == p } }
        else { settings.data.plates = (settings.data.plates + [p]).sorted(by: >) }
    }

    private func row(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title).foregroundStyle(Theme.textPrimary)
            Spacer()
            Text(value).monospacedDigit().foregroundStyle(Theme.textSecondary)
        }
    }
}

struct DataSettingsView: View {
    @Environment(SessionController.self) private var session
    @Environment(TrainingIndex.self) private var index
    @Environment(AppSettings.self) private var settings
    @State private var share: ShareFile?
    @State private var importing = false
    @State private var pending: PendingImport?
    @State private var busy = false
    @State private var confirmWipe = false
    @State private var message: String?

    private struct PendingImport: Identifiable { let id = UUID(); let backup: Backup }

    var body: some View {
        List {
            Section("Копия") {
                Button("Экспорт в JSON") { export { try Backup.make(session.context, settings: settings.data).write() } }
                Button("Импорт из JSON") { importing = true }
                Button("Экспорт подходов в CSV") { export { try Backup.csv(index.sessions, unit: settings.unit) } }
                    .disabled(index.sessions.isEmpty)
            }
            .listRowBackground(Theme.bgSurface)
            Section {
                Button("Загрузить демо-данные") { run("Демо-данные загружены: четыре месяца тренировок, вес и замеры.") { await session.loadDemo() } }
                if hasDemo { Button("Удалить демо-данные") { run("Демо-данные удалены.") { await session.removeDemo() } } }
            } header: { Text("Демо") } footer: { Text("Демо-записи помечены внутри и удаляются отдельно от ваших.") }
            .listRowBackground(Theme.bgSurface)
            Section {
                Button("Очистить журнал", role: .destructive) { confirmWipe = true }
            }
            .listRowBackground(Theme.bgSurface)
        }
        .duneForm()
        .disabled(busy)
        .overlay { if busy { ProgressView().controlSize(.large) } }
        .navigationTitle("Данные и бэкап")
        .navigationBarTitleDisplayMode(.inline)
        .duneSheet(item: $share) { ShareSheet(url: $0.url) }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
            do { pending = PendingImport(backup: try Backup.read(try result.get())) }
            catch { message = "Файл не прочитан. " + ((error as? BackupError)?.errorDescription ?? "Это не бэкап DuneLift или он повреждён.") }
        }
        .confirmationDialog("Импорт бэкапа", isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } }), titleVisibility: .visible, presenting: pending) { p in
            Button("Объединить с текущими") { restore(p.backup, replacing: false) }
            Button("Заменить всё", role: .destructive) { restore(p.backup, replacing: true) }
        } message: { p in
            Text("В файле \(Fmt.count(p.backup.workouts.count, "тренировка", "тренировки", "тренировок")) от \(Fmt.dayYear(p.backup.exportedAt)). Замена удалит всё, что есть сейчас.")
        }
        .confirmationDialog("Очистить журнал?", isPresented: $confirmWipe, titleVisibility: .visible) {
            Button("Удалить тренировки, вес и замеры", role: .destructive) { run("Журнал очищен.") { await session.wipeJournal() } }
        } message: { Text("Упражнения, программы и настройки останутся. Отменить нельзя, поэтому сначала сделайте экспорт в JSON.") }
        .alert(message ?? "", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) { Button("Понятно", role: .cancel) {} }
    }

    private var hasDemo: Bool {
        index.sessions.contains { DemoData.isDemo($0.id) } || index.body.contains { DemoData.isDemo($0.id) }
    }

    private func export(_ make: () throws -> URL) {
        do { share = ShareFile(url: try make()) } catch { message = "Не удалось создать файл: \(error.localizedDescription)" }
    }

    private func run(_ done: String, _ work: @escaping () async -> Void) {
        busy = true
        Task { await work(); busy = false; message = done }
    }

    private func restore(_ backup: Backup, replacing: Bool) {
        busy = true
        Task {
            do {
                try await session.importBackup(backup, replacing: replacing)
                message = "Импорт завершён."
            } catch { message = "Импорт не удался: \(error.localizedDescription)" }
            busy = false
        }
    }
}
