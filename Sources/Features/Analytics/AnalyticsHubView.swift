import SwiftUI

enum AnalyticsSection: Hashable { case strength, muscles, body }

enum Period: String, CaseIterable, Identifiable {
    case m1, m3, m6, y1, all
    var id: String { rawValue }
    var title: String {
        switch self {
        case .m1: return "1М"
        case .m3: return "3М"
        case .m6: return "6М"
        case .y1: return "1Г"
        case .all: return "Всё"
        }
    }
    func start(_ now: Date = .now) -> Date {
        switch self {
        case .m1: return Calendar.dune.adding(days: -30, to: now)
        case .m3: return Calendar.dune.adding(days: -91, to: now)
        case .m6: return Calendar.dune.adding(days: -182, to: now)
        case .y1: return Calendar.dune.adding(days: -365, to: now)
        case .all: return .distantPast
        }
    }
}

struct AnalyticsHubView: View {
    @Environment(Router.self) private var router
    var body: some View {
        @Bindable var router = router
        NavigationStack {
            VStack(spacing: 0) {
                DuneSegments(items: [(.strength, "Сила"), (.muscles, "Мышцы"), (.body, "Тело")], selection: $router.analytics)
                    .padding(.horizontal, Theme.gutter)
                    .padding(.vertical, 8)
                ScrollView {
                    VStack(spacing: 14) {
                        switch router.analytics {
                        case .strength: StrengthSection()
                        case .muscles: MusclesSection()
                        case .body: BodySection()
                        }
                    }
                    .padding(.horizontal, Theme.gutter)
                    .padding(.vertical, 8)
                }
                // Новый раздел открывается с начала, а не с чужой позиции скролла.
                .id(router.analytics)
            }
            .duneScreen()
            .navigationTitle("Аналитика")
            .navigationDestination(for: ExerciseRoute.self) { ExerciseDetailView(id: $0.id) }
            .navigationDestination(for: UUID.self) { WorkoutDetailView(id: $0) }
        }
    }
}
