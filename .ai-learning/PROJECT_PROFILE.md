# Project profile

- Name: ShadowCode. Publisher: Shadowfetch. License: Apache-2.0.
- Recovered source: tag `v2.3.1` (`fbc9ed2`), branch `main`, 781 commits, no
  git remote (the GitHub repository was deleted). Do not add a remote.
- What 2.3.1 is: a local-first AI coding-agent harness. Rust engine
  (`native/core`, crate `shadowcode-core`) behind a JSON `/api/...` router,
  driven by a Tauri + React window (`src-tauri`, `ui/`), a CLI/TUI, an ACP
  server and an MCP gateway. Agents: Codex, Claude Code, Cursor, Antigravity,
  Grok (vendor CLIs), OpenRouter and local GGUF models (managed llama.cpp).
- Direction (2026-12-15): the owner is replacing the "native Mac port of the
  coding agent" goal with a governing blueprint for a native macOS
  multi-agent harness. Until that brief arrives, only the toolchain and the
  reuse audit (`REPO_AUDIT.md`) are in scope. No UI, parity table or engine
  changes yet.
- Rules: workspace rules in `/Volumes/NVME1TB/AI-Workspace/AGENTS.md`. Build
  output outside the repo (scratch `CARGO_TARGET_DIR`). Read-only on other
  machines (popos, omarchy, imac, windows).
