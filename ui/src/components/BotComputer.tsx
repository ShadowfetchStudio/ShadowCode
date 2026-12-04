import { useEffect, useLayoutEffect, useRef, useState } from "react";
import {
  AppWindow,
  CheckCircle2,
  ExternalLink,
  MonitorPlay,
  Play,
  ShieldAlert,
  ShieldCheck,
} from "lucide-react";
import { invoke } from "../lib/transport";

type MacPermissions = {
  platform: string;
  accessibility: boolean;
  screen_recording: boolean;
};

export function BotComputer({
  botId,
  apps,
}: {
  botId: string;
  apps: string[];
}) {
  const [notice, setNotice] = useState("");
  const [phase, setPhase] = useState<"idle" | "choosing" | "watching">("idle");
  const [macPerms, setMacPerms] = useState<MacPermissions | null>(null);
  const [checkingPerms, setCheckingPerms] = useState(false);
  const video = useRef<HTMLVideoElement>(null);
  const active = useRef<MediaStream | null>(null);
  const request = useRef(0);
  const media = navigator.mediaDevices;
  const canChooseWindow =
    typeof media?.getDisplayMedia === "function" &&
    media.getSupportedConstraints?.().displaySurface === true;

  function release() {
    request.current++;
    for (const track of active.current?.getTracks() || []) {
      track.onended = null;
      track.stop();
    }
    active.current = null;
    if (video.current) video.current.srcObject = null;
  }
  function stop() {
    release();
    setPhase("idle");
  }
  useEffect(() => release, []);
  useLayoutEffect(() => {
    if (phase === "watching" && video.current)
      video.current.srcObject = active.current;
  }, [phase]);

  async function chooseWindow() {
    const id = ++request.current;
    setNotice("");
    setPhase("choosing");
    try {
      const stream = await media.getDisplayMedia({
        video: { displaySurface: "window" },
        audio: false,
      });
      // The native picker decides what the user may share. A request may
      // complete after the user switches bots or dismisses this panel.
      if (request.current !== id) {
        stream.getTracks().forEach((track) => track.stop());
        return;
      }
      active.current = stream;
      const [track] = stream.getVideoTracks();
      if (
        !track ||
        track.readyState === "ended" ||
        track.getSettings().displaySurface !== "window" ||
        stream.getTracks().length !== 1
      ) {
        stop();
        setNotice("Choose one application window in the Mac picker.");
        return;
      }
      track.onended = stop;
      setPhase("watching");
    } catch (error) {
      if (request.current !== id) return;
      stop();
      setNotice(
        error instanceof DOMException && error.name === "NotAllowedError"
          ? "Window preview was not shared."
          : "Window preview is unavailable. Use Show to view a connected app on your Mac.",
      );
    }
  }

  async function checkPermissions() {
    if (checkingPerms) return;
    setCheckingPerms(true);
    setNotice("");
    try {
      const res = await invoke<MacPermissions>("computer_use_permissions");
      if (res && typeof res.accessibility === "boolean") {
        setMacPerms(res);
      }
    } catch (error) {
      setNotice(String(error));
    } finally {
      setCheckingPerms(false);
    }
  }

  async function openPrivacyPane(pane: "accessibility" | "screen_recording") {
    setNotice("");
    try {
      await invoke("open_mac_privacy_settings", { pane });
    } catch (error) {
      setNotice(String(error));
    }
  }

  return (
    <>
      {apps.map((bundleId) => (
        <div className="bot-app-row" key={bundleId}>
          <button
            className="bot-detail-link"
            onClick={async () => {
              setNotice("");
              try {
                await invoke("show_bot_app", { botId, bundleId });
              } catch (error) {
                setNotice(String(error));
              }
            }}
          >
            <AppWindow size={16} />
            Show {bundleId}
          </button>
          <button
            type="button"
            className="icon-btn"
            title={`Launch ${bundleId}`}
            aria-label={`Launch ${bundleId}`}
            onClick={async () => {
              setNotice("");
              try {
                await invoke("launch_bot_app", { botId, bundleId });
              } catch (error) {
                setNotice(String(error));
              }
            }}
          >
            <Play size={14} aria-hidden="true" />
          </button>
        </div>
      ))}
      <div className="bot-mac-perms">
        <button
          type="button"
          className="bot-detail-link"
          disabled={checkingPerms}
          onClick={() => void checkPermissions()}
        >
          <ShieldCheck size={15} aria-hidden="true" />
          {checkingPerms
            ? "Checking Mac access…"
            : macPerms
              ? "Recheck Mac access"
              : "Check Mac computer-use access"}
        </button>
        {macPerms && macPerms.platform === "macos" && (
          <div className="bot-mac-perm-pills" role="status">
            <div className="bot-mac-perm-item">
              <span
                className={`bot-perm-badge ${macPerms.accessibility ? "ok" : "warn"}`}
              >
                {macPerms.accessibility ? (
                  <CheckCircle2 size={13} aria-hidden="true" />
                ) : (
                  <ShieldAlert size={13} aria-hidden="true" />
                )}
                Accessibility:{" "}
                {macPerms.accessibility ? "Granted" : "Needs access"}
              </span>
              {!macPerms.accessibility && (
                <button
                  type="button"
                  className="ghost bot-perm-open"
                  onClick={() => void openPrivacyPane("accessibility")}
                >
                  Open <ExternalLink size={12} aria-hidden="true" />
                </button>
              )}
            </div>
            <div className="bot-mac-perm-item">
              <span
                className={`bot-perm-badge ${macPerms.screen_recording ? "ok" : "warn"}`}
              >
                {macPerms.screen_recording ? (
                  <CheckCircle2 size={13} aria-hidden="true" />
                ) : (
                  <ShieldAlert size={13} aria-hidden="true" />
                )}
                Screen Recording:{" "}
                {macPerms.screen_recording ? "Granted" : "Needs access"}
              </span>
              {!macPerms.screen_recording && (
                <button
                  type="button"
                  className="ghost bot-perm-open"
                  onClick={() => void openPrivacyPane("screen_recording")}
                >
                  Open <ExternalLink size={12} aria-hidden="true" />
                </button>
              )}
            </div>
          </div>
        )}
      </div>
      {canChooseWindow && (
        <>
          <button
            className="bot-detail-link"
            disabled={phase === "choosing"}
            onClick={phase === "watching" ? stop : chooseWindow}
          >
            <MonitorPlay size={16} />
            {phase === "watching"
              ? "Stop preview"
              : phase === "choosing"
                ? "Choosing window…"
                : "Preview a window…"}
          </button>
          {phase === "watching" && (
            <video
              ref={video}
              aria-label="Local window preview"
              className="bot-window-preview"
              autoPlay
              muted
              playsInline
              onError={() => {
                stop();
                setNotice(
                  "This window cannot be previewed. Use Show to view the app.",
                );
              }}
            />
          )}
          <p className="hint">
            Preview stays on this Mac. The bot cannot see it.
          </p>
        </>
      )}
      {notice && (
        <p role="status" className="hint">
          {notice}
        </p>
      )}
    </>
  );
}
