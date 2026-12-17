# Project profile

**Round 12 · 3.0.1 build 899** · [Review](CRUCIBLE_2026-12-17_R12.md). A save by another program during a conflict resolution or Undo is put back instead of overwritten. The conflict journal keeps full text only for the 20 decisions Undo can reach, and closing an agent session no longer waits a fixed 300 ms.

**Round 11 · 3.0.1 build 898** · [Review](CRUCIBLE_2026-12-17_R11.md). A resolved pair of already approved edits stays closed after relaunch. Undo makes that exact review available again.

**Round 10 · 3.0.1 build 897** · [Review](CRUCIBLE_2026-12-17_R10.md). ShadowCode saves each conflict resolution before it replaces the file. Undo now survives a relaunch, and a resolution that cannot be recorded puts the original file back.

**Round 9 · 3.0.1 build 896** · [Review](CRUCIBLE_2026-12-17_R9.md). ShadowCode checks that a conflict still exists before writing. A stale review left open across Undo can no longer replay a closed pair of pending edits.

**Round 8 · 3.0.1 build 895** · [Review](CRUCIBLE_2026-12-17_R8.md). Conflict resolution and Undo now refuse unreadable or conflicting changes and preserve the Undo record on failure. Retrying an older job finds its existing successful retry even after hundreds of later jobs.

**Round 5 · 3.0.1 build 892** · [Review](CRUCIBLE_2026-12-16_R5.md). The local gateway completed an hour of synthetic concurrent requests and queue checks.

Local tests now use a memory store for the credential lifecycle. A disposable macOS CI runner also exercises the login Keychain. See [round 4](CRUCIBLE_2026-12-16_R4.md) for the staging checks and open risks.

**ShadowCode 3.0.1 build 890 · source candidate · December 16, 2026.** [Round 4 evidence](CRUCIBLE_2026-12-16_R4.md). Public distribution remains blocked. No change to existing release downloads.

- Name: ShadowCode. Publisher: Shadowfetch. License: Apache-2.0. Tagline: "Different
  agents. One workspace."
- Repository: branch `main`, recovered 2.3.1 at tag `v2.3.1` (`fbc9ed2`); no git remote
  (the GitHub repository was deleted). Do not add a remote, push, tag or publish.
- Verified backup of the recovered source:
  `/Volumes/NVME1TB/AI-Workspace/output/backups/shadowcode-recovered/shadowcode-2.3.1-recovered.bundle`,
  SHA-256 `6cda2bfa52ef20700fce8f05061c4ee122ede7cb7ffc7820b42eb9523a8e1b59`. Never delete it.
- 3.0 (this rebuild): a native Apple-silicon multi-agent harness in `macos/` (Swift package):
  rooms where external agents (Hermes first) work on a project, a shared local inference
  gateway (llama.cpp Metal), durable tasks and approvals, workspace memory with provenance.
  Spec: `docs/rebuild/`; UI authority: `docs/ui-kit/`; roadmap (owner):
  `/Volumes/NVME1TB/AI-Workspace/output/shadowcode-plans/ROADMAP.md`.
- 2.x (Linux/Windows, and deprecated on macOS): Rust engine `native/core` + Tauri/React.
- Milestones: M1 Hermes vertical slice (this session) → UI milestone (kit migration) → M2
  ShadowBridge → M3 DotBot → M4 Muse + Grok → M5 OpenClaw → M6 collaboration → M7 learning
  and distribution.
- Machine: Apple M6, 24 GB, macOS 27.2.1, Xcode 27.1, Swift 6.4, Rust 1.100.1, CMake 4.5.1.
- Rules: workspace `AGENTS.md`; repo `AGENTS.md`; build output outside the repo
  (`/Volumes/NVME1TB/AI-Workspace/scratch/shadowcode-build`); read-only on other machines.
