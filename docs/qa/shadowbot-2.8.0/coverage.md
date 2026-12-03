# ShadowCode 2.8.0 candidate qualification

Review date December 1, 2026. The first Apple Silicon acceptance build came from `a9de625` and still identified itself as 2.7.1. The candidate merged that work with the supplied theme commit `6387b4f`, which descends from public main `d3d9a74`. At integration commit `0bd6a7c`, both theme stylesheets match the supplied commit byte for byte and the security-contact file matches public main. The release metadata update is `081497a`, the approval and navigation update is `53cc791`, and the WebKit compatibility update is `4d9e28d`.

Commit IDs in this report identify local source revisions. The [feature pull request](https://github.com/ShadowfetchStudio/ShadowCode/pull/24) carries matching source trees.

The [interface inventory](ui-coverage.md) maps the main views and 13 Settings sections to their tests. The [native review](native-coverage.md) covers persistence, model routing, tool approval, remote pairing and release boundaries. [Dependency decisions](dependencies.md) record package versions, compatibility constraints and verification.

| Workflow | Evidence | Qualification |
|---|---|---|
| Bot roster, identity and chat | Apple Silicon installed build | Two bots kept separate conversations, model choices and file histories in the same checkout. A custom PNG photo survived conversion to a local JPEG and an app replacement. Qwen3 0.6B read a new project token. Another bot completed an approved file write. A routine returned to its bot conversation. |
| Explicit named handoffs | Apple Silicon core with real Qwen3 0.6B and regression tests | An approved send reached the peer once. A denied send produced zero deliveries. The engine tests also cover prose-only replies after prior success and a proposed send to the wrong peer. [Test record](https://github.com/ShadowfetchStudio/ShadowCode/issues/25#issuecomment-7351884405) |
| Profiles, routines and data | Native integration tests | Tests reopened a saved photo, excluded it from model prompts and the general conversation list, rejected malformed inputs, and removed the photo. The roster test exercises model persistence, peer messages, routine ownership, history isolation and deletion with a live routine. [Native profile tests](../../../native/core/tests/bots.rs) |
| Operating the shared Mac | Installed build with real Calculator receipts | Four approved actions entered 7 + 8 and obtained 15. Two plain-English commands then entered percent and equals, producing 0.15. An outdated locator was rejected. Denying a press left the result unchanged. Stopping an inspection cleared the pending approval. The local model described one display as an equivalent expression, so read-back fidelity depends on the model. |
| Field editing and data sharing | Native fixtures and real approval-card test | Fixtures exercise text-field matching and secure or stale targets. On the candidate, a real approval card identified the selected model and visible document/message text for both local and configured-provider routes. The privacy checks denied both requests. In a separate installed run, an approved inspection of a disposable native Mac form returned the Release note field. After one approved fill, the field’s own accessibility tree reported the exact test text. Cloud delivery, unrelated third-party fields and paired-device approval remain unverified. [Approval tests](../../../native/core/tests/permission_modes.rs) · [Accessibility fixtures](../../../scripts/test-bot-app-accessibility.mjs) |
| Primary UI and keyboard navigation | Frontend suite and selected installed workflows | The earlier feature build passed 963 UI tests in 167 files. The subsequent Connect apps, Library state and focus changes passed 970 in 168 files. Representative component coverage includes the composer, approvals, model picker, editor, terminal, Settings, review and automations. The installed run directly exercised Bots, local inference and project work. [Navigation tests](../../../ui/src/App.navigation.test.tsx) |
| Theme and narrow layouts | Source comparison, numerical contrast checks and Safari geometry | The five tested text tokens on canvas, surface, secondary surface and sidebar have minimum contrast of 5.21:1 in light mode and 6.80:1 in dark mode. Text on the brand fill measures 6.56:1 in both themes. These checks cover the named solid-token pairs. Overlays, gradients, third-party content and all rendered control states require separate visual coverage. The compact geometry results appear below. |
| macOS 12 compatibility | Built worker probe and simulated missing features | The candidate targets Safari 15 and supplies two missing JavaScript built-ins in both the renderer and Markdown worker. Thirteen focused cases passed. The production Markdown worker also parsed a link and emphasis with those APIs initially absent. Execution on an actual Monterey installation is unverified. [Compatibility tests](../../../ui/src/lib/webviewCompat.test.ts) |
| Other OS and model routes | Source review | Bot profile data is platform-neutral. Native app inspection, press and fill are restricted to macOS writable native-tool turns. Subscription CLI sessions use their own tools. The public 2.7.1 release has separate installer evidence for other operating systems. Physical Windows, Intel Mac and Linux acceptance for these new feature bytes is unverified here. [Previous release audit](../../RELEASE_AUDIT_2.7.1.md) |

## Compact bot workspace

The original details grid allocated all available space to its two sidebars at a width of 390 CSS pixels on engines without container queries. The fallback places the details panel above the chat. Current Safari rendered the production stylesheet in a controlled fixture with the legacy rule branches selected. An actual legacy browser remains a separate qualification target. [Browser regression](../../../ui/e2e/botsLegacyLayout.spec.ts)

| Viewport width | Bot stage width | Chat width before | Chat width after |
|---:|---:|---:|---:|
| 390 px | 390 px | 0 px | 318 px |
| 520 px | 520 px | 122 px | 448 px |
| 1,280 px | 500 px | 102 px | 410 px |
| 1,440 px | 1,100 px | 627 px | 902 px |

## Native suite and endurance

The native workspace command below ran all 95 test executables on Apple Silicon. The installed feature build `a9de625` returned 1,205 passes, 332 failures and 20 ignored. The baseline `247cfd1` had 1,186 passes, the identical 332 failed test names and 20 ignored. Of the 332 failures, 191 reported unavailable test listeners or ports, 118 other permission denials and four nested sandbox restrictions. Nineteen failure messages did not establish a cause. This run returned exit code 101.

```sh
cargo test --workspace --offline --locked --tests --no-fail-fast -j 4 -- --test-threads=4
```

The isolated one-hour native workload completed 1,201 cycles and verified all 28,824 persisted events after reopening. The 7,692 calls had a p95 response time of 63.25 ms. The optimized 2.8.0 core completed a separate five-minute accelerated run. [Endurance results and limits](endurance.md)

## Release status

The installed pre-merge debug executable matched the corresponding verified Apple Silicon ZIP. The local Mac bundle uses ad-hoc signing. During replacement, macOS retained a grant tied to an earlier executable identity, and selecting the replacement bundle restored app control. This acceptance record covers the revisions identified above. Public 2.8.0 installer checksums, release attestations, notarization and cross-platform installer acceptance require evidence bound to their respective delivered bytes. [Platform qualification](../../PLATFORM_QUALIFICATION.md)
