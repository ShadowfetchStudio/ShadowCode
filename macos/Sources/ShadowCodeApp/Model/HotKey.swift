import AppKit
import Carbon.HIToolbox

/// A keyboard shortcut that works while another app is in front (Carbon hot keys, which
/// need no Accessibility permission).
///
/// macOS does not refuse a combination that another app already holds. Registered the way
/// ShadowCode and most apps do it, a second process gets "no error" as well, and nothing
/// tells either app about the other (measured with two throwaway programs on macOS 27.3,
/// KNOWN_ISSUES 20). Only a second registration inside the same process is refused. So
/// `HotKeyCenter.Outcome.unavailable` can't mean "another app uses it".
///
/// It also means a test build is given the shortcut that the installed app uses, while both
/// run. `SystemPresence` keeps probe builds and scripted starts from registering one.
public struct GlobalShortcut: Codable, Equatable, Sendable {
    public var keyCode: UInt32
    /// Carbon modifier flags (cmdKey, optionKey, controlKey, shiftKey).
    public var modifiers: UInt32

    /// ⌃⌥⌘Space: unused by macOS (⌘Space is Spotlight, ⌥⌘Space Finder search, ⌃⌘Space the
    /// emoji picker).
    public static let standard = GlobalShortcut(keyCode: UInt32(kVK_Space), modifiers: UInt32(controlKey | optionKey | cmdKey))

    public init(keyCode: UInt32, modifiers: UInt32) { self.keyCode = keyCode; self.modifiers = modifiers }

    /// From a key event; nil without at least one of ⌘, ⌥ or ⌃ (a bare key would take
    /// over typing everywhere).
    public init?(event: NSEvent) {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        var carbon: UInt32 = 0
        if flags.contains(.command) { carbon |= UInt32(cmdKey) }
        if flags.contains(.option) { carbon |= UInt32(optionKey) }
        if flags.contains(.control) { carbon |= UInt32(controlKey) }
        if flags.contains(.shift) { carbon |= UInt32(shiftKey) }
        guard carbon & UInt32(cmdKey | optionKey | controlKey) != 0 else { return nil }
        self.init(keyCode: UInt32(event.keyCode), modifiers: carbon)
    }

    public var displayString: String {
        var text = ""
        if modifiers & UInt32(controlKey) != 0 { text += "⌃" }
        if modifiers & UInt32(optionKey) != 0 { text += "⌥" }
        if modifiers & UInt32(shiftKey) != 0 { text += "⇧" }
        if modifiers & UInt32(cmdKey) != 0 { text += "⌘" }
        return text + Self.keyName(keyCode)
    }

    static func keyName(_ code: UInt32) -> String {
        switch Int(code) {
        case kVK_Space: return "Space"
        case kVK_Return: return "↩"
        case kVK_Tab: return "⇥"
        case kVK_Escape: return "⎋"
        case kVK_Delete: return "⌫"
        case kVK_UpArrow: return "↑"
        case kVK_DownArrow: return "↓"
        case kVK_LeftArrow: return "←"
        case kVK_RightArrow: return "→"
        default: break
        }
        // The character the key types on the current keyboard layout.
        guard let source = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue(),
              let pointer = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else { return "Key \(code)" }
        let data = Unmanaged<CFData>.fromOpaque(pointer).takeUnretainedValue() as Data
        var deadKeys: UInt32 = 0
        var length = 0
        var chars = [UniChar](repeating: 0, count: 4)
        let status = data.withUnsafeBytes { raw -> OSStatus in
            guard let layout = raw.baseAddress?.assumingMemoryBound(to: UCKeyboardLayout.self) else { return -1 }
            return UCKeyTranslate(layout, UInt16(code), UInt16(kUCKeyActionDisplay), 0, UInt32(LMGetKbdType()),
                                  OptionBits(kUCKeyTranslateNoDeadKeysBit), &deadKeys, chars.count, &length, &chars)
        }
        guard status == noErr, length > 0 else { return "Key \(code)" }
        return String(utf16CodeUnits: chars, count: length).uppercased()
    }
}

/// Registers one global shortcut and calls `action` on the main actor when it is pressed.
@MainActor
public final class HotKeyCenter {
    public static let shared = HotKeyCenter()
    private var reference: EventHotKeyRef?
    private var handler: EventHandlerRef?
    fileprivate var action: (() -> Void)?

    public enum Outcome: Equatable { case registered, off, unavailable(OSStatus) }

    /// Whether this copy holds a shortcut right now.
    public var isRegistered: Bool { reference != nil }

    /// Replaces the current shortcut. `nil` turns it off.
    @discardableResult
    public func register(_ shortcut: GlobalShortcut?, action: @escaping () -> Void) -> Outcome {
        unregister()
        guard let shortcut else { return .off }
        self.action = action
        if handler == nil {
            var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
            InstallEventHandler(GetApplicationEventTarget(), { _, _, _ in
                MainActor.assumeIsolated { HotKeyCenter.shared.action?() }
                return noErr
            }, 1, &spec, nil, &handler)
        }
        let id = EventHotKeyID(signature: OSType(0x5343_4851), id: 1) // "SCHQ"
        let status = RegisterEventHotKey(shortcut.keyCode, shortcut.modifiers, id, GetApplicationEventTarget(), 0, &reference)
        return status == noErr ? .registered : .unavailable(status)
    }

    public func unregister() {
        if let reference { UnregisterEventHotKey(reference) }
        reference = nil
    }
}
