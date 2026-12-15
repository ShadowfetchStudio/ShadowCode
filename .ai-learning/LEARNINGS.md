# Learnings

- The engine already supports macOS: Seatbelt shell sandbox, Keychain via
  `security-framework`, kqueue die-with-parent watchers, libproc process
  trees, `openpty` terminals, `F_GETPATH`/`renameatx_np` worktree cleanup,
  `hw.memsize`, and a Metal path in `scripts/build-llama.cpp.sh`
  (`docs/MACOS_PORT_ESTIMATE.md`). Apple silicon was never tested upstream.
- Leaf modules that lift cleanly into another crate: `redaction.rs`,
  `gguf.rs`, `approvals/shell.rs`, `cli_agent/lines.rs`, `mcp/transport.rs`.
- Vendor adapters are pure line state machines behind `trait CliAdapter`;
  recorded transcripts in `tests/fixtures/vendors/` replay them without
  accounts.
- Engine events are durable SQLite rows; the broadcast channel is only a
  wake-up and clients read by cursor. Keep this model.
- A rustup install with 1.95.0 (minimal) already existed on this Mac before
  this session; stable was added rather than reinstalling rustup.
