import { request, ApiError } from "./lib/transport";
import { createVerificationReader } from "./lib/verificationRefresh";
import type { BillingMode, PickerTarget, UsageSnapshot } from "./lib/picker";
import type { ModelOutcomes } from "./lib/outcomes";
import type { ContextAttachment } from "./lib/pendingAttachments";
import type { PreviewOpened, PreviewServer } from "./lib/preview";

// --- Picker, accounts, local models (docs/API_CONTRACT.md)

// --- Picker, accounts, local models (docs/API_CONTRACT.md)
export type VendorModel = { id: string; label: string; is_default?: boolean; vision?: boolean; };

export type EditorRecoveryDraft = { path: string; base: string; draft: string; base_hash: string; revision: string; updated_at: number };

export type VendorStatus = {
    billing?: BillingMode | null;
    /** Product name without the CLI binary, e.g. "Claude Code". */
    product?: string;
    id: string;
    label: string;
    state: "ready" | "not_logged_in" | "not_installed" | "unavailable" | string;
    status?: string;
    availability: string;
    availability_label: string;
    detail?: string;
    version?: string | null;
    binary?: string | null;
    fix?: string | null;
    account?: { email?: string | null; plan?: string | null; auth_mode?: string | null; } | null;
    models?: VendorModel[];
    accepts_images?: boolean;
    asks_approval?: boolean;
    fetched_at?: number | null;
    error?: string | null;
    usage_note?: string | null;
    login_command?: string[];
    logout_command?: string[];
    shared_cli_note?: string;
    usage?: UsageSnapshot | null;
    /** Antigravity only: Google's ACP agent server, installed on request. */
    install?: AgentInstall | null;
};

/** GET /api/accounts/antigravity/install: the agent server ShadowCode
 * downloads only when the user chooses Install. */
/** GET /api/accounts/antigravity/install: the agent server ShadowCode
 * downloads only when the user chooses Install. */
export type AgentInstall = {
    installed: boolean;
    version: string;
    /** The server in use, or null when none is installed. */
    path: string | null;
    /** The copy in use is the one ShadowCode installed (and can remove). */
    managed: boolean;
    download_bytes: number;
    installed_bytes: number;
    /** Download URL (dl.google.com). */
    source: string;
    /** Folder the managed copy is unpacked into. */
    dir: string;
    state: "not_installed" | "downloading" | "verifying" | "unpacking" | "installed" | "error" | string;
    busy: boolean;
    /** Bytes downloaded so far and the expected total. */
    done: number;
    total: number;
    error: string | null;
};

export type MemoryEstimate = {
    weights_bytes: number;
    kv_cache_bytes: number;
    compute_bytes?: number;
    projector_bytes: number;
    overhead_bytes?: number;
    total_bytes: number;
    context_tokens?: number;
};

export type GgufEntry = {
    id: string;
    name: string;
    path: string;
    bytes: number;
    /** `download`: fetched from the built-in catalog (Delete frees the disk). */
    source: "file" | "directory" | "ollama" | "download" | string;
    architecture: string | null;
    context_train: number | null;
    context_tokens: number;
    compatible: boolean;
    reason: string;
    vision: boolean;
    mmproj: string | null;
    /** Current schema-offering policy, not verified tool/coding capability. */
    tools: boolean;
    tools_reason?: string;
    tools_basis?: "unknown" | "known_template_profile" | "template_hint" | "no_template_hint" | "no_template";
    memory?: MemoryEstimate | null;
    fits?: "gpu" | "cpu" | "no" | string;
    availability?: string;
    last_error?: string | null;
};

/** How a catalog model runs on this computer (GET /api/local-models/downloads). */
/** How a catalog model runs on this computer (GET /api/local-models/downloads). */
export type DownloadFit = "gpu" | "cpu" | "tight" | "no";
export type DownloadState = "available" | "downloading" | "checking" | "paused" | "failed" | "installed";

/** A free model ShadowCode can download, pinned to one Hugging Face commit. */
/** A free model ShadowCode can download, pinned to one Hugging Face commit. */
export type DownloadModel = {
    id: string;
    name: string;
    publisher: string;
    summary: string;
    file: string;
    bytes: number;
    sha256: string;
    license: string;
    license_url: string;
    source_url: string;
    quantization: string;
    architecture: string;
    /** Memory needed at the default context, and at the smallest one. */
    memory_bytes: number;
    min_memory_bytes: number;
    fit: DownloadFit;
    recommended: boolean;
    /** The bundled llama.cpp can load this architecture. */
    supported: boolean;
    unsupported_reason?: string | null;
    state: DownloadState;
    done: number;
    total: number;
    bytes_per_second: number;
    error?: string | null;
    /** The local picker id once downloaded. */
    model_id?: string | null;
    path?: string | null;
};

export type DownloadCatalog = {
    directory: string;
    free_bytes: number | null;
    offline: boolean;
    hardware: { ram_bytes: number; vram_bytes: number | null; gpu: string | null; };
    recommended: string | null;
    recommended_fit: DownloadFit | null;
    /** A download or resume check is running. */
    busy: boolean;
    models: DownloadModel[];
};

export type OllamaModel = {
    tag: string;
    path: string;
    projector: string | null;
    bytes: number;
    compatible: boolean;
    reason: string;
    already_added: boolean;
};

/** Settings › Code intelligence (`/api/code-intel/*`). */
/** Settings › Code intelligence (`/api/code-intel/*`). */
export type CodeIntelSettings = {
    lsp: boolean;
    diagnostics_on_edit: boolean;
    diagnostics_wait_ms: number;
    lsp_idle_minutes: number;
    max_servers: number;
    repo_map_tokens: number;
    semantic_search: boolean;
    embedding_model: string;
    servers: Record<string, { command: string; args: string[]; }>;
};
export type CodeIntelLanguage = {
    language: string;
    label: string;
    available: boolean;
    enabled: boolean;
    server?: string;
    path?: string;
    source?: "config" | "managed" | "path";
    note?: string;
    install_hint?: string;
    managed_package?: string | null;
};
export type CodeIntelManaged = {
    id: string;
    label: string;
    packages: string[];
    approx_bytes: number;
    installed: boolean;
    installed_bytes: number | null;
    progress: { state: string; error?: string | null; } | null;
};
export type EmbeddingModel = {
    id: string;
    name: string;
    summary: string;
    bytes: number;
    license: string;
    installed: boolean;
    active: boolean;
    progress: { state: string; done: number; total: number; error?: string | null; } | null;
};
export type CodeSearchHit = {
    path: string;
    start_line: number;
    end_line: number;
    score: number;
    preview: string;
    symbols?: string;
    bm25?: number;
    similarity?: number;
};
export type CodeSearchResponse = { ok: boolean; query: string; mode: "hybrid" | "bm25"; count: number; hits: CodeSearchHit[] };
export type CodeIntelStatus = {
    config: CodeIntelSettings;
    config_error?: string | null;
    offline: boolean;
    languages: CodeIntelLanguage[];
    servers: { root: string; language: string; server?: string; state: string; last_error?: string | null; }[];
    managed: CodeIntelManaged[];
    npm: { available: boolean; path?: string | null; node?: string | null; };
    index: {
        files: number;
        symbols: number;
        chunks: number;
        languages: Record<string, number>;
        /** Indexable files the last scan found. */
        total?: number | null;
        complete?: boolean;
        /** The project has more files than a scan follows (250,000). */
        capped?: boolean;
        /** Only this folder is scanned. */
        focus?: string | null;
        size_bytes?: number;
        /** Kept between runs in the profile's cache. */
        persistent?: boolean;
    } | null;
    embeddings: {
        models: EmbeddingModel[];
        active: string | null;
        runtime: string | null;
        coverage: { embedded: number; chunks: number; } | null;
        backfill: { state: string; embedded: number; error?: string | null; } | null;
    };
};
export type LocalCatalog = {
    context_size?: number;
    hardware?: {
        cpu_cores?: number;
        ram_bytes?: number;
        available_bytes?: number;
        gpu?: string | null;
        vram_bytes?: number | null;
        backend?: "vulkan" | "metal" | "cpu" | "unknown" | string;
        devices?: string[];
        detail?: string;
    };
    runtime?: {
        state: "ready" | "setup_required" | "unavailable" | string;
        path?: string | null;
        origin?: string;
        version?: string | null;
        backend?: string | null;
        commit?: string | null;
        detail?: string;
    };
    models?: GgufEntry[];
    loaded?: {
        id: string;
        name: string;
        port?: number;
        since?: number;
        context_tokens?: number;
        backend?: string;
        cpu_fallback?: boolean;
        fallback_reason?: string | null;
        in_use?: number;
    } | null;
    ollama_store?: { path?: string | null; available: boolean; models: OllamaModel[]; };
};

export type PickerResponse = { targets: PickerTarget[]; local_engine?: LocalCatalog; vendors?: Record<string, VendorStatus>; generated_at?: number; };

export type AccountsResponse = { vendors: Record<string, VendorStatus>; config?: Record<string, unknown>; local_engine?: LocalCatalog };

/** GET /api/openrouter: the saved API key's state (never the key itself) and
 * the cached model list. */
/** GET /api/openrouter: the saved API key's state (never the key itself) and
 * the cached model list. */
export type OpenRouterStatus = {
    key_set: boolean;
    key: {
        label: string;
        /** USD used by this key. */
        usage: number;
        limit: number | null;
        limit_remaining: number | null;
        is_free_tier: boolean;
        /** Account balance in USD (credits bought minus used), when reported. */
        credits_remaining?: number | null;
    } | null;
    key_error: string | null;
    models: number;
    tool_models: number;
    /** Unix seconds of the last model-list fetch. */
    fetched_at: number | null;
    offline: boolean;
    keys_url: string;
    activity_url: string;
};

/** The OpenAI-compatible servers a user can add (docs/API_CONTRACT.md,
 * "Your own endpoints"). */
/** The OpenAI-compatible servers a user can add (docs/API_CONTRACT.md,
 * "Your own endpoints"). */
export type EndpointProvider = "ollama" | "local" | "llamacpp" | "vllm" | "grok" | "openai_compatible";

export type EndpointRequest = {
    provider: EndpointProvider;
    /** A bare host gains `/v1`; empty means the preset's address. */
    endpoint?: string;
    /** Typed in the form; sent as a bearer token, saved only when adding. */
    api_key?: string;
    /** The name the key is saved under; empty means the engine's default. */
    api_key_env?: string;
};

/** POST /api/providers/models: what one server lists. Nothing is saved. */
/** POST /api/providers/models: what one server lists. Nothing is saved. */
export type EndpointModels = {
    ok: boolean;
    provider: EndpointProvider;
    label: string;
    /** Normalized address, as it will be saved. */
    endpoint: string;
    api_key_env: string;
    /** A key is already saved under `api_key_env`. */
    key_saved: boolean;
    /** The server runs on this computer. */
    local: boolean;
    models: { id: string; name: string; size_bytes: number; context_limit: number; detail: string; }[];
};

/** POST /api/models/test: one short completion (45 s limit). */
/** POST /api/models/test: one short completion (45 s limit). */
export type ModelTest = { ok: boolean; reply?: string; error?: string | null; latency_ms: number; };

/** GET /api/allowance: how much each way of running a model has left, only
 * from what each source reports (no estimates). */
/** GET /api/allowance: how much each way of running a model has left, only
 * from what each source reports (no estimates). */
export type AllowanceState = "ok" | "low" | "limit_reached" | "unknown" | "sign_in" | "not_installed" | "unavailable" | "offline" | "no_key" | "none";

export type AllowanceWindow = {
    label: string;
    remaining_percent: number | null;
    /** Unix seconds. */
    resets_at: number | null;
};

export type AllowanceRow = {
    /** "cli:codex" …, "openrouter" or "local". */
    id: string;
    kind: "subscription" | "api_key" | "local" | string;
    product: string;
    state: AllowanceState | string;
    headline: string;
    remaining_percent: number | null;
    windows?: AllowanceWindow[];
    plan?: string | null;
    note?: string | null;
    /** Unix seconds of the vendor's last usage check. */
    last_checked?: number | null;
    usage_url?: string | null;
    /** OpenRouter only, USD. */
    used?: number | null;
    limit?: number | null;
    limit_remaining?: number | null;
    /** Local only. */
    ready_models?: number;
    on_limit?: "local" | "ask" | string;
    fallback?: { id: string; name: string; } | null;
};

export type AllowanceResponse = { generated_at: number; rows: AllowanceRow[] };

/** config `limits`: what happens when a subscription reports its plan limit. */
/** config `limits`: what happens when a subscription reports its plan limit. */
export type LimitsConfig = {
    on_limit?: "local" | "ask" | string;
    /** "" = automatic, or a `local:gguf:` picker id. */
    fallback_model?: string;
};

export type LoginProgress = {
    running: boolean;
    cancellation_requested?: boolean;
    lines: string[];
    done: { ok: boolean; detail?: string; availability?: string; availability_label?: string; } | null;
};

export type ConsentRequest = {
    error?: string;
    needs_consent: true;
    handoff: {
        from?: string | null;
        to?: string | null;
        excerpt_chars?: number;
        images?: number;
        reason?: string;
        /** `second_opinion`: a review or second opinion, not a turn. */
        purpose?: string;
        /** Changed files the review includes. */
        files?: number;
        /** Cloud roles that would receive this conversation's work
         * (Plan → Implement → Review, or an @agent on a role's model). */
        roles?: ConsentRole[];
    };
};

/** One cloud role named in a consent request. */
/** One cloud role named in a consent request. */
export type ConsentRole = {
    role?: RoleId | null;
    label?: string | null;
    name: string;
    provider?: string;
    /** Set when an @agent request asked. */
    agent?: string;
};

/** The roles a project assigns (GET/POST /api/roles, docs/SUBAGENTS.md). */
/** The roles a project assigns (GET/POST /api/roles, docs/SUBAGENTS.md). */
export type RoleId = "plan" | "implement" | "review" | "explore";
/** Each role is "" (the conversation's model), "skip" (plan and review) or
 * a picker id. */
/** Each role is "" (the conversation's model), "skip" (plan and review) or
 * a picker id. */
export type RoleSetup = {
    /** Code tasks run as Plan → Implement → Review. */
    pipeline: boolean;
    plan: string;
    implement: string;
    review: string;
    explore: string;
    /** The preset last applied; "" once a role was changed by hand. */
    preset: string;
    updated_at?: number;
};
/** One role resolved for the open conversation. */
/** One role resolved for the open conversation. */
export type RoleTarget = {
    role: RoleId;
    label: string;
    setting: string;
    id?: string;
    name?: string;
    provider?: string;
    local?: boolean;
    runner?: "vendor" | "shadowcode";
    vendor?: string | null;
    /** How it is paid for. */
    cost?: "local" | "subscription" | "api";
    skipped?: boolean;
    /** Why it cannot run (offline, turned off, missing model). */
    blocked?: string;
    /** Cloud role in a conversation on this computer: asked before it runs. */
    needs_consent?: boolean;
};
export type RolePreset = { id: string; label: string; description: string; roles: Record<RoleId, string> };
export type RolesView = {
    workspace: string;
    setup: RoleSetup;
    roles: Record<RoleId, RoleTarget>;
    presets: RolePreset[];
    conversation: { id: string; name: string; local: boolean; };
    offline: boolean;
    /** Cloud providers this conversation already allowed as roles. */
    consented: string[];
};
export type RolesChange = Partial<Omit<RoleSetup, "updated_at">> & {
    workspace?: string;
    session_id?: string;
    /** The composer's model, which roles set to "" use. */
    model?: string;
};

/** An explicit user-selected check, executed locally without a model turn. */
/** An explicit user-selected check, executed locally without a model turn. */
export type CheckJobRequest = { workspace: string; session_id: string; command: string; timeout: number; queue: false; };

export type StartJobRequest = {
    task: string;
    attachment_context?: string;
    workspace?: string;
    session_id?: string;
    model?: string;
    purpose?: string;
    queue?: boolean;
    images?: string[];
    web?: boolean;
    handoff_consent?: boolean;
    /** Reasoning effort (`low`, `medium`, `high`); omitted keeps the model's
     * default. Only for rows whose picker entry has `reasoning`. */
    effort?: string;
    /** Files and folders the message @-mentions. */
    mentions?: { path: string; kind: "file" | "dir"; }[];
    /** Elements and console messages from the Preview tab; the engine appends
     * their `text` after the task (docs/PREVIEW.md). */
    context?: ContextAttachment[];
    /** Start a new conversation in a fresh worktree of the project; it runs
     * beside a task in the main checkout. */
    worktree?: boolean;
    /** Run a Code task as Plan → Implement → Review (a Plan task as its plan
     * role) with the project's roles. */
    roles?: boolean;
    /** "Only change these": edits outside `mentions` ask first. */
    only_change?: boolean;
    /** A worktree task starts from this branch instead of the current files. */
    base_branch?: string;
};

/** A conversation run in its own managed worktree ("Run in new worktree"),
 * GET /api/worktree-tasks/{id}. */
/** A conversation run in its own managed worktree ("Run in new worktree"),
 * GET /api/worktree-tasks/{id}. */
export type WorktreeTask = {
    id: string;
    /** The project (main checkout). */
    workspace: string;
    session_id: string;
    worktree: string;
    branch: string;
    base: { commit: string; head: string; included_uncommitted: boolean; };
    task: string;
    created_at: number;
    finished_at?: number | null;
    /** starting | running | done | applied | branch | discarded */
    state: string;
    job_id: string;
    status: string;
    changed_files: CompareFile[];
    changed_files_truncated: boolean;
    applied_files: string[];
    /** Files `git apply --check` refused on the last apply (nothing written). */
    conflicts: string[];
    conflict_detail: string;
    kept_branch?: string | null;
    notes: string[];
    removed: boolean;
    /** The task's own port (`PORT`), from the project's worktree setup. */
    port?: number | null;
    /** What preparing the worktree did (empty when nothing is set up). */
    setup?: {
        ok?: boolean;
        copied?: string[];
        skipped?: { path: string; reason: string; }[];
        commands?: {
            command: string;
            ok: boolean;
            exit_code?: number | null;
            /** Set when it did not exit by itself. */
            stopped?: "timeout" | "cancelled" | "signal" | "not_started";
            signal?: number;
            seconds: number;
            output: string;
        }[];
    } | null;
};

/** The engine's per-task token and cost accounting (API contract "Usage"). */
/** The engine's per-task token and cost accounting (API contract "Usage"). */
export type Usage = {
    prompt_tokens?: number;
    completion_tokens?: number;
    total_tokens?: number;
    cached_tokens?: number;
    cache_write_tokens?: number;
    cost_usd?: number | null;
    cost_estimated?: boolean;
    estimated?: boolean;
    source?: string;
    turns?: number;
};

/** Spending limits for paid API models (`spending` in the settings;
 * `null` turns a limit off). */
/** Spending limits for paid API models (`spending` in the settings;
 * `null` turns a limit off). */
export type SpendingLimits = { task_usd: number | null; daily_usd: number | null; };

/** GET /api/spending. */
/** GET /api/spending. */
export type SpendingStatus = {
    limits: SpendingLimits;
    today: {
        day: string;
        usd: number;
        estimated: boolean;
        unknown_turns: number;
        limit: number | null;
        resets_at: number;
    };
    /** Limit cards waiting for an answer (`spend.limit_reached` payloads). */
    waiting: Record<string, unknown>[];
};

/** GET /api/spending/estimate: shown only for paid models with prices. */
/** GET /api/spending/estimate: shown only for paid models with prices. */
export type SpendEstimate = { show: false; reason: string; } | {
    show: true;
    low_usd: number;
    high_usd: number;
    label: string;
    context_tokens: number;
    model: string;
    detail: string;
};

/** A one-shot continuation after a plan limit resets
 * (`/api/sessions/{id}/scheduled-resume`). */
/** A one-shot continuation after a plan limit resets
 * (`/api/sessions/{id}/scheduled-resume`). */
export type ScheduledResume = {
    id: string;
    session_id: string;
    job_id: string;
    target: string;
    label: string;
    at: number;
};

/** What exactly ran a job (`Job.run`, `agent.completed` `run`). */
/** What exactly ran a job (`Job.run`, `agent.completed` `run`). */
export type RunRecord = {
    model_id: string;
    model: string;
    provider: string;
    route: string;
    vendor?: string | null;
    vendor_version?: string | null;
    effort?: string | null;
    app_version: string;
    app_commit?: string | null;
    settings_hash: string;
    rules_hash?: string | null;
    recorded_at?: number;
};

function consentFrom(value: unknown): ConsentRequest | null {
  if (
    value &&
    typeof value === "object" &&
    (value as { needs_consent?: unknown }).needs_consent === true
  ) {
    const body = value as ConsentRequest;
    return { ...body, handoff: body.handoff || {} };
  }
  return null;
}

export type Project = { id: string; path: string; name: string; last_opened: number };
export type Session = {
    id: string;
    workspace: string;
    status: string;
    title?: string;
    updated_at: number;
    usage_json?: string;
    parent_id?: string;
    /** Set on a Compare lane's conversation (hidden from the sidebar). */
    compare_id?: string | null;
    /** The lane's picker id. */
    compare_lane?: string | null;
    /** Set while the conversation runs in its own worktree. */
    worktree_task?: string | null;
    /** The project a worktree conversation belongs to (listed under it). */
    worktree_source?: string | null;
    /** Search results only: the prompt or answer that matched, unless the
     * title already shows the words. */
    match?: SessionMatch;
};
/** An excerpt around a task-search match; `start`/`end` are character
 * (code point) offsets of the matched words in `snippet`. */
/** An excerpt around a task-search match; `start`/`end` are character
 * (code point) offsets of the matched words in `snippet`. */
export type SessionMatch = { field: "prompt" | "answer"; snippet: string; start: number; end: number; };
export type SessionDetail = Session & {
    /** The open worktree task this conversation runs in (as last saved). */
    worktree?: WorktreeTask | null;
    /** Sum of the conversation's finished jobs. */
    usage?: Usage;
    tasks: { id: string; prompt: string; summary?: string; status: string; }[];
    events: EventRow[];
    event_cursor: number;
    history_page?: { first_cursor: number; has_older: boolean; };
    /** Picker id remembered for this conversation (POST /api/sessions/{id}/target). */
    execution_target?: string | null;
    native_sessions?: Record<string, string>;
};
export type HistoryPage = { events: EventRow[]; first_cursor: number; event_cursor: number; has_older: boolean };
/** An agent definition for subagents (GET /api/agents). */
/** An agent definition for subagents (GET /api/agents). */
export type AgentInfo = {
    name: string;
    description: string;
    mode: "read-only" | "write";
    model?: string | null;
    source: "builtin" | "project" | "user";
    path: string;
};
export type EventRow = { id?: number; ts: number; type: string; payload: Record<string, unknown>; session_id?: string; task_id?: string };
export type ProjectSkill = {
    name: string;
    content: string;
    raw_content?: string;
    description?: string;
    path?: string;
    mode?: string;
    hash?: string;
};
export type FileEntry = { name: string; path: string; type: "file" | "dir" };
export type PlanStep = { id: string; title: string; status: string; detail?: string };
/** What an approval would do (approvals::preview in the engine). */
/** What an approval would do (approvals::preview in the engine). */
export type PreviewFile = {
    path: string;
    status: "added" | "modified" | "deleted" | string;
    /** Unified diff body: `@@` headers and `+`/`-`/space lines. */
    diff: string;
    added: number;
    removed: number;
    truncated: boolean;
    binary: boolean;
};
export type ApprovalPreview = { kind: "files"; files: PreviewFile[]; } | { kind: "command"; command: string; cwd: string; } | { kind: "move"; from: string; to: string; } | { kind: "folder"; path: string; };
export type Approval = {
    id: string;
    session_id?: string;
    task_id?: string;
    command?: string;
    reason?: string;
    tool?: string;
    pending?: boolean;
    preview?: ApprovalPreview | null;
    /** What "Allow for this task" covers ("file edits", "`cargo test`
     * commands"); empty when the action can only be allowed once. */
    grant?: string;
    /** A note given with Deny reaches the agent. */
    note?: boolean;
    /** The action in plain words (risk tag, whether Rewind can undo it). */
    assessment?: ApprovalAssessment | null;
    /** What "Always allow in this project" would cover, in words; empty when
     * it is not offered. */
    always?: string;
};
export type ApprovalRisk = "read_only" | "changes_files" | "shares_content" | "controls_app" | "network" | "outside" | "destructive" | "remote_code" | "admin";
/** A section another check adds to an approval card (for example new
 * dependencies). */
/** A section another check adds to an approval card (for example new
 * dependencies). */
export type ApprovalCheck = { title: string; level?: "info" | "warn" | "danger"; items: string[]; };
export type ApprovalAssessment = {
    risk: ApprovalRisk;
    risk_label: string;
    explanation: string;
    undo: "nothing" | "yes" | "partly" | "no";
    undo_label: string;
    notes: string[];
    /** The command was read completely. */
    read: boolean;
    checks: ApprovalCheck[];
};
/** A possible secret found before a commit or push. */
/** A possible secret found before a commit or push. */
export type SecretFinding = {
    path: string;
    line: number | null;
    kind: string;
    /** The first characters and the length, never the value. */
    preview: string;
    commit?: string;
};
/** One of the project's own Git hooks. */
/** One of the project's own Git hooks. */
export type GitHook = { name: string; path: string; preview: string; };
/** A commit's answer: done, or refused in band (secrets, hooks question). */
/** A commit's answer: done, or refused in band (secrets, hooks question). */
export type CommitResult = {
    ok: boolean;
    status?: number;
    error?: string;
    secrets?: SecretFinding[];
    /** More findings than are listed. */
    secrets_truncated?: boolean;
    /** What the secret check could not read, in a sentence. */
    secrets_unchecked?: string | null;
    needs_hooks_choice?: boolean;
    hooks?: GitHook[];
    /** The hooks the question shows; send it back with `hooks: "run"`. */
    hooks_fingerprint?: string;
    /** The hooks changed since the user chose to run them. */
    hooks_changed?: boolean;
    hooks_ran?: boolean;
};
/** Commit options: overrides and the answer to the hooks question. */
/** Commit options: overrides and the answer to the hooks question. */
export type CommitOptions = { allow_secrets?: boolean; hooks?: "run" | "skip"; hooks_fingerprint?: string; };
/** The project's hooks and the saved answer (Settings). */
/** The project's hooks and the saved answer (Settings). */
export type GitHooksState = {
    workspace: string;
    hooks: GitHook[];
    run: boolean | null;
    /** Hooks the user chose to run changed; the next commit asks again. */
    changed: boolean;
    fingerprint: string;
};
export type SecretStorage = {
    keyring: {
        available: boolean;
        detail: string | null;
        /** The macOS Keychain or the freedesktop Secret Service. */
        kind?: "keychain" | "secret_service";
    };
    file: string;
    keys: { name: string; place: "file" | "keyring"; }[];
};
/** What each new task worktree gets (`/api/worktree-tasks/setup`). */
/** What each new task worktree gets (`/api/worktree-tasks/setup`). */
export type WorktreeSetup = { copy: string[]; setup: string[]; teardown: string[]; port_start: number; port_end: number; };
/** One "Always allow in this project" command. */
/** One "Always allow in this project" command. */
export type AlwaysAllowed = { command: string; added_at: number; };
export type ReviewFile = {
    path: string;
    status: "added" | "modified" | "deleted" | "unchanged" | "unavailable";
    /** checkpoint: compared with the file before this task; git: a vendor
     * agent's change, compared with the last commit. */
    source: "checkpoint" | "git" | "none";
    added: number;
    removed: number;
    binary: boolean;
    /** Current content digest, or "missing" for a deleted file. Absent when
     * unavailable or served by an older engine; never trust marks without it. */
    hash?: string;
    error?: string;
};
export type ReviewHunk = { id: string; header: string; lines: { kind: "add" | "del" | "ctx"; text: string; eol?: boolean }[] };
export type ReviewFileDetail = ReviewFile & {
    hunks: ReviewHunk[];
    hash: string;
    /** A secret file (`.env`, keys): its contents are not shown, but it can
     * still be undone as a whole. */
    secret?: boolean;
    /** A lockfile: the packages it adds, updates and removes. */
    lockfile?: LockfileChange;
};
export type LockfileChange = {
    summary: string;
    added: { name: string; to?: string; }[];
    updated: { name: string; from?: string; to?: string; }[];
    removed: { name: string; from?: string; }[];
};
export type LifecycleHook = {
    name: string;
    events: string[];
    builtin: boolean;
    command?: string;
    description?: string;
    path?: string;
    hash?: string;
    enabled?: boolean;
    timeout_sec?: number;
    path_suffix?: string;
};
export type HookCatalog = {
    hooks: LifecycleHook[];
    dirs: string[];
    issues?: string[];
    format?: string;
    workspace?: string;
    trusted?: boolean;
    approved?: { path: string; hash: string; }[];
};
export type ManagedWorktree = {
    id: string;
    source: string;
    path: string;
    branch: string;
    base_commit: string;
    common_directory: string;
    state: string;
    created_at: number;
    detail: string;
};
export type WorktreeRepairReview = {
    record: ManagedWorktree;
    administrative_directory: string;
    head: string;
    checkout_pointer: string | null;
    registration_pointer: string | null;
    warning: string;
    hash: string;
};
export type WorktreeCopyReview = {
    source: string;
    head: string;
    staged_diff: string;
    unstaged_diff: string;
    untracked: { path: string; bytes: number; hash: string; mode: number; }[];
    intent_to_add: string[];
    hash: string;
};
export type WorktreeReturnReview = {
    record: ManagedWorktree;
    source_head: string;
    source_branch: string;
    worktree_head: string;
    worktree_branch: string;
    merge_base: string;
    diff: string;
    hash: string;
};
export type WorktreeRecovery = { record: ManagedWorktree; commit: string; branch: string; warning: string; hash: string };
export type WorktreeInspection = {
    record: ManagedWorktree;
    head: string;
    current_branch: string;
    status: string;
    can_remove: boolean;
    reason: string;
    hash: string;
};
export type TaskTimings = {
    schema_version: number;
    complete: boolean;
    total_seconds: number;
    queue_seconds: number;
    active_seconds?: number | null;
    preparation_seconds?: number | null;
    runtime_wait_seconds?: number | null;
    model_load_seconds?: number | null;
    model_reused?: boolean | null;
    model_requests_seconds?: number | null;
    model_requests: number;
    first_text_seconds?: number | null;
    first_text_request?: number | null;
    tool_batches_seconds?: number | null;
    final_checks_seconds?: number | null;
    check_process_seconds?: number | null;
};
export type Job = {
    timings?: TaskTimings | null;
    id: string;
    task_id?: string;
    workspace: string;
    event_cursor: number;
    started_at: number;
    finished_at?: number;
    session_id: string;
    status: string;
    summary?: string;
    task?: string;
    task_truncated?: boolean;
    purpose?: string;
    usage?: Record<string, number>;
    model?: string;
    mode?: string;
    routing?: RoutingDecision | null;
    web?: boolean;
    result?: {
        timings?: TaskTimings | null;
        success: boolean;
        summary: string;
        plan: { goal: string; steps: PlanStep[]; };
        usage?: Record<string, number>;
        verification?: Record<string, unknown>;
        /** Set when a subscription reported its plan limit (status limit_reached). */
        limit_reached?: {
            vendor: string;
            detail?: string;
            usage?: unknown;
            /** When the plan resets, when the vendor said (Unix seconds). */
            resets_at?: number | null;
        };
        run?: RunRecord;
    };
    /** What exactly ran this job. */
    run?: RunRecord | null;
    /** Set on the answer to a "Run in new worktree" start. */
    worktree_task?: WorktreeTask;
    /** The second opinion this job runs (job summaries); such jobs run in a
     * hidden conversation and are not the user's queued follow-ups. */
    second_opinion?: string | null;
};
export type Health = {
    ok: boolean;
    desktop_attached?: boolean;
    version?: string;
    workspace: string;
    trusted?: boolean;
    permissions?: Record<string, unknown>;
    provider?: { ok: boolean; name: string; detail: string; };
    tools?: Record<string, { ok: boolean; path?: string; detail?: string; }>;
    model?: Record<string, unknown>;
    onboarding?: { completed: boolean; };
};
export type DiffHunk = { header: string; lines: { kind: string; text: string }[] };
export type ExecResult = { ok: boolean; command: string; stdout: string; stderr: string; exit_code: number; error?: string };
export type Milestone = {
    id: string;
    title: string;
    status: string;
    detail?: string;
    task_id?: string;
    require_verification?: boolean;
    mode?: string;
};
export type Goal = {
    id: string;
    workspace: string;
    instruction: string;
    title?: string;
    status: string;
    progress: number;
    progress_pct: number;
    running: boolean;
    milestones: Milestone[];
    updated_at: number;
    session_id?: string;
    job_id?: string;
    run_detail?: string;
};
export type BackgroundTask = {
    id: string;
    name: string;
    command: string;
    status: string;
    pid: number;
    exit_code: number | null;
    output: string;
    cwd?: string;
    started_at?: number;
    ended_at?: number | null;
    error?: string;
    truncated?: boolean;
    output_preview_truncated?: boolean;
};
export type RoutingDecision = {
    purpose: string;
    source: string;
    requested: string;
    model_id: string;
    model_name: string;
    provider: string;
    context_limit: number;
    fallback_reason?: string | null;
    inference?: string;
};
export type DoctorReport = {
    ok: boolean;
    version: string;
    diagnostic_export?: {
        id: string;
        filename: string;
        content: string;
        mime: string;
        captured_at: string;
        byte_length: number;
    };
    checks: {
        id: string;
        ok: boolean;
        status?: "pass" | "warn" | "fail" | "info" | "not_checked";
        label: string;
        detail?: string;
        fix?: string;
    }[];
    suggestions: string[];
};
export type McpServer = { name: string; command?: string[] | null; url?: string | null };
export type NativeMcpServer = McpServer & {
    api_key_env?: string | null;
    id: string;
    hash: string;
    description: string;
    timeout_sec: number;
    env_names: string[];
    env_refs: Record<string, string>;
    enabled: boolean;
    transport: "stdio" | "http";
};
export type NativeMcpCatalog = {
    format: "native-mcp-v1";
    servers: NativeMcpServer[];
    approved: { workspace: string; server: string; hash: string; }[];
    issues: string[];
    workspace: string;
    trusted: boolean;
    dirs: string[];
};

/** docs/COMPARE.md: one task on 2–3 models, each in its own worktree. */
/** docs/COMPARE.md: one task on 2–3 models, each in its own worktree. */
export type LocalFileIdentity = {
    path: string;
    bytes: number;
    modified_ns?: string | null;
    device?: string;
    inode?: string;
    changed_seconds?: number;
    changed_nanoseconds?: number;
};
export type LocalStringIdentity = { sha256: string; bytes: number };
export type LocalToolCapabilities = {
    field_status: "missing" | "invalid" | "reported";
    supports_tools: boolean | null;
    supports_tool_calls: boolean | null;
    supports_parallel_tool_calls: boolean | null;
    supports_object_arguments: boolean | null;
    invalid_fields: string[];
};
export type LocalModelProvenance = {
    schema: 1;
    identity_kind: "filesystem_metadata";
    files: { model: LocalFileIdentity; runtime: LocalFileIdentity; projector?: LocalFileIdentity | null; };
    model: {
        gguf_version?: number;
        architecture?: string | null;
        header_sha256?: string;
        header_bytes?: number;
        quantization?: { file_type?: number | null; version?: number | null; tensor_type_counts?: Record<string, number>; };
        chat_template?: LocalStringIdentity | null;
    };
    runtime: {
        reported_version?: string | null;
        reported_commit?: string | null;
        reported_generation_defaults?: Record<string, number | string[]> | null;
        reported_chat_template?: LocalStringIdentity | null;
        reported_chat_template_tool_use?: LocalStringIdentity | null;
        reported_tool_capabilities?: LocalToolCapabilities;
    };
    template_override?: {
        profile?: string;
        source?: string;
        source_commit?: string;
        source_sha256?: string;
        source_template?: LocalStringIdentity;
        template?: LocalStringIdentity;
        match_kind?: "source_exact" | "pinned_lexer_exact";
        normalization?: "none" | "single_final_lf_removed";
        runtime_template_verified?: boolean;
    } | null;
    context: { requested_tokens?: number; reported_tokens?: number | null; };
    gpu: { requested_mode?: string; launch_mode?: string; reported_backend?: string; };
};
export type LocalRuntimeReceipt = {
    model_id: string;
    preparation_seconds: number;
    automatic_cpu_fallback_allowed: boolean;
    runtime?: { backend: string; context_tokens: number; cpu_fallback?: boolean; provenance?: LocalModelProvenance; } | null;
    request_policy?: {
        sampling_source?: string;
        sampling_overrides?: Record<string, number>;
        max_tokens_policy?: string;
        chat_template_kwargs?: { enable_thinking?: boolean; } | null;
    };
};
export type CompareFile = {
    path: string;
    /** added | modified | deleted */
    status: string;
    additions: number;
    deletions: number;
    binary: boolean;
};
export type CompareLane = {
    model: string;
    name: string;
    session_id: string;
    job_id: string;
    worktree: string;
    worktree_id: string;
    branch: string;
    base_commit: string;
    /** The lane's latest job status (queued, running, paused, cancelling,
     * completed, failed, cancelled, limit_reached, interrupted). */
    status: string;
    summary: string;
    changed_files: CompareFile[];
    changed_files_truncated: boolean;
    checks: {
        passed: number;
        failed: number;
        incomplete?: number;
        commands: { command: string; exit_code: number | null; success: boolean; state?: string; }[];
    };
    duration_s: number;
    timings?: TaskTimings | null;
    local_progress?: { model_id: string; phase: string; } | null;
    local_runtime?: LocalRuntimeReceipt | null;
    usage: { prompt_tokens?: number; completion_tokens?: number; total_tokens?: number; estimated?: boolean; cost?: number; } | null;
    error: string | null;
    removed: boolean;
};
export type CompareRecord = {
    id: string;
    workspace: string;
    task: string;
    mode: string;
    web: boolean;
    created_at: number;
    finished_at: number | null;
    state: "running" | "done" | "applied" | "discarded" | string;
    base: { commit: string; head: string; included_uncommitted: boolean; };
    lanes: CompareLane[];
    winner: string | null;
    applied_files: string[];
    cleanup_pending?: boolean;
    notes: string[];
};
export type CompareScore = { model: string; name: string; wins: number; runs: number };
export type StartCompareRequest = {
    workspace?: string;
    task: string;
    attachment_context?: string;
    models: string[];
    mode?: "code" | "plan" | "ask";
    web?: boolean;
};

/** GET /api/sandbox/status: shell isolation this computer provides. */
/** GET /api/sandbox/status: shell isolation this computer provides. */
export type SandboxStatus = {
    platform?: "linux" | "macos" | "windows";
    effective: "bubblewrap" | "seatbelt" | "appcontainer" | "landlock" | "none" | "blocked";
    bubblewrap: { installed: boolean; works: boolean; detail: string; };
    /** macOS only. */
    seatbelt?: { works: boolean; detail: string; };
    /** Windows only. */
    appcontainer?: { works: boolean; detail: string; };
    landlock_abi: number;
    network_namespace: { available: boolean; detail: string; };
    require: boolean;
    shell_network: "off" | "on" | "allowlist";
    allow: string[];
    home_read_only: string[];
    home_skipped: string[];
    never_mounted: string[];
};

/** How this copy was installed (`/api/about`, `/api/updates`). */
/** How this copy was installed (`/api/about`, `/api/updates`). */
export type InstallInfo = {
    kind: "appimage" | "deb" | "flatpak" | "windows_installer" | "mac_app" | "system" | "source" | "unknown";
    label: string;
};

/** The newest stable release GitHub reported. */
/** The newest stable release GitHub reported. */
export type UpdateRelease = {
    version: string;
    tag: string;
    /** The release page with its notes and downloads. */
    url: string;
    published_at?: string | null;
    /** It carries the signature files the AppImage installer needs. */
    signed: boolean;
};

/** What to do to update this kind of installation. */
/** What to do to update this kind of installation. */
export type UpdateStep = { text: string; command: string | null; link: string | null; };

/** `GET /api/updates`: the update notice and its settings. Only
 * `?auto=1` (at most once a day) and `POST /api/updates/check` reach
 * GitHub. */
/** `GET /api/updates`: the update notice and its settings. Only
 * `?auto=1` (at most once a day) and `POST /api/updates/check` reach
 * GitHub. */
export type UpdateStatus = {
    current: string;
    /** False when the build or a system policy turned checks off. */
    allowed: boolean;
    /** The daily check runs (policy and `updates.check`). */
    automatic: boolean;
    /** `updates.check` in config.yaml; null follows the packaged default. */
    setting: boolean | null;
    default_on: boolean;
    offline: boolean;
    policy_message: string | null;
    policy_source: string | null;
    install: InstallInfo;
    last_checked_at: number | null;
    last_attempt_at: number | null;
    error: string | null;
    latest: UpdateRelease | null;
    available: boolean;
    dismissed: boolean;
    next_step: UpdateStep | null;
    releases_url: string;
};

/** `GET /api/about`: Settings › About. */
/** `GET /api/about`: Settings › About. */
export type AboutInfo = {
    name: string;
    publisher: string;
    version: string;
    commit: string | null;
    install: InstallInfo;
    license: {
        spdx: string;
        name: string;
        holder: string;
        trademark_policy: string;
        /** ShadowCode's NOTICE file. */
        notice: string;
        /** Folder with third-party license texts, when installed. */
        third_party: string | null;
    };
    links: {
        website: string;
        publisher: string;
        contributors: string;
        trademarks: string;
        repository: string;
        release_notes: string;
        releases: string;
        license: string;
        notice: string;
        issues: string;
        user_guide: string;
    };
    updates: UpdateStatus;
};

/** Settings › Remote access (`/api/remote`, desktop only). */
/** Settings › Remote access (`/api/remote`, desktop only). */
export type RemoteStatus = {
    enabled: boolean;
    running: boolean;
    address: string;
    port: number;
    /** `ip:port` the server listens on while it runs. */
    bound: string | null;
    url: string | null;
    public_url: string;
    /** Bound to something other than loopback (reachable from the network). */
    exposed: boolean;
    allow_terminals: boolean;
    error: string | null;
    addresses: { address: string; interface: string; kind: "loopback" | "tailscale" | "lan"; }[];
    devices: {
        id: string;
        name: string;
        created_at: number;
        last_seen: number | null;
        /** Came back with a restore: cannot connect until remote access is
         * turned on. */
        restored: boolean;
    }[];
    ntfy: {
        server: string;
        topic: string;
        details: boolean;
        events: { approval: boolean; finished: boolean; failed: boolean; limit: boolean; };
        token_saved: boolean;
        configured: boolean;
        /** Came back with a restore: nothing is sent until the server and topic
         * are saved again or remote access is turned on. */
        restored: boolean;
        error: string | null;
    };
};
export type RemotePairing = { link: string; base: string; expires_in: number; qr: { size: number; rows: string[] } };
export type NtfyChange = Partial<Pick<RemoteStatus["ntfy"], "server" | "topic" | "details">> & {
    events?: Partial<RemoteStatus["ntfy"]["events"]>;
    /** A new access token; "" removes the saved one. */
    token?: string;
};

const get = <T>(path: string) => request<T>(path);
const post = <T>(path: string, body: unknown = {}) => request<T>(path, "POST", body);
const put = <T>(path: string, body: unknown = {}) => request<T>(path, "PUT", body);
const del = <T>(path: string, body?: unknown) => request<T>(path, "DELETE", body);
const patch = <T>(path: string, body?: unknown) => request<T>(path, "PATCH", body);
const enc = encodeURIComponent;
const withQuery = (path: string, params: Record<string, string | number | boolean | undefined>) => {
  const qs = Object.entries(params)
    .filter(([, v]) => v !== undefined)
    .map(([k, v]) => `${enc(k)}=${enc(String(v))}`)
    .join("&");
  return qs ? `${path}${path.includes("?") ? "&" : "?"}${qs}` : path;
};
const readJobVerification = createVerificationReader((job_ids) => post("/api/jobs/verification-refresh", { job_ids }));

export type ParallelPlan = {
    id: string;
    goal: string;
    source: string;
    lead_note: string;
    verify_status: string;
    workers: {
        item: { id: string; title: string; prompt: string; };
        worktree_path: string;
        branch: string;
        status: string;
    }[];
};
export type GuardianStatus = { enabled: boolean; last_run?: number; last_result?: { tests: { hint?: string; executed: boolean } } };
export type ContextPreview = {
    items: {
        path: string;
        kind: "file" | "dir" | string;
        included: boolean;
        reason: string;
        bytes: number;
        total_bytes: number | null;
        from_line: number | null;
        to_line: number | null;
        entries: string[];
        truncated: boolean;
    }[];
    included_bytes: number;
    estimated_tokens: number;
    truncated: boolean;
};
/** A file a rewind leaves alone: you saved it in the editor while a
 * subscription turn ran (`saved_by_you`, never rewound), or you and the agent
 * both edited it (`edited_by_you_and_agent`, rewound only on request). */
/** A file a rewind leaves alone: you saved it in the editor while a
 * subscription turn ran (`saved_by_you`, never rewound), or you and the agent
 * both edited it (`edited_by_you_and_agent`, rewound only on request). */
export type RewindKept = { path: string; reason: "saved_by_you" | "edited_by_you_and_agent"; };

/** Settings › Rules & skills (GET /api/rules): the user's profile merged
 * with the selected project's own files. */
/** Settings › Rules & skills (GET /api/rules): the user's profile merged
 * with the selected project's own files. */
export type RuleItem = {
    /** `profile:<path in the profile>` or `project:<path>`. */
    id: string;
    scope: "profile" | "project";
    /** `profile`, `import:<name>` or `project`. */
    source: string;
    kind: "rules" | "skill" | "command" | "agent" | string;
    name: string;
    path: string;
    description: string;
    enabled: boolean;
    bytes: number;
    hash: string;
    /** A more specific item with the same name used instead of this one. */
    overridden_by: string | null;
};
export type RulesCommit = { commit: string | null; short: string | null; subject: string | null; date: string | null };
export type RulesImport = { name: string; url: string; path: string; added_at?: number; commit: RulesCommit };
export type StarterSkill = { name: string; title: string; summary: string; installed: boolean; path: string };
export type RulesOverview = {
    profile: {
        path: string;
        exists: boolean;
        agents_md: { content: string; hash: string; path: string; };
    };
    workspace: string | null;
    share_with_cli_agents: boolean;
    items: RuleItem[];
    imports: RulesImport[];
    issues: string[];
    starters: StarterSkill[];
    limits: {
        profile_file_bytes: number;
        profile_total_bytes: number;
        total_bytes: number;
        skill_index_entries: number;
        skill_index_bytes: number;
    };
};
/** One agent in GET /api/rules/preview: what it receives, in the same
 * shape as the attached-context inventory. */
/** One agent in GET /api/rules/preview: what it receives, in the same
 * shape as the attached-context inventory. */
export type RulesRunner = {
    id: string;
    label: string;
    mechanism: string;
    delivered: boolean;
    sharing_off: boolean;
    preview: ContextPreview;
    native_files: string[];
    native_skill_folders: string[];
};
export type RulesPreview = { runners: RulesRunner[]; workspace: string };
export type SkillFinding = {
    severity: "error" | "warning" | "info";
    code: string;
    scope: "profile" | "project" | string;
    path: string;
    name: string;
    message: string;
    fix: string;
};
export type SkillCheck = {
    ok: boolean;
    checked: number;
    errors: number;
    warnings: number;
    infos: number;
    findings: SkillFinding[];
    note: string;
};
export type RulesExportTarget = {
    id: "claude" | "codex" | string;
    label: string;
    home: string;
    enabled: boolean;
    links: { link: string; target: string; state: "linked" | "blocked" | "available" | string; }[];
    created: { link: string; target: string; }[];
};
export const api = {
  parallelPlan: () => get<{ plan: ParallelPlan | null }>("/api/parallel"),
  prepareParallel: (goal: string) => post<{ ok: boolean; error?: string; plan?: ParallelPlan }>("/api/parallel/prepare", { goal }),
  parallelWorkerStatus: (worker_id: string, status: string) => post("/api/parallel/worker-status", { worker_id, status }),
  verifyParallel: () => post<{ ok: boolean; conflicts?: { worker: string; detail: string }[] }>("/api/parallel/verify"),
  cleanupParallel: () => post<{ cleaned: number }>("/api/parallel/cleanup"),
  guardianStatus: () => get<GuardianStatus>("/api/guardian"),
  startCompare: (body: StartCompareRequest) => post<CompareRecord>("/api/compare", body),
  compare: (id: string) => get<CompareRecord>(`/api/compare/${enc(id)}`),
  compares: (workspace = "") => get<{ compares: CompareRecord[] }>(withQuery("/api/compares", { workspace: workspace || undefined })),
  keepCompare: (id: string, model: string, acceptUnverified = false) =>
    post<CompareRecord>(`/api/compare/${enc(id)}/keep`, { model, accept_unverified: acceptUnverified }),
  recoverCompare: (id: string) => post<CompareRecord>(`/api/compare/${enc(id)}/recover`),
  discardCompare: (id: string) => post<CompareRecord>(`/api/compare/${enc(id)}/discard`),
  cancelCompare: (id: string) => post<CompareRecord>(`/api/compare/${enc(id)}/cancel`),
  worktreeTask: (id: string) => get<WorktreeTask>(`/api/worktree-tasks/${enc(id)}`),
  /** apply | keep-branch | discard */
  closeWorktreeTask: (id: string, action: "apply" | "keep-branch" | "discard") =>
    post<WorktreeTask>(`/api/worktree-tasks/${enc(id)}/${action}`),
  compareScoreboard: (workspace = "") =>
    get<{ workspace: string; rows: CompareScore[] }>(withQuery("/api/compare/scoreboard", { workspace: workspace || undefined })),
  runGuardian: () => post("/api/guardian/run"),
  health: () => get<Health>("/api/health"),
  onboarding: () => get<{ completed: boolean; suggested_workspace: string }>("/api/onboarding"),
  completeOnboarding: (body: Record<string, unknown>) =>
    post<{ ok: boolean; workspace: string; session_id: string }>("/api/onboarding", body),
  config: () => get<Record<string, unknown>>("/api/config"),
  saveConfig: (values: Record<string, unknown>, api_key = "", api_key_env = "") =>
    put<Record<string, unknown>>("/api/config", { values, api_key, api_key_env }),
  /** Allowance rows; `refresh` re-checks vendor accounts. */
  allowance: (refresh = false) => get<AllowanceResponse>(withQuery("/api/allowance", { refresh: refresh ? 1 : undefined })),
  /** The composer's only source of rows (vendor + local). */
  picker: (refresh = false) => get<PickerResponse>(withQuery("/api/picker", { refresh: refresh ? 1 : undefined })),
  /** Local and cached rows only; does not start provider or network probes. */
  pickerCached: () => get<PickerResponse>("/api/picker?cached=1"),
  /** Per-model outcome history for a project, plus the opt-in suggestion (never applied automatically). */
  modelOutcomes: (workspace: string, current = "") =>
    get<ModelOutcomes>(withQuery("/api/models/outcomes", { workspace, current })),
  accounts: (refresh = false) => get<AccountsResponse>(withQuery("/api/accounts", { refresh: refresh ? 1 : undefined })),
  accountsCached: () => get<AccountsResponse>("/api/accounts?cached=1"),
  connectAccount: (vendor: string) =>
    post<{ ok: boolean; state: "started" | "unsupported" | "already_running" | string; note?: string; hint?: string; lines?: string[] }>(
      `/api/accounts/${enc(vendor)}/connect`,
    ),
  /** Contract extension: buffered login output for a running Connect. */
  loginProgress: async (vendor: string): Promise<LoginProgress> => {
    const raw = await get<{
      running: boolean;
      cancellation_requested?: boolean;
      lines?: (string | { line?: string })[];
      done: LoginProgress["done"];
    }>(`/api/accounts/${enc(vendor)}/login`);
    // The engine sends {vendor, line, url} records; the page shows text lines.
    return {
      running: raw.running,
      cancellation_requested: raw.cancellation_requested === true,
      done: raw.done,
      lines: (raw.lines || []).map((entry) => (typeof entry === "string" ? entry : String(entry.line ?? ""))),
    };
  },
  cancelLogin: (vendor: string) => post<{ ok: boolean }>(`/api/accounts/${enc(vendor)}/cancel-login`),
  disconnectAccount: (vendor: string) =>
    post<{ ok: boolean; ran?: string[]; note?: string }>(`/api/accounts/${enc(vendor)}/disconnect`, { confirm: true }),
  refreshAccount: (vendor: string) => post<VendorStatus>(`/api/accounts/${enc(vendor)}/refresh`),
  /** Antigravity's agent server: install state (poll while `busy`). */
  antigravityInstallStatus: () => get<AgentInstall>("/api/accounts/antigravity/install"),
  /** Starts the download the user confirmed; progress follows in antigravityInstallStatus(). */
  installAntigravity: () => post<AgentInstall & { started: boolean }>("/api/accounts/antigravity/install", { confirm: true }),
  /** Removes the copy ShadowCode installed; the sign-in profile stays. */
  removeAntigravity: () => post<AgentInstall>("/api/accounts/antigravity/uninstall"),
  /** OpenRouter (API key, billed per token). */
  openrouterStatus: () => get<OpenRouterStatus>("/api/openrouter"),
  /** Validates the key with OpenRouter and saves it on this computer; the answer never echoes it back. A rejected key is an error. */
  setOpenrouterKey: async (key: string) => {
    const api_key = key.trim();
    // An empty body removes the key; never let a blank field do that.
    if (!api_key) throw new Error("Paste an OpenRouter API key first.");
    return post<OpenRouterStatus>("/api/openrouter/key", { api_key, prefer_keyring: true });
  },
  removeOpenrouterKey: () => post<OpenRouterStatus>("/api/openrouter/key", { api_key: "" }),
  refreshOpenrouter: () => post<OpenRouterStatus>("/api/openrouter/refresh"),
  /** Your own endpoints: the models one server lists (nothing is saved). */
  endpointModels: (request: EndpointRequest) => post<EndpointModels>("/api/providers/models", request),
  /** Adds models of one server to the picker and saves a typed key. */
  addEndpointModels: (request: EndpointRequest & { models: string[]; vision?: boolean }) =>
    post<{ ok: boolean; models: { default: string; name: string }[] }>("/api/models/endpoints", { ...request, prefer_keyring: true }),
  /** Removes a model added for an endpoint; its saved key stays. */
  removeEndpointModel: (id: string) => post<{ ok: boolean; removed: number }>("/api/models/remove", { id }),
  testModel: (id: string) => post<ModelTest>("/api/models/test", { id }),
  localModels: () => get<LocalCatalog>("/api/local-models"),
  addLocalModel: (path: string) => post<{ ok: boolean; local_engine?: LocalCatalog }>("/api/local-models/add", { path }),
  removeLocalModel: (path: string) => post<{ ok: boolean; deleted_weights: boolean; detail?: string }>("/api/local-models/remove", { path }),
  importOllama: (tag: string) => post<{ ok: boolean; local_engine?: LocalCatalog }>("/api/local-models/import-ollama", { tag }),
  loadLocalModel: (id: string) => post<{ ok: boolean; loaded?: LocalCatalog["loaded"] }>("/api/local-models/load", { id }),
  unloadLocalModel: () => post<{ ok: boolean }>("/api/local-models/unload"),
  about: () => get<AboutInfo>("/api/about"),
  /** `auto`: run the daily check first when it is due and allowed. */
  updates: (auto = false) => get<UpdateStatus>(withQuery("/api/updates", { auto: auto ? 1 : undefined })),
  checkUpdates: () => post<UpdateStatus>("/api/updates/check"),
  dismissUpdate: (version: string) => post<UpdateStatus>("/api/updates/dismiss", { version }),
  /** The built-in download catalog with this computer's recommendation. */
  modelDownloads: () => get<DownloadCatalog>("/api/local-models/downloads"),
  /** Starts, or resumes, one download (refused offline or without space). */
  startModelDownload: (id: string) => post<DownloadCatalog>("/api/local-models/downloads/start", { id }),
  pauseModelDownload: (id: string) => post<DownloadCatalog>("/api/local-models/downloads/pause", { id }),
  /** Stops and deletes the partial file. */
  cancelModelDownload: (id: string) => post<DownloadCatalog>("/api/local-models/downloads/cancel", { id }),
  /** Deletes a downloaded model (unloading it first). */
  deleteModelDownload: (id: string) => post<DownloadCatalog>("/api/local-models/downloads/delete", { id }),
  remoteStatus: () => get<RemoteStatus>("/api/remote"),
  saveRemote: (values: Partial<Pick<RemoteStatus, "enabled" | "address" | "port" | "public_url" | "allow_terminals">>) =>
    put<RemoteStatus>("/api/remote", values),
  pairRemote: (host?: string) => post<RemotePairing>("/api/remote/pair", { host: host || "" }),
  revokeRemote: (id?: string) => post<RemoteStatus>("/api/remote/devices/revoke", id ? { id } : { all: true }),
  saveNtfy: (values: NtfyChange) => put<RemoteStatus>("/api/remote/ntfy", values),
  testNtfy: () => post<{ ok: boolean }>("/api/remote/ntfy/test"),
  codeIntelStatus: () => get<CodeIntelStatus>("/api/code-intel/status"),
  saveCodeIntel: (values: Partial<CodeIntelSettings>) => post<{ ok: boolean; config: CodeIntelSettings }>("/api/code-intel/config", values),
  installLanguageServer: (packageId: string) => post<{ ok: boolean; started: boolean }>("/api/code-intel/install", { package: packageId }),
  removeLanguageServer: (packageId: string) => post<{ ok: boolean; removed: boolean }>("/api/code-intel/uninstall", { package: packageId }),
  stopLanguageServers: () => post<{ ok: boolean; stopped: number }>("/api/code-intel/servers/stop"),
  installEmbeddingModel: (model: string) => post<{ ok: boolean; started: boolean }>("/api/code-intel/embeddings/install", { model }),
  removeEmbeddingModel: (model: string) => post<{ ok: boolean; removed: boolean }>("/api/code-intel/embeddings/remove", { model }),
  reindexCode: () => post<{ ok: boolean; embedding_started: boolean }>("/api/code-intel/reindex"),
  setIndexFocus: (focus: string | null) => post<unknown>("/api/code-intel/index/focus", { focus }),
  clearIndex: () => post<unknown>("/api/code-intel/index/clear"),
  codeSearch: (query: string, maxHits = 14, path = "") =>
    post<CodeSearchResponse>("/api/code-intel/search", { query, path, max_hits: maxHits }),
  scheduledResume: (sessionId: string) =>
    get<{ resume: ScheduledResume | null; scheduler: boolean }>(`/api/sessions/${enc(sessionId)}/scheduled-resume`),
  /** "Resume at <time>": continue the conversation on the same model when the plan limit of `jobId` resets. */
  scheduleResume: (sessionId: string, jobId: string) =>
    post<{ resume: ScheduledResume; scheduler: boolean }>(`/api/sessions/${enc(sessionId)}/scheduled-resume`, { job_id: jobId }),
  cancelResume: (sessionId: string) =>
    del<{ resume: ScheduledResume | null }>(`/api/sessions/${enc(sessionId)}/scheduled-resume`),
  spending: () => get<SpendingStatus>("/api/spending"),
  spendEstimate: (sessionId: string, model: string, draftChars: number) =>
    get<SpendEstimate>(
      withQuery("/api/spending/estimate", { session_id: sessionId, model, draft_chars: Math.max(0, Math.round(draftChars)) }),
    ),
  /** Answer a task's spending limit card. */
  decideSpending: (jobId: string, promptId: string, action: "continue" | "stop") =>
    post<{ action: string; limit?: number | null; text?: string }>(`/api/jobs/${enc(jobId)}/spending`, { prompt_id: promptId, action }),
  setSessionTarget: (sessionId: string, targetId: string) =>
    post<{ ok: boolean }>(`/api/sessions/${enc(sessionId)}/target`, { target_id: targetId }),
  projects: () => get<{ projects: Project[] }>("/api/projects"),
  openProject: (path: string) =>
    post<{ path: string; session_id: string; needs_trust?: boolean; name?: string; permissions?: Record<string, unknown> }>(
      "/api/projects",
      { path },
    ),
  trustProject: (path: string) => post<{ ok: boolean; path: string; session_id: string }>("/api/projects/trust", { path }),
  sessions: (q = "") => get<{ sessions: Session[] }>(withQuery("/api/sessions", { q: q || undefined })),
  renameSession: (id: string, title: string) => patch<{ ok: boolean }>(`/api/sessions/${id}`, { workspace: "", title }),
  deleteSession: (id: string) => del<{ ok: boolean }>(`/api/sessions/${id}`),
  doctor: () => get<DoctorReport>("/api/doctor"),
  sandboxStatus: () => get<SandboxStatus>("/api/sandbox/status"),
  goals: () => get<{ goals: Goal[] }>("/api/goals"),
  createGoal: (instruction: string, run: boolean, session_id?: string) =>
    post<Goal>("/api/goals", { instruction, run, session_id: session_id || null }),
  runGoal: (id: string, session_id?: string) => post<Goal>(`/api/goals/${id}/run`, { session_id: session_id || null }),
  abandonGoal: (id: string) => post<Goal>(`/api/goals/${id}/abandon`),
  pauseGoal: (id: string) => post<Goal>(`/api/goals/${id}/pause`),
  deleteGoal: (id: string) => del<{ ok: boolean }>(`/api/goals/${id}`),
  setMilestone: (goalId: string, milestoneId: string, status: string) =>
    post<Goal>(`/api/goals/${goalId}/milestones/${milestoneId}`, { status, detail: "" }),
  background: () => get<{ tasks: BackgroundTask[] }>("/api/background"),
  backgroundTask: (id: string) => get<BackgroundTask>(`/api/background/${id}`),
  startBackground: (name: string, command: string) => post<BackgroundTask>("/api/background", { name, command }),
  stopBackground: (id: string) => post<BackgroundTask>(`/api/background/${id}/stop`),
  /** Dev servers of this project (docs/PREVIEW.md). */
  previewServers: () => get<{ workspace: string; servers: PreviewServer[] }>("/api/preview/servers"),
  /** A loopback proxy for `url` that the preview frame loads; `app_origin` is this window's origin (the only one the picker talks to). */
  openPreview: (url: string, app_origin: string) => post<PreviewOpened>("/api/preview/open", { url, app_origin }),
  hooks: () => get<HookCatalog>("/api/hooks"),
  activateHook: (workspace: string, path: string, hash: string, enabled: boolean) =>
    post<HookCatalog>("/api/hooks/activation", { workspace, path, hash, enabled }),
  mcpServers: () => get<NativeMcpCatalog>("/api/mcp/servers"),
  registerMcp: (definition: Record<string, unknown>, hash = "") => post<NativeMcpCatalog>("/api/mcp/servers", { definition, hash }),
  activateMcp: (workspace: string, server: string, hash: string, enabled: boolean) =>
    post<NativeMcpCatalog>("/api/mcp/activation", { workspace, server, hash, enabled }),
  removeMcp: (server: string, hash: string) => post<NativeMcpCatalog>("/api/mcp/servers/delete", { server, hash }),
  worktrees: () => get<{ workspace: string; worktrees: ManagedWorktree[] }>("/api/worktrees"),
  createWorktree: (workspace: string, reference: string) => post<ManagedWorktree>("/api/worktrees", { workspace, reference }),
  inspectWorktree: (workspace: string, id: string) => post<WorktreeInspection>("/api/worktrees/inspect", { workspace, id }),
  reviewWorktreeRepair: (workspace: string, id: string) => post<WorktreeRepairReview>("/api/worktrees/review-repair", { workspace, id }),
  repairWorktree: (workspace: string, id: string, hash: string) => post<ManagedWorktree>("/api/worktrees/repair", { workspace, id, hash }),
  reviewWorktreeCopy: (workspace: string) => post<WorktreeCopyReview>("/api/worktrees/review-changes", { workspace }),
  copyWorktreeChanges: (workspace: string, hash: string) => post<ManagedWorktree>("/api/worktrees/copy-changes", { workspace, hash }),
  reviewWorktreeReturn: (workspace: string, id: string) => post<WorktreeReturnReview>("/api/worktrees/review-return", { workspace, id }),
  returnWorktreeChanges: (workspace: string, id: string, hash: string) =>
    post<ManagedWorktree>("/api/worktrees/return", { workspace, id, hash }),
  worktreeRecovery: (workspace: string, id: string) => post<WorktreeRecovery>("/api/worktrees/recovery", { workspace, id }),
  restoreWorktree: (workspace: string, id: string, hash: string) => post<ManagedWorktree>("/api/worktrees/restore", { workspace, id, hash }),
  removeWorktree: (workspace: string, id: string, hash: string) => post<ManagedWorktree>("/api/worktrees/remove", { workspace, id, hash }),
  plugins: () => get<NativePluginCatalog>("/api/plugins"),
  previewPlugin: (source: { name: string } | { bundle: unknown }) => post<PluginPreview>("/api/plugins/preview", source),
  installNativePlugin: (workspace: string, preview: PluginPreview) =>
    post<PluginChange>("/api/plugins/install", { workspace, bundle: preview.bundle, hash: preview.hash }),
  removeNativePlugin: (workspace: string, name: string, hash: string) =>
    post<PluginChange>("/api/plugins/remove", { workspace, name, hash }),
  taskCheckpoint: (taskId: string) =>
    get<{
      rewindable: boolean;
      checkpoint: {
        changes: number;
        paths: string[];
        rewind_paths?: string[];
        kept?: RewindKept[];
        unreported?: string[];
      } | null;
    }>(`/api/checkpoints/tasks/${taskId}`),
  forkSession: (id: string, eventId: number, title?: string, before = false) =>
    post<{ fork: { id: string; title: string }; original: { id: string }; original_intact: boolean; forked_from_event: number }>(
      `/api/sessions/${id}/fork`,
      { event_id: eventId, title: title || "", ...(before ? { before: true } : {}) },
    ),
  /** Rewind a finished task's files. `undo_id` undoes the rewind. */
  rewindTask: (taskId: string, includeUserEdits = false) =>
    post<{ ok: boolean; restored: string[]; undo_id?: string | null }>(
      `/api/checkpoints/tasks/${taskId}/restore`,
      includeUserEdits ? { include_user_edits: true } : {},
    ),
  undoRewind: (undoId: string) =>
    post<{ ok: boolean; restored: string[]; task_id: string }>(`/api/checkpoints/rewinds/${enc(undoId)}/undo`),
  historyPage: (id: string, before: number) => get<HistoryPage>(`/api/sessions/${id}/events?view=window&before=${before}`),
  session: (id: string) => get<SessionDetail>(`/api/sessions/${id}?view=window`),
  activateSession: (id: string) => post<SessionDetail>(`/api/sessions/${id}/activate?view=window`),
  currentJob: (id: string) =>
    get<{ job: Job | null }>(withQuery("/api/jobs/current", { session_id: id, include_finished: true })),
  jobs: () => get<{ jobs: Job[] }>("/api/jobs?view=summary&limit=100"),
  createSession: (workspace: string, title = "") => post<{ id: string; workspace: string }>("/api/sessions", { workspace, title }),
  files: (path = ".") =>
    get<{ entries: FileEntry[]; workspace: string; path: string; parent: string }>(withQuery("/api/workspace/files", { path })),
  file: (path: string, full = false) =>
    get<{ content: string; path: string; hash: string; bytes: number; truncated: boolean }>(
      withQuery("/api/workspace/file", { path, full: full ? true : undefined }),
    ),
  fileRevision: (path: string) =>
    get<{ path: string; hash: string; bytes: number }>(withQuery("/api/workspace/file", { path, head: true })),
  saveFile: (path: string, content: string, expectedHash: string) =>
    put<{ path: string; hash: string; bytes: number; during_turn?: boolean }>(
      withQuery("/api/workspace/file", { path }),
      { content, expected_hash: expectedHash },
    ),
  editorDrafts: (workspace: string) =>
    get<{ workspace: string; drafts: EditorRecoveryDraft[] }>(withQuery("/api/workspace/editor-drafts", { workspace })),
  saveEditorDraft: (workspace: string, path: string, base: string, draft: string, baseHash: string, expectedRevision: string) =>
    put<EditorRecoveryDraft>(withQuery("/api/workspace/editor-draft", { path }), {
      workspace,
      base,
      draft,
      base_hash: baseHash,
      expected_revision: expectedRevision,
    }),
  deleteEditorDraft: (workspace: string, path: string, expectedRevision: string) =>
    del<{ removed: boolean }>(withQuery("/api/workspace/editor-draft", { path }), { workspace, expected_revision: expectedRevision }),
  git: () =>
    get<{
      status: string;
      log: string;
      diff: string;
      porcelain?: string;
      truncated?: boolean;
      files?: { path: string; label: string }[];
      repo?: boolean;
    }>("/api/workspace/git"),
  gitDiff: (path = "") =>
    get<{
      diff: string;
      staged: string;
      hunks: DiffHunk[];
      staged_hunks: DiffHunk[];
      untracked: boolean;
      binary: boolean;
      truncated: boolean;
    }>(withQuery("/api/workspace/diff", { path })),
  gitAdd: (paths: string[]) => post<{ ok: boolean }>("/api/workspace/git/add", { message: "", paths }),
  gitCommit: (message: string, options: CommitOptions = {}) => post<CommitResult>("/api/workspace/git/commit", { message, ...options }),
  gitUnstage: (paths: string[]) => post<{ ok: boolean }>("/api/workspace/git/unstage", { paths }),
  /** `tracked`: the file is already in the repository, so it stays there and only its change left the commit. */
  gitIgnore: (path: string) => post<{ ok: boolean; path: string; tracked: boolean }>("/api/workspace/git/ignore", { path }),
  gitHooks: () => get<GitHooksState>("/api/workspace/git/hooks"),
  setGitHooks: (run: boolean | null, fingerprint?: string) =>
    post<GitHooksState>("/api/workspace/git/hooks", { run, ...(fingerprint ? { fingerprint } : {}) }),
  /** Where saved API keys live (never their values). */
  secretStorage: () => get<SecretStorage>("/api/secrets"),
  moveSecret: (name: string, to: "keyring" | "file") => post<SecretStorage>("/api/secrets/move", { name, to }),
  hunkAction: (path: string, hunk: DiffHunk, action: "accept" | "reject") =>
    post<{ ok: boolean; action: string; path: string }>("/api/workspace/diff/hunk", { path, hunk, action }),
  exec: (command: string, timeout = 60) => post<ExecResult>("/api/workspace/exec", { command, timeout }),
  status: () =>
    get<{
      workspace: string;
      model: { default: string; provider: string; endpoint?: string; name?: string; api_key_env?: string; context_limit?: number };
      permissions: { level: string; network?: boolean; mode?: string };
      onboarding?: { completed: boolean };
      routing?: Record<string, string | boolean>;
      trusted?: boolean;
    }>("/api/workspace/status"),
  /** Starts (or queues) a task. A cloud route that needs the user's consent answers `needs_consent` (HTTP 409 or an IPC value); nothing is created until the request is repeated with `handoff_consent: true`. */
  startJob: async (body: StartJobRequest): Promise<{ job: Job } | { consent: ConsentRequest }> => {
    try {
      const value = await post<Job | ConsentRequest>("/api/jobs", {
        purpose: "coder",
        ...body,
        images: body.images?.length ? body.images : undefined,
      });
      const consent = consentFrom(value);
      return consent ? { consent } : { job: value as Job };
    } catch (error) {
      const consent = error instanceof ApiError ? consentFrom(error.body) : null;
      if (consent) return { consent };
      throw error;
    }
  },
  startTestJob: (body: CheckJobRequest) => post<Job>("/api/jobs/test", body),
  job: (id: string) => get<Job>(`/api/jobs/${id}`),
  jobVerification: readJobVerification,
  cancelJob: (id: string, only_if_queued = false) => post<Job>(`/api/jobs/${id}/cancel`, { only_if_queued }),
  pauseJob: (id: string) => post<Job>(`/api/jobs/${id}/pause`),
  resumeJob: (id: string) => post<Job>(`/api/jobs/${id}/resume`),
  steerJob: (id: string, instruction: string, path?: string) =>
    post<Job>(`/api/jobs/${id}/steer`, { instruction, ...(path ? { path } : {}) }),
  rewindJob: (id: string) => post<{ ok: boolean; restored: string[]; note?: string }>(`/api/jobs/${id}/rewind`),
  /** Pending approvals (for one conversation, or all) and project jobs in one read, plus the broadcast types after which to read it again. */
  feed: (sessionId?: string) =>
    get<{ approvals: Approval[]; jobs: Job[]; events?: string[]; waiting?: string[] }>(
      withQuery("/api/feed", { limit: 100, session_id: sessionId || undefined }),
    ),
  /** Added/removed line counts for many files at once; `null` for binary or unknown files. */
  diffStats: (paths: string[]) =>
    post<{ stats: Record<string, { add: number; del: number } | null> }>("/api/workspace/diffstat", { paths }),
  approvals: (sessionId?: string) =>
    get<{ approvals: Approval[] }>(withQuery("/api/approvals", { session_id: sessionId || undefined })),
  decide: (id: string, decision: "approve" | "deny", sessionId?: string, options: { scope?: "once" | "task" | "project"; note?: string } = {}) =>
    post<Approval>(`/api/approvals/${id}`, {
      decision,
      session_id: sessionId,
      ...(options.scope ? { scope: options.scope } : {}),
      ...(options.note ? { note: options.note } : {}),
    }),
  worktreeSetup: () => get<{ workspace: string; setup: WorktreeSetup; suggested: WorktreeSetup }>("/api/worktree-tasks/setup"),
  saveWorktreeSetup: (setup: WorktreeSetup) => post<{ workspace: string; setup: WorktreeSetup }>("/api/worktree-tasks/setup", { setup }),
  /** The project's "Always allow in this project" commands. */
  alwaysAllowed: (workspace?: string) =>
    get<{ workspace: string; commands: AlwaysAllowed[] }>(withQuery("/api/approvals/always", { workspace: workspace || undefined })),
  removeAlwaysAllowed: (command: string, workspace?: string) =>
    del<{ workspace: string; commands: AlwaysAllowed[] }>("/api/approvals/always", { command, ...(workspace ? { workspace } : {}) }),
  /** Files and folders for the composer's @ menu, best matches first. */
  mentions: (query: string, limit = 12) =>
    get<{ items: { path: string; kind: "file" | "dir" }[]; truncated: boolean }>(withQuery("/api/workspace/mentions", { q: query, limit })),
  /** Exact byte-bounded ShadowCode @-mention attachment preview. */
  contextPreview: (mentions: { path: string; kind: "file" | "dir" }[]) => post<ContextPreview>("/api/workspace/context-preview", { mentions }),
  /** The files one task changed (per-task review). */
  review: (taskId: string) =>
    get<{ task_id: string; session_id: string; workspace: string; busy: boolean; files: ReviewFile[] }>(`/api/review/tasks/${enc(taskId)}`),
  reviewFile: (taskId: string, path: string) =>
    get<ReviewFileDetail>(withQuery(`/api/review/tasks/${enc(taskId)}/file`, { path })),
  /** The file's change in plain words, from a model (only on request). */
  explainChange: (taskId: string, path: string) =>
    post<{ ok: boolean; path: string; text?: string; model?: string; error?: string }>(`/api/review/tasks/${enc(taskId)}/explain`, { path }),
  /** Put one hunk (or, without `hunk`, the whole file) back as it was before the task; answers the file's review after the change. */
  reviewUndo: (taskId: string, path: string, hunk?: string) =>
    post<ReviewFileDetail>(`/api/review/tasks/${enc(taskId)}/undo`, { path, hunk: hunk || "" }),
  instructions: () =>
    get<{ content: string; exists: boolean; path: string; workspace: string; hash: string }>("/api/workspace/instructions"),
  saveInstructions: (content: string, ...guard: [] | [expectedHash: string, expectedWorkspace: string]) =>
    put<{ ok: boolean; hash: string; workspace: string }>("/api/workspace/instructions", {
      content,
      expected_hash: guard[0],
      workspace: guard[1],
    }),
  skills: () => get<{ skills: ProjectSkill[]; issues?: string[] }>("/api/workspace/skills"),
  rules: () => get<RulesOverview>("/api/rules"),
  saveProfileRules: (content: string, expectedHash: string) =>
    put<{ ok: boolean; hash: string }>("/api/rules/profile", { content, expected_hash: expectedHash }),
  setRuleEnabled: (id: string, enabled: boolean, workspace?: string | null) =>
    post<{ ok: boolean }>("/api/rules/items", { id, enabled, workspace: workspace || undefined }),
  setRulesSharing: (enabled: boolean) => post<{ ok: boolean }>("/api/rules/sharing", { enabled }),
  rulesPreview: () => get<RulesPreview>("/api/rules/preview"),
  skillCheck: () => get<SkillCheck>("/api/rules/check"),
  importRules: (url: string) => post<{ name: string; url: string; commit: RulesCommit }>("/api/rules/imports", { url }),
  updateRulesImport: (name: string) =>
    post<{ name: string; changed: boolean; commit: RulesCommit }>(`/api/rules/imports/${enc(name)}/update`),
  removeRulesImport: (name: string) => del<{ ok: boolean }>(`/api/rules/imports/${enc(name)}`, {}),
  rulesExport: () => get<{ targets: RulesExportTarget[] }>("/api/rules/export"),
  setRulesExport: (target: string, enabled: boolean) =>
    (enabled ? post : del)<{
      created?: { link: string }[];
      skipped?: { link: string; reason: string }[];
      removed?: string[];
      kept?: { link: string; reason: string }[];
    }>(`/api/rules/export/${enc(target)}`, {}),
  installStarters: (names: string[]) => post<{ installed: string[]; skipped: string[] }>("/api/rules/starters", { names }),
  saveSkill: (name: string, content: string, expectedHash?: string) =>
    put<{ ok: boolean }>("/api/workspace/skills", { name, content, expected_hash: expectedHash }),
  attach: (filename: string, text: string, botSession?: string) =>
    post<{ path: string; kind?: string; excerpt?: string }>("/api/workspace/attach", {
      filename,
      text,
      ...(botSession ? { session_id: botSession } : {}),
    }),
  attachImage: (filename: string, data_base64: string, botSession?: string) =>
    post<{ path: string; mime: string; bytes: number; kind: string }>("/api/workspace/attach-image", {
      filename,
      data_base64,
      ...(botSession ? { session_id: botSession } : {}),
    }),
  branchSession: (sessionId: string, title = "") =>
    post<{ id: string; parent_id: string }>(`/api/sessions/${sessionId}/branch`, { workspace: "", title }),
  agents: () => get<{ agents: AgentInfo[]; issues: string[] }>("/api/agents"),
  /** The project's roles, resolved for a conversation. */
  roles: (workspace = "", sessionId = "", model = "") =>
    get<RolesView>(
      withQuery("/api/roles", { workspace: workspace || undefined, session_id: sessionId || undefined, model: model || undefined }),
    ),
  saveRoles: (change: RolesChange) => post<RolesView>("/api/roles", change),
  commands: () =>
    get<{ commands: { name: string; description: string; arg_spec: string; alias: string; source: string }[] }>("/api/commands"),
  runCommand: (name: string, args = "", sessionId?: string, options: { model?: string; purpose?: string; queue?: boolean } = {}) =>
    post<CommandResult>("/api/commands/run", { name, args, session_id: sessionId, ...options }),
};

export type CommandResult = {
    handled: boolean;
    text: string;
    kind: "text" | "card" | "list" | "diff" | "approval" | "error" | "overlay" | "quit";
    icon: string;
    headline: string;
    body: string;
    items: { label: string; value: string; }[];
    diff: string;
    path: string;
    approval_action: string;
    approval_reason: string;
    overlay: string;
    quit: boolean;
    passthrough: boolean;
    metadata: Record<string, unknown>;
};

export type PluginFile = {
    path: string;
    kind: string;
    hash: string;
    content?: string;
    status?: "unchanged" | "modified" | "missing" | "unreadable";
    error?: string | null;
};
export type PluginEntry = {
    name: string;
    version: string;
    description: string;
    hash: string;
    state?: "prepared" | "installed" | "removing";
    files: PluginFile[];
};
export type NativePluginCatalog = {
    format: "native-plugins-v1";
    workspace: string;
    trusted: boolean;
    read_only: boolean;
    installed: PluginEntry[];
    available: PluginEntry[];
    issues: string[];
    legacy: string[];
};
export type PluginPreview = { bundle: { name: string; version: string; description: string }; hash: string; files: PluginFile[] };
export type PluginChange = { catalog: NativePluginCatalog; result: { name: string; retained?: { path: string; reason: string }[] } };
