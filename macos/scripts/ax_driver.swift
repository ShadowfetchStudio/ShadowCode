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
//   swift scripts/ax_driver.swift <pid> panel-id               print the CGWindowID of the largest non-standard window
//                                                             (menu bar item window, floating panel)
//   swift scripts/ax_driver.swift <pid> extras                 press the app's menu bar item (status item)
//   swift scripts/ax_driver.swift <pid> resize <w> <h>         resize the main window
//   swift scripts/ax_driver.swift <pid> key <key> [mods]       send a key (return, escape, tab, delete, a letter) with cmd/shift/option/ctrl
//   swift scripts/ax_driver.swift <pid> type <text>            type text into the focused control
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
/// Roots to search: an open sheet or dialog first (it is modal, so the page behind it can't be
/// what a script means), then the windows.
/// The menu bar item's open popover (it isn't one of the app's windows).
func menuBarPopovers() -> [AXUIElement] {
    guard let bar = attr(app, "AXExtrasMenuBar"), CFGetTypeID(bar) == AXUIElementGetTypeID() else { return [] }
    return children(bar as! AXUIElement).filter { role($0) == "AXPopover" }
}
/// Every window plus the menu bar popover (tree and audit).
func everything() -> [AXUIElement] { menuBarPopovers() + windows() }
func roots() -> [AXUIElement] {
    var sheets: [AXUIElement] = menuBarPopovers()
    for window in windows() {
        for child in children(window) where role(child) == "AXSheet" { sheets.append(child) }
    }
    return sheets + windows()
}
func find(_ predicate: (AXUIElement) -> Bool) -> AXUIElement? {
    var found: AXUIElement?
    for window in roots() {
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
                              kAXRowRole, kAXCellRole, kAXStaticTextRole, "AXLink", kAXGroupRole, kAXMenuItemRole, kAXDisclosureTriangleRole]

switch args[2] {
case "tree":
    for window in everything() {
        walk(window) { e, d in
            let value = string(e, kAXValueAttribute)
            var frame = ""
            if ProcessInfo.processInfo.environment["AX_FRAMES"] != nil {
                var origin = CGPoint.zero, size = CGSize.zero
                if let p = attr(e, kAXPositionAttribute) { AXValueGetValue(p as! AXValue, .cgPoint, &origin) }
                if let v = attr(e, kAXSizeAttribute) { AXValueGetValue(v as! AXValue, .cgSize, &size) }
                frame = " @(\(Int(origin.x)),\(Int(origin.y)) \(Int(size.width))x\(Int(size.height)))"
            }
            print(String(repeating: "  ", count: d) + role(e) + " “" + name(e) + "”" + (value.isEmpty ? "" : " = " + value.prefix(80)) + frame)
            return true
        }
    }
case "audit":
    let interactive: Set<String> = [kAXButtonRole, kAXCheckBoxRole, kAXPopUpButtonRole, kAXMenuButtonRole, kAXRadioButtonRole,
                                    kAXTextFieldRole, kAXSliderRole, kAXTextAreaRole, "AXSearchField"]
    var total = 0, unnamed: [String] = []
    for w in everything() {
        walk(w) { e, _ in
            let r = role(e)
            let subrole = string(e, kAXSubroleAttribute)
            let parent = attr(e, kAXParentAttribute).map { $0 as! AXUIElement }
            // Window buttons, scroll bar parts and the arrows of a named stepper are read
            // through their parent.
            let chrome = ["AXCloseButton", "AXMinimizeButton", "AXZoomButton", "AXFullScreenButton"].contains(subrole)
                || parent.map(role) == kAXScrollBarRole
                || (parent.map(role) == kAXIncrementorRole && !(parent.map(name) ?? "").isEmpty)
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
    // An exact (case-insensitive) name wins over a partial one, so "Remove" doesn't hit "Remove…".
    let target = find { pressable.contains(role($0)) && enabled($0) && name($0).caseInsensitiveCompare(want) == .orderedSame }
        ?? find { pressable.contains(role($0)) && enabled($0) && name($0).localizedCaseInsensitiveContains(want) && role($0) != kAXStaticTextRole }
        ?? find { pressable.contains(role($0)) && enabled($0) && name($0).localizedCaseInsensitiveContains(want) }
    guard let target else { print("not found: \(want)"); exit(1) }
    let result = AXUIElementPerformAction(target, kAXPressAction as CFString)
    if result != .success {
        // Rows and static text select instead of press.
        AXUIElementSetAttributeValue(target, kAXSelectedAttribute as CFString, kCFBooleanTrue)
    }
    print("pressed \(role(target)) “\(name(target))”")
case "click":
    // Clicks at a point given relative to the main window's top-left corner (events go to the app only).
    guard args.count >= 5, let x = Double(args[3]), let y = Double(args[4]),
          let window = windows().first(where: { string($0, kAXSubroleAttribute) == kAXStandardWindowSubrole }) else { exit(2) }
    var origin = CGPoint.zero
    if let p = attr(window, kAXPositionAttribute) { AXValueGetValue(p as! AXValue, .cgPoint, &origin) }
    let point = CGPoint(x: origin.x + x, y: origin.y + y)
    for type in [CGEventType.leftMouseDown, .leftMouseUp] {
        let event = CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: point, mouseButton: .left)
        event?.setIntegerValueField(.mouseEventClickState, value: 1)
        event?.postToPid(pid)
        Thread.sleep(forTimeInterval: 0.05)
    }
    print("clicked \(Int(x)),\(Int(y))")
case "select-row":
    // Selects a sidebar/table row by the name of its cell, the way VoiceOver does.
    guard args.count >= 4 else { exit(2) }
    var done = false
    for window in windows() where !done {
        walk(window) { e, _ in
            guard !done, [kAXOutlineRole, kAXTableRole].contains(role(e)) else { return !done }
            for row in children(e) where role(row) == kAXRowRole {
                var matches = false
                walk(row) { c, _ in
                    if name(c) == args[3] || string(c, kAXValueAttribute) == args[3] { matches = true }
                    return !matches
                }
                if matches {
                    AXUIElementSetAttributeValue(e, kAXSelectedRowsAttribute as CFString, [row] as CFArray)
                    done = true
                    break
                }
            }
            return !done
        }
    }
    print(done ? "selected \(args[3])" : "no row \(args[3])")
    exit(done ? 0 : 1)
case "context":
    // Opens the context menu of the first element whose name or value contains <text>, then
    // chooses <item>: context <text> <item>.
    guard args.count >= 5, let target = find({ name($0).localizedCaseInsensitiveContains(args[3]) || string($0, kAXValueAttribute).localizedCaseInsensitiveContains(args[3]) })
    else { print("not found: \(args[3])"); exit(1) }
    var element: AXUIElement? = target
    var shown = false
    while let current = element, !shown {
        shown = AXUIElementPerformAction(current, kAXShowMenuAction as CFString) == .success
        element = shown ? nil : attr(current, kAXParentAttribute).map { $0 as! AXUIElement }
    }
    Thread.sleep(forTimeInterval: 0.4)
    // Context menus hang off the app element, not a window.
    var item: AXUIElement?
    walk(app) { e, _ in
        if item == nil, role(e) == kAXMenuItemRole, name(e).hasPrefix(args[4]), string(e, kAXSubroleAttribute) != "AXMenuBarItem" { item = e }
        return item == nil && role(e) != kAXMenuBarRole
    }
    guard let item else { print("shown=\(shown); no item \(args[4])"); exit(1) }
    AXUIElementPerformAction(item, kAXPressAction as CFString)
    print("chose \(name(item))")
case "scroll":
    // scroll <x> <y> <lines> <count> [interval-ms]: wheel events at a point relative to the
    // main window (negative lines scroll up).
    guard args.count >= 7, let x = Double(args[3]), let y = Double(args[4]), let lines = Int32(args[5]), let count = Int(args[6]),
          let window = windows().first(where: { string($0, kAXSubroleAttribute) == kAXStandardWindowSubrole }) else { exit(2) }
    var origin = CGPoint.zero
    if let p = attr(window, kAXPositionAttribute) { AXValueGetValue(p as! AXValue, .cgPoint, &origin) }
    let interval = args.count > 7 ? (Double(args[7]) ?? 16) / 1000 : 0.016
    let started = Date()
    for _ in 0..<count {
        let event = CGEvent(scrollWheelEvent2Source: nil, units: .line, wheelCount: 1, wheel1: lines, wheel2: 0, wheel3: 0)
        event?.location = CGPoint(x: origin.x + x, y: origin.y + y)
        event?.postToPid(pid)
        Thread.sleep(forTimeInterval: interval)
    }
    print(String(format: "scrolled %d x %d lines in %.2f s", count, lines, Date().timeIntervalSince(started)))
case "scrollbar":
    // scrollbar <from> <to> <steps> [interval-ms]: moves the vertical scroll bar of the
    // window's tallest scroll area through its range (0 top, 1 bottom), like a user dragging
    // it. Used where wheel events posted to a background app are not delivered.
    guard args.count >= 6, let from = Double(args[3]), let to = Double(args[4]), let steps = Int(args[5]) else { exit(2) }
    var bars: [(AXUIElement, CGFloat)] = []
    // An open sheet first (its scroll area is what a script means), then the windows.
    for window in roots() where bars.isEmpty {
        walk(window) { e, _ in
            if role(e) == kAXScrollBarRole, string(e, kAXOrientationAttribute) == kAXVerticalOrientationValue {
                var size = CGSize.zero
                if let v = attr(e, kAXSizeAttribute) { AXValueGetValue(v as! AXValue, .cgSize, &size) }
                bars.append((e, size.height))
            }
            return true
        }
    }
    guard let bar = bars.max(by: { $0.1 < $1.1 })?.0 else { print("no vertical scroll bar"); exit(1) }
    let interval = args.count > 6 ? (Double(args[6]) ?? 16) / 1000 : 0.016
    let started = Date()
    for i in 0...steps {
        let value = from + (to - from) * Double(i) / Double(max(steps, 1))
        AXUIElementSetAttributeValue(bar, kAXValueAttribute as CFString, NSNumber(value: value))
        Thread.sleep(forTimeInterval: interval)
    }
    print(String(format: "moved scroll bar %.2f → %.2f in %d steps, %.2f s", from, to, steps, Date().timeIntervalSince(started)))
case "pick":
    // Chooses an item from a pop-up button: pick <pop-up name> <item>.
    // AX_LAST=1 picks the last matching button (for example the newest message's menu).
    guard args.count >= 5 else { exit(2) }
    var matches: [AXUIElement] = []
    for root in roots() {
        walk(root) { e, _ in
            if [kAXPopUpButtonRole, kAXMenuButtonRole].contains(role(e)), name(e) == args[3] { matches.append(e) }
            return true
        }
    }
    // AX_FROM_END=n picks the n-th matching button from the end (1 = last).
    let fromEnd = Int(ProcessInfo.processInfo.environment["AX_FROM_END"] ?? "") ?? (ProcessInfo.processInfo.environment["AX_LAST"] != nil ? 1 : 0)
    let chosen = fromEnd > 0 ? (matches.count >= fromEnd ? matches[matches.count - fromEnd] : nil) : matches.first
    guard let popup = chosen else { print("no pop-up \(args[3])"); exit(1) }
    AXUIElementPerformAction(popup, kAXPressAction as CFString)
    Thread.sleep(forTimeInterval: 0.4)
    var item: AXUIElement?
    walk(app) { e, _ in
        if item == nil, role(e) == kAXMenuItemRole, name(e).hasPrefix(args[4]) { item = e }
        return item == nil && role(e) != kAXMenuBarRole
    }
    guard let item else { print("no item \(args[4])"); AXUIElementPerformAction(popup, kAXCancelAction as CFString); exit(1) }
    AXUIElementPerformAction(item, kAXPressAction as CFString)
    print("picked \(name(item))")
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
    var mine = list.filter { ($0[kCGWindowOwnerPID as String] as? pid_t) == pid && ($0[kCGWindowLayer as String] as? Int) == 0 }
    if args.count > 3 { mine = mine.filter { (($0[kCGWindowName as String] as? String) ?? "").contains(args[3]) } }
    let largest = mine.max { a, b in
        let ra = (a[kCGWindowBounds as String] as? [String: Double]) ?? [:], rb = (b[kCGWindowBounds as String] as? [String: Double]) ?? [:]
        return (ra["Width"] ?? 0) * (ra["Height"] ?? 0) < (rb["Width"] ?? 0) * (rb["Height"] ?? 0)
    }
    guard let id = largest?[kCGWindowNumber as String] as? Int else { print("no window"); exit(1) }
    print(id)
case "panel-id":
    let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
    let mine = list.filter { ($0[kCGWindowOwnerPID as String] as? pid_t) == pid && (($0[kCGWindowLayer as String] as? Int) ?? 0) > 0
        && ((($0[kCGWindowBounds as String] as? [String: Double])?["Height"]) ?? 0) > 60 }
    let largest = mine.max { a, b in
        let ra = (a[kCGWindowBounds as String] as? [String: Double]) ?? [:], rb = (b[kCGWindowBounds as String] as? [String: Double]) ?? [:]
        return (ra["Width"] ?? 0) * (ra["Height"] ?? 0) < (rb["Width"] ?? 0) * (rb["Height"] ?? 0)
    }
    guard let id = largest?[kCGWindowNumber as String] as? Int else { print("no window"); exit(1) }
    print(id)
case "extras":
    guard let bar = attr(app, "AXExtrasMenuBar"), CFGetTypeID(bar) == AXUIElementGetTypeID() else { print("no menu bar item"); exit(1) }
    let items = children(bar as! AXUIElement)
    guard let item = items.first else { print("no menu bar item"); exit(1) }
    let result = AXUIElementPerformAction(item, kAXPressAction as CFString)
    print(result == .success ? "pressed menu bar item “\(name(item))”" : "press failed \(result.rawValue)")
case "resize":
    guard args.count >= 5, let w = Double(args[3]), let h = Double(args[4]),
          let window = windows().first(where: { string($0, kAXSubroleAttribute) == kAXStandardWindowSubrole }) else { exit(2) }
    var size = CGSize(width: w, height: h)
    var origin = CGPoint(x: 60, y: 60)
    if let value = AXValueCreate(.cgPoint, &origin) { AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, value) }
    if let value = AXValueCreate(.cgSize, &size) { AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, value) }
    print("resized")
case "key":
    guard args.count >= 4 else { exit(2) }
    let codes: [String: CGKeyCode] = ["return": 36, "escape": 53, "tab": 48, "delete": 51, "space": 49, "down": 125, "up": 126,
                                      "a": 0, "s": 1, "d": 2, "f": 3, "h": 4, "g": 5, "z": 6, "x": 7, "c": 8, "v": 9, "b": 11, "q": 12,
                                      "w": 13, "e": 14, "r": 15, "y": 16, "t": 17, "1": 18, "2": 19, "3": 20, "4": 21, "6": 22, "5": 23,
                                      "9": 25, "7": 26, "8": 28, "0": 29, "o": 31, "u": 32, "i": 34, "p": 35, "l": 37, "j": 38, "k": 40,
                                      "n": 45, "m": 46, ".": 47, ",": 43, "/": 44]
    guard let code = codes[args[3]] else { print("unknown key"); exit(2) }
    var flags = CGEventFlags()
    let mods = args.count > 4 ? args[4] : ""
    if mods.contains("cmd") { flags.insert(.maskCommand) }
    if mods.contains("shift") { flags.insert(.maskShift) }
    if mods.contains("option") { flags.insert(.maskAlternate) }
    if mods.contains("ctrl") { flags.insert(.maskControl) }
    for down in [true, false] {
        let event = CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: down)
        event?.flags = flags
        event?.postToPid(pid)
        Thread.sleep(forTimeInterval: 0.03)
    }
    print("sent \(args[3]) \(mods)")
case "type":
    guard args.count >= 4 else { exit(2) }
    for scalar in args[3].utf16 {
        for down in [true, false] {
            let event = CGEvent(keyboardEventSource: nil, virtualKey: 0, keyDown: down)
            var unit = scalar
            event?.keyboardSetUnicodeString(stringLength: 1, unicodeString: &unit)
            event?.postToPid(pid)
        }
        Thread.sleep(forTimeInterval: 0.01)
    }
    print("typed")
default:
    print("unknown command"); exit(2)
}
