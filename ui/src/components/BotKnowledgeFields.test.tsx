import {
  act,
  cleanup,
  fireEvent,
  render,
  screen,
  waitFor,
} from "@testing-library/react";
import { afterEach, describe, expect, it, vi } from "vitest";
import { botsApi } from "../lib/bots";
import { BotKnowledgeFields } from "./BotKnowledgeFields";

afterEach(() => {
  cleanup();
  vi.restoreAllMocks();
});

describe("bot knowledge paths", () => {
  it("preserves the new line while typing and removes cleared references", () => {
    const change = vi.fn();
    render(<BotKnowledgeFields files={["docs/brand.md"]} onChange={change} />);
    const field = screen.getByRole("textbox", {
      name: "Knowledge files",
    }) as HTMLTextAreaElement;
    fireEvent.change(field, { target: { value: "docs/brand.md\n" } });
    expect(field.value).toBe("docs/brand.md\n");
    expect(change).toHaveBeenLastCalledWith(["docs/brand.md"]);
    fireEvent.change(field, {
      target: { value: "docs/brand.md\nnotes/Meeting notes.md" },
    });
    expect(change).toHaveBeenLastCalledWith([
      "docs/brand.md",
      "notes/Meeting notes.md",
    ]);
    fireEvent.change(field, { target: { value: "" } });
    expect(change).toHaveBeenLastCalledWith([]);
  });

  it("blocks duplicate, excess or byte-heavy paths and recovers on correction", () => {
    render(<BotKnowledgeFields files={[]} onChange={() => {}} />);
    const field = screen.getByRole("textbox", {
      name: "Knowledge files",
    }) as HTMLTextAreaElement;
    for (const value of [
      "one\none",
      Array.from({ length: 17 }, (_, i) => "doc" + i).join("\n"),
      "é".repeat(1025),
    ]) {
      fireEvent.change(field, { target: { value } });
      expect(field.validity.valid).toBe(false);
      expect(screen.getByRole("alert").textContent).toBeTruthy();
    }
    fireEvent.change(field, { target: { value: "docs/handbook.md" } });
    expect(field.validity.valid).toBe(true);
    expect(screen.queryByRole("alert")).toBeNull();
  });

  it("offers filename matches, keeps existing paths and returns to search on selection", async () => {
    const change = vi.fn();
    const match = vi.spyOn(botsApi, "knowledgeMatches").mockResolvedValue({
      items: [
        { path: "docs/brief.md", kind: "file" },
        { path: "brief-old.md", kind: "file" },
      ],
      truncated: false,
    });
    render(<BotKnowledgeFields files={["brief-old.md"]} onChange={change} />);
    const search = screen.getByRole("searchbox", {
      name: "Find project files",
    });
    expect(match).not.toHaveBeenCalled();
    fireEvent.change(search, { target: { value: "brief" } });
    expect(screen.getByRole("status").textContent).toContain("Searching");
    const path = await screen.findByRole("button", {
      name: "Add docs/brief.md",
    });
    expect(match).toHaveBeenCalledWith("brief");
    expect(
      screen
        .getByRole("button", { name: "brief-old.md already selected" })
        .hasAttribute("disabled"),
    ).toBe(true);
    fireEvent.click(path);
    expect(change).toHaveBeenLastCalledWith(["brief-old.md", "docs/brief.md"]);
    expect(document.activeElement).toBe(search);
    expect(screen.queryByRole("list")).toBeNull();
  });

  it("keeps manual entry after a search error, allows retry, and ignores obsolete results", async () => {
    let finishFirst!: (reply: {
      items: { path: string; kind: "file" }[];
      truncated: boolean;
    }) => void;
    const match = vi
      .spyOn(botsApi, "knowledgeMatches")
      .mockImplementationOnce(
        () =>
          new Promise((resolve) => {
            finishFirst = resolve;
          }),
      )
      .mockRejectedValueOnce(new Error("Index unavailable"))
      .mockResolvedValueOnce({ items: [], truncated: true });
    render(<BotKnowledgeFields files={[]} onChange={() => {}} />);
    const search = screen.getByRole("searchbox", {
      name: "Find project files",
    });
    fireEvent.change(search, { target: { value: "first" } });
    await waitFor(() => expect(match).toHaveBeenCalledTimes(1));
    fireEvent.change(search, { target: { value: "second" } });
    expect((await screen.findByRole("alert")).textContent).toContain(
      "Index unavailable",
    );
    await act(async () => {
      finishFirst({
        items: [{ path: "old.md", kind: "file" }],
        truncated: false,
      });
    });
    expect(screen.queryByRole("button", { name: "Add old.md" })).toBeNull();
    fireEvent.click(screen.getByRole("button", { name: "Retry search" }));
    expect(await screen.findByText("No matching project files.")).toBeTruthy();
    expect(
      screen.getByText("Search covered part of this project.", {
        exact: false,
      }),
    ).toBeTruthy();
    expect(
      screen.getByRole("textbox", { name: "Knowledge files" }),
    ).toBeTruthy();
  });
});
