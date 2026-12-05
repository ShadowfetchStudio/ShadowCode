import { describe, expect, it } from "vitest";
import type { Job } from "../api";
import {
  classifyToolMotion,
  deriveBotActivity,
  DONE_HOLD_MS,
  emptyBotSignal,
  reconcileJobsForBot,
  reduceBotSignal,
  STREAM_HOLD_MS,
} from "./botMotion";

function makeJob(overrides: Partial<Job> & { id: string; session_id: string }): Job {
  return {
    task_id: `task-${overrides.id}`,
    workspace: "/tmp/project",
    status: "running",
    event_cursor: 0,
    started_at: 1000,
    finished_at: 0,
    ...overrides,
  } as Job;
}

describe("botMotion deterministic state machine", () => {
  it("classifies typing, reading, and general working tools accurately", () => {
    expect(classifyToolMotion("edit_file")).toBe("typing");
    expect(classifyToolMotion("write_file")).toBe("typing");
    expect(classifyToolMotion("bot_app", "fill")).toBe("typing");
    expect(classifyToolMotion("bot_app", "type_text")).toBe("typing");
    expect(classifyToolMotion("read_file")).toBe("reading");
    expect(classifyToolMotion("grep")).toBe("reading");
    expect(classifyToolMotion("web_search")).toBe("reading");
    expect(classifyToolMotion("bot_app", "inspect")).toBe("reading");
    expect(classifyToolMotion("exec")).toBe("working");
    expect(classifyToolMotion("unknown_tool")).toBe("working");
  });

  it("tracks two bots performing different actions simultaneously and isolates cancellation", () => {
    const now = 10_000;
    const jobA = makeJob({ id: "jA", session_id: "botA", task_id: "tA", status: "running" });
    const jobB = makeJob({ id: "jB", session_id: "botB", task_id: "tB", status: "running" });

    let sigA = reduceBotSignal(
      emptyBotSignal(),
      { session_id: "botA", type: "tool.started", task_id: "tA", call_id: "c1", tool: "write_file" },
      now,
    );
    let sigB = reduceBotSignal(
      emptyBotSignal(),
      { session_id: "botB", type: "tool.started", task_id: "tB", call_id: "c2", tool: "read_file" },
      now,
    );

    expect(deriveBotActivity(sigA, { waitingInFeed: false, activeJob: jobA, now })).toBe("typing");
    expect(deriveBotActivity(sigB, { waitingInFeed: false, activeJob: jobB, now })).toBe("reading");

    // Cancel botA; botB continues reading unaffected.
    const nextJobs = [
      { ...jobA, status: "cancelled" },
      jobB,
    ];
    sigA = reconcileJobsForBot(sigA, [jobA, jobB], nextJobs, "botA", now + 500, false);
    sigB = reconcileJobsForBot(sigB, [jobA, jobB], nextJobs, "botB", now + 500, false);

    expect(deriveBotActivity(sigA, { waitingInFeed: false, activeJob: undefined, now: now + 500 })).toBe("stopped");
    expect(deriveBotActivity(sigB, { waitingInFeed: false, activeJob: jobB, now: now + 500 })).toBe("reading");
  });

  it("enforces deterministic precedence: waiting stays visible even during spoken feedback", () => {
    const now = 20_000;
    const activeJob = makeJob({ id: "j1", session_id: "bot1", status: "running" });
    const speakingAndTyping = {
      ...emptyBotSignal(),
      streaming: true,
      streamHoldUntil: now + STREAM_HOLD_MS,
      voice: { listening: false, speaking: true },
    };

    // Approval/waiting outranks speaking and typing.
    expect(
      deriveBotActivity(speakingAndTyping, { waitingInFeed: true, activeJob, now }),
    ).toBe("waiting");

    // Without waiting, listening > speaking > typing.
    expect(
      deriveBotActivity(
        { ...speakingAndTyping, voice: { listening: true, speaking: true } },
        { waitingInFeed: false, activeJob, now },
      ),
    ).toBe("listening");
    expect(
      deriveBotActivity(speakingAndTyping, { waitingInFeed: false, activeJob, now }),
    ).toBe("speaking");
  });

  it("ignores stale completion from an older task and handles duplicate events idempotently", () => {
    const now = 30_000;
    const job2 = makeJob({ id: "j2", session_id: "bot1", task_id: "t2", status: "running" });

    let sig = reduceBotSignal(emptyBotSignal(), { type: "agent.started", task_id: "t2" }, now);
    sig = reduceBotSignal(sig, { type: "tool.started", task_id: "t2", call_id: "c1", tool: "edit_file" }, now);
    // Duplicate tool.started is a no-op.
    const dup = reduceBotSignal(sig, { type: "tool.started", task_id: "t2", call_id: "c1", tool: "edit_file" }, now);
    expect(dup).toBe(sig);

    // Late completion for older task t1 must NOT stop newer task t2.
    sig = reduceBotSignal(sig, { type: "agent.completed", task_id: "t1", success: true }, now + 100);
    expect(deriveBotActivity(sig, { waitingInFeed: false, activeJob: job2, now: now + 100 })).toBe("typing");

    // Completing t2 acknowledges done briefly, then returns to idle.
    sig = reduceBotSignal(sig, { type: "agent.completed", task_id: "t2", success: true }, now + 200);
    expect(deriveBotActivity(sig, { waitingInFeed: false, activeJob: undefined, now: now + 250 })).toBe("done");
    expect(
      deriveBotActivity(sig, { waitingInFeed: false, activeJob: undefined, now: now + 200 + DONE_HOLD_MS + 10 }),
    ).toBe("idle");
  });

  it("never replays celebration on initial hydration from completed history", () => {
    const now = 40_000;
    const doneJob = makeJob({ id: "jOld", session_id: "bot1", status: "completed" });
    const sig = reconcileJobsForBot(emptyBotSignal(), [], [doneJob], "bot1", now, true);
    expect(deriveBotActivity(sig, { waitingInFeed: false, activeJob: undefined, now })).toBe("idle");
  });
});

it("ignores duplicate and late events, and keeps a paused job visible during playback", () => {
  const job = makeJob({ id: "new", session_id: "s", task_id: "next" });
  const started = reduceBotSignal(
    emptyBotSignal(),
    { id: 5, type: "agent.started", task_id: "next" },
    1,
  );
  const reading = reduceBotSignal(
    started,
    { id: 6, type: "tool.started", task_id: "next", tool: "read_file" },
    2,
  );
  expect(
    reduceBotSignal(
      reading,
      { id: 5, type: "agent.started", task_id: "old" },
      3,
    ),
  ).toBe(reading);
  const late = reduceBotSignal(
    reading,
    { id: 7, type: "agent.paused", task_id: "old" },
    4,
  );
  expect(
    deriveBotActivity(late, { activeJob: job, waitingInFeed: false, now: 4 }),
  ).toBe("reading");
  expect(
    deriveBotActivity(
      { ...late, voice: { speaking: true, listening: false } },
      { activeJob: { ...job, status: "paused" }, waitingInFeed: false, now: 5 },
    ),
  ).toBe("waiting");
});

it("keeps a retry's tool through a delayed terminal snapshot of the preceding run", () => {
  const old = makeJob({ id: "old", session_id: "bot" });
  const retry = makeJob({ id: "retry", session_id: "bot" });
  const start = reduceBotSignal(
    emptyBotSignal(),
    { type: "agent.started", task_id: retry.task_id },
    10,
  );
  const reading = reduceBotSignal(
    start,
    { type: "tool.started", task_id: retry.task_id, tool: "read_file" },
    12,
  );
  const lagged = reconcileJobsForBot(
    reading,
    [old],
    [{ ...old, status: "completed" }],
    "bot",
    13,
    false,
  );
  const fresh = reconcileJobsForBot(lagged, [old], [retry], "bot", 14, false);
  expect(
    deriveBotActivity(fresh, {
      activeJob: retry,
      waitingInFeed: false,
      now: 15,
    }),
  ).toBe("reading");
});

it("suppresses a completion already represented by the relaunch cursor", () => {
  const done = makeJob({
    id: "old",
    session_id: "bot",
    status: "completed",
    event_cursor: 44,
  });
  const loaded = reconcileJobsForBot(
    emptyBotSignal(),
    [],
    [done],
    "bot",
    10,
    true,
  );
  expect(
    reduceBotSignal(
      loaded,
      { id: 44, type: "agent.completed", task_id: done.task_id },
      12,
    ),
  ).toBe(loaded);
});
