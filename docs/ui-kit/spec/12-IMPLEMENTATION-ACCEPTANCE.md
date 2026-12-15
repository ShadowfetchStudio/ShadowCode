# 12 / Implementation order and triple verification

## Coordination
Existing build is mid-milestone, interface partly uncommitted per user report. Inspect Git status, current branch/HEAD and build agent activity; do NOT interfere with uncommitted changes. Coordinate separate branch/worktree only if available and authorized, or queue plan until first milestone checkpoint. Preserve original Windows project and current working files. No push, publishing, deletion of backups/data without separate approval. Use actual repo build, SDK and tests; proposed SwiftUI components are not guaranteed APIs.

## Order
UI-0 audit current screens/services, baseline screenshots (synthetic fixture, actual macOS), identify deltas and migration risk. Introduce tokens/component wrappers only where useful.
UI-1 shell, native windows, responsive split and navigation. Wire real room list/create/delete/rename/archive and draft/participant lifecycle. Accessibility and stable IDs.
UI-2 conversation rich rendering, streaming, composer, attachments, inspector, actionable permissions and errors. Real Hermes end-to-end; do not wait for all bots to validate UX.
UI-3 agent wizard, profile and custom avatars, model manager connected to selected backend. Verify runtime/provider discovery vs test reply, local model actual generation, cancellation, recovery.
UI-4 artifact preview and scoped editing first simple native image operations; agent-generated revised artifacts with explicit permissions, compare/export and safe provenance. Other tools only when engine supports.
UI-5 activity, memory review and optional ShadowBridge read-only after core milestone. Supervised delegation only after test gates. No fake T3 project monitoring.
UI-6 polish fresh installation, clean builds, performance/accessibility, exact screen coverage and release evidence. Finish with documentation/session handoff in existing .ai-learning.

## Pass 1: engineering correctness
- [ ] Clean native ARM64 build and current test suite; record exact toolchain/commit.
- [ ] UI-to-engine map completed; no fabricated data or duplicate stores.
- [ ] Unit tests for routes, room state, draft/mention formatting, view model errors/cancellation, model selection, approval conflicts, deletion and file refs.
- [ ] Race tests for streaming, switching room, retry, concurrent deletion and reconnect.
- [ ] Verify privacy: Keychain, no secret UI logs, path/URL validation, no unauthorized tools or remote fallback.
- [ ] Fixture previews isolated from distribution target; supported OS API availability.
## Pass 2: actual workflows and failure
- [ ] Real Mac first launch -> add genuine Hermes -> local inference -> new room -> message -> streamed reply -> stop -> restart and confirm history.
- [ ] Create, rename, pin, duplicate setup, edit membership, archive/restore, confirmed delete; verify source files unchanged and next selection.
- [ ] Add Agent wizard: installed/not installed, wrong path/URL, invalid token, denied model, unavailable capability, cancel/retry, live reply; verify only supported adapters marked ready.
- [ ] Profile avatar load/crop/reset with private copy; permissions honored.
- [ ] Model load/unload/download failure/cancel and incompatible/low memory, no silent cloud.
- [ ] Import image, crop/resize when implemented, compare revision, export, original hash unchanged; error/unsupported tool and remote upload consent; artifact deletion scope.
- [ ] Activity task pending/running/approval/failed/cancelled/completed and evidence; T3 real read-only and supervised launch only if implemented; no duplicate events on reconnect.
- [ ] Sleep/wake, offline, disk full, crash/restart, stale IDs, quit with owned process; actual failure paths preserved.
## Pass 3: UI perfection and release
- [ ] Render all screen-registry entries applicable and both light/dark at 1200×760 and 760×560; additional wide 1440×900 and text scaling. Capture real screenshots, not mock UI. Review at full size.
- [ ] Alignment, title hierarchy, line lengths, spacing, clipping, scroll position, composer always reachable, native chrome, coherent avatar size, no duplicate headings.
- [ ] Complete keyboard-only flows and VoiceOver labels/values/order; Increase Contrast, Reduce Motion, system accent, focus returns; no status color alone.
- [ ] Compare launch time, frame responsiveness, streaming CPU/memory, long transcript with synthetic sample (e.g. 1000 messages) and active inference; record actual measurements vs baseline.
- [ ] No unsupported buttons, fake progress, mock data, unverified connection badge or hidden paid network transfer.
- [ ] Check package, macOS compatibility, Apple Silicon architecture, privacy/rights and known limitations; no shipping secrets/media/demo test data.
- [ ] Review with owner before install/publication. Regressions fixed and rerun affected passes.

## Evidence template
Screen ID / state / viewport / appearance / commit / hardware / macOS / Xcode / test command / expected / observed / PASS FAIL NOT RUN / screenshot path / regression risk. Track issue severity; no "perfect" or release-ready assertion without evidence. Unknown runtime contracts and unavailable hardware are NOT RUN, not pass. Use .ai-learning entries: what worked, failed, measured results, open issues and decisions. Keep existing milestone plan; sizes and layout choices are starting baselines adjustable after actual screenshots with documented reason.
