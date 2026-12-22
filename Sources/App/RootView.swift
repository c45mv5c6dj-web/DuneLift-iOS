import SwiftUI
import SwiftData

enum AppTab: Hashable { case home, workouts, history, analytics, settings }

@Observable
final class Router {
    var tab: AppTab = .home
    var analytics: AnalyticsSection = .strength
    var workouts: WorkoutsSection = .programs
}

struct RootView: View {
    let storeFailed: Bool
    @Environment(AppSettings.self) private var settings
    @Environment(TrainingIndex.self) private var index
    @Environment(SessionController.self) private var session
    @Environment(Router.self) private var router
    @Environment(\.scenePhase) private var phase
    @State private var showStoreAlert = false

    var body: some View {
        @Bindable var router = router
        @Bindable var session = session
        TabView(selection: $router.tab) {
            DashboardView().withSessionCapsule()
                .tabItem { Label("Главная", systemImage: "house") }.tag(AppTab.home)
            WorkoutsHubView().withSessionCapsule()
                .tabItem { Label("Тренировки", systemImage: "dumbbell") }.tag(AppTab.workouts)
            HistoryView().withSessionCapsule()
                .tabItem { Label("История", systemImage: "calendar") }.tag(AppTab.history)
            AnalyticsHubView().withSessionCapsule()
                .tabItem { Label("Аналитика", systemImage: "chart.xyaxis.line") }.tag(AppTab.analytics)
            SettingsView().withSessionCapsule()
                .tabItem { Label("Настройки", systemImage: "gearshape") }.tag(AppTab.settings)
        }
        .duneCover(isPresented: $session.isPresented) {
            SessionCover()
        }
        .environment(\.duneAccent, settings.accent)
        .tint(settings.accent)
        .preferredColorScheme(settings.data.theme.scheme)
        .sensoryFeedback(.success, trigger: session.rest.finishedTick)
        .alert("База не открылась", isPresented: $showStoreAlert) {
            Button("Понятно", role: .cancel) {}
        } message: {
            Text("Записи этого запуска не сохранятся. Файл базы не изменён. Перезапустите приложение; если не поможет, восстановите данные из JSON-бэкапа.")
        }
        .task {
            showStoreAlert = storeFailed
            session.restore()
            await session.reindex()
            session.purgeOrphans()
        }
        .onChange(of: phase) { _, new in
            if new == .active { session.rest.refresh() } else { session.save() }
        }
        .onChange(of: settings.data.formula) { _, _ in
            Task { await session.reindex() }
        }
    }
}

/// Содержимое полноэкранного режима: сама тренировка, затем итоги.
struct SessionCover: View {
    @Environment(SessionController.self) private var session
    var body: some View {
        if let summary = session.summary {
            WorkoutSummaryView(summary: summary).transition(.opacity)
        } else if let workout = session.active {
            ActiveWorkoutView(workout: workout, mode: .live)
        } else {
            Theme.bgPrimary.ignoresSafeArea()
        }
    }
}

// MARK: - Капсула активной тренировки

private struct SessionCapsuleModifier: ViewModifier {
    @Environment(SessionController.self) private var session
    func body(content: Content) -> some View {
        content.safeAreaInset(edge: .bottom, spacing: 0) {
            if session.showsCapsule, let workout = session.active {
                SessionCapsule(workout: workout)
                    .padding(.horizontal, 12)
                    .padding(.bottom, 8)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.snappy(duration: 0.3), value: session.showsCapsule)
    }
}

extension View {
    func withSessionCapsule() -> some View { modifier(SessionCapsuleModifier()) }
}

struct SessionCapsule: View {
    let workout: Workout
    @Environment(SessionController.self) private var session
    @Environment(\.duneAccent) private var accent

    var body: some View {
        Button { session.isPresented = true } label: {
            HStack(spacing: 12) {
                Image(systemName: "figure.strengthtraining.traditional")
                    .font(.body.weight(.medium))
                    .foregroundStyle(Theme.onAccent)
                    .frame(width: 38, height: 38)
                    .background(accent, in: Circle())
                VStack(alignment: .leading, spacing: 1) {
                    Text(workout.name).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.textPrimary).lineLimit(1)
                    HStack(spacing: 6) {
                        SessionClock(start: workout.startedAt)
                        if session.rest.isRunning {
                            Text("·")
                            Text("отдых")
                            RestCountdown(timer: session.rest)
                        }
                    }
                    .font(.caption)
                    .foregroundStyle(Theme.textSecondary)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.up").font(.footnote.weight(.semibold)).foregroundStyle(Theme.textTertiary)
            }
            .padding(.leading, 8)
            .padding(.trailing, 16)
            .frame(height: 54)
            .background(Theme.bgSurface, in: Capsule())
            .overlay(Capsule().strokeBorder(accent.opacity(0.55), lineWidth: 1))
        }
        .buttonStyle(DuneRowButton())
        .accessibilityLabel("Вернуться к тренировке " + workout.name)
    }
}

/// Секундомер: каждую секунду обновляется только этот текст.
struct SessionClock: View {
    let start: Date
    var body: some View {
        TimelineView(.periodic(from: .now, by: 1.0)) { t in
            Text(Fmt.clock(Int(t.date.timeIntervalSince(start)))).monospacedDigit()
        }
    }
}

struct RestCountdown: View {
    let timer: RestTimer
    var body: some View {
        TimelineView(.periodic(from: .now, by: 1.0)) { t in
            Text(Fmt.clock(timer.remaining(at: t.date))).monospacedDigit()
        }
    }
}
