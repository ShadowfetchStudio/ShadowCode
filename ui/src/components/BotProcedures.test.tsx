import {
  cleanup,
  fireEvent,
  render,
  screen,
  waitFor,
} from "@testing-library/react";
import { afterEach, expect, it, vi } from "vitest";
import { newProfile } from "../lib/bots";
import { BotProcedureEditor } from "./BotProcedures";

afterEach(cleanup);
const procedure = { name: "Review changes", steps: "Read the diff." };
const profile = {
  ...newProfile(),
  name: "Harbor",
  instructions: "Be concise.",
  procedures: [procedure],
};
const saveButton = () => screen.getByRole("button", { name: "Save procedure" });

it("previews a completed plan as editable steps without saving or replacing standing instructions", async () => {
  const save = vi.fn().mockResolvedValue(undefined);
  const close = vi.fn();
  render(
    <BotProcedureEditor
      profile={profile}
      lastPlan={["Read the notes", "Check the dates"]}
      onSave={save}
      onClose={close}
    />,
  );
  fireEvent.click(
    screen.getByRole("button", { name: "Use steps from last completed task" }),
  );
  expect(screen.getByLabelText("Steps to remember")).toHaveProperty(
    "value",
    "1. Read the notes\n2. Check the dates",
  );
  expect(save).not.toHaveBeenCalled();
  fireEvent.change(screen.getByLabelText("Task name"), {
    target: { value: "  Check notes " },
  });
  fireEvent.click(saveButton());
  await waitFor(() => expect(close).toHaveBeenCalledOnce());
  expect(save).toHaveBeenCalledWith({
    ...profile,
    procedures: [
      procedure,
      { name: "Check notes", steps: "1. Read the notes\n2. Check the dates" },
    ],
  });
});

it("validates duplicate names and multibyte steps without swallowing save failures", async () => {
  const save = vi
    .fn()
    .mockRejectedValue(new Error("This bot changed in another view."));
  const close = vi.fn();
  render(
    <BotProcedureEditor profile={profile} onSave={save} onClose={close} />,
  );
  const name = screen.getByLabelText("Task name");
  const steps = screen.getByLabelText("Steps to remember");
  fireEvent.change(name, { target: { value: " review CHANGES " } });
  fireEvent.change(steps, { target: { value: "Read" } });
  expect(saveButton()).toHaveProperty("disabled", true);
  expect(screen.getByRole("alert").textContent).toMatch(/already has/);
  fireEvent.change(name, { target: { value: "Check dates" } });
  fireEvent.change(steps, { target: { value: "🌳".repeat(501) } });
  expect(saveButton()).toHaveProperty("disabled", true);
  fireEvent.change(steps, { target: { value: "🌳".repeat(500) } });
  fireEvent.click(saveButton());
  expect((await screen.findByRole("alert")).textContent).toMatch(
    /changed in another view/,
  );
  expect(close).not.toHaveBeenCalled();
});

it("supports renaming and explicitly confirmed removal while preserving the rest of a profile", async () => {
  const save = vi.fn().mockResolvedValue(undefined);
  render(
    <BotProcedureEditor
      profile={profile}
      originalName={procedure.name}
      onSave={save}
      onClose={vi.fn()}
    />,
  );
  fireEvent.change(screen.getByLabelText("Task name"), {
    target: { value: "Review staged changes" },
  });
  fireEvent.click(saveButton());
  await waitFor(() =>
    expect(save).toHaveBeenCalledWith({
      ...profile,
      procedures: [{ ...procedure, name: "Review staged changes" }],
    }),
  );
  fireEvent.click(screen.getByRole("button", { name: "Remove…" }));
  fireEvent.click(screen.getByRole("button", { name: "Keep procedure" }));
  expect(save).toHaveBeenCalledTimes(1);
  fireEvent.click(screen.getByRole("button", { name: "Remove…" }));
  fireEvent.click(screen.getByRole("button", { name: "Remove procedure" }));
  await waitFor(() =>
    expect(save).toHaveBeenLastCalledWith({ ...profile, procedures: [] }),
  );
});
