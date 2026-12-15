// Accessibility driver and audit for a running ShadowCode (the caller needs Accessibility
// permission). Used by scripts/ui_smoke.sh; nothing here is part of the app.
//
//   swift scripts/ax_driver.swift <pid> tree                   dump roles and names of every window
//   swift scripts/ax_driver.swift <pid> audit                  list interactive controls without a name; exit 1 if any
//   swift scripts/ax_driver.swift <pid> press <name>           press the first enabled control whose name contains <name>
//   swift scripts/ax_driver.swift <pid> wait <name> [secs]     wait until an element whose name/value contains <name> exists
//   swift scripts/ax_driver.swift <pid> set-text <text>        type into the first text area (the composer)
//   swift scripts/ax_driver.swift <pid> set-field <name> <t>   set a text field found by name/placeholder
//   swift scripts/ax_driver.swift <pid> toggle <name>          press a checkbox/switch by name
//   swift scripts/ax_driver.swift <pid> menu <menu> <item>     choose a menu bar item
//   swift scripts/ax_driver.swift <pid> window-id              print the CGWindowID of the main window
//   swift scripts/ax_driver.swift <pid> resize <w> <h>         resize the main window
import AppKit
import ApplicationServices
import Foundation

let args = CommandLine.arguments
guard args.count >= 3, let pid = pid_t(args[1]) else { print("usage: ax_driver <pid> <command> …"); exit(2) }
guard AXIsProcessTrusted() else { print("this process needs Accessibility permission"); exit(4) }
let app = AXUIElementCreateApplication(pid)
AXUIElementSetMessagingTimeout(app, 10)

func attr(_ e: AXUIElement, _ name: String) -> AnyObject? {
    var value: AnyObject?
    return AXUIElementCopyAttributeValue(e, name as CFString, &value) == .success ? value : nil
}
func string(_ e: AXUIElement, _ name: String) -> String { (attr(e, name) as? String) ?? "" }
func children(_ e: AXUIElement) -> [AXUIElement] { (attr(e, kAXChildrenAttribute) as? [AXUIElement]) ?? [] }
func role(_ e: AXUIElement) -> String { string(e, kAXRoleAttribute) }
func name(_ e: AXUIElement) -> String {
    for key in [kAXTitleAttribute, kAXDescriptionAttribute, "AXLabel"] {
        let s = string(e, key); if !s.isEmpty { return s }
    }
    for child in children(e) where role(child) == kAXStaticTextRole {
        let s = string(child, kAXValueAttribute); if !s.isEmpty { return s }
    }
    return ""
}
func walk(_ e: AXUIElement, depth: Int = 0, visit: (AXUIElement, Int) -> Bool) {
    guard depth < 80, visit(e, depth) else { return }
    for c in children(e) { walk(c, depth: depth + 1, visit: visit) }
}
func windows() -> [AXUIElement] { (attr(app, kAXWindowsAttribute) as? [AXUIElement]) ?? [] }
func find(_ predicate: (AXUIElement) -> Bool) -> AXUIElement? {
    var found: AXUIElement?
    for window in windows() {
        walk(window) { e, _ in
            if found == nil, predicate(e) { found = e }
            return found == nil
        }
        if found != nil { break }
    }
    return found
}
func enabled(_ e: AXUIElement) -> Bool { (attr(e, kAXEnabledAttribute) as? Bool) ?? true }
let pressable: Set<String> = [kAXButtonRole, kAXCheckBoxRole, kAXRadioButtonRole, kAXPopUpButtonRole, kAXMenuButtonRole,
                              kAXRowRole, kAXCellRole, kAXStaticTextRole, "AXLink", kAXGroupRole]

switch args[2] {
case "tree":
    for window in windows() {
        walk(window) { e, d in
            let value = string(e, kAXValueAttribute)
            print(String(repeating: "  ", count: d) + role(e) + " “" + name(e) + "”" + (value.isEmpty ? "" : " = " + value.prefix(80)))
            return true
        }
    }
case "audit":
    let interactive: Set<String> = [kAXButtonRole, kAXCheckBoxRole, kAXPopUpButtonRole, kAXMenuButtonRole, kAXRadioButtonRole,
                                    kAXTextFieldRole, kAXSliderRole, kAXTextAreaRole, "AXSearchField"]
    var total = 0, unnamed: [String] = []
    for w in windows() {
        walk(w) { e, _ in
            let r = role(e)
            let subrole = string(e, kAXSubroleAttribute)
            let chrome = ["AXCloseButton", "AXMinimizeButton", "AXZoomButton", "AXFullScreenButton"].contains(subrole)
                || (attr(e, kAXParentAttribute).map { role($0 as! AXUIElement) } ?? "") == kAXScrollBarRole
            if interactive.contains(r) && !chrome {
                total += 1
                if name(e).isEmpty && string(e, kAXPlaceholderValueAttribute).isEmpty && string(e, kAXHelpAttribute).isEmpty {
                    unnamed.append("\(r) \(subrole) value=\(string(e, kAXValueAttribute).prefix(40))")
                }
            }
            return true
        }
    }
    print("interactive controls: \(total), without a name: \(unnamed.count)")
    unnamed.forEach { print("  unnamed: \($0)") }
    exit(unnamed.isEmpty ? 0 : 1)
case "press", "toggle":
    guard args.count >= 4 else { exit(2) }
    let want = args[3]
    let target = find { pressable.contains(role($0)) && enabled($0) && name($0).localizedCaseInsensitiveContains(want) && role($0) != kAXStaticTextRole }
        ?? find { pressable.contains(role($0)) && enabled($0) && name($0).localizedCaseInsensitiveContains(want) }
    guard let target else { print("not found: \(want)"); exit(1) }
    let result = AXUIElementPerformAction(target, kAXPressAction as CFString)
    if result != .success {
        // Rows and static text select instead of press.
        AXUIElementSetAttributeValue(target, kAXSelectedAttribute as CFString, kCFBooleanTrue)
    }
    print("pressed \(role(target)) “\(name(target))”")
case "wait":
    guard args.count >= 4 else { exit(2) }
    let want = args[3]
    let deadline = Date().addingTimeInterval(Double(args.count > 4 ? args[4] : "30") ?? 30)
    while Date() < deadline {
        if find({ name($0).localizedCaseInsensitiveContains(want) || string($0, kAXValueAttribute).localizedCaseInsensitiveContains(want) }) != nil {
            print("found \(want)"); exit(0)
        }
        Thread.sleep(forTimeInterval: 0.5)
    }
    print("timed out waiting for \(want)"); exit(1)
case "set-text":
    guard args.count >= 4, let area = find({ role($0) == kAXTextAreaRole }) else { print("no text area"); exit(1) }
    AXUIElementSetAttributeValue(area, kAXFocusedAttribute as CFString, kCFBooleanTrue)
    AXUIElementSetAttributeValue(area, kAXValueAttribute as CFString, args[3] as CFString)
    print("typed into text area")
case "set-field":
    guard args.count >= 5 else { exit(2) }
    let want = args[3]
    guard let field = find({ [kAXTextFieldRole, "AXSearchField"].contains(role($0))
        && (name($0).localizedCaseInsensitiveContains(want) || string($0, kAXPlaceholderValueAttribute).localizedCaseInsensitiveContains(want)) })
    else { print("no field \(want)"); exit(1) }
    AXUIElementSetAttributeValue(field, kAXFocusedAttribute as CFString, kCFBooleanTrue)
    AXUIElementSetAttributeValue(field, kAXValueAttribute as CFString, args[4] as CFString)
    print("set \(want)")
case "menu":
    guard args.count >= 5, let bar = attr(app, kAXMenuBarAttribute) else { exit(2) }
    let barElement = bar as! AXUIElement
    guard let menu = children(barElement).first(where: { name($0) == args[3] }) else { print("no menu \(args[3])"); exit(1) }
    AXUIElementPerformAction(menu, kAXPressAction as CFString)
    Thread.sleep(forTimeInterval: 0.3)
    var item: AXUIElement?
    walk(menu) { e, _ in
        if item == nil, role(e) == kAXMenuItemRole, name(e).hasPrefix(args[4]) { item = e }
        return item == nil
    }
    guard let item else { print("no item \(args[4])"); AXUIElementPerformAction(menu, kAXCancelAction as CFString); exit(1) }
    AXUIElementPerformAction(item, kAXPressAction as CFString)
    print("chose \(args[3]) › \(name(item))")
case "window-id":
    let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
    let mine = list.filter { ($0[kCGWindowOwnerPID as String] as? pid_t) == pid && ($0[kCGWindowLayer as String] as? Int) == 0 }
    let largest = mine.max { a, b in
        let ra = (a[kCGWindowBounds as String] as? [String: Double]) ?? [:], rb = (b[kCGWindowBounds as String] as? [String: Double]) ?? [:]
        return (ra["Width"] ?? 0) * (ra["Height"] ?? 0) < (rb["Width"] ?? 0) * (rb["Height"] ?? 0)
    }
    guard let id = largest?[kCGWindowNumber as String] as? Int else { print("no window"); exit(1) }
    print(id)
case "resize":
    guard args.count >= 5, let w = Double(args[3]), let h = Double(args[4]),
          let window = windows().first(where: { string($0, kAXSubroleAttribute) == kAXStandardWindowSubrole }) else { exit(2) }
    var size = CGSize(width: w, height: h)
    var origin = CGPoint(x: 60, y: 60)
    if let value = AXValueCreate(.cgPoint, &origin) { AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, value) }
    if let value = AXValueCreate(.cgSize, &size) { AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, value) }
    print("resized")
default:
    print("unknown command"); exit(2)
}
