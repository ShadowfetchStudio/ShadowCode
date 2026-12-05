import { useEffect, useRef, useState } from "react";
import { X } from "lucide-react";
import { invoke, canPickFiles } from "../lib/transport";
import { Dialog } from "./Dialog";
import { BotKnowledgeFields } from "./BotKnowledgeFields";
import { BotAvatar } from "./BotAvatar";
import { BotMotionEditor } from "./BotMotionEditor";
import { discardBotMotionClips } from "../lib/botMotionClips";
import {
  BOT_STARTER_PRESETS,
  colors,
  shapes,
  MAX_BOT_INSTRUCTION_BYTES,
  type BotProfile,
} from "../lib/bots";
import {
  openBotAvatar,
  cropBotAvatar,
  centeredFrame,
  type AvatarFrame,
} from "../lib/botAvatar";
import { BotAvatarFraming } from "./BotAvatarFraming";

export { BotAvatar };
export function BotProfileDialog({
  botId = "",
  initial,
  editing,
  focusApps = false,
  firstBot = false,
  onSave,
  onReload,
  onClose,
  onDelete,
}: {
  botId?: string;
  initial: BotProfile;
  editing: boolean;
  focusApps?: boolean;
  firstBot?: boolean;
  onSave: (p: BotProfile) => Promise<void>;
  onReload?: () => Promise<void>;
  onClose: () => void;
  onDelete?: () => Promise<void>;
}) {
  const stagedAssets = useRef<string[]>([]);
  const [importingClip, setImportingClip] = useState(false);
  useEffect(
    () => () => {
      if (stagedAssets.current.length > 0) {
        void discardBotMotionClips("", stagedAssets.current).catch(
          () => undefined,
        );
      }
    },
    [botId],
  );
  const [profile, setProfile] = useState(() =>
    firstBot ? { ...initial, primary: true, hidden: false } : initial,
  );
  const tooLong =
    new TextEncoder().encode(profile.instructions).length >
    MAX_BOT_INSTRUCTION_BYTES;
  const [busy, setBusy] = useState(false);
  const [confirm, setConfirm] = useState(false);
  const [saveFailed, setSaveFailed] = useState(false);
  const cancelRef = useRef<HTMLButtonElement>(null);
  useEffect(() => {
    if (confirm) cancelRef.current?.focus();
  }, [confirm]);
  const [error, setError] = useState("");
  const fileInput = useRef<HTMLInputElement>(null);
  const photoRevision = useRef(0);
  const [preparing, setPreparing] = useState(false);
  const [framing, setFraming] = useState<{
    image: HTMLImageElement;
    frame: AvatarFrame;
    photo: string;
    saved: boolean;
  } | null>(null);
  const shownPhoto = framing?.photo ?? profile.avatar_image;
  useEffect(
    () => () => {
      photoRevision.current++;
    },
    [],
  );
  const change = <K extends keyof BotProfile>(key: K, value: BotProfile[K]) =>
    setProfile((p) => ({ ...p, [key]: value }));
  async function uploadPhoto(source: File | string) {
    const revision = ++photoRevision.current;
    setPreparing(true);
    setError("");
    try {
      const image = await openBotAvatar(source);
      if (photoRevision.current !== revision) return;
      const saved = typeof source === "string";
      const photo = saved ? source : cropBotAvatar(image, centeredFrame);
      setFraming({ image, photo, frame: centeredFrame, saved });
    } catch (e) {
      if (photoRevision.current === revision)
        setError(
          e instanceof Error ? e.message : "The photo could not be opened.",
        );
    } finally {
      if (photoRevision.current === revision) setPreparing(false);
    }
  }
  function reframe(frame: AvatarFrame) {
    if (!framing) return;
    try {
      const centered = frame.zoom === 1 && frame.x === 50 && frame.y === 50;
      const photo =
        framing.saved && centered && profile.avatar_image
          ? profile.avatar_image
          : cropBotAvatar(framing.image, frame);
      setFraming({ ...framing, frame, photo });
      setError("");
    } catch (e) {
      setError(
        e instanceof Error ? e.message : "The crop could not be prepared.",
      );
    }
  }
  async function save() {
    if (busy || preparing || importingClip || (!confirm && (tooLong || !profile.name.trim())))
      return;
    setBusy(true);
    setSaveFailed(false);
    setError("");
    try {
      if (confirm && onDelete) {
        await onDelete();
      } else {
        await onSave({
          ...profile,
          ...(framing && { avatar_image: framing.photo }),
          name: profile.name.trim(),
          section: profile.section.trim(),
        });
      }
    } catch (e) {
      setError(String(e));
      setSaveFailed(!confirm);
    } finally {
      setBusy(false);
    }
  }
  const title = confirm
    ? "Delete bot?"
    : editing
      ? "Bot details"
      : "Create new Bot";
  return (
    <Dialog
      label={title}
      onClose={() => {
        if (!busy) onClose();
      }}
      className="modal bot-dialog"
    >
      <header>
        <h2>{title}</h2>
        <button
          className="icon-btn"
          aria-label="Close"
          disabled={busy}
          onClick={onClose}
        >
          <X size={17} />
        </button>
      </header>
      <form
        onSubmit={(e) => {
          e.preventDefault();
          void save();
        }}
      >
        {confirm ? (
          <p>
            Delete {initial.name} and its conversation history? This is
            permanent.
          </p>
        ) : (
          <>
            {!editing && (
              <div className="bot-starter-presets" aria-label="Starter templates">
                <span className="bot-starter-heading">Quick start</span>
                <div className="bot-starter-chips">
                  {BOT_STARTER_PRESETS.map((preset) => (
                    <button
                      key={preset.id}
                      type="button"
                      className="bot-starter-chip"
                      title={preset.summary}
                      onClick={() =>
                        setProfile((prev) => ({
                          ...prev,
                          ...preset.profile,
                          primary: prev.primary,
                        }))
                      }
                    >
                      <strong>{preset.title}</strong>
                      <small>{preset.summary}</small>
                    </button>
                  ))}
                </div>
              </div>
            )}
            <div className="bot-profile-summary">
              <div className="bot-portrait">
                {framing ? (
                  <img
                    className="bot-avatar bot-photo bot-crop-preview"
                    width={88}
                    height={88}
                    src={framing.photo}
                    alt="Current avatar crop"
                  />
                ) : (
                  <BotAvatar botId={botId} profile={profile} size={70} />
                )}
                <div className="bot-photo-actions">
                  <input
                    ref={fileInput}
                    type="file"
                    hidden
                    aria-label="Avatar image file"
                    accept="image/png,image/jpeg,.png,.jpeg,.jpg"
                    disabled={busy}
                    onChange={(e) => {
                      const file = e.currentTarget.files?.[0];
                      e.currentTarget.value = "";
                      if (file) void uploadPhoto(file);
                    }}
                  />
                  <button
                    type="button"
                    className="ghost"
                    disabled={busy}
                    onClick={() => fileInput.current?.click()}
                  >
                    {shownPhoto ? "Change photo" : "Upload photo"}
                  </button>
                  {profile.avatar_image && !framing && (
                    <button
                      type="button"
                      className="ghost"
                      disabled={busy || preparing}
                      onClick={() => {
                        if (profile.avatar_image)
                          void uploadPhoto(profile.avatar_image);
                      }}
                    >
                      Adjust framing
                    </button>
                  )}
                  {shownPhoto && (
                    <button
                      type="button"
                      className="ghost"
                      disabled={busy}
                      onClick={() => {
                        photoRevision.current++;
                        setPreparing(false);
                        setFraming(null);
                        setError("");
                        change("avatar_image", undefined);
                      }}
                    >
                      Remove photo
                    </button>
                  )}
                </div>
                {preparing && <span role="status">Preparing photo…</span>}
              </div>
              <div className="bot-profile-identity">
                <label>
                  Bot name
                  <input
                    autoFocus={!focusApps}
                    required
                    maxLength={80}
                    placeholder="Name your bot"
                    value={profile.name}
                    onChange={(e) => change("name", e.target.value)}
                  />
                </label>
                <label>
                  Job title
                  <input
                    placeholder="e.g. Release engineer"
                    value={profile.label}
                    maxLength={120}
                    onChange={(e) => change("label", e.target.value)}
                  />
                </label>
              </div>
            </div>
            {framing && (
              <BotAvatarFraming
                value={framing.frame}
                image={framing.image}
                disabled={busy || preparing}
                onChange={reframe}
                onDiscard={() => {
                  photoRevision.current++;
                  setFraming(null);
                  setPreparing(false);
                  setError("");
                }}
              />
            )}
            <label>
              Standing instructions
              <textarea
                rows={3}
                value={profile.instructions}
                aria-invalid={tooLong || undefined}
                aria-describedby={
                  tooLong ? "bot-instructions-limit" : undefined
                }
                placeholder="What should this bot do, and how should it work?"
                onChange={(e) => change("instructions", e.target.value)}
              />
            </label>
            {tooLong && (
              <p id="bot-instructions-limit" role="alert">
                Shorten the instructions to fit 8,000 UTF-8 bytes.
              </p>
            )}
            {!shownPhoto && (
              <>
                <fieldset>
                  <legend>Character shape</legend>
                  <div className="bot-swatches">
                    {shapes.map((shape) => (
                      <button
                        key={shape}
                        type="button"
                        title={shape}
                        aria-label={shape + " character shape"}
                        aria-pressed={shape === profile.shape}
                        onClick={() => change("shape", shape)}
                      >
                        <BotAvatar
                          profile={{ color: profile.color, shape }}
                          size={24}
                        />
                      </button>
                    ))}
                  </div>
                </fieldset>
                <fieldset>
                  <legend>Character color</legend>
                  <div className="bot-swatches">
                    {(Object.keys(colors) as (keyof typeof colors)[]).map(
                      (color) => (
                        <button
                          key={color}
                          type="button"
                          title={color}
                          aria-label={color + " character color"}
                          aria-pressed={color === profile.color}
                          onClick={() => change("color", color)}
                        >
                          <i style={{ background: colors[color] }} />
                        </button>
                      ),
                    )}
                  </div>
                </fieldset>
              </>
            )}
            <details className="bot-profile-fold">
              <summary>
                Avatar motion
                {profile.motion?.enabled === false
                  ? " (Off)"
                  : Object.keys(profile.motion?.clips || {}).length
                    ? ` (${Object.keys(profile.motion?.clips || {}).length} custom)`
                    : ""}
              </summary>
              <BotMotionEditor
                botId={botId}
                profile={{ ...profile, avatar_image: shownPhoto }}
                disabled={busy}
                onChange={(motion) => change("motion", motion)}
                onImporting={setImportingClip}
                onStageAsset={(assetId) => {
                  stagedAssets.current.push(assetId);
                }}
              />
            </details>
            <details className="bot-profile-fold">
              <summary>
                Project knowledge
                {profile.knowledge_files?.length
                  ? ` (${profile.knowledge_files.length})`
                  : ""}
              </summary>
              <BotKnowledgeFields
                files={profile.knowledge_files || []}
                onChange={(files) => change("knowledge_files", files)}
              />
            </details>
            <details className="bot-profile-fold" open={focusApps || undefined}>
              <summary>Roster and connections</summary>
              <label>
                Section
                <input
                  maxLength={80}
                  value={profile.section}
                  onChange={(e) => change("section", e.target.value)}
                />
              </label>
              {/Mac/i.test(navigator.platform) && (
                <fieldset>
                  <legend>Connected Mac apps</legend>
                  {(profile.apps || []).map((app) => (
                    <div key={app} className="row">
                      <code className="grow">{app}</code>
                      <button
                        type="button"
                        aria-label={`Remove ${app}`}
                        onClick={() =>
                          change(
                            "apps",
                            profile.apps?.filter((id) => id !== app),
                          )
                        }
                      >
                        Remove
                      </button>
                    </div>
                  ))}
                  {canPickFiles() && (
                    <button
                      type="button"
                      className="ghost"
                      autoFocus={focusApps}
                      onClick={async () => {
                        try {
                          const id = await invoke<string | null>(
                            "pick_bot_app",
                          );
                          if (id)
                            change("apps", [
                              ...new Set([...(profile.apps || []), id]),
                            ]);
                        } catch (e) {
                          setError(String(e));
                        }
                      }}
                    >
                      Choose app…
                    </button>
                  )}
                  <p className="hint">
                    Open a connected app before giving the bot a task.
                    ShadowCode asks before reading or operating its controls.
                    Inspection shares the window title, control labels and
                    visible text with the bot’s selected model.
                  </p>
                </fieldset>
              )}
              <label className="check">
                <input
                  type="checkbox"
                  checked={!!profile.primary}
                  disabled={firstBot}
                  onChange={(e) => {
                    const primary = e.target.checked;
                    setProfile((p) => ({
                      ...p,
                      primary,
                      hidden: primary ? false : p.hidden,
                    }));
                  }}
                />
                Main bot
              </label>
              <label className="check">
                <input
                  type="checkbox"
                  checked={profile.pinned}
                  onChange={(e) => change("pinned", e.target.checked)}
                />
                Pin to sidebar
              </label>
              <label className="check">
                <input
                  type="checkbox"
                  checked={profile.hidden}
                  disabled={firstBot}
                  onChange={(e) => {
                    const hidden = e.target.checked;
                    setProfile((p) => ({
                      ...p,
                      hidden,
                      primary: hidden ? false : p.primary,
                    }));
                  }}
                />
                Hide from sidebar
              </label>
              {firstBot && (
                <p className="hint">
                  The first bot becomes this project’s main bot.
                </p>
              )}
            </details>
          </>
        )}
        {error && (
          <p role="alert" className="error">
            {error}
          </p>
        )}
        {editing && !confirm && saveFailed && onReload && (
          <button
            type="button"
            className="ghost"
            disabled={busy}
            onClick={async () => {
              setBusy(true);
              try {
                await onReload();
              } catch (e) {
                setError(String(e));
              } finally {
                setBusy(false);
              }
            }}
          >
            Discard edits and reload profile
          </button>
        )}
        <footer>
          {editing && !confirm && (
            <button
              type="button"
              className="ghost"
              disabled={busy}
              onClick={() => setConfirm(true)}
            >
              Delete bot
            </button>
          )}
          <span className="grow" />
          <button
            ref={cancelRef}
            type="button"
            className="ghost"
            disabled={busy}
            onClick={() => (confirm ? setConfirm(false) : onClose())}
          >
            Cancel
          </button>
          <button
            className={confirm ? "primary danger" : "primary"}
            disabled={
              busy ||
              preparing || importingClip ||
              (!confirm && (!profile.name.trim() || tooLong))
            }
          >
            {confirm ? "Delete" : editing ? "Save" : "Create"}
          </button>
        </footer>
      </form>
    </Dialog>
  );
}
