import AppKit

/// Borderless full-screen window that shows a frozen screenshot above everything else.
final class OverlayWindow: NSWindow {
    init(screen: NSScreen) {
        super.init(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
        level = .screenSaver
        isOpaque = true
        backgroundColor = .black
        hasShadow = false
        isReleasedWhenClosed = false
        acceptsMouseMovedEvents = true
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        setFrame(screen.frame, display: false)
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    // Keep the window over the menu bar instead of being pushed below it.
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
}

/// Covers every captured display with an overlay view and reports one result (nil on cancel or Esc).
@MainActor
final class OverlaySession<Output> {
    typealias ViewFactory = (_ capture: DisplayCapture, _ finish: @escaping (Output) -> Void) -> NSView

    private let captures: [DisplayCapture]
    private let makeView: ViewFactory
    private var windows: [NSWindow] = []
    private var keyMonitor: Any?
    private var completion: ((Output?) -> Void)?

    init(captures: [DisplayCapture], completion: @escaping (Output?) -> Void, makeView: @escaping ViewFactory) {
        self.captures = captures
        self.completion = completion
        self.makeView = makeView
    }

    func begin() {
        for capture in captures {
            let window = OverlayWindow(screen: capture.screen)
            window.contentView = makeView(capture) { [weak self] output in self?.finish(output) }
            window.orderFrontRegardless()
            windows.append(window)
        }

        NSApp.activate(ignoringOtherApps: true)
        let mouse = NSEvent.mouseLocation
        (windows.first { $0.frame.contains(mouse) } ?? windows.first)?.makeKey()

        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard event.keyCode == 53 else { return event }
            self?.finish(nil)
            return nil
        }
    }

    func cancel() { finish(nil) }

    func finish(_ output: Output?) {
        guard let completion else { return }
        self.completion = nil
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        keyMonitor = nil
        // orderOut rather than close: closing would count as the app's last window closing.
        windows.forEach { $0.orderOut(nil) }
        windows.removeAll()
        completion(output)
    }
}
