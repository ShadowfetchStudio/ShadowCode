import { readFileSync } from "node:fs";
import { expect, test } from "@playwright/test";
import { installFakeBackend } from "./fakeBackend";

test.use({ video: process.env.AVATAR_QA_CLIP ? "on" : "off" });

test("background bot activity survives conversation switches and cancellation", async ({
  page,
}) => {
  await page.addInitScript(installFakeBackend, { conversations: ["Reader"] });
  await page.goto("/");
  await expect(
    page.getByRole("textbox", { name: "Message ShadowCode" }),
  ).toBeVisible();
  const clip = process.env.AVATAR_QA_CLIP;
  await page.evaluate(
    (bytes) => {
      const api = window.__SHADOW_TEST_TRANSPORT__!;
      const old = api.request.bind(api);
      api.request = async (path, method, body) => {
        if (path === "/api/sessions/bots" && method === "GET")
          return {
            bots: ["Writer", "Reader"].map((name, i) => ({
              id: "s" + (i + 1),
              profile: {
                name,
                primary: !i,
                shape: i ? "star" : "cloud",
                color: i ? "Yellow" : "Blue",
                label: "",
                instructions: "",
                section: "",
                hidden: false,
                pinned: false,
                motion: {
                  enabled: true,
                  clips:
                    !i && bytes.length ? { typing: "clip_fixturewriter" } : {},
                },
              },
            })),
          };
        return old(path, method, body);
      };
      const invoke = api.invoke.bind(api);
      api.invoke = (cmd, args) =>
        cmd === "read_bot_motion_clip"
          ? Promise.resolve(bytes)
          : invoke(cmd, args);
    },
    clip ? Array.from(readFileSync(clip)) : [],
  );
  await page.getByRole("button", { name: "Bots", exact: true }).click();
  await expect(page.getByTitle("Edit Writer")).toBeVisible();
  await page.evaluate(() => {
    const { state, emit } = (window as any).__SHADOW_FAKE__;
    for (const [session, tool] of [
      ["s1", "write_file"],
      ["s2", "read_file"],
    ]) {
      const task = "task-" + session;
      state.jobs.push({
        id: "job-" + session,
        session_id: session,
        task_id: task,
        task: tool,
        status: "running",
        workspace: "/work/demo",
        started_at: Date.now() / 1000,
        event_cursor: 0,
      });
      emit(session, task, "agent.started", {});
      emit(session, task, "tool.started", { call_id: "call-" + session, tool });
    }
  });
  const writer = page.locator(".bot-row").filter({ hasText: "Writer" });
  const reader = page.locator(".bot-row").filter({ hasText: "Reader" });
  await expect(writer).toContainText("Typing");
  await expect(reader).toContainText("Reading");
  if (clip)
    await expect
      .poll(() =>
        page
          .locator(".bot-person video")
          .evaluate((v: HTMLVideoElement) => v.currentTime),
      )
      .toBeGreaterThan(0);
  await reader.click();
  await expect(page.getByTitle("Edit Reader")).toContainText("Reading");
  await expect(writer).toContainText("Typing");
  await writer.click();
  await expect(page.getByTitle("Edit Writer")).toContainText("Typing");
  await page.evaluate(() => {
    const { state, emit } = (window as any).__SHADOW_FAKE__;
    state.jobs.find((j: { id: string }) => j.id === "job-s1").status =
      "cancelled";
    emit("s1", "task-s1", "agent.completed", {
      cancelled: true,
      success: false,
    });
  });
  await expect(writer).toContainText("Stopped");
  await expect(reader).toContainText("Reading");
});
