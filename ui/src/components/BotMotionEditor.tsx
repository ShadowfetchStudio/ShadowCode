import { useEffect, useRef, useState } from "react";
import {
  defaultMotion,
  normalizedMotion,
  type BotAvatarMotion,
  type BotAvatarMotionState,
  type BotProfile,
} from "../lib/bots";
import {
  CUSTOMIZABLE_MOTION_STATES,
  MOTION_STATE_LABELS,
} from "../lib/botMotion";
import {
  importBotMotionClip,
  discardBotMotionClips,
  verifyMotionFrame,
  pickBotMotionClip,
} from "../lib/botMotionClips";
import { canPickFiles } from "../lib/transport";
import { BotAvatar } from "./BotAvatar";

export function BotMotionEditor({
  botId,
  profile,
  disabled,
  onChange,
  onStageAsset,
  onImporting,
}: {
  botId: string;
  profile: BotProfile;
  disabled?: boolean;
  onChange: (next: BotAvatarMotion) => void;
  onStageAsset: (assetId: string) => void;
  onImporting?: (busy: boolean) => void;
}) {
  const alive = useRef(true);
  useEffect(() => {
    alive.current = true;
    return () => { alive.current = false; };
  }, []);
  const motion = normalizedMotion(profile);
  const clips = motion.clips ?? {};
  const [previewState, setPreviewState] =
    useState<BotAvatarMotionState>("typing");
  const [importing, setImporting] = useState(false);
  const [clipError, setClipError] = useState("");
  const currentClip = clips[previewState] || "";
  const customCount = Object.keys(clips).length;

  const previewProfile = {
    ...profile,
    motion,
  };

  async function handleImportClip() {
    if (disabled || importing) return;
    setClipError("");
    setImporting(true);
    onImporting?.(true);
    try {
      const sourcePath = await pickBotMotionClip();
      if (!sourcePath || !alive.current) return;
      const { asset_id } = await importBotMotionClip("", sourcePath);
      try {
        await verifyMotionFrame(botId, asset_id);
      } catch (error) {
        await discardBotMotionClips("", [asset_id]);
        throw error;
      }
      if (!alive.current) {
        await discardBotMotionClips("", [asset_id]);
        return;
      }
      onStageAsset(asset_id);
      onChange({
        ...motion,
        clips: { ...clips, [previewState]: asset_id },
      });
    } catch (err) {
      setClipError(
        err instanceof Error
          ? err.message
          : String(err) || "Could not import this MP4 clip.",
      );
    } finally {
      if (alive.current) {
        setImporting(false);
        onImporting?.(false);
      }
    }
  }

  function handleRemoveClip() {
    if (!currentClip) return;
    setClipError("");
    const nextClips = { ...clips };
    delete nextClips[previewState];
    onChange({ ...motion, clips: nextClips });
  }

  function handleRestoreDefaults() {
    setClipError("");
    onChange(defaultMotion());
  }

  return (
    <div className="bot-motion-editor">
      <label className="check">
        <input
          type="checkbox"
          checked={motion.enabled}
          disabled={disabled || importing}
          onChange={(e) =>
            onChange({ ...motion, enabled: e.target.checked })
          }
        />
        Animate this bot’s avatar
      </label>
      <p className="hint">
        Follows macOS Reduce Motion automatically. Status labels remain visible
        even when motion is off.
      </p>

      {profile.avatar_image && (
        <p className="hint">
          Use a video of this character for the selected action. Other actions
          keep your cropped portrait until you assign their own clips.
        </p>
      )}

      <div className="bot-motion-preview-row">
        <div className="bot-motion-preview-stage">
          <BotAvatar
            botId={botId}
            profile={previewProfile}
            size={64}
            activity={previewState}
            variant="full"
          />
          <span className="bot-motion-preview-label">
            {MOTION_STATE_LABELS[previewState]}
          </span>
        </div>

        <div className="bot-motion-controls">
          <label>
            Preview state
            <select
              aria-label="Preview motion state"
              value={previewState}
              disabled={disabled || importing}
              onChange={(e) => {
                setClipError("");
                setPreviewState(e.target.value as BotAvatarMotionState);
              }}
            >
              {CUSTOMIZABLE_MOTION_STATES.map((state) => (
                <option key={state} value={state}>
                  {MOTION_STATE_LABELS[state]}
                  {clips[state] ? " (Custom clip)" : ""}
                </option>
              ))}
            </select>
          </label>

          <p className="hint bot-motion-clip-status">
            {currentClip
              ? `Custom H.264 MP4 loop assigned for ${MOTION_STATE_LABELS[previewState]}.`
              : `Using built-in ${profile.avatar_image ? "portrait cue" : "character motion"} for ${MOTION_STATE_LABELS[previewState]}.`}
          </p>

          <div className="bot-motion-actions">
            {canPickFiles() ? (
              <button
                type="button"
                className="ghost"
                disabled={disabled || importing}
                onClick={() => void handleImportClip()}
              >
                {importing
                  ? "Importing…"
                  : currentClip
                    ? "Replace clip…"
                    : "Import clip…"}
              </button>
            ) : (
              <span className="hint">
                Import local H.264 MP4 loops from the desktop app.
              </span>
            )}
            {currentClip && (
              <button
                type="button"
                className="ghost"
                disabled={disabled || importing}
                onClick={handleRemoveClip}
              >
                Remove clip
              </button>
            )}
            {(customCount > 0 || !motion.enabled) && (
              <button
                type="button"
                className="ghost"
                disabled={disabled || importing}
                onClick={handleRestoreDefaults}
              >
                Restore defaults
              </button>
            )}
          </div>
        </div>
      </div>

      {clipError && (
        <p role="alert" className="error">
          {clipError}
        </p>
      )}
    </div>
  );
}
