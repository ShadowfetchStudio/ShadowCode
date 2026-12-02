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

export function TeachBot({
  profile,
  onSave,
  onClose,
}: {
  profile: BotProfile;
  onSave: (p: BotProfile) => Promise<void>;
  onClose: () => void;
}) {
  const [name, setName] = useState("");
  const [steps, setSteps] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");
  const combined = [
    profile.instructions,
    `Procedure: ${name.trim()}\n${steps.trim()}`,
  ]
    .filter(Boolean)
    .join("\n\n");
  const overLimit = combined.length > 2000;
  return (
    <Dialog
      label="Teach a task"
      onClose={() => {
        if (!busy) onClose();
      }}
      className="modal bot-dialog"
    >
      <h2>Teach a task</h2>
      <form
        onSubmit={async (e) => {
          e.preventDefault();
          if (overLimit) {
            setError(
              "Combined bot instructions cannot exceed 2,000 characters.",
            );
            return;
          }
          setBusy(true);
          setError("");
          try {
            await onSave({
              ...profile,
              instructions: combined,
            });
            onClose();
          } catch (e) {
            setError(String(e));
          } finally {
            setBusy(false);
          }
        }}
      >
        <label>
          Task name
          <input
            required
            maxLength={80}
            autoFocus
            value={name}
            onChange={(e) => setName(e.target.value)}
          />
        </label>
        <label>
          Steps to remember
          <textarea
            rows={6}
            required
            value={steps}
            onChange={(e) => setSteps(e.target.value)}
            placeholder="Describe what you do, in order, and how to check the result."
          />
        </label>
        <footer>
          <button
            type="button"
            className="ghost"
            disabled={busy}
            onClick={onClose}
          >
            Cancel
          </button>
          <button
            className="primary"
            disabled={busy || !name.trim() || !steps.trim()}
          >
            Save procedure
          </button>
        </footer>
        {error && <p role="alert">{error}</p>}
      </form>
    </Dialog>
  );
}

export function BotVoice({
  reply,
  settingsKey,
  onSettings,
  onSend,
  blocked,
  onEnd,
}: {
  reply: { id: string; text: string } | null;
  settingsKey: string;
  onSend: (text: string) => Promise<void>;
  blocked: boolean;
  onEnd: () => void;
  onSettings: () => void;
}) {
  const [enabled, setEnabled] = useState(true);
  const [phase, setPhase] = useState<
    "idle" | "starting" | "recording" | "sending"
  >("idle");
  const [error, setError] = useState("");
  const owner = useRef(true);
  const recording = useRef(false);
  const sending = useRef(false);
  const currentSend = useRef(onSend);
  currentSend.current = onSend;
  useEffect(() => {
    owner.current = true;
    return () => {
      owner.current = false;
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
  const [last, setLast] = useState(reply?.id || "");
  useEffect(() => {
    if (!synth) return;
    const load = () =>
      setVoices(synth.getVoices().filter((v) => v.localService));
    load();
    synth.addEventListener("voiceschanged", load);
    return () => {
      synth.removeEventListener("voiceschanged", load);
      synth.cancel();
    };
  }, [synth]);
  useEffect(() => {
    if (!enabled || !reply || reply.id === last || !synth) return;
    const selected =
      voices.find((v) => v.voiceURI === voice) ||
      voices.find((v) => v.default) ||
      voices[0];
    if (!selected) return;
    setLast(reply.id);
    const words = new SpeechSynthesisUtterance(reply.text);
    words.voice = selected;
    words.lang = selected.lang;
    synth.speak(words);
  }, [enabled, reply, last, synth, voice, voices]);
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
        onClick={() => void talk()}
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
            if (!e.target.checked) synth?.cancel();
          }}
        />
        Speak new replies
      </label>
      {voices.length > 0 && (
        <select
          aria-label="Bot voice"
          value={voice}
          onChange={(e) => {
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
      )}
      <button className="bot-detail-link" onClick={onSettings}>
        Voice input and language
      </button>
    </section>
  );
}
