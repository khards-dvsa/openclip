import AppKit
import ScreenCaptureKit

struct DisplayCapture {
    let screen: NSScreen
    let snip: Snip
}

enum CaptureError: LocalizedError {
    case noDisplay

    var errorDescription: String? { "No display could be captured." }
}

extension NSScreen {
    var displayID: CGDirectDisplayID? {
        (deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value
    }
}

enum ScreenCapturer {
    /// Captures the given screens at native resolution, leaving OpenClip's own windows out.
    @MainActor
    static func capture(screens: [NSScreen]) async throws -> [DisplayCapture] {
        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
        let pid = ProcessInfo.processInfo.processIdentifier
        let ownApps = content.applications.filter { $0.processID == pid }

        var captures: [DisplayCapture] = []
        for screen in screens {
            guard let id = screen.displayID,
                  let display = content.displays.first(where: { $0.displayID == id }) else { continue }

            let filter = SCContentFilter(display: display, excludingApplications: ownApps, exceptingWindows: [])
            let pixelScale = CGFloat(SCShareableContent.info(for: filter).pointPixelScale)

            let config = SCStreamConfiguration()
            config.width = Int((CGFloat(display.width) * pixelScale).rounded())
            config.height = Int((CGFloat(display.height) * pixelScale).rounded())
            config.showsCursor = false

            let image = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config)
            let scale = CGFloat(image.width) / screen.frame.width
            captures.append(DisplayCapture(screen: screen, snip: Snip(image: image, scale: scale)))
        }

        guard !captures.isEmpty else { throw CaptureError.noDisplay }
        return captures
    }

    /// Visible, ordinary app windows (not OpenClip's own), frontmost first.
    @MainActor
    static func pickableWindows() async throws -> [PickableWindow] {
        let content = try await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: true)
        guard let primaryHeight = NSScreen.screens.first?.frame.height else { return [] }
        let pid = ProcessInfo.processInfo.processIdentifier

        // ScreenCaptureKit makes no ordering promise; CGWindowList is front to back.
        let stacking = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
        var rank: [CGWindowID: Int] = [:]
        for (index, info) in stacking.enumerated() {
            if let id = info[kCGWindowNumber as String] as? CGWindowID { rank[id] = index }
        }

        return content.windows
            .filter { window in
                guard let app = window.owningApplication else { return false }
                return window.windowLayer == 0 && window.isOnScreen && app.processID != pid
                    && window.frame.width >= 40 && window.frame.height >= 40
            }
            .sorted { (rank[$0.windowID] ?? .max) < (rank[$1.windowID] ?? .max) }
            .map {
                PickableWindow(scWindow: $0,
                               frame: SelectionGeometry.appKitFrame(fromDisplayFrame: $0.frame,
                                                                    primaryScreenHeight: primaryHeight))
            }
    }

    /// Captures one whole window, including parts hidden behind other windows.
    static func captureWindow(_ window: SCWindow) async throws -> Snip {
        let filter = SCContentFilter(desktopIndependentWindow: window)
        let pixelScale = CGFloat(SCShareableContent.info(for: filter).pointPixelScale)

        let config = SCStreamConfiguration()
        config.width = Int((window.frame.width * pixelScale).rounded())
        config.height = Int((window.frame.height * pixelScale).rounded())
        config.showsCursor = false
        config.ignoreShadowsSingleWindow = true

        let image = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config)
        return Snip(image: image, scale: CGFloat(image.width) / window.frame.width)
    }
}
