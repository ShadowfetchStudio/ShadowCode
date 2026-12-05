/** Pure deterministic state machine for per-bot animated avatar activity.
 * Driven strictly by observed execution signals (session/job/task IDs, tool
 * execution, streaming, approvals, and confirmed voice capture/playback) —
 * never from prompt text, message content, selected tab, or scripted timers. */

import type { Job } from "../api";
import type { BotAvatarMotionState } from "./bots";

export type BotActivityState = BotAvatarMotionState | "stopped";

export const CUSTOMIZABLE_MOTION_STATES: readonly BotAvatarMotionState[] = [
  "idle",
  "thinking",
  "working",
  "typing",
  "reading",
  "waiting",
  "listening",
  "speaking",
  "done",
  "error",
] as const;

export const MOTION_STATE_LABELS: Record<BotActivityState, string> = {
  idle: "Resting",
  thinking: "Thinking",
  working: "Working",
  typing: "Typing",
  reading: "Reading",
  waiting: "Waiting for approval",
  listening: "Listening",
  speaking: "Speaking",
  done: "Done",
  error: "Needs attention",
  stopped: "Stopped",
};

export const MOTION_SHORT_LABELS: Record<BotActivityState, string> = {
  idle: "",
  thinking: "Thinking",
  working: "Working",
  typing: "Typing",
  reading: "Reading",
  waiting: "Waiting for approval",
  listening: "Listening",
  speaking: "Speaking",
  done: "Done",
  error: "Failed",
  stopped: "Stopped",
};

/** Bounded visual hold to smooth streaming token bursts without lingering. */
export const STREAM_HOLD_MS = 1200;
export const DONE_HOLD_MS = 2600;
export const STOPPED_HOLD_MS = 2200;
export const ERROR_HOLD_MS = 8000;

export type ToolMotionKind = "typing" | "reading" | "working";

const TYPING_TOOLS = new Set([
  "claude.write",
  "claude.edit",
  "claude.multiedit",
  "claude.notebookedit",
  "codex.file_change",
  "write_file",
  "edit_file",
  "apply_patch",
  "write",
  "edit",
  "patch",
  "str_replace",
  "notebook_edit",
]);

const READING_TOOLS = new Set([
  "claude.read",
  "claude.glob",
  "claude.grep",
  "claude.webfetch",
  "claude.websearch",
  "codex.web_search",
  "read_file",
  "list_files",
  "list_dir",
  "search_files",
  "search_text",
  "find_files",
  "grep",
  "glob",
  "ls",
  "view_file",
  "view_image",
  "read",
  "web_search",
  "fetch_url",
  "web_fetch",
  "git_status",
  "git_diff",
  "git_log",
]);

export function classifyToolMotion(
  tool: string | undefined,
  action?: string,
): ToolMotionKind {
  const name = (tool || "").trim().toLowerCase();
  if (!name) return "working";
  if (name === "bot_app") {
    const act = (action || "").trim().toLowerCase();
    if (act === "fill" || act === "type_text" || act === "keystroke") {
      return "typing";
    }
    if (act === "inspect" || act === "list_windows" || act === "screenshot") {
      return "reading";
    }
    return "working";
  }
  if (TYPING_TOOLS.has(name)) return "typing";
  if (READING_TOOLS.has(name)) return "reading";
  return "working";
}

export type VoiceSignal = {
  listening: boolean;
  speaking: boolean;
};

export type LiveOutcome = {
  kind: "done" | "error" | "stopped";
  until: number;
  jobOrTaskId?: string;
};

export type BotSignalSnapshot = {
  activeTaskId?: string;
  lastEventId?: number;
  awaitingModel?: boolean;
  liveTools: Record<string, ToolMotionKind>;
  streaming: boolean;
  streamHoldUntil: number;
  waitingEvent: boolean;
  outcome?: LiveOutcome;
  voice: VoiceSignal;
};

export const emptyBotSignal = (): BotSignalSnapshot => ({
  liveTools: {},
  streaming: false,
  streamHoldUntil: 0,
  waitingEvent: false,
  voice: { listening: false, speaking: false },
});

export type BotBroadcastEvent = {
  id?: number;
  session_id?: string;
  type?: string;
  task_id?: string;
  tool?: string;
  call_id?: string;
  action?: string;
  complete?: boolean;
  success?: boolean;
  cancelled?: boolean;
};

const ACTIVE_JOB_STATUSES = new Set([
  "queued",
  "running",
  "paused",
  "cancelling",
]);
const FAILED_JOB_STATUSES = new Set(["failed", "interrupted", "limit_reached"]);

export function isJobActiveStatus(status: string): boolean {
  return ACTIVE_JOB_STATUSES.has(status);
}

const MOTION_EVENTS = new Set([
  "agent.started",
  "agent.completed",
  "agent.paused",
  "agent.resumed",
  "tool.started",
  "tool.completed",
  "model.request_metadata",
  "model.stream",
  "model.stream_end",
  "model.delta",
  "approval.requested",
  "approval.resolved",
  "spend.limit_reached",
  "spend.limit_resolved",
]);

/** Pure reducer for live broadcast events belonging to one bot session.
 * Duplicate events are idempotent; stale completion events from an older
 * task_id never clear a newer active run. */
export function reduceBotSignal(
  prev: BotSignalSnapshot,
  event: BotBroadcastEvent,
  now: number,
): BotSignalSnapshot {
  const type = event.type || "";
  if (!MOTION_EVENTS.has(type)) return prev;
  if (typeof event.id === "number" && event.id <= (prev.lastEventId ?? 0))
    return prev;
  if (typeof event.id === "number") prev = { ...prev, lastEventId: event.id };
  const isStaleTask = Boolean(
    event.task_id && prev.activeTaskId && event.task_id !== prev.activeTaskId,
  );
  if (type !== "agent.started" && isStaleTask) return prev;
  if (event.task_id && event.task_id === prev.outcome?.jobOrTaskId) return prev;
  if (type === "model.request_metadata")
    return {
      ...prev,
      activeTaskId: event.task_id || prev.activeTaskId,
      awaitingModel: true,
    };

  if (type === "agent.started") {
    if (event.task_id && prev.activeTaskId === event.task_id) return prev;
    return {
      ...prev,
      activeTaskId: event.task_id || prev.activeTaskId,
      awaitingModel: true,
      liveTools: {},
      streaming: false,
      streamHoldUntil: 0,
      waitingEvent: false,
      outcome: undefined,
    };
  }

  if (type === "approval.requested" || type === "spend.limit_reached") {
    if (prev.waitingEvent) return prev;
    return { ...prev, waitingEvent: true };
  }

  if (type === "approval.resolved" || type === "spend.limit_resolved") {
    if (!prev.waitingEvent) return prev;
    return { ...prev, waitingEvent: false };
  }

  if (type === "agent.paused") {
    return { ...prev, waitingEvent: true, streaming: false };
  }

  if (type === "agent.resumed") {
    return { ...prev, waitingEvent: false };
  }

  if (type === "tool.started") {
    const callId = event.call_id || `${event.tool || "tool"}:live`;
    const kind = classifyToolMotion(event.tool, event.action);
    if (prev.liveTools[callId] === kind && !prev.waitingEvent) return prev;
    return {
      ...prev,
      activeTaskId: event.task_id || prev.activeTaskId,
      waitingEvent: false,
      awaitingModel: false,
      streaming: false,
      streamHoldUntil: 0,
      liveTools: { ...prev.liveTools, [callId]: kind },
    };
  }

  if (type === "tool.completed") {
    const callId = event.call_id || `${event.tool || "tool"}:live`;
    if (!(callId in prev.liveTools)) return prev;
    const nextTools = { ...prev.liveTools };
    delete nextTools[callId];
    return { ...prev, liveTools: nextTools };
  }

  if (
    type === "model.stream" ||
    (type === "model.delta" && event.complete !== true)
  ) {
    return {
      ...prev,
      activeTaskId: event.task_id || prev.activeTaskId,
      waitingEvent: false,
      awaitingModel: false,
      streaming: true,
      streamHoldUntil: now + STREAM_HOLD_MS,
    };
  }

  if (
    type === "model.stream_end" ||
    (type === "model.delta" && event.complete === true)
  ) {
    return {
      ...prev,
      streaming: false,
      streamHoldUntil: Math.min(prev.streamHoldUntil, now + 350),
    };
  }

  if (type === "agent.completed") {
    // Never let an older task's completion clear a newer active task.
    const kind: LiveOutcome["kind"] = event.cancelled
      ? "stopped"
      : event.success === false
        ? "error"
        : "done";
    const hold =
      kind === "done"
        ? DONE_HOLD_MS
        : kind === "stopped"
          ? STOPPED_HOLD_MS
          : ERROR_HOLD_MS;
    return {
      ...prev,
      activeTaskId: undefined,
      awaitingModel: false,
      liveTools: {},
      streaming: false,
      streamHoldUntil: 0,
      waitingEvent: false,
      outcome: { kind, until: now + hold, jobOrTaskId: event.task_id },
    };
  }

  return prev;
}

/** Reconcile authoritative job list transitions (e.g. background job started,
 * completed, cancelled, or failed without a granular event). Only live
 * active→terminal transitions produce a brief completion acknowledgment —
 * initial history on mount/relaunch never triggers celebration. */
export function reconcileJobsForBot(
  prev: BotSignalSnapshot,
  previousJobs: Job[],
  currentJobs: Job[],
  sessionId: string,
  now: number,
  isInitialHydration: boolean,
): BotSignalSnapshot {
  const ownPrev = previousJobs.filter((j) => j.session_id === sessionId);
  const ownCurr = currentJobs.filter((j) => j.session_id === sessionId);
  const activeCurr = ownCurr.find((j) => isJobActiveStatus(j.status));

  if (isInitialHydration || ownPrev.length === 0) {
    // Events committed before a restored terminal snapshot are history.
    const cursor = ownCurr.reduce(
      (max, job) =>
        isJobActiveStatus(job.status)
          ? max
          : Math.max(max, job.event_cursor || 0),
      0,
    );
    if (cursor > (prev.lastEventId ?? 0))
      prev = { ...prev, lastEventId: cursor };
  }
  // A feed read begun before agent.started can still return the preceding job.
  if (
    prev.activeTaskId &&
    !ownCurr.some((j) => j.task_id === prev.activeTaskId) &&
    ownPrev.some(
      (j) => isJobActiveStatus(j.status) && j.task_id !== prev.activeTaskId,
    )
  ) {
    return prev;
  }
  if (activeCurr) {
    const nextTaskId = activeCurr.task_id || prev.activeTaskId;
    const taskChanged =
      Boolean(nextTaskId) &&
      Boolean(prev.activeTaskId) &&
      nextTaskId !== prev.activeTaskId;
    return {
      ...prev,
      activeTaskId: nextTaskId,
      liveTools: taskChanged ? {} : prev.liveTools,
      streaming: taskChanged ? false : prev.streaming,
      streamHoldUntil: taskChanged ? 0 : prev.streamHoldUntil,
      waitingEvent: taskChanged ? false : prev.waitingEvent,
      awaitingModel: taskChanged ? false : prev.awaitingModel,
      outcome: prev.outcome?.jobOrTaskId === nextTaskId ? prev.outcome : undefined,
    };
  }

  // No active job right now: clear any lingering live tools / stream flags.
  let next = prev;
  if (
    prev.awaitingModel ||
    prev.waitingEvent ||
    prev.streaming ||
    prev.streamHoldUntil > 0 ||
    Object.keys(prev.liveTools).length > 0 ||
    prev.activeTaskId
  ) {
    next = {
      ...prev,
      activeTaskId: undefined,
      awaitingModel: false,
      liveTools: {},
      streaming: false,
      streamHoldUntil: 0,
      waitingEvent: false,
    };
  }

  if (isInitialHydration) return next;

  // Detect live transition from active → terminal for this bot.
  const prevById = new Map(ownPrev.map((j) => [j.id, j]));
  for (const job of ownCurr) {
    const before = prevById.get(job.id);
    if (!before || !isJobActiveStatus(before.status)) continue;
    if (isJobActiveStatus(job.status)) continue;
    const kind: LiveOutcome["kind"] =
      job.status === "cancelled"
        ? "stopped"
        : FAILED_JOB_STATUSES.has(job.status)
          ? "error"
          : "done";
    const hold =
      kind === "done"
        ? DONE_HOLD_MS
        : kind === "stopped"
          ? STOPPED_HOLD_MS
          : ERROR_HOLD_MS;
    if (next.outcome?.jobOrTaskId === (job.task_id || job.id)) return next;
    return {
      ...next,
      outcome: { kind, until: now + hold, jobOrTaskId: job.task_id || job.id },
    };
  }

  return next;
}

/** Deterministic display precedence for a single bot:
 * 1. waiting (approval / spending limit — stays visible even during spoken feedback!)
 * 2. listening (confirmed microphone capture for this bot)
 * 3. speaking (confirmed audio playback for this bot)
 * 4. active job: typing > reading > working > thinking
 * 5. brief live completion outcome: done / error / stopped
 * 6. idle */
export function deriveBotActivity(
  signal: BotSignalSnapshot | undefined,
  opts: {
    waitingInFeed: boolean;
    activeJob?: Job;
    now: number;
  },
): BotActivityState {
  const s = signal ?? emptyBotSignal();

  if (opts.waitingInFeed || opts.activeJob?.status === "paused" || s.waitingEvent) {
    return "waiting";
  }
  if (s.voice.listening) {
    return "listening";
  }
  if (s.voice.speaking) {
    return "speaking";
  }

  const activeJob = opts.activeJob;
  if (activeJob && isJobActiveStatus(activeJob.status)) {
    if (s.outcome && activeJob.task_id && s.outcome.jobOrTaskId === activeJob.task_id) {
      return s.outcome.until > opts.now ? s.outcome.kind : "idle";
    }
    const toolKinds = Object.values(s.liveTools);
    if (
      s.streaming ||
      s.streamHoldUntil > opts.now ||
      toolKinds.includes("typing")
    ) {
      return "typing";
    }
    if (toolKinds.includes("reading")) {
      return "reading";
    }
    if (toolKinds.includes("working")) {
      return "working";
    }
    // Background job running without granular tool/stream detail yet:
    // Queued requests await a model. Running snapshots may lack tool detail.
    if (activeJob.status === "queued") {
      return "thinking";
    }
    return s.awaitingModel ? "thinking" : "working";
  }

  if (s.outcome && s.outcome.until > opts.now) {
    return s.outcome.kind;
  }

  return "idle";
}

/** Map any BotActivityState to the customizable clip slot key. */
export function clipSlotForState(
  state: BotActivityState,
): BotAvatarMotionState {
  return state === "stopped" ? "idle" : state;
}
