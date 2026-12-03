import { act, cleanup, renderHook } from "@testing-library/react";
import { afterEach, expect, it, vi } from "vitest";
import { api } from "../api";
import { useAttachments } from "./useAttachments";

afterEach(() => {
  cleanup();
  vi.restoreAllMocks();
});

function deferred<T>() {
  let resolve!: (result: T) => void;
  const promise = new Promise<T>((done) => {
    resolve = done;
  });
  return { promise, resolve };
}

function composer() {
  const selection = { current: 1 };
  const toast = vi.fn();
  const hook = renderHook(
    ({ botSession }) =>
      useAttachments({
        botSession,
        selection,
        locked: false,
        vision: true,
        toast,
      }),
    { initialProps: { botSession: "bot-a" } },
  );
  return {
    ...hook,
    toast,
    switchTo(botSession: string) {
      selection.current += 1;
      hook.rerender({ botSession });
    },
  };
}

it("drops a batch when navigation occurs during a file read", async () => {
  const read = deferred<ArrayBuffer>();
  const first = new File(["private"], "a.txt", { type: "text/plain" });
  vi.spyOn(first, "arrayBuffer").mockReturnValue(read.promise);
  const save = vi.spyOn(api, "attach").mockResolvedValue({ path: "a.txt" });
  const hook = composer();
  const pending = hook.result.current.attach([first, first]);
  hook.switchTo("bot-b");
  hook.switchTo("bot-a");
  read.resolve(new TextEncoder().encode("private").buffer);
  await act(() => pending);
  expect(save).not.toHaveBeenCalled();
  expect(hook.result.current.attachments).toEqual([]);
});

it("keeps the new bot's attachments when a previous save finishes", async () => {
  const saved = deferred<{ path: string }>();
  const save = vi
    .spyOn(api, "attach")
    .mockReturnValueOnce(saved.promise)
    .mockResolvedValue({ path: "b/notes.txt", excerpt: "notes" });
  const hook = composer();
  const notes = new File(["notes"], "notes.txt", { type: "text/plain" });
  const pending = hook.result.current.attach([notes, notes]);
  await vi.waitFor(() =>
    expect(save).toHaveBeenCalledWith("notes.txt", "notes", "bot-a"),
  );
  hook.switchTo("bot-b");
  await act(() => hook.result.current.attach([notes]));
  saved.resolve({ path: "a/notes.txt" });
  await act(() => pending);
  expect(save).toHaveBeenCalledTimes(2);
  expect(save).toHaveBeenLastCalledWith("notes.txt", "notes", "bot-b");
  expect(hook.result.current.attachments).toEqual([
    { path: "b/notes.txt", kind: "text", name: "notes.txt", excerpt: "notes" },
  ]);
});

it("discards a saved image before creating a preview in the next bot", async () => {
  const saved = deferred<Awaited<ReturnType<typeof api.attachImage>>>();
  const save = vi.spyOn(api, "attachImage").mockReturnValue(saved.promise);
  const preview = vi
    .spyOn(URL, "createObjectURL")
    .mockReturnValue("blob:preview");
  const hook = composer();
  const image = new File(["a"], "a.png", { type: "image/png" });
  const pending = hook.result.current.attach([image]);
  await vi.waitFor(() =>
    expect(save).toHaveBeenCalledWith("a.png", "YQ==", "bot-a"),
  );
  hook.switchTo("bot-b");
  saved.resolve({
    path: "a/a.png",
    mime: "image/png",
    bytes: 1,
    kind: "image",
  });
  await act(() => pending);
  expect(preview).not.toHaveBeenCalled();
  expect(hook.result.current.attachments).toEqual([]);
});

it("refuses invalid UTF-8 before saving text", async () => {
  const save = vi.spyOn(api, "attach");
  const hook = composer();
  const binary = new File([new Uint8Array([0xff, 0xee])], "binary.txt", {
    type: "text/plain",
  });
  await act(() => hook.result.current.attach([binary]));
  expect(save).not.toHaveBeenCalled();
  expect(hook.toast).toHaveBeenCalledWith(
    expect.stringContaining("UTF-8"),
    "err",
  );
});
