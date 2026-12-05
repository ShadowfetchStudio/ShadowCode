import { useEffect, useMemo, useRef, useState, type ReactNode } from "react";
import {
  Bot as BotIcon,
  Plus,
  PanelRight,
  MessagesSquare,
  Search,
  Archive,
  Users,
  Mic,
  Share2,
  PanelsTopLeft,
  Pin,
  Monitor,
  Paperclip,
  Plug,
  FolderOpen,
  Copy,
  Settings2,
  SlidersHorizontal,
  Star,
  X,
} from "lucide-react";
import { BotAbilitiesPanel } from "./BotAbilitiesPanel";
import { BotTemplate, BotVoice } from "./BotExtras";
import { BotFinder } from "./BotFinder";
import { BotProcedureEditor, TeachTaskContext } from "./BotProcedures";
import { BotRoom } from "./BotRoom";
import type { RoomMessage } from "../lib/botRoom";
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
import {
  MOTION_SHORT_LABELS,
  MOTION_STATE_LABELS,
  type BotActivityState,
} from "../lib/botMotion";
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
  botActivities?: Record<string, BotActivityState>;
  onVoiceActivity?: (
    botId: string,
    voice: { listening?: boolean; speaking?: boolean },
  ) => void;
  openSession: (id: string) => Promise<void>;
  onDeleteCurrent: () => Promise<void>;
  runningReplyId?: string;
  reply: { id: string; text: string } | null;
  onVoice: () => void;
  onUseProcedure: (text: string) => void;
  onRoomFollowUp: (
    project: string,
    recipient: string,
    note: RoomMessage,
  ) => Promise<void>;
  lastPlan?: string[];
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
const libraryPageSize = 60;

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
  const [page, setPage] = useState(0);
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
  const lastPage = Math.max(0, Math.ceil(items.length / libraryPageSize) - 1);
  const currentPage = Math.min(page, lastPage);
  const start = currentPage * libraryPageSize;
  const visibleItems = items.slice(start, start + libraryPageSize);
  return (
    <section className="bot-library" aria-label="Bot library">
      <input
        ref={search}
        aria-label="Search bot files"
        placeholder="Search library"
        value={query}
        onChange={(e) => {
          setPage(0);
          setQuery(e.target.value);
        }}
      />
      <div className="bot-filters">
        {["All", "Media", "Files"].map((x) => (
          <button
            key={x}
            aria-pressed={filter === x}
            onClick={() => {
              setPage(0);
              setFilter(x);
            }}
          >
            {x}
          </button>
        ))}
        <select
          aria-label="Sort and filter"
          value={sort}
          onChange={(e) => {
            setPage(0);
            setSort(e.target.value);
          }}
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
      {lastPage > 0 && (
        <nav aria-label="Bot library pages" className="bot-library-pages">
          <button
            type="button"
            aria-label="Previous page of files"
            disabled={currentPage === 0}
            onClick={() => setPage(currentPage - 1)}
          >
            Previous
          </button>
          <span role="status">
            {start + 1}–{start + visibleItems.length} of {items.length}
          </span>
          <button
            type="button"
            aria-label="Next page of files"
            disabled={currentPage === lastPage}
            onClick={() => setPage(currentPage + 1)}
          >
            Next
          </button>
        </nav>
      )}
      {visibleItems.map((f) => (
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
  const [initialBot, setInitialBot] = useState("");
  const [loaded, setLoaded] = useState(false);
  const [error, setError] = useState("");
  const [retry, setRetry] = useState(0);
  const [extra, setExtra] = useState<"share" | "import" | null>(null);
  const [procedureEditor, setProcedureEditor] = useState<{
    bot: Bot;
    name?: string;
  } | null>(null);
  const [voiceBot, setVoiceBot] = useState("");
  const [exchange, setExchange] = useState<{
    bot: string;
    peer: string;
  } | null>(null);
  const [rosterLimit, setRosterLimit] = useState(40);
  const [roomOpen, setRoomOpen] = useState(false);
  const [finderOpen, setFinderOpen] = useState(false);
  const [showHidden, setShowHidden] = useState(false);
  const [editor, setEditor] = useState<{
    id?: string;
    profile: BotProfile;
    focusApps?: boolean;
    revision?: number;
  } | null>(null);
  const [tab, setTab] = useState<"Activity" | "Abilities" | "Library" | null>(
    null,
  );
  const focusAfterRoom = useRef("");
  const detailsButton = useRef<HTMLButtonElement>(null);
  const workspaceElement = useRef<HTMLElement>(null);
  useEffect(() => {
    if (roomOpen || !focusAfterRoom.current) return;
    if (focusAfterRoom.current === p.sessionId)
      workspaceElement.current
        ?.querySelector<HTMLTextAreaElement>("form.composer textarea")
        ?.focus();
    focusAfterRoom.current = "";
  }, [roomOpen, p.sessionId]);
  const alive = useRef(true);
  const latest = useRef(p);
  latest.current = p;
  const active = bots.find((b) => b.id === p.sessionId);
  const peers = bots.filter((b) => b.id !== p.sessionId);
  const canConnectApps =
    active && /Mac/i.test(navigator.platform) && canPickFiles();
  const lastRequest = useRef(p.newRequest);
  useEffect(() => {
    if (lastRequest.current !== p.newRequest && loaded && !error && !p.locked) {
      lastRequest.current = p.newRequest;
      setEditor({ profile: newProfile() });
    }
  }, [p.newRequest, loaded, error, p.locked]);
  useEffect(() => {
    let current = true;
    alive.current = true;
    setLoaded(false);
    setError("");
    botsApi
      .list()
      .then((rows) => {
        if (!current) return;
        setBots(rows);
        setLoaded(true);
        setError("");
        const ctx = latest.current;
        const currentBot = rows.find((b) => b.id === ctx.sessionId);
        if (currentBot) {
          setShowHidden(currentBot.profile.hidden);
          return;
        }
        const saved = readStore("shadow:last-bot:" + p.workspace);
        const initial =
          rows.find((b) => b.id === saved && !b.profile.hidden) ||
          rows.find((b) => b.profile.primary && !b.profile.hidden) ||
          rows.find((b) => !b.profile.hidden);
        if (initial) setInitialBot(initial.id);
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
  useEffect(() => {
    if (!initialBot || p.locked) return;
    setInitialBot("");
    if (!active) void latest.current.openSession(initialBot);
  }, [initialBot, p.locked, active]);
  useEffect(() => {
    if (active && !active.profile.hidden)
      writeStore("shadow:last-bot:" + p.workspace, active.id);
  }, [active, p.workspace]);
  function open(bot: Bot) {
    void p.openSession(bot.id);
  }
  async function save(profile: BotProfile) {
    if (!editor) return;
    const { id, bots: updated } = editor.id
      ? await botsApi.save(editor.id, profile, editor.profile)
      : await botsApi.create(p.workspace, profile, p.model);
    if (!alive.current) return;
    const saved = updated.find((bot) => bot.id === id);
    setBots(updated);
    setEditor(null);
    if (saved && (!editor.id || id === p.sessionId)) {
      setShowHidden(saved.profile.hidden);
      if (!editor.id) open(saved);
    }
  }
  async function reloadEditor() {
    if (!editor?.id) return;
    const rows = await botsApi.list();
    if (!alive.current) return;
    setBots(rows);
    const bot = rows.find((row) => row.id === editor.id);
    if (!bot) throw Error("This bot is no longer in the project.");
    setEditor({
      id: bot.id,
      profile: bot.profile,
      revision: (editor.revision || 0) + 1,
    });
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
      if (next) {
        setShowHidden(false);
        open(next);
      } else await p.onDeleteCurrent();
    }
  }
  const roster = useMemo(() => {
    const groups = new Map<string, Bot[]>();
    let count = 0;
    for (const bot of bots) {
      if (bot.profile.hidden !== showHidden) continue;
      count++;
      // Reserve the empty key for pinned bots. A user can name a section "Pinned bots".
      const key =
        bot.profile.pinned || bot.profile.primary
          ? ""
          : bot.profile.section || "Bots";
      const members = groups.get(key);
      if (members) members.push(bot);
      else groups.set(key, [bot]);
    }
    const sections = [];
    let remaining = rosterLimit;
    for (const key of [...groups.keys()].sort((a, b) => a.localeCompare(b))) {
      const members = groups.get(key)!;
      const rows = members.slice(0, remaining);
      remaining -= rows.length;
      // Jumping straight to a search result keeps the current bot on the rail.
      if (active && members.includes(active) && !rows.includes(active))
        rows.push(active);
      if (rows.length) sections.push({ key, rows });
    }
    const shown = sections.reduce((sum, group) => sum + group.rows.length, 0);
    return { sections, count, shown };
  }, [bots, showHidden, rosterLimit, active]);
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
            <h2>{showHidden ? "Hidden bots" : "Bots"}</h2>
            <div className="bot-roster-actions">
              <button
                className="icon-btn"
                aria-label="Find a bot"
                title="Find a bot"
                disabled={!loaded || !bots.length}
                onClick={() => setFinderOpen(true)}
              >
                <Search size={16} aria-hidden="true" />
              </button>
              <button
                className="icon-btn"
                aria-label="New bot"
                title="New bot"
                disabled={p.locked || !loaded || !!error}
                onClick={create}
              >
                <Plus size={18} />
              </button>
            </div>
          </header>
          <div className="bot-list">
            {roster.sections.map(({ key, rows }) => (
              <section key={key}>
                <h3>
                  {!key && <Pin size={12} />} {key || "Pinned bots"}
                </h3>
                {rows.map((bot) => {
                  const activity = p.botActivities?.[bot.id] ?? "idle";
                  const activityLabel =
                    MOTION_SHORT_LABELS[activity] ||
                    (p.badges[bot.id] ? BADGE_LABELS[p.badges[bot.id]] : "");
                  return (
                    <button
                      className="bot-row"
                      aria-current={active?.id === bot.id ? "page" : undefined}
                      key={bot.id}
                      title={[
                        bot.profile.name,
                        bot.profile.label,
                        activity !== "idle"
                          ? MOTION_STATE_LABELS[activity]
                          : p.badges[bot.id] && BADGE_LABELS[p.badges[bot.id]],
                      ]
                        .filter(Boolean)
                        .join(" · ")}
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
                      <BotAvatar
                        botId={bot.id}
                        profile={bot.profile}
                        activity={activity}
                        variant="compact"
                      />
                      <span>
                        <strong>{bot.profile.name}</strong>
                        <small
                          data-status={
                            activity !== "idle" ? activity : p.badges[bot.id]
                          }
                        >
                          {activityLabel ||
                            bot.profile.label ||
                            (bot.profile.primary ? "Main bot" : "")}
                        </small>
                      </span>
                    </button>
                  );
                })}
              </section>
            ))}
            {roster.shown < roster.count && (
              <button
                className="ghost bot-roster-more"
                onClick={() => setRosterLimit((n) => n + 40)}
              >
                More bots
              </button>
            )}
          </div>
          {showHidden && roster.count === 0 && (
            <p className="hint bot-empty-roster">No hidden bots.</p>
          )}
          <footer>
            <button
              type="button"
              title="Project room"
              aria-label="Project room"
              disabled={!loaded || !!error}
              onClick={() => setRoomOpen(true)}
            >
              <MessagesSquare size={16} aria-hidden="true" />
              <span>Project room</span>
            </button>
            {(showHidden || bots.some((b) => b.profile.hidden)) && (
              <button
                type="button"
                title={showHidden ? "Show roster" : "Hidden bots"}
                aria-label={showHidden ? "Show roster" : "Hidden bots"}
                onClick={() => setShowHidden(!showHidden)}
              >
                {showHidden ? (
                  <Users size={16} aria-hidden="true" />
                ) : (
                  <Archive size={16} aria-hidden="true" />
                )}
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
              disabled={!loaded || !!error || p.locked}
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
                  title={"Edit " + active.profile.name}
                  onClick={() =>
                    setEditor({ id: active.id, profile: active.profile })
                  }
                >
                  <BotAvatar
                    botId={active.id}
                    profile={active.profile}
                    size={44}
                    paused={Boolean(editor)}
                    activity={p.botActivities?.[active.id] ?? "idle"}
                    variant="full"
                  />
                  <span>
                    <strong>{active.profile.name}</strong>
                    <small data-status={p.botActivities?.[active.id]}>
                      {(p.botActivities?.[active.id] &&
                        MOTION_STATE_LABELS[p.botActivities[active.id]]) ||
                        active.profile.label ||
                        p.modelName ||
                        "Choose a model"}
                    </small>
                  </span>
                </button>
                <span className="grow" />
                {canConnectApps &&
                  (active.profile.apps?.length ?? 0) > 0 &&
                  active.profile.abilities?.computer_use !== false && (
                    <button
                      type="button"
                      className="bot-cu-pill"
                      title="View connected apps and Mac access"
                      onClick={() => setTab("Activity")}
                    >
                      <Monitor size={13} aria-hidden="true" />
                      <span>Local Mac</span>
                    </button>
                  )}
                <button
                  className="ghost bot-toolbar-action"
                  title="Bot abilities and permissions"
                  aria-label="Abilities"
                  aria-pressed={tab === "Abilities"}
                  onClick={() =>
                    setTab(tab === "Abilities" ? null : "Abilities")
                  }
                >
                  <SlidersHorizontal size={15} aria-hidden="true" />
                  <span>Abilities</span>
                </button>
                <button
                  className="ghost bot-toolbar-action"
                  title="Voice chat"
                  aria-label="Voice chat"
                  aria-pressed={voiceBot === active.id}
                  onClick={() =>
                    setVoiceBot(voiceBot === active.id ? "" : active.id)
                  }
                >
                  <Mic size={15} aria-hidden="true" />
                  <span>Voice</span>
                </button>
                <button
                  className="ghost bot-toolbar-action"
                  title="Share template"
                  aria-label="Share"
                  onClick={() => setExtra("share")}
                >
                  <Share2 size={15} aria-hidden="true" />
                  <span>Share</span>
                </button>
                <button
                  className="icon-btn"
                  ref={detailsButton}
                  aria-label="Conversation details"
                  title="Conversation details"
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
                  onEnd={() => {
                    p.onVoiceActivity?.(active.id, {
                      listening: false,
                      speaking: false,
                    });
                    setVoiceBot("");
                  }}
                  onSend={(text) => p.onVoiceTurn(active.id, text)}
                  runningReplyId={p.runningReplyId}
                  reply={p.reply}
                  onSettings={p.onVoice}
                  onVoiceActivity={(voice) =>
                    p.onVoiceActivity?.(active.id, voice)
                  }
                />
              )}
              <BotExchangeContext.Provider
                value={{
                  peers,
                  open: (peer) => setExchange({ bot: active.id, peer }),
                }}
              >
                <TeachTaskContext.Provider
                  value={() => setProcedureEditor({ bot: active })}
                >
                  {p.renderChat(active)}
                </TeachTaskContext.Provider>
              </BotExchangeContext.Provider>
            </>
          ) : (
            <div className="bot-empty">
              <BotIcon size={38} />
              <h2>
                {error
                  ? "Couldn’t open bots"
                  : loaded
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
              <BotAvatar
                botId={active.id}
                profile={active.profile}
                size={54}
                variant="compact"
                activity={p.botActivities?.[active.id] ?? "idle"}
              />
              <strong>{active.profile.name}</strong>
              {p.botActivities?.[active.id] &&
              p.botActivities[active.id] !== "idle" ? (
                <small data-status={p.botActivities[active.id]}>
                  {MOTION_STATE_LABELS[p.botActivities[active.id]]}
                </small>
              ) : (
                active.profile.label && <small>{active.profile.label}</small>
              )}
            </div>
            <nav aria-label="Details sections">
              {(["Activity", "Abilities", "Library"] as const).map((t) => (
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
            ) : tab === "Abilities" ? (
              <BotAbilitiesPanel
                key={active.id}
                profile={active.profile}
                canConnectApps={!!canConnectApps}
                locked={p.locked}
                onSaveProfile={async (nextProfile) => {
                  const r = await botsApi.save(
                    active.id,
                    nextProfile,
                    active.profile,
                  );
                  if (alive.current) setBots(r.bots);
                }}
                onOpenApps={() =>
                  setEditor({
                    id: active.id,
                    profile: active.profile,
                    focusApps: true,
                  })
                }
                onOpenKnowledge={() =>
                  setEditor({ id: active.id, profile: active.profile })
                }
                onOpenSkills={p.onSkills}
                onOpenMcp={p.onConnect}
                onOpenPermissions={p.onPermissions}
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
                <h3>Procedures</h3>
                {active.profile.procedures?.map((procedure) => (
                  <div className="bot-procedure-row" key={procedure.name}>
                    <button
                      className="bot-detail-link"
                      aria-label={`Add ${procedure.name} to draft`}
                      title={`Add ${procedure.name} to your draft`}
                      disabled={p.locked}
                      onClick={() => {
                        setTab(null);
                        p.onUseProcedure(
                          `Follow this procedure: ${procedure.name}\n\n${procedure.steps}`,
                        );
                      }}
                    >
                      {procedure.name}
                    </button>
                    <button
                      type="button"
                      className="icon-btn"
                      aria-label={`Edit ${procedure.name}`}
                      disabled={p.locked}
                      onClick={() =>
                        setProcedureEditor({
                          bot: active,
                          name: procedure.name,
                        })
                      }
                    >
                      <Settings2 size={15} />
                    </button>
                  </div>
                ))}
                <button
                  className="bot-detail-link"
                  disabled={p.locked}
                  onClick={() => setProcedureEditor({ bot: active })}
                >
                  <Plus size={16} /> Teach a task
                </button>
                <h3>Bot</h3>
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
                        motion: active.profile.motion
                          ? { enabled: active.profile.motion.enabled }
                          : undefined,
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
        {procedureEditor && procedureEditor.bot.id === active?.id && (
          <BotProcedureEditor
            key={active.id}
            profile={procedureEditor.bot.profile}
            originalName={procedureEditor.name}
            lastPlan={p.lastPlan}
            onClose={() => setProcedureEditor(null)}
            onSave={async (profile) => {
              try {
                const r = await botsApi.save(
                  active.id,
                  profile,
                  procedureEditor.bot.profile,
                );
                if (alive.current) setBots(r.bots);
              } catch (error) {
                if (
                  alive.current &&
                  String(error).includes("changed in another view")
                )
                  setRetry((n) => n + 1);
                throw error;
              }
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
        {roomOpen && (
          <BotRoom
            workspace={p.workspace}
            bots={bots}
            activeId={active?.id || ""}
            lastReply={active ? p.reply?.text : undefined}
            locked={p.locked}
            onFollowUp={async (id, note) => {
              await p.onRoomFollowUp(p.workspace, id, note);
              const recipient = bots.find((bot) => bot.id === id);
              if (recipient) setShowHidden(recipient.profile.hidden);
              setTab(null);
              focusAfterRoom.current = id;
            }}
            onClose={() => setRoomOpen(false)}
          />
        )}
        {finderOpen && (
          <BotFinder
            bots={bots}
            locked={p.locked}
            onClose={() => setFinderOpen(false)}
            onOpen={(bot) => {
              setShowHidden(bot.profile.hidden);
              setFinderOpen(false);
              open(bot);
            }}
          />
        )}
        {editor && (
          <BotProfileDialog
            key={editor.revision || 0}
            botId={editor.id || ""}
            onReload={reloadEditor}
            initial={editor.profile}
            firstBot={loaded && !bots.length && !editor.id}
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
