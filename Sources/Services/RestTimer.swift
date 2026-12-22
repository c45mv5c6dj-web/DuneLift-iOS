import Foundation
import Observation
import UserNotifications

@Observable
final class RestTimer {
    private(set) var endDate: Date?
    private(set) var total: Int = 0
    private(set) var title: String = ""
    /// Растёт при каждом завершении отдыха: триггер для haptic.
    private(set) var finishedTick = 0
    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored var notificationsEnabled = true

    private static let requestID = "dunelift.rest"

    var isRunning: Bool { endDate != nil }

    func remaining(at date: Date) -> Int {
        guard let endDate else { return 0 }
        return max(0, Int(endDate.timeIntervalSince(date).rounded(.up)))
    }

    @MainActor
    func start(seconds: Int, title: String) {
        guard seconds > 0 else { return }
        total = seconds
        self.title = title
        endDate = Date.now.addingTimeInterval(Double(seconds))
        arm()
    }

    @MainActor
    func adjust(_ delta: Int) {
        guard let endDate else { return }
        let next = endDate.addingTimeInterval(Double(delta))
        if next <= .now {
            finish()
        } else {
            self.endDate = next
            total = max(total + delta, remaining(at: .now))
            arm()
        }
    }

    @MainActor
    func stop() {
        task?.cancel()
        endDate = nil
        Self.cancelNotification()
    }

    /// Возврат из фона: отдых мог закончиться, пока приложение спало.
    @MainActor
    func refresh() {
        if let endDate, endDate <= .now { finish() }
    }

    @MainActor
    private func finish() {
        task?.cancel()
        endDate = nil
        finishedTick += 1
    }

    @MainActor
    private func arm() {
        task?.cancel()
        guard let endDate else { return }
        let interval = max(0.1, endDate.timeIntervalSinceNow)
        if notificationsEnabled { Self.schedule(after: interval, title: title) }
        task = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(interval))
            guard !Task.isCancelled else { return }
            self?.finish()
        }
    }

    // MARK: Уведомления

    static func requestPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    private static func schedule(after seconds: Double, title: String) {
        let content = UNMutableNotificationContent()
        content.title = "Отдых окончен"
        content.body = title.isEmpty ? "Пора делать следующий подход." : "Следующий подход: \(title)"
        content.sound = .default
        content.interruptionLevel = .active
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, seconds), repeats: false)
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [requestID])
        center.add(UNNotificationRequest(identifier: requestID, content: content, trigger: trigger))
    }

    private static func cancelNotification() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [requestID])
    }
}

/// В открытом приложении уведомление звучит, но не закрывает экран баннером.
final class NotificationRelay: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationRelay()

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.sound])
    }
}
