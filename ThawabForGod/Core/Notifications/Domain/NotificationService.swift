//
//  NotificationService.swift
//  ThawabForGod
//

import Foundation

/// Where the app stands with notification permission.
nonisolated enum NotificationAuthorization: Sendable, Equatable {
    case notDetermined
    case denied
    /// Granted in some form — including provisional, which still lets reminders arrive.
    case authorized
}

/// Notification permission, and the rolling window of prayer reminders.
///
/// One protocol for both because they are one decision: there is nothing to schedule without
/// permission, and no reason to hold permission without scheduling. Keeping them together also
/// keeps this the single place the app asks — onboarding prompts through here, Settings reads
/// the status through here, and nothing else touches the notification centre.
///
/// The status is the app's own three-case enum rather than `UNAuthorizationStatus`: Domain does
/// not import UserNotifications, and callers only ever branch on the three outcomes.
@MainActor
protocol NotificationService: AnyObject {
    func authorizationStatus() async -> NotificationAuthorization

    /// Prompts for alert, sound and badge, and resolves once the user has answered.
    ///
    /// A refusal comes back as `.denied` rather than an error — the app must stay usable
    /// without reminders.
    @discardableResult
    func requestAuthorization() async -> NotificationAuthorization

    /// Brings the pending window up to date: recompute, and — when anything it is drawn from has
    /// changed since the last refill — clear and refill. When nothing has, only the requests the
    /// system no longer holds are added back (`ReminderFingerprint`).
    ///
    /// Safe to call as often as anything likes — on launch, on returning to the foreground,
    /// after any change in Settings. Reminders carry stable identifiers, so a re-add replaces
    /// rather than duplicates and the pending set converges on the same answer however many
    /// refreshes overlap.
    ///
    /// Silent about failure by design. A refresh that cannot run — permission refused, position
    /// unknown — leaves the user with no reminders, which is the correct outcome and not
    /// something to interrupt them about.
    ///
    /// - Returns: what changed, so the caller can reload only the widgets that read it.
    @discardableResult
    func refreshSchedule() async -> ReminderRefreshOutcome

    /// Drops every pending reminder and the window-ending notice, and nothing else the app has
    /// pending. What a refusal, or a revoked permission, leaves behind.
    ///
    /// `async` because "only ours" has to be read from the notification centre first.
    func cancelAll() async
}
