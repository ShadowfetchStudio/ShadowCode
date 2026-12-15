# Known issues

## ShadowCode 3.0 for Mac (M1)
1. Resolved: the stray `~/.local/state/hermes/gateway-locks` files from an early live
   Hermes test were deleted by the coordinator with the owner's approval (2026-12-15).
   Since the isolation fix, Hermes's locks go to the profile's `xdg/state`.
2. Seen once, not reproduced: after a fresh build's first launch (2.3 s to window), the
   detail column stayed blank with the room selected. A relaunch and the same sequence
   (launch, then Finder open of a model) were fine. Watch for it.
3. Seen once during the first UI run (while the Keychain was failing): the Add Agent sheet
   closed on the first Check. Not reproduced since.
4. Muse Glimmer 30B at 64K on 24 GB: fits the 16 GB budget, but with other apps open swap
   reached 7.4 of 8 GB. Hermes needs 64K, so context can't be lowered for it. Decode is
   about 8 tok/s; a Hermes turn with tools takes 1.5-2.5 minutes.
5. No Models & Accounts settings tab and no cloud API keys (Keychain wrapper exists and is
   tested; no cloud provider is wired in M1).
6. Resolved in 1.5a: Return sends, Shift-Return inserts a line (NSTextView composer).
7. Hermes doesn't stop instantly on Stop when it is mid tool call; ShadowCode stops the
   process after 10 s if the turn hasn't ended.
8. The 2.x Tauri macOS build and its install script are deprecated on macOS but still in
   the tree; README marks them.
9. Gatekeeper rejects the app (Apple Development signature, not notarized): first launch
   needs System Settings › Privacy & Security › Open Anyway.
10. The adapter boundary still assumes a local executable (`ConnectionConfig.executable`,
    `AgentRecord.executablePath`) and a closed `AgentKind` enum (DESIGN_DECISIONS D9).

11. RESOLVED 2026-12-15 09:36 EST: Grok Build (1.0.112) was not signed in at the first
    live check (auth_required). After the owner's `grok login`, the re-run of `LiveGrokTests`
    passed (handshake plus one synthetic reply). Only a synthetic reply was tested: tools,
    approvals and edits through Grok Build have not been exercised live.

12. Muse Code (in the official ACP registry, muse-code 1.4.28) and DotBot
    (stevederico/dotbot, MIT) are not connectable yet: both are scheduled with ShadowACP
    (DESIGN_DECISIONS D21). Muse Code isn't installed on this Mac.
13. Selectable message text shows the system text menu on right-click, so a message's own
    actions (Pin, Edit, Regenerate, Remember) are in the "…" button on each message (and on
    right-click outside the text).
14. The choose-picture panel (`NSOpenPanel`) runs out of process: UI automation can't
    drive or dismiss it, and under a temporary HOME it still shows the real user's folders.
    Agent pictures are verified by unit tests (`ProfileAndModelTests`), not the UI run.
15. Inbox (1.5b): approval cards plus failed tasks that need attention (with Retry,
    Open Room, Dismiss). Not in it yet: @mentions of you and filters. ShadowBridge is
    hidden (no T3 connection in this app yet).
16. RESOLVED in 1.5b: diff line backgrounds now span the full card width (DiffView takes
    the viewport width as its minimum).

17. Replies stored before the ReplyAssembler fix (1.5b) still show Hermes's doubled
    paragraph; history is never rewritten. The upstream Hermes cause could be reported to
    Nous Research (only with the owner's go-ahead).

18. Hermes Agent 1.0.1 sent no ACP `plan` updates in the 1.5b live runs, so Hermes tasks
    show no step progress (by design progress appears only when an agent reports a plan;
    the fixture agent's plan is covered by `ActivityCenterTests`).
19. Notifications were not shown live: turning them on asks macOS for permission, which
    UI runs must not trigger. Covered by `NotificationPlannerTests` (what is announced) and
    code review of the posting path; the owner should try the toggle once.
20. The global Quick Chat shortcut registers system-wide while a `.test` build runs; if the
    installed ShadowCode is running too, the second app's registration fails and Settings
    says so (by design, not a crash).
21. A partly streamed reply cut off by a quit or crash keeps its partial text; the room
    marks the user's message as not delivered (⊗) and the task as failed in the Inbox, but
    the reply bubble itself has no "interrupted" label yet.

## 2.3.1 engine and Tauri app (found during the 2026-12-15 audit; unchanged, the Mac app no longer uses them)

1. `.cargo/config.toml` sets `GGML_AVX/AVX2/FMA/F16C=ON` for every target.
   They are x86-64 flags for whisper.cpp; on arm64 macOS they are not
   meaningful. Gate them by target when the build is reworked.
2. Integration tests `tests/data_care.rs` and `tests/qualification_real.rs`
   spawn `../../target/debug/shadowcode` (the Tauri desktop binary) relative
   to the repo, ignoring `CARGO_TARGET_DIR`. With build output outside the
   repo they cannot find it.
3. The only `shadowcode` executable is the Tauri crate (`src-tauri`); the CLI
   (`cli::run`) cannot be built without Tauri/WebKit. A headless binary
   needs its own target.
4. API keys default to `secrets.env` (plaintext, mode 600). The Keychain is
   opt-in per key.
5. Local-model recommendation treats GPU memory and RAM as separate pools;
   on Apple silicon both come from unified memory. Not measured on arm64.
6. Redaction's high-entropy rule masks macOS temporary paths
   (`/var/folders/...`), noted upstream in `docs/MACOS_PORT_ESTIMATE.md`.
7. Remote access serves the React bundle that Tauri embeds; without Tauri
   there is no web UI to serve.
8. `updates.rs` checks the deleted GitHub repository for releases.
9. Upstream QA reports (read from `ssh omarchy`, Linux distro team) on the
   Tauri window: first run forces the light theme and overwrites `ui.theme`;
   WebKitWebProcess idles at 120–180 % CPU without a DRM render node; the
   window opens larger than a 1366x768 work area and restores an oversized
   saved size. These are window-layer bugs, not engine bugs.
10. The 2.2.0-era macOS attempt on the iMac is the same Tauri app built for
    Intel macOS; its log shows a local model taking 402 s to first text on
    the Intel GPU. No native Swift code exists there.
