import {
  act,
  cleanup,
  fireEvent,
  render,
  screen,
} from "@testing-library/react";
import { afterEach, expect, it, vi } from "vitest";
import * as avatar from "../lib/botAvatar";
import { newProfile } from "../lib/bots";
import { BotProfileDialog } from "./BotProfileDialog";

const photo =
  "data:image/jpeg;base64,/9j/4AAQSkZJRgABAQAAAQABAAD/2wBDAAgGBgcGBQgHBwcJCQgKDBQNDAsLDBkSEw8UHRofHh0aHBwgJC4nICIsIxwcKDcpLDAxNDQ0Hyc5PTgyPC4zNDL/2wBDAQkJCQwLDBgNDRgyIRwhMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjL/wAARCAABAAEDASIAAhEBAxEB/8QAFQABAQAAAAAAAAAAAAAAAAAAAAX/xAAUEAEAAAAAAAAAAAAAAAAAAAAA/8QAFAEBAAAAAAAAAAAAAAAAAAAABv/EABQRAQAAAAAAAAAAAAAAAAAAAAD/2gAMAwEAAhEDEQA/AJoBKPP/2Q==";
const pngHeader = Uint8Array.of(
  137,
  80,
  78,
  71,
  13,
  10,
  26,
  10,
  0,
  0,
  0,
  13,
  73,
  72,
  68,
  82,
  0,
  0,
  0,
  8,
  0,
  0,
  0,
  4,
);
const png = () => new File([pngHeader], "portrait.png", { type: "image/png" });

afterEach(() => {
  cleanup();
  vi.restoreAllMocks();
  vi.unstubAllGlobals();
});

it("crops the center of a rectangular upload and persists only its canvas JPEG", async () => {
  const decode = vi.fn().mockResolvedValue(undefined);
  vi.stubGlobal(
    "Image",
    class {
      naturalWidth = 8;
      naturalHeight = 4;
      decode = decode;
    },
  );
  vi.spyOn(URL, "createObjectURL").mockReturnValue("blob:avatar");
  const release = vi.spyOn(URL, "revokeObjectURL").mockImplementation(() => {});
  const draw = vi.fn();
  const context = {
    drawImage: draw,
    fillRect: vi.fn(),
  } as unknown as CanvasRenderingContext2D;
  vi.spyOn(HTMLCanvasElement.prototype, "getContext").mockReturnValue(context);
  const encode = vi
    .spyOn(HTMLCanvasElement.prototype, "toDataURL")
    .mockReturnValue(photo);
  expect(await avatar.prepareBotAvatar(png())).toBe(photo);
  expect(decode).toHaveBeenCalledOnce();
  expect(draw).toHaveBeenCalledWith(
    expect.anything(),
    2,
    0,
    4,
    4,
    0,
    0,
    160,
    160,
  );
  expect(encode).toHaveBeenCalledWith("image/jpeg", expect.any(Number));
  expect(release).toHaveBeenCalledWith("blob:avatar");
});

it("rejects oversized dimensions and disguised non-image files before decoding", async () => {
  const huge = pngHeader.slice();
  new DataView(huge.buffer).setUint32(16, 32_000_000);
  await expect(
    avatar.prepareBotAvatar(new File([huge], "big.png", { type: "image/png" })),
  ).rejects.toThrow("32 megapixels");
  await expect(
    avatar.prepareBotAvatar(
      new File(["<svg/>"], "bad.jpg", { type: "image/jpeg" }),
    ),
  ).rejects.toThrow("valid PNG or JPEG");
});

it("keeps edits while a photo is being prepared and restores the character when a replacement is removed", async () => {
  let resolve!: (value: string) => void;
  vi.spyOn(avatar, "prepareBotAvatar").mockImplementation(
    () =>
      new Promise<string>((r) => {
        resolve = r;
      }),
  );
  const save = vi.fn().mockResolvedValue(undefined);
  const profile = { ...newProfile(), name: "Cedar" };
  render(
    <BotProfileDialog
      editing
      initial={profile}
      onClose={vi.fn()}
      onSave={save}
    />,
  );
  const choose = () =>
    fireEvent.change(screen.getByLabelText("Avatar image file"), {
      target: { files: [png()] },
    });
  choose();
  const submit = screen.getByRole("button", { name: "Save" });
  expect(submit).toHaveProperty("disabled", true);
  fireEvent.change(screen.getByRole("textbox", { name: "Bot name" }), {
    target: { value: "Juniper" },
  });
  await act(async () => resolve(photo));
  expect(document.querySelector("img.bot-photo")?.getAttribute("src")).toBe(
    photo,
  );
  fireEvent.click(submit);
  expect(save).toHaveBeenLastCalledWith({
    ...profile,
    name: "Juniper",
    avatar_image: photo,
  });
  await act(async () => {});
  choose();
  fireEvent.click(screen.getByRole("button", { name: "Remove photo" }));
  await act(async () => resolve(photo));
  expect(document.querySelector("img.bot-photo")).toBeNull();
  expect(screen.getByRole("group", { name: "Character shape" })).toBeTruthy();
  fireEvent.click(submit);
  expect(save).toHaveBeenLastCalledWith({
    ...profile,
    name: "Juniper",
    avatar_image: undefined,
  });
  await act(async () => {});
});
