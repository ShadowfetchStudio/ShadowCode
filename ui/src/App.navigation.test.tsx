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
