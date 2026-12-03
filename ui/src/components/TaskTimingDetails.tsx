import { useState } from "react";
import type { TaskTimings } from "../api";
import { measured, parseTimings, timingSeconds } from "../lib/timing";
import "./TaskTimingDetails.css";

/** Versioned observations only: older tasks and opaque vendor internals do
 * not acquire invented timings when a history is replayed. */
export function TaskTimingDetails({
  timings,
}: {
  timings?: TaskTimings | null;
}) {
  const timing = parseTimings(timings);
  return timing ? <TimingDisclosure timing={timing} /> : null;
}

function TimingDisclosure({ timing: t }: { timing: TaskTimings }) {
  const [visited, setVisited] = useState(false);
  const clocks: [string, number | null | undefined][] = [
    ["Total elapsed", t.total_seconds],
    ["In queue", t.queue_seconds],
    ["Active task", t.active_seconds],
    ["Local preparation", t.preparation_seconds],
    ["Runtime wait · within preparation", t.runtime_wait_seconds],
    ["Model load · within preparation", t.model_load_seconds],
    [
      `Model requests · ${t.model_requests} attempt${t.model_requests === 1 ? "" : "s"}`,
      t.model_requests_seconds,
    ],
    [`First text · request ${t.first_text_request}`, t.first_text_seconds],
    ["Tool batches", t.tool_batches_seconds],
    ["Completion assessment", t.final_checks_seconds],
    ["Configured check processes", t.check_process_seconds],
  ];
  const rows: [string, string][] = [];
  if (t.model_reused != null) {
    rows.push([
      "Local model startup",
      t.model_reused ? "Already loaded" : "Loaded for this task",
    ]);
  }
  for (const [label, seconds] of clocks) {
    if (measured(seconds)) rows.push([label, timingSeconds(seconds)]);
  }
  const notes = [
    "Total includes the queue. Preparation includes runtime waiting and loading, which may include replacing a prior model. Timings overlap and do not add up to the total.",
  ];
  if (t.model_requests > 0) {
    notes.push(
      "Model requests include foreground attempts, retries and response decoding; they exclude tools and context compaction. First text is measured from its request start and can be buffered. It is not time to first token." +
        (measured(t.first_text_seconds) ? "" : " No text was observed."),
    );
  }
  if (measured(t.tool_batches_seconds) || measured(t.final_checks_seconds)) {
    notes.push(
      "Tool batches include approval waits and hooks. Completion assessment includes completion hooks and evidence refresh, or an explicit check task. Command checks may also appear within tool time.",
    );
  }
  if (!t.complete)
    notes.push("Observed so far; this is not a complete task measurement.");
  if (measured(t.check_process_seconds)) {
    notes.push(
      "Configured check process time excludes approval waits and file fingerprinting. It overlaps tool or completion-assessment time and includes failed or cancelled processes with recorded results.",
    );
  }
  return (
    <details
      className="task-timings"
      onToggle={(event) => {
        if (event.currentTarget.open && !visited) setVisited(true);
      }}
    >
      <summary>Timing details{!t.complete && " · partial"}</summary>
      {visited ? (
        <>
          <dl>
            {rows.map(([label, value]) => (
              <div key={label}>
                <dt>{label}</dt>
                <dd>{value}</dd>
              </div>
            ))}
          </dl>
          {notes.map((note) => (
            <p className="dim" key={note}>
              {note}
            </p>
          ))}
        </>
      ) : (
        // A native browser search can still find text in a closed disclosure.
        [...rows.map(([label, value]) => `${label} ${value}`), ...notes].join(
          "\n",
        )
      )}
    </details>
  );
}
