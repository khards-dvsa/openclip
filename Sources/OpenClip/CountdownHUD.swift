import AppKit
import SwiftUI

final class CountdownModel: ObservableObject {
    @Published var remaining = 0
}

private struct CountdownView: View {
    @ObservedObject var model: CountdownModel
    let onCancel: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            Text("\(model.remaining)")
                .font(.system(size: 36, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.white)
                .frame(minWidth: 44)
            Text("Snipping in…")
                .font(.system(size: 13))
                .foregroundStyle(.white.opacity(0.8))
            Spacer(minLength: 4)
            Button("Cancel", action: onCancel)
        }
        .padding(.horizontal, 16)
        .frame(width: 260, height: 68)
        .background(RoundedRectangle(cornerRadius: 16).fill(Color.black.opacity(0.82)))
    }
}

/// Floating countdown shown in timer mode. Non-activating so it doesn't steal focus from the
/// app the user is setting up (open menus stay open).
@MainActor
final class CountdownHUD {
    private let model = CountdownModel()
    private let panel: NSPanel

    init(onCancel: @escaping () -> Void) {
        panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 260, height: 68),
                        styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.contentView = NSHostingView(rootView: CountdownView(model: model, onCancel: onCancel))
        panel.level = .screenSaver
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
    }

    func show() {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main
        if let area = screen?.visibleFrame {
            panel.setFrameOrigin(NSPoint(x: area.midX - panel.frame.width / 2,
                                         y: area.maxY - panel.frame.height - 16))
        }
        panel.orderFrontRegardless()
    }

    func update(_ remaining: Int) { model.remaining = remaining }

    func hide() { panel.orderOut(nil) }
}
