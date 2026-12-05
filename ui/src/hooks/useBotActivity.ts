import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import type { Job } from "../api";
import { isNative, listen } from "../lib/transport";
import {
  deriveBotActivity,
  emptyBotSignal,
  isJobActiveStatus,
  reconcileJobsForBot,
  reduceBotSignal,
  type BotActivityState,
  type BotBroadcastEvent,
  type BotSignalSnapshot,
  type VoiceSignal,
} from "../lib/botMotion";

/** Tracks live avatar activity for EVERY bot in the project simultaneously,
 * independent of which conversation is currently selected. */
export function useBotActivity({
  jobs,
  project,
  waiting,
  subscribe,
}: {
  jobs: Job[];
  project: string;
  waiting: string[];
  subscribe?: (
    handler: (payload: unknown) => void,
  ) => Promise<() => void>;
}) {
  const [signals, setSignals] = useState<Record<string, BotSignalSnapshot>>({});
  const [tick, setTick] = useState(() => Date.now());
  const prevJobsRef = useRef<Job[] | null>(null);

  useEffect(() => {
    prevJobsRef.current = null;
    setSignals({});
  }, [project]);

  // Reconcile authoritative job snapshots across all sessions.
  useEffect(() => {
    const prevJobs = prevJobsRef.current;
    prevJobsRef.current = jobs;
    const isInitial = prevJobs === null;
    const now = Date.now();
    setSignals((current) => {
      const sessionIds = new Set<string>([
        ...Object.keys(current),
        ...(prevJobs ?? []).map((j) => j.session_id),
        ...jobs.map((j) => j.session_id),
      ]);
      let changed = false;
      const next: Record<string, BotSignalSnapshot> = { ...current };
      for (const sid of sessionIds) {
        if (!sid) continue;
        const before = current[sid] ?? emptyBotSignal();
        const updated = reconcileJobsForBot(
          before,
          prevJobs ?? [],
          jobs,
          sid,
          now,
          isInitial,
        );
        if (updated !== before) {
          next[sid] = updated;
          changed = true;
        }
      }
      return changed ? next : current;
    });
  }, [jobs, project]);

  // Subscribe to project-wide engine events for granular per-bot tool & stream activity.
  useEffect(() => {
    let stopped = false;
    let unsub: (() => void) | undefined;
    const sub =
      subscribe ??
      ((handler: (payload: unknown) => void) =>
        isNative()
          ? listen("shadowcode:events", handler)
          : Promise.resolve(() => undefined));

    void sub((payload) => {
      if (stopped || !payload || typeof payload !== "object") return;
      const event = payload as BotBroadcastEvent;
      // A dropped broadcast can hide a tool end. Resume at the authoritative
      // job pose until the engine sends fresh detail, preserving actual audio.
      if (
        !event.type ||
        event.type === "view.lagged" ||
        event.type === "view.disconnected"
      ) {
        prevJobsRef.current = null;
        setSignals((current) =>
          Object.fromEntries(
            Object.entries(current).map(([id, old]) => [
              id,
              {
                ...emptyBotSignal(),
                voice: old.voice,
                lastEventId: old.lastEventId,
              },
            ]),
          ),
        );
        return;
      }
      const sid = typeof event.session_id === "string" ? event.session_id : "";
      if (!sid || !event.type) return;
      const now = Date.now();
      setSignals((current) => {
        const before = current[sid] ?? emptyBotSignal();
        const updated = reduceBotSignal(before, event, now);
        if (updated === before) return current;
        return { ...current, [sid]: updated };
      });
    })
      .then((stop) => {
        if (stopped) stop();
        else unsub = stop;
      })
      .catch(() => undefined);

    return () => {
      stopped = true;
      unsub?.();
    };
  }, [subscribe]);

  // Voice capture & spoken reply signals scoped strictly to the owning botId.
  const setVoiceActivity = useCallback(
    (botId: string, patch: Partial<VoiceSignal>) => {
      if (!botId) return;
      setSignals((current) => {
        const before = current[botId] ?? emptyBotSignal();
        const nextVoice: VoiceSignal = {
          listening: patch.listening ?? before.voice.listening,
          speaking: patch.speaking ?? before.voice.speaking,
        };
        if (
          nextVoice.listening === before.voice.listening &&
          nextVoice.speaking === before.voice.speaking
        ) {
          return current;
        }
        return {
          ...current,
          [botId]: { ...before, voice: nextVoice },
        };
      });
    },
    [],
  );

  // Schedule a single timer only for the nearest expiring visual hold or completion ack.
  useEffect(() => {
    const now = Date.now();
    let nearest = Infinity;
    for (const s of Object.values(signals)) {
      if (s.streamHoldUntil > now && s.streamHoldUntil < nearest) {
        nearest = s.streamHoldUntil;
      }
      if (s.outcome && s.outcome.until > now && s.outcome.until < nearest) {
        nearest = s.outcome.until;
      }
    }
    if (!Number.isFinite(nearest)) return;
    const delay = Math.max(40, nearest - now + 20);
    const id = setTimeout(() => setTick(Date.now()), delay);
    return () => clearTimeout(id);
  }, [signals, tick]);

  const waitingSet = useMemo(() => new Set(waiting), [waiting]);

  const activities = useMemo(() => {
    const now = Math.max(Date.now(), tick);
    const activeBySession = new Map<string, Job>();
    for (const job of jobs) {
      if (isJobActiveStatus(job.status) && !activeBySession.has(job.session_id)) {
        activeBySession.set(job.session_id, job);
      }
    }
    const ids = new Set<string>([
      ...Object.keys(signals),
      ...waiting,
      ...activeBySession.keys(),
    ]);
    const result: Record<string, BotActivityState> = {};
    for (const id of ids) {
      const state = deriveBotActivity(signals[id], {
        waitingInFeed: waitingSet.has(id),
        activeJob: activeBySession.get(id),
        now,
      });
      if (state !== "idle") result[id] = state;
    }
    return result;
  }, [signals, jobs, waiting, waitingSet, tick]);

  return { activities, setVoiceActivity };
}
