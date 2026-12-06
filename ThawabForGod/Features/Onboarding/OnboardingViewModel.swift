//
//  OnboardingViewModel.swift
//  ThawabForGod
//

import Foundation
import Observation

/// Drives the first run: which screen is showing, what the user has answered, and what gets
/// persisted at the end.
///
/// The guiding rule from the plan is that **no permission is ever load-bearing**. Every path
/// through here reaches `.done`, whether the user grants location, refuses it and types
/// coordinates, or skips both screens outright.
@Observable
@MainActor
final class OnboardingViewModel {
    private(set) var state: OnboardingState

    /// Set while a permission prompt is in flight, so the button can disable itself rather
    /// than let a second tap strand the first request.
    private(set) var isRequestingPermission = false

    /// Raw text from the manual-entry fields, kept as typed so a half-finished number is not
    /// thrown away mid-keystroke. Parsed on submit.
    var manualLatitude = ""
    var manualLongitude = ""

    /// The pages this run shows, from the catalog: the full run, or What's New.
    let pages: [OnboardingPage]

    /// Which page is on screen. `OnboardingFlow` binds to it; the coordinator moves it for a jump
    /// or a resume. Leaving a permission page unanswered records it as skipped, which is what the
    /// old Skip button did.
    var pageIndex: Int {
        didSet {
            guard pages.indices.contains(pageIndex) else { return }
            if pages.indices.contains(oldValue), oldValue != pageIndex {
                markUnansweredAsSkipped(pages[oldValue].kind)
            }
            state.pageID = pages[pageIndex].id
        }
    }

    /// The page on screen.
    var currentPage: OnboardingPage? {
        pages.indices.contains(pageIndex) ? pages[pageIndex] : nil
    }

    /// Whether this run is What's New, which writes no calculation or position on the way out.
    let isWhatsNew: Bool

    /// The cities the location step offers as chips: the reader's region's largest, from the
    /// bundled list, or the app's original five where the list has none for the region. The full
    /// list is searched in the Prayer Settings sheet (T11); onboarding is one question among many.
    let cityChoices: [OfflineCity]

    /// The city to select for a reader whose region makes one the obvious guess.
    let preselectedCity: OfflineCity?

    /// Whether the location step shows the latitude and longitude fields: after *Other*, or when
    /// no city applies.
    var showsManualCoordinates = false

    /// The live previews' world: draft managers over an in-memory store. `nil` in tests that do
    /// not draw, and then the selectors below only update the draft.
    let preview: OnboardingPreviewEnvironment?

    /// The language the reader tapped but the app is not running in — what the relaunch sheet
    /// is about. `nil` when no switch is being considered.
    var pendingLanguage: AppLanguage?

    /// The language the process is running in: the system's choice, never the app's (D4).
    let currentLanguage: AppLanguage

    /// The icon on the Home Screen now, for the picker's starting selection.
    let currentAppIcon: AppIconChoice

    /// Whether the theme step offers icons: iOS and iPadOS, not the Mac.
    let supportsAppIcons: Bool

    @ObservationIgnored private let locationService: any LocationService
    @ObservationIgnored private let notificationService: any NotificationService
    @ObservationIgnored private let completeOnboarding: CompleteOnboardingUseCase
    @ObservationIgnored private let tips: any OnboardingTipReporting
    @ObservationIgnored private let repository: (any OnboardingRepositoring)?

    /// - Parameters:
    ///   - catalog: the pages; `NoorOnboardingCatalog` in the app.
    ///   - platform: which of the catalog's lists to show.
    ///   - seenVersion: 0 for the full run, the reader's version for What's New.
    ///   - repository: where the resume page is read from and saved to.
    ///   - cities: the bundled city list the location step offers from.
    init(
        locationService: any LocationService,
        notificationService: any NotificationService,
        completeOnboarding: CompleteOnboardingUseCase,
        tips: any OnboardingTipReporting = OnboardingTipReporter(),
        locale: Locale = .autoupdatingCurrent,
        cities: any OfflineCityRepositoring = BundledOfflineCityRepository(),
        catalog: any OnboardingCatalog = NoorOnboardingCatalog(),
        platform: OnboardingPlatform = .phone,
        seenVersion: Int = 0,
        repository: (any OnboardingRepositoring)? = nil,
        preview: OnboardingPreviewEnvironment? = nil,
        currentLanguage: AppLanguage = .current(),
        currentAppIcon: AppIconChoice = .default,
        supportsAppIcons: Bool = false
    ) {
        self.preview = preview
        self.supportsAppIcons = supportsAppIcons
        self.currentLanguage = currentLanguage
        self.currentAppIcon = currentAppIcon
        self.locationService = locationService
        self.notificationService = notificationService
        self.completeOnboarding = completeOnboarding
        self.tips = tips
        self.repository = repository
        self.state = OnboardingState(
            config: CalculationConfig(
                method: .recommended(for: locale),
                madhab: .shafi
            )
        )
        let pages = catalog.pages(for: platform, seenVersion: seenVersion)
        self.pages = pages
        self.isWhatsNew = seenVersion > 0
        self.cityChoices = cities.suggestions(for: locale)
        self.preselectedCity = cities.preselected(for: locale)

        // Resume where the run left off before the relaunch, if that page is in this run.
        let resumed = repository?.resumePageID.flatMap { id in pages.firstIndex { $0.id == id } }
        self.pageIndex = resumed ?? 0
        state.pageID = pages.indices.contains(pageIndex) ? pages[pageIndex].id : nil
    }

    // MARK: Step machine

    var step: OnboardingStep { state.step }

    var isFinished: Bool { state.step == .done }

    var canGoBack: Bool { state.step.previous != nil }

    /// Moves to the next screen, finishing if this was the last one.
    func advance() {
        guard let next = state.step.next else { return }

        if next == .done {
            finish()
        } else {
            state.step = next
        }
    }

    func back() {
        guard let previous = state.step.previous else { return }
        state.step = previous
    }

    /// Steps past a permission screen without answering it.
    func skip() {
        guard state.step.isSkippable else { return }

        switch state.step {
        case .location where state.location == .notRequested:
            state.location = .skipped
        case .notifications where state.notifications == .notRequested:
            state.notifications = .skipped
        default:
            break
        }

        advance()
    }

    // MARK: Pages

    /// Moves to a page by its catalog id. Unknown ids are ignored.
    func jump(to pageID: String) {
        guard let index = pages.firstIndex(where: { $0.id == pageID }) else { return }
        pageIndex = index
    }

    /// Remembers the page on screen, for a run about to leave for the Settings app (which may
    /// relaunch the process). Cleared when the run finishes.
    func saveResumePoint() {
        guard let id = currentPage?.id else { return }
        repository?.saveResumePage(id)
    }

    /// The flow ended — completed, or skipped from any page. Either way the app opens: no
    /// permission is load-bearing, and skipping is not refusing.
    func finishFlow(_ result: OnboardingResult) {
        guard !isFinished else { return }
        markUnansweredAsSkipped(.location)
        markUnansweredAsSkipped(.notifications)
        finish()
    }

    private func markUnansweredAsSkipped(_ kind: OnboardingPageKind) {
        switch kind {
        case .location where state.location == .notRequested:
            state.location = .skipped
        case .notifications where state.notifications == .notRequested:
            state.notifications = .skipped
        default:
            break
        }
    }

    // MARK: Permissions

    /// Asks for location, and on success reads a position straight away so the manual-entry
    /// fallback is never shown to a user who has already granted access.
    func requestLocationPermission() async {
        guard !isRequestingPermission else { return }
        isRequestingPermission = true
        defer { isRequestingPermission = false }

        let outcome = await locationService.requestWhenInUseAuthorization()

        guard outcome == .authorized else {
            state.location = .denied
            offerCityFallback()
            return
        }

        state.location = .granted
        // A granted permission that yields no fix is still a granted permission — the user
        // can supply coordinates by hand, and the app carries on either way.
        state.coordinates = try? await locationService.currentCoordinates()
        if state.coordinates == nil { offerCityFallback() }
    }

    /// With no position from the device, the city list takes over (plan D7). A reader in a
    /// region with an obvious city gets it selected — shown, with a check, and changeable — the
    /// way the method step shows its regional preselection; anyone else gets the list with
    /// nothing chosen, and *Other* opens the coordinate fields.
    private func offerCityFallback() {
        if let preselectedCity, state.draft.city == nil, !state.hasLocation {
            state.draft.set(city: preselectedCity)
        }
    }

    // MARK: Cities

    func select(city: OfflineCity) {
        state.draft.set(city: city)
        showsManualCoordinates = false
    }

    /// *Other*: type coordinates instead.
    func chooseManualCoordinates() {
        showsManualCoordinates = true
    }

    // MARK: Settings phase (O4)

    /// What each control shows: the reader's choice if they made one, otherwise what is in
    /// effect now — the preview managers were seeded from it.
    var numberSystem: NumberSystem {
        state.draft.numberSystem ?? preview?.localization.numberSystem ?? .preferred(for: currentLanguage)
    }

    var clockFormat: ClockFormat {
        state.draft.clockFormat ?? preview?.localization.clockFormat ?? .fallback
    }

    var appearance: AppearanceOverride {
        state.draft.appearance ?? preview?.theme.appearance ?? .fallback
    }

    var accent: AccentPalette {
        state.draft.accent ?? preview?.theme.accent ?? .fallback
    }

    var appIcon: AppIconChoice {
        state.draft.appIcon ?? currentAppIcon
    }

    func select(numberSystem: NumberSystem) {
        state.draft.set(numberSystem: numberSystem)
        preview?.apply(numberSystem: numberSystem)
    }

    func select(clockFormat: ClockFormat) {
        state.draft.set(clockFormat: clockFormat)
        preview?.apply(clockFormat: clockFormat)
    }

    func select(appearance: AppearanceOverride) {
        state.draft.set(appearance: appearance)
        preview?.apply(appearance: appearance)
    }

    func select(accent: AccentPalette) {
        state.draft.set(accent: accent)
        preview?.apply(accent: accent)
    }

    func select(appIcon: AppIconChoice) {
        state.draft.set(appIcon: appIcon)
    }

    /// The reader tapped a language card. Their own language does nothing; the other one mirrors
    /// the mini Home into its direction and opens the relaunch sheet. Nothing is stored: the
    /// language is the system's (D4), so the most this app can do is send them to it.
    func consider(language: AppLanguage) {
        guard language != currentLanguage else {
            cancelLanguageSwitch()
            return
        }
        pendingLanguage = language
        preview?.previewLanguage(language)
    }

    func cancelLanguageSwitch() {
        pendingLanguage = nil
        preview?.previewLanguage(nil)
    }

    // MARK: Login item (Mac)

    var launchesAtLogin: Bool {
        state.draft.launchAtLogin ?? false
    }

    func setLaunchAtLogin(_ isEnabled: Bool) {
        state.draft.set(launchAtLogin: isEnabled)
    }

    func requestNotificationPermission() async {
        guard !isRequestingPermission else { return }
        isRequestingPermission = true
        defer { isRequestingPermission = false }

        state.notifications = await notificationService.requestAuthorization() == .authorized
            ? .granted
            : .denied
    }

    // MARK: Manual location

    /// Whether what has been typed so far is a real point on the globe.
    var manualCoordinatesAreValid: Bool {
        parsedManualCoordinates != nil
    }

    private var parsedManualCoordinates: Coordinates? {
        guard let latitude = Double(manualLatitude.trimmingCharacters(in: .whitespaces)),
              let longitude = Double(manualLongitude.trimmingCharacters(in: .whitespaces)),
              (-90...90).contains(latitude),
              (-180...180).contains(longitude) else {
            return nil
        }

        return Coordinates(latitude: latitude, longitude: longitude)
    }

    /// Accepts typed coordinates. Returns whether they were usable, so the view can keep the
    /// user on the field instead of silently doing nothing.
    @discardableResult
    func applyManualCoordinates() -> Bool {
        guard let coordinates = parsedManualCoordinates else { return false }

        state.coordinates = coordinates
        return true
    }

    // MARK: Calculation choices

    func select(method: PrayerCalculationMethod) {
        state.config.method = method
    }

    func select(madhab: AsrMadhab) {
        state.config.madhab = madhab
    }

    // MARK: Finishing

    private func finish() {
        completeOnboarding(state: state, isWhatsNew: isWhatsNew)

        // Only recordable at this instant, so it is donated even though the tip it feeds is
        // not on screen anywhere yet — see `OnboardingTips`.
        tips.onboardingCompleted()

        state.step = .done
    }
}
