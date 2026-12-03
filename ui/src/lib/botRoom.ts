import { request } from "./transport";

export type RoomMessage = {
  id: number;
  ts: number;
  sender: "user";
  message: string;
  recipients: { id: string; name: string }[];
};
export type RoomPage = { messages: RoomMessage[]; has_older: boolean };
export type RoomDraft = {
  message: string;
  recipient_ids: string[];
  request_id: string;
};

export const botRoomApi = {
  history(workspace: string, before?: number) {
    const query = new URLSearchParams({ workspace, limit: "40" });
    if (before !== undefined) query.set("before", String(before));
    return request<RoomPage>(`/api/sessions/bot-room?${query}`);
  },
  post(workspace: string, draft: RoomDraft) {
    return request<{ message: RoomMessage }>("/api/sessions/bot-room", "POST", {
      workspace,
      ...draft,
    });
  },
};

// getRandomValues also works on the supported HTTP paired-device surface,
// where the secure-context-only crypto.randomUUID may be absent.
export function roomRequestId() {
  const bytes = crypto.getRandomValues(new Uint8Array(16));
  bytes[6] = (bytes[6] & 15) | 64;
  bytes[8] = (bytes[8] & 63) | 128;
  const hex = Array.from(bytes, (x) => x.toString(16).padStart(2, "0")).join(
    "",
  );
  return [
    hex.slice(0, 8),
    hex.slice(8, 12),
    hex.slice(12, 16),
    hex.slice(16, 20),
    hex.slice(20),
  ].join("-");
}
