import AppKit
import ScreenCaptureKit

struct PickableWindow {
    let scWindow: SCWindow
    /// Frame in AppKit screen coordinates (origin at the bottom-left of the primary display).
    let frame: CGRect
}

/// Dimmed screenshot that outlines whichever window the pointer is over.
private final class WindowPickerView: FrozenScreenView {
    private let hintBadge = BadgeView()

    init(capture: DisplayCapture) {
        super.init(capture: capture, borderColor: .controlAccentColor, borderWidth: 4)
        hintBadge.text = "Click a window to capture it  ·  Esc to cancel"
        addSubview(hintBadge)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func layout() {
        super.layout()
        hintBadge.setFrameOrigin(NSPoint(x: bounds.midX - hintBadge.frame.width / 2,
                                         y: bounds.maxY - 90))
    }

    /// `frame` is in AppKit screen coordinates; only the part on this display is drawn.
    func show(_ frame: CGRect?) {
        guard let frame else { return setHighlight(nil) }
        let local = frame.offsetBy(dx: -capture.screen.frame.minX, dy: -capture.screen.frame.minY)
            .intersection(bounds)
        setHighlight(local.isNull || local.isEmpty ? nil : local)
    }
}

/// Window mode: hover to highlight the topmost window under the pointer, click to choose it.
@MainActor
final class WindowPicker {
    private let windows: [PickableWindow]  // front to back
    private var views: [WindowPickerView] = []
    private var session: OverlaySession<PickableWindow>?
    private var monitor: Any?
    private var hovered: PickableWindow?

    init(windows: [PickableWindow]) {
        self.windows = windows
    }

    func begin(captures: [DisplayCapture], completion: @escaping (PickableWindow?) -> Void) {
        let session = OverlaySession<PickableWindow>(captures: captures, completion: { [weak self] picked in
            self?.removeMonitor()
            completion(picked)
        }, makeView: { [weak self] capture, _ in
            let view = WindowPickerView(capture: capture)
            self?.views.append(view)
            return view
        })
        self.session = session

        monitor = NSEvent.addLocalMonitorForEvents(matching: [.mouseMoved, .leftMouseDown]) { [weak self] event in
            guard let self else { return event }
            self.updateHover()
            guard event.type == .leftMouseDown else { return event }
            if let hovered = self.hovered { self.session?.finish(hovered) }
            return nil
        }

        session.begin()
        updateHover()
    }

    func cancel() { session?.cancel() }

    private func updateHover() {
        let hit = windows.first { $0.frame.contains(NSEvent.mouseLocation) }
        guard hit?.scWindow.windowID != hovered?.scWindow.windowID else { return }
        hovered = hit
        views.forEach { $0.show(hit?.frame) }
    }

    private func removeMonitor() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
    }
}
