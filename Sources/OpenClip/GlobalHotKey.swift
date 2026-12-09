import AppKit
import Carbon

struct HotKeyShortcut: Equatable {
    let keyCode: UInt32
    let modifiers: UInt32
    let keyLabel: String

    static let defaultValue = HotKeyShortcut(
        keyCode: UInt32(kVK_ANSI_S),
        modifiers: UInt32(cmdKey | optionKey | controlKey),
        keyLabel: "S"
    )

    var displayString: String {
        var result = ""
        if modifiers & UInt32(controlKey) != 0 { result += "⌃" }
        if modifiers & UInt32(optionKey) != 0 { result += "⌥" }
        if modifiers & UInt32(shiftKey) != 0 { result += "⇧" }
        if modifiers & UInt32(cmdKey) != 0 { result += "⌘" }
        return result + keyLabel
    }

    static func record(from event: NSEvent) -> HotKeyShortcut? {
        let flags = event.modifierFlags
        var carbonModifiers: UInt32 = 0
        if flags.contains(.control) { carbonModifiers |= UInt32(controlKey) }
        if flags.contains(.option) { carbonModifiers |= UInt32(optionKey) }
        if flags.contains(.shift) { carbonModifiers |= UInt32(shiftKey) }
        if flags.contains(.command) { carbonModifiers |= UInt32(cmdKey) }

        guard carbonModifiers & UInt32(controlKey | optionKey | cmdKey) != 0,
              let characters = event.charactersIgnoringModifiers,
              !characters.isEmpty
        else { return nil }

        return HotKeyShortcut(
            keyCode: UInt32(event.keyCode),
            modifiers: carbonModifiers,
            keyLabel: characters.uppercased()
        )
    }
}

enum HotKeyError: LocalizedError {
    case installHandler(OSStatus)
    case registerShortcut(OSStatus)

    var errorDescription: String? {
        switch self {
        case .installHandler(let status):
            "Could not install the global shortcut handler (Carbon error \(status))."
        case .registerShortcut(let status):
            "macOS could not register that shortcut. It may already be in use (Carbon error \(status))."
        }
    }
}

/// Registers one system-wide keyboard shortcut without requiring Accessibility permission.
@MainActor
final class GlobalHotKey {
    private let signature: OSType = 0x4F434C50 // "OCLP"
    private let onTrigger: () -> Void
    private var handler: EventHandlerRef?
    private var registration: EventHotKeyRef?
    private let defaults: UserDefaults

    private enum Keys {
        static let keyCode = "globalHotKeyCode"
        static let modifiers = "globalHotKeyModifiers"
        static let keyLabel = "globalHotKeyLabel"
    }

    private(set) var shortcut: HotKeyShortcut

    init(defaults: UserDefaults = .standard, onTrigger: @escaping () -> Void) throws {
        self.defaults = defaults
        self.onTrigger = onTrigger
        self.shortcut = Self.loadShortcut(from: defaults)

        var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard),
                                      eventKind: UInt32(kEventHotKeyPressed))
        let result = InstallEventHandler(
            GetApplicationEventTarget(),
            openClipHotKeyHandler,
            1,
            &eventType,
            Unmanaged.passUnretained(self).toOpaque(),
            &handler
        )
        guard result == noErr else { throw HotKeyError.installHandler(result) }

        do {
            try register(shortcut)
        } catch {
            if let handler { RemoveEventHandler(handler) }
            self.handler = nil
            throw error
        }
    }

    deinit {
        if let registration { UnregisterEventHotKey(registration) }
        if let handler { RemoveEventHandler(handler) }
    }

    func setShortcut(_ shortcut: HotKeyShortcut) throws {
        let previous = self.shortcut
        unregister()
        do {
            try register(shortcut)
            self.shortcut = shortcut
            defaults.set(Int(shortcut.keyCode), forKey: Keys.keyCode)
            defaults.set(Int(shortcut.modifiers), forKey: Keys.modifiers)
            defaults.set(shortcut.keyLabel, forKey: Keys.keyLabel)
        } catch {
            do {
                try register(previous)
            } catch {
                throw error
            }
            throw error
        }
    }

    fileprivate func trigger() {
        onTrigger()
    }

    private static func loadShortcut(from defaults: UserDefaults) -> HotKeyShortcut {
        guard defaults.object(forKey: Keys.keyCode) != nil,
              let label = defaults.string(forKey: Keys.keyLabel)
        else { return .defaultValue }
        return HotKeyShortcut(
            keyCode: UInt32(defaults.integer(forKey: Keys.keyCode)),
            modifiers: UInt32(defaults.integer(forKey: Keys.modifiers)),
            keyLabel: label
        )
    }

    private func register(_ shortcut: HotKeyShortcut) throws {
        let id = EventHotKeyID(signature: signature, id: 1)
        var reference: EventHotKeyRef?
        let result = RegisterEventHotKey(
            shortcut.keyCode,
            shortcut.modifiers,
            id,
            GetApplicationEventTarget(),
            0,
            &reference
        )
        guard result == noErr, let reference else { throw HotKeyError.registerShortcut(result) }
        registration = reference
    }

    private func unregister() {
        if let registration { UnregisterEventHotKey(registration) }
        registration = nil
    }
}

private func openClipHotKeyHandler(
    _ nextHandler: EventHandlerCallRef?,
    _ event: EventRef?,
    _ userData: UnsafeMutableRawPointer?
) -> OSStatus {
    guard let userData else { return noErr }
    let hotKey = Unmanaged<GlobalHotKey>.fromOpaque(userData).takeUnretainedValue()
    DispatchQueue.main.async { [weak hotKey] in
        hotKey?.trigger()
    }
    return noErr
}
