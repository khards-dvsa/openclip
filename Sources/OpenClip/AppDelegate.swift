import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate, NSMenuItemValidation {
    private let state = AppState()
    private var window: NSWindow!
    private var globalHotKey: GlobalHotKey?
    private var hotKeyMenuItem: NSMenuItem?

    func applicationDidFinishLaunching(_ notification: Notification) {
        buildMenu()
        buildWindow()
        do {
            globalHotKey = try GlobalHotKey { [weak state = self.state] in state?.newSnip() }
            updateHotKeyMenuTitle()
        } catch {
            NSAlert(error: error).runModal()
        }
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag, !state.isCapturing { state.showWindow() }
        return true
    }

    // The main window is hidden while snipping, so quit on its close rather than on "last window closed".
    func windowWillClose(_ notification: Notification) { NSApp.terminate(nil) }

    // MARK: Window

    private func buildWindow() {
        let hosting = NSHostingView(rootView: MainView(state: state))
        hosting.sizingOptions = []

        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 720, height: 480),
                          styleMask: [.titled, .closable, .miniaturizable, .resizable],
                          backing: .buffered, defer: false)
        window.title = "OpenClip"
        window.contentView = hosting
        window.contentMinSize = NSSize(width: 560, height: 340)
        window.isReleasedWhenClosed = false
        window.delegate = self
        if !window.setFrameUsingName("OpenClipMain") { window.center() }
        window.setFrameAutosaveName("OpenClipMain")
        state.window = window
        window.makeKeyAndOrderFront(nil)
    }

    // MARK: Menu

    private func buildMenu() {
        let main = NSMenu()

        let appMenu = submenu(in: main, title: "OpenClip")
        appMenu.addItem(withTitle: "About OpenClip", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Hide OpenClip", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        let hideOthers = appMenu.addItem(withTitle: "Hide Others", action: #selector(NSApplication.hideOtherApplications(_:)), keyEquivalent: "h")
        hideOthers.keyEquivalentModifierMask = [.command, .option]
        appMenu.addItem(withTitle: "Show All", action: #selector(NSApplication.unhideAllApplications(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        let shortcutItem = item("Set Global Shortcut…", #selector(setGlobalShortcutAction), "")
        hotKeyMenuItem = shortcutItem
        appMenu.addItem(shortcutItem)
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Quit OpenClip", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")

        let fileMenu = submenu(in: main, title: "File")
        fileMenu.addItem(item("New Snip", #selector(newSnipAction), "n"))
        fileMenu.addItem(item("Save As…", #selector(saveAction), "s"))
        fileMenu.addItem(.separator())
        fileMenu.addItem(withTitle: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")

        let editMenu = submenu(in: main, title: "Edit")
        editMenu.addItem(item("Copy", #selector(copyAction), "c"))

        let windowMenu = submenu(in: main, title: "Window")
        windowMenu.addItem(withTitle: "Minimize", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        windowMenu.addItem(withTitle: "Zoom", action: #selector(NSWindow.performZoom(_:)), keyEquivalent: "")

        NSApp.mainMenu = main
        NSApp.windowsMenu = windowMenu
    }

    private func submenu(in menu: NSMenu, title: String) -> NSMenu {
        let parent = NSMenuItem()
        let sub = NSMenu(title: title)
        parent.submenu = sub
        menu.addItem(parent)
        return sub
    }

    private func item(_ title: String, _ action: Selector, _ key: String) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = self
        return item
    }

    @objc private func newSnipAction() { state.newSnip() }
    @objc private func copyAction() { state.copy() }
    @objc private func saveAction() { state.save() }
    @objc private func setGlobalShortcutAction() { recordGlobalShortcut() }

    private func recordGlobalShortcut() {
        guard let globalHotKey else { return }

        let alert = NSAlert()
        alert.messageText = "Set Global Shortcut"
        alert.informativeText = "Press a key combination that includes Control, Option, or Command."
        alert.addButton(withTitle: "Done")
        alert.addButton(withTitle: "Cancel")

        let recorder = NSTextField(labelWithString: globalHotKey.shortcut.displayString)
        recorder.font = .systemFont(ofSize: 20, weight: .medium)
        recorder.alignment = .center
        recorder.frame = NSRect(x: 0, y: 0, width: 280, height: 32)
        alert.accessoryView = recorder

        var proposedShortcut: HotKeyShortcut?
        guard let monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown, handler: { event in
            guard let shortcut = HotKeyShortcut.record(from: event) else {
                recorder.stringValue = "Include ⌃, ⌥, or ⌘"
                return nil
            }
            proposedShortcut = shortcut
            recorder.stringValue = shortcut.displayString
            return nil
        }) else {
            let error = NSAlert()
            error.messageText = "Could not start the shortcut recorder"
            error.runModal()
            return
        }
        defer { NSEvent.removeMonitor(monitor) }

        guard alert.runModal() == .alertFirstButtonReturn,
              let proposedShortcut
        else { return }

        do {
            try globalHotKey.setShortcut(proposedShortcut)
            updateHotKeyMenuTitle()
        } catch {
            NSAlert(error: error).runModal()
        }
    }

    private func updateHotKeyMenuTitle() {
        guard let globalHotKey, let hotKeyMenuItem else { return }
        hotKeyMenuItem.title = "Set Global Shortcut… (\(globalHotKey.shortcut.displayString))"
    }

    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        switch menuItem.action {
        case #selector(copyAction), #selector(saveAction): state.snip != nil
        case #selector(newSnipAction): !state.isCapturing
        default: true
        }
    }
}
