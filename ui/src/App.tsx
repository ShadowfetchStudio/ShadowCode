import {
  lazy,
  useCallback,
  Suspense,
  useEffect,
  useMemo,
  useRef,
  useState,
  useSyncExternalStore,
  type SetStateAction,
} from "react";
import { flushSync } from "react-dom";
import { api, type CommandResult, type DownloadModel, type Job } from "./api";
import { Drawer, type DrawerTab } from "./components/Drawer";
import { BotAvatar } from "./components/BotProfileDialog";
import type { Bot } from "./lib/bots";
import type { RoomMessage } from "./lib/botRoom";
import { Sidebar } from "./components/Sidebar";
import type { PermissionMode } from "./components/ComposerControls";
import type { ApprovalDecision } from "./components/ApprovalCard";
import type { AdvancedTab, SettingsSection } from "./components/Settings";
import { Stage } from "./components/shell/Stage";
import { TopBar } from "./components/shell/TopBar";
import { WorkspaceContextBar } from "./components/shell/WorkspaceContextBar";
import { BootScreen, Toasts } from "./components/shell/Chrome";
import { createComposerDraft } from "./lib/composerDraft";
import { composerAccess } from "./components/shell/ComposerDock";
import { TerminalPanel } from "./components/TerminalPanel";
import { ConsentDialog } from "./components/ConsentDialog";
import { AppDialogs, type Overlay } from "./components/shell/AppDialogs";
import { paletteItems } from "./components/shell/palette";
import { ZoomStatus } from "./components/shell/ZoomStatus";
import { useConversation } from "./hooks/useConversation";
import { useToasts } from "./hooks/useToasts";
import { useAppearance } from "./hooks/useAppearance";
import { useFeed } from "./hooks/useFeed";
import { useShortcuts, type ShortcutAction } from "./hooks/useShortcuts";
import { useWorkspace } from "./hooks/useWorkspace";
import {
  useAllowance,
  usePickerTargets,
  useRefreshOnFocus,
} from "./hooks/useCatalog";
import { useCompare } from "./hooks/useCompare";
import { useStickyScroll } from "./hooks/useStickyScroll";
import { useDrawerMemory } from "./hooks/useDrawerMemory";
import { useTerminalFocus } from "./hooks/useTerminalFocus";
import { useWorkspaceLayout } from "./hooks/useWorkspaceLayout";
import { useStableCallback } from "./hooks/useStableCallback";
import {
  useTaskActions,
  type Consent,
  type TryOn,
} from "./hooks/useTaskActions";
import { tryOnFor } from "./lib/transcript";
import { useAttachments } from "./hooks/useAttachments";
import { useComposerExtras } from "./hooks/useComposerExtras";
import { useConversationEdits } from "./hooks/useConversationEdits";
import { useNavigation } from "./hooks/useNavigation";
import { useJobControls } from "./hooks/useJobControls";
import {
  useDesktopEvents,
  useSidebar,
  useWindowTitle,
} from "./hooks/useWindow";
import { useRowActions } from "./hooks/useRowActions";
import { useRunCheck } from "./hooks/useRunCheck";
import { useConversationBadges } from "./hooks/useConversationBadges";
import { useBotActivity } from "./hooks/useBotActivity";
import { useConversationMenu } from "./hooks/useConversationMenu";
import { useNotificationLinks } from "./hooks/useNotificationLinks";
import { useWorktreeTask } from "./hooks/useWorktreeTask";
import { useRoles } from "./hooks/useRoles";
import { WorktreeBar } from "./components/WorktreeBar";
import { useConversationOpinions } from "./hooks/useConversationOpinions";
import { isReady, isLocal, vendorKey, type PickerTarget } from "./lib/picker";
import { limitsFrom, resolveFallback } from "./lib/allowance";
import {
  draftKey,
  isSessionCommand,
  readStore,
  writeStore,
} from "./lib/storage";
import { sameWorkspacePath } from "./lib/trust";
import { closingPr, issueFollowUp } from "./lib/issues";
import { exportSession as saveExport } from "./lib/transport";
import { isActive } from "./lib/jobs";

const ReviewView = lazy(() =>
  import("./components/ReviewView").then((m) => ({ default: m.ReviewView })),
);
const MissionControl = lazy(() =>
  import("./components/MissionControl").then((m) => ({ default: m.MissionControl })),
);
const BotsWorkspace = lazy(() =>
  import("./components/BotsWorkspace").then((m) => ({ default: m.BotsWorkspace })),
);
const Onboarding = lazy(() =>
  import("./components/Onboarding").then((m) => ({ default: m.Onboarding })),
);
const RewindDialog = lazy(() =>
  import("./components/RewindDialog").then((m) => ({ default: m.RewindDialog })),
);

/** The window. Behaviour lives in `hooks/` (navigation, the approvals and
 * jobs feed, the conversation stream, sending, Compare, shortcuts, theme);
 * layout lives in `components/shell/`. This component wires them together. */
export default function App() {
  const [pickerOpen, setPickerOpen] = useState(false);
  /** "Try on…": the next model picked continues this stopped task. */
  const [tryOn, setTryOn] = useState<TryOn | null>(null);
  const [commands, setCommands] = useState<
    { name: string; description: string; arg_spec: string }[]
  >([]);
  const [draft] = useState(createComposerDraft);
  const setTask = draft.set;
  const [settings, setSettings] = useState<{
    section: SettingsSection;
    advanced?: AdvancedTab;
    vendor?: string;
  }>({ section: "accounts" });
  const [commandCards, setCommandCards] = useState<CommandResult[]>([]);
  const [webEnabled, setWebEnabled] = useState(
    () => readStore("shadow:web") === "on",
  );
  const [consent, setConsent] = useState<Consent | null>(null);
  const [panel, setPanelState] = useState<DrawerTab | null>(null);
  const [terminalDocked, setTerminalDocked] = useState(false);
  const [terminalDockVisible, setTerminalDockVisible] = useState(false);
  const terminalFocus = useTerminalFocus();
  const terminalDockRef = useRef<HTMLElement>(null);
  const workspaceFocus = useRef<HTMLElement | null>(null);
  const terminalReturnFocus = useRef<HTMLElement | null>(null);
  const restoreTerminalFocus = useRef(false);
  const dockOpen = terminalDocked && terminalDockVisible;
  const drawerReturnFocus = useRef<HTMLElement | null>(null);
  const panelClick = useRef<HTMLElement | null>(null);
  const panelPointerFocus = useRef<HTMLElement | null>(null);
  const drawerFocusToRestore = useRef<{
    from: HTMLElement;
    to: HTMLElement | null;
  } | null>(null);
  const layout = useWorkspaceLayout();
  const compactWorkspace = layout.compact;
  const [diffPath, setDiffPath] = useState("");
  const [botsOpen, setBotsOpen] = useState(false);
  const [newBotRequest, setNewBotRequest] = useState(0);
  const beforeBots = useRef("");
  const [missionOpen, setMissionOpen] = useState(false);
  const fileTargetSeq = useRef(0);
  const [fileTarget, setFileTarget] = useState<{
    workspace: string;
    path: string;
    line?: number;
    seq: number;
  } | null>(null);
  const [overlay, setOverlay] = useState<Overlay>("");
  // The Compare dialog displays the exact draft. Other shell controls follow
  // its readiness while the composer subscribes to the text itself.
  useSyncExternalStore(
    draft.subscribe,
    overlay === "compare" ? draft.getText : draft.getKind,
  );
  /** Find in conversation: 0 while closed, bumped by each Ctrl+F. */
  const [find, setFind] = useState(0);
  const [submitting, setSubmitting] = useState(false);
  const allowanceReturn = useRef(false);
  const promptRef = useRef<HTMLTextAreaElement>(null);
  const focusDockedTerminal = useStableCallback(() => {
    if (!terminalDockRef.current?.contains(document.activeElement))
      terminalReturnFocus.current = workspaceFocus.current;
    setTerminalDockVisible(true);
    terminalFocus.request(workspace);
  });
  // Every existing panel entry point (toolbar, palette, shortcuts, and tabs)
  // addresses the same terminal, regardless of its placement.
  const setPanel = useStableCallback(
    (next: SetStateAction<DrawerTab | null>) => {
      const selected = typeof next === "function" ? next(panel) : next;
      if (selected === "terminal" && terminalDocked) {
        focusDockedTerminal();
        return;
      }
      if (selected === "terminal") terminalFocus.request(workspace);
      else terminalFocus.cancel();
      const active = document.activeElement as HTMLElement | null;
      if (selected && !active?.closest(".drawer"))
        drawerReturnFocus.current = panelClick.current || active;
      // WebKit may blur the editor on pointer-down without focusing the button.
      const closingFocus =
        active === document.body ? panelPointerFocus.current : active;
      if (!selected && closingFocus?.closest(".drawer"))
        drawerFocusToRestore.current = {
          from: closingFocus,
          to: drawerReturnFocus.current,
        };
      setPanelState(selected);
    },
  );
  useEffect(() => {
    const pending = drawerFocusToRestore.current;
    drawerFocusToRestore.current = null;
    if (panel || !pending) return;
    // An intervening click owns focus. Only repair focus lost with the drawer.
    if (
      document.activeElement !== document.body &&
      document.activeElement !== pending.from
    )
      return;
    if (pending.to?.isConnected && pending.to.getClientRects().length)
      pending.to.focus();
    else promptRef.current?.focus();
  }, [panel]);
  useEffect(() => {
    if (!dockOpen && restoreTerminalFocus.current) {
      restoreTerminalFocus.current = false;
      const previous = terminalReturnFocus.current;
      if (previous?.isConnected && previous.getClientRects().length)
        previous.focus();
      else promptRef.current?.focus();
    }
  }, [dockOpen]);
  const submittingRef = useRef(false);

  const { toasts, toast, dismiss, hold } = useToasts();
  const shutdown = useDesktopEvents(toast);
  const [sidebar, setSidebar] = useSidebar();
  const setJobs = useStableCallback((jobs: Job[]) => feed.setJobs(jobs));
  const ws = useWorkspace(setJobs);
  const { workspace, cfg, status, health, sessions, git, refresh } = ws;
  // Workspace changes are not requests to type in a shell. Cancel even if
  // navigation later returns to a workspace whose list was still pending.
  useEffect(() => terminalFocus.cancel(), [workspace, terminalFocus.cancel]);
  useEffect(() => {
    const input = document.querySelector<HTMLElement>(
      dockOpen
        ? ".terminal-dock .xterm-helper-textarea"
        : ".drawer .xterm-helper-textarea",
    );
    if (input) terminalFocus.ready(workspace, input);
  }, [dockOpen, panel, workspace, terminalFocus.revision, terminalFocus.ready]);
  const requestTerminalFocus = useStableCallback(() =>
    terminalFocus.request(workspace, false),
  );
  const terminalReady = useCallback(
    (element: HTMLElement) => terminalFocus.ready(workspace, element),
    [workspace, terminalFocus.ready],
  );
  const picker = usePickerTargets(toast);
  const pickerTargets = picker.targets;
  const allowance = useAllowance();
  const reloadCatalog = () => {
    void picker.reload();
    void allowance.reload();
  };
  const memory = useDrawerMemory(workspace);
  const appearance = useAppearance({
    cfg,
    loaded: ws.configLoaded,
    reloadConfig: ws.reloadConfig,
    toast,
  });

  function openSettings(
    section: SettingsSection = "accounts",
    extra: { advanced?: AdvancedTab; vendor?: string } = {},
  ) {
    setSettings({ section, ...extra });
    setOverlay("settings");
  }

  const conversation = useConversation((done) => {
    void refresh().catch(() => undefined);
    reloadCatalog();
    if (done?.status === "limit_reached") void actions.followLimit(done);
  });
  const { transcript, job, busy } = conversation;
  const jobRef = useRef(job);
  jobRef.current = job;

  // Callbacks below may reach hooks created later in this render; they
  // only run after it.
  const nav = useNavigation({
    ws,
    conversation,
    taskRef: draft,
    setTask,
    clearComposer: () => {
      files.setAttachments([]);
      setCommandCards([]);
    },
    submittingRef,
    submitting,
    lanes: {
      track: (id, detail) => {
        compare.trackLane(id, detail);
        worktree.track(id, detail);
      },
      showChat: () => compare.setView("chat"),
      note: (records) => compare.noteLanes(records),
    },
    reloadCatalog,
    pin: () => scroll.pin(),
    toast,
    showProjects: () => setOverlay("project"),
    closeOverlay: () => setOverlay(""),
    focusPrompt: () => promptRef.current?.focus(),
  });
  const { sessionId, switching, trust, modelChoice } = nav;
  const feed = useFeed(sessionId);
  const { jobs, approvals } = feed;
  const conversationBadges = useConversationBadges({
    jobs,
    waiting: feed.waiting,
    spending: feed.spending,
    sessionId,
    sessions,
  });
  const botActivity = useBotActivity({
    jobs,
    project: workspace,
    waiting: feed.waiting,
  });
  const worktree = useWorktreeTask({
    sessionId,
    selectedRef: nav.selectedRef,
    jobs,
    openSession: nav.openSession,
    refresh,
    toast,
  });
  useNotificationLinks(sessionId, (id) => {
    compare.setView("chat");
    void nav.openSession(id);
  });

  const queueing =
    busy || jobs.some((item) => item.workspace === workspace && isActive(item));
  const composerLocked = submitting || switching || Boolean(shutdown);
  // A task the conversation already shows as started is not queued any more,
  // even before the next feed read says so.
  const liveTaskId = transcript.activeTaskId;
  const queuedJobs = useMemo(
    () =>
      jobs
        .filter(
          (item) =>
            item.workspace === workspace &&
            item.status === "queued" &&
            item.task_id !== liveTaskId &&
            // A second opinion waiting its turn shows on its own card.
            !item.second_opinion,
        )
        .slice()
        .reverse(),
    [jobs, workspace, liveTaskId],
  );
  const queuedTaskIds = useMemo(
    () => new Set(queuedJobs.map((queued) => queued.task_id || "")),
    [queuedJobs],
  );
  const commandWaiting = queueing && draft.getKind() === "command";

  const selectedTarget = pickerTargets.find((t) => t.id === modelChoice);
  const selectedRef = useRef(selectedTarget);
  selectedRef.current = selectedTarget;
  // A free model finished downloading (in the empty conversation or in
  // Settings): it joins the picker, and is chosen when nothing is chosen yet.
  const adopted = useRef(new Map<string, number>());
  const adoptDownload = useStableCallback((model: DownloadModel) => {
    const id = model.model_id;
    if (!id || Date.now() - (adopted.current.get(id) || 0) < 10000) return;
    adopted.current.set(id, Date.now());
    void picker.reload().then(() => {
      if (!selectedRef.current) {
        void nav.selectTarget(id);
        toast(
          `${model.name} is ready. Ask it anything about this project.`,
          "ok",
        );
      } else
        toast(
          `${model.name} is downloaded and ready in the model picker.`,
          "ok",
        );
    });
  });
  const canAttachImages = selectedTarget?.vision === true;
  const { webAllowed } = composerAccess(
    cfg,
    status?.permissions.level,
    selectedTarget,
  );
  const files = useAttachments({
    selection: nav.selection,
    botSession: botsOpen ? sessionId : undefined,
    locked: composerLocked,
    vision: canAttachImages,
    modelName: selectedTarget?.name,
    toast,
  });
  const { attachments, setAttachments } = files;
  const extras = useComposerExtras({
    workspace,
    sessionId,
    target: selectedTarget,
  });
  // Roles belong to the project (a worktree conversation's own project).
  const roles = useRoles({
    workspace,
    sessionId,
    model: modelChoice,
    version: cfg,
    toast,
  });
  const scroll = useStickyScroll({
    active: nav.ready && !switching,
    content: [
      transcript.items,
      transcript.activity,
      commandCards,
      busy,
      submitting,
      approvals,
      queuedJobs.length,
    ],
    historyViewing: conversation.history.viewing,
    historyCursor: conversation.history.firstCursor,
  });
  const controls = useJobControls({
    conversation,
    feed,
    sessionId,
    selectedRef: nav.selectedRef,
    submitting,
    submittingRef,
    switching,
    setRunningChoice: nav.setRunningChoice,
    openSession: nav.openSession,
    refresh,
    toast,
  });

  useRefreshOnFocus(picker.fetched, reloadCatalog);
  const { reload: reloadPicker } = picker;
  const { reload: reloadAllowance } = allowance;
  useEffect(() => {
    if (transcript.usageVersion) {
      void reloadPicker();
      void reloadAllowance();
    }
  }, [transcript.usageVersion, reloadPicker, reloadAllowance]);
  useEffect(() => {
    const key = draftKey(sessionId, workspace);
    let timer: ReturnType<typeof setTimeout>;
    const schedule = () => {
      clearTimeout(timer);
      const text = draft.current;
      if (!isSessionCommand(text))
        timer = setTimeout(() => writeStore(key, text || null), 200);
    };
    schedule();
    const unsubscribe = draft.subscribe(schedule);
    return () => {
      clearTimeout(timer);
      unsubscribe();
    };
  }, [draft, sessionId, workspace]);
  useEffect(() => {
    let current = true;
    api
      .commands()
      .then((result) => {
        if (current) setCommands(result.commands);
      })
      .catch(() => {
        if (current) setCommands([]);
      });
    return () => {
      current = false;
    };
  }, [workspace]);
  const reloadCommands = useStableCallback(async () => {
    const result = await api.commands();
    setCommands(result.commands);
  });

  /** A task's changes open the full-width Review; without a task, the
   * working tree opens in the Changes drawer. */
  function reviewChanges(path?: string, taskId?: string) {
    if (taskId) {
      setPanel((p) => (p === "changes" ? null : p));
      review.open(taskId, path);
      return;
    }
    setDiffPath(path || "");
    setPanel("changes");
  }
  function exportSession(format: "md" | "json" = "md") {
    if (sessionId)
      void saveExport(sessionId, format).catch((e) => toast(String(e), "err"));
  }
  async function setPermissionMode(mode: PermissionMode) {
    try {
      await api.saveConfig({ permissions: { mode } });
      await ws.reloadConfig();
    } catch (e) {
      toast(String(e), "err");
    }
  }
  const openSetup = (target: PickerTarget) =>
    isLocal(target)
      ? openSettings("local")
      : openSettings("accounts", { vendor: vendorKey(target) });

  const compare = useCompare({
    workspace,
    unsavedFiles: Object.values(memory.memory.filesBuffers)
      .filter((buffer) => buffer.draft !== buffer.base)
      .map((buffer) => buffer.path),
    sessionId,
    sessions,
    selectedRef: nav.selectedRef,
    getTask: draft.getText,
    attachments,
    web: webAllowed && webEnabled,
    repo: git.repo,
    targets: pickerTargets,
    selectedTarget,
    locked: composerLocked,
    openSession: nav.openSession,
    refresh,
    reviewChanges,
    toast,
    showDialog: () => setOverlay("compare"),
    started: () => {
      setOverlay("");
      setTask("");
      setAttachments([]);
      writeStore(draftKey(sessionId, workspace), null);
    },
  });
  // The window names the open conversation, as the top bar does.
  useWindowTitle(
    sessions.find((s) => s.id === sessionId)?.title || compare.laneOf?.title,
    busy,
  );
  // A worktree conversation belongs to its project.
  const projectPath = worktree.task?.workspace || compare.projectPath;
  const listedProjects = ws.projects.filter(
    (p) => !compare.laneTrees.some((tree) => sameWorkspacePath(tree, p.path)),
  );
  const conversations = useConversationMenu({
    sessions,
    projectPath,
    projects: listedProjects,
    sessionId,
    selectedRef: nav.selectedRef,
    openSession: (id) => {
      compare.setView("chat");
      return nav.openSession(id);
    },
    newSession: () => nav.newSession({ force: true }),
    mostRecent: conversationBadges.mostRecent,
    refresh,
    toast,
  });

  const actions = useTaskActions({
    setTask,
    attachments,
    setAttachments,
    workspace,
    sessionId,
    setSessionId: nav.setSessionId,
    selectedRef: nav.selectedRef,
    selection: nav.selection,
    submittingRef,
    taskRef: draft,
    jobRef,
    busy,
    queueing,
    composerLocked,
    commandWaiting,
    setSubmitting,
    setError: nav.setError,
    setTrust: nav.setTrust,
    setConsent,
    health,
    status,
    pickerLoaded: picker.loaded,
    selectedTarget,
    modelChoice,
    canAttachImages,
    webAllowed,
    webEnabled,
    conversation,
    refresh,
    reloadConfig: ws.reloadConfig,
    reloadAllowance: allowance.reload,
    toast,
    newSession: nav.newSession,
    openSession: nav.openSession,
    openSettings,
    selectTarget: nav.selectTarget,
    setPanel,
    setPickerOpen,
    setCommandCards,
    setRunningChoice: nav.setRunningChoice,
    pin: scroll.pin,
    extras,
    roles: !botsOpen && roles.pipeline,
    gitRepo: git.repo,
    inWorktree: Boolean(worktree.task),
  });

  const closeFind = useStableCallback(() => setFind(0));
  const shortcuts: Record<ShortcutAction, () => void> = {
    "close-overlay": () => setOverlay(""),
    "close-trust": () => nav.setTrust(null),
    "close-picker": () => setPickerOpen(false),
    "close-panel": () => setPanel(null),
    palette: () => setOverlay("palette"),
    sidebar: () => {
      if (compactWorkspace && panel) {
        setPanel(null);
        setSidebar(true);
      } else setSidebar((v) => !v);
    },
    changes: () => setPanel((p) => (p === "changes" ? null : "changes")),
    terminal: () => setPanel((p) => (p === "terminal" ? null : "terminal")),
    settings: () => openSettings(),
    project: () => setOverlay("project"),
    "quick-open": () => setOverlay("quick-open"),
    mission: () => {
      setBotsOpen(false);
      compare.setView("chat");
      setMissionOpen((v) => !v);
    },
    new: () => {
      if (botsOpen) {
        setNewBotRequest((n) => n + 1);
        return;
      }
      setMissionOpen(false);
      void nav.newSession();
    },
    model: () => setPickerOpen(true),
    focus: () => promptRef.current?.focus(),
    stop: () => void controls.stop(),
    export: () => exportSession(),
    help: () => setOverlay("help"),
    find: () => setFind((n) => n + 1),
    "zoom-in": () => appearance.zoom(1),
    "zoom-out": () => appearance.zoom(-1),
    "zoom-reset": () => appearance.zoom(0),
    "previous-conversation": conversations.previous,
    "next-conversation": conversations.next,
    "recent-conversation": conversations.recent,
  };
  useShortcuts(
    {
      consent: Boolean(consent),
      overlay: Boolean(overlay),
      trust: Boolean(trust),
      picker: pickerOpen,
      panel: Boolean(panel),
      onboarding: nav.needsOnboard,
    },
    (action) => shortcuts[action](),
  );

  const { review, rewinding, messages, refreshAfterFiles } =
    useConversationEdits({
      conversation,
      jobRef,
      selectedRef: nav.selectedRef,
      submittingRef,
      sessionId,
      workspace,
      target: selectedTarget,
      roles: !botsOpen && roles.pipeline,
      busy: busy || submitting,
      queueing,
      openSession: nav.openSession,
      startTask: actions.startTask,
      refresh,
      toast,
    });
  const runCheck = useRunCheck({
    workspace,
    sessionId,
    selectedRef: nav.selectedRef,
    selection: nav.selection,
    submittingRef,
    locked: composerLocked || queueing,
    setSubmitting,
    start: conversation.start,
    pin: scroll.pin,
    refresh,
  });
  const rowActions = useRowActions({
    setTranscript: conversation.setTranscript,
    reviewChanges,
    rewind: rewinding.ask,
    editResend: messages.editResend,
    retry: messages.retry,
    copy: messages.copy,
    continueOnFallback: actions.continueOnFallback,
    chooseModel: () => setPickerOpen(true),
    tryOn: (taskId: string) => {
      setTryOn(
        tryOnFor(
          conversation.transcript,
          taskId,
          (id) => pickerTargets.find((target) => target.id === id)?.name,
        ),
      );
      setPickerOpen(true);
    },
    decideSpending: actions.decideSpending,
    scheduleResume: actions.scheduleResume,
    cancelResume: actions.cancelResume,
    resumeNow: actions.resumeNow,
    openLocal: () => openSettings("local"),
    fork: controls.fork,
    openSession: nav.openSession,
    runCheck: sessionId
      ? {
          workspace,
          sessionId,
          disabled: composerLocked || queueing,
          onRun: runCheck,
        }
      : undefined,
  });
  function appendToDraft(text: string) {
    setTask((current) => (current.trim() ? `${current}\n\n${text}` : text));
    promptRef.current?.focus();
  }
  const roomContext = useStableCallback(
    (project: string) =>
      botsOpen && project === workspace && !submittingRef.current && !shutdown,
  );
  const preserveRoomSourceDraft = useStableCallback(() => {
    // Navigation clears attachments and deliberately skips slash commands.
    if (attachments.length || isSessionCommand(draft.current))
      throw Error("Finish or clear your current draft before switching bots.");
    if (!draft.current) return;
    const key = draftKey(nav.selectedRef.current, workspace);
    writeStore(key, draft.current);
    if (readStore(key) !== draft.current)
      throw Error(
        "Your current draft could not be saved. Keep a copy before switching bots.",
      );
  });
  async function openRoomDraft(
    project: string,
    recipient: string,
    note: RoomMessage,
  ) {
    const unavailable =
      "The room or conversation changed. Reopen the note to prepare a follow-up.";
    if (
      !roomContext(project) ||
      composerLocked ||
      !note.recipients.some((r) => r.id === recipient)
    )
      throw Error(unavailable);
    let owner = nav.selection.current;
    const detail = await api.session(recipient);
    if (
      detail.id !== recipient ||
      detail.workspace !== project ||
      !roomContext(project) ||
      nav.selection.current !== owner
    )
      throw Error(unavailable);
    if (nav.selectedRef.current !== recipient) {
      preserveRoomSourceDraft();
      const opening = nav.openSession(recipient);
      owner = nav.selection.current;
      await opening;
    }
    // Navigation resolves even after an activation error. Append only once
    // this generation has installed the recipient's restored draft.
    if (
      !roomContext(project) ||
      nav.selection.current !== owner ||
      nav.selectedRef.current !== recipient
    )
      throw Error(unavailable);
    const quote = note.message
      .split(/\r?\n/)
      .map((line) => "> " + line)
      .join("\n");
    const followUp = `Follow up on my project room note #${note.id}:\n\n${quote}`;
    setTask((existing) => (existing ? existing + "\n\n" + followUp : followUp));
  }
  const secondOpinions = useConversationOpinions({
    workspace,
    sessionId,
    targets: pickerTargets,
    toast,
    selectTarget: nav.selectTarget,
    draft: appendToDraft,
    reviewTask: (taskId) => reviewChanges(undefined, taskId),
    openSession: nav.openSession,
  });
  const onDecide = useStableCallback(
    (id: string, answer: ApprovalDecision) => void controls.decide(id, answer),
  );
  const issueLink = issueFollowUp(memory.memory.issueTask, job, busy);
  const issueOffer = issueLink
    ? {
        number: issueLink.number,
        onOpen: () => {
          memory.update("prDraft", (current) =>
            closingPr(issueLink, current.base),
          );
          memory.update("issueTask", null);
          setPanel("git");
        },
        onDismiss: () => memory.update("issueTask", null),
      }
    : null;
  const fallback = useMemo(
    () => resolveFallback(limitsFrom(cfg), allowance.data, pickerTargets),
    [cfg, allowance.data, pickerTargets],
  );

  if (!nav.ready)
    return (
      <BootScreen
        timedOut={nav.bootTimeout}
        error={nav.error}
        onRetry={() => {
          nav.setBootTimeout(false);
          void nav.boot();
        }}
      />
    );
  if (nav.needsOnboard)
    return (
      <Suspense fallback={null}>
        <Onboarding
          onDone={(next) => {
            nav.setNeedsOnboard(false);
            void nav.boot();
            if (next === "openrouter")
              openSettings("accounts", { vendor: "openrouter" });
            else if (next === "subscription") openSettings("accounts");
            else if (next === "local") openSettings("local");
          }}
        />
      </Suspense>
    );

  const view = compare.view;
  /** Choosing a conversation in the sidebar or the command palette. */
  const openConversation = (id: string) => {
    setBotsOpen(false);
    setMissionOpen(false);
    compare.setView("chat");
    void nav.openSession(id);
  };
  const openFileFromQuickOpen = (path: string, line?: number) => {
    setFileTarget({ workspace, path, line, seq: ++fileTargetSeq.current });
    setPanel("files");
  };
  const missionBadgeCount =
    jobs.filter(
      (j) =>
        j.status === "running" ||
        j.status === "paused" ||
        j.status === "queued",
    ).length + Math.max(approvals.length, feed.waiting.length);
  const currentSession = sessions.find((s) => s.id === sessionId);
  const latestTask = [...transcript.items]
    .reverse()
    .find((item) => item.kind === "summary")?.taskId;
  const palette = paletteItems({
    newTask: () => {
      setBotsOpen(false);
      setMissionOpen(false);
      void nav.newSession();
    },
    chooseModel: () => setPickerOpen(true),
    openProject: () => setOverlay("project"),
    quickOpen: () => setOverlay("quick-open"),
    mission: () => {
      setBotsOpen(false);
      compare.setView("chat");
      setMissionOpen((v) => !v);
    },
    panel: (next) => {
      // Finish the palette's focus restoration before assigning a new owner.
      // Later user choices still revoke the request while the shell loads.
      if (next === "terminal") flushSync(() => setOverlay(""));
      setPanel(next);
    },
    compare: () =>
      compare.blocked ? toast(compare.blocked, "info") : compare.open(),
    comparisons: () => compare.openList(),
    settings: (section, advanced) =>
      openSettings(section, advanced ? { advanced } : {}),
    exportTask: exportSession,
    stop: () => void controls.stop(),
    theme: appearance.setTheme,
    themeInUse: appearance.theme,
    zoom: appearance.zoom,
    help: () => setOverlay("help"),
    find: () => setFind((n) => n + 1),
  });

  const renderChat = (bot?: Bot) => (
    <Stage
      botName={bot?.profile.name}
      botWelcome={
        bot && (
          <div className="bot-welcome">
            <BotAvatar
              size={60}
              botId={bot.id}
              profile={bot.profile}
              activity={botActivity.activities[bot.id] ?? "idle"}
              variant="full"
            />
            <h2>{bot.profile.name}</h2>
            <p>{bot.profile.label || "Give this bot its first task."}</p>
          </div>
        )
      }
      workspaceBar={
        !bot && (
          <WorkspaceContextBar
            workspace={workspace}
            branch={git.branch}
            runCheck={{
              workspace,
              sessionId,
              disabled: composerLocked || queueing,
              onRun: runCheck,
            }}
            latestTask={latestTask}
            reviewing={Boolean(review.target)}
            onReview={(id) => reviewChanges(undefined, id)}
            onConversation={review.close}
            onRuns={() => setPanel("background")}
          />
        )
      }
      conversation={conversation}
      compare={compare}
      scroll={scroll}
      controls={controls}
      nav={nav}
      files={files}
      actions={actions}
      allowance={allowance}
      allowanceOpen={overlay === "allowance"}
      onAllowance={() => {
        allowanceReturn.current = false;
        setOverlay("allowance");
        void allowance.reload();
      }}
      health={health}
      status={status}
      cfg={cfg}
      workspace={workspace}
      gitBranch={git.branch}
      shutdown={shutdown}
      sessions={sessions}
      targets={pickerTargets}
      pickerLoaded={picker.loaded}
      onRefreshModels={() => picker.reload(true)}
      onModelDownloaded={adoptDownload}
      pickerOpen={pickerOpen}
      setPickerOpen={(open: boolean) => {
        if (!open) setTryOn(null);
        setPickerOpen(open);
      }}
      tryOn={tryOn}
      onTryOnModel={(id: string) => {
        const pending = tryOn;
        setTryOn(null);
        if (pending) void actions.tryOnModel(id, pending);
      }}
      find={find}
      onCloseFind={closeFind}
      selectedTarget={selectedTarget}
      queuedJobs={queuedJobs}
      queuedTaskIds={queuedTaskIds}
      fallback={fallback}
      rowActions={rowActions}
      opinions={secondOpinions.context}
      onDecide={onDecide}
      commandCards={commandCards}
      approvals={approvals}
      draft={draft}
      promptRef={promptRef}
      commands={commands}
      submitting={submitting}
      queueing={queueing}
      commandWaiting={commandWaiting}
      webEnabled={webEnabled}
      setWebEnabled={setWebEnabled}
      openSettings={openSettings}
      openSetup={openSetup}
      setPanel={setPanel}
      reviewChanges={reviewChanges}
      refresh={refresh}
      setPermissionMode={(mode) => void setPermissionMode(mode)}
      toast={toast}
      issueOffer={issueOffer}
      extras={extras}
      roles={bot ? undefined : roles}
      missionPanel={
        missionOpen ? (
          <Suspense fallback={<p role="status">Opening Mission Control…</p>}>
            <MissionControl
              key={workspace}
              workspace={workspace}
              sessions={sessions}
              jobs={jobs}
              approvals={approvals}
              waitingSessions={feed.waiting}
              onOpenSession={openConversation}
              onNewTask={() => {
                setMissionOpen(false);
                void nav.newSession();
              }}
              onDecide={onDecide}
              onCancelJob={async (jobId) => {
                await api.cancelJob(jobId);
                await refresh();
              }}
              onOpenPanel={(tab) => {
                setMissionOpen(false);
                setPanel(tab);
              }}
              onClose={() => setMissionOpen(false)}
              toast={toast}
            />
          </Suspense>
        ) : undefined
      }
      reviewPanel={
        review.target ? (
          <Suspense fallback={<p role="status">Opening review…</p>}>
            <ReviewView
              key={review.target.taskId}
              taskId={review.target.taskId}
              initialPath={review.target.path}
              busy={busy}
              onClose={review.close}
              toast={toast}
              refresh={refreshAfterFiles}
              onAskAgent={(prompt) => {
                setTask(prompt);
                review.close();
                promptRef.current?.focus();
              }}
              memory={memory.memory}
              onMemory={memory.update}
              targets={pickerTargets}
            />
          </Suspense>
        ) : undefined
      }
      worktreeBar={
        worktree.task && (
          <WorktreeBar
            task={worktree.task}
            acting={worktree.acting}
            onAct={(action) => void worktree.act(action)}
          />
        )
      }
    />
  );
  return (
    <div
      className={`app ${layout.classes} ${sidebar && !botsOpen ? "with-sidebar" : ""} ${panel ? "drawer-open" : ""} ${panel === "preview" ? "drawer-preview" : ""} ${dockOpen ? "terminal-docked" : ""}`}
      onFocusCapture={(event) => {
        const target = event.target as HTMLElement;
        if (
          target.closest(".stage, .drawer") &&
          !target.closest(".terminal-panel, .terminal-dock-action")
        )
          workspaceFocus.current = target;
      }}
      onClickCapture={(event) => {
        const button = (event.target as HTMLElement).closest<HTMLElement>(
          "button",
        );
        if (button && !button.closest(".drawer")) panelClick.current = button;
        // WebKit can run microtasks between the native capture and bubble
        // listeners. Keep this click's opener until its handler has run.
        setTimeout(() => {
          panelClick.current = null;
          panelPointerFocus.current = null;
        }, 0);
      }}
      onPointerDownCapture={() => {
        panelPointerFocus.current =
          document.activeElement as HTMLElement | null;
      }}
    >
      {sidebar && !botsOpen && (
        <Sidebar
          sessions={sessions}
          projects={listedProjects}
          selected={sessionId}
          workspace={projectPath}
          jobs={jobs}
          badges={conversationBadges.badges}
          onAction={(action, session, title) =>
            void conversations.act(action, session, title)
          }
          onSelect={openConversation}
          onNew={() => void nav.newSession()}
          onNewProject={(path) => void nav.newSession({ workspace: path })}
          onProject={(path) => void nav.pickProject(path)}
          onSettings={() => openSettings()}
          onHide={() => setSidebar(false)}
        />
      )}
      <TopBar
        bots={botsOpen}
        onBots={() => {
          if (composerLocked) return;
          if (botsOpen) {
            setBotsOpen(false);
            if (beforeBots.current && beforeBots.current !== sessionId)
              void nav.openSession(beforeBots.current);
          } else {
            beforeBots.current = sessionId;
            setMissionOpen(false);
            review.close();
            compare.setView("chat");
            setPanel(null);
            setBotsOpen(true);
          }
        }}
        sidebar={botsOpen || (sidebar && !(compactWorkspace && panel))}
        onShowSidebar={() => {
          if (compactWorkspace) setPanel(null);
          setSidebar(true);
        }}
        projectPath={projectPath}
        onProject={() => setOverlay("project")}
        title={currentSession?.title || compare.laneOf?.title || "New task"}
        comparing={view === "compare"}
        onComparisons={() => {
          setBotsOpen(false);
          setMissionOpen(false);
          if (view === "compare") compare.setView("chat");
          else compare.openList();
        }}
        mission={missionOpen && view !== "compare"}
        onMission={() => {
          setBotsOpen(false);
          compare.setView("chat");
          setMissionOpen((v) => !v);
        }}
        missionCount={missionBadgeCount}
        changesOpen={panel === "changes"}
        onChanges={() => setPanel(panel === "changes" ? null : "changes")}
        changeCount={git.count}
        onPalette={() => setOverlay("palette")}
        panel={panel}
        terminalVisible={dockOpen || panel === "terminal"}
        onPanel={(next) => setPanel(panel === next ? null : next)}
      />
      {botsOpen ? (
        <Suspense fallback={null}>
          <BotsWorkspace
          key={`bots:${workspace}`}
          workspace={workspace}
          sessionId={sessionId}
          botActivities={botActivity.activities}
          onVoiceActivity={botActivity.setVoiceActivity}
          model={modelChoice}
          modelName={selectedTarget?.name}
          locked={composerLocked}
          runningReplyId={job?.session_id === sessionId && isActive(job) ? job.id : undefined}
          reply={
            job?.session_id === sessionId &&
            job.status === "completed" &&
            job.summary
              ? { id: job.id, text: job.summary }
              : null
          }
          onVoice={() => openSettings("voice")}
          voiceBlocked={
            composerLocked || !selectedTarget || !isReady(selectedTarget)
          }
          lastPlan={
            job?.session_id === sessionId && job.status === "completed"
              ? job.result?.plan?.steps
                  .filter((step) => step.title.trim())
                  .map((step) => step.title.trim())
              : undefined
          }
          onUseProcedure={appendToDraft}
          onRoomFollowUp={openRoomDraft}
          onVoiceTurn={async (id, text) => {
            if (
              nav.selectedRef.current !== id ||
              composerLocked ||
              submittingRef.current ||
              !selectedTarget ||
              !isReady(selectedTarget)
            )
              throw Error("Choose a ready model and try again.");
            await actions.startTask(
              {
                workspace,
                session_id: id,
                model: selectedTarget.id,
                task: text,
                images: [],
                purpose: "coder",
                web: webAllowed && webEnabled,
                queue: queueing,
              },
              null,
            );
          }}
          onPermissions={() => openSettings("permissions")}
          newRequest={newBotRequest}
          jobRevision={job?.id + ":" + job?.status}
          badges={conversationBadges.badges}
          openSession={nav.openSession}
          onDeleteCurrent={async () => {
            await nav.newSession({ force: true });
          }}
          onConnect={() => openSettings("advanced", { advanced: "mcp" })}
          onSkills={() => openSettings("advanced", { advanced: "skills" })}
          onFiles={() => setPanel("files")}
          onFile={openFileFromQuickOpen}
          toast={toast}
          renderChat={renderChat}
        />
        </Suspense>
      ) : (
        renderChat()
      )}
      {secondOpinions.consent && (
        <Suspense fallback={null}>
          <ConsentDialog
            request={secondOpinions.consent.request}
            attachments={[]}
            onSend={secondOpinions.consent.send}
            onCancel={secondOpinions.consent.cancel}
          />
        </Suspense>
      )}
      {panel && (
        <Suspense fallback={null}>
          <Drawer
          key={`drawer:${workspace}`}
          terminalDocked={terminalDocked}
          onRequestTerminalFocus={requestTerminalFocus}
          onTerminalReady={terminalReady}
          onFocusDockTerminal={focusDockedTerminal}
          onDockTerminal={() => {
            setTerminalDocked(true);
            setPanel("files");
            focusDockedTerminal();
          }}
          tab={panel}
          onTab={setPanel}
          onClose={() => setPanel(null)}
          workspace={workspace}
          sessions={sessions}
          sessionId={sessionId}
          onOpenSession={(id) => void nav.openSession(id)}
          onNewSession={() => void nav.newSession()}
          onRefreshSessions={async () => {
            await refresh();
            const rows = (await api.sessions()).sessions;
            const selected = nav.selectedRef.current;
            if (selected && !rows.some((row) => row.id === selected)) {
              const next = rows.find((row) => row.workspace === workspace);
              if (next) await nav.openSession(next.id);
              else await nav.newSession();
            }
          }}
          diffPath={diffPath}
          onDiffPath={setDiffPath}
          busy={busy}
          toast={toast}
          onAskAgent={(prompt) => {
            setTask(prompt);
            setPanel(null);
            promptRef.current?.focus();
          }}
          onQuickOpen={() => setOverlay("quick-open")}
          fileTarget={fileTarget?.workspace === workspace ? fileTarget : null}
          onFileTargetHandled={(seq) =>
            setFileTarget((current) => (current?.seq === seq ? null : current))
          }
          onOpenProject={(path) => void nav.pickProject(path)}
          memory={memory.memory}
          onMemory={memory.update}
          onDiscardFileDraft={memory.discardFileDraft}
          onResolveFileDraftConflict={memory.resolveFileDraftConflict}
          targets={pickerTargets}
        />
        </Suspense>
      )}
      {dockOpen && (
        <section
          ref={terminalDockRef}
          tabIndex={-1}
          className="terminal-dock"
          aria-label="Workspace terminal"
        >
          <header>
            <strong>Terminal</strong>
            <span title={workspace}>{workspace}</span>
            <button
              type="button"
              onClick={() => {
                setTerminalDocked(false);
                setTerminalDockVisible(false);
                terminalFocus.request(workspace);
                setPanelState("terminal");
              }}
            >
              Move to side panel
            </button>
            <button
              type="button"
              aria-label="Hide workspace terminal"
              onClick={() => {
                terminalFocus.cancel();
                restoreTerminalFocus.current = true;
                setTerminalDockVisible(false);
              }}
            >
              Hide
            </button>
          </header>
          <Suspense fallback={null}>
            <TerminalPanel
              onRequestFocus={requestTerminalFocus}
              onReady={terminalReady}
              key={workspace}
              workspace={workspace}
              toast={toast}
              memory={memory.memory}
              onMemory={memory.update}
            />
          </Suspense>
        </section>
      )}
      <Toasts toasts={toasts} onDismiss={dismiss} onHold={hold} />
      <ZoomStatus notice={appearance.notice} />
      {rewinding.asking && (
        <Suspense fallback={null}>
          <RewindDialog
            paths={rewinding.asking.paths}
            kept={rewinding.asking.kept}
            unreported={rewinding.asking.unreported}
            onConfirm={rewinding.confirm}
            onCancel={rewinding.cancel}
          />
        </Suspense>
      )}
      <AppDialogs
        overlay={overlay}
        setOverlay={setOverlay}
        trust={trust}
        onCancelTrust={() => nav.setTrust(null)}
        onConfirmTrust={() => void nav.confirmTrust()}
        consent={consent}
        targets={pickerTargets}
        onCancelConsent={() => {
          if (!consent) return;
          setTask(consent.original.task);
          setAttachments(consent.original.attachments);
          for (const m of consent.body.mentions || []) extras.addMention(m);
          if (consent.body.context?.length)
            extras.restoreContext(consent.body.context);
          setConsent(null);
          promptRef.current?.focus();
        }}
        onSendConsent={() => {
          if (!consent) return;
          const { body, original } = consent;
          setConsent(null);
          void actions.startTask({ ...body, handoff_consent: true }, original);
        }}
        settings={{
          cfg,
          initialSection: settings.section,
          initialAdvanced: settings.advanced,
          focusVendor: settings.vendor,
          health,
          sessionId,
          busy,
          onClose: () => setOverlay(""),
          onToast: toast,
          onOpenProject: (path) => void nav.pickProject(path),
          onOpenSession: (id) => void nav.openSession(id),
          onSkillsChanged: reloadCommands,
          onUseSkill: (name) => {
            setTask(`/skill ${name} `);
            promptRef.current?.focus();
          },
          onCatalogChanged: reloadCatalog,
          onModelDownloaded: adoptDownload,
          roles: workspace
            ? {
                workspace,
                sessionId,
                model: modelChoice,
                targets: pickerTargets,
                onChanged: () => void roles.reload(),
              }
            : undefined,
          appearance: appearance.controls,
          onSave: async (values, options) => {
            try {
              await api.saveConfig(values);
              await ws.reloadConfig();
              void picker.reload();
              toast("Settings saved", "ok");
            } catch (e) {
              if (options?.rethrow) throw e;
              toast(String(e), "err");
            }
          },
        }}
        limits={limitsFrom(cfg)}
        allowance={allowance}
        onSaveLimits={actions.saveLimits}
        onOpenSettings={openSettings}
        onSetup={openSetup}
        compare={{
          task: draft.current.trim(),
          loading: !picker.loaded,
          models: compare.models,
          onModels: compare.setModels,
          uncommitted: git.count,
          unsavedFiles: Object.values(memory.memory.filesBuffers)
            .filter((buffer) => buffer.draft !== buffer.base)
            .map((buffer) => buffer.path),
          web: webAllowed && webEnabled,
          onStart: compare.start,
          onClose: () => {
            setOverlay("");
            promptRef.current?.focus();
          },
        }}
        allowanceReturn={allowanceReturn}
        version={health?.version || ""}
        palette={palette}
        projects={listedProjects}
        workspace={workspace}
        onPickProject={(path) => void nav.pickProject(path)}
        onOpenFile={openFileFromQuickOpen}
        onAttachFile={(path) => {
          extras.addMention({ path, kind: "file" });
          toast(`Attached ${path}`, "info");
          promptRef.current?.focus();
        }}
        sessions={sessions}
        onOpenSession={openConversation}
      />
    </div>
  );
}
