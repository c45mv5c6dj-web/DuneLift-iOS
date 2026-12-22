import SwiftUI
import SwiftData

/// Общие объекты приложения. Модальные экраны получают их явно: система может вычислить тело листа раньше,
/// чем передаст ему окружение родителя, и тогда @Environment с объектом завершает приложение.
@MainActor
final class AppServices {
    private(set) static var shared: AppServices?

    let settings: AppSettings
    let index: TrainingIndex
    let session: SessionController
    let router: Router

    init(settings: AppSettings, index: TrainingIndex, session: SessionController, router: Router) {
        self.settings = settings
        self.index = index
        self.session = session
        self.router = router
        Self.shared = self
    }
}

private struct ServicesModifier: ViewModifier {
    let services: AppServices
    func body(content: Content) -> some View {
        content
            .environment(\.duneAccent, services.settings.accent)
            .environment(\.locale, .dune)
            .environment(\.calendar, .dune)
            .tint(services.settings.accent)
            .environment(services.settings)
            .environment(services.index)
            .environment(services.session)
            .environment(services.router)
            .modelContainer(services.session.container)
    }
}

extension View {
    @MainActor @ViewBuilder
    func withServices() -> some View {
        if let services = AppServices.shared {
            modifier(ServicesModifier(services: services))
        } else {
            self
        }
    }

    func duneSheet<C: View>(isPresented: Binding<Bool>, @ViewBuilder content: @escaping () -> C) -> some View {
        sheet(isPresented: isPresented) { content().withServices() }
    }

    func duneSheet<I: Identifiable, C: View>(item: Binding<I?>, @ViewBuilder content: @escaping (I) -> C) -> some View {
        sheet(item: item) { content($0).withServices() }
    }

    func duneCover<C: View>(isPresented: Binding<Bool>, @ViewBuilder content: @escaping () -> C) -> some View {
        fullScreenCover(isPresented: isPresented) { content().withServices() }
    }

    func duneCover<I: Identifiable, C: View>(item: Binding<I?>, @ViewBuilder content: @escaping (I) -> C) -> some View {
        fullScreenCover(item: item) { content($0).withServices() }
    }
}
