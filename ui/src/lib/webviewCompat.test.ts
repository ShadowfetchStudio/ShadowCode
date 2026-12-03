import { createContext, runInContext } from "node:vm";
import { expect, it } from "vitest";
import compat from "./webviewCompat.js?raw";
import { compactStreamRows } from "./jobEvents";

it("keeps events and Markdown property checks working in an older WebKit realm", () => {
  const realm = createContext({});
  const run = (source: string) => runInContext(source, realm);
  run("delete Array.prototype.at; delete Object.hasOwn;");
  run(`"use strict"; ${compat}`);
  const events = run(
    `(${compactStreamRows.toString()})([{id:1,type:"example",payload:{}}], 0)`,
  );
  expect(events[0].id).toBe(1);
  expect(run("[1, 2].at(-1)")).toBe(2);
  expect(run("[].at(0)")).toBeUndefined();
  expect(run("Object.hasOwn(Object.create({name: 1}), 'name')")).toBe(false);
  expect(run("Object.hasOwn({hasOwnProperty: 1}, 'hasOwnProperty')")).toBe(
    true,
  );
  expect(run("Object.keys(Array.prototype).includes('at')")).toBe(false);
});

it("preserves native implementations in current WebKit", () => {
  const realm = createContext({});
  const native = runInContext("[Object.hasOwn, Array.prototype.at]", realm);
  runInContext(compat, realm);
  const after = runInContext("[Object.hasOwn, Array.prototype.at]", realm);
  expect(after[0]).toBe(native[0]);
  expect(after[1]).toBe(native[1]);
});
