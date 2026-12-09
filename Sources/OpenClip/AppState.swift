import AppKit
import UniformTypeIdentifiers

enum CaptureMode: String, CaseIterable, Identifiable {
    case rectangle, window, fullScreen

    var id: String { rawValue }

    var title: String {
        switch self {
        case .rectangle: "Rectangle"
        case .window: "Window"
        case .fullScreen: "Full screen"
        }
    }

    var symbol: String {
        switch self {
        case .rectangle: "rectangle.dashed"
        case .window: "macwindow"
        case .fullScreen: "display"
        }
    }
}

enum CaptureDelay: Int, CaseIterable, Identifiable {
    case none = 0, three = 3, five = 5, ten = 10

    var id: Int { rawValue }
    var title: String { self == .none ? "No delay" : "\(rawValue) seconds" }
}

@MainActor
final class AppState: ObservableObject {
    private enum Keys {
        static let mode = "captureMode"
        static let delay = "captureDelay"
        static let askedForAccess = "askedForScreenAccess"
        static let saveDirectory = "lastSaveDirectory"
    }

    private let defaults = UserDefaults.standard

    @Published var mode: CaptureMode { didSet { defaults.set(mode.rawValue, forKey: Keys.mode) } }
    @Published var delay: CaptureDelay { didSet { defaults.set(delay.rawValue, forKey: Keys.delay) } }
    @Published private(set) var snip: Snip?
    @Published private(set) var isCapturing = false
    @Published private(set) var status: String?

    weak var window: NSWindow?

    private var captureTask: Task<Void, Never>?
    private var statusTask: Task<Void, Never>?
    private var hud: CountdownHUD?
    /// Cancels the selection overlay on screen; also keeps that overlay alive.
    private var cancelOverlay: (() -> Void)?

    init() {
        mode = defaults.string(forKey: Keys.mode).flatMap(CaptureMode.init(rawValue:)) ?? .rectangle
        delay = CaptureDelay(rawValue: defaults.integer(forKey: Keys.delay)) ?? .none
    }

    // MARK: Capture

    func newSnip() {
        guard !isCapturing, ensureScreenAccess() else { return }
        isCapturing = true
        window?.orderOut(nil)
        let mode = mode, seconds = delay.rawValue
        captureTask = Task { await runCapture(mode: mode, seconds: seconds) }
    }

    func cancelCapture() {
        captureTask?.cancel()
        cancelOverlay?()
    }

    private func runCapture(mode: CaptureMode, seconds: Int) async {
        if seconds > 0 {
            let hud = CountdownHUD { [weak self] in self?.cancelCapture() }
            self.hud = hud
            hud.show()
            for remaining in stride(from: seconds, through: 1, by: -1) {
                hud.update(remaining)
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                if Task.isCancelled { return finish(nil) }
            }
            hud.hide()
            self.hud = nil
        } else {
            // Let the main window finish disappearing before we look at the screen.
            try? await Task.sleep(nanoseconds: 150_000_000)
        }
        if Task.isCancelled { return finish(nil) }

        do {
            let screens = mode == .fullScreen ? [screenUnderMouse()].compactMap { $0 } : NSScreen.screens
            var windows: [PickableWindow] = []
            if mode == .window { windows = try await ScreenCapturer.pickableWindows() }
            let captures = try await ScreenCapturer.capture(screens: screens)
            if Task.isCancelled { return finish(nil) }

            switch mode {
            case .fullScreen:
                finish(captures.first?.snip)
            case .rectangle:
                let session = OverlaySession<Snip>(captures: captures, completion: { [weak self] snip in
                    self?.finish(snip)
                }, makeView: { capture, pick in
                    let view = RegionSelectionView(capture: capture)
                    view.onSelect = pick
                    return view
                })
                cancelOverlay = { session.cancel() }
                session.begin()
            case .window:
                let picker = WindowPicker(windows: windows)
                cancelOverlay = { picker.cancel() }
                picker.begin(captures: captures) { [weak self] picked in
                    if let picked { self?.captureWindow(picked) } else { self?.finish(nil) }
                }
            }
        } catch {
            finish(nil)
            NSAlert(error: error).runModal()
        }
    }

    private func captureWindow(_ window: PickableWindow) {
        cancelOverlay = nil
        captureTask = Task {
            do {
                let snip = try await ScreenCapturer.captureWindow(window.scWindow)
                finish(Task.isCancelled ? nil : snip)
            } catch {
                finish(nil)
                NSAlert(error: error).runModal()
            }
        }
    }

    private func finish(_ snip: Snip?) {
        guard isCapturing else { return }
        isCapturing = false
        hud?.hide()
        hud = nil
        cancelOverlay = nil
        captureTask = nil
        if let snip { self.snip = snip }
        showWindow()
    }

    func showWindow() {
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func screenUnderMouse() -> NSScreen? {
        let mouse = NSEvent.mouseLocation
        return NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main
    }

    // MARK: Screen recording permission

    private func ensureScreenAccess() -> Bool {
        if CGPreflightScreenCaptureAccess() { return true }
        // Always ask macOS so this exact build is listed in System Settings. It only shows its own
        // prompt the first time it sees the build; after that we explain where to turn access on.
        let askedBefore = defaults.bool(forKey: Keys.askedForAccess)
        defaults.set(true, forKey: Keys.askedForAccess)
        if !CGRequestScreenCaptureAccess(), askedBefore { showPermissionAlert() }
        return false
    }

    private func showPermissionAlert() {
        let alert = NSAlert()
        alert.messageText = "OpenClip needs permission to record your screen"
        alert.informativeText = "Turn on OpenClip under System Settings ▸ Privacy & Security ▸ Screen & System Audio Recording, then reopen OpenClip."
        alert.addButton(withTitle: "Open System Settings")
        alert.addButton(withTitle: "Cancel")
        if alert.runModal() == .alertFirstButtonReturn,
           let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
            NSWorkspace.shared.open(url)
        }
    }

    // MARK: Copy & save

    func copy() {
        guard let snip, let png = snip.pngData() else { return }
        let item = NSPasteboardItem()
        item.setData(png, forType: .png)
        if let tiff = snip.nsImage.tiffRepresentation { item.setData(tiff, forType: .tiff) }
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.writeObjects([item])
        flash("Copied to clipboard")
    }

    func save() {
        guard let snip else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png, .jpeg]
        panel.canCreateDirectories = true
        panel.nameFieldStringValue = Self.defaultFileName()
        panel.directoryURL = defaults.url(forKey: Keys.saveDirectory)
            ?? FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask).first

        let handle: (NSApplication.ModalResponse) -> Void = { [weak self] response in
            guard response == .OK, let url = panel.url else { return }
            self?.write(snip, to: url)
        }
        if let window, window.isVisible {
            panel.beginSheetModal(for: window, completionHandler: handle)
        } else {
            panel.begin(completionHandler: handle)
        }
    }

    private func write(_ snip: Snip, to url: URL) {
        let isJPEG = ["jpg", "jpeg"].contains(url.pathExtension.lowercased())
        guard let data = isJPEG ? snip.jpegData() : snip.pngData() else { return }
        do {
            try data.write(to: url, options: .atomic)
            defaults.set(url.deletingLastPathComponent(), forKey: Keys.saveDirectory)
            flash("Saved \(url.lastPathComponent)")
        } catch {
            NSAlert(error: error).runModal()
        }
    }

    nonisolated static func defaultFileName(date: Date = Date()) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd 'at' HH.mm.ss"
        return "OpenClip \(formatter.string(from: date)).png"
    }

    private func flash(_ text: String) {
        status = text
        statusTask?.cancel()
        statusTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 2_500_000_000)
            if !Task.isCancelled { self?.status = nil }
        }
    }
}
