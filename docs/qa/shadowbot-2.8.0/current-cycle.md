# ShadowBot candidate qualification, December 2

Baseline: open [feature PR 24](https://github.com/ShadowfetchStudio/ShadowCode/pull/24), commit `a58628b64809227bc602b633e94e0d1ad04ca9e0`. The installed Mac application reports 2.8.0. Its Apple Silicon executable matches the baseline packaged executable by SHA-256 (`a154c14ca4c055a4b6670825b40b2855b88f86f84ed04d8ad82719ac2a1cb8f1`). Main points to `d3d9a746`; the public installer is 2.7.1. The isolated checkout starts at the PR head to retain the installed features. The existing version stays at 2.8.0 during pre-release qualification.

## Execution record

| Stage | Decision and evidence |
| --- | --- |
| Establish scope | Read the [application architecture](../../../ARCHITECTURE.md), [surface inventory](ui-coverage.md), [native inventory](native-coverage.md), [API contract](../../API_CONTRACT.md), [release contract](../../RELEASING.md) and the existing feature qualification. Historical results in these documents belong to the revisions they name. |
| Run baseline | Physical Mac, macOS 27.2.1, Apple Silicon. Installed CLI version and bundle signature verified. Opened the native Bots workspace, New bot dialog, details and Library. Baseline frontend suite recorded 989 passing tests across 173 files. |
| Compare the reference | Visually inspected the open Grok Bot 1.6.0 window, compact avatar roster, central conversation, resizable details and labeled activity controls. Clicked Library, avatar editing, Upload composer actions, Share, roster actions and the Connect apps catalog, then restored Activity. The catalog includes This Mac, password managers, productivity, development, media, team plugins and custom connectors. Observed file/media filtering, stars, sort, name editing, scheduled routine toggles, computer status and voice/language controls. No reference app messages were sent or settings saved. Only synthetic ShadowCode captures belong in this report. [Grok Bot guide](https://docs.grok.com/grok-bot/bots) · [Skills and routines](https://docs.grok.com/grok-bot/skills-routines-and-automations) |
| Implementation | Improve roster navigation, profile editing, per-bot knowledge and reusable procedures. Inspect local and paired-client permission boundaries. Exercise the packaged app and release path with disposable data. |

## Coverage and release gates

| Surface or workflow | Coverage for this cycle |
| --- | --- |
| Bot roster, profile editor, avatar crop, narrow navigation, long names | React interaction tests, controlled 1,000-bot measurement and Mac reference review. [Roster receipt](current-roster.md) |
| Knowledge, reusable procedures, project room, individual handoffs and profile conflict recovery | Native API tests use real SQLite and disposable projects. UI tests exercise choosing references, writing and editing a procedure, reviewing a saved plan, room recipient selection, retry, paging and draft preservation. A room post starts zero model jobs. [Native bot contracts and feature comparison](current-bot-data.md) |
| Settings, provider selection, file handling and host/paired-device boundaries | Host-only changes, validated image snapshots, saved-model resolution, bounded auth state and recipient isolation received defensive tests. [Security review](current-security.md) |
| Chat, model picker, Files, changes, terminal, preview, Mission Control, Settings, overlays and shortcuts | [Surface and control inventory](ui-coverage.md); shared renderer suite and production bundle isolation. Physical checks cover selected bot workflows. Separate UI results identify fixtures and OS-specific gaps. |
| Core service, runtime adapters, tool approvals, storage, migration and background work | [Native inventory](native-coverage.md). Workspace-wide compilation, lint and test-executable comparison; historical profile upgrades and focused bot/endurance fixtures. [Native results](current-native.md) |
| Recovery, local packaging and installer identity | Checked app and profile backups with installed identity, signed bundle fixture, installer race/failure handling, privilege checks and release provenance. [Package and release evidence](current-release.md) |
| Platforms and hosted services | Physical execution on Apple Silicon. Intel macOS, Windows and Linux require the revision-specific hosted checks and physical acceptance appropriate to each platform. Cloud computers, SaaS account provisioning, meeting attendance and automatic group replies are outside the implemented local feature set. |
| Publication | [PR 24](https://github.com/ShadowfetchStudio/ShadowCode/pull/24) carries the candidate. [PR 23](https://github.com/ShadowfetchStudio/ShadowCode/pull/23) requires independent review before releasing signed Linux artifacts. A candidate build and a published installer have separate receipts. |
