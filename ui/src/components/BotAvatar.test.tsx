import { act, cleanup, fireEvent, render, screen, waitFor } from "@testing-library/react";
import { afterEach, describe, expect, it, vi } from "vitest";
import { BotAvatar } from "./BotAvatar";
import { BotMotionEditor } from "./BotMotionEditor";
import { newProfile, type BotProfile } from "../lib/bots";
import { activeMotionClipCacheSize } from "../lib/botMotionClips";
import * as transport from "../lib/transport";

const SAMPLE_PHOTO = "data:image/jpeg;base64,/9j/4AAQSkZJRgABAQAAAQABAAD/2wBDAAgGBgcGBQgHBwcJCQgKDBQNDAsLDBkSEw8UHRofHh0aHBwgJC4nICIsIxwcKDcpLDAxNDQ0Hyc5PTgyPC4zNDL/wAALCAABAAEBAREA/8QAFAABAAAAAAAAAAAAAAAAAAAACf/EABQQAQAAAAAAAAAAAAAAAAAAAAD/2gAIAQEAAD8AVN//2Q==";

afterEach(() => {
  cleanup();
  vi.restoreAllMocks();
});

describe("BotAvatar animated cues, photo fallback, and clip playback", () => {
  it("renders built-in character with typing keyboard hands and reading book cues", () => {
    const profile: BotProfile = { ...newProfile(), name: "Nova", shape: "sparkle", color: "Blue" };
    const { container, rerender } = render(
      <BotAvatar botId="b1" profile={profile} activity="typing" />,
    );
    expect(container.querySelector(".bot-avatar")?.getAttribute("data-activity")).toBe("typing");
    expect(container.querySelector(".bot-cue-typing")).not.toBeNull();
    expect(container.querySelector(".bot-hand-l")).not.toBeNull();
    expect(container.querySelector(".bot-hand-r")).not.toBeNull();

    rerender(<BotAvatar botId="b1" profile={profile} activity="reading" />);
    expect(container.querySelector(".bot-cue-reading")).not.toBeNull();
    expect(container.querySelector(".bot-book-turn")).not.toBeNull();
  });

  it("preserves cropped photo framing and shows built-in keyboard fallback when no clip is assigned", () => {
    const profile: BotProfile = {
      ...newProfile(),
      name: "PhotoBot",
      avatar_image: SAMPLE_PHOTO,
    };
    const { container } = render(
      <BotAvatar botId="b-photo" profile={profile} activity="typing" />,
    );
    const img = container.querySelector("img.bot-photo-img") as HTMLImageElement | null;
    expect(img).not.toBeNull();
    expect(img?.src).toBe(SAMPLE_PHOTO);
    expect(container.querySelector(".bot-cue-typing")).not.toBeNull();
  });

  it("respects per-bot motion off switch and releases cached clip URLs on unmount", async () => {
    vi.spyOn(transport, "isNative").mockReturnValue(true);
    vi.spyOn(transport, "invoke").mockResolvedValue(new Uint8Array([0, 0, 0, 24]).buffer);
    const createUrl = vi.spyOn(URL, "createObjectURL").mockReturnValue("blob:mock-clip");
    const revokeUrl = vi.spyOn(URL, "revokeObjectURL").mockImplementation(() => undefined);

    const profile: BotProfile = {
      ...newProfile(),
      name: "ClipBot",
      motion: { enabled: true, clips: { typing: "clip_12345678" } },
    };

    const { container, rerender, unmount } = render(
      <BotAvatar botId="b-clip" profile={profile} activity="typing" />,
    );
    await waitFor(() => expect(container.querySelector("video.bot-avatar-video")).not.toBeNull());
    expect(createUrl).toHaveBeenCalledTimes(1);
    expect(activeMotionClipCacheSize()).toBe(1);

    // Turning motion off unmounts the video player and releases the Blob URL.
    rerender(
      <BotAvatar
        botId="b-clip"
        profile={{ ...profile, motion: { enabled: false, clips: { typing: "clip_12345678" } } }}
        activity="typing"
      />,
    );
    expect(container.querySelector("video.bot-avatar-video")).toBeNull();
    expect(container.querySelector(".bot-avatar")?.getAttribute("data-motion")).toBe("off");
    expect(revokeUrl).toHaveBeenCalledWith("blob:mock-clip");
    expect(activeMotionClipCacheSize()).toBe(0);
    unmount();
  });

  it("keeps one full player across switches and none while hidden or reduced", async () => {
    vi.spyOn(transport, "isNative").mockReturnValue(true);
    vi.spyOn(transport, "invoke").mockResolvedValue(new ArrayBuffer(4));
    vi.spyOn(URL, "createObjectURL").mockReturnValue("blob:asset");
    vi.spyOn(URL, "revokeObjectURL").mockImplementation(() => undefined);
    const media = new EventTarget() as MediaQueryList;
    Object.defineProperty(media, "matches", {
      value: false,
      configurable: true,
    });
    vi.spyOn(window, "matchMedia").mockReturnValue(media);
    const profile = {
      ...newProfile(),
      motion: { enabled: true, clips: { typing: "clip_fixture" } },
    };
    const avatars = (selected: string) => (
      <>
        {["a", "b"].map((id) => (
          <BotAvatar
            key={id}
            botId={id}
            profile={profile}
            activity="typing"
            variant="compact"
          />
        ))}
        <BotAvatar botId={selected} profile={profile} activity="typing" />
      </>
    );
    const view = render(avatars("a"));
    for (const id of ["b", "a", "b", "a"]) {
      view.rerender(avatars(id));
      await waitFor(() =>
        expect(view.container.querySelectorAll("video")).toHaveLength(1),
      );
      expect(activeMotionClipCacheSize()).toBe(1);
    }
    const visibility = vi.spyOn(document, "visibilityState", "get");
    visibility.mockReturnValue("hidden");
    fireEvent(document, new Event("visibilitychange"));
    expect(view.container.querySelectorAll("video")).toHaveLength(0);
    visibility.mockReturnValue("visible");
    fireEvent(document, new Event("visibilitychange"));
    await waitFor(() =>
      expect(view.container.querySelectorAll("video")).toHaveLength(1),
    );
    Object.defineProperty(media, "matches", { value: true });
    act(() => {
      media.dispatchEvent(new Event("change"));
    });
    expect(view.container.querySelectorAll("video")).toHaveLength(0);
    expect(view.container.querySelectorAll('[title="Typing"]')).toHaveLength(3);
    expect(activeMotionClipCacheSize()).toBe(0);
  });

  it("BotMotionEditor keeps previous clip on broken import error and supports restore defaults", async () => {
    vi.spyOn(transport, "canPickFiles").mockReturnValue(true);
    vi.spyOn(transport, "isNative").mockReturnValue(true);
    vi.spyOn(transport, "invoke").mockImplementation(async (cmd) => {
      if (cmd === "pick_bot_motion_clip") return "/tmp/broken.mp4";
      if (cmd === "import_bot_motion_clip") {
        throw new Error("Choose an H.264 (AVC) MP4 video loop.");
      }
      return undefined;
    });

    const onChange = vi.fn();
    const onStage = vi.fn();
    const profile: BotProfile = {
      ...newProfile(),
      name: "EditorBot",
      motion: { enabled: true, clips: { typing: "clip_existing01" } },
    };

    render(
      <BotMotionEditor
        botId="b-ed"
        profile={profile}
        onChange={onChange}
        onStageAsset={onStage}
      />,
    );

    fireEvent.click(screen.getByRole("button", { name: "Replace clip…" }));
    expect((await screen.findByRole("alert")).textContent).toContain("H.264");
    // Previous clip is untouched when import fails.
    expect(onChange).not.toHaveBeenCalled();
    expect(onStage).not.toHaveBeenCalled();

    fireEvent.click(screen.getByRole("button", { name: "Restore defaults" }));
    expect(onChange).toHaveBeenCalledWith({ enabled: true, clips: {} });
  });
});
