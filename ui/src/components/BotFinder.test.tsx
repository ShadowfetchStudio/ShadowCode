import {
  cleanup,
  fireEvent,
  render,
  screen,
  within,
} from "@testing-library/react";
import { afterEach, expect, it, vi } from "vitest";
import { newProfile } from "../lib/bots";
import { BotFinder } from "./BotFinder";

const bots = Array.from({ length: 48 }, (_, i) => ({
  id: String(i),
  profile: {
    ...newProfile(),
    name: i === 43 ? "Juniper" : "Teammate " + i,
    label: i === 43 ? "Release engineer" : "",
    section: i === 43 ? "Quality" : "",
    hidden: i === 43,
  },
}));
afterEach(cleanup);

it("searches every page and returns a hidden bot by job and section", () => {
  const open = vi.fn();
  render(
    <BotFinder bots={bots} locked={false} onOpen={open} onClose={vi.fn()} />,
  );
  const list = within(screen.getByRole("list", { name: "Matching bots" }));
  expect(list.queryByRole("button", { name: /Juniper/ })).toBeNull();
  fireEvent.click(list.getByRole("button", { name: "Show more bots" }));
  expect(list.getByRole("button", { name: /Juniper/ }).textContent).toContain(
    "Hidden",
  );
  const input = screen.getByRole("searchbox", { name: "Search bots" });
  fireEvent.change(input, { target: { value: " QuALity  RELease " } });
  expect(list.getAllByRole("button")).toHaveLength(1);
  fireEvent.keyDown(input, { key: "ArrowDown" });
  const result = list.getByRole("button", { name: /Juniper/ });
  expect(document.activeElement).toBe(result);
  fireEvent.keyDown(result, { key: "ArrowUp" });
  expect(document.activeElement).toBe(input);
  fireEvent.keyDown(input, { key: "Enter" });
  expect(open).toHaveBeenCalledWith(bots[43]);
});

it("shows no matches and preserves the session lock for keyboard and mouse", () => {
  const open = vi.fn();
  render(<BotFinder bots={bots} locked onOpen={open} onClose={vi.fn()} />);
  const input = screen.getByRole("searchbox", { name: "Search bots" });
  fireEvent.change(input, { target: { value: "absent bot" } });
  expect(screen.getByRole("status").textContent).toBe("No matching bots");
  fireEvent.keyDown(input, { key: "Enter" });
  fireEvent.change(input, { target: { value: "Juniper" } });
  const match = screen.getByRole("button", { name: /Juniper/ });
  expect(match).toHaveProperty("disabled", true);
  fireEvent.click(match);
  fireEvent.keyDown(input, { key: "Enter" });
  expect(open).not.toHaveBeenCalled();
});
