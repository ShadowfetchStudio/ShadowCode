import { cleanup, fireEvent, render, screen } from "@testing-library/react";
import { afterEach, describe, expect, it, vi } from "vitest";
import { BotAbilitiesPanel } from "./BotAbilitiesPanel";
import { newProfile } from "../lib/bots";

afterEach(cleanup);

describe("BotAbilitiesPanel", () => {
  it("toggles custom abilities and persists approval policy", async () => {
    const onSaveProfile = vi.fn().mockResolvedValue(undefined);
    const profile = {
      ...newProfile(),
      name: "Mac Operator",
      apps: ["com.apple.TextEdit"],
      knowledge_files: ["README.md"],
    };

    render(
      <BotAbilitiesPanel
        profile={profile}
        canConnectApps
        locked={false}
        onSaveProfile={onSaveProfile}
        onOpenApps={vi.fn()}
        onOpenKnowledge={vi.fn()}
        onOpenSkills={vi.fn()}
        onOpenMcp={vi.fn()}
        onOpenPermissions={vi.fn()}
      />,
    );

    const cuSwitch = screen.getByRole("switch", { name: "Local Computer Use" });
    expect(cuSwitch.getAttribute("aria-checked")).toBe("true");
    fireEvent.click(cuSwitch);
    await screen.findByText("Saved");
    expect(onSaveProfile).toHaveBeenCalledWith(
      expect.objectContaining({
        abilities: expect.objectContaining({ computer_use: false }),
      }),
    );

    const policy = screen.getByLabelText("Approval policy");
    fireEvent.change(policy, { target: { value: "always_ask" } });
    await screen.findByText("Saved");
    expect(onSaveProfile).toHaveBeenLastCalledWith(
      expect.objectContaining({
        abilities: expect.objectContaining({ approval_mode: "always_ask" }),
      }),
    );
  });
});
