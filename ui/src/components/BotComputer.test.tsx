import {
  act,
  cleanup,
  fireEvent,
  render,
  screen,
  waitFor,
} from "@testing-library/react";
import { afterEach, expect, it, vi } from "vitest";
import { BotComputer } from "./BotComputer";
import { invoke } from "../lib/transport";

vi.mock("../lib/transport", () => ({ invoke: vi.fn() }));
const originalMedia = Object.getOwnPropertyDescriptor(
  navigator,
  "mediaDevices",
);
afterEach(() => {
  cleanup();
  vi.resetAllMocks();
  if (originalMedia)
    Object.defineProperty(navigator, "mediaDevices", originalMedia);
  else Reflect.deleteProperty(navigator, "mediaDevices");
});

function setPicker(picker?: () => Promise<unknown>) {
  Object.defineProperty(navigator, "mediaDevices", {
    configurable: true,
    value: {
      getDisplayMedia: picker,
      getSupportedConstraints: () => ({ displaySurface: true }),
    },
  });
}
function captured(surface = "window", extra = false) {
  const track = {
    stop: vi.fn(),
    onended: null as (() => void) | null,
    getSettings: () => ({ displaySurface: surface }),
    readyState: "live",
  };
  const audio = { stop: vi.fn() };
  return {
    track,
    audio,
    stream: Object.assign(new MediaStream(), {
      getVideoTracks: () => [track],
      getTracks: () => (extra ? [track, audio] : [track]),
    }),
  };
}
const app = <BotComputer botId="cedar" apps={["com.apple.calculator"]} />;

it("raises a saved app only after a click even when no native picker is available", () => {
  setPicker();
  render(app);
  expect(invoke).not.toHaveBeenCalled();
  expect(screen.queryByText("Preview a window…")).toBeNull();
  fireEvent.click(
    screen.getByRole("button", { name: "Show com.apple.calculator" }),
  );
  expect(invoke).toHaveBeenCalledExactlyOnceWith("show_bot_app", {
    botId: "cedar",
    bundleId: "com.apple.calculator",
  });
});

it.each(["stop", "close", "system"])(
  "releases a chosen local window on %s",
  async (how) => {
    const { track, stream } = captured();
    const pick = vi.fn().mockResolvedValue(stream);
    setPicker(pick);
    const { unmount } = render(app);
    expect(pick).not.toHaveBeenCalled();
    fireEvent.click(screen.getByText("Preview a window…"));
    const player = await screen.findByLabelText("Local window preview");
    expect(pick).toHaveBeenCalledExactlyOnceWith({
      video: { displaySurface: "window" },
      audio: false,
    });
    await waitFor(() =>
      expect((player as HTMLVideoElement).srcObject).toBe(stream),
    );
    if (how === "stop") fireEvent.click(screen.getByText("Stop preview"));
    if (how === "close") unmount();
    if (how === "system") act(() => track.onended?.());
    expect(track.stop).toHaveBeenCalledOnce();
    expect(invoke).not.toHaveBeenCalled();
  },
);

it.each([
  ["monitor", false],
  ["browser", false],
  ["", false],
  ["window", true],
] as const)(
  "rejects unsupported surface %s or an unexpected audio track %s",
  async (surface, extra) => {
    const { track, audio, stream } = captured(surface, extra);
    setPicker(() => Promise.resolve(stream));
    render(app);
    fireEvent.click(screen.getByText("Preview a window…"));
    await screen.findByText("Choose one application window in the Mac picker.");
    expect(screen.queryByLabelText("Local window preview")).toBeNull();
    expect(track.stop).toHaveBeenCalledOnce();
    if (extra) expect(audio.stop).toHaveBeenCalledOnce();
  },
);

it("stops a late picker result when switching away from its bot", async () => {
  const { track, stream } = captured();
  let choose!: (value: unknown) => void;
  setPicker(
    () =>
      new Promise((resolve) => {
        choose = resolve;
      }),
  );
  const { unmount } = render(app);
  fireEvent.click(screen.getByText("Preview a window…"));
  unmount();
  await act(async () => choose(stream));
  expect(track.stop).toHaveBeenCalledOnce();
  expect(invoke).not.toHaveBeenCalled();
});

const siliconAccess = {
  platform: "macos",
  apple_silicon: true,
  accessibility: true,
  screen_recording: false,
};

it("opens the named privacy pane and refreshes grants after returning from Settings", async () => {
  const call = vi.mocked(invoke);
  call
    .mockResolvedValueOnce(siliconAccess)
    .mockResolvedValueOnce(undefined)
    .mockResolvedValueOnce({ ...siliconAccess, screen_recording: true });
  const { unmount } = render(app);
  fireEvent.click(
    screen.getByRole("button", { name: "Check Mac computer-use access" }),
  );
  const settings = await screen.findByRole("button", {
    name: "Open Screen Recording settings",
  });
  expect(
    screen.queryByRole("button", { name: "Open Accessibility settings" }),
  ).toBeNull();
  const caps = screen.getByLabelText("Apple Silicon computer-use capabilities");
  expect(caps.textContent).toContain("Click & drag");
  expect(caps.textContent).toContain("Menu bar");
  expect(caps.textContent).toContain("Window vision");
  settings.focus();
  fireEvent.click(settings);
  expect(call).toHaveBeenCalledWith("open_mac_privacy_settings", {
    pane: "screen_recording",
  });
  fireEvent.focus(window);
  await waitFor(() =>
    expect(
      screen.getByRole("status", { name: "Screen Recording" }).textContent,
    ).toBe("Granted"),
  );
  expect(
    screen.queryByRole("button", { name: "Open Screen Recording settings" }),
  ).toBeNull();
  expect(screen.getByRole("button", { name: "Recheck Mac access" })).toBe(
    document.activeElement,
  );
  unmount();
  fireEvent.focus(window);
  expect(call).toHaveBeenCalledTimes(3);
});

it("coalesces concurrent focus and manual checks and clears stale results on a failed recheck", async () => {
  let fail!: (error: Error) => void;
  const call = vi.mocked(invoke);
  call.mockResolvedValueOnce(siliconAccess).mockImplementationOnce(
    () =>
      new Promise((_, reject) => {
        fail = reject;
      }),
  );
  render(app);
  await act(async () => {
    fireEvent.click(
      screen.getByRole("button", { name: "Check Mac computer-use access" }),
    );
  });
  await screen.findByRole("group", { name: "Mac access results" });
  for (let i = 0; i < 100; i++) fireEvent.focus(window);
  fireEvent.click(screen.getByRole("button", { name: "Checking Mac access…" }));
  expect(call).toHaveBeenCalledTimes(2);
  await act(async () => fail(new Error("Native bridge unavailable")));
  expect(screen.getByRole("alert").textContent).toBe(
    "Native bridge unavailable",
  );
  expect(
    screen.queryByRole("group", { name: "Mac access results" }),
  ).toBeNull();
  expect(
    screen
      .getByRole("button", { name: "Check Mac computer-use access" })
      .getAttribute("aria-disabled"),
  ).toBe("false");
});

it("rejects incomplete native grant data and permits a manual retry", async () => {
  vi.mocked(invoke)
    .mockResolvedValueOnce({ platform: "macos", accessibility: true })
    .mockResolvedValueOnce(siliconAccess);
  render(app);
  const check = screen.getByRole("button", {
    name: "Check Mac computer-use access",
  });
  fireEvent.click(check);
  expect((await screen.findByRole("alert")).textContent).toContain(
    "could not be checked",
  );
  expect(screen.queryByText("Needs access")).toBeNull();
  fireEvent.click(check);
  await screen.findByRole("group", { name: "Mac access results" });
  expect(screen.queryByRole("alert")).toBeNull();
});

it("keeps the older Mac bridge's permission view and manual refresh behavior", async () => {
  vi.mocked(invoke).mockResolvedValueOnce({
    platform: "macos",
    accessibility: true,
    screen_recording: false,
  });
  render(app);
  fireEvent.click(
    screen.getByRole("button", { name: "Check Mac computer-use access" }),
  );
  await screen.findByText("Accessibility: Granted");
  fireEvent.focus(window);
  expect(invoke).toHaveBeenCalledTimes(1);
});
