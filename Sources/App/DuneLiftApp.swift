import SwiftUI
import SwiftData
import UIKit
import UserNotifications

@main
struct DuneLiftApp: App {
    private let container: ModelContainer
    private let storeFailed: Bool
    @State private var services: AppServices

    init() {
        // Интерфейс русский: системные кнопки и даты держим на том же языке.
        UserDefaults.standard.set(["ru"], forKey: "AppleLanguages")
        let (container, failed) = Self.makeContainer()
        let settings = AppSettings()
        let index = TrainingIndex()
        self.container = container
        self.storeFailed = failed
        let session = SessionController(container: container, settings: settings, index: index)
        _services = State(initialValue: AppServices(settings: settings, index: index, session: session, router: Router()))
        Bootstrap.run(container.mainContext, force: failed)
        UNUserNotificationCenter.current().delegate = NotificationRelay.shared
        Appearance.apply()
    }

    /// Если база не открылась, приложение работает в памяти и говорит об этом. Файл на диске не трогаем.
    private static func makeContainer() -> (ModelContainer, Bool) {
        // После чистой установки этой папки может не быть.
        try? FileManager.default.createDirectory(at: .applicationSupportDirectory, withIntermediateDirectories: true)
        let schema = Schema(DuneSchema.models)
        if let c = try? ModelContainer(for: schema, configurations: [ModelConfiguration("DuneLift", schema: schema, cloudKitDatabase: .none)]) {
            return (c, false)
        }
        do {
            return (try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)]), true)
        } catch {
            fatalError("Не удалось создать хранилище: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView(storeFailed: storeFailed)
                .withServices()
        }
        .modelContainer(container)
    }
}

enum Appearance {
    static func serif(_ size: CGFloat, _ weight: UIFont.Weight) -> UIFont {
        let base = UIFont.systemFont(ofSize: size, weight: weight)
        guard let d = base.fontDescriptor.withDesign(.serif) else { return base }
        return UIFont(descriptor: d, size: size)
    }

    @MainActor
    static func apply() {
        let ink = UIColor(Theme.textPrimary)
        let nav = UINavigationBarAppearance()
        nav.configureWithOpaqueBackground()
        nav.backgroundColor = UIColor(Theme.bgPrimary)
        nav.shadowColor = .clear
        nav.titleTextAttributes = [.foregroundColor: ink, .font: serif(17, .semibold)]
        nav.largeTitleTextAttributes = [.foregroundColor: ink, .font: serif(33, .bold)]
        UINavigationBar.appearance().standardAppearance = nav
        UINavigationBar.appearance().scrollEdgeAppearance = nav
        UINavigationBar.appearance().compactAppearance = nav

        UITableView.appearance().backgroundColor = .clear
        UITableView.appearance().separatorStyle = .none

        let tab = UITabBarAppearance()
        tab.configureWithOpaqueBackground()
        tab.backgroundColor = UIColor(Theme.bgSurface)
        tab.shadowColor = UIColor(Theme.borderSubtle)
        UITabBar.appearance().standardAppearance = tab
        UITabBar.appearance().scrollEdgeAppearance = tab
    }
}
