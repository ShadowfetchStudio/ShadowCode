import {
  act,
  cleanup,
  fireEvent,
  render,
  screen,
  within,
} from "@testing-library/react";
import { afterEach, expect, it, vi } from "vitest";
import {
  BotExchangeDialog,
  BotExchangeLink,
  BotExchangeContext,
} from "./BotExchange";
import { botsApi, newProfile, type BotExchangePage } from "../lib/bots";
import { replay } from "../lib/transcript";

const bot = (id: string, name: string) => ({
  id,
  profile: { ...newProfile(), name },
});
const cedar = bot("cedar", "Cedar"),
  rowan = bot("rowan", "Rowan"),
  june = bot("june", "June");
const message = (id: number, name: string, text: string) => ({
  id,
  ts: 100 + id,
  sender: name,
  sender_id: name.toLowerCase(),
  message: text,
});
afterEach(() => {
  cleanup();
  vi.restoreAllMocks();
});

it("reads both directions in order, pages older messages and retries errors", async () => {
  const exchange = vi
    .spyOn(botsApi, "exchange")
    .mockRejectedValueOnce(new Error("Unavailable"))
    .mockResolvedValueOnce({
      messages: [
        message(8, "Cedar", "Ready"),
        message(10, "Rowan", "Reviewed"),
      ],
      has_older: true,
    })
    .mockResolvedValueOnce({
      messages: [message(2, "Rowan", "Started")],
      has_older: false,
    });
  render(
    <BotExchangeDialog
      bot={cedar}
      peers={[rowan]}
      initialPeer={rowan.id}
      onClose={() => {}}
    />,
  );
  expect((await screen.findByRole("alert")).textContent).toContain(
    "Unavailable",
  );
  fireEvent.click(screen.getByRole("button", { name: "Retry" }));
  const list = await screen.findByRole("list", { name: "Exchanged messages" });
  const items = within(list).getAllByRole("listitem");
  expect(
    items.map((item) => item.querySelector("strong")?.textContent),
  ).toEqual(["Cedar", "Rowan"]);
  expect(items[1].textContent).toContain("Reviewed");
  fireEvent.click(screen.getByRole("button", { name: "Older messages" }));
  await screen.findByText("Started");
  expect(screen.queryByText("Reviewed")).toBeNull();
  expect(exchange).toHaveBeenLastCalledWith("cedar", "rowan", 8);
  expect(screen.getByRole("button", { name: "Newer messages" })).toBeTruthy();
});

it("switches peer without showing a late response from a different exchange", async () => {
  let receipt!: (p: BotExchangePage) => void;
  vi.spyOn(botsApi, "exchange").mockImplementation(async (_, peer) =>
    peer === rowan.id
      ? new Promise((resolve) => (receipt = resolve))
      : { messages: [], has_older: false },
  );
  render(
    <BotExchangeDialog
      bot={cedar}
      peers={[rowan, june]}
      initialPeer={rowan.id}
      onClose={() => {}}
    />,
  );
  fireEvent.change(screen.getByRole("combobox", { name: "Other bot" }), {
    target: { value: june.id },
  });
  await screen.findByText("No messages exchanged yet.");
  await act(async () =>
    receipt({
      messages: [message(1, "Rowan", "Different pair")],
      has_older: false,
    }),
  );
  expect(screen.queryByText("Different pair")).toBeNull();
});

it("links persisted incoming and delivered outgoing handoffs only to existing peers", () => {
  const event = (type: string, payload: Record<string, unknown>) => ({
    type,
    ts: 100,
    payload,
    session_id: "cedar",
    task_id: "t",
  });
  const completion = (success: boolean, recipient: string) =>
    event("tool.completed", {
      tool: "message_bot",
      success,
      output: { delivered: true, recipient },
    });
  const { items } = replay([
    event("bot.message", {
      sender: "Rowan",
      from: "rowan",
      message: "Please review",
    }),
    completion(false, "june"),
    completion(true, "june"),
    completion(true, "removed"),
  ]);
  const peers = items.flatMap((item) =>
    item.kind === "note" && item.exchangePeer ? [item.exchangePeer] : [],
  );
  expect(peers).toEqual(["rowan", "june", "removed"]);
  const open = vi.fn();
  render(
    <BotExchangeContext.Provider value={{ peers: [rowan, june], open }}>
      {peers.map((peer) => (
        <BotExchangeLink key={peer} peerId={peer} />
      ))}
    </BotExchangeContext.Provider>,
  );
  const links = screen.getAllByRole("button", { name: "Open exchange" });
  expect(links).toHaveLength(2);
  fireEvent.click(links[1]);
  expect(open).toHaveBeenCalledWith("june");
});
