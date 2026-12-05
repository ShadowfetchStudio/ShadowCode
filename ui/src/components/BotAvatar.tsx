import { useEffect, useMemo, useRef, useState } from "react";
import {
  Box,
  CircleDot,
  Cloud,
  Clover,
  Diamond,
  Droplet,
  Flower,
  Gem,
  Heart,
  Hexagon,
  House,
  Landmark,
  Leaf,
  Octagon,
  Pentagon,
  Pill,
  Shield,
  Sparkle,
  Square,
  Star,
  Tablet,
} from "lucide-react";
import { colors, type BotProfile } from "../lib/bots";
import { isBotAvatarImage } from "../lib/botAvatar";
import {
  clipSlotForState,
  MOTION_STATE_LABELS,
  type BotActivityState,
} from "../lib/botMotion";
import {
  acquireMotionClipUrl,
  releaseMotionClipUrl,
} from "../lib/botMotionClips";
import "./BotAvatar.css";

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
  arch: Landmark,
  capsule: Pill,
  crystal: Gem,
  dome: CircleDot,
  gem: Octagon,
  leaf: Leaf,
  shield: Shield,
};

function useReducedMotion(): boolean {
  const [reduced, setReduced] = useState(() =>
    typeof window !== "undefined" && typeof window.matchMedia === "function"
      ? window.matchMedia("(prefers-reduced-motion: reduce)").matches
      : false,
  );
  useEffect(() => {
    if (typeof window === "undefined" || typeof window.matchMedia !== "function")
      return;
    const mq = window.matchMedia("(prefers-reduced-motion: reduce)");
    const update = () => setReduced(mq.matches);
    update();
    mq.addEventListener?.("change", update);
    return () => mq.removeEventListener?.("change", update);
  }, []);
  return reduced;
}

function usePageVisible(): boolean {
  const [visible, setVisible] = useState(() =>
    typeof document !== "undefined"
      ? document.visibilityState !== "hidden"
      : true,
  );
  useEffect(() => {
    if (typeof document === "undefined") return;
    const onChange = () => setVisible(document.visibilityState !== "hidden");
    document.addEventListener("visibilitychange", onChange);
    return () => document.removeEventListener("visibilitychange", onChange);
  }, []);
  return visible;
}

/** Layered activity prop rendered for built-in characters and cropped-photo fallbacks. */
function ActivityProp({
  activity,
  compact,
}: {
  activity: BotActivityState;
  compact: boolean;
}) {
  if (activity === "idle") return null;

  if (activity === "typing") {
    return (
      <span
        className={`bot-cue bot-cue-typing${compact ? " is-compact" : ""}`}
        aria-hidden="true"
      >
        <svg viewBox="0 0 36 16" width="100%" height="100%">
          {/* Miniature keyboard deck */}
          <rect
            x="2"
            y="8"
            width="32"
            height="7"
            rx="2.5"
            className="bot-kbd-base"
          />
          <rect x="5" y="10" width="4" height="2" rx="0.7" className="bot-kbd-key" />
          <rect x="10.5" y="10" width="4" height="2" rx="0.7" className="bot-kbd-key" />
          <rect x="16" y="10" width="4" height="2" rx="0.7" className="bot-kbd-key" />
          <rect x="21.5" y="10" width="4" height="2" rx="0.7" className="bot-kbd-key" />
          <rect x="27" y="10" width="4" height="2" rx="0.7" className="bot-kbd-key" />
          {/* Left & right alternating character hands */}
          <ellipse cx="11" cy="6.5" rx="4.2" ry="3.2" className="bot-hand bot-hand-l" />
          <ellipse cx="25" cy="6.5" rx="4.2" ry="3.2" className="bot-hand bot-hand-r" />
        </svg>
      </span>
    );
  }

  if (activity === "reading") {
    return (
      <span
        className={`bot-cue bot-cue-reading${compact ? " is-compact" : ""}`}
        aria-hidden="true"
      >
        <svg viewBox="0 0 34 18" width="100%" height="100%">
          <path
            d="M3 4.5 C9 2.5, 14 3.5, 17 5.5 C20 3.5, 25 2.5, 31 4.5 L31 15.5 C25 13.5, 20 14.5, 17 16.5 C14 14.5, 9 13.5, 3 15.5 Z"
            className="bot-book-pages"
          />
          <line x1="17" y1="5.5" x2="17" y2="16.5" className="bot-book-spine" />
          <line x1="6.5" y1="7.5" x2="13.5" y2="8.2" className="bot-book-line bot-line-1" />
          <line x1="6.5" y1="10.8" x2="13.5" y2="11.5" className="bot-book-line bot-line-2" />
          <line x1="20.5" y1="8.2" x2="27.5" y2="7.5" className="bot-book-line bot-line-3" />
          <path d="M17 5.5 C20 3.5, 25 2.5, 30 4.5 L30 14.5 C25 13, 20 14, 17 16 Z" className="bot-book-turn" />
        </svg>
      </span>
    );
  }

  if (activity === "thinking") {
    return (
      <span
        className={`bot-cue bot-cue-thinking${compact ? " is-compact" : ""}`}
        aria-hidden="true"
      >
        <span className="bot-dot bot-dot-1" />
        <span className="bot-dot bot-dot-2" />
        <span className="bot-dot bot-dot-3" />
      </span>
    );
  }

  if (activity === "working") {
    return (
      <span
        className={`bot-cue bot-cue-working${compact ? " is-compact" : ""}`}
        aria-hidden="true"
      >
        <span className="bot-work-ring" />
      </span>
    );
  }

  if (activity === "waiting") {
    return (
      <span
        className={`bot-cue bot-cue-waiting${compact ? " is-compact" : ""}`}
        aria-hidden="true"
      >
        <span className="bot-pause-bar" />
        <span className="bot-pause-bar" />
      </span>
    );
  }

  if (activity === "listening") {
    return (
      <span
        className={`bot-cue bot-cue-listening${compact ? " is-compact" : ""}`}
        aria-hidden="true"
      >
        <span className="bot-wave bot-wave-1" />
        <span className="bot-wave bot-wave-2" />
        <span className="bot-wave bot-wave-3" />
      </span>
    );
  }

  if (activity === "speaking") {
    return (
      <span
        className={`bot-cue bot-cue-speaking${compact ? " is-compact" : ""}`}
        aria-hidden="true"
      >
        <span className="bot-eq bot-eq-1" />
        <span className="bot-eq bot-eq-2" />
        <span className="bot-eq bot-eq-3" />
      </span>
    );
  }

  if (activity === "done") {
    return (
      <span
        className={`bot-cue bot-cue-done${compact ? " is-compact" : ""}`}
        aria-hidden="true"
      >
        <svg viewBox="0 0 16 16" width="100%" height="100%">
          <path
            d="M3.5 8.5 L6.8 11.6 L12.8 4.8"
            fill="none"
            stroke="currentColor"
            strokeWidth="2.3"
            strokeLinecap="round"
            strokeLinejoin="round"
          />
        </svg>
      </span>
    );
  }

  return (
    <span
      className={`bot-cue bot-cue-${activity}${compact ? " is-compact" : ""}`}
      aria-hidden="true"
    >
      {activity === "error" ? "!" : "■"}
    </span>
  );
}

function AvatarVideoLoop({
  botId,
  assetId,
  playing,
  onReady,
}: {
  botId: string;
  assetId: string;
  playing: boolean;
  onReady: (ready: boolean) => void;
}) {
  const [url, setUrl] = useState<string>("");
  const videoRef = useRef<HTMLVideoElement>(null);

  useEffect(() => {
    let active = true;
    onReady(false);
    setUrl("");
    void acquireMotionClipUrl(botId, assetId)
      .then((nextUrl) => {
        if (active) setUrl(nextUrl);
      })
      .catch(() => {
        if (active) {
          setUrl("");
          onReady(false);
        }
      });
    return () => {
      active = false;
      releaseMotionClipUrl(botId, assetId);
    };
  }, [botId, assetId, onReady]);

  useEffect(() => {
    const el = videoRef.current;
    if (!el || !url) return;
    if (playing) {
      void el.play().catch(() => undefined);
    } else {
      el.pause();
    }
  }, [playing, url]);

  if (!url) return null;

  return (
    <video
      ref={videoRef}
      className="bot-avatar-video"
      src={url}
      muted
      loop
      playsInline
      autoPlay={playing}
      preload="auto"
      aria-hidden="true"
      onLoadedData={() => onReady(true)}
      onError={() => onReady(false)}
    />
  );
}

export function BotAvatar({
  profile,
  size = 38,
  botId = "",
  activity = "idle",
  variant = "full",
  paused = false,
}: {
  profile: Pick<BotProfile, "shape" | "color" | "avatar_image" | "motion">;
  size?: number;
  botId?: string;
  activity?: BotActivityState;
  variant?: "compact" | "full";
  paused?: boolean;
}) {
  const Icon = icons[profile.shape] || Box;
  const reducedMotion = useReducedMotion();
  const pageVisible = usePageVisible();
  const motionEnabled = profile.motion?.enabled !== false;
  const root = useRef<HTMLSpanElement>(null);
  const [inView, setInView] = useState(true);
  useEffect(() => {
    if (!root.current || typeof IntersectionObserver === "undefined") return;
    const observer = new IntersectionObserver(([entry]) =>
      setInView(entry.isIntersecting),
    );
    observer.observe(root.current);
    return () => observer.disconnect();
  }, []);
  const animate =
    inView && motionEnabled && !reducedMotion && !paused && pageVisible;

  const photo = useMemo(
    () =>
      isBotAvatarImage(profile.avatar_image) ? profile.avatar_image : undefined,
    [profile.avatar_image],
  );

  const slot = clipSlotForState(activity);
  const clipAssetId = profile.motion?.clips?.[slot] || "";
  const [videoReady, setVideoReady] = useState(false);

  // Only mount a <video> player when motion is enabled, a clip is assigned for
  // the current state, and we are not in reduced-motion mode.
  const shouldUseVideo = Boolean(clipAssetId && animate && variant === "full");
  useEffect(() => {
    if (!shouldUseVideo) setVideoReady(false);
  }, [shouldUseVideo, clipAssetId]);

  const compact = variant === "compact";
  const stateClass = `bot-state-${activity}`;
  const motionClass = animate ? "is-animated" : "is-still";
  const videoClass = shouldUseVideo && videoReady ? "has-video" : "";

  return (
    <span
      className={`bot-avatar ${photo ? "bot-photo-wrap" : "bot-char-wrap"} ${stateClass} ${motionClass} ${videoClass}${compact ? " is-compact" : ""}`}
      style={{ width: size, height: size, color: colors[profile.color] }}
      ref={root}
      data-activity={activity}
      data-motion={animate ? "on" : "off"}
      title={activity !== "idle" ? MOTION_STATE_LABELS[activity] : undefined}
      aria-hidden="true"
    >
      <span className="bot-avatar-stage">
        {photo ? (
          <img
            className="bot-photo-img"
            src={photo}
            width={size}
            height={size}
            alt=""
          />
        ) : (
          <span className="bot-char-body">
            <Icon size={size} fill="currentColor" strokeWidth={1.6} />
            <i className="bot-eye bot-eye-l" />
            <i className="bot-eye bot-eye-r" />
          </span>
        )}
        {shouldUseVideo && (
          <AvatarVideoLoop
            botId={botId}
            assetId={clipAssetId}
            playing={animate}
            onReady={setVideoReady}
          />
        )}
      </span>
      {!(shouldUseVideo && videoReady) && (
        <ActivityProp activity={activity} compact={compact} />
      )}
    </span>
  );
}
