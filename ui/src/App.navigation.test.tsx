import {
  act,
  cleanup,
  fireEvent,
  render,
  screen,
  waitFor,
  within,
} from "@testing-library/react";
import { afterEach, beforeEach, expect, it, vi } from "vitest";
import { botsApi, newProfile, type Bot, type BotFile } from "./lib/bots";
import App from "./App";
import { botRoomApi, type RoomMessage } from "./lib/botRoom";
import { api } from "./api";
import { installFakeBackend } from "../e2e/fakeBackend";

beforeEach(() => {
  localStorage.clear();
  vi.stubEnv("VITE_SHADOW_TEST_TRANSPORT", "1");
});
afterEach(() => {
  cleanup();
  vi.restoreAllMocks();
  vi.unstubAllEnvs();
  vi.unstubAllGlobals();
  delete window.__SHADOW_TEST_TRANSPORT__;
});

it("keeps the user's new conversation when post-onboarding boot refresh finishes late", async () => {
  const fake = installFakeBackend({ onboarding: true });
  render(<App />);
  const open = await screen.findByRole("button", { name: "Open project" });
  await waitFor(() => expect(open).toHaveProperty("disabled", false));
  const projects = await api.projects();
  let release!: (value: typeof projects) => void;
  const held = new Promise<typeof projects>((resolve) => {
    release = resolve;
  });
  const refresh = vi.spyOn(api, "projects").mockReturnValueOnce(held);
  const activation = vi.spyOn(api, "activateSession");
  fireEvent.click(open);
  await screen.findByRole("textbox", { name: "Message ShadowCode" });
  await waitFor(() => expect(refresh).toHaveBeenCalledTimes(1));
  fireEvent.click(
    document.querySelector<HTMLButtonElement>("button.new-task")!,
  );
  await waitFor(() => expect(fake.state.activeSession).toBe("s2"));
  const selected = () =>
    document.querySelector('button[data-session-id="s2"][aria-current="page"]');
  await waitFor(() => expect(selected()).not.toBeNull());
  fireEvent.change(
    screen.getByRole("textbox", { name: "Message ShadowCode" }),
    { target: { value: "Keep my new conversation draft" } },
  );
  await act(async () => {
    release(projects);
    await held;
  });
  expect(selected()).not.toBeNull();
  expect(fake.state.activeSession).toBe("s2");
  expect(localStorage.getItem("shadow:selected")).toBe("s2");
  expect(activation.mock.calls.map(([id]) => id)).toEqual(["s2"]);
  expect(
    screen.getByRole("textbox", { name: "Message ShadowCode" }),
  ).toHaveProperty("value", "Keep my new conversation draft");
});

it("creates a bot on the selected local model, sends to its own session, and restores the project draft", async () => {
  const fake = installFakeBackend({ stepMs: 15 });
  const roster: Bot[] = [];
  vi.spyOn(botsApi, "list").mockImplementation(async () => roster);
  const create = vi
    .spyOn(botsApi, "create")
    .mockImplementation(async (workspace, profile, target) => {
      const { id } = await api.createSession(workspace, profile.name);
      await api.setSessionTarget(id, target);
      roster.push({ id, profile });
      return { id, bots: [...roster] };
    });
  render(<App />);
  const prompt = await screen.findByRole("textbox", {
    name: "Message ShadowCode",
  });
  fireEvent.change(prompt, { target: { value: "Keep this project draft" } });
  fireEvent.click(screen.getByRole("button", { name: /Model for this task/ }));
  fireEvent.click(
    await screen.findByRole("option", { name: /qwen3:14b · This computer/ }),
  );
  fireEvent.click(screen.getByRole("button", { name: "Bots" }));
  fireEvent.click(await screen.findByRole("button", { name: "Create a bot" }));
  const dialog = screen.getByRole("dialog", { name: "Create new Bot" });
  fireEvent.change(within(dialog).getByRole("textbox", { name: "Bot name" }), {
    target: { value: "Studio editor" },
  });
  fireEvent.click(
    within(dialog).getByRole("button", { name: "hex character shape" }),
  );
  fireEvent.click(
    within(dialog).getByRole("button", { name: "Blue character color" }),
  );
  fireEvent.click(within(dialog).getByRole("button", { name: "Create" }));
  const botPrompt = await screen.findByPlaceholderText(
    "Message Studio editor…",
  );
  expect(create.mock.calls[0][1]).toMatchObject({
    shape: "hex",
    color: "Blue",
  });
  expect(create.mock.calls[0][2]).toBeTruthy();
  fireEvent.change(botPrompt, { target: { value: "Summarize the project" } });
  const send = screen.getByRole("button", { name: "Send task" });
  await waitFor(() => expect(send).toHaveProperty("disabled", false));
  fireEvent.click(send);
  await waitFor(() =>
    expect(
      fake.log.some(
        (r) =>
          r.path === "/api/jobs" &&
          r.body?.session_id === roster[0].id &&
          r.body?.model === create.mock.calls[0][2],
      ),
    ).toBe(true),
  );
  await waitFor(() => expect(fake.state.jobs.length).toBe(1));
  fireEvent.click(screen.getByRole("button", { name: "Bots" }));
  await waitFor(() =>
    expect(
      screen.getByRole("textbox", { name: "Message ShadowCode" }),
    ).toHaveProperty("value", "Keep this project draft"),
  );
});

it("keeps one Bots workspace when opening and closing a file from the bot library", async () => {
  installFakeBackend();
  vi.spyOn(botsApi, "list").mockResolvedValue([
    { id: "s1", profile: { ...newProfile(), name: "Studio editor" } },
  ]);
  vi.spyOn(botsApi, "files").mockResolvedValue({
    files: [{ path: "README.md", ts: 1 }],
  });
  render(<App />);
  fireEvent.click(await screen.findByRole("button", { name: "Bots" }));
  fireEvent.click(
    await screen.findByRole("button", { name: "Conversation details" }),
  );
  fireEvent.click(screen.getByRole("button", { name: "Library" }));
  const workspace = screen.getByRole("region", { name: "Bots workspace" });
  const file = await within(workspace).findByRole("button", {
    name: "README.md",
  });
  fireEvent.click(file);
  const close = await screen.findByRole("button", { name: "Close drawer" });
  expect(screen.getAllByRole("region", { name: "Bots workspace" })).toEqual([
    workspace,
  ]);
  fireEvent.click(close);
  expect(screen.queryByRole("complementary", { name: "Drawer" })).toBeNull();
  expect(screen.getAllByRole("region", { name: "Bots workspace" })).toEqual([
    workspace,
  ]);
  expect(within(workspace).getByRole("button", { name: "README.md" })).toBe(
    file,
  );
  const closeDetails = screen.getByRole("button", { name: "Close details" });
  closeDetails.focus();
  fireEvent.click(closeDetails);
  const detailsButton = screen.getByRole("button", {
    name: "Conversation details",
  });
  expect(document.activeElement).toBe(detailsButton);
  expect(detailsButton.getAttribute("aria-expanded")).toBe("false");
});

it("opens the active bot's Mac app chooser from Connect apps and returns focus on cancel", async () => {
  vi.spyOn(navigator, "platform", "get").mockReturnValue("MacIntel");
  installFakeBackend();
  vi.spyOn(botsApi, "list").mockResolvedValue([
    { id: "s1", profile: { ...newProfile(), name: "Cedar" } },
  ]);
  render(<App />);
  fireEvent.click(await screen.findByRole("button", { name: "Bots" }));
  const connect = await screen.findByRole("button", { name: "Connect apps" });
  connect.focus();
  fireEvent.click(connect);
  const editor = await screen.findByRole("dialog", { name: "Bot details" });
  expect(
    within(editor).getByRole("textbox", { name: "Bot name" }),
  ).toHaveProperty("value", "Cedar");
  const apps = within(editor).getByRole("group", {
    name: "Connected Mac apps",
  });
  expect(document.activeElement).toBe(
    within(apps).getByRole("button", { name: "Choose app…" }),
  );
  fireEvent.click(within(editor).getByRole("button", { name: "Cancel" }));
  expect(document.activeElement).toBe(connect);
});

it("shows loading until bot files arrive and discards a late response after switching bots", async () => {
  const fake = installFakeBackend();
  fake.state.sessions.push({
    ...fake.state.sessions[0],
    id: "s2",
    title: "Juniper",
  });
  vi.spyOn(botsApi, "list").mockResolvedValue([
    { id: "s1", profile: { ...newProfile(), name: "Cedar" } },
    { id: "s2", profile: { ...newProfile(), name: "Juniper" } },
  ]);
  let finishCedar!: (result: { files: BotFile[] }) => void;
  let finishJuniper!: (result: { files: BotFile[] }) => void;
  const cedar = new Promise<{ files: BotFile[] }>((resolve) => {
    finishCedar = resolve;
  });
  const juniper = new Promise<{ files: BotFile[] }>((resolve) => {
    finishJuniper = resolve;
  });
  const fetch = vi
    .spyOn(botsApi, "files")
    .mockImplementation((id) => (id === "s1" ? cedar : juniper));
  render(<App />);
  fireEvent.click(await screen.findByRole("button", { name: "Bots" }));
  fireEvent.click(
    await screen.findByRole("button", { name: "Conversation details" }),
  );
  fireEvent.click(screen.getByRole("button", { name: "Library" }));
  expect(fetch).toHaveBeenCalledWith("s1");
  expect(await screen.findByText("Loading bot files…")).toBeTruthy();
  expect(screen.queryByText(/No bot files yet/)).toBeNull();
  fireEvent.click(screen.getByRole("button", { name: "Juniper" }));
  await waitFor(() => expect(fetch).toHaveBeenCalledWith("s2"));
  await act(async () =>
    finishJuniper({ files: [{ path: "juniper.txt", ts: 1 }] }),
  );
  expect(
    await screen.findByRole("button", { name: "juniper.txt" }),
  ).toBeTruthy();
  await act(async () => finishCedar({ files: [{ path: "cedar.txt", ts: 1 }] }));
  expect(screen.queryByRole("button", { name: "cedar.txt" })).toBeNull();
  const library = within(screen.getByRole("region", { name: "Bot library" }));
  expect(library.queryByRole("status")).toBeNull();
  fireEvent.change(library.getByRole("textbox", { name: "Search bot files" }), {
    target: { value: "missing" },
  });
  expect(library.getByRole("status").textContent).toContain("No files match");
});

it("pages a large bot library and searches across all pages", async () => {
  installFakeBackend();
  vi.spyOn(botsApi, "list").mockResolvedValue([
    { id: "s1", profile: { ...newProfile(), name: "Cedar" } },
  ]);
  vi.spyOn(botsApi, "files").mockResolvedValue({
    files: Array.from({ length: 121 }, (_, i) => ({
      path: `file-${i}.md`,
      ts: 1,
    })),
  });
  render(<App />);
  fireEvent.click(await screen.findByRole("button", { name: "Bots" }));
  fireEvent.click(
    await screen.findByRole("button", { name: "Conversation details" }),
  );
  fireEvent.click(screen.getByRole("button", { name: "Library" }));
  const library = within(screen.getByRole("region", { name: "Bot library" }));
  const next = await library.findByRole("button", {
    name: "Next page of files",
  });
  expect(library.getAllByRole("button", { name: /^Star / })).toHaveLength(60);
  fireEvent.click(next);
  expect(library.getByRole("button", { name: "file-60.md" })).toBeTruthy();
  fireEvent.click(next);
  expect(library.getAllByRole("button", { name: /^Star / })).toHaveLength(1);
  expect(next).toHaveProperty("disabled", true);
  fireEvent.click(
    library.getByRole("button", { name: "Previous page of files" }),
  );
  const search = library.getByRole("textbox", { name: "Search bot files" });
  fireEvent.change(search, { target: { value: "file-120.md" } });
  fireEvent.click(library.getByRole("button", { name: "Star file-120.md" }));
  fireEvent.change(search, { target: { value: "" } });
  expect(library.getByRole("status").textContent).toBe("1–60 of 121");
  fireEvent.change(library.getByRole("combobox", { name: "Sort and filter" }), {
    target: { value: "Starred" },
  });
  expect(library.getByRole("button", { name: "file-120.md" })).toBeTruthy();
  expect(
    library.queryByRole("navigation", { name: "Bot library pages" }),
  ).toBeNull();
});

it("reports a failed Library read and retries in place before showing the empty state", async () => {
  installFakeBackend();
  vi.spyOn(botsApi, "list").mockResolvedValue([
    { id: "s1", profile: { ...newProfile(), name: "Cedar" } },
  ]);
  vi.spyOn(botsApi, "files")
    .mockRejectedValueOnce(new Error("Connection interrupted"))
    .mockResolvedValue({ files: [] });
  render(<App />);
  fireEvent.click(await screen.findByRole("button", { name: "Bots" }));
  fireEvent.click(
    await screen.findByRole("button", { name: "Conversation details" }),
  );
  fireEvent.click(screen.getByRole("button", { name: "Library" }));
  const library = within(screen.getByRole("region", { name: "Bot library" }));
  expect((await library.findByRole("alert")).textContent).toContain(
    "Connection interrupted",
  );
  expect(library.queryByText(/No bot files yet/)).toBeNull();
  fireEvent.click(library.getByRole("button", { name: "Retry loading files" }));
  expect(await library.findByText(/No bot files yet/)).toBeTruthy();
  expect(library.queryByRole("alert")).toBeNull();
  expect(document.activeElement).toBe(
    library.getByRole("textbox", { name: "Search bot files" }),
  );
});

it.each([
  ["MacIntel", false],
  ["Linux", true],
] as const)(
  "opens global MCP settings on %s when a Mac app cannot be connected (has bot: %s)",
  async (platform, hasBot) => {
    vi.spyOn(navigator, "platform", "get").mockReturnValue(platform);
    installFakeBackend();
    vi.spyOn(botsApi, "list").mockResolvedValue(
      hasBot ? [{ id: "s1", profile: { ...newProfile(), name: "Cedar" } }] : [],
    );
    render(<App />);
    fireEvent.click(await screen.findByRole("button", { name: "Bots" }));
    if (hasBot)
      await screen.findByRole("button", { name: "Conversation details" });
    else await screen.findByRole("button", { name: "Create a bot" });
    fireEvent.click(screen.getByRole("button", { name: "Manage MCP servers" }));
    expect(
      (await screen.findByRole("tab", { name: "MCP" })).getAttribute(
        "aria-selected",
      ),
    ).toBe("true");
  },
);

it("teaches a procedure from the bot composer and appends it to the current draft without starting work", async () => {
  const fake = installFakeBackend();
  const initial = {
    ...newProfile(),
    name: "Studio editor",
    instructions: "Check the facts.",
  };
  vi.spyOn(botsApi, "list").mockResolvedValue([{ id: "s1", profile: initial }]);
  const save = vi
    .spyOn(botsApi, "save")
    .mockImplementation(async (id, profile) => ({
      id,
      bots: [{ id, profile }],
    }));
  render(<App />);
  fireEvent.click(await screen.findByRole("button", { name: "Bots" }));
  const prompt = await screen.findByPlaceholderText("Message Studio editor…");
  fireEvent.change(prompt, { target: { value: "Keep my notes." } });
  const options = screen.getByLabelText(/More task options/);
  fireEvent.click(options);
  fireEvent.click(screen.getByRole("button", { name: "Teach a task" }));
  const dialog = within(
    await screen.findByRole("dialog", { name: "Teach a task" }),
  );
  fireEvent.change(dialog.getByLabelText("Task name"), {
    target: { value: "Check facts" },
  });
  fireEvent.change(dialog.getByLabelText("Steps to remember"), {
    target: { value: "Read the sources." },
  });
  fireEvent.click(dialog.getByRole("button", { name: "Save procedure" }));
  await waitFor(() =>
    expect(screen.queryByRole("dialog", { name: "Teach a task" })).toBeNull(),
  );
  expect(save).toHaveBeenCalledWith(
    "s1",
    {
      ...initial,
      procedures: [{ name: "Check facts", steps: "Read the sources." }],
    },
    initial,
  );
  fireEvent.click(screen.getByRole("button", { name: "Conversation details" }));
  fireEvent.click(
    screen.getByRole("button", { name: "Add Check facts to draft" }),
  );
  expect(prompt).toHaveProperty(
    "value",
    "Keep my notes.\n\nFollow this procedure: Check facts\n\nRead the sources.",
  );
  expect(fake.state.jobs).toHaveLength(0);
});

const roomNote: RoomMessage = {
  id: 42,
  ts: 1000,
  sender: "user",
  message: "Inspect the release.\nReport findings.",
  recipients: [
    { id: "s1", name: "Cedar" },
    { id: "s2", name: "Juniper" },
  ],
};

async function openRoomHistory() {
  const fake = installFakeBackend({ conversations: ["Juniper"] });
  vi.spyOn(botsApi, "list").mockResolvedValue([
    { id: "s1", profile: { ...newProfile(), name: "Cedar" } },
    { id: "s2", profile: { ...newProfile(), name: "Juniper" } },
  ]);
  vi.spyOn(botRoomApi, "history").mockResolvedValue({
    messages: [roomNote],
    has_older: false,
  });
  render(<App />);
  fireEvent.click(await screen.findByRole("button", { name: "Bots" }));
  const source = await screen.findByPlaceholderText("Message Cedar…");
  fireEvent.change(source, { target: { value: "Keep my Cedar draft" } });
  fireEvent.click(screen.getByRole("button", { name: "Project room" }));
  const room = within(
    await screen.findByRole("dialog", { name: "Project room" }),
  );
  fireEvent.click(await room.findByText("Follow up in a bot’s draft"));
  return { fake, room, source };
}

it("prepares the attributed room note in its original recipient's restored draft, preserving the source and requiring Send", async () => {
  localStorage.setItem("shadow:draft:s2", "Existing Juniper draft");
  const { fake, room } = await openRoomHistory();
  fireEvent.click(room.getByRole("button", { name: "Open Juniper’s draft" }));
  await waitFor(() =>
    expect(screen.queryByRole("dialog", { name: "Project room" })).toBeNull(),
  );
  const prompt = screen.getByPlaceholderText("Message Juniper…");
  const expected =
    "Existing Juniper draft\n\nFollow up on my project room note #42:\n\n> Inspect the release.\n> Report findings.";
  expect(prompt).toHaveProperty("value", expected);
  expect(document.activeElement).toBe(prompt);
  expect(fake.state.activeSession).toBe("s2");
  expect(fake.state.jobs).toHaveLength(0);
  fireEvent.click(screen.getByRole("button", { name: "Cedar" }));
  expect(await screen.findByPlaceholderText("Message Cedar…")).toHaveProperty(
    "value",
    "Keep my Cedar draft",
  );
  expect(localStorage.getItem("shadow:draft:s2")).toBe(expected);
});

it("keeps the room and both drafts intact when a recipient's project changes", async () => {
  localStorage.setItem("shadow:draft:s2", "Original target draft");
  const { fake, room, source } = await openRoomHistory();
  const recipient = await api.session("s2");
  vi.spyOn(api, "session").mockResolvedValueOnce({
    ...recipient,
    workspace: "/other-project",
  });
  const activate = vi.spyOn(api, "activateSession");
  fireEvent.click(room.getByRole("button", { name: "Open Juniper’s draft" }));
  expect((await room.findByRole("alert")).textContent).toContain(
    "The room or conversation changed",
  );
  expect(activate).not.toHaveBeenCalled();
  expect(source).toHaveProperty("value", "Keep my Cedar draft");
  expect(localStorage.getItem("shadow:draft:s2")).toBe("Original target draft");
  expect(fake.state.jobs).toHaveLength(0);
});

it("appends to the selected bot's live draft without reactivating the session", async () => {
  const { fake, room } = await openRoomHistory();
  const activate = vi.spyOn(api, "activateSession");
  fireEvent.click(room.getByRole("button", { name: "Open Cedar’s draft" }));
  await waitFor(() =>
    expect(screen.queryByRole("dialog", { name: "Project room" })).toBeNull(),
  );
  expect(screen.getByPlaceholderText("Message Cedar…")).toHaveProperty(
    "value",
    "Keep my Cedar draft\n\nFollow up on my project room note #42:\n\n> Inspect the release.\n> Report findings.",
  );
  expect(activate).not.toHaveBeenCalled();
  expect(fake.state.jobs).toHaveLength(0);
});

it("preserves unsaved text in the current composer when draft storage is unavailable", async () => {
  const { fake, room, source } = await openRoomHistory();
  localStorage.removeItem("shadow:draft:s1");
  const store = localStorage;
  vi.stubGlobal("localStorage", {
    getItem: (key: string) => store.getItem(key),
    removeItem: (key: string) => store.removeItem(key),
    setItem() {
      throw new Error("Storage is full");
    },
  });
  const activate = vi.spyOn(api, "activateSession");
  fireEvent.click(room.getByRole("button", { name: "Open Juniper’s draft" }));
  expect((await room.findByRole("alert")).textContent).toContain(
    "Your current draft could not be saved",
  );
  expect(activate).not.toHaveBeenCalled();
  expect(source).toHaveProperty("value", "Keep my Cedar draft");
  expect(fake.state.jobs).toHaveLength(0);
});

it("keeps both drafts intact when a recipient disappears during activation", async () => {
  localStorage.setItem("shadow:draft:s2", "Original target draft");
  const { fake, room, source } = await openRoomHistory();
  vi.spyOn(api, "activateSession").mockRejectedValueOnce(
    new Error("Conversation was deleted"),
  );
  fireEvent.click(room.getByRole("button", { name: "Open Juniper’s draft" }));
  expect((await room.findByRole("alert")).textContent).toContain(
    "The room or conversation changed",
  );
  expect(source).toHaveProperty("value", "Keep my Cedar draft");
  expect(localStorage.getItem("shadow:draft:s2")).toBe("Original target draft");
  expect(fake.state.jobs).toHaveLength(0);
});
