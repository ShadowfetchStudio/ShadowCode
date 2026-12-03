// ui-endurance.mjs places this opt-in fixture in an isolated ui/src directory.
import { appendFileSync } from "node:fs";
import {
  cleanup,
  fireEvent,
  render,
  screen,
  waitFor,
  within,
} from "@testing-library/react";
import { expect, it, vi } from "vitest";
import { installFakeBackend } from "../e2e/fakeBackend";
import App from "./App";
import { api } from "./api";
import { botRoomApi } from "./lib/botRoom";
import { botsApi, newProfile } from "./lib/bots";

const room = process.env.QA_UI_MODE === "room";
const duration = Number(process.env.QA_UI_MS);
const trace = process.env.QA_UI_TRACE!;

async function libraryCycle() {
  fireEvent.click(
    await screen.findByRole("button", { name: "Conversation details" }),
  );
  fireEvent.click(screen.getByRole("button", { name: "Library" }));
  const search = await screen.findByRole("textbox", {
    name: "Search bot files",
  });
  await waitFor(() =>
    expect(document.querySelectorAll(".bot-file")).toHaveLength(25),
  );
  fireEvent.change(search, { target: { value: "receipt-17." } });
  await waitFor(() =>
    expect(document.querySelectorAll(".bot-file")).toHaveLength(1),
  );
  fireEvent.click(
    screen.getByRole("button", { name: "Star docs/receipt-17.md" }),
  );
  fireEvent.change(search, { target: { value: "empty-match" } });
  await screen.findByText(/No files match/);
  fireEvent.click(screen.getByRole("button", { name: "Close details" }));
  expect(document.activeElement?.getAttribute("aria-label")).toBe(
    "Conversation details",
  );
  fireEvent.click(screen.getByRole("button", { name: "New bot" }));
  await screen.findByRole("textbox", { name: "Bot name" });
  fireEvent.keyDown(document.activeElement ?? document.body, { key: "Escape" });
  await waitFor(() =>
    expect(screen.queryByRole("dialog", { name: "Create new Bot" })).toBeNull(),
  );
}

async function roomCycle(
  cycle: number,
  fake: ReturnType<typeof installFakeBackend>,
) {
  const source = await screen.findByPlaceholderText("Message Cedar…");
  const draft = "Local note " + cycle;
  fireEvent.change(source, { target: { value: draft } });
  fireEvent.click(screen.getByRole("button", { name: "Find a bot" }));
  const finder = within(
    await screen.findByRole("dialog", { name: "Find a bot" }),
  );
  const input = finder.getByRole("searchbox", { name: "Search bots" });
  fireEvent.change(input, { target: { value: "unresolved phrase" } });
  expect(finder.getByText("No matching bots")).toBeTruthy();
  fireEvent.change(input, { target: { value: "Release engineer" } });
  fireEvent.keyDown(input, { key: "ArrowDown" });
  expect(document.activeElement?.textContent).toContain("Juniper");
  fireEvent.keyDown(document.activeElement!, { key: "Escape" });
  fireEvent.click(screen.getByRole("button", { name: "Project room" }));
  const dialog = within(
    await screen.findByRole("dialog", { name: "Project room" }),
  );
  fireEvent.click(await dialog.findByText("Follow up in a bot’s draft"));
  const follow = dialog.getByRole("button", { name: "Open Juniper’s draft" });
  const failedOnce = cycle % 7 === 0;
  if (failedOnce) {
    vi.spyOn(api, "activateSession").mockRejectedValueOnce(
      new Error("Interrupted activation"),
    );
    fireEvent.click(follow);
    await dialog.findByRole("alert");
    expect(source).toHaveProperty("value", draft);
  }
  fireEvent.click(follow);
  const target = await screen.findByPlaceholderText("Message Juniper…");
  await waitFor(() =>
    expect((target as HTMLTextAreaElement).value).toContain(
      "Follow up on my project room note #42",
    ),
  );
  expect(fake.state.jobs.length).toBe(0);
  fireEvent.change(target, { target: { value: "Reviewed " + cycle } });
  const show = screen.queryByRole("button", { name: "Show roster" });
  if (show) fireEvent.click(show);
  fireEvent.click(screen.getByRole("button", { name: "Cedar", exact: true }));
  await waitFor(() =>
    expect(screen.getByPlaceholderText("Message Cedar…")).toHaveProperty(
      "value",
      draft,
    ),
  );
  return failedOnce;
}

it(
  "sustains " +
    (room ? "room handoff and Finder" : "Library and keyboard navigation"),
  async () => {
    vi.stubEnv("VITE_SHADOW_TEST_TRANSPORT", "1");
    const roster = Array.from({ length: room ? 85 : 45 }, (_, i) => {
      const profile = newProfile();
      if (room) {
        profile.name =
          i === 0 ? "Cedar" : i === 84 ? "Juniper" : "Teammate " + i;
        profile.label = i === 84 ? "Release engineer" : "";
        profile.hidden = i === 84;
      } else {
        profile.name = "Release operator " + (i + 1);
        profile.label = "QA";
        profile.pinned = i === 0;
      }
      return { id: "s" + (i + 1), profile };
    });
    vi.spyOn(botsApi, "list").mockResolvedValue(roster);
    if (room) {
      vi.spyOn(botRoomApi, "history").mockResolvedValue({
        messages: [
          {
            id: 42,
            ts: 1000,
            sender: "user",
            message: "Review the release notes.",
            recipients: [
              { id: "s1", name: "Cedar" },
              { id: "s85", name: "Juniper" },
            ],
          },
        ],
        has_older: false,
      });
    } else {
      const files = Array.from({ length: 25 }, (_, i) => ({
        path: "docs/receipt-" + i + ".md",
        ts: i,
      }));
      vi.spyOn(botsApi, "files").mockResolvedValue({ files });
    }
    const start = performance.now();
    const firstCpu = process.cpuUsage();
    const timings: number[] = [];
    let mounts = 0,
      faults = 0,
      peakRssMiB = 0;
    let fake: ReturnType<typeof installFakeBackend>;
    function sample() {
      const sorted = [...timings].sort((a, b) => a - b);
      const percentile = (p: number) =>
        Math.round(sorted[Math.floor(p * sorted.length)] ?? 0);
      const cpu = process.cpuUsage(firstCpu);
      appendFileSync(
        trace,
        JSON.stringify({
          elapsedSeconds: Math.round((performance.now() - start) / 1000),
          cycles: timings.length,
          mounts,
          faults,
          currentRssMiB: Math.round(process.memoryUsage().rss / 2 ** 20),
          peakRssMiB,
          cpuUserSeconds: cpu.user / 1e6,
          cpuSystemSeconds: cpu.system / 1e6,
          medianMs: percentile(0.5),
          p95Ms: percentile(0.95),
        }) + "\n",
      );
    }
    try {
      while (performance.now() - start < duration) {
        const cycle = timings.length;
        if (cycle % (room ? 10 : 15) === 0) {
          cleanup();
          if (room) localStorage.clear();
          fake = installFakeBackend({
            conversations: roster.slice(1).map((row) => row.profile.name),
          });
          render(<App />);
          mounts++;
          fireEvent.click(
            await screen.findByRole("button", { name: "Bots", exact: true }),
          );
        }
        const tick = performance.now();
        if (room) {
          if (await roomCycle(cycle, fake!)) faults++;
        } else await libraryCycle();
        timings.push(performance.now() - tick);
        peakRssMiB = Math.max(
          peakRssMiB,
          Math.round(process.memoryUsage().rss / 2 ** 20),
        );
        if (timings.length === 1 || timings.length % 5 === 0) sample();
        await new Promise((done) => setTimeout(done, room ? 1500 : 2500));
      }
    } finally {
      sample();
      cleanup();
      localStorage.clear();
      vi.restoreAllMocks();
      vi.unstubAllEnvs();
      delete window.__SHADOW_TEST_TRANSPORT__;
    }
  },
  duration + 60_000,
);
