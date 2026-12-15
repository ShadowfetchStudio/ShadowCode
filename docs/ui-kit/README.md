# ShadowCode — Native macOS UI implementation kit

**Different agents. One workspace.** Supplemental to the ShadowCode Agent Harness Blueprint and master rebuild directive. This is a UI specification, not a replacement for the existing architecture or a production app. Target: native Apple Silicon macOS, SwiftUI/AppKit. Confirm minimum macOS version against the ongoing build. Implement on a coordinated UI branch or after the current milestone; do not overwrite the build agent's uncommitted UI or engine work.

## Use this kit
1. Extract into a new directory. Keep the recovered project and the current rebuild safe.
2. Copy this folder into the existing repo as `docs/ui-kit/` (or point Claude to its local location). Do not replace existing AGENTS.md or CLAUDE.md.
3. Give Claude `CLAUDE_UI_MASTER_PROMPT.md`. It must inspect current implementation, reconcile it with the spec and identify interface gaps before code changes.
4. Open `reference/index.html` directly in a browser for an original, interactive visual reference. It runs locally with synthetic data; it is not the shipping interface and does not connect to agents or edit files.
5. Use `spec/01-FOUNDATIONS.md` through `spec/12-IMPLEMENTATION-ACCEPTANCE.md` as detailed requirements, `design-tokens.json` as baseline theme/measurement data, `screen-registry.json` as coverage inventory, and `fixtures/demo-workspace.json` as synthetic test data. Adapt names to actual Swift types. Snapshot example images/avatar concepts are not provider logos.
6. Reconcile through the existing repository's tests/build tooling. Add screenshot review and native macOS manual test results. Never claim fake integration success.

## Product intent
Inspired by the conversation-first structure of coding-agent workspaces such as Codex and T3 Code: one restrained sidebar, a central conversation, an optional contextual inspector. Design an original visual identity, not a pixel-identical copy. Use macOS system typography, real native window chrome, standard menus, selection states, keyboard shortcuts and accessibility. Local inference, agent connections, memory, artifacts, and optional ShadowBridge are surfaced only when needed.

## Files
- CLAUDE_UI_MASTER_PROMPT.md — complete implementation directive
- spec/01-FOUNDATIONS.md — native visual language, layout and text
- spec/02-NAVIGATION-WINDOWS.md — shell, commands, responsive layouts
- spec/03-ROOMS-CONVERSATION.md — room lifecycle, composer, messages, states
- spec/04-AGENTS-ONBOARDING.md — agent gallery, connection wizard, profile
- spec/05-ARTIFACTS-STUDIO.md — image/files, editing, provenance, permissions
- spec/06-MODELS.md — local models, inference health, provider selection
- spec/07-ACTIVITY-SHADOWBRIDGE.md — task/approval activity and T3 integration
- spec/08-SETTINGS-MEMORY.md — settings, knowledge and data ownership
- spec/09-COMPONENTS-STATE.md — component contracts and failure matrix
- spec/10-ACCESSIBILITY-INTERACTION.md — keyboard and native behavior
- spec/11-UI-ENGINE-CONTRACT.md — service boundaries and events
- spec/12-IMPLEMENTATION-ACCEPTANCE.md — implementation order, triple test gates
- design-tokens.json — practical baseline values, semantic colors
- screen-registry.json — screen inventory, IDs, routes and empty states
- fixtures/demo-workspace.json — entirely synthetic demo for previews/tests
- reference/index.html — interactive layout concept (rooms, selection, inspector, theme)
- assets/avatars/ — original 256px concept marks; production artwork rights check required

## Assumptions
The user reported that a new engine, SQLite, coordinator, first Hermes adapter, Keychain and model service are in progress. This kit did not inspect or execute those code changes. T3 Code integration should be queued after the first milestone; do not expose fake controls. MuseBot/DotBot/GrokBot identities and capabilities must be verified. Exact sizes are intentional defaults with adaptive behavior; native OS controls can override fixed metrics for accessibility. All names/colors in visual fixture are proposals.
