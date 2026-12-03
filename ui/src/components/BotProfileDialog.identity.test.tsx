import { cleanup, fireEvent, render, screen } from "@testing-library/react";
import { afterEach, expect, it, vi } from "vitest";
import { newProfile } from "../lib/bots";
import { BotProfileDialog } from "./BotProfileDialog";

afterEach(cleanup);

it("keeps the job and instructions in view and honors the native UTF-8 bound", () => {
  const save = vi.fn(async () => {});
  render(
    <BotProfileDialog
      editing={false}
      initial={{ ...newProfile(), name: "Juniper" }}
      onSave={save}
      onClose={vi.fn()}
    />,
  );
  const job = screen.getByRole("textbox", { name: "Job title" });
  const instructions = screen.getByRole("textbox", {
    name: "Standing instructions",
  });
  expect(job.closest("details")).toBeNull();
  expect(instructions.closest("details")).toBeNull();
  fireEvent.change(job, { target: { value: "Engineer" } });
  fireEvent.change(instructions, { target: { value: "水".repeat(2667) } });
  const create = screen.getByRole("button", { name: "Create" });
  expect(create).toHaveProperty("disabled", true);
  expect(instructions.getAttribute("aria-invalid")).toBe("true");
  fireEvent.change(instructions, {
    target: { value: "水".repeat(2666) + "ab" },
  });
  fireEvent.click(create);
  expect(save).toHaveBeenCalledWith(
    expect.objectContaining({
      label: "Engineer",
      instructions: "水".repeat(2666) + "ab",
    }),
  );
});

it("shows the first bot’s main status and resolves hiding an existing main bot", () => {
  const view = render(
    <BotProfileDialog
      firstBot
      editing={false}
      initial={newProfile()}
      onSave={vi.fn()}
      onClose={vi.fn()}
    />,
  );
  fireEvent.click(screen.getByText("Roster and connections"));
  expect(screen.getByLabelText("Main bot")).toHaveProperty("checked", true);
  expect(screen.getByLabelText("Hide from sidebar")).toHaveProperty(
    "disabled",
    true,
  );
  view.unmount();
  render(
    <BotProfileDialog
      editing
      initial={{ ...newProfile(), primary: true }}
      onSave={vi.fn()}
      onClose={vi.fn()}
    />,
  );
  fireEvent.click(screen.getByText("Roster and connections"));
  const main = screen.getByLabelText("Main bot");
  const hidden = screen.getByLabelText("Hide from sidebar");
  fireEvent.click(hidden);
  expect(main).toHaveProperty("checked", false);
  fireEvent.click(main);
  expect(hidden).toHaveProperty("checked", false);
});
