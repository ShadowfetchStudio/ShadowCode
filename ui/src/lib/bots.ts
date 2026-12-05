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
  "arch",
  "capsule",
  "crystal",
  "dome",
  "gem",
  "leaf",
  "shield",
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
export type BotApprovalMode =
  | ""
  | "always_ask"
  | "allow_safe_reads"
  | "auto_approve_project";
export type BotAbilities = {
  computer_use: boolean;
  shell_commands: boolean;
  file_edits: boolean;
  bot_handoff: boolean;
  approval_mode?: BotApprovalMode;
};
export const defaultAbilities = (): BotAbilities => ({
  computer_use: true,
  shell_commands: true,
  file_edits: true,
  bot_handoff: true,
  approval_mode: "",
});
export function normalizedAbilities(profile?: Pick<BotProfile, "abilities">): BotAbilities {
  const a = profile?.abilities;
  return {
    computer_use: a?.computer_use ?? true,
    shell_commands: a?.shell_commands ?? true,
    file_edits: a?.file_edits ?? true,
    bot_handoff: a?.bot_handoff ?? true,
    approval_mode: a?.approval_mode ?? "",
  };
}
export type BotAvatarMotionState =
  | "idle"
  | "thinking"
  | "working"
  | "typing"
  | "reading"
  | "waiting"
  | "listening"
  | "speaking"
  | "done"
  | "error";

export type BotAvatarMotion = {
  enabled: boolean;
  clips?: Partial<Record<BotAvatarMotionState, string>>;
};

export const defaultMotion = (): BotAvatarMotion => ({
  enabled: true,
  clips: {},
});

export function normalizedMotion(
  profile?: Pick<BotProfile, "motion">,
): BotAvatarMotion {
  return {
    enabled: profile?.motion?.enabled ?? true,
    clips: profile?.motion?.clips ? { ...profile.motion.clips } : {},
  };
}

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
  abilities?: BotAbilities;
  motion?: BotAvatarMotion;
  primary?: boolean;
};
export type BotStarterPreset = {
  id: string;
  title: string;
  summary: string;
  profile: Partial<BotProfile>;
};
export const BOT_STARTER_PRESETS: BotStarterPreset[] = [
  {
    id: "mac-operator",
    title: "Mac Operator",
    summary: "Local computer use, window inspection & app automation",
    profile: {
      name: "Mac Operator",
      label: "Local Mac automation",
      shape: "shield",
      color: "Cyan",
      instructions:
        "Inspect connected Mac apps before acting. Confirm targets clearly, take a screenshot when visual confirmation helps, and report every action taken.",
      abilities: {
        computer_use: true,
        shell_commands: true,
        file_edits: true,
        bot_handoff: true,
        approval_mode: "always_ask",
      },
    },
  },
  {
    id: "code-reviewer",
    title: "Code Reviewer",
    summary: "Read-only diffs, bug & security audits",
    profile: {
      name: "Code Reviewer",
      label: "Diff & security audit",
      shape: "crystal",
      color: "Violet",
      instructions:
        "Review changes for correctness, edge cases, security risks, and test gaps. Keep feedback concise with exact file paths and line numbers.",
      abilities: {
        computer_use: false,
        shell_commands: true,
        file_edits: false,
        bot_handoff: true,
        approval_mode: "allow_safe_reads",
      },
    },
  },
  {
    id: "research-analyst",
    title: "Research Analyst",
    summary: "Synthesize project docs & local files",
    profile: {
      name: "Research Analyst",
      label: "Docs & file research",
      shape: "sparkle",
      color: "Blue",
      instructions:
        "Read project files and knowledge docs carefully, cite exact sources, and summarize findings in clear tables or bullet points.",
      abilities: {
        computer_use: false,
        shell_commands: false,
        file_edits: false,
        bot_handoff: true,
        approval_mode: "allow_safe_reads",
      },
    },
  },
  {
    id: "routine-runner",
    title: "Routine Runner",
    summary: "Scheduled checks, builds & status briefings",
    profile: {
      name: "Routine Runner",
      label: "Scheduled local checks",
      shape: "capsule",
      color: "Green",
      instructions:
        "Run scheduled project checks reliably, report pass/fail status concisely, and highlight only changes or failures that need attention.",
      abilities: {
        computer_use: true,
        shell_commands: true,
        file_edits: false,
        bot_handoff: true,
        approval_mode: "always_ask",
      },
    },
  },
  {
    id: "writer-editor",
    title: "Writer & Editor",
    summary: "Release notes, guides & clear prose",
    profile: {
      name: "Writer & Editor",
      label: "Docs & release notes",
      shape: "leaf",
      color: "Orange",
      instructions:
        "Draft clear, accurate user documentation and release notes grounded in verified repository changes. Ask before overwriting existing docs.",
      abilities: {
        computer_use: false,
        shell_commands: false,
        file_edits: true,
        bot_handoff: true,
        approval_mode: "always_ask",
      },
    },
  },
];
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
