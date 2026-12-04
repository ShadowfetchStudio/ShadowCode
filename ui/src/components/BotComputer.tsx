import {
  useCallback,
  useEffect,
  useLayoutEffect,
  useRef,
  useState,
} from "react";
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
  apple_silicon?: boolean;
  accessibility: boolean;
  screen_recording: boolean;
};

type MacPane = "accessibility" | "screen_recording";

const macAccessChecks = [
  {
    pane: "accessibility",
    label: "Accessibility",
    detail: "Read controls, menus, and send Quartz input",
  },
  {
    pane: "screen_recording",
    label: "Screen Recording",
    detail: "Capture verified windows for local vision",
  },
] as const;

const siliconCapabilities = [
  { label: "Click & drag", needs: "accessibility" },
  { label: "Type & shortcuts", needs: "accessibility" },
  { label: "Menu bar", needs: "accessibility" },
  { label: "Window vision", needs: "screen_recording" },
] as const;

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

  const permissionRequest = useRef(false);
  const accessPanel = useRef<HTMLDivElement>(null);
  const recheckButton = useRef<HTMLButtonElement>(null);
  const previousFocus = useRef<Element | null>(null);
  const [accessError, setAccessError] = useState("");
  const checkPermissions = useCallback(async () => {
    if (permissionRequest.current) return;
    permissionRequest.current = true;
    const focused = document.activeElement;
    previousFocus.current = accessPanel.current?.contains(focused)
      ? focused
      : null;
    setCheckingPerms(true);
    setAccessError("");
    try {
      const res = await invoke<MacPermissions>("computer_use_permissions");
      if (
        res?.platform !== "macos" ||
        typeof res.accessibility !== "boolean" ||
        typeof res.screen_recording !== "boolean"
      ) {
        throw new Error(
          "Mac access could not be checked. Try again in the desktop app.",
        );
      }
      setMacPerms(res);
    } catch (error) {
      setMacPerms(null);
      setAccessError(error instanceof Error ? error.message : String(error));
    } finally {
      permissionRequest.current = false;
      setCheckingPerms(false);
    }
  }, []);

  useLayoutEffect(() => {
    if (checkingPerms) return;
    if (
      previousFocus.current &&
      !previousFocus.current.isConnected &&
      document.activeElement === document.body
    ) {
      recheckButton.current?.focus();
    }
    previousFocus.current = null;
  }, [checkingPerms, macPerms]);

  // Preflight only after the first explicit check. Returning from macOS
  // settings can change either grant without remounting this panel.
  const tracksMacAccess = macPerms?.apple_silicon === true;
  useEffect(() => {
    if (!tracksMacAccess) return;
    window.addEventListener("focus", checkPermissions);
    return () => window.removeEventListener("focus", checkPermissions);
  }, [tracksMacAccess, checkPermissions]);

  async function openPrivacyPane(pane: MacPane) {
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
      <div className="bot-mac-perms" ref={accessPanel}>
        <button
          type="button"
          className="bot-detail-link"
          ref={recheckButton}
          aria-disabled={checkingPerms}
          onClick={() => void checkPermissions()}
        >
          <ShieldCheck size={15} aria-hidden="true" />
          {checkingPerms
            ? "Checking Mac access…"
            : macPerms
              ? "Recheck Mac access"
              : "Check Mac computer-use access"}
        </button>
        {accessError && (
          <p role="alert" className="hint">
            {accessError}
          </p>
        )}
        {macPerms && (
          <div
            className={
              tracksMacAccess ? "bot-mac-access-card" : "bot-mac-perm-pills"
            }
            aria-label="Mac access results"
            role="group"
            aria-busy={checkingPerms}
          >
            {macAccessChecks.map(({ pane, label, detail }) => {
              const granted = macPerms[pane];
              const Icon = granted ? CheckCircle2 : ShieldAlert;
              return (
                <div
                  key={pane}
                  className={
                    tracksMacAccess ? "bot-mac-access-row" : "bot-mac-perm-item"
                  }
                >
                  {tracksMacAccess ? (
                    <>
                      <Icon
                        className={granted ? "is-granted" : "needs-access"}
                        size={16}
                        aria-hidden="true"
                      />
                      <div className="bot-mac-access-desc">
                        <strong>{label}</strong>
                        <span>{detail}</span>
                        <span role="status" aria-label={label}>
                          {granted ? "Granted" : "Needs access"}
                        </span>
                      </div>
                    </>
                  ) : (
                    <span
                      className={`bot-perm-badge ${granted ? "ok" : "warn"}`}
                    >
                      <Icon size={13} aria-hidden="true" />
                      {label}: {granted ? "Granted" : "Needs access"}
                    </span>
                  )}
                  {!granted && (
                    <button
                      type="button"
                      aria-label={`Open ${label} settings`}
                      className="ghost bot-perm-open"
                      onClick={() => void openPrivacyPane(pane)}
                    >
                      {tracksMacAccess ? "Settings" : "Open"}{" "}
                      <ExternalLink size={12} aria-hidden="true" />
                    </button>
                  )}
                </div>
              );
            })}
            {tracksMacAccess && (
              <>
                <div
                  className="bot-mac-capabilities"
                  aria-label="Apple Silicon computer-use capabilities"
                >
                  {siliconCapabilities.map(({ label, needs }) => {
                    const ready = macPerms[needs];
                    return (
                      <span
                        key={label}
                        className={`bot-mac-cap-pill ${ready ? "is-ready" : "is-locked"}`}
                      >
                        {label}
                      </span>
                    );
                  })}
                </div>
                <p className="bot-mac-access-note">
                  macOS may also ask to let ShadowCode control System Events.
                </p>
              </>
            )}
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
