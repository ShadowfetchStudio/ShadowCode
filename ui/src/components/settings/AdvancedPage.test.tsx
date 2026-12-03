import { afterEach, expect, it, vi } from "vitest";
import {
  act,
  cleanup,
  fireEvent,
  render,
  screen,
  waitFor,
} from "@testing-library/react";
import { AdvancedPage } from "./AdvancedPage";
import { api } from "../../api";
import { SkillsTab } from "./AdvancedPanels";

afterEach(() => {
  cleanup();
  vi.restoreAllMocks();
});

function file(content: string, hash = "v1", workspace = "/work/demo") {
  return {
    content,
    hash,
    workspace,
    exists: hash !== "missing",
    path: ".shadow/instructions.md",
  };
}
function deferred<T>() {
  let resolve!: (value: T) => void;
  let reject!: (reason: Error) => void;
  const promise = new Promise<T>((accept, deny) => {
    resolve = accept;
    reject = deny;
  });
  return { promise, resolve, reject };
}

function renderSkills() {
  render(
    <SkillsTab
      toast={vi.fn()}
      onChanged={vi.fn()}
      onUse={vi.fn()}
      busy={false}
    />,
  );
  return {
    editor: screen.getByLabelText(
      "Project instructions",
    ) as HTMLTextAreaElement,
    save: screen.getByRole("button", {
      name: "Save instructions",
    }) as HTMLButtonElement,
  };
}

it("loads and saves the active run limit without changing vendor commands", async () => {
  const onSave = vi.fn(async () => {});
  render(
    <AdvancedPage
      cfg={{
        cli_agents: { max_run_time_sec: 3600, codex_binary: "/opt/codex" },
      }}
      tab="vendors"
      onTab={vi.fn()}
      health={null}
      sessionId=""
      busy={false}
      onSave={onSave}
      onToast={vi.fn()}
      onOpenSession={vi.fn()}
      onSkillsChanged={async () => {}}
      onUseSkill={vi.fn()}
    />,
  );
  const limit = screen.getByLabelText(
    "Maximum active run time (seconds)",
  ) as HTMLInputElement;
  expect(limit.value).toBe("3600");
  fireEvent.change(limit, { target: { value: "0" } });
  expect(
    (screen.getByRole("button", { name: "Save" }) as HTMLButtonElement)
      .disabled,
  ).toBe(true);
  fireEvent.change(limit, { target: { value: "14400" } });
  fireEvent.click(screen.getByRole("button", { name: "Save" }));
  await waitFor(() =>
    expect(onSave).toHaveBeenCalledWith({
      cli_agents: expect.objectContaining({
        max_run_time_sec: 14400,
        codex_binary: "/opt/codex",
      }),
    }),
  );
  expect(
    screen.getByText(/Time paused or waiting for your approval does not count/),
  ).toBeTruthy();
});

it("keeps existing project instructions visible when the independent skill list fails", async () => {
  const read = vi
    .spyOn(api, "instructions")
    .mockResolvedValue(file("Keep project instructions"));
  vi.spyOn(api, "skills")
    .mockRejectedValueOnce(new Error("Skill index unavailable"))
    .mockResolvedValue({ skills: [] });
  const write = vi.spyOn(api, "saveInstructions");
  const { editor, save } = renderSkills();
  expect((await screen.findByRole("alert")).textContent).toContain(
    "Skill index unavailable",
  );
  expect(editor.value).toBe("Keep project instructions");
  expect(save.disabled).toBe(true);
  fireEvent.click(save);
  expect(write).not.toHaveBeenCalled();
  fireEvent.change(editor, { target: { value: "Project draft" } });
  fireEvent.click(screen.getByRole("button", { name: "Try again" }));
  await waitFor(() => expect(screen.queryByRole("alert")).toBeNull());
  expect(editor.value).toBe("Project draft");
  expect(read).toHaveBeenCalledTimes(1);
  expect(save.disabled).toBe(false);
});

it("blocks instruction writes through slow and failed reads, then permits an intentional clear", async () => {
  const initial = deferred<ReturnType<typeof file>>();
  vi.spyOn(api, "instructions")
    .mockReturnValueOnce(initial.promise)
    .mockResolvedValue(file("Release checklist"));
  vi.spyOn(api, "skills").mockResolvedValue({ skills: [] });
  const write = vi.spyOn(api, "saveInstructions").mockResolvedValue({
    ok: true,
    hash: "empty-file",
    workspace: "/work/demo",
  });
  const { editor, save } = renderSkills();
  expect(editor.disabled).toBe(true);
  expect(save.disabled).toBe(true);
  await act(async () => initial.reject(new Error("Instruction read denied")));
  expect((await screen.findByRole("alert")).textContent).toContain(
    "Instruction read denied",
  );
  fireEvent.click(save);
  expect(write).not.toHaveBeenCalled();
  fireEvent.click(screen.getByRole("button", { name: "Try again" }));
  await waitFor(() => expect(editor.value).toBe("Release checklist"));
  fireEvent.change(editor, { target: { value: "" } });
  fireEvent.click(save);
  await waitFor(() =>
    expect(write).toHaveBeenCalledWith("", "v1", "/work/demo"),
  );
  await waitFor(() => expect(save.disabled).toBe(true));
});

it("preserves newer typing during a save and uses the returned revision for the next update", async () => {
  vi.spyOn(api, "instructions").mockResolvedValue(file("Before"));
  vi.spyOn(api, "skills").mockResolvedValue({ skills: [] });
  const saving = deferred<{ ok: boolean; hash: string; workspace: string }>();
  const write = vi
    .spyOn(api, "saveInstructions")
    .mockReturnValueOnce(saving.promise)
    .mockResolvedValue({ ok: true, hash: "v3", workspace: "/work/demo" });
  const { editor, save } = renderSkills();
  await waitFor(() => expect(editor.value).toBe("Before"));
  fireEvent.change(editor, { target: { value: "First change" } });
  fireEvent.click(save);
  fireEvent.change(editor, { target: { value: "Newer change" } });
  await act(async () =>
    saving.resolve({ ok: true, hash: "v2", workspace: "/work/demo" }),
  );
  expect(editor.value).toBe("Newer change");
  fireEvent.click(save);
  await waitFor(() =>
    expect(write).toHaveBeenLastCalledWith("Newer change", "v2", "/work/demo"),
  );
});

it("retains a rejected draft, refuses another project and shows concurrent edits before resaving", async () => {
  vi.spyOn(api, "instructions")
    .mockResolvedValueOnce(file("Original"))
    .mockResolvedValueOnce(file("Different project", "v2", "/work/other"))
    .mockResolvedValueOnce(file("Other editor's change", "v3"));
  vi.spyOn(api, "skills").mockResolvedValue({ skills: [] });
  const write = vi
    .spyOn(api, "saveInstructions")
    .mockRejectedValueOnce(new Error("File changed"))
    .mockResolvedValue({ ok: true, hash: "v4", workspace: "/work/demo" });
  const { editor, save } = renderSkills();
  await waitFor(() => expect(editor.value).toBe("Original"));
  fireEvent.change(editor, { target: { value: "My draft" } });
  fireEvent.click(save);
  expect((await screen.findByRole("alert")).textContent).toContain(
    "File changed",
  );
  expect(editor.value).toBe("My draft");
  expect(save.disabled).toBe(true);
  fireEvent.click(screen.getByRole("button", { name: "Try again" }));
  await screen.findByText(/return to the original project/i);
  expect(save.disabled).toBe(true);
  expect(editor.value).toBe("My draft");
  fireEvent.click(screen.getByRole("button", { name: "Try again" }));
  await screen.findByText("Other editor's change");
  expect(editor.value).toBe("My draft");
  fireEvent.change(editor, { target: { value: "My merged draft" } });
  fireEvent.click(save);
  await waitFor(() =>
    expect(write).toHaveBeenLastCalledWith(
      "My merged draft",
      "v3",
      "/work/demo",
    ),
  );
});

it("saves a reusable skill without resetting an edited instruction draft", async () => {
  const read = vi
    .spyOn(api, "instructions")
    .mockResolvedValue(file("Initial instructions"));
  vi.spyOn(api, "skills").mockResolvedValue({ skills: [] });
  const writeSkill = vi.spyOn(api, "saveSkill").mockResolvedValue({ ok: true });
  const writeInstructions = vi.spyOn(api, "saveInstructions");
  const { editor, save } = renderSkills();
  await waitFor(() => expect(editor.value).toBe("Initial instructions"));
  fireEvent.change(editor, { target: { value: "Unsaved project draft" } });
  fireEvent.change(screen.getByLabelText("Skill instructions"), {
    target: { value: "Run the checks." },
  });
  fireEvent.click(screen.getByRole("button", { name: "Save skill" }));
  await waitFor(() => expect(writeSkill).toHaveBeenCalledTimes(1));
  await waitFor(() => expect(save.disabled).toBe(false));
  expect(editor.value).toBe("Unsaved project draft");
  expect(read).toHaveBeenCalledTimes(1);
  expect(writeInstructions).not.toHaveBeenCalled();
});
