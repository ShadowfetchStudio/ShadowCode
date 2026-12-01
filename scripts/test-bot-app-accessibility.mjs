import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { readFileSync } from "node:fs";
import { Script, createContext } from "node:vm";
import test from "node:test";

const source = readFileSync(new URL("../native/core/src/tools/bot_app.js", import.meta.url), "utf8");
const sandbox = createContext({});
new Script(source).runInContext(sandbox);
const windowAction = (window, request) => JSON.parse(JSON.stringify(sandbox.windowAction(window, request)));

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
    return JSON.stringify(windowAction(window, {action:"inspect"}));
}`;
    const output = execFileSync("/usr/bin/osascript", ["-l", "JavaScript", "-e", fixture], {encoding:"utf8"});
    const {controls} = JSON.parse(output);
    assert.equal(controls[1].value, "0");
    assert.equal(controls[2].label, "0");
    assert.equal(controls[2].identifier, "Zero");
});
