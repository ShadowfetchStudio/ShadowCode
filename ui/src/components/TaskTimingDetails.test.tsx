import { afterEach, expect, it } from "vitest";
import {
  cleanup,
  fireEvent,
  render,
  screen,
  waitFor,
} from "@testing-library/react";
import { TaskTimingDetails } from "./TaskTimingDetails";
import { TaskSummary } from "./TaskSummary";
import { parseTimings } from "../lib/timing";
import { replay } from "../lib/transcript";
import type { TaskTimings } from "../api";

afterEach(cleanup);
const timing: TaskTimings = {
  schema_version: 1,
  complete: true,
  total_seconds: 21,
  queue_seconds: 10,
  active_seconds: 11,
  preparation_seconds: 5,
  runtime_wait_seconds: 3,
  model_load_seconds: 1.5,
  model_reused: false,
  model_requests: 2,
  model_requests_seconds: 2,
  first_text_seconds: 0.15,
  first_text_request: 2,
  tool_batches_seconds: 1,
  check_process_seconds: 0.7,
  final_checks_seconds: 0.2,
};
async function openTiming() {
  const summary = screen.getByText(/^Timing details/);
  fireEvent.click(summary);
  const details = summary.closest("details")!;
  await waitFor(() => expect(details.querySelector("dl")).not.toBeNull());
  return details;
}

it("keeps unvisited observations searchable and mounts up-to-date rows on first open", async () => {
  const { container, rerender } = render(
    <TaskTimingDetails timings={timing} />,
  );
  const root = container.querySelector("details")!;
  expect(root.open).toBe(false);
  expect(root.children).toHaveLength(1);
  expect(root.textContent).toContain("Total elapsed 21.0s");
  rerender(<TaskTimingDetails timings={{ ...timing, total_seconds: 24 }} />);
  expect(root.textContent).toContain("Total elapsed 24.0s");
  const details = await openTiming();
  const table = details.querySelector("dl");
  expect(screen.getByText("24.0s").tagName).toBe("DD");
  fireEvent.click(details.querySelector("summary")!);
  expect(details.open).toBe(false);
  rerender(<TaskTimingDetails timings={{ ...timing, total_seconds: 28 }} />);
  expect(details.querySelector("dl")).toBe(table);
  await openTiming();
  expect(screen.getByText("28.0s").tagName).toBe("DD");
});

it("renders measured durations and explains overlap and first-text limits", async () => {
  render(<TaskTimingDetails timings={timing} />);
  await openTiming();
  expect(screen.getByText("Model load · within preparation")).toBeTruthy();
  expect(screen.getByText("1.50s")).toBeTruthy();
  expect(screen.getByText("Loaded for this task")).toBeTruthy();
  expect(screen.getByText("First text · request 2")).toBeTruthy();
  expect(screen.getByText(/It is not time to first token/)).toBeTruthy();
  expect(
    screen.getByText(/excludes approval waits and file fingerprinting/),
  ).toBeTruthy();
});
it("does not invent missing or invalid observations for old and subscription tasks", async () => {
  const { rerender, container } = render(<TaskTimingDetails />);
  expect(container.textContent).toBe("");
  rerender(
    <TaskTimingDetails
      timings={{
        schema_version: 1,
        complete: true,
        total_seconds: 2,
        queue_seconds: 0,
        model_requests: 0,
      }}
    />,
  );
  await openTiming();
  expect(screen.queryByText(/First text/)).toBeNull();
  expect(screen.queryByText(/Model requests/)).toBeNull();
  rerender(
    <TaskTimingDetails
      timings={{ ...timing, model_reused: true, model_load_seconds: null }}
    />,
  );
  expect(screen.getByText("Already loaded")).toBeTruthy();
  expect(screen.queryByText("Model load · within preparation")).toBeNull();
  expect(parseTimings({ ...timing, total_seconds: NaN })).toBeUndefined();
  expect(
    parseTimings({ ...timing, model_load_seconds: -1 })?.model_load_seconds,
  ).toBeNull();
});
it("replays the durable timing receipt in the existing task summary", async () => {
  const state = replay([
    {
      id: 1,
      ts: 100,
      task_id: "t",
      type: "agent.completed",
      payload: { success: true, summary: "Done", timings: timing },
    },
  ]);
  render(<TaskSummary activity={state.activity.t} onReview={() => {}} />);
  expect(screen.getByText("Timing details")).toBeTruthy();
  await openTiming();
  expect(screen.getByText("21.0s")).toBeTruthy();
});
it("keeps incomplete measurements visibly partial", async () => {
  render(
    <TaskTimingDetails
      timings={{ ...timing, complete: false, first_text_seconds: null }}
    />,
  );
  expect(screen.getByText("Timing details · partial")).toBeTruthy();
  await openTiming();
  expect(screen.getByText(/No text was observed/)).toBeTruthy();
});
