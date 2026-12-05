import { useEffect, useRef, useState } from "react";
import { readStore, writeStore } from "../lib/storage";
import { voiceApi } from "../lib/voice";
import { Dialog } from "./Dialog";
import { colors, newProfile, shapes, type BotProfile } from "../lib/bots";
import { isBotAvatarImage, MAX_AVATAR_CHARS } from "../lib/botAvatar";

const MAX_TEMPLATE_TEXT = 16_000;
const MAX_TEMPLATE_CHARS = MAX_TEMPLATE_TEXT + MAX_AVATAR_CHARS;

export function BotTemplate({
  profile,
  onImport,
  onClose,
}: {
  profile?: BotProfile;
  onImport: (p: BotProfile) => void;
  onClose: () => void;
}) {
  const invalidAvatar =
    profile?.avatar_image !== undefined &&
    !isBotAvatarImage(profile.avatar_image);
  const [text, setText] = useState(() =>
    profile && !invalidAvatar
      ? JSON.stringify(
          {
            format: "shadowcode-bot/1",
            name: profile.name,
            label: profile.label,
            instructions: profile.instructions,
            shape: profile.shape,
            color: profile.color,
            avatar_image: profile.avatar_image,
            ...(profile.motion?.enabled === false && {
              motion: { enabled: false },
            }),
          },
          null,
          2,
        )
      : "",
  );
  const [message, setMessage] = useState("");
  const exportError = invalidAvatar
    ? "Replace or remove this bot's invalid photo before sharing."
    : profile &&
        text.length - (profile.avatar_image?.length ?? 0) > MAX_TEMPLATE_TEXT
      ? "This profile is too large to share as a template."
      : "";
  function importBot() {
    try {
      if (text.length > MAX_TEMPLATE_CHARS)
        throw Error("The template is too large.");
      const b = JSON.parse(text);
      if (
        b?.format !== "shadowcode-bot/1" ||
        typeof b.name !== "string" ||
        !b.name.trim() ||
        [...b.name].length > 80 ||
        !shapes.includes(b.shape) ||
        typeof b.color !== "string" ||
        !Object.hasOwn(colors, b.color) ||
        typeof b.instructions !== "string" ||
        new TextEncoder().encode(b.instructions).length > 8000 ||
        typeof b.label !== "string" ||
        [...b.label].length > 120
      )
        throw Error("Paste a ShadowCode bot template.");
      if (b.avatar_image !== undefined && !isBotAvatarImage(b.avatar_image))
        throw Error("The template contains an invalid bot photo.");
      if (text.length - (b.avatar_image?.length ?? 0) > MAX_TEMPLATE_TEXT)
        throw Error("The template is too large.");
      onImport({
        ...newProfile(),
        name: b.name,
        label: b.label,
        instructions: b.instructions,
        shape: b.shape,
        color: b.color,
        ...(b.avatar_image !== undefined && { avatar_image: b.avatar_image }),
        ...(typeof b.motion?.enabled === "boolean" && {
          motion: { enabled: b.motion.enabled },
        }),
      });
    } catch (e) {
      setMessage(String(e));
    }
  }
  return (
    <Dialog
      label={profile ? "Share bot template" : "Import bot template"}
      onClose={onClose}
      className="modal bot-dialog"
    >
      <h2>{profile ? "Share bot template" : "Import bot template"}</h2>
      <p className="hint">
        {profile
          ? "The template includes the name, avatar, label and standing instructions."
          : "Paste a template to review the bot before creating it."}
      </p>
      <textarea
        rows={9}
        aria-label="Bot template"
        maxLength={MAX_TEMPLATE_CHARS}
        readOnly={!!profile}
        value={text}
        onChange={(e) => setText(e.target.value)}
      />
      <footer>
        <button className="ghost" onClick={onClose}>
          Close
        </button>
        {profile ? (
          <button
            className="primary"
            disabled={!!exportError}
            onClick={async () => {
              try {
                await navigator.clipboard.writeText(text);
                setMessage("Copied");
              } catch {
                setMessage("Select the template text and copy it.");
              }
            }}
          >
            Copy template
          </button>
        ) : (
          <button
            className="primary"
            disabled={!text.trim()}
            onClick={importBot}
          >
            Review bot
          </button>
        )}
      </footer>
      {exportError ? (
        <p role="alert" className="error">
          {exportError}
        </p>
      ) : (
        message && <p role="status">{message}</p>
      )}
    </Dialog>
  );
}

export function BotVoice({
  reply,
  runningReplyId,
  settingsKey,
  onSettings,
  onSend,
  blocked,
  onEnd,
  onVoiceActivity,
}: {
  runningReplyId?: string;
  reply: { id: string; text: string } | null;
  settingsKey: string;
  onSend: (text: string) => Promise<void>;
  blocked: boolean;
  onEnd: () => void;
  onSettings: () => void;
  onVoiceActivity?: (voice: { listening: boolean; speaking: boolean }) => void;
}) {
  const [enabled, setEnabled] = useState(true);
  const [phase, setPhase] = useState<
    "idle" | "starting" | "recording" | "sending"
  >("idle");
  const [speakingReply, setSpeakingReply] = useState(false);
  const [error, setError] = useState("");
  const owner = useRef(true);
  const recording = useRef(false);
  const sending = useRef(false);
  const replyUtterance = useRef<SpeechSynthesisUtterance | null>(null);
  const currentSend = useRef(onSend);
  currentSend.current = onSend;
  const reportVoice = useRef(onVoiceActivity);
  reportVoice.current = onVoiceActivity;
  useEffect(() => {
    reportVoice.current?.({
      listening: phase === "recording",
      speaking: speakingReply,
    });
  }, [phase, speakingReply]);
  useEffect(() => {
    owner.current = true;
    return () => {
      owner.current = false;
      replyUtterance.current = null;
      reportVoice.current?.({ listening: false, speaking: false });
      if (recording.current) void voiceApi.cancel().catch(() => undefined);
    };
  }, []);
  async function talk() {
    if (sending.current) return;
    sending.current = true;
    setError("");
    try {
      if (recording.current) {
        setPhase("sending");
        const result = await voiceApi.stop();
        recording.current = false;
        if (!owner.current) return;
        if (result.text?.trim()) await currentSend.current(result.text);
        else setError(result.message || "No speech detected.");
        setPhase("idle");
      } else {
        replyUtterance.current = null;
        setSpeakingReply(false);
        synth?.cancel();
        setPhase("starting");
        await voiceApi.start();
        if (!owner.current) {
          await voiceApi.cancel();
          return;
        }
        recording.current = true;
        setPhase("recording");
      }
    } catch (e) {
      if (owner.current) {
        setError(String(e));
        setPhase("idle");
      }
      if (recording.current) await voiceApi.cancel().catch(() => undefined);
      recording.current = false;
    } finally {
      sending.current = false;
    }
  }
  const synth = window.speechSynthesis;
  const [voices, setVoices] = useState<SpeechSynthesisVoice[]>([]);
  const [voice, setVoice] = useState(() => readStore(settingsKey) || "");
  const selectedVoice =
    voices.find((v) => v.voiceURI === voice) ||
    voices.find((v) => v.default) ||
    voices[0];
  const [previewing, setPreviewing] = useState(false);
  const preview = useRef<SpeechSynthesisUtterance | null>(null);
  const observedRun = useRef(runningReplyId);
  useEffect(() => {
    if (runningReplyId) observedRun.current = runningReplyId;
  }, [runningReplyId]);
  const [last, setLast] = useState(reply?.id || "");
  useEffect(() => {
    if (!synth) return;
    const load = () =>
      setVoices(synth.getVoices().filter((v) => v.localService));
    load();
    synth.addEventListener("voiceschanged", load);
    return () => {
      synth.removeEventListener("voiceschanged", load);
      preview.current = null;
      synth.cancel();
    };
  }, [synth]);
  function stopPreview() {
    if (!preview.current) return;
    preview.current = null;
    setPreviewing(false);
    synth.cancel();
  }
  function playPreview() {
    if (preview.current) {
      stopPreview();
      return;
    }
    if (!selectedVoice || phase !== "idle") return;
    const sample = new SpeechSynthesisUtterance(
      "Hello. This is my voice in ShadowCode.",
    );
    sample.voice = selectedVoice;
    sample.lang = selectedVoice.lang;
    const finish = () => {
      if (preview.current !== sample) return;
      preview.current = null;
      setPreviewing(false);
    };
    sample.onend = finish;
    sample.onerror = () => {
      if (preview.current === sample)
        setError("This voice could not play. Choose another installed voice.");
      finish();
    };
    setError("");
    synth.cancel();
    preview.current = sample;
    setPreviewing(true);
    synth.speak(sample);
  }
  useEffect(() => {
    if (
      !enabled ||
      !reply ||
      reply.id !== observedRun.current ||
      reply.id === last ||
      !synth ||
      !selectedVoice ||
      phase !== "idle"
    )
      return;
    if (preview.current) {
      preview.current = null;
      setPreviewing(false);
      synth.cancel();
    }
    if (replyUtterance.current) {
      replyUtterance.current = null;
      setSpeakingReply(false);
      synth.cancel();
    }
    setLast(reply.id);
    const words = new SpeechSynthesisUtterance(reply.text);
    words.voice = selectedVoice;
    words.lang = selectedVoice.lang;
    const finishReply = () => {
      if (replyUtterance.current !== words) return;
      replyUtterance.current = null;
      if (owner.current) setSpeakingReply(false);
    };
    words.onstart = () => {
      if (owner.current && replyUtterance.current === words)
        setSpeakingReply(true);
    };
    words.onpause = () => {
      if (owner.current && replyUtterance.current === words) setSpeakingReply(false);
    };
    words.onresume = words.onstart;
    words.onend = finishReply;
    words.onerror = finishReply;
    replyUtterance.current = words;
    synth.speak(words);
  }, [enabled, reply, last, synth, selectedVoice, phase]);
  return (
    <section className="bot-voice-chat" aria-label="Voice chat">
      <header>
        <strong>Voice chat</strong>
        <button className="ghost" onClick={onEnd}>
          End voice chat
        </button>
      </header>
      <button
        className="primary"
        onClick={() => {
          stopPreview();
          void talk();
        }}
        disabled={
          phase === "starting" ||
          phase === "sending" ||
          (phase === "idle" && blocked)
        }
      >
        {phase === "recording"
          ? "Finish and send"
          : phase === "starting"
            ? "Starting microphone…"
            : phase === "sending"
              ? "Transcribing…"
              : "Talk"}
      </button>
      {error && <p role="alert">{error}</p>}
      <label className="check">
        <input
          type="checkbox"
          disabled={!voices.length}
          checked={enabled}
          onChange={(e) => {
            setLast(reply?.id || "");
            setEnabled(e.target.checked);
            if (!e.target.checked) {
              stopPreview();
              replyUtterance.current = null;
              setSpeakingReply(false);
              synth?.cancel();
            }
          }}
        />
        Speak new replies
      </label>
      {voices.length > 0 ? (
        <>
          <select
            aria-label="Bot voice"
            value={voice}
            onChange={(e) => {
              stopPreview();
              setVoice(e.target.value);
              writeStore(settingsKey, e.target.value);
            }}
          >
            <option value="">System voice</option>
            {voices.map((v) => (
              <option key={v.voiceURI} value={v.voiceURI}>
                {v.name} · {v.lang}
              </option>
            ))}
          </select>
          <button
            type="button"
            className="bot-detail-link"
            disabled={phase !== "idle"}
            onClick={playPreview}
          >
            {previewing ? "Stop voice preview" : "Preview voice"}
          </button>
        </>
      ) : (
        <span className="hint">
          Spoken replies need an installed system voice available to this
          window.
        </span>
      )}
      <button className="bot-detail-link" onClick={onSettings}>
        Voice input and language
      </button>
    </section>
  );
}
