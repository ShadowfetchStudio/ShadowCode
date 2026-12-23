# Architecture: ShadowCode 3.0 for Mac (as built in M1)

```
ShadowCode.app (arm64, macOS 15+, hardened runtime, Apple Development signature)
├─ Contents/MacOS/ShadowCode            SwiftUI/AppKit app (ShadowCode + ShadowCodeApp + ShadowCodeKit)
├─ Contents/Helpers/shadowcode-watchdog parent-death watchdog every helper runs under
├─ Contents/Helpers/llama-server        llama.cpp b13331, Metal, embedded shaders
└─ Contents/Resources                   AppIcon.icns, Help.html, AgentArt/*.svg, Licenses/
```

Layers (DESIGN_DECISIONS D4):
1. UI: `macos/Sources/ShadowCodeApp` — `ShadowCodeMain` (Window 1180x760 default, capped at
   90 % of the screen, content-min size; Settings scene), `RootView`
   (NavigationSplitView: sidebar | room or page | inspector), views per area, `AppModel`
   (`@MainActor @Observable`; refreshes from coordinator events; never touches SQLite).
2. `Coordinator` actor (`ShadowCodeKit/Coordinator`): workspaces, rooms, agents, tasks,
   approvals, memory, models, activity; emits `CoordinatorEvent`s.
3. Adapters (`ShadowCodeKit/Adapters`): `AgentAdapter` (+ `AdapterProfile`, `SupportLevel`),
   `ACPSession` (JSON-RPC 2.0 over stdio, client side of ACP: fs read/write through the path
   guard, permission requests → approval cards, `session/cancel`), `HermesAdapter`,
   `GrokBuildAdapter`, `UnsupportedAdapter` (Muse, OpenClaw, Dot), `ConnectionCheck`.
4. Inference and tools (`ShadowCodeKit/Inference`, `Process`): `InferenceProvider` (one
   llama-server, memory budget, idle unload, restart with backoff), `InferenceGateway`
   (loopback OpenAI-compatible subset, per-agent tokens, bounded queue), `ModelCatalog`,
   `ModelDownloader` (consent, SHA-256), `ManagedProcess` (watchdog, process groups,
   footprint).
5. Persistence and security: `Store` on SQLite (WAL, additive migrations, transactional
   task state machine with a transitions log, restart recovery), `Keychain`
   (service = bundle id), `Redactor`, `PathGuard`, `Limits`.

Data (`AppPaths`): `~/Library/Application Support/ShadowCode/` for the released bundle id
only (`ShadowCode.test/` for the test bundle id, `ShadowCode.dev/` for any other copy; a
full-path `SHADOWCODE_HOME` overrides, see D42): `shadowcode.sqlite`, `Models/` (downloads or
links to imported files), `Agents/<id>/` (each agent's private profile), `Logs/`.

Flow of a message: composer → `Coordinator.send` writes a `queued` task per addressed agent
(before any side effect) → session for (room, agent) opened or reused (agent process under
the watchdog, private profile) → prompt; streamed events update the message (saved at most
every 750 ms) → a permission request stores an approval and shows a default-deny card;
Approve/Deny answers the agent → `.finished` moves the task to `succeeded` (or
`failed`/`cancelled` with a reason; budgets enforced on turns, tokens and time).
Agents reach the model only through the gateway with their own key.

Not in the app: the 2.3.1 Rust engine and Tauri UI (still built for Linux/Windows).
