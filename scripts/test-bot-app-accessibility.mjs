import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { readFileSync } from "node:fs";
import { Script, createContext } from "node:vm";
import test from "node:test";

const source = readFileSync(new URL("../native/core/src/tools/bot_app.js", import.meta.url), "utf8");
const sandbox = createContext({});
new Script(source).runInContext(sandbox);
const windowAction = (window, request) => JSON.parse(JSON.stringify(sandbox.windowAction(null, null, window, request, true)));

function element(role, attrs = {}, properties = {}) {
    const values = { AXRole: role, ...attrs };
    const keys = Object.keys(values);
    const accesses = [];
    const attributes = keys.map(key => ({
        value() {
            accesses.push(key);
            return typeof values[key] === "function" ? values[key]() : values[key];
        }
    }));
    attributes.name = () => keys;
    // Simulate System Events resolving these attributes by index only.
    attributes.byName = () => { throw Error("invalid by-name specifier"); };
    const e = {
        attributes, accesses, role: () => role, uiElements: () => [],
        actions: { byName: name => ({ perform: () => {e.action = name;} }) },
        ...properties
    };
    return e;
}
function tree(children) {
    return element("AXWindow", { AXTitle: "Calculator", AXChildren: children });
}
const inspect = root => windowAction(root, { action: "inspect" });
const press = (root, item) => windowAction(root, { ...item, window: "Calculator", action: "press" });

test("recovers Calculator button labels and reads the bounded visible display", () => {
    const keys = [
        element("AXButton", { AXDescription: 0, AXIdentifier: "Zero" }),
        element("AXButton", { AXIdentifier: "Seven" }, {name: () => "7"}),
        element("AXButton", {}, {description: () => "Add", roleDescription: () => "button"}),
        element("AXButton", { AXIdentifier: "AllClear" }, {name: () => "button", description: () => "button"}),
        element("AXButton", { AXHelp: "Multiply" }),
        element("AXStaticText", {AXDescription: "Edit field", AXValue: "thirty one point two five"}),
        element("AXStaticText", {AXValue: 0}),
        element("AXStaticText", {}, {value: () => "x".repeat(300)})
    ];
    const {controls} = inspect(tree(keys));
    assert.deepEqual(controls.slice(1,6).map(c => c.label), ["0", "7", "Add", "AllClear", "Multiply"]);
    assert.equal(controls[1].identifier, "Zero");
    assert.equal(controls[6].value, "thirty one point two five");
    assert.equal(controls[7].value, "0");
    assert.equal(controls[8].value.length, 256);
    press(tree(keys), controls[1]);
    assert.equal(keys[0].action, "AXPress");
});

test("rejects replaced targets, changed identifiers, and unreliable labels", () => {
    const before = element("AXButton", {AXTitle:"Clear", AXIdentifier:"ClearOne"});
    const receipt = inspect(tree([before])).controls[1];
    const {identifier, ...missingID} = receipt;
    assert.throws(() => press(tree([before]), missingID), /identifier/);
    assert.equal(before.action, undefined);
    for (const replacement of [
        element("AXButton", {AXTitle:"Cancel", AXIdentifier:"ClearOne"}),
        element("AXButton", {AXTitle:"Clear", AXIdentifier:"ClearTwo"}),
        element("AXCheckBox", {AXTitle:"Clear", AXIdentifier:"ClearOne"}),
    ]) {
        assert.throws(() => press(tree([replacement]), receipt), /changed/);
        assert.equal(replacement.action, undefined);
    }
    for (const button of [element("AXButton"), element("AXButton", {AXTitle:"x".repeat(200)})]) {
        const root = tree([button]), item = inspect(root).controls[1];
        assert.equal(item.actionable, false);
        assert.throws(() => press(root, item), /reliable label/);
    }
});

test("a disabled control cannot be used from an earlier enabled receipt", () => {
    const before = tree([element("AXButton", {AXTitle:"Seven", AXEnabled:true})]);
    const prior = inspect(before).controls[1];
    for (const button of [
        element("AXButton", {AXTitle:"Seven", AXEnabled:false}),
        element("AXButton", {AXTitle:"Seven"}, {enabled: () => false})
    ]) {
        const disabled = tree([button]), control = inspect(disabled).controls[1];
        assert.equal(control.enabled, false);
        assert.equal(control.actionable, false);
        assert.throws(() => press(disabled, prior));
        assert.equal(button.action, undefined);
    }
});

test("a protected ancestor hides even static children and cannot be crossed by a stale path", () => {
    const secret = element("AXStaticText", {AXTitle:"private", AXValue:"private value"});
    const safeButton = element("AXButton", {AXTitle:"Continue"});
    const group = element("AXGroup", {AXChildren:[safeButton]});
    const prior = inspect(tree([group])).controls.find(c => c.label === "Continue");
    for (const attrs of [{AXSubrole:"AXSecureTextField"}, {AXContainsProtectedContent:true}]) {
        const protectedGroup = element("AXGroup", {...attrs, AXChildren:[secret]});
        const root = tree([protectedGroup]);
        assert.equal(inspect(root).controls.length, 1);
        assert.throws(() => press(root, prior), /protected/);
        assert.ok(!protectedGroup.accesses.includes("AXChildren"));
        assert.deepEqual(secret.accesses, []);
    }
    const input = element("AXTextField", {AXTitle:"Search",AXValue:"unsubmitted draft",AXIdentifier:"input;value:secret"});
    const controls = inspect(tree([input])).controls;
    assert.ok(!JSON.stringify(controls).includes("secret"));
    assert.ok(!input.accesses.includes("AXValue"));
});


test("JavaScript for Automation preserves actual numeric zero in the fixture", {skip: process.platform !== "darwin"}, () => {
    const fixture = `${source.replace("function run(argv)", "function runLiveAdapter(argv)")}
${element.toString()}
${tree.toString()}
function run() {
    const window = tree([element("AXStaticText", {AXValue:0}), element("AXButton", {AXDescription:0, AXIdentifier:"Zero"})]);
    return JSON.stringify(windowAction(null, null, window, {action:"inspect"}, true));
}`;
    const output = execFileSync("/usr/bin/osascript", ["-l", "JavaScript", "-e", fixture], {encoding:"utf8"});
    const {controls} = JSON.parse(output);
    assert.equal(controls[1].value, "0");
    assert.equal(controls[2].label, "0");
    assert.equal(controls[2].identifier, "Zero");
});

function inputFixture() {
    const positioned = title => element("AXWindow", {AXTitle:title}, {
        position:() => [-800, 20], size:() => [800, 600]
    });
    const win = positioned("Notes"), other = positioned("Other");
    const state = {frontmost:false, focusedWindow:other, field:element("AXTextArea"), windows:[win, other]};
    const app = element("AXApplication", {
        AXFocusedWindow:() => state.focusedWindow,
        AXFocusedUIElement:() => state.field
    }, {unixId:() => 137, windows:() => state.windows});
    Object.defineProperty(app, "frontmost", {
        get() {return () => state.frontmost;},
        set(value) { state.frontmost = value; state.focusedWindow = win; }
    });
    const deliveries = [];
    const menuClicks = [];
    const saveItem = element("AXMenuItem", {AXTitle:"Save", AXEnabled:true}, {click:() => menuClicks.push("File>Save")});
    const disabledItem = element("AXMenuItem", {AXTitle:"Revert", AXEnabled:false}, {click:() => menuClicks.push("File>Revert")});
    const secretItem = element("AXMenuItem", {AXTitle:"Reveal Key", AXContainsProtectedContent:true}, {click:() => menuClicks.push("File>Reveal Key")});
    const subItem = element("AXMenuItem", {AXTitle:"PDF", AXEnabled:true}, {click:() => menuClicks.push("File>Export>PDF")});
    const exportMenu = element("AXMenuItem", {AXTitle:"Export"}, {
        menus:[{menuItems:{byName:name => { if (name === "PDF") return subItem; throw Error("missing"); }}}]
    });
    const fileMenuBarItem = element("AXMenuBarItem", {AXTitle:"File"}, {
        menus:[{menuItems:{byName:name => {
            if (name === "Save") return saveItem;
            if (name === "Revert") return disabledItem;
            if (name === "Reveal Key") return secretItem;
            if (name === "Export") return exportMenu;
            throw Error("missing");
        }}}]
    });
    app.menuBars = [{menuBarItems:{byName:name => {
        if (name === "File") return fileMenuBarItem;
        throw Error("missing");
    }}}];
    const transport = {
        keyPair:(key, mods) => [{key, mods, down:true}, {key, mods, down:false}],
        textEvents:str => [{text:str}],
        wheel:(direction, amount, point) => ({direction, amount, point}),
        mouseClick:(point, button, clicks, mods) => [{point, button, clicks, mods}],
        mouseDrag:(fromPoint, toPoint) => [{fromPoint, toPoint}],
        post:(pid, events) => deliveries.push(JSON.parse(JSON.stringify({pid, events})))
    };
    const action = request => JSON.parse(JSON.stringify(
        sandbox.windowAction(null, app, win, request, true, transport)));
    return {action, app, win, other, state, deliveries, menuClicks, transport};
}

test("Apple Silicon raises the intended window and addresses shortcuts to its process", () => {
    const {action, deliveries, state} = inputFixture();
    assert.equal(action({action:"focus", window:"Notes"}).performed, "focus");
    assert.equal(state.frontmost, true);
    const result = action({action:"keystroke", key:"a", modifiers:["command"]});
    assert.equal(result.key, "a");
    assert.deepEqual(deliveries, [{pid:137, events:[
        {key:"a", mods:["command"], down:true}, {key:"a", mods:["command"], down:false}
    ]}]);
});

test("Apple Silicon emits one wheel event at the target center, including negative display coordinates", () => {
    const {action, deliveries} = inputFixture();
    for (const direction of ["up","down","left","right"]) {
        assert.equal(action({action:"scroll", direction}).amount, 3);
        assert.deepEqual(deliveries.at(-1), {pid:137, events:[{direction, amount:3, point:{x:-400, y:320}}]});
    }
    for (const amount of [0, -1, 3.4, 21, "5"])
        assert.throws(() => action({action:"scroll", direction:"up", amount}), /integer/);
    assert.equal(deliveries.length, 4);
});

test("Apple Silicon rejects stale or ambiguous windows, protected fields and late focus changes", () => {
    const {action, win, other, state, deliveries, transport} = inputFixture();
    const key = {action:"keystroke", key:"a"};
    assert.throws(() => action({...key, window:""}), /changed/);
    state.windows.push(win);
    assert.throws(() => action(key), /ambiguous/);
    state.windows.pop();
    state.field = element("AXTextField", {AXSubrole:"AXSecureTextField"});
    for (const request of [key, {action:"screenshot"}, {action:"scroll",direction:"down"}])
        assert.throws(() => action(request), /protected/);
    state.field = element("AXTextArea", {AXParent:element("AXGroup", {AXContainsProtectedContent:true})});
    assert.throws(() => action(key), /protected/);
    state.field = undefined;
    assert.throws(() => action(key), /focused control/);
    state.field = element("AXTextArea");
    transport.keyPair = () => { state.focusedWindow = other; return []; };
    assert.throws(() => action(key), /lost focus/);
    assert.deepEqual(deliveries, []);
});

test("Apple Silicon screenshot metadata does not activate a background app", () => {
    const {action, state} = inputFixture();
    assert.deepEqual(action({action:"screenshot"}), {
        window:"Notes", pid:137, bounds:{x:-800,y:20,width:800,height:600}
    });
    assert.equal(state.frontmost, false);
});

test("Quartz builds physical shortcuts, Unicode keys and signed wheel deltas without posting", {
    skip:process.platform !== "darwin" || process.arch !== "arm64"
}, () => {
    const fixture = `${source.replace("function run(argv)", "function runLiveAdapter(argv)")}
function run() {
    const transport = quartzInput();
    const inputPermission = $.CGPreflightPostEventAccess();
    let denied = false;
    try { transport.post(1, []); } catch (err) { denied = String(err).includes("Accessibility"); }
    const k = transport.keyPair("a", ["command"]);
    const emoji = transport.keyPair("🍎", []);
    const scrolls = ["up","down","left","right"].map(dir => {
        const e = transport.wheel(dir, 7, {x:-10,y:20});
        return [Number($.CGEventGetIntegerValueField(e,$.kCGScrollWheelEventDeltaAxis1)),
            Number($.CGEventGetIntegerValueField(e,$.kCGScrollWheelEventDeltaAxis2)),$.CGEventGetLocation(e)];
    });
    return JSON.stringify({inputPermission, denied, key:ObjC.unwrap($.NSEvent.eventWithCGEvent(k[0]).charactersIgnoringModifiers),
        command:(Number($.CGEventGetFlags(k[0])) & $.kCGEventFlagMaskCommand) !== 0,
        types:k.map(e => $.CGEventGetType(e)), emoji:ObjC.unwrap($.NSEvent.eventWithCGEvent(emoji[0]).characters),
        scrolls});
}`;
    const output = execFileSync("/usr/bin/osascript", ["-l","JavaScript","-e",fixture], {encoding:"utf8"});
    const data = JSON.parse(output);
    assert.equal(data.denied, !data.inputPermission);
    assert.equal(typeof data.inputPermission, "boolean");
    assert.equal(data.key, "a");
    assert.equal(data.command, true);
    assert.deepEqual(data.types, [10,11]);
    assert.equal(data.emoji, "🍎");
    assert.deepEqual(data.scrolls, [[7,0],[ -7,0],[0,7],[0,-7]].map(d => [...d,{x:-10,y:20}]));
});

test("window discovery selects an exact non-first window, handles untitled ambiguity, and skips protected titles", () => {
    const first = tree([]), second = element("AXWindow",{AXTitle:"Draft 2",AXChildren:[]});
    const hidden = element("AXWindow",{AXContainsProtectedContent:true,AXTitle:"Private"});
    const blank = element("AXWindow",{AXTitle:""});
    const app = {windows:[first,second,hidden,blank,element("AXWindow")]};
    const call = request => JSON.parse(JSON.stringify(sandbox.connectedAction(null,app,request,true)));
    assert.deepEqual(call({action:"list_windows"}), {windows:[{window:"Calculator"},{window:"Draft 2"},{window:""}],truncated:false});
    assert.equal(call({action:"inspect",window:"Draft 2"}).window, "Draft 2");
    assert.equal(call({action:"inspect",window:""}).window, "");
    assert.throws(() => call({action:"inspect",window:"Draft"}), /unavailable/);
    assert.ok(!hidden.accesses.includes("AXTitle"));
    app.windows.push(blank);
    assert.throws(() => call({action:"inspect",window:""}), /Several/);
    app.windows = Array(34).fill(first);
    assert.deepEqual(call({action:"list_windows"}), {windows:Array(32).fill({window:"Calculator"}),truncated:true});
    assert.throws(() => call({action:"inspect",window:"Calculator"}), /Too many/);
    app.windows = Array(32).fill(element("AXWindow",{AXTitle:"\u0001".repeat(512)}));
    const receipt = call({action:"list_windows"});
    assert.equal(receipt.truncated, true);
    assert.ok(Buffer.byteLength(JSON.stringify(receipt)) < 64000);
    app.windows = [];
    assert.deepEqual(call({action:"list_windows"}), {windows:[],truncated:false});
});

test("an inspected action refuses a window that changes during target traversal", () => {
    let title = "Calculator";
    const button = element("AXButton", {AXDescription:() => {title = "Other"; return "Seven";}});
    const root = element("AXWindow", {AXTitle:() => title, AXChildren:[button]});
    assert.throws(() => press(root, {role:"AXButton",label:"Seven",path:[0]}), /window changed/);
    assert.equal(button.action, undefined);
});

test("Apple Silicon supports window-relative click, drag, targeted scroll, type_text, and menu_action", () => {
    const {action, deliveries, menuClicks, state} = inputFixture();
    const clicked = action({action:"click", x:120, y:80, button:"right", clicks:2, modifiers:["command"]});
    assert.deepEqual(clicked, {performed:"click", window:"Notes", x:120, y:80, button:"right", clicks:2, modifiers:["command"]});
    assert.deepEqual(deliveries.at(-1), {pid:137, events:[{point:{x:-680, y:100}, button:"right", clicks:2, mods:["command"]}]});

    const dragged = action({action:"drag", x:10, y:20, to_x:310, to_y:220});
    assert.deepEqual(dragged, {performed:"drag", window:"Notes", x:10, y:20, to_x:310, to_y:220});
    assert.deepEqual(deliveries.at(-1), {pid:137, events:[{fromPoint:{x:-790, y:40}, toPoint:{x:-490, y:240}}]});

    const scrolled = action({action:"scroll", direction:"down", amount:5, x:50, y:60});
    assert.equal(scrolled.amount, 5);
    assert.deepEqual(deliveries.at(-1), {pid:137, events:[{direction:"down", amount:5, point:{x:-750, y:80}}]});

    const typed = action({action:"type_text", text:"Hello\n🍎"});
    assert.deepEqual(typed, {performed:"type_text", window:"Notes", length:7});
    assert.deepEqual(deliveries.at(-1), {pid:137, events:[{text:"Hello\n🍎"}]});

    assert.deepEqual(action({action:"menu_action", menu_path:["File", "Save"]}), {performed:"menu_action", window:"Notes", menu_path:["File", "Save"]});
    assert.deepEqual(action({action:"menu_action", menu_path:["File", "Export", "PDF"]}), {performed:"menu_action", window:"Notes", menu_path:["File", "Export", "PDF"]});
    assert.deepEqual(menuClicks, ["File>Save", "File>Export>PDF"]);

    // Reject out-of-bounds coordinates, disabled/protected menus, and secure fields.
    assert.throws(() => action({action:"click", x:800, y:10}), /window bounds/);
    assert.throws(() => action({action:"click", x:-1, y:10}), /window bounds/);
    assert.throws(() => action({action:"drag", x:10, y:10, to_x:10, to_y:600}), /window bounds/);
    assert.throws(() => action({action:"menu_action", menu_path:["File", "Revert"]}), /disabled/);
    assert.throws(() => action({action:"menu_action", menu_path:["File", "Reveal Key"]}), /protected/);
    assert.throws(() => action({action:"menu_action", menu_path:["File", "Missing"]}), /not found/);
    state.field = element("AXTextField", {AXSubrole:"AXSecureTextField"});
    assert.throws(() => action({action:"type_text", text:"secret"}), /protected/);
    assert.throws(() => action({action:"click", x:10, y:10}), /protected/);
    assert.throws(() => action({action:"menu_action", menu_path:["File", "Save"]}), /protected/);
});

test("Apple Silicon inspect returns window-relative control bounds and checkbox checked state", () => {
    const cb = element("AXCheckBox", {AXTitle:"Auto-save", AXValue:1}, {position:() => [-750, 70], size:() => [120, 24]});
    const btn = element("AXButton", {AXTitle:"Run"}, {position:() => [-700, 120], size:() => [80, 32]});
    const win = element("AXWindow", {AXTitle:"Editor", AXChildren:[cb, btn]}, {position:() => [-800, 20], size:() => [800, 600]});
    const result = inspect(win);
    assert.deepEqual(result.bounds, {x:-800, y:20, width:800, height:600});
    assert.deepEqual(result.controls[1].bounds, {x:50, y:50, width:120, height:24});
    assert.equal(result.controls[1].checked, true);
    assert.deepEqual(result.controls[2].bounds, {x:100, y:100, width:80, height:32});
});

test("Quartz builds mouse click, double-click, drag, and multi-char Unicode text events without posting", {
    skip:process.platform !== "darwin" || process.arch !== "arm64"
}, () => {
    const fixture = `${source.replace("function run(argv)", "function runLiveAdapter(argv)")}
function run() {
    const transport = quartzInput();
    const dbl = transport.mouseClick({x:100, y:200}, "left", 2, ["shift"]);
    const right = transport.mouseClick({x:40, y:50}, "right", 1, []);
    const drag = transport.mouseDrag({x:10, y:20}, {x:90, y:100});
    const text = transport.textEvents("Hi\\n🍎");
    return JSON.stringify({
        dblTypes: dbl.map(e => $.CGEventGetType(e)),
        dblStates: dbl.map(e => Number($.CGEventGetIntegerValueField(e, $.kCGMouseEventClickState))),
        dblShift: (Number($.CGEventGetFlags(dbl[0])) & $.kCGEventFlagMaskShift) !== 0,
        rightTypes: right.map(e => $.CGEventGetType(e)),
        dragCount: drag.length,
        dragStart: $.CGEventGetLocation(drag[0]),
        dragEnd: $.CGEventGetLocation(drag[drag.length - 1]),
        textCount: text.length
    });
}`;
    const output = execFileSync("/usr/bin/osascript", ["-l","JavaScript","-e",fixture], {encoding:"utf8"});
    const data = JSON.parse(output);
    assert.deepEqual(data.dblTypes, [1, 2, 1, 2]);
    assert.deepEqual(data.dblStates, [1, 1, 2, 2]);
    assert.equal(data.dblShift, true);
    assert.deepEqual(data.rightTypes, [3, 4]);
    assert.equal(data.dragCount, 10);
    assert.deepEqual(data.dragStart, {x:10, y:20});
    assert.deepEqual(data.dragEnd, {x:90, y:100});
    assert.equal(data.textCount, 8);
});
