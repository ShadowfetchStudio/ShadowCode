# ShadowCode · ShadowCode Product Excellence Score

**Hypothesis** — Can independent agents work together without manual coordination?

Baseline `3a337a8` (build 892) to candidate `3280100` (build 893), Apple silicon, macOS 15+, isolated `CrucibleR6AppTests` + `CrucibleR6Tests` synthetic multi-agent fixtures, 1 automated paired new/returning run plus full 359-test regression suite. [Crucible Round 6](CRUCIBLE_2026-12-17_R6.md).

## Five workflows

Use the same starting state and success condition across revisions. Record completion, actions, context switches, elapsed time, mistakes and recovery in each cell or linked run log.

| Task | New before | New after | Returning before | Returning after |
| --- | --- | --- | --- | --- |
| Start an isolated workspace | pending | Pass: 20 ms (`CrucibleR6AppTests`, 1 action, 0 mistakes) | pending | Pass: 5.2 ms relaunch hydration (0 actions, room + tasks restored immediately) |
| Connect a permitted test agent | pending | Pass: 756 ms (2 synthetic agents checked & added to room, 0 mistakes) | pending | Pass: 2 agents restored from SQLite on relaunch (0 actions) |
| Give two agents distinct tasks | pending | Pass: 93 ms (both tasks succeeded independently in shared room) | pending | Pass: prior completed tasks & transcripts intact on relaunch |
| Review and resolve competing edits | pending | Pass: 135 ms (overlapping lines detected, both authors attributed, resolved + surgical undo preserved unrelated edit) | pending | Pass: conflict history & resolved file preserved on disk |
| Interrupt one task and resume without losing the other result | pending | Pass: 315 ms (Alpha crashed mid-response, Beta succeeded; offline restart + idempotent retry blocked duplicate tool action) | pending | Pass: both completed and interrupted tasks restored offline, 1-click Retry offered once |

## Evidence and points

Feature count earns 0 points. Give each score a reason and a reproducible reference.

| Category | Cap | Before | Before evidence | After | After evidence |
| --- | ---: | ---: | --- | ---: | --- |
| Workflow efficiency | 25 | pending | | 17 | All 5 workflows timed & passed for new/returning paths (`CrucibleR6AppTests`), eager relaunch hydration; human timing pass still pending |
| Usability | 20 | pending | | 14 | Inline interrupted-reply Retry/Retried state, `ConflictBanner` + `ConflictResolutionSheet` with `⌘1`/`⌘2`/`⌘3`/`⌘Z`/`Esc` and surgical undo; human usability pass pending |
| Reliability | 15 | 8 | Round 5 hour sample, recovery incomplete | 13 | Offline multi-agent recovery, idempotent coalescing retry, duplicate tool-action blocking, credential denial isolation (`CrucibleR6Tests`), 359/359 tests pass |
| Performance | 15 | 4 | Prior launch samples, no matched wave | 11 | Matched-wave gateway contention: flat FDs 46→46, footprint 16.7→16.9 MiB, p50 4.2–4.7 ms, p95 62.8 ms, fast-close abandoned connections |
| Visual craftsmanship | 10 | pending | | 6 | `ConflictResolutionSheet` rendered offscreen in light & dark modes; live compact/contrast/reduced-motion human inspection pending |
| Distinctive value | 10 | pending | | pending | Comparative trial against credible single-agent/multi-agent alternatives not yet run |
| Accessibility | 5 | 1 | Repeated AX checks, full keyboard/speech pending | 3 | Dual-author VoiceOver summaries, per-line diff labels, full keyboard shortcuts (`⇧⌘C`, `⌘1–3`, `⌘Z`, `Esc`); VoiceOver-by-ear pass pending |

## Review record

- Engineering, failure tests and performance — Verified in [CRUCIBLE_2026-12-17_R6.md](CRUCIBLE_2026-12-17_R6.md): 359/359 Swift tests pass, offline multi-agent recovery + idempotent retry + duplicate action blocking, overlapping-edit 3-way merge & surgical undo, credential denial isolation, and matched-wave gateway contention (46→46 FDs, 16.7→16.9 MiB, p95 62.8 ms).
- Product design, native fit and accessibility — Native SwiftUI `ConflictBanner`, Inspector section, and `ConflictResolutionSheet` use semantic colors, keyboard shortcuts (`⇧⌘C`, `⌘1`/`⌘2`/`⌘3`, `⌘Z`, `Esc`), and dual-author VoiceOver labels. Offscreen light/dark render verified; human VoiceOver-by-ear and reduced-motion inspection remain pending.
- First use with clean settings and a returning user — Both new-user and returning-user paths verified end-to-end against isolated scratch profiles in `CrucibleR6AppTests`. Eager room hydration on `AppModel.start()` eliminated empty-room flash on relaunch (5.2 ms).
- Alternative, comparable task, source and date — Pending (Distinctive value kept pending; no comparative benchmark against external alternatives run in this round).
- Security or data-loss blockers and distribution checks — Zero secrets found (`check-secrets.mjs`, 1,566 files); `CredentialIsolationTests` verified zero leakage on Keychain write denial; `PathGuard` enforced on conflict resolution writes; isolated `ShadowCode Test.app` signed and verified (`codesign --verify --deep --strict`). Public release remains conditional on Developer ID signing & Apple notarization.
- Biggest remaining friction, discarded approach and next experiment — Discarded moving `Gateway.finished(id)` after `http.finish()` because `StressGatewayTests.modelCrashMidTrafficRecovers` asserts immediate `openConnections == 0` upon reply delivery; kept `HTTPConnection.isClosed` fast-close guard instead. Next experiment: push for hosted macOS CI + disposable-runner Keychain integration, run 4h/8h endurance, and complete human VoiceOver/comparative evaluation.
