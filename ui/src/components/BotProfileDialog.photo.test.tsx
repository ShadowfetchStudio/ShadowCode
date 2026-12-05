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
  const image = await avatar.openBotAvatar(png());
  expect(avatar.cropBotAvatar(image, avatar.centeredFrame)).toBe(photo);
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
  avatar.cropBotAvatar(image, { zoom: 2, x: 100, y: 0 });
  expect(draw).toHaveBeenLastCalledWith(image, 6, 0, 2, 2, 0, 0, 160, 160);
  avatar.cropBotAvatar(image, { zoom: 4, x: 0, y: 100 });
  expect(draw).toHaveBeenLastCalledWith(image, 0, 3, 1, 1, 0, 0, 160, 160);
  expect(decode).toHaveBeenCalledOnce();
  expect(encode).toHaveBeenCalledWith("image/jpeg", expect.any(Number));
  expect(release).toHaveBeenCalledWith("blob:avatar");
});

it("rejects oversized dimensions and disguised non-image files before decoding", async () => {
  const huge = pngHeader.slice();
  new DataView(huge.buffer).setUint32(16, 32_000_000);
  await expect(
    avatar.openBotAvatar(new File([huge], "big.png", { type: "image/png" })),
  ).rejects.toThrow("32 megapixels");
  await expect(
    avatar.openBotAvatar(
      new File(["<svg/>"], "bad.jpg", { type: "image/jpeg" }),
    ),
  ).rejects.toThrow("valid PNG or JPEG");
});

it("keeps edits while a photo is being prepared and restores the character when a replacement is removed", async () => {
  const image = document.createElement("img");
  Object.defineProperties(image, {
    naturalWidth: { value: 8 },
    naturalHeight: { value: 4 },
  });
  let resolve!: (value: HTMLImageElement) => void;
  vi.spyOn(avatar, "cropBotAvatar").mockReturnValue(photo);
  vi.spyOn(avatar, "openBotAvatar").mockImplementation(
    () =>
      new Promise<HTMLImageElement>((r) => {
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
  await act(async () => resolve(image));
  expect(document.querySelector("img.bot-photo")?.getAttribute("src")).toBe(
    photo,
  );
  const motionPreview = document.querySelector(".bot-motion-preview-stage");
  expect(motionPreview?.querySelector("img")?.getAttribute("src")).toBe(photo);
  expect(motionPreview?.querySelector(".bot-cue-typing")).toBeTruthy();
  fireEvent.click(submit);
  expect(save).toHaveBeenLastCalledWith({
    ...profile,
    name: "Juniper",
    avatar_image: photo,
  });
  await act(async () => {});
  choose();
  fireEvent.click(screen.getByRole("button", { name: "Remove photo" }));
  await act(async () => resolve(image));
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

it("reframes the decoded original, previews each crop, and retains the saved thumbnail on discard", async () => {
  const image = document.createElement("img");
  Object.defineProperties(image, {
    naturalWidth: { value: 800 },
    naturalHeight: { value: 400 },
  });
  const open = vi.spyOn(avatar, "openBotAvatar").mockResolvedValue(image);
  const crop = vi.spyOn(avatar, "cropBotAvatar").mockReturnValue(photo);
  const save = vi.fn(async () => {});
  render(
    <BotProfileDialog
      editing
      initial={{ ...newProfile(), name: "Cedar", avatar_image: photo }}
      onSave={save}
      onClose={vi.fn()}
    />,
  );
  fireEvent.click(screen.getByRole("button", { name: "Adjust framing" }));
  const zoom = await screen.findByRole("slider", { name: "Zoom" });
  const x = screen.getByRole("slider", { name: "Horizontal position" });
  const y = screen.getByRole("slider", { name: "Vertical position" });
  expect(open).toHaveBeenCalledWith(photo);
  expect(crop).not.toHaveBeenCalled();
  expect(y).toHaveProperty("disabled", true);
  fireEvent.change(zoom, { target: { value: "200" } });
  expect(y).toHaveProperty("disabled", false);
  fireEvent.change(x, { target: { value: "25" } });
  fireEvent.change(y, { target: { value: "80" } });
  expect(crop).toHaveBeenLastCalledWith(image, { zoom: 2, x: 25, y: 80 });
  expect(
    screen
      .getByRole("img", { name: "Current avatar crop" })
      .getAttribute("src"),
  ).toBe(photo);
  expect(zoom.getAttribute("aria-valuetext")).toBe("200%");
  fireEvent.click(screen.getByRole("button", { name: "Reset crop" }));
  expect(zoom).toHaveProperty("value", "100");
  expect(x).toHaveProperty("value", "50");
  expect(y).toHaveProperty("value", "50");
  fireEvent.change(zoom, { target: { value: "300" } });
  expect(open).toHaveBeenCalledOnce();
  fireEvent.click(screen.getByRole("button", { name: "Discard crop" }));
  expect(screen.queryByRole("group", { name: "Photo framing" })).toBeNull();
  expect(save).not.toHaveBeenCalled();
  fireEvent.click(screen.getByRole("button", { name: "Save" }));
  expect(save).toHaveBeenCalledWith(
    expect.objectContaining({ avatar_image: photo }),
  );
  await act(async () => {});
});
