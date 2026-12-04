// Fixed JXA program. Model arguments are data; the target must already be open.
function run(argv) {
    const se = Application("System Events");
    const matches = se.applicationProcesses.whose({bundleIdentifier: argv[0]})();
    if (matches.length !== 1) throw Error("Open the selected app on this Mac first.");
    const app = matches[0];
    const request = JSON.parse(argv[1]);
    const silicon = argv[2] === "apple_silicon";
    return JSON.stringify(connectedAction(se, app, request, silicon));
}

function read(get) {
    try { return get(); } catch (_) { return undefined; }
}
function text(value) {
    return typeof value === "string" || typeof value === "number" ? String(value) : "";
}
// System Events can return a value through an indexed attribute or a
// direct UI element property when its by-name attribute specifier fails.
function node(el) {
    const names = read(() => el.attributes.name());
    const values = Object.create(null);
    function attr(key) {
        if (!(key in values)) {
            let value;
            const i = Array.isArray(names) ? names.indexOf(key) : -1;
            if (i >= 0) value = read(() => el.attributes[i].value());
            if (value == null || value === "") {
                if (i >= 0 || !Array.isArray(names)) {
                    const named = read(() => el.attributes.byName(key).value());
                    if (named != null) value = named;
                }
            }
            values[key] = value;
        }
        return values[key];
    }
    function prop(key) { return read(() => el[key]()); }
    const role = text(attr("AXRole")) || text(prop("role"));
    const subrole = text(attr("AXSubrole")) || text(prop("subrole"));
    const protectedContent = attr("AXContainsProtectedContent");
    const unreadableProtection = Array.isArray(names) &&
        ((names.includes("AXContainsProtectedContent") && protectedContent == null) ||
         (names.includes("AXSubrole") && !subrole && values.AXSubrole == null && prop("subrole") === undefined));
    const secure = !role || role === "AXSecureTextField" || subrole === "AXSecureTextField" ||
        protectedContent === true || protectedContent === 1 || /^(true|yes|1)$/i.test(text(protectedContent)) ||
        unreadableProtection;
    function fill(value) {
        const i = Array.isArray(names) ? names.indexOf("AXValue") : -1;
        const field = i >= 0 ? el.attributes[i] : el.attributes.byName("AXValue");
        field.value = value;
    }
    return {el, attr, prop, role, secure, fill};
}

// Preserve genuinely untitled windows while omitting titles that could not be
// read. Secure elements must be filtered before consulting any title field.
function windowTitle(n) {
    let empty;
    for (const get of [() => n.attr("AXTitle"), () => n.prop("title"), () => n.prop("name")]) {
        const value = get();
        if (typeof value === "string") {
            if (value) return value;
            empty = "";
        }
    }
    return empty;
}

const windowLimit = 32;

function windowInventory(app) {
    const count = app.windows.length, list = [];
    for (let i = 0; i < Math.min(count, windowLimit); i++) {
        const el = app.windows[i], n = node(el);
        if (n.secure) continue;
        const title = windowTitle(n);
        if (title !== undefined && title.length <= 512) list.push({el, window:title});
    }
    return {list, truncated:count > windowLimit};
}

function connectedAction(se, app, request, silicon) {
    if (silicon && (request.action === "list_windows" || request.window !== undefined)) {
        const {list, truncated} = windowInventory(app);
        if (request.action === "list_windows") {
            const windows = [];
            let bytes = 0;
            for (const entry of list) {
                const item = {window:entry.window};
                bytes += JSON.stringify(item).length * 3 + 1;
                if (bytes > 56000) return {windows, truncated:true};
                windows.push(item);
            }
            return {windows, truncated};
        }
        if (truncated) throw Error("Too many windows to verify a unique title. Close some windows and retry.");
        const matches = list.filter(item => item.window === request.window);
        if (!matches.length) throw Error("The selected window changed or is unavailable. List windows again.");
        if (matches.length !== 1) throw Error("Several windows have that title. Choose a uniquely named window.");
        return windowAction(se, app, matches[0].el, request, true);
    }
    if (!app.windows.length) throw Error("The selected app has no accessible window.");
    return windowAction(se, app, app.windows[0], request, silicon);
}

// Quartz posts to the connected process, even if a different app takes focus
// between the last Accessibility check and event delivery.
function quartzInput() {
    ObjC.import("AppKit");
    ObjC.import("CoreGraphics");
    // Not all macOS BridgeSupport versions describe this public Quartz API.
    if (typeof $.CGPreflightPostEventAccess !== "function")
        ObjC.bindFunction("CGPreflightPostEventAccess", ["bool", []]);
    const namedKeys = {return:36, enter:36, escape:53, tab:48, delete:51, backspace:51,
        space:49, up:126, down:125, left:123, right:124};
    const flags = {command:$.kCGEventFlagMaskCommand, shift:$.kCGEventFlagMaskShift,
        option:$.kCGEventFlagMaskAlternate, control:$.kCGEventFlagMaskControl};

    function unicodeKeyPair(ch, mask) {
        if (Array.from(ch).length !== 1) throw Error("Provide one character.");
        return [true, false].map(down => {
            const event = $.CGEventCreateKeyboardEvent(null, 0, down);
            $.CGEventSetFlags(event, mask || 0);
            const units = Ref();
            $.CFStringGetCharacters($(ch), {location:0, length:ch.length}, units);
            $.CGEventKeyboardSetUnicodeString(event, ch.length, units);
            return event;
        });
    }
    function keyPair(key, modifiers) {
        let mask = 0;
        for (const modifier of modifiers) mask |= flags[modifier];
        let code = namedKeys[key.toLowerCase()];
        if (code === undefined) {
            // Use the active keyboard layout for physical shortcuts. A Unicode
            // override alone cannot reliably represent a Command shortcut.
            for (const shift of [0, flags.shift]) {
                for (let i = 0; i < 128; i++) {
                    const sample = $.CGEventCreateKeyboardEvent(null, i, true);
                    $.CGEventSetFlags(sample, shift);
                    const event = $.NSEvent.eventWithCGEvent(sample);
                    if (event.type !== $.NSEventTypeKeyDown) continue;
                    const value = ObjC.unwrap(event.charactersIgnoringModifiers);
                    if (value === key) { code = i; mask |= shift; break; }
                }
                if (code !== undefined) break;
            }
            if (code === undefined) {
                if (modifiers.length) throw Error("That shortcut is unavailable in the current keyboard layout.");
                return unicodeKeyPair(key, mask);
            }
        }
        return [true, false].map(down => {
            const event = $.CGEventCreateKeyboardEvent(null, code, down);
            $.CGEventSetFlags(event, mask);
            return event;
        });
    }
    function textEvents(str) {
        const events = [];
        for (const ch of Array.from(str)) {
            if (ch === "\n") events.push(...keyPair("return", []));
            else if (ch === "\t") events.push(...keyPair("tab", []));
            else events.push(...unicodeKeyPair(ch, 0));
        }
        return events;
    }
    function wheel(direction, amount, point) {
        const delta = {up:[amount,0], down:[-amount,0], left:[0,amount], right:[0,-amount]}[direction];
        if (!delta) throw Error("Choose a valid scroll direction.");
        const event = $.CGEventCreateScrollWheelEvent2(null, $.kCGScrollEventUnitLine, 2, delta[0], delta[1], 0);
        $.CGEventSetLocation(event, point);
        return event;
    }
    function mouseClick(point, button, clicks, modifiers) {
        let mask = 0;
        for (const modifier of modifiers) mask |= flags[modifier];
        const right = button === "right";
        const downType = right ? $.kCGEventRightMouseDown : $.kCGEventLeftMouseDown;
        const upType = right ? $.kCGEventRightMouseUp : $.kCGEventLeftMouseUp;
        const btn = right ? $.kCGMouseButtonRight : $.kCGMouseButtonLeft;
        const events = [];
        for (let state = 1; state <= clicks; state++) {
            for (const type of [downType, upType]) {
                const event = $.CGEventCreateMouseEvent(null, type, point, btn);
                $.CGEventSetIntegerValueField(event, $.kCGMouseEventClickState, state);
                if (mask) $.CGEventSetFlags(event, mask);
                events.push(event);
            }
        }
        return events;
    }
    function mouseDrag(fromPoint, toPoint) {
        const steps = 8;
        const events = [$.CGEventCreateMouseEvent(null, $.kCGEventLeftMouseDown, fromPoint, $.kCGMouseButtonLeft)];
        for (let s = 1; s <= steps; s++) {
            const t = s / steps;
            const p = {
                x: fromPoint.x + (toPoint.x - fromPoint.x) * t,
                y: fromPoint.y + (toPoint.y - fromPoint.y) * t
            };
            events.push($.CGEventCreateMouseEvent(null, $.kCGEventLeftMouseDragged, p, $.kCGMouseButtonLeft));
        }
        events.push($.CGEventCreateMouseEvent(null, $.kCGEventLeftMouseUp, toPoint, $.kCGMouseButtonLeft));
        return events;
    }
    function post(pid, events) {
        if (!$.CGPreflightPostEventAccess())
            throw Error("Allow ShadowCode in Privacy & Security → Accessibility to send input.");
        for (const event of events) $.CGEventPostToPid(pid, event);
    }
    return {keyPair, textEvents, wheel, mouseClick, mouseDrag, post};
}

function windowAction(se, app, win, request, silicon, input) {
    const maxNodes = 200, maxDepth = 12, maxLabel = 160, maxTitle = 512;
    function summary(n, winBounds) {
        const editable = ["AXTextField", "AXTextArea"].includes(n.role);
        const button = ["AXButton", "AXCheckBox", "AXRadioButton", "AXPopUpButton", "AXMenuButton"].includes(n.role);
        // Some identifiers contain current field values (e.g. "id;value:…").
        // Only stable identifiers for controls may appear in a receipt.
        const rawID = button || editable ? text(n.attr("AXIdentifier")) : "";
        const identifier = /^[A-Za-z0-9_.:-]{1,160}$/.test(rawID) ? rawID : "";
        let label = text(n.attr("AXTitle")) || text(n.prop("title")) || text(n.attr("AXDescription"));
        if (!label) {
            const generic = (text(n.prop("roleDescription")) || n.role.replace(/^AX/, "")).toLowerCase();
            const name = editable ? "" : text(n.prop("name"));
            if (name.toLowerCase() !== generic) label = name;
            if (!label) {
                const desc = text(n.prop("description"));
                if (desc.toLowerCase() !== generic) label = desc;
            }
        }
        if (!label) label = text(n.attr("AXHelp")) || text(n.prop("help")) || identifier;
        const view = {role:n.role, label:label.slice(0, maxLabel)};
        if (identifier) view.identifier = identifier;
        const attrEnabled = n.attr("AXEnabled");
        const enabled = attrEnabled == null ? n.prop("enabled") : attrEnabled;
        if (enabled === false || enabled === 0 || /^(false|no|0)$/i.test(text(enabled))) {
            view.enabled = false;
            view.actionable = false;
        }
        if (label.length > maxLabel || (!label && !identifier)) view.actionable = false;
        if (n.role === "AXStaticText") {
            const value = n.attr("AXValue");
            const visible = text(value == null || value === "" ? n.prop("value") : value);
            if (visible) view.value = visible.slice(0, 256);
        } else if (n.role === "AXCheckBox" || n.role === "AXRadioButton") {
            const value = n.attr("AXValue");
            const checked = value == null ? n.prop("value") : value;
            if (checked === 1 || checked === true || checked === 0 || checked === false) {
                view.checked = checked === 1 || checked === true;
            }
        }
        if (silicon && winBounds) {
            const pos = read(() => n.el.position()), size = read(() => n.el.size());
            if (Array.isArray(pos) && pos.length === 2 && pos.every(Number.isFinite) &&
                Array.isArray(size) && size.length === 2 && size.every(Number.isFinite) &&
                size[0] > 0 && size[1] > 0) {
                view.bounds = {
                    x: Math.round(pos[0] - winBounds.x),
                    y: Math.round(pos[1] - winBounds.y),
                    width: Math.round(size[0]),
                    height: Math.round(size[1])
                };
            }
        }
        return view;
    }
    function children(n) {
        // Indexed paths must use the identical child order for inspect and act.
        // The AX array can contain SwiftUI descendants absent from uiElements.
        const ax = n.attr("AXChildren");
        if (Array.isArray(ax) && ax.length) {
            const bounded = ax.slice(0, maxNodes);
            if (bounded.every(e => e && typeof e.role === "function")) return bounded;
        }
        const elements = read(() => n.el.uiElements());
        return Array.isArray(elements) ? elements : [];
    }
    const root = node(win);
    if (root.secure) throw Error("The window is protected or inaccessible.");
    const title = windowTitle(root);
    if (silicon && (title === undefined || (request.window !== undefined && title !== request.window)))
        throw Error("The selected window changed or cannot be verified. List windows again.");
    const fullTitle = title || "";
    const window = fullTitle.slice(0, maxTitle);
    function recheckWindow() {
        const checked = node(win);
        if (checked.secure || windowTitle(checked) !== fullTitle)
            throw Error("The selected window changed. Inspect it again.");
    }
    function bounds(el) {
        const pos = read(() => el.position()), size = read(() => el.size());
        if (![pos, size].every(pair => Array.isArray(pair) && pair.length === 2 && pair.every(Number.isFinite)) ||
            size[0] <= 0 || size[1] <= 0) throw Error("Could not verify the window bounds.");
        return {x:pos[0], y:pos[1], width:size[0], height:size[1]};
    }
    // Read a declared attribute strictly. An unreadable focus is not evidence
    // that the focused field is safe. No AX value or field contents are read.
    function appAttribute(key) {
        const names = app.attributes.name();
        const i = names.indexOf(key);
        if (i < 0) return undefined;
        return app.attributes[i].value();
    }
    function checkFocusedField(requireField) {
        let field;
        try { field = appAttribute("AXFocusedUIElement"); }
        catch (_) { throw Error("Could not verify the focused control. Inspect the app again."); }
        if (requireField && !field) throw Error("Could not verify the focused control. Inspect the app again.");
        for (let depth = 0; field; depth++) {
            const current = node(field);
            if (current.secure || depth >= 32)
                throw Error("The focused control is protected or inaccessible.");
            if (current.role === "AXWindow" || current.role === "AXApplication") break;
            field = current.attr("AXParent");
        }
    }
    if (silicon && ["focus","screenshot","keystroke","scroll","click","drag","type_text","menu_action"].includes(request.action)) {
        if (fullTitle.length > maxTitle)
            throw Error("The selected window changed or cannot be verified. Inspect it again.");
        const pid = app.unixId(), target = bounds(win);
        if (!Number.isSafeInteger(pid) || pid <= 0) throw Error("Could not identify the connected process.");
        if (request.action === "screenshot") {
            checkFocusedField(false);
            return {window, pid, bounds:target};
        }

        // System Events window specifiers can follow a new front window.
        // Record geometry and title before activating, then verify the focused
        // window independently. Refuse indistinguishable same-app windows.
        function matchesTarget(el) {
            const n = node(el);
            if (n.secure || windowTitle(n) !== fullTitle) return false;
            const b = bounds(el);
            return b.x === target.x && b.y === target.y && b.width === target.width && b.height === target.height;
        }
        if (app.windows.length > windowLimit || app.windows().filter(matchesTarget).length !== 1)
            throw Error("The selected window is ambiguous. Choose a uniquely identifiable window.");
        function targetIsFocused() {
            if (app.unixId() !== pid || !app.frontmost()) return false;
            const focused = appAttribute("AXFocusedWindow");
            return !!focused && matchesTarget(focused);
        }
        if (!targetIsFocused()) {
            try { win.actions.byName("AXRaise").perform(); } catch (_) {}
            app.frontmost = true;
            // Allow activation to complete, without queuing any input.
            const until = Date.now() + 750;
            while (!targetIsFocused() && Date.now() < until) delay(0.025);
        }
        function verifyTarget() {
            if (!targetIsFocused()) throw Error("The target window lost focus. Inspect it again.");
        }
        function windowPoint(x, y) {
            if (typeof x !== "number" || typeof y !== "number" || !Number.isFinite(x) || !Number.isFinite(y) ||
                x < 0 || x >= target.width || y < 0 || y >= target.height)
                throw Error("Coordinates must stay inside the selected window bounds.");
            return {x: target.x + x, y: target.y + y};
        }
        verifyTarget();
        if (request.action === "focus") return {performed:"focus", window};

        if (request.action === "menu_action") {
            const menuPath = request.menu_path;
            if (!Array.isArray(menuPath) || menuPath.length < 2 || menuPath.length > 4)
                throw Error("Provide menu_path with 2 to 4 menu item names.");
            let item;
            try {
                item = app.menuBars[0].menuBarItems.byName(menuPath[0]);
                for (let i = 1; i < menuPath.length; i++) {
                    item = item.menus[0].menuItems.byName(menuPath[i]);
                }
            } catch (_) {
                throw Error("The requested menu item was not found.");
            }
            const itemNode = node(item);
            if (itemNode.secure) throw Error("The requested menu item is protected or inaccessible.");
            const itemEnabled = itemNode.attr("AXEnabled");
            const enabled = itemEnabled == null ? itemNode.prop("enabled") : itemEnabled;
            if (enabled === false || enabled === 0 || /^(false|no|0)$/i.test(text(enabled)))
                throw Error("The requested menu item is currently disabled.");
            checkFocusedField(false);
            verifyTarget();
            item.click();
            return {performed:"menu_action", window, menu_path:menuPath};
        }

        const transport = input || quartzInput();
        const modifiers = request.modifiers || [];
        const amount = request.amount === undefined ? 3 : request.amount;
        let events;
        if (request.action === "keystroke") {
            events = transport.keyPair(request.key, modifiers);
        } else if (request.action === "type_text") {
            const chars = Array.from(typeof request.text === "string" ? request.text : "");
            if (!chars.length || chars.length > 500)
                throw Error("Text to type must be between 1 and 500 characters.");
            events = transport.textEvents(request.text);
        } else if (request.action === "click") {
            const button = request.button || "left";
            const clicks = request.clicks === undefined ? 1 : request.clicks;
            if (button !== "left" && button !== "right")
                throw Error("Choose button left or right.");
            if (!Number.isInteger(clicks) || clicks < 1 || clicks > 2)
                throw Error("Clicks must be 1 or 2.");
            const point = windowPoint(request.x, request.y);
            events = transport.mouseClick(point, button, clicks, modifiers);
        } else if (request.action === "drag") {
            const fromPoint = windowPoint(request.x, request.y);
            const toPoint = windowPoint(request.to_x, request.to_y);
            events = transport.mouseDrag(fromPoint, toPoint);
        } else {
            if (!Number.isInteger(amount) || amount < 1 || amount > 20)
                throw Error("Scroll amount must be an integer between 1 and 20.");
            const point = request.x !== undefined || request.y !== undefined
                ? windowPoint(request.x, request.y)
                : {x:target.x + target.width / 2, y:target.y + target.height / 2};
            events = [transport.wheel(request.direction, amount, point)];
        }
        checkFocusedField(request.action === "keystroke" || request.action === "type_text");
        verifyTarget();
        transport.post(pid, events);
        if (request.action === "scroll") return {performed:"scroll", window, direction:request.direction, amount};
        if (request.action === "click") return {performed:"click", window, x:request.x, y:request.y, button:request.button || "left", clicks:request.clicks === undefined ? 1 : request.clicks, modifiers};
        if (request.action === "drag") return {performed:"drag", window, x:request.x, y:request.y, to_x:request.to_x, to_y:request.to_y};
        if (request.action === "type_text") return {performed:"type_text", window, length:Array.from(request.text).length};
        return {performed:"keystroke", window, key:request.key, modifiers};
    }
    if (request.action === "focus") {
        if (request.window && fullTitle !== request.window)
            throw Error("The window changed. Inspect it again.");
        app.frontmost = true;
        try { win.actions.byName("AXRaise").perform(); } catch (_) {}
        return {performed:"focus", window};
    }
    if (request.action === "screenshot") {
        if (request.window && fullTitle !== request.window)
            throw Error("The window changed. Inspect it again.");
        app.frontmost = true;
        try { win.actions.byName("AXRaise").perform(); } catch (_) {}
        const pos = read(() => win.position());
        const size = read(() => win.size());
        if (!Array.isArray(pos) || pos.length < 2 || !Array.isArray(size) || size.length < 2)
            throw Error("Could not read window bounds for screenshot.");
        return {window, bounds:{x:Math.round(pos[0]), y:Math.round(pos[1]), width:Math.round(size[0]), height:Math.round(size[1])}};
    }
    if (request.action === "keystroke") {
        if (request.window && fullTitle !== request.window)
            throw Error("The window changed. Inspect it again.");
        const focused = read(() => app.attributes.byName("AXFocusedUIElement").value());
        if (focused && node(focused).secure)
            throw Error("Focused field is protected or inaccessible.");
        app.frontmost = true;
        const modMap = {command:"command down", shift:"shift down", option:"option down", control:"control down"};
        const using = (Array.isArray(request.modifiers) ? request.modifiers : []).map(m => modMap[m]).filter(Boolean);
        const keyCodes = {return:36, enter:36, escape:53, tab:48, delete:51, backspace:51, space:49, up:126, down:125, left:123, right:124};
        const lower = String(request.key || "").toLowerCase();
        if (Object.prototype.hasOwnProperty.call(keyCodes, lower)) {
            se.keyCode(keyCodes[lower], using.length ? {using} : undefined);
        } else {
            se.keystroke(String(request.key), using.length ? {using} : undefined);
        }
        return {performed:"keystroke", window, key:request.key, modifiers:request.modifiers || []};
    }
    if (request.action === "scroll") {
        if (request.window && fullTitle !== request.window)
            throw Error("The window changed. Inspect it again.");
        app.frontmost = true;
        const amount = Math.max(1, Math.min(20, Number(request.amount) || 3));
        const dirCodes = {up:126, down:125, left:123, right:124};
        const code = dirCodes[request.direction];
        if (!code) throw Error("Choose scroll direction up, down, left, or right.");
        for (let s = 0; s < amount; s++) se.keyCode(code);
        return {performed:"scroll", window, direction:request.direction, amount};
    }
    if (request.action === "inspect") {
        let winBounds;
        if (silicon) {
            try { winBounds = bounds(win); } catch (_) {}
        }
        const controls = [], queue = [{el:win, path:[]}];
        let bytes = 0;
        for (let i = 0; i < queue.length; i++) {
            const current = queue[i], n = i === 0 ? root : node(current.el);
            if (n.secure) continue;
            const view = summary(n, winBounds);
            if (view.label || ["AXTextField", "AXTextArea", "AXButton", "AXCheckBox", "AXStaticText"].includes(view.role)) {
                const item = Object.assign({path:current.path}, view);
                // UTF-8 never needs more than three bytes per UTF-16 code unit.
                bytes += JSON.stringify(item).length * 3 + 1;
                if (bytes > 56000) break;
                controls.push(item);
            }
            if (current.path.length >= maxDepth || queue.length >= maxNodes) continue;
            const list = children(n);
            for (let j = 0; j < list.length && queue.length < maxNodes; j++) {
                queue.push({el:list[j], path:current.path.concat(j)});
            }
        }
        if (silicon && request.window !== undefined) recheckWindow();
        return winBounds ? {window, bounds:winBounds, controls} : {window, controls};
    }
    if (fullTitle.length > maxTitle) throw Error("The window title is too long to verify safely.");
    if (fullTitle !== request.window) throw Error("The window changed. Inspect it again.");
    let current = root;
    for (const index of request.path) {
        const child = children(current)[index];
        if (!child) throw Error("The control moved. Inspect the window again.");
        current = node(child);
        if (current.secure) throw Error("The control is protected or inaccessible.");
    }
    const view = summary(current);
    if (view.actionable === false || view.role !== request.role || view.label !== request.label)
        throw Error("The control changed or has no reliable label. Inspect it again.");
    const expectedID = request.identifier || "";
    if (expectedID !== (view.identifier || "") && !(expectedID === "" && view.identifier === view.label))
        throw Error("The control identifier changed or was omitted. Inspect it again and copy its identifier.");
    if (silicon) recheckWindow();
    if (request.action === "press") current.el.actions.byName("AXPress").perform();
    else if (request.action === "fill") {
        if (!["AXTextField", "AXTextArea"].includes(view.role)) throw Error("Choose an editable text control.");
        current.fill(request.text);
    } else throw Error("Choose inspect, press or fill.");
    return {performed:request.action, role:view.role, label:view.label};
}
