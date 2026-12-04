import { useState } from "react";
import {
  FileEdit,
  Monitor,
  PanelsTopLeft,
  Plug,
  Send,
  ShieldCheck,
  Terminal,
  BookOpen,
} from "lucide-react";
import {
  normalizedAbilities,
  type BotAbilities,
  type BotApprovalMode,
  type BotProfile,
} from "../lib/bots";

type Props = {
  profile: BotProfile;
  canConnectApps: boolean;
  locked: boolean;
  onSaveProfile: (next: BotProfile) => Promise<void>;
  onOpenApps: () => void;
  onOpenKnowledge: () => void;
  onOpenSkills: () => void;
  onOpenMcp: () => void;
  onOpenPermissions: () => void;
};

const ABILITY_ROWS: {
  key: Exclude<keyof BotAbilities, "approval_mode">;
  label: string;
  description: string;
  Icon: typeof Monitor;
}[] = [
  {
    key: "computer_use",
    label: "Local Computer Use",
    description:
      "Inspect, click, type, scroll, and capture screenshots in connected Mac apps.",
    Icon: Monitor,
  },
  {
    key: "shell_commands",
    label: "Shell Commands",
    description:
      "Run local terminal commands, builds, and checks in the project sandbox.",
    Icon: Terminal,
  },
  {
    key: "file_edits",
    label: "File Edits",
    description:
      "Create, modify, and refactor project files with automatic Rewind checkpoints.",
    Icon: FileEdit,
  },
  {
    key: "bot_handoff",
    label: "Peer Bot Handoff",
    description:
      "Send approved task handoffs and status notes to other bots in this project.",
    Icon: Send,
  },
];

const APPROVAL_OPTIONS: { value: BotApprovalMode; label: string; hint: string }[] = [
  {
    value: "",
    label: "Project default",
    hint: "Use this project's normal approval settings.",
  },
  {
    value: "always_ask",
    label: "Always ask",
    hint: "Require explicit approval before every command, file edit, or Mac app action.",
  },
  {
    value: "allow_safe_reads",
    label: "Allow safe reads",
    hint: "Read project files freely; ask before writes, commands, and Mac app control.",
  },
  {
    value: "auto_approve_project",
    label: "Auto-approve project",
    hint: "Follow project auto-approve rules while keeping Mac app approvals active.",
  },
];

export function BotAbilitiesPanel({
  profile,
  canConnectApps,
  locked,
  onSaveProfile,
  onOpenApps,
  onOpenKnowledge,
  onOpenSkills,
  onOpenMcp,
  onOpenPermissions,
}: Props) {
  const abilities = normalizedAbilities(profile);
  const [saving, setSaving] = useState(false);
  const [status, setStatus] = useState("");
  const [error, setError] = useState("");

  async function updateAbilities(patch: Partial<BotAbilities>) {
    if (locked || saving) return;
    setSaving(true);
    setError("");
    setStatus("");
    const nextAbilities: BotAbilities = { ...abilities, ...patch };
    try {
      await onSaveProfile({ ...profile, abilities: nextAbilities });
      setStatus("Saved");
    } catch (e) {
      setError(e instanceof Error ? e.message : String(e));
    } finally {
      setSaving(false);
    }
  }

  const appCount = profile.apps?.length ?? 0;
  const knowledgeCount = profile.knowledge_files?.length ?? 0;

  return (
    <section className="bot-abilities" aria-label="Bot abilities and permissions">
      <div className="bot-detail-card">
        <h3>Custom abilities</h3>
        <div className="bot-ability-list">
          {ABILITY_ROWS.map(({ key, label, description, Icon }) => {
            const on = abilities[key];
            return (
              <div className="bot-ability-row" key={key}>
                <span className="bot-ability-icon" aria-hidden="true">
                  <Icon size={15} />
                </span>
                <span className="bot-ability-copy">
                  <strong>{label}</strong>
                  <small>{description}</small>
                </span>
                <button
                  type="button"
                  role="switch"
                  aria-checked={on}
                  aria-label={label}
                  className={`bot-switch ${on ? "on" : ""}`}
                  disabled={locked || saving}
                  onClick={() => void updateAbilities({ [key]: !on })}
                >
                  <span className="bot-switch-thumb" />
                </button>
              </div>
            );
          })}
        </div>
      </div>

      <div className="bot-detail-card">
        <h3>
          <ShieldCheck size={13} aria-hidden="true" /> Approval rules
        </h3>
        <div className="bot-approval-select">
          <label htmlFor="bot-approval-mode" className="sr-only">
            Approval policy
          </label>
          <select
            id="bot-approval-mode"
            aria-label="Approval policy"
            value={abilities.approval_mode || ""}
            disabled={locked || saving}
            onChange={(e) =>
              void updateAbilities({
                approval_mode: e.target.value as BotApprovalMode,
              })
            }
          >
            {APPROVAL_OPTIONS.map((opt) => (
              <option key={opt.value} value={opt.value}>
                {opt.label}
              </option>
            ))}
          </select>
          <p className="hint">
            {
              (
                APPROVAL_OPTIONS.find(
                  (o) => o.value === (abilities.approval_mode || ""),
                ) || APPROVAL_OPTIONS[0]
              ).hint
            }
          </p>
        </div>
        <button
          type="button"
          className="bot-detail-link"
          onClick={onOpenPermissions}
        >
          <ShieldCheck size={15} aria-hidden="true" />
          Global computer permissions
        </button>
      </div>

      <div className="bot-detail-card">
        <h3>Connections &amp; extensions</h3>
        {canConnectApps && (
          <button
            type="button"
            className="bot-detail-link"
            onClick={onOpenApps}
          >
            <Monitor size={15} aria-hidden="true" />
            <span>Connected Mac apps</span>
            <span className="bot-count-pill">{appCount}</span>
          </button>
        )}
        <button
          type="button"
          className="bot-detail-link"
          onClick={onOpenKnowledge}
        >
          <BookOpen size={15} aria-hidden="true" />
          <span>Project knowledge files</span>
          <span className="bot-count-pill">{knowledgeCount}</span>
        </button>
        <button
          type="button"
          className="bot-detail-link"
          onClick={onOpenSkills}
        >
          <PanelsTopLeft size={15} aria-hidden="true" />
          <span>Skills catalog</span>
        </button>
        <button type="button" className="bot-detail-link" onClick={onOpenMcp}>
          <Plug size={15} aria-hidden="true" />
          <span>MCP servers &amp; tools</span>
        </button>
      </div>

      {error && (
        <p role="alert" className="error">
          {error}
        </p>
      )}
      {status && !error && (
        <p role="status" className="hint">
          {status}
        </p>
      )}
    </section>
  );
}
