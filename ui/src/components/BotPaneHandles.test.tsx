import {
  act,
  cleanup,
  fireEvent,
  render,
  screen,
} from "@testing-library/react";
import { afterEach, expect, it, vi } from "vitest";
import { BotPaneHandles } from "./BotPaneHandles";

afterEach(() => {
  cleanup();
  localStorage.clear();
  vi.unstubAllGlobals();
});

function fixture(initial: number, open = true) {
  let width = initial;
  let resized!: () => void;
  const frame = document.createElement("section");
  Object.defineProperty(frame, "clientWidth", { get: () => width });
  vi.stubGlobal(
    "ResizeObserver",
    class {
      constructor(callback: () => void) {
        resized = callback;
      }
      observe() {}
      disconnect() {}
    },
  );
  const workspace = { current: frame };
  const view = render(
    <BotPaneHandles workspace={workspace} detailsOpen={open} />,
  );
  return {
    frame,
    ...view,
    resize(size: number) {
      width = size;
      act(() => resized());
    },
  };
}
const divider = (pane: string) =>
  screen.getByRole("separator", { name: "Resize " + pane });
const value = (el: HTMLElement) => Number(el.getAttribute("aria-valuenow"));

it("retains the default proportions and restores them on reset", () => {
  const { frame } = fixture(1200);
  expect(value(divider("sidebar"))).toBe(216);
  expect(value(divider("details"))).toBe(300);
  fireEvent.keyDown(divider("sidebar"), { key: "ArrowRight" });
  expect(frame.style.getPropertyValue("--bot-sidebar-width")).toBe("232px");
  fireEvent.keyDown(divider("details"), { key: "ArrowLeft", shiftKey: true });
  expect(value(divider("details"))).toBe(364);
  fireEvent.doubleClick(divider("sidebar"));
  fireEvent.keyDown(divider("details"), { key: "Enter" });
  expect(localStorage.getItem("shadow:bots-width:details")).toBeNull();
  expect(value(divider("details"))).toBe(300);
  expect(value(divider("sidebar"))).toBe(216);
});

it("remembers a drag and preserves the minimum chat width as the frame narrows", () => {
  const first = fixture(1280);
  const sidebar = divider("sidebar");
  Object.assign(sidebar, {
    setPointerCapture: vi.fn(),
    hasPointerCapture: () => true,
    releasePointerCapture: vi.fn(),
  });
  fireEvent.pointerDown(sidebar, { button: 0, clientX: 230, pointerId: 4 });
  fireEvent.pointerMove(sidebar, { clientX: 320, pointerId: 4 });
  fireEvent.pointerUp(sidebar, { pointerId: 4 });
  expect(value(sidebar)).toBe(320);
  fireEvent.keyDown(divider("details"), { key: "End" });
  first.resize(951);
  expect(value(sidebar) + value(divider("details"))).toBeLessThanOrEqual(
    951 - 380,
  );
  first.resize(640);
  expect(screen.queryByRole("separator")).toBeNull();
  expect(first.frame.style.getPropertyValue("--bot-sidebar-width")).toBe("");
  first.unmount();
  fixture(1280, false);
  expect(value(divider("sidebar"))).toBe(320);
  expect(
    screen.queryByRole("separator", { name: "Resize details" }),
  ).toBeNull();
});

it("discards corrupt preferences and clamps values larger than the display", () => {
  localStorage.setItem("shadow:bots-width:sidebar", "NaN");
  localStorage.setItem("shadow:bots-width:details", "99999");
  fixture(1000);
  expect(value(divider("details"))).toBeLessThanOrEqual(480);
  expect(
    1000 - value(divider("sidebar")) - value(divider("details")),
  ).toBeGreaterThanOrEqual(380);
  fireEvent.keyDown(divider("details"), { key: "Home" });
  expect(value(divider("details"))).toBe(240);
});
