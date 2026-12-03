import { fireEvent, render, screen } from "@testing-library/react";
import { describe, expect, it, vi } from "vitest";
import { BotProfileDialog } from "./BotProfileDialog";
import { newProfile } from "../lib/bots";

describe("BotProfileDialog delete confirmation", () => {
  it("allows deleting even when name is cleared, styles Delete as danger, focuses Cancel, and returns to edit on Cancel", async () => {
    const onSave = vi.fn(async () => {});
    const onDelete = vi.fn(async () => {});
    const onClose = vi.fn();

    render(
      <BotProfileDialog
        editing
        initial={{ ...newProfile(), name: "Cedar QA" }}
        onSave={onSave}
        onDelete={onDelete}
        onClose={onClose}
      />,
    );

    const nameInput = screen.getByLabelText("Bot name");
    fireEvent.change(nameInput, { target: { value: "" } });

    fireEvent.click(screen.getByRole("button", { name: "Delete bot" }));

    const cancelBtn = screen.getByRole("button", { name: "Cancel" });
    const deleteBtn = screen.getByRole("button", { name: "Delete" });
    expect(document.activeElement).toBe(cancelBtn);
    expect(deleteBtn.className).toContain("danger");
    expect(deleteBtn.hasAttribute("disabled")).toBe(false);

    // Cancel returns to edit mode rather than closing the modal
    fireEvent.click(cancelBtn);
    expect(onClose).not.toHaveBeenCalled();
    expect(screen.getByRole("button", { name: "Delete bot" })).toBeTruthy();

    // Re-enter delete confirmation and submit
    fireEvent.click(screen.getByRole("button", { name: "Delete bot" }));
    fireEvent.click(screen.getByRole("button", { name: "Delete" }));
    expect(onDelete).toHaveBeenCalledTimes(1);
  });
});
