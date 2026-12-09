//
//  ReminderFingerprint.swift
//  ThawabForGod
//

import Foundation

/// Everything a refill's requests are drawn from, reduced to the parts that can change them.
///
/// **Why it exists.** A refresh used to clear and re-add the whole window every time — thirty-six
/// requests, thirty-five of them carrying a freshly copied picture — and a refresh runs on every
/// return to the foreground. Most of those refills rebuilt exactly the window that was already
/// pending, because nothing they are drawn from had moved. Comparing this value with the last
/// refill's is what lets `UserNotificationService` tell the two apart: equal means the pending
/// requests are already the right ones, and only a request the system has lost needs adding back.
///
/// It is held in memory and never persisted. A new process starts with none and so refills in
/// full, which is the safe answer for every question a stored one would raise: a new build whose
/// banners are worded differently, a language picked in the Settings app (which relaunches), a
/// window left by an install that no longer exists.
///
/// Two halves, split by **who else reads them**, which is what lets `ReminderRefreshOutcome` say
/// which widgets a change has to reach.
nonisolated struct ReminderFingerprint: Equatable, Sendable {

    /// What only the prayer surfaces are drawn from: where, by which method, which prayers, and
    /// which day the window starts on — so the first refresh of a new day refills, which is what
    /// moves the window, and its notice, a day further out.
    struct Schedule: Equatable, Sendable {
        /// The position in hundredths of a degree, about a kilometre. A live fix wanders by tens
        /// of metres between two foregrounds, and at a kilometre the prayer times move by a few
        /// seconds; refilling thirty-five reminders to move each by a second is the cost this
        /// type exists to avoid, and a reminder that fires two seconds early is not a wrong one.
        let latitude: Int
        let longitude: Int
        let config: CalculationConfig
        let enabledPrayers: Set<Prayer>
        /// A manual place's zone, `nil` for an automatic place.
        let placeTimeZone: String?
        let windowStart: DateComponents
    }

    /// What the Quran widgets read too: how a reminder is worded and drawn, and the device's zone.
    struct Shared: Equatable, Sendable {
        /// `ReminderContentProviding.signature`: language, digits, clock.
        let words: String
        /// `ReminderArtworkProviding.signature`: the accent, and the picture's own version.
        let artwork: String
        let deviceTimeZone: String
    }

    let schedule: Schedule
    let shared: Shared

    /// The per-coordinate step `Schedule` rounds to, in degrees.
    static let coordinateStep = 0.01

    /// - Parameters:
    ///   - deviceTimeZone: the zone an automatic place is planned in. A manual place's own zone,
    ///     when it has one, decides which civil day the window starts on.
    init(
        coordinates: Coordinates,
        inputs: ReminderInputs,
        now: Date,
        deviceTimeZone: TimeZone,
        words: String,
        artwork: String
    ) {
        let planningZone = inputs.timeZone ?? deviceTimeZone

        schedule = Schedule(
            latitude: Self.quantised(coordinates.latitude),
            longitude: Self.quantised(coordinates.longitude),
            config: inputs.config,
            enabledPrayers: inputs.enabledPrayers,
            placeTimeZone: inputs.timeZone?.identifier,
            windowStart: Calendar.gregorian(in: planningZone)
                .dateComponents([.year, .month, .day], from: now)
        )
        shared = Shared(words: words, artwork: artwork, deviceTimeZone: deviceTimeZone.identifier)
    }

    /// An integer, so two readings in the same step compare equal without trusting `Double`'s `==`.
    private static func quantised(_ degrees: Double) -> Int {
        Int((degrees / coordinateStep).rounded())
    }
}

/// What a refresh did, which is what the refresher needs to decide which widgets to reload.
nonisolated enum ReminderRefreshOutcome: Sendable, Equatable {
    /// Nothing the window is drawn from changed since the last refill in this process. The pending
    /// requests were left where they were; any the system had lost were added back.
    case unchanged

    /// The window was rebuilt because *when* changed — the place, the method, the toggles, a new
    /// day — while how a reminder is worded and drawn did not. Only the prayer widgets read that.
    case rescheduled

    /// Rebuilt, or cleared, for any other reason: the first refill of the process, a change of
    /// language, digits, clock, accent or device zone, or permission or position gone. Whatever
    /// else reads those has to hear about it too.
    case rebuilt

    /// The outcome of a refill that moved from `old` to `new`.
    init(from old: ReminderFingerprint?, to new: ReminderFingerprint) {
        if old == new {
            self = .unchanged
        } else if let old, old.shared == new.shared {
            self = .rescheduled
        } else {
            self = .rebuilt
        }
    }
}
