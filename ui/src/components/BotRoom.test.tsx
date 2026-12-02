import {
  act,
  cleanup,
  fireEvent,
  render,
  screen,
  waitFor,
} from "@testing-library/react";
import { afterEach, beforeEach, expect, it, vi } from "vitest";
import { botRoomApi, type RoomMessage } from "../lib/botRoom";
import { newProfile } from "../lib/bots";
import { BotRoom } from "./BotRoom";

const bots = ["Cedar", "Juniper", "Spruce"].map((name, i) => ({
  id: String(i + 1),
  profile: { ...newProfile(), name },
}));
const saved: RoomMessage = {
  id: 17,
  ts: 1,
  sender: "user",
  message: "Release notes ready.",
  recipients: [
    { id: "1", name: "Cedar" },
    { id: "2", name: "Juniper" },
  ],
};
const props = { workspace: "/project", bots, activeId: "1", onClose: vi.fn() };
beforeEach(() => {
  localStorage.clear();
  vi.spyOn(botRoomApi, "history").mockResolvedValue({
    messages: [],
    has_older: false,
  });
});
afterEach(() => {
  cleanup();
  vi.restoreAllMocks();
});
it("posts reviewed user text only to selected bots and reuses the request id after a lost reply", async () => {
  const post = vi
    .spyOn(botRoomApi, "post")
    .mockRejectedValueOnce(new Error("Connection lost"))
    .mockResolvedValue({ message: saved });
  const result = render(
    <BotRoom {...props} lastReply="Release notes ready." />,
  );
  fireEvent.click(
    screen.getByRole("button", { name: "Copy last reply into note" }),
  );
  expect(post).not.toHaveBeenCalled();
  expect(screen.getByRole("button", { name: "Post note" })).toHaveProperty(
    "disabled",
    true,
  );
  fireEvent.click(screen.getByLabelText("Juniper"));
  fireEvent.click(screen.getByRole("button", { name: "Post note" }));
  expect((await screen.findByRole("alert")).textContent).toMatch(
    /Connection lost/,
  );
  const first = post.mock.calls[0][1];
  expect(first).toMatchObject({
    recipient_ids: ["1", "2"],
    message: saved.message,
  });
  expect(first.request_id).toMatch(/^[a-f0-9-]{36}$/);
  result.unmount();
  render(<BotRoom {...props} />);
  expect(screen.getByLabelText("Note")).toHaveProperty("value", saved.message);
  vi.mocked(botRoomApi.history).mockResolvedValue({
    messages: [saved],
    has_older: false,
  });
  fireEvent.click(screen.getByRole("button", { name: "Post note" }));
  expect(await screen.findByText("Posted for 2 bots.")).toBeTruthy();
  expect(post.mock.calls[1][1]).toEqual(first);
  expect(await screen.findByText("To Cedar, Juniper")).toBeTruthy();
  expect(screen.getByLabelText("Note")).toHaveProperty("value", "");
});
it("bounds recipient search and byte length and keeps drafts scoped by project", async () => {
  const many = Array.from({ length: 180 }, (_, i) => ({
    id: String(i + 1),
    profile: { ...newProfile(), name: `Tester ${i + 1}` },
  }));
  const view = render(<BotRoom {...props} bots={many} />);
  await screen.findByText("No notes in this room yet.");
  expect(screen.getAllByRole("checkbox")).toHaveLength(24);
  fireEvent.change(screen.getByLabelText("Filter recipients"), {
    target: { value: "Tester 180" },
  });
  fireEvent.click(screen.getByLabelText("Tester 180"));
  fireEvent.change(screen.getByLabelText("Note"), {
    target: { value: "🍃".repeat(501) },
  });
  expect(screen.getByRole("button", { name: "Post note" })).toHaveProperty(
    "disabled",
    true,
  );
  fireEvent.change(screen.getByLabelText("Note"), {
    target: { value: "🍃".repeat(500) },
  });
  expect(screen.getByRole("button", { name: "Post note" })).toHaveProperty(
    "disabled",
    false,
  );
  view.unmount();
  render(<BotRoom {...props} workspace="/other-project" />);
  expect(screen.getByLabelText("Note")).toHaveProperty("value", "");
});
it("paginates room history and allows recovery if an earlier page fails", async () => {
  const history = vi.mocked(botRoomApi.history);
  history
    .mockResolvedValueOnce({ messages: [saved], has_older: true })
    .mockRejectedValueOnce(new Error("History unavailable"))
    .mockResolvedValue({
      messages: [{ ...saved, id: 3, message: "Old note" }],
      has_older: false,
    });
  render(<BotRoom {...props} />);
  fireEvent.click(await screen.findByRole("button", { name: "Older notes" }));
  expect((await screen.findByRole("alert")).textContent).toMatch(
    /History unavailable/,
  );
  expect(history).toHaveBeenCalledWith("/project", 17);
  fireEvent.click(screen.getByRole("button", { name: "Refresh" }));
  expect(await screen.findByText("Old note")).toBeTruthy();
  fireEvent.click(screen.getByRole("button", { name: "Newer notes" }));
  await waitFor(() =>
    expect(history).toHaveBeenLastCalledWith("/project", undefined),
  );
});
it("blocks a duplicate post while the first request is pending", async () => {
  let resolve!: (r: { message: RoomMessage }) => void;
  const post = vi.spyOn(botRoomApi, "post").mockReturnValue(
    new Promise((r) => {
      resolve = r;
    }),
  );
  render(<BotRoom {...props} />);
  fireEvent.click(screen.getByLabelText("Juniper"));
  fireEvent.change(screen.getByLabelText("Note"), {
    target: { value: saved.message },
  });
  const form = screen
    .getByRole("button", { name: "Post note" })
    .closest("form")!;
  fireEvent.submit(form);
  fireEvent.submit(form);
  expect(post).toHaveBeenCalledOnce();
  await act(async () => resolve({ message: saved }));
});
