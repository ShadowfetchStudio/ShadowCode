/** Ref-counted Blob URL cache and IPC helpers for local per-bot H.264 MP4 avatar clips.
 * Prevents duplicate reads and revokes Blob URLs when no component uses a clip. */

import { invoke, isNative } from "./transport";

type CacheEntry = {
  url: string;
  refs: number;
  promise?: Promise<string>;
};

const cache = new Map<string, CacheEntry>();

function cacheKey(botId: string, assetId: string): string {
  return `${botId || "_draft"}:${assetId}`;
}

export async function pickBotMotionClip(): Promise<string | null> {
  if (!isNative()) return null;
  return invoke<string | null>("pick_bot_motion_clip");
}

export async function importBotMotionClip(
  botId: string,
  sourcePath: string,
): Promise<{ asset_id: string; bytes: number }> {
  return invoke<{ asset_id: string; bytes: number }>("import_bot_motion_clip", {
    botId: botId || "_draft",
    sourcePath,
  });
}

export async function discardBotMotionClips(
  botId: string,
  assetIds: string[],
): Promise<void> {
  if (!assetIds.length || !isNative()) return;
  await invoke("discard_bot_motion_clips", {
    botId: botId || "_draft",
    assetIds,
  });
}

export function acquireMotionClipUrl(
  botId: string,
  assetId: string,
): Promise<string> {
  const key = cacheKey(botId, assetId);
  const existing = cache.get(key);
  if (existing) {
    existing.refs += 1;
    return existing.promise ?? Promise.resolve(existing.url);
  }

  const entry: CacheEntry = { url: "", refs: 1 };
  const promise = (async () => {
    if (!isNative()) {
      throw new Error("Local motion clips require the desktop app.");
    }
    const raw = await invoke<ArrayBuffer | number[]>("read_bot_motion_clip", {
      botId: botId || "_draft",
      assetId,
    });
    const bytes =
      raw instanceof ArrayBuffer
        ? new Uint8Array(raw)
        : new Uint8Array(raw);
    const blob = new Blob([bytes], { type: "video/mp4" });
    const url = URL.createObjectURL(blob);
    if (entry.refs <= 0) {
      URL.revokeObjectURL(url);
      if (cache.get(key) === entry) cache.delete(key);
      throw new Error("Clip released before load completed.");
    }
    entry.url = url;
    entry.promise = undefined;
    return url;
  })().catch((err) => {
    if (cache.get(key) === entry) {
      cache.delete(key);
    }
    throw err;
  });

  entry.promise = promise;
  cache.set(key, entry);
  return promise;
}

export function releaseMotionClipUrl(botId: string, assetId: string): void {
  const key = cacheKey(botId, assetId);
  const entry = cache.get(key);
  if (!entry) return;
  entry.refs -= 1;
  if (entry.refs <= 0) {
    if (entry.url) URL.revokeObjectURL(entry.url);
    cache.delete(key);
  }
}

export function activeMotionClipCacheSize(): number {
  return cache.size;
}

/** Validate frame decoding in the same webview that will play the loop. */
export async function verifyMotionFrame(botId: string, assetId: string) {
  const url = await acquireMotionClipUrl(botId, assetId);
  const video = document.createElement("video");
  try {
    await new Promise<void>((resolve, reject) => {
      const fail = () => reject(new Error("This MP4 could not be decoded. Choose a playable H.264 clip."));
      const timer = setTimeout(fail, 10000);
      video.onloadeddata = () => {
        clearTimeout(timer);
        if (video.videoWidth && video.videoHeight) resolve();
        else fail();
      };
      video.onerror = () => { clearTimeout(timer); fail(); };
      video.muted = true;
      video.playsInline = true;
      video.preload = "auto";
      video.src = url;
      video.load();
    });
  } finally {
    video.onloadeddata = video.onerror = null;
    video.removeAttribute("src");
    video.load();
    releaseMotionClipUrl(botId, assetId);
  }
}
