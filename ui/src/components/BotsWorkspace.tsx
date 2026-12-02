import { useEffect, useRef, useState, type ReactNode } from "react";
import {
  Bot as BotIcon,
  Plus,
  PanelRight,
  PanelsTopLeft,
  Pin,
  Monitor,
  Paperclip,
  Plug,
  FolderOpen,
  Copy,
  Settings2,
  Star,
  X,
} from "lucide-react";
import { BotTemplate, TeachBot, BotVoice } from "./BotExtras";
import { BotComputer } from "./BotComputer";
import { BotPaneHandles } from "./BotPaneHandles";
import { BotExchangeContext, BotExchangeDialog } from "./BotExchange";
import { api } from "../api";
import {
  botsApi,
  newProfile,
  type Bot,
  type BotFile,
  type BotProfile,
} from "../lib/bots";
import { readStore, writeStore } from "../lib/storage";
import { canPickFiles } from "../lib/transport";
import { BotAvatar, BotProfileDialog } from "./BotProfileDialog";
import { AutomationsPanel } from "./AutomationsPanel";
import { BADGE_LABELS, type Badge } from "../lib/badges";
import type { ToastKind } from "../hooks/useToasts";
import "./BotsWorkspace.css";

type Props = {
  workspace: string;
  sessionId: string;
  model: string;
  modelName?: string;
  locked: boolean;
  newRequest: number;
  jobRevision: string;
  badges: Record<string, Badge>;
  openSession: (id: string) => Promise<void>;
  onDeleteCurrent: () => Promise<void>;
  reply: { id: string; text: string } | null;
  onVoice: () => void;
  onVoiceTurn: (id: string, text: string) => Promise<void>;
  voiceBlocked: boolean;
  onPermissions: () => void;
  onConnect: () => void;
  onFile: (path: string) => void;
  onSkills: () => void;
  onFiles: () => void;
  toast: (text: string, kind?: ToastKind) => void;
  renderChat: (bot: Bot) => ReactNode;
};
function BotLibrary({
  id,
  revision,
  onFile,
}: {
  id: string;
  revision: string;
  onFile: (path: string) => void;
}) {
  const [list, setList] = useState({
    files: [] as BotFile[],
    loading: true,
    error: "",
  });
  const [retry, setRetry] = useState(0);
  const search = useRef<HTMLInputElement>(null);
  const [filter, setFilter] = useState("All");
  const [query, setQuery] = useState("");
  const [sort, setSort] = useState("Newest");
  const key = "shadow:bot-stars:" + id;
  const [stars, setStars] = useState<string[]>(() => {
    try {
      const a = JSON.parse(readStore(key) || "[]");
      return Array.isArray(a) ? a : [];
    } catch {
      return [];
    }
  });
  useEffect(() => {
    let current = true;
    setList((previous) => ({ ...previous, loading: true, error: "" }));
    botsApi
      .files(id)
      .then((r) => {
        if (current) setList({ files: r.files, loading: false, error: "" });
      })
      .catch((e) => {
        if (current)
          setList((previous) => ({
            ...previous,
            loading: false,
            error:
              (e instanceof Error ? e.message : String(e)) ||
              "The request failed.",
          }));
      });
    return () => {
      current = false;
    };
  }, [id, revision, retry]);
  const { files, loading, error } = list;
  const items = files.filter((f) => {
    const media = /\.(png|jpe?g|gif|webp|svg|mp[34]|mov|wav|webm)$/i.test(
      f.path,
    );
    return (
      (filter === "All" || (filter === "Media" ? media : !media)) &&
      f.path.toLowerCase().includes(query.toLowerCase()) &&
      (sort !== "Starred" || stars.includes(f.path))
    );
  });
  if (sort === "Name") items.sort((a, b) => a.path.localeCompare(b.path));
  return (
    <section className="bot-library" aria-label="Bot library">
      <input
        ref={search}
        aria-label="Search bot files"
        placeholder="Search library"
        value={query}
        onChange={(e) => setQuery(e.target.value)}
      />
      <div className="bot-filters">
        {["All", "Media", "Files"].map((x) => (
          <button
            key={x}
            aria-pressed={filter === x}
            onClick={() => setFilter(x)}
          >
            {x}
          </button>
        ))}
        <select
          aria-label="Sort and filter"
          value={sort}
          onChange={(e) => setSort(e.target.value)}
        >
          {["Newest", "Name", "Starred"].map((x) => (
            <option key={x}>{x}</option>
          ))}
        </select>
      </div>
      {loading && (
        <p role="status" className="hint">
          {files.length ? "Refreshing bot files…" : "Loading bot files…"}
        </p>
      )}
      {error && (
        <>
          <p role="alert">
            {files.length
              ? "Couldn’t refresh the bot library."
              : "Couldn’t load the bot library."}{" "}
            {error}
          </p>
          <button
            type="button"
            className="ghost"
            onClick={() => {
              search.current?.focus();
              setRetry((n) => n + 1);
            }}
          >
            Retry loading files
          </button>
        </>
      )}
      {!loading && !error && !items.length && (
        <p role="status" className="hint">
          {files.length
            ? "No files match the current search and filters."
            : "No bot files yet. Files this bot changes and its attachments appear here."}
        </p>
      )}
      {items.map((f) => (
        <div className="bot-file" key={f.path}>
          <button title={f.path} onClick={() => onFile(f.path)}>
            <Paperclip size={14} />
            {f.path}
          </button>
          <button
            aria-label={"Star " + f.path}
            aria-pressed={stars.includes(f.path)}
            onClick={() => {
              const next = stars.includes(f.path)
                ? stars.filter((s) => s !== f.path)
                : [...stars, f.path];
              setStars(next);
              writeStore(key, JSON.stringify(next));
            }}
          >
            <Star size={14} />
          </button>
        </div>
      ))}
    </section>
  );
}

export function BotsWorkspace(p: Props) {
  const [bots, setBots] = useState<Bot[]>([]);
  const [loaded, setLoaded] = useState(false);
  const [error, setError] = useState("");
  const [retry, setRetry] = useState(0);
  const [extra, setExtra] = useState<"share" | "import" | "teach" | null>(null);
  const [voiceBot, setVoiceBot] = useState("");
  const [exchange, setExchange] = useState<{
    bot: string;
    peer: string;
  } | null>(null);
  const [showHidden, setShowHidden] = useState(false);
  const [editor, setEditor] = useState<{
    id?: string;
    profile: BotProfile;
    focusApps?: boolean;
  } | null>(null);
  const [tab, setTab] = useState<"Activity" | "Library" | null>(null);
  const detailsButton = useRef<HTMLButtonElement>(null);
  const workspaceElement = useRef<HTMLElement>(null);
  const alive = useRef(true);
  const latest = useRef(p);
  latest.current = p;
  const active = bots.find((b) => b.id === p.sessionId);
  const peers = bots.filter((b) => b.id !== p.sessionId);
  const canConnectApps =
    active && /Mac/i.test(navigator.platform) && canPickFiles();
  const lastRequest = useRef(p.newRequest);
  useEffect(() => {
    if (lastRequest.current !== p.newRequest) {
      lastRequest.current = p.newRequest;
      setEditor({ profile: newProfile() });
    }
  }, [p.newRequest]);
  useEffect(() => {
    let current = true;
    alive.current = true;
    botsApi
      .list()
      .then((rows) => {
        if (!current) return;
        setBots(rows);
        setLoaded(true);
        setError("");
        const ctx = latest.current;
        if (rows.some((b) => b.id === ctx.sessionId)) return;
        const saved = readStore("shadow:last-bot:" + p.workspace);
        const initial =
          rows.find((b) => b.id === saved && !b.profile.hidden) ||
          rows.find((b) => b.profile.primary) ||
          rows.find((b) => !b.profile.hidden);
        if (initial && !ctx.locked) void ctx.openSession(initial.id);
      })
      .catch((e) => {
        if (current) {
          setError(String(e));
          setLoaded(true);
        }
      });
    return () => {
      current = false;
      alive.current = false;
    };
  }, [p.workspace, retry]);
  function open(bot: Bot) {
    writeStore("shadow:last-bot:" + p.workspace, bot.id);
    void p.openSession(bot.id);
  }
  async function save(profile: BotProfile) {
    if (!editor) return;
    const { id, bots: updated } = editor.id
      ? await botsApi.save(editor.id, profile)
      : await botsApi.create(p.workspace, profile, p.model);
    if (!alive.current) return;
    const bot = { id, profile };
    setBots(updated);
    setEditor(null);
    if (!editor.id) open(bot);
  }
  async function remove() {
    if (!editor?.id) return;
    const id = editor.id;
    await api.deleteSession(id);
    if (!alive.current) return;
    const remaining = bots.filter((b) => b.id !== id);
    setBots(remaining);
    setEditor(null);
    if (id === p.sessionId) {
      const next = remaining.find((b) => !b.profile.hidden);
      if (next) open(next);
      else await p.onDeleteCurrent();
    }
  }
  const visible = bots.filter((b) => b.profile.hidden === showHidden);
  const groups = new Map<string, Bot[]>();
  for (const bot of visible) {
    const group =
      bot.profile.pinned || bot.profile.primary
        ? "Pinned bots"
        : bot.profile.section || "Bots";
    groups.set(group, [...(groups.get(group) || []), bot]);
  }
  const create = () => setEditor({ profile: newProfile() });
  return (
    <div className="bots-frame">
      <section
        className={"bots-workspace" + (tab && active ? " details-open" : "")}
        ref={workspaceElement}
        aria-label="Bots workspace"
      >
        <aside className="bots-roster" id="bots-roster">
          <header>
            <h2>Bots</h2>
            <button
              className="icon-btn"
              aria-label="New bot"
              title="New bot"
              disabled={p.locked || !loaded || !!error}
              onClick={create}
            >
              <Plus size={18} />
            </button>
          </header>
          <div className="bot-list">
            {[...groups.keys()]
              .sort((a, b) =>
                a === b
                  ? 0
                  : a === "Pinned bots"
                    ? -1
                    : b === "Pinned bots"
                      ? 1
                      : a.localeCompare(b),
              )
              .map((group) => (
                <section key={group}>
                  <h3>
                    {group === "Pinned bots" && <Pin size={12} />} {group}
                  </h3>
                  {groups.get(group)!.map((bot) => (
                    <button
                      className="bot-row"
                      aria-current={active?.id === bot.id ? "page" : undefined}
                      key={bot.id}
                      disabled={p.locked}
                      onClick={() => open(bot)}
                      onDoubleClick={() =>
                        setEditor({ id: bot.id, profile: bot.profile })
                      }
                      onContextMenu={(e) => {
                        e.preventDefault();
                        setEditor({ id: bot.id, profile: bot.profile });
                      }}
                    >
                      <BotAvatar profile={bot.profile} />
                      <span>
                        <strong>{bot.profile.name}</strong>
                        <small>
                          {p.badges[bot.id]
                            ? BADGE_LABELS[p.badges[bot.id]]
                            : bot.profile.label ||
                              (bot.profile.primary ? "Main bot" : "")}
                        </small>
                      </span>
                    </button>
                  ))}
                </section>
              ))}
          </div>
          {showHidden && visible.length === 0 && (
            <p className="hint bot-empty-roster">No hidden bots.</p>
          )}
          <footer>
            {(showHidden || bots.some((b) => b.profile.hidden)) && (
              <button
                type="button"
                title={showHidden ? "Show roster" : "Hidden bots"}
                aria-label={showHidden ? "Show roster" : "Hidden bots"}
                onClick={() => setShowHidden(!showHidden)}
              >
                <span>{showHidden ? "Show roster" : "Hidden bots"}</span>
              </button>
            )}
            <button
              type="button"
              title={canConnectApps ? "Connect apps" : "Manage MCP servers"}
              aria-label={
                canConnectApps ? "Connect apps" : "Manage MCP servers"
              }
              onClick={() => {
                if (canConnectApps)
                  setEditor({
                    id: active.id,
                    profile: active.profile,
                    focusApps: true,
                  });
                else p.onConnect();
              }}
            >
              <Plug size={16} aria-hidden="true" />
              <span>
                {canConnectApps ? "Connect apps" : "Manage MCP servers"}
              </span>
            </button>
            <button
              type="button"
              title="Import template"
              aria-label="Import template"
              onClick={() => setExtra("import")}
            >
              <Copy size={16} aria-hidden="true" />
              <span>Import template</span>
            </button>
            <button
              type="button"
              title="Skills"
              aria-label="Skills"
              onClick={p.onSkills}
            >
              <PanelsTopLeft size={16} aria-hidden="true" />
              <span>Skills</span>
            </button>
          </footer>
        </aside>
        <section className="bot-chat">
          <BotPaneHandles
            workspace={workspaceElement}
            detailsOpen={!!(tab && active)}
          />
          {active ? (
            <>
              <header className="bot-chat-heading">
                <button
                  className="bot-person"
                  onClick={() =>
                    setEditor({ id: active.id, profile: active.profile })
                  }
                >
                  <BotAvatar profile={active.profile} size={32} />
                  <span>
                    <strong>{active.profile.name}</strong>
                    <small>
                      {active.profile.label || p.modelName || "Choose a model"}
                    </small>
                  </span>
                </button>
                <span className="grow" />
                <button
                  className="ghost"
                  aria-label="Voice chat"
                  aria-pressed={voiceBot === active.id}
                  onClick={() =>
                    setVoiceBot(voiceBot === active.id ? "" : active.id)
                  }
                >
                  Voice
                </button>
                <button className="ghost" onClick={() => setExtra("share")}>
                  Share
                </button>
                <button
                  className="icon-btn"
                  ref={detailsButton}
                  aria-label="Conversation details"
                  aria-expanded={!!tab}
                  onClick={() => setTab(tab ? null : "Activity")}
                >
                  <PanelRight size={17} />
                </button>
              </header>
              {voiceBot === active.id && (
                <BotVoice
                  key={active.id}
                  settingsKey={"shadow:bot-voice:" + active.id}
                  blocked={p.voiceBlocked}
                  onEnd={() => setVoiceBot("")}
                  onSend={(text) => p.onVoiceTurn(active.id, text)}
                  reply={p.reply}
                  onSettings={p.onVoice}
                />
              )}
              <BotExchangeContext.Provider
                value={{
                  peers,
                  open: (peer) => setExchange({ bot: active.id, peer }),
                }}
              >
                {p.renderChat(active)}
              </BotExchangeContext.Provider>
            </>
          ) : (
            <div className="bot-empty">
              <BotIcon size={38} />
              <h2>
                {loaded
                  ? bots.length
                    ? "Choose a bot"
                    : "Create your first bot"
                  : "Opening bots…"}
              </h2>
              {error ? (
                <>
                  <p role="alert">{error}</p>
                  <button onClick={() => setRetry((n) => n + 1)}>Retry</button>
                </>
              ) : (
                loaded &&
                !bots.length && (
                  <>
                    <p>Give it a name and a job on this computer.</p>
                    <button
                      className="primary"
                      disabled={p.locked}
                      onClick={create}
                    >
                      Create a bot
                    </button>
                  </>
                )
              )}
            </div>
          )}
        </section>
        {active && tab && (
          <aside
            className="bot-details"
            id="bot-details"
            aria-label="Conversation details"
            onKeyDown={(e) => {
              if (e.key === "Escape") {
                e.preventDefault();
                e.stopPropagation();
                setTab(null);
                detailsButton.current?.focus();
              }
            }}
          >
            <header>
              <h2>Details</h2>
              <button
                type="button"
                className="icon-btn"
                aria-label="Close details"
                autoFocus
                onClick={() => {
                  setTab(null);
                  detailsButton.current?.focus();
                }}
              >
                <X size={16} aria-hidden="true" />
              </button>
            </header>
            <div className="bot-details-avatar">
              <BotAvatar profile={active.profile} size={54} />
              <strong>{active.profile.name}</strong>
            </div>
            <nav aria-label="Details sections">
              {(["Activity", "Library"] as const).map((t) => (
                <button
                  key={t}
                  aria-pressed={t === tab}
                  onClick={() => setTab(t)}
                >
                  {t}
                </button>
              ))}
            </nav>
            {tab === "Library" ? (
              <BotLibrary
                key={active.id}
                id={active.id}
                revision={p.jobRevision}
                onFile={p.onFile}
              />
            ) : (
              <>
                <h3>Computer</h3>
                <button
                  className="bot-detail-link"
                  title={p.workspace}
                  onClick={p.onFiles}
                >
                  <Monitor size={16} />
                  Project files on this computer
                  <FolderOpen size={14} />
                </button>
                {canConnectApps && (
                  <BotComputer
                    key={active.id}
                    botId={active.id}
                    apps={active.profile.apps || []}
                  />
                )}
                <button className="bot-detail-link" onClick={p.onPermissions}>
                  Computer permissions
                </button>
                <h3>Routines</h3>
                <AutomationsPanel
                  botId={active.id}
                  key={active.id}
                  onOpenSession={p.openSession}
                  toast={p.toast}
                />
                {peers.length > 0 && (
                  <>
                    <h3>Messages between bots</h3>
                    <button
                      className="bot-detail-link"
                      onClick={() =>
                        setExchange({ bot: active.id, peer: peers[0].id })
                      }
                    >
                      Open exchange
                    </button>
                  </>
                )}
                <h3>Voice chat</h3>
                <button
                  className="bot-detail-link"
                  onClick={() => setVoiceBot(active.id)}
                >
                  Start voice chat
                </button>
                <button className="bot-detail-link" onClick={p.onVoice}>
                  Voice input and language
                </button>
                <h3>Bot</h3>
                <button
                  className="bot-detail-link"
                  onClick={() => setExtra("teach")}
                >
                  Teach a task
                </button>
                <button
                  className="bot-detail-link"
                  onClick={() =>
                    setEditor({ id: active.id, profile: active.profile })
                  }
                >
                  <Settings2 size={16} />
                  Edit bot
                </button>
                <button
                  className="bot-detail-link"
                  onClick={() =>
                    setEditor({
                      profile: {
                        ...active.profile,
                        name: active.profile.name.slice(0, 74) + " copy",
                        hidden: false,
                        pinned: false,
                        primary: false,
                      },
                    })
                  }
                >
                  <Copy size={16} />
                  Duplicate profile
                </button>
              </>
            )}
          </aside>
        )}
        {active && exchange?.bot === active.id && (
          <BotExchangeDialog
            key={active.id}
            bot={active}
            peers={peers}
            initialPeer={exchange.peer}
            onClose={() => setExchange(null)}
          />
        )}
        {extra === "teach" && active && (
          <TeachBot
            profile={active.profile}
            onClose={() => setExtra(null)}
            onSave={async (profile) => {
              const r = await botsApi.save(active.id, profile);
              if (alive.current) setBots(r.bots);
            }}
          />
        )}
        {(extra === "import" || (extra === "share" && active)) && (
          <BotTemplate
            profile={extra === "share" ? active?.profile : undefined}
            onClose={() => setExtra(null)}
            onImport={(profile) => {
              setExtra(null);
              setEditor({ profile });
            }}
          />
        )}
        {editor && (
          <BotProfileDialog
            initial={editor.profile}
            editing={!!editor.id}
            focusApps={editor.focusApps}
            onDelete={remove}
            onClose={() => setEditor(null)}
            onSave={save}
          />
        )}
      </section>
    </div>
  );
}
