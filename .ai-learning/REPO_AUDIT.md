# Repository audit: ShadowCode 2.3.1 (recovered source)

Date: 2026-12-15. Commit audited: `fbc9ed2` (tag `v2.3.1`, branch `main`, 781
commits, history 2026-09-19 → 2026-10-31 plus the recovered snapshot). No git
remote. Purpose: decide which parts can be reused by the new ShadowCode
multi-agent harness. Facts below come from reading the source and running
the tools named; nothing here was changed in the code.

Line counts are `wc -l` of Rust sources (comments and tests included).

## 1. What is in the repository

| Path | What | Size |
| --- | --- | --- |
| `native/core` | crate `shadowcode-core`: the whole engine, CLI, TUI, ACP server, MCP gateway | 140,599 lines, 118 top-level modules; 694 unit-test fns in `src`, 844 test fns in 86 files under `tests/` |
| `src-tauri` | crate `shadowcode-desktop`: Tauri 2 shell, builds the `shadowcode` executable (window **and** CLI entry point) | 2,128 lines |
| `ui/` | React + Vite window (142 components, ~76k lines TS/TSX), Vitest + Playwright with a fake engine (`ui/e2e/fakeBackend.ts`, 5,237 lines) | |
| `docs/` | 52 documents incl. `API_CONTRACT.md` (route index checked by `tests/api_contract.rs`) | |
| `scripts/` | 89 build/release/install/qualification scripts (AppImage, deb, Flatpak, Windows, `build-macos-app.sh`, `build-llama.cpp.sh`) | |
| `packaging/`, `release/`, `tools/`, `licenses/`, `vendor/glib-0.18.5` | Linux/Windows/macOS packaging, release trust policy, llama.cpp pin, third-party notices, a patched glib for GTK | |

Workspace: `Cargo.toml` members `native/core`, `src-tauri`; `rust-version =
1.95`, edition 2021, release profile thin LTO, `codegen-units = 1`, strip.
`.cargo/config.toml` forces `GGML_NATIVE=OFF`, `GGML_AVX/AVX2/FMA/F16C=ON` for
every build (x86-64 flags for whisper.cpp; see Known issues).

### Engine module map (largest areas)

| Area | Files | Lines |
| --- | --- | --- |
| `cli_agent/` vendor adapters | 17 | 12,426 |
| `service/` `/api/...` router | 39 | 10,645 |
| `approvals/` | 4 + `approvals.rs` | 9,110 |
| `engine/` jobs, queue, goals, roles, spending | 9 + `engine.rs` | 6,322 (+3,607) |
| `cli/` CLI + TUI | 9 | 5,381 |
| `rulebook/` rules/skills for every agent | 7 | 4,425 |
| `worktrees/` | 4 + `worktrees.rs` | 4,308 |
| `sandbox/` | 5 + `sandbox.rs` | 3,966 |
| `store/` SQLite | 8 + `store.rs` | 3,678 (+2,308) |
| `remote/` phone/browser access | 6 | 3,674 |
| `mcp/` | 8 + `mcp.rs` | 3,351 |
| `local_engine.rs` + `local_runtime.rs` + `gguf.rs` + `local_downloads.rs` + `ollama_store.rs` + `local_templates.rs` | | ~7,000 |

## 2. Reuse assessment by concern

Coupling column = other engine modules each file imports (from `use crate::…`).
"Leaf" means no engine dependencies, so it can be lifted into another crate
almost unchanged.

### 2.1 Process supervision and subprocess safety — **reuse**

- `process.rs` (775): `ProcessSpec` (program, args, cwd, timeout, output
  limit, explicit env, optional sandbox child setup), bounded output capture,
  `ProcessMonitor`/`LiveOutput`, background runs. Kills whole process trees:
  Linux via `/proc`, macOS via `proc_listchildpids`.
- `die_with_parent` (process.rs:163–230): Linux `PR_SET_PDEATHSIG(SIGKILL)`;
  **macOS: a forked kqueue `EVFILT_PROC NOTE_EXIT` watcher** that kills the
  child if ShadowCode dies first, allocation-free between fork and exec.
  Directly reusable for supervising agent processes and llama-server.
- `cli_agent/runner.rs` (1,704): vendor process ownership (own process group,
  `kill_on_drop`, SIGTERM→SIGKILL, provider API-key variables stripped from
  the environment, stall timeout 900 s). Heavily coupled (approvals, store,
  subagents, roles, worktree_tasks, supply_chain…): **reference, not lift.**
- `cli_agent/lines.rs` (167, leaf): bounded line framing that survives
  cancelled reads. **Lift as-is.**
- `lifecycle.rs` (135): signal handling (SIGTERM/SIGINT/SIGHUP respecting
  nohup). Its parent poll (50 ms) only arms inside an AppImage; on macOS
  `extraction_parent()` returns `None`, so it never polls there.
- `control.rs` + `control/*` (2,384): private engine socket, mode 600,
  peer-UID check, one engine per profile (`native.lock`), stale socket
  cleanup, attached "views", connection-owned jobs. macOS path:
  `/tmp/shadowcode-<uid>/<32 hex>.sock`. Coupled to `service`; reusable as a
  pattern and as code if the new engine keeps a `Service`-style router.

### 2.2 Approvals and permissions — **reuse (strongest part of the codebase)**

- `approvals/shell.rs` (1,282, **leaf**): tree-sitter-bash parse of a shell
  command into simple commands (pipelines, lists, subshells, `$(…)`, `<(…)`,
  heredocs, redirects); fails closed. Lift as-is.
- `approvals/assess.rs` (6,522): plain-words explanation, risk tag and
  "can Rewind undo it" per command, deterministic (never a model).
  Depends on `paths permissions redaction tools` only.
- `approvals/preview.rs` (494): the diff of a file change or the full
  command + folder, computed without touching the project.
- `approvals/always.rs` (121): per-project "always allow" for exact,
  low-risk normalized commands, stored in the DB, never in the repo.
- `approvals.rs` (691): pending prompts, once / for-this-task grants,
  deny-with-note, expiry warnings.
- `permissions.rs` (294): two user modes (`ask`, `allow_edits`) over
  `read_only`/`workspace`/`elevated`; privileged commands (`sudo`, `su`,
  `pkexec`, `doas`, `run0`) denied unless allowed and then still asked;
  destructive git asks/denies.
- Vendor approvals: Codex app-server, Claude `--permission-prompts host`,
  ACP `session/request_permission` all reach the same approval records.

### 2.3 Checkpoints, review and rewind — **reuse (Store-coupled)**

- `checkpoint.rs` (253) + `checkpoint/capture.rs` (1,191): per-tool file
  checkpoints; whole-project checkpoints for shell commands and vendor turns
  as a commit built in a **temporary index** under
  `refs/shadowcode/checkpoints/<session>/<n>` (user index/working tree never
  touched); non-git folders copied within limits; small git-ignored files
  (`.env`, local SQLite) saved so Rewind restores them.
- `checkpoint/turn_edits.rs` (165): keeps the user's own editor saves out of
  a vendor turn's rewind.
- `review.rs` (703): per-task review by file and hunk, undo hunk/file,
  rewind and **undo of a rewind** (`rewind_record`, `undo_rewind`).
- `git_guard.rs` (791): disables repository-defined git filter drivers for
  ShadowCode's own git calls (a sandboxed command could otherwise plant a
  `clean`/`smudge` program that ShadowCode would run unsandboxed).
- Coupling: `store`, `workspace`, `hash`, `textdiff`. Reusable if the
  persistence layer (`store`) comes along or is adapted.

### 2.4 Secret redaction and secret checks — **reuse**

- `redaction.rs` (675, **leaf**): redaction before file contents/tool output
  enter model context or storage; `redact_text`, `redact_value`,
  `is_secret_path`, `secret_file_refusal`. Lift as-is. Known noise: its
  high-entropy rule masks macOS `/var/folders/<random>/T/…` paths
  (documented in `docs/MACOS_PORT_ESTIMATE.md`).
- `secret_scan.rs` (1,911; depends on `git_guard`): high-confidence scan of
  staged changes before commit and of unpushed commits before push; masked
  previews; `shadowcode:allow-secret` and `.shadowcode/secret-scan-ignore`.
- `supply_chain.rs` (1,546): looks new dependencies up before install.

### 2.5 Keyring — **reuse with changes**

- `keyring.rs` (762): macOS = login Keychain generic passwords through
  `security-framework` (service `ShadowCode`, account `<profile>/<name>`);
  Linux = Secret Service over D-Bus (`zbus`). **Default storage is
  `secrets.env` (mode 600, plaintext)**; a key moves to the keyring only when
  the user asks, tracked in `config/keyring.json`. The move writes and reads
  back before deleting the old copy. Backups with secrets write keyring keys
  into the backup's `secrets.env`.
- For a Mac-first product: make the Keychain the default and only store on
  macOS; legacy-keychain ACLs are tied to the calling binary's signature, so
  the binary that reads keys must be stably signed (an unsigned/ad-hoc or
  re-signed binary triggers Keychain prompts or fails).

### 2.6 ACP and MCP clients — **reuse**

- `cli_agent/acp.rs` (2,125): ACP (JSON-RPC 2.0 over stdio) client adapter,
  used for Cursor (`cursor-agent acp`), Grok (`grok agent stdio`) and
  Antigravity (`agy_acp_server.par`): `initialize`, `authenticate`,
  `session/new|load|prompt|cancel`, `session/update` streaming,
  `session/request_permission`, model config options, image capability.
  Depends only on `redaction`, `workspace` and the `CliAdapter` trait.
- `cli_agent/acp_probe.rs` (554): read-only handshake probe (auth methods,
  capabilities, models) with no prompt sent.
- `acp_server/` (2,414): ShadowCode **as** an ACP agent for Zed/JetBrains
  (`shadowcode acp`), event → `session/update` translator.
- `mcp.rs` (454) + `mcp/*` (3,351): MCP client over stdio and streamable
  HTTP (`rmcp = 3.4.0`), inert discovery, per-project content-hash-bound
  activation, per-call approval, MCP gateway server (`shadowcode mcp serve`),
  forwarding enabled servers to vendor CLIs (`mcp/vendor.rs`).

### 2.7 Vendor adapters — **reuse**

- `trait CliAdapter` (`cli_agent/mod.rs:446`): pure line state machine:
  `command()`, `on_start()` handshake, `ready()`, `prompt(text, images)`,
  `on_line()` → events. Process handling is separate (`runner.rs`), so
  adapters are testable from recorded transcripts
  (`tests/fixtures/vendors/*.jsonl`: claude 2.1.284, codex 0.158.0, cursor
  2026.09.26, grok 1.0.41).
- Adapters: `codex.rs` (1,124; app-server JSON-RPC + `exec` fallback),
  `claude.rs` (542; stream-json with host permission prompts), `acp.rs`
  (above), `antigravity_server.rs` (600; pinned download, private profile).
- `catalog.rs` (1,582) + `*_probe.rs`: availability (Ready / Sign in / Setup
  required / Unavailable), models and usage from official interfaces only;
  5-minute cache with backoff; offline mode starts no probe.
- `auth.rs` (839): runs the vendor's own login/logout as supervised
  children; never opens credential files. `doctor.rs` checks file presence
  only.
- `usage.rs` (613): usage snapshots exactly as reported (windows, pools,
  resets); unknown stays unknown. `handoff.rs` (387): bounded handoff and
  consent before local content goes to a cloud route.
- Adding a new ACP-speaking agent is mostly a new `Vendor` variant plus its
  command line; agents that do not speak ACP/app-server/stream-json need a
  new adapter.

### 2.8 llama.cpp management — **reuse**

- `local_runtime.rs` (1,497): one managed `llama-server` on `127.0.0.1`, free
  port, fresh 32-byte bearer key passed in the environment (never argv),
  `--no-webui --jinja --parallel 1`, `--mmproj` when paired, own process
  group, die-with-parent, 16 KB stderr ring, cancellable load with 90 s
  `/health` wait, one GPU→CPU retry, leases (no unload while a task uses
  it), SIGTERM then SIGKILL after 5 s.
- `local_engine.rs` (2,301): runtime resolution order (config, bundle next
  to the executable if newer by `COMMIT built=`, user install, bundle,
  `SHADOWCODE_LLAMA_SERVER`; never `PATH`), `--version` verification,
  `--list-devices` parsing (recognises `MTL*` → Metal), `hw.memsize` on
  macOS, context planning (halve from min(trained, 16,384) down to 4,096
  until it fits).
- `gguf.rs` (771, **leaf**): GGUF header reader (architecture, context, chat
  template, KV geometry; never the weights). Lift as-is.
- `local_templates.rs` (307): narrow tool-template compatibility profiles.
- Build: `scripts/build-llama.cpp.sh` already has a macOS path
  (`-DGGML_METAL=ON`, `default.metallib` compiled at build time,
  `@loader_path` linking, CPU variants). Pin: llama.cpp `18f9f7bef960…`
  (`tools/llama.cpp.pin`, built 2026-09-23). Apple-silicon builds were never
  tested upstream (the 2.2.0 Mac work ran on an Intel iMac).

### 2.9 Model catalog and downloads — **reuse**

- `local_downloads.rs` (918 + 923 tests): pinned catalog (Hugging Face repo,
  commit, file, size, SHA-256, SPDX license): Granite 4.2 3B, Gemma 4 E4B,
  Gemma 4 12B, gpt-oss 20B, Qwen3.6 35B-A3B (all Apache-2.0). Download only on
  request, free-space check, pause/resume across restarts, verified before
  the final name appears, offline refusal.
- `recommend()`: GPU fit if `vram - margin >= model memory`, else CPU, else
  tight. On Apple silicon "VRAM" is the Metal working set carved from the
  same unified memory, so the margins need a unified-memory rule (not yet
  measured on arm64).
- `ollama_store.rs` (330): read-only import of Ollama blobs by reference
  (manifests, projectors), no daemon, never writes the store.
- `openrouter.rs` (608), `endpoints.rs` (336), `models.rs` (1,528 streaming
  transports for OpenAI-compatible chat completions and Ollama),
  `model_registry.rs`, `routing.rs`, `spending.rs` (694: per-task and
  per-day limits for paid APIs; subscriptions and local never limited).

### 2.10 SQLite and persistence — **reuse with care**

- `store.rs` (2,308) + `store/*` (1,370): one bundled SQLite (`rusqlite
  0.40.2`), WAL, one connection lock, blocking work on tokio's blocking pool.
  `SCHEMA_VERSION = 28`; older databases are backed up
  (`shadow-agent.pre-native-<id>.sqlite`, SQLite backup API) then migrated
  forward in one transaction; newer databases are refused from the file
  header. `tests/upgrade_fixtures.rs` opens profiles from 0.28.0 … 1.0.0.
- Tables: `sessions, session_meta, events, tasks, job_messages, desktop_jobs,
  queued_tasks, files, file_changes, refs, projects, models, model_outcomes,
  usage_snapshots, goals, goal_runs, milestones, automations,
  automation_runs, background_processes, editor_drafts, pins, task_notes,
  native_meta, meta, symbols, chunks, vectors`.
- Events: durable rows with increasing ids; a 1024-entry broadcast channel is
  only a wake-up; clients read by cursor, so nothing is lost or duplicated.
  This event model fits a multi-agent room transcript well.
- `data.rs` (1,758): backup, restore, repair, reset (scheduled when an engine
  is running). `sqlite.rs` + `sqlite/vfs.rs`: bounded read-only inspection of
  project databases.
- The schema is coding-task shaped (sessions/tasks/jobs per workspace); a
  rooms/agents/memory model would need new tables, but the store mechanics
  (migrations, WAL, backup, cursor events) are reusable.

### 2.11 Worktrees — **reuse**

- `worktrees.rs` (952) + `worktrees/*` (3,356): managed git worktrees; the
  source checkout is never reset or stashed; dirty snapshot copy;
  journaled, crash-safe cleanup (macOS `F_GETPATH`, `renameatx_np`);
  cooperative locks; repair of missing git connection files only.
- `worktree_tasks.rs` (1,915) + `setup.rs` (633): a conversation per
  worktree, Apply (with `git apply --check`), Keep as branch, Discard;
  copied files (`.env`), setup/teardown commands, per-task `PORT`.
- `compare.rs` (2,159): one task on 2–3 models in parallel worktrees.
- `parallel.rs` (419): up to four prepared worktrees.

### 2.12 Other parts worth knowing about

| Module | Verdict |
| --- | --- |
| `sandbox/seatbelt.rs` (315) | macOS shell isolation via `/usr/bin/sandbox-exec` mirroring the bubblewrap profile (reads only system/dev/project/toolchain folders, empty HOME, network off/on/allow-list proxy). Reuse; `sandbox-exec` is deprecated by Apple but functional. Linux-only: `netns.rs`, `lsm.rs` (Landlock); Windows-only: `appcontainer.rs`. |
| `rulebook/` (4,425), `instructions.rs` (455) | AGENTS.md / CLAUDE.md / Cursor rules / skills delivered to every runner through its own per-run option. Reuse. |
| `subagents.rs` (1,435), `roles.rs` + `engine/roles.rs` (1,742), `second_opinion/` (2,243) | Child jobs, Plan→Implement→Review, read-only reviews by another model. Closest existing pieces to multi-agent collaboration. Reuse as reference. |
| `memory.rs` (175), `store/memory.rs` | Human project notes only; no long-term agent memory exists. |
| `terminal.rs` (747) | User terminals over `openpty`, macOS session cleanup. Reuse. |
| `remote/` (3,674) | Phone/browser access with pairing. Depends on the React bundle embedded by Tauri (`src-tauri/src/web_ui.rs`); a headless build has no web UI to serve. |
| `voice/` (2,090) | whisper.cpp + cpal. Optional. |
| `code_intel/`, `lsp/`, `symbol_index.rs` (~6,600) | Repo map, code search, language-server diagnostics. Reuse. |
| `updates.rs` (1,336) | GitHub release check and install-type detection, tied to the deleted repository URL. Would need rework. |
| `flatpak.rs`, `terminal_windows.rs`, `sandbox/appcontainer.rs`, `vendor/glib` | Linux/Windows specific. |

## 3. Data formats and locations (macOS)

`paths.rs`: `~/Library/Application Support/ShadowCode/{config,data,state}`,
cache `~/Library/Caches/ShadowCode`; `--profile DIR` gives an isolated set.

| File | Format |
| --- | --- |
| `config/config.yaml` | YAML; top-level keys `model permissions network sandbox checkpoints spending logging agent cli_agents limits local_engine routing mcp hooks verification guardian ui subagents voice code_intel updates onboarding trusted_workspaces` (`config.example.yaml`) |
| `config/secrets.env` | `KEY=value`, mode 600 (default key store) |
| `config/keyring.json` | which keys live in the Keychain, mode 600 |
| `config/remote.json`, `config/rulebook.json` | JSON, mode 600 |
| `state/shadow-agent.db` | SQLite, `user_version` 28, WAL |
| `data/local-models/`, `data/voice/models`, `data/code-intel` | downloaded GGUF / whisper / embedding files |
| `<project>/.shadow/` | project notes, skills, attachments |
| `~/.config/shadowcode/profile/` (follows `XDG_CONFIG_HOME`) | the user's rulebook |

API: `docs/API_CONTRACT.md` (1.0), 295 routes in the index, `METHOD /api/...`, the route
index is enforced by `tests/api_contract.rs`. Transports: Tauri IPC, the
control socket (length-prefixed JSON envelope `{protocol:1, profile,
workspace, session_id, view?, request}`), remote HTTP.

## 4. Licenses

- Project: Apache-2.0 (`LICENSE`, `NOTICE` crediting Shadowfetch; releases ≤
  0.31.0 were MIT). `TRADEMARKS.md` covers the name and logo.
- `shadowcode-core` dependency graph for `aarch64-apple-darwin` (normal +
  build deps, from `cargo metadata --locked`): 342 crates, all permissive
  (MIT / Apache-2.0 / BSD / ISC / Zlib / Unicode-3.0 / Unlicense / CC0 / BSL-1.0),
  one data license: `webpki-roots` CDLA-Permissive-2.0. No copyleft crates.
- Bundled native code: llama.cpp (MIT), whisper.cpp via `whisper-rs-sys`
  (MIT), tree-sitter grammars (MIT). Windows-only busybox-w32 is GPL-2.0
  (not used on macOS). `licenses/native/` keeps notices for crates that
  omit them (`sources.json` with digests).
- Catalog models: Apache-2.0 (Gemma 4 under its own terms page, listed as
  Apache-2.0 in the catalog).

## 5. Toolchain on this Mac (installed 2026-12-15)

- Rust: `rustup` was already present (`~/.rustup`, `~/.cargo`, toolchain
  1.95.0 minimal, dated 2026-12-14). Added `stable` (rustc 1.100.1,
  2026-11-25) with the default profile (clippy, rustfmt, rust-docs) and made
  it the default. 1.95.0 stays installed (the repo's `rust-version`).
- CMake 4.5.1 via `brew install cmake`.
- Build output: `/private/tmp/claude-501/s/051361725017/scratchpad/shadowcode-mac/target`
  (`CARGO_TARGET_DIR`), env in `…/shadowcode-mac/env.sh`.
- Disk: the system volume had 18 GiB free before the build and 12 GiB
  during it; a full debug test build of the core crate is several GiB.
