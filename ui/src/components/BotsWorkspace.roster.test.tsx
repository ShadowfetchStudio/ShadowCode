import {
  cleanup,
  fireEvent,
  render,
  screen,
  waitFor,
  within,
} from "@testing-library/react";
import { type ComponentProps } from "react";
import { afterEach, expect, it, vi } from "vitest";
import { botsApi, newProfile } from "../lib/bots";
import { BotsWorkspace } from "./BotsWorkspace";

const cedar = {
  id: "cedar",
  profile: { ...newProfile(), name: "Cedar", primary: true },
};
const juniper = {
  id: "juniper",
  profile: {
    ...newProfile(),
    name: "Juniper",
    label: "Accountant",
    hidden: true,
  },
};
const props = (): ComponentProps<typeof BotsWorkspace> => ({
  workspace: "/project",
  sessionId: "cedar",
  model: "local",
  locked: false,
  newRequest: 0,
  jobRevision: "",
  badges: {},
  reply: null,
  voiceBlocked: true,
  openSession: vi.fn(async () => {}),
  onDeleteCurrent: vi.fn(async () => {}),
  onVoice: vi.fn(),
  onVoiceTurn: vi.fn(async () => {}),
  onPermissions: vi.fn(),
  onConnect: vi.fn(),
  onFile: vi.fn(),
  onSkills: vi.fn(),
  onFiles: vi.fn(),
  toast: vi.fn(),
  renderChat: () => null,
  onUseProcedure: vi.fn(),
  onRoomFollowUp: vi.fn(),
});
afterEach(() => {
  cleanup();
  vi.restoreAllMocks();
});

it("opens a hidden colleague found by job, and shows that bot in its roster", async () => {
  vi.spyOn(botsApi, "list").mockResolvedValue([cedar, juniper]);
  const p = props();
  render(<BotsWorkspace {...p} />);
  const find = screen.getByRole("button", { name: "Find a bot" });
  await waitFor(() => expect(find).toHaveProperty("disabled", false));
  fireEvent.click(find);
  const box = within(
    screen.getByRole("dialog", { name: "Find a bot" }),
  ).getByRole("searchbox", { name: "Search bots" });
  fireEvent.change(box, { target: { value: "Accountant" } });
  fireEvent.keyDown(box, { key: "Enter" });
  expect(p.openSession).toHaveBeenCalledWith(juniper.id);
  expect(screen.queryByRole("dialog")).toBeNull();
  expect(screen.getByRole("button", { name: "Show roster" })).toBeTruthy();
  expect(screen.getByRole("button", { name: /Juniper/ })).toBeTruthy();
});

it("keeps the original draft through a stale write and reloads the latest profile on request", async () => {
  const concurrent = {
    ...cedar,
    profile: { ...cedar.profile, label: "Revised elsewhere" },
  };
  vi.spyOn(botsApi, "list")
    .mockResolvedValueOnce([cedar])
    .mockResolvedValueOnce([concurrent]);
  const save = vi
    .spyOn(botsApi, "save")
    .mockRejectedValueOnce(new Error("This bot changed in another view."))
    .mockResolvedValueOnce({ id: cedar.id, bots: [concurrent] });
  render(<BotsWorkspace {...props()} />);
  fireEvent.click(await screen.findByTitle("Edit Cedar"));
  const job = screen.getByRole("textbox", { name: "Job title" });
  fireEvent.change(job, { target: { value: "My draft" } });
  fireEvent.click(screen.getByRole("button", { name: "Save" }));
  expect(await screen.findByRole("alert")).toHaveProperty(
    "textContent",
    "Error: This bot changed in another view.",
  );
  expect(job).toHaveProperty("value", "My draft");
  expect(save).toHaveBeenCalledWith(
    cedar.id,
    expect.objectContaining({ label: "My draft" }),
    cedar.profile,
  );
  fireEvent.click(
    screen.getByRole("button", { name: "Discard edits and reload profile" }),
  );
  await waitFor(() =>
    expect(screen.getByRole("textbox", { name: "Job title" })).toHaveProperty(
      "value",
      "Revised elsewhere",
    ),
  );
  fireEvent.click(screen.getByRole("button", { name: "Save" }));
  await waitFor(() => expect(screen.queryByRole("dialog")).toBeNull());
  expect(save).toHaveBeenLastCalledWith(
    cedar.id,
    concurrent.profile,
    concurrent.profile,
  );
});

it("pages the roster, retains the selected bot past the first page, and reaches every member", async () => {
  const rows = Array.from({ length: 120 }, (_, i) => ({
    id: String(i),
    profile: { ...newProfile(), name: "Colleague " + i },
  }));
  vi.spyOn(botsApi, "list").mockResolvedValue(rows);
  const view = render(<BotsWorkspace {...props()} sessionId="119" />);
  await screen.findByTitle("Edit Colleague 119");
  const selected = () =>
    view.container.querySelector('.bot-row[aria-current="page"]');
  expect(selected()?.textContent).toBe("Colleague 119");
  expect(view.container.querySelectorAll(".bot-row")).toHaveLength(41);
  fireEvent.click(screen.getByRole("button", { name: "More bots" }));
  expect(view.container.querySelectorAll(".bot-row")).toHaveLength(81);
  fireEvent.click(screen.getByRole("button", { name: "More bots" }));
  expect(view.container.querySelectorAll(".bot-row")).toHaveLength(120);
  expect(screen.queryByRole("button", { name: "More bots" })).toBeNull();
  expect(selected()?.textContent).toBe("Colleague 119");
});

it("defers automatic selection until the session can switch", async () => {
  vi.spyOn(botsApi, "list").mockResolvedValue([cedar]);
  const p = props();
  const view = render(
    <BotsWorkspace {...p} sessionId="project-conversation" locked />,
  );
  await screen.findByRole("heading", { name: "Choose a bot" });
  expect(p.openSession).not.toHaveBeenCalled();
  view.rerender(
    <BotsWorkspace {...p} sessionId="project-conversation" locked={false} />,
  );
  await waitFor(() =>
    expect(p.openSession).toHaveBeenCalledExactlyOnceWith(cedar.id),
  );
});

it("waits for a fresh roster before a keyboard request opens a new bot", async () => {
  let finish!: (rows: (typeof cedar)[]) => void;
  vi.spyOn(botsApi, "list").mockImplementation(
    () =>
      new Promise((resolve) => {
        finish = resolve;
      }),
  );
  const p = props();
  const view = render(<BotsWorkspace {...p} />);
  view.rerender(<BotsWorkspace {...p} newRequest={1} />);
  expect(screen.queryByRole("dialog")).toBeNull();
  finish([]);
  const dialog = await screen.findByRole("dialog", { name: "Create new Bot" });
  expect(within(dialog).getByLabelText("Main bot")).toHaveProperty(
    "checked",
    true,
  );
});
