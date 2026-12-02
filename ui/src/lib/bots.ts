import { request } from "./transport";

export const shapes = [
  "blob",
  "cloud",
  "square",
  "sparkle",
  "clover",
  "heart",
  "flower",
  "teardrop",
  "tablet",
  "wedge",
  "house",
  "star",
  "hex",
] as const;
export const colors = {
  Black: "#44424a",
  Brown: "#956346",
  Red: "#eb615e",
  Orange: "#ff9651",
  Yellow: "#ffc84c",
  Lemon: "#d8df55",
  Green: "#6eb984",
  Cyan: "#68c8ca",
  Blue: "#6b9deb",
  Violet: "#ad8ae0",
  Magenta: "#da83bb",
  Gray: "#9d9ca5",
};
export const MAX_BOT_INSTRUCTION_BYTES = 8000;
export type BotProcedure = { name: string; steps: string };
export type BotProfile = {
  name: string;
  label: string;
  instructions: string;
  section: string;
  pinned: boolean;
  hidden: boolean;
  shape: (typeof shapes)[number];
  color: keyof typeof colors;
  avatar_image?: string;
  apps?: string[];
  knowledge_files?: string[];
  procedures?: BotProcedure[];
  primary?: boolean;
};
export type Bot = { id: string; profile: BotProfile };
export type BotFile = { path: string; ts: number };
export type BotMessage = {
  id: number;
  ts: number;
  sender_id: string;
  sender: string;
  message: string;
};
export type BotExchangePage = { messages: BotMessage[]; has_older: boolean };
export const newProfile = (): BotProfile => ({
  name: "",
  label: "",
  instructions: "",
  section: "",
  pinned: false,
  hidden: false,
  shape: "blob",
  color: "Violet",
});
export const botsApi = {
  knowledgeMatches: (query: string) =>
    request<{ items: { path: string; kind: "file" }[]; truncated: boolean }>(
      `/api/workspace/mentions?${new URLSearchParams({ q: query, limit: "8", purpose: "bot-knowledge" })}`,
    ),
  async list() {
    const { bots } = await request<{ bots: Bot[] }>("/api/sessions/bots");
    return bots;
  },
  create: (workspace: string, profile: BotProfile, target_id: string) =>
    request<{ id: string; bots: Bot[] }>("/api/sessions/bots", "POST", {
      workspace,
      profile,
      target_id,
    }),
  save: (id: string, profile: BotProfile, expected_profile?: BotProfile) =>
    request<{ id: string; bots: Bot[] }>(
      `/api/sessions/${id}/bot-profile`,
      "POST",
      { profile, expected_profile },
    ),
  files: (id: string) =>
    request<{ files: BotFile[] }>(`/api/sessions/${id}/bot-files`),
  exchange: (id: string, peer: string, before?: number) => {
    const params = new URLSearchParams({ peer });
    if (before !== undefined) params.set("before", String(before));
    return request<BotExchangePage>(
      `/api/sessions/${id}/bot-exchange?${params}`,
    );
  },
};
