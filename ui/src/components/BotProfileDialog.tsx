import { useEffect, useMemo, useRef, useState } from "react";
import {
  Box,
  Cloud,
  Clover,
  Diamond,
  Droplet,
  Flower,
  Heart,
  Hexagon,
  House,
  Pentagon,
  Sparkle,
  Square,
  Star,
  Tablet,
  X,
} from "lucide-react";
import { invoke, canPickFiles } from "../lib/transport";
import { Dialog } from "./Dialog";
import { colors, shapes, type BotProfile } from "../lib/bots";
import { isBotAvatarImage, prepareBotAvatar } from "../lib/botAvatar";

const icons = {
  blob: Pentagon,
  cloud: Cloud,
  square: Square,
  sparkle: Sparkle,
  clover: Clover,
  heart: Heart,
  flower: Flower,
  teardrop: Droplet,
  tablet: Tablet,
  wedge: Diamond,
  house: House,
  star: Star,
  hex: Hexagon,
};
export function BotAvatar({
  profile,
  size = 38,
}: {
  profile: Pick<BotProfile, "shape" | "color" | "avatar_image">;
  size?: number;
}) {
  const Icon = icons[profile.shape] || Box;
  const photo = useMemo(
    () =>
      isBotAvatarImage(profile.avatar_image) ? profile.avatar_image : undefined,
    [profile.avatar_image],
  );
  if (photo)
    return (
      <img
        className="bot-avatar bot-photo"
        src={photo}
        width={size}
        height={size}
        alt=""
      />
    );
  return (
    <span
      className="bot-avatar"
      style={{ width: size, height: size, color: colors[profile.color] }}
      aria-hidden="true"
    >
      <Icon size={size} fill="currentColor" strokeWidth={1.6} />
      <i />
      <i />
    </span>
  );
}
export function BotProfileDialog({
  initial,
  editing,
  focusApps = false,
  onSave,
  onClose,
  onDelete,
}: {
  initial: BotProfile;
  editing: boolean;
  focusApps?: boolean;
  onSave: (p: BotProfile) => Promise<void>;
  onClose: () => void;
  onDelete?: () => Promise<void>;
}) {
  const [profile, setProfile] = useState(initial);
  const [busy, setBusy] = useState(false);
  const [confirm, setConfirm] = useState(false);
  const cancelRef = useRef<HTMLButtonElement>(null);
  useEffect(() => {
    if (confirm) cancelRef.current?.focus();
  }, [confirm]);
  const [error, setError] = useState("");
  const fileInput = useRef<HTMLInputElement>(null);
  const photoRevision = useRef(0);
  const [preparing, setPreparing] = useState(false);
  useEffect(
    () => () => {
      photoRevision.current++;
    },
    [],
  );
  const change = <K extends keyof BotProfile>(key: K, value: BotProfile[K]) =>
    setProfile((p) => ({ ...p, [key]: value }));
  async function uploadPhoto(file: File) {
    const revision = ++photoRevision.current;
    setPreparing(true);
    setError("");
    try {
      const photo = await prepareBotAvatar(file);
      if (photoRevision.current === revision) change("avatar_image", photo);
    } catch (e) {
      if (photoRevision.current === revision)
        setError(
          e instanceof Error ? e.message : "The photo could not be opened.",
        );
    } finally {
      if (photoRevision.current === revision) setPreparing(false);
    }
  }
  async function save() {
    if (busy || preparing) return;
    setBusy(true);
    try {
      if (confirm && onDelete) await onDelete();
      else
        await onSave({
          ...profile,
          name: profile.name.trim(),
          section: profile.section.trim(),
        });
    } catch (e) {
      setError(String(e));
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
            Delete {profile.name} and its conversation history? This is
            permanent.
          </p>
        ) : (
          <>
            <div className="bot-portrait">
              <BotAvatar profile={profile} size={70} />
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
                  {profile.avatar_image ? "Change photo" : "Upload photo"}
                </button>
                {profile.avatar_image && (
                  <button
                    type="button"
                    className="ghost"
                    disabled={busy}
                    onClick={() => {
                      photoRevision.current++;
                      setPreparing(false);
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
            {!profile.avatar_image && (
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
            <details open={editing || undefined}>
              <summary>Role and settings</summary>
              <label>
                Label
                <input
                  value={profile.label}
                  maxLength={120}
                  onChange={(e) => change("label", e.target.value)}
                />
              </label>
              <label>
                Standing instructions
                <textarea
                  rows={3}
                  maxLength={2000}
                  value={profile.instructions}
                  onChange={(e) => change("instructions", e.target.value)}
                />
              </label>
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
                  onChange={(e) => change("primary", e.target.checked)}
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
                  onChange={(e) => change("hidden", e.target.checked)}
                />
                Hide from sidebar
              </label>
            </details>
          </>
        )}
        {error && (
          <p role="alert" className="error">
            {error}
          </p>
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
            disabled={busy || preparing || (!confirm && !profile.name.trim())}
          >
            {confirm ? "Delete" : editing ? "Save" : "Create"}
          </button>
        </footer>
      </form>
    </Dialog>
  );
}
