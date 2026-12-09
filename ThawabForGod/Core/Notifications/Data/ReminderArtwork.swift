//
//  ReminderArtwork.swift
//  ThawabForGod
//

import SwiftUI

/// The prayer's symbol on the prayer's own light, as a JPEG a notification can carry.
///
/// A collapsed banner cannot be drawn by this app — iOS renders it, and the only thing it will
/// take from us beyond three lines of text is one attachment, shown as a thumbnail on the trailing
/// side. So the thumbnail is the whole of the banner's design, and it is worth making it say
/// something: the symbol identifies the prayer at a glance, and the `DayRamp` stop behind it puts
/// Fajr's blue and Maghrib's rose on the screen at the hour they belong to.
///
/// **Rendered, not bundled.** Six static images would be six files that do not know the reader's
/// accent, and would have to be redrawn by hand every time the ramp moves. `ImageRenderer` over
/// the same `DayRampBackground` the widget and the Home card use means there is one drawing of a
/// prayer's light in this project, not three.
///
/// **Rendered once.** The render is cached in the App Group container under a name carrying the
/// prayer and the accent, so a refresh that schedules fifty reminders renders at most five images,
/// and the next refresh renders none.
///
/// **Copied per call**, which is the trap this type exists to absorb: `UNNotificationAttachment`
/// *moves* its file into the system's attachment store. Handing the cached file to fifty requests
/// would work once and fail silently forty-nine times, and the symptom — the first prayer of the
/// window having a picture and the rest not — is a hard one to go looking for. So every call
/// returns a fresh copy in the temporary directory; the cheap half repeats and the expensive half
/// does not.
@MainActor
final class ReminderArtwork: ReminderArtworkProviding {

    private let settingsStore: any SettingsStore
    private let fileManager: FileManager

    /// The size the tile is *laid out* at, in points. The lattice behind the symbol is drawn at a
    /// fixed pitch (`DayRampBackground`), so this is what decides how many cells the thumbnail
    /// shows, and it stays where the design put it whatever size the file is written at.
    private let side: CGFloat = 256

    /// The size the tile is *written* at, in pixels: 64 points at 3×.
    ///
    /// A banner draws its thumbnail at under forty points, so this leaves headroom for the larger
    /// renditions — a Mac's notification, a mirrored one on a watch — without paying for a picture
    /// nobody sees. It used to be the whole 256-point layout at 3×, a 768-pixel PNG of about
    /// 750 KB, copied once per reminder: a refill wrote some twenty-five megabytes to show
    /// thirty-five thumbnails.
    private static let pixels: CGFloat = 192

    /// Part of the cache's path. Bump it whenever the drawing or its encoding changes, so the
    /// files written by an earlier build are swept rather than served — see `cacheDirectory`.
    private static let version = "v2"

    /// Resolved once per process: the container lookup and the directory check are file-system
    /// round trips that answer the same way every time.
    private var directory: URL??

    init(settingsStore: any SettingsStore, fileManager: FileManager = .default) {
        self.settingsStore = settingsStore
        self.fileManager = fileManager
    }

    func artwork(for prayer: Prayer) -> URL? {
        guard let cached = cachedImage(for: prayer) else { return nil }

        return copyForAttachment(cached)
    }

    var signature: String {
        "\(accent.rawValue)-\(Self.version)"
    }

    // MARK: The cache

    private var accent: AccentPalette {
        settingsStore.string(for: .accentPalette)
            .flatMap(AccentPalette.init(rawValue:)) ?? .fallback
    }

    /// The rendered file, drawing it first if it is not there.
    ///
    /// Keyed on the accent as well as the prayer, so changing the accent does not silently go on
    /// serving the old one — and so the stale files of an accent the reader has moved off are
    /// five small JPEGs rather than a leak worth managing.
    private func cachedImage(for prayer: Prayer) -> URL? {
        guard let directory = cacheDirectory() else { return nil }

        let url = directory.appendingPathComponent("\(prayer.rawValue)-\(accent.rawValue).jpg")

        if fileManager.fileExists(atPath: url.path) { return url }

        guard let data = render(prayer) else { return nil }

        return (try? data.write(to: url, options: .atomic)) == nil ? nil : url
    }

    /// Inside the App Group rather than the app's own Caches, so the container is the same one
    /// every other shared thing lives in and there is one place to look when a stale image is
    /// being served.
    ///
    /// One folder per `version`, and on first use every other entry beside it goes: the
    /// 768-pixel PNGs of the first version are three-quarters of a megabyte each, and nothing
    /// would ever read them again.
    private func cacheDirectory() -> URL? {
        if let directory { return directory }

        let resolved = resolveCacheDirectory()
        directory = .some(resolved)
        return resolved
    }

    private func resolveCacheDirectory() -> URL? {
        guard let container = fileManager.containerURL(
            forSecurityApplicationGroupIdentifier: SharedDefaults.groupIdentifier
        ) else {
            return nil
        }

        let root = container.appendingPathComponent("ReminderArtwork", isDirectory: true)
        let directory = root.appendingPathComponent(Self.version, isDirectory: true)

        let stale = (try? fileManager.contentsOfDirectory(atPath: root.path)) ?? []
        for name in stale where name != Self.version {
            try? fileManager.removeItem(at: root.appendingPathComponent(name))
        }

        try? fileManager.createDirectory(at: directory, withIntermediateDirectories: true)

        return fileManager.fileExists(atPath: directory.path) ? directory : nil
    }

    // MARK: Drawing

    /// JPEG rather than PNG. The tile is opaque edge to edge — the ramp fills it — so there is no
    /// transparency for PNG to keep, and a gradient is exactly what JPEG is good at: a fraction
    /// of the size at a quality nobody can tell apart at thumbnail size.
    /// `UNNotificationAttachment` takes JPEG, and reads the type from the file's extension.
    private func render(_ prayer: Prayer) -> Data? {
        let renderer = ImageRenderer(content: ArtworkTile(prayer: prayer, accent: accent, side: side))

        // Laid out at `side` points and written at `pixels`: the scale is the ratio, so the
        // drawing is the designed one, only sampled more coarsely.
        renderer.scale = Self.pixels / side

        #if os(macOS)
        guard let image = renderer.nsImage,
              let tiff = image.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiff) else {
            return nil
        }

        return bitmap.representation(using: .jpeg, properties: [.compressionFactor: Self.quality])
        #else
        return renderer.uiImage?.jpegData(compressionQuality: Self.quality)
        #endif
    }

    private static let quality: CGFloat = 0.85

    /// A fresh file for the caller to hand to `UNNotificationAttachment`, which will take it.
    ///
    /// A UUID in the name because two requests can be in flight in the same millisecond and the
    /// second one finding the first one's file already there would be a race for a picture.
    private func copyForAttachment(_ source: URL) -> URL? {
        let destination = fileManager.temporaryDirectory
            .appendingPathComponent("reminder-\(UUID().uuidString).jpg")

        do {
            try fileManager.copyItem(at: source, to: destination)
            return destination
        } catch {
            return nil
        }
    }
}

/// What gets drawn: the prayer's light, the lattice, and its symbol over both.
///
/// `DayRampBackground` rather than a flat colour, so the thumbnail is recognisably the same object
/// as the Home card and the widget behind it. Square, because a banner thumbnail is square and a
/// rectangle would be centre-cropped to one anyway.
private struct ArtworkTile: View {
    let prayer: Prayer
    let accent: AccentPalette
    let side: CGFloat

    var body: some View {
        // The ramp inverts the palette — see `Theme.onDayRamp` — which is what makes the symbol
        // legible over Dhuhr's amber as well as over Isha's near-black.
        let theme = Theme(accent: accent).onDayRamp

        return Image(systemName: prayer.symbol)
            .font(.system(size: side * 0.42))
            .foregroundStyle(theme.textPrimary)
            .frame(width: side, height: side)
            .background { DayRampBackground(stop: DayRamp.stop(for: prayer)) }
    }
}
