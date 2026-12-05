import {
  act,
  cleanup,
  fireEvent,
  render,
  screen,
} from "@testing-library/react";
import { afterEach, expect, it, vi } from "vitest";
import { BotVoice } from "./BotExtras";
import { voiceApi } from "../lib/voice";

afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
  vi.restoreAllMocks();
});

function setup(hasLocalVoice = true) {
  const voices = [
    {
      voiceURI: "remote",
      name: "Remote",
      lang: "en",
      localService: false,
      default: true,
    },
    ...(hasLocalVoice
      ? [
          {
            voiceURI: "river",
            name: "River",
            lang: "en-US",
            localService: true,
            default: true,
          },
          {
            voiceURI: "mae",
            name: "Mae",
            lang: "en-GB",
            localService: true,
            default: false,
          },
        ]
      : []),
  ];
  const speech = {
    speak: vi.fn(),
    cancel: vi.fn(),
    getVoices: () => voices,
    addEventListener: vi.fn(),
    removeEventListener: vi.fn(),
  };
  vi.stubGlobal("speechSynthesis", speech);
  vi.stubGlobal(
    "SpeechSynthesisUtterance",
    class {
      constructor(public text: string) {}
    },
  );
  const props = {
    reply: null,
    runningReplyId: "reply-1",
    onVoiceActivity: vi.fn(),
    settingsKey: "qa:voice-sample",
    blocked: false,
    onSend: vi.fn(),
    onEnd: vi.fn(),
    onSettings: vi.fn(),
  };
  const view = render(<BotVoice {...props} />);
  return { speech, props, view };
}

it("previews a selected installed voice without sending or reading any conversation", () => {
  const { speech, props, view } = setup();
  expect(screen.queryByRole("option", { name: /Remote/ })).toBeNull();
  fireEvent.change(screen.getByRole("combobox", { name: "Bot voice" }), {
    target: { value: "mae" },
  });
  fireEvent.click(screen.getByRole("button", { name: "Preview voice" }));
  const sample = speech.speak.mock.calls[0][0];
  expect(sample).toMatchObject({
    text: "Hello. This is my voice in ShadowCode.",
    voice: { voiceURI: "mae" },
    lang: "en-GB",
  });
  fireEvent.click(screen.getByRole("button", { name: "Stop voice preview" }));
  sample.onerror();
  expect(screen.queryByRole("alert")).toBeNull();
  expect(screen.getByRole("button", { name: "Preview voice" })).toBeTruthy();
  expect(props.onSend).not.toHaveBeenCalled();
  view.unmount();
  expect(speech.cancel).toHaveBeenCalled();
});

it("communicates unavailability when the system only exposes network voices", () => {
  const { speech } = setup(false);
  expect(screen.queryByRole("button", { name: "Preview voice" })).toBeNull();
  expect(screen.getByText(/need an installed system voice/)).toBeTruthy();
  expect(speech.speak).not.toHaveBeenCalled();
});

it("keeps response audio and voice previews out of an active microphone turn", async () => {
  vi.spyOn(voiceApi, "start").mockResolvedValue({
    ok: true,
    engine: "local",
    device: "test",
  });
  vi.spyOn(voiceApi, "stop").mockResolvedValue({
    text: "Review the changes",
    engine: "local",
    seconds: 1,
    ms: 30,
  });
  const { speech, props, view } = setup();
  fireEvent.click(screen.getByRole("button", { name: "Talk" }));
  const finish = await screen.findByRole("button", { name: "Finish and send" });
  expect(props.onVoiceActivity).toHaveBeenLastCalledWith({
    listening: true,
    speaking: false,
  });
  view.rerender(
    <BotVoice
      {...props}
      reply={{ id: "reply-1", text: "Previous task finished." }}
    />,
  );
  expect(
    screen.getByRole<HTMLButtonElement>("button", { name: "Preview voice" })
      .disabled,
  ).toBe(true);
  expect(speech.speak).not.toHaveBeenCalled();
  fireEvent.click(finish);
  await screen.findByRole("button", { name: "Talk" });
  expect(props.onVoiceActivity).toHaveBeenLastCalledWith({
    listening: false,
    speaking: false,
  });
  expect(props.onSend).toHaveBeenCalledWith("Review the changes");
  expect(speech.speak.mock.calls[0][0].text).toBe("Previous task finished.");
});

it("reports actual playback and ignores late callbacks and hydrated history", () => {
  const { speech, props, view } = setup();
  view.rerender(
    <BotVoice
      {...props}
      runningReplyId={undefined}
      reply={{ id: "history", text: "Old" }}
    />,
  );
  expect(speech.speak).not.toHaveBeenCalled();
  view.rerender(
    <BotVoice {...props} reply={{ id: "reply-1", text: "Live" }} />,
  );
  const first = speech.speak.mock.calls[0][0];
  expect(props.onVoiceActivity).toHaveBeenLastCalledWith({
    listening: false,
    speaking: false,
  });
  act(() => first.onstart());
  expect(props.onVoiceActivity).toHaveBeenLastCalledWith({
    listening: false,
    speaking: true,
  });
  act(() => first.onpause());
  expect(props.onVoiceActivity).toHaveBeenLastCalledWith({
    listening: false,
    speaking: false,
  });
  act(() => first.onresume());
  view.rerender(<BotVoice {...props} runningReplyId="reply-2" reply={null} />);
  view.rerender(
    <BotVoice
      {...props}
      runningReplyId={undefined}
      reply={{ id: "reply-2", text: "Next" }}
    />,
  );
  const second = speech.speak.mock.calls[1][0];
  act(() => {
    second.onstart();
    first.onend();
  });
  expect(props.onVoiceActivity).toHaveBeenLastCalledWith({
    listening: false,
    speaking: true,
  });
  act(() => second.onerror());
  expect(props.onVoiceActivity).toHaveBeenLastCalledWith({
    listening: false,
    speaking: false,
  });
});
