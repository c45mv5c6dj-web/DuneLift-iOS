import SwiftUI
import SwiftData

struct DashboardView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(TrainingIndex.self) private var index
    @Environment(SessionController.self) private var session
    @Environment(Router.self) private var router
    @Query(sort: \Program.order) private var programs: [Program]
    @State private var showCards = false
    @State private var showBody = false
    @State private var showTemplates = false
    @State private var loadingDemo = false

    var body: some View {
        NavigationStack {
            GeometryReader { geo in
                ScrollView {
                    VStack(spacing: 0) {
                        statusBarCover(geo.safeAreaInsets.top).zIndex(2)
                        header(safeTop: geo.safeAreaInsets.top)
                        LazyVStack(spacing: 14) {
                            StartCard(next: session.nextDay(in: programs), showTemplates: $showTemplates)
                            if index.isReady && index.sessions.isEmpty { demoHint }
                            ForEach(settings.data.cards.filter(\.isOn)) { item in card(item.card) }
                            Button { showCards = true } label: {
                                Label("Настроить карточки", systemImage: "slider.horizontal.3")
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(Theme.textSecondary)
                                    .frame(maxWidth: .infinity, minHeight: 44)
                            }
                            .buttonStyle(DuneRowButton())
                        }
                        .padding(.horizontal, Theme.gutter)
                        .padding(.top, -34)
                        .padding(.bottom, 16)
                        .zIndex(1)
                    }
                }
                .ignoresSafeArea(edges: .top)
            }
            .duneScreen()
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: UUID.self) { WorkoutDetailView(id: $0) }
            .navigationDestination(for: ExerciseRoute.self) { ExerciseDetailView(id: $0.id) }
            .duneSheet(isPresented: $showCards) { DashboardCardsEditor() }
            .duneSheet(isPresented: $showBody) { BodyWeightSheet() }
            .duneSheet(isPresented: $showTemplates) { TemplatePickerSheet() }
        }
    }

    private func header(safeTop: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            DuneHeaderIllustration(sun: UnitPoint(x: 0.80, y: 0.50), sunScale: 0.34)
            VStack(alignment: .leading, spacing: 5) {
                Text(Fmt.fullDay(.now))
                    .font(.serif(.title, weight: .bold))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                Text(status).font(.subheadline).foregroundStyle(Theme.textSecondary)
            }
            .padding(.top, safeTop + 14)
            .padding(.horizontal, Theme.gutter + 2)
            .accessibilityElement(children: .combine)
        }
        .frame(height: 226 + safeTop)
    }

    /// Подложка под статус-бар: проявляется, когда шапка уехала вверх.
    private func statusBarCover(_ height: CGFloat) -> some View {
        Color.clear.frame(height: 0).overlay(alignment: .top) {
            Theme.bgPrimary
                .frame(height: height)
                .visualEffect { effect, proxy in
                    let y = -proxy.frame(in: .scrollView(axis: .vertical)).minY
                    return effect.offset(y: max(0, y)).opacity(Double(min(1, max(0, (y - 150) / 50))))
                }
        }
    }

    private var status: String {
        guard let last = index.sessions.first else { return "Готовы к первой тренировке" }
        let week = index.week(.now).sessions
        let goal = settings.data.weeklyGoal
        if Calendar.dune.isDateInToday(last.date) { return "Тренировка сегодня уже есть" }
        if week >= goal { return "Цель недели закрыта: \(week) из \(goal)" }
        return "Последняя тренировка \(Fmt.relativeDay(last.date))"
    }

    @ViewBuilder
    private func card(_ c: DashboardCard) -> some View {
        switch c {
        case .bodyWeight: BodyWeightCard(showSheet: $showBody)
        case .weekly: WeeklyCard()
        case .muscles: MusclesCard()
        case .records: RecordsCard()
        case .calendar: CalendarCard()
        }
    }

    private var demoHint: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Пока пусто").font(.serif(.headline)).foregroundStyle(Theme.textPrimary)
            Text("Начните тренировку или посмотрите приложение на примере: четыре месяца занятий, вес и замеры. Демо удаляется в настройках одной кнопкой.")
                .font(.subheadline).foregroundStyle(Theme.textSecondary)
            Button {
                loadingDemo = true
                Task {
                    await session.loadDemo()
                    loadingDemo = false
                }
            } label: {
                Text(loadingDemo ? "Загружаю…" : "Показать на примере")
            }
            .buttonStyle(DuneSecondaryButton(compact: true))
            .disabled(loadingDemo)
        }
        .duneCard()
    }
}

struct ExerciseRoute: Hashable { let id: UUID }

// MARK: - Старт

struct StartCard: View {
    let next: ProgramDay?
    @Binding var showTemplates: Bool
    @Environment(SessionController.self) private var session

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let active = session.active {
                title("Тренировка идёт", active.name)
                Button { session.isPresented = true } label: { Label("Продолжить", systemImage: "play.fill") }
                    .buttonStyle(DunePrimaryButton())
            } else {
                if let next {
                    title("Следующая по программе", next.name)
                    Text(details(next)).font(.subheadline).monospacedDigit().foregroundStyle(Theme.textSecondary).lineLimit(1).minimumScaleFactor(0.8)
                    Button { session.start(day: next) } label: { Label("Начать тренировку", systemImage: "play.fill") }
                        .buttonStyle(DunePrimaryButton())
                } else {
                    title("Новая тренировка", "Выберите программу или начните с нуля")
                }
                HStack(spacing: 10) {
                    Button { showTemplates = true } label: { Label("Шаблоны", systemImage: "square.stack") }
                        .buttonStyle(DuneSecondaryButton())
                    Button { session.startEmpty() } label: { Label("Пустая", systemImage: "plus") }
                        .buttonStyle(DuneSecondaryButton())
                }
            }
        }
        .duneCard()
    }

    private func title(_ over: String, _ main: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(over).font(.footnote.weight(.medium)).foregroundStyle(Theme.textSecondary)
            Text(main).font(.serif(.title2)).foregroundStyle(Theme.textPrimary)
        }
    }

    private func details(_ day: ProgramDay) -> String {
        let items = day.items
        let sets = items.reduce(0) { $0 + $1.sets }
        let seconds = items.reduce(0) { $0 + $1.sets * ($1.restSeconds + 45) }
        return Fmt.count(items.count, "упражнение", "упражнения", "упражнений") + " · "
            + Fmt.count(sets, "подход", "подхода", "подходов") + " · около \(Int((Double(seconds) / 300).rounded()) * 5) мин"
    }
}

struct TemplatePickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(SessionController.self) private var session
    @Query(sort: \Program.order) private var programs: [Program]
    @Query(sort: \ProgramDay.createdAt, order: .reverse) private var days: [ProgramDay]

    var body: some View {
        NavigationStack {
            List {
                let own = days.filter { $0.program == nil }
                if !own.isEmpty {
                    Section("Мои шаблоны") { ForEach(own, id: \.uid, content: row) }
                }
                ForEach(programs, id: \.uid) { p in
                    Section(p.name) { ForEach(p.orderedDays, id: \.uid, content: row) }
                }
            }
            .duneForm()
            .navigationTitle("Начать по шаблону")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Закрыть") { dismiss() } } }
        }
    }

    private func row(_ d: ProgramDay) -> some View {
        Button {
            dismiss()
            Task { @MainActor in
                // Полный экран не откроется, пока закрывается лист.
                try? await Task.sleep(for: .milliseconds(450))
                session.start(day: d)
            }
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(d.name).foregroundStyle(Theme.textPrimary)
                    Text(Fmt.count(d.items.count, "упражнение", "упражнения", "упражнений")).font(.footnote).foregroundStyle(Theme.textSecondary)
                }
                Spacer()
                Image(systemName: "play.circle").font(.title3).foregroundStyle(.tint)
            }
        }
        .listRowBackground(Theme.bgSurface)
    }
}

struct DashboardCardsEditor: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings

    var body: some View {
        @Bindable var settings = settings
        NavigationStack {
            List {
                Section {
                    ForEach($settings.data.cards) { $item in
                        Toggle(isOn: $item.isOn) { Label(item.card.title, systemImage: item.card.symbol) }
                            .listRowBackground(Theme.bgSurface)
                    }
                    .onMove { settings.data.cards.move(fromOffsets: $0, toOffset: $1) }
                } footer: {
                    Text("Потяните за ручку справа, чтобы изменить порядок.")
                }
            }
            .environment(\.editMode, .constant(.active))
            .duneForm()
            .navigationTitle("Карточки главной")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Готово") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
    }
}
