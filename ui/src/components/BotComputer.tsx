import { useEffect, useLayoutEffect, useRef, useState } from "react";
import { AppWindow, MonitorPlay } from "lucide-react";
import { invoke } from "../lib/transport";

export function BotComputer({
  botId,
  apps,
}: {
  botId: string;
  apps: string[];
}) {
  const [notice, setNotice] = useState("");
  const [phase, setPhase] = useState<"idle" | "choosing" | "watching">("idle");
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

  return (
    <>
      {apps.map((bundleId) => (
        <button
          className="bot-detail-link"
          key={bundleId}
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
      ))}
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
