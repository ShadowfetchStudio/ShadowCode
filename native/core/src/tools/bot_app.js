// Fixed JXA program. Model arguments are data; the target must already be open.
function run(argv) {
    const se = Application("System Events");
    const matches = se.applicationProcesses.whose({bundleIdentifier: argv[0]})();
    if (matches.length !== 1) throw Error("Open the selected app on this Mac first.");
    const app = matches[0];
    if (!app.windows.length) throw Error("The selected app has no accessible window.");
    return JSON.stringify(windowAction(se, app, app.windows[0], JSON.parse(argv[1])));
}

function windowAction(se, app, win, request) {
    const maxNodes = 200, maxDepth = 12, maxLabel = 160, maxTitle = 512;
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
                    if (i >= 0 || !Array.isArray(names)) value = read(() => el.attributes.byName(key).value());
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
    function summary(n) {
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
    const fullTitle = text(root.attr("AXTitle")) || text(root.prop("title")) || text(root.prop("name"));
    const window = fullTitle.slice(0, maxTitle);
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
        const controls = [], queue = [{el:win, path:[]}];
        let bytes = 0;
        for (let i = 0; i < queue.length; i++) {
            const current = queue[i], n = i === 0 ? root : node(current.el);
            if (n.secure) continue;
            const view = summary(n);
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
        return {window, controls};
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
    if (request.action === "press") current.el.actions.byName("AXPress").perform();
    else if (request.action === "fill") {
        if (!["AXTextField", "AXTextArea"].includes(view.role)) throw Error("Choose an editable text control.");
        current.fill(request.text);
    } else throw Error("Choose inspect, press or fill.");
    return {performed:request.action, role:view.role, label:view.label};
}
