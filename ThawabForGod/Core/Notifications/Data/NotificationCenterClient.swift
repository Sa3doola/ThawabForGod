//
//  NotificationCenterClient.swift
//  ThawabForGod
//

import Foundation
import UserNotifications

/// The slice of `UNUserNotificationCenter` this app actually uses.
///
/// It names UserNotifications types, so it is infrastructure rather than Domain — the same
/// judgement `CorpusDatabaseProviding` makes about naming a GRDB type, and only the Data layer
/// may depend on it.
///
/// It exists so the scheduler can be tested at all. `UNUserNotificationCenter.current()` is a
/// process-wide singleton wired to the real notification system: a test that used it would
/// leave requests pending on the machine, behave differently depending on whether the test host
/// had been granted permission, and interfere with any other test doing the same.
///
/// `@MainActor` to match the service above it — see `UserNotificationService` for why that is
/// the right isolation rather than a habit.
@MainActor
protocol NotificationCenterClient {
    func authorizationStatus() async -> UNAuthorizationStatus

    func requestAuthorization(options: UNAuthorizationOptions) async throws -> Bool

    func add(_ request: UNNotificationRequest) async throws

    /// Declares the notification kinds this app delivers.
    ///
    /// Here rather than in a launch-time call to `UNUserNotificationCenter` for the reason
    /// everything else in this protocol is: it is the one seam that touches the real centre, and
    /// a registration that bypassed it would be a piece of behaviour no test could assert.
    func setCategories(_ categories: Set<UNNotificationCategory>)

    /// The identifiers of everything still waiting to fire — this app's, whatever scheduled them.
    func pendingRequestIdentifiers() async -> [String]

    /// Removes the named pending requests and nothing else.
    ///
    /// There is deliberately no remove-all here. The reminders share the app's pending set with
    /// whatever else the app ever schedules, and wiping all of it to rebuild one slice would erase
    /// the rest (PLAN §3.4). Callers name what they own.
    func removePendingRequests(withIdentifiers identifiers: [String])
}

/// The real notification centre.
///
/// A pass-through with nothing to test, which is the point: every decision worth making sits
/// above it, and this file is the only place `UNUserNotificationCenter` is spoken to. Its async
/// API needs no bridging — the completion-handler variants are not used anywhere here.
@MainActor
struct UserNotificationCenterClient: NotificationCenterClient {
    private let center: UNUserNotificationCenter

    init(center: UNUserNotificationCenter = .current()) {
        self.center = center
    }

    func authorizationStatus() async -> UNAuthorizationStatus {
        await center.notificationSettings().authorizationStatus
    }

    func requestAuthorization(options: UNAuthorizationOptions) async throws -> Bool {
        try await center.requestAuthorization(options: options)
    }

    func add(_ request: UNNotificationRequest) async throws {
        try await center.add(request)
    }

    func pendingRequestIdentifiers() async -> [String] {
        await center.pendingNotificationRequests().map(\.identifier)
    }

    func setCategories(_ categories: Set<UNNotificationCategory>) {
        center.setNotificationCategories(categories)
    }

    func removePendingRequests(withIdentifiers identifiers: [String]) {
        // Pending only. Delivered notifications are the user's to clear — wiping the ones they
        // have not read yet because the app happened to reopen would lose them information.
        center.removePendingNotificationRequests(withIdentifiers: identifiers)
    }
}
