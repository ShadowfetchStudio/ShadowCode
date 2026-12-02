# ShadowCode 2.8.0 release qualification

This candidate brings persistent project bots and the graphite-and-violet theme to ShadowCode. The reference theme is commit `6387b4f`. Its parent `d3d9a74` includes the current security contact. The last published version at the start of qualification was 2.7.1.

## December 2 handoff retest

On Apple Silicon, the native engine at `1f627f5` ran Qwen3 0.6B Q8_0 in CPU mode with an 8,192-token context and 40 seeded conversation turns. With one approval, Juniper received the exact message once and the sender confirmed delivery. Denying a second send in the same conversation produced zero deliveries and no model confirmation. The installed desktop retest for this fix remains open because the managed Mac session refused the app’s local control socket. [Test record](https://github.com/ShadowfetchStudio/ShadowCode/issues/25#issuecomment-7351884405)

The Apple Silicon and Intel DMG jobs both passed for the earlier commit `26322fb`. Consult the checks for the commit you intend to install. PR artifacts are candidate builds. Published installers are on the releases page. [Earlier DMG run](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/46905835661) · [Current PR checks](https://github.com/ShadowfetchStudio/ShadowCode/pull/24/checks) · [Published installers](https://github.com/ShadowfetchStudio/ShadowCode/releases/latest)

## December 2 Mac checkpoint

The installed Apple Silicon release-profile app reports 2.8.0. Its executable, at `/Applications/ShadowCode.app/Contents/MacOS/shadowcode`, has SHA-256 `b2536e6aec0dc4beb5b38c80cc0769d677365fa6d2ad4f1d968b32f79cde8ef1`. The archive SHA-256 is `75527ef5a4b825fc7841abd36d957a5a528465e2db578121cae3fcc8b0acb9b2`. The embedded local revision is `6d8b452`. Its complete Git source tree, `6b7a1c815fbce3a2dbbaf9866fb1b4cc80b5a05a`, also identifies the corresponding [GitHub source commit](https://github.com/ShadowfetchStudio/ShadowCode/commit/cc347d307ad8a898e2a24d11b857745c2d094aa2). Subsequent documentation commits leave application inputs unchanged.

The final Mac-native suite ran all 95 test executables. It returned 1,210 passes, 332 failures and 20 ignored; all 332 failing names matched the restricted-host baseline. [Full native comparison and fixed-history memory check](final-native.md). The 23 desktop-shell tests, the three bot-profile cases, rustfmt, full-workspace Clippy and all 985 frontend tests passed. Package comparison, migration, rollback and concurrent snapshots ran against the installed final executable.

The final bot guidance now supplies the local calendar date. The regression checks the date when guidance is generated. In a separate CPU inference check, the configured Qwen3 0.6B Q8_0 produced the correct date for December 2, 2026 with that guidance and no network. The installed GUI reproduced a name-versus-ID handoff failure on the earlier build. The final native regression verified that a renamed bot still receives only the handoff authorized for its original ID.

The updated app retained its bundle ID and used an ad-hoc signature. After the executable identity changed, the Mac owner authenticated in System Settings and the installed ShadowCode app was selected again under Privacy & Security → Device Control and Data Access. Its switch showed **on**. The active grant matched the installed executable and all 44 bundle entries matched the release archive.

On that build, the Cedar QA bot requested one-time approval to press **Seven** in Calculator. ShadowCode recorded the approval and a successful native press, and Calculator’s own edit field displayed **7**. This test used an explicit app command. At a 16,384-token context, the Mac had 4.3 GB of estimated headroom and the local model needed about 5.4 GB.

The owner selected an 8,192-token context for the same Qwen3 0.6B Q8_0 model. Juniper Retest answered the local date question with **2026-12-02**. Cedar QA addressed Juniper Retest by name, and the approval card displayed Juniper’s name, stable identifier and exact message. After a one-time approval, Juniper’s exchange showed **Mac permission check passed** from Cedar. A separate model-driven Calculator inspection described the visible data and its local model destination before approval. The native tool succeeded, and the model returned **Calculator** as the window title.

The [subsequent Settings change](https://github.com/ShadowfetchStudio/ShadowCode/commit/d159ec4a908f289892e3a441c5ba63168f952e2b) exposes the local context limit under **Settings → Local models → Maximum context**. The 987-test frontend suite covers saving a smaller limit, displaying a pre-existing custom limit, restoring Automatic and keeping the prior value when a save fails.

[Requirement-by-requirement audit](prompt-audit.md) · [Package and rollback verification](mac-package.md) · [Public feature PR](https://github.com/ShadowfetchStudio/ShadowCode/pull/24) · [Stable releases](https://github.com/ShadowfetchStudio/ShadowCode/releases)

## Sequence and evidence

| Stage | Work and verification |
| --- | --- |
| Establish a baseline | Ran the packaged 2.7.1 feature build on an Apple Silicon Mac mini using a disposable project and Qwen3 0.6B Q8_0. Captured the bot roster and a real answer from the local model. |
| Inspect and repair | Tested live app inspection, action approvals, rejection of stale controls, cancellation, separate bot histories, project-file reads and writes, routines, photo upload and reopen. Added targeted regression coverage. |
| Integrate the UI | Merged the supplied theme, repaired the connection chooser and keyboard focus, and separated Library loading, empty, filtered and failed states. |
| Qualify compatibility | An isolated JavaScript realm reproduced failures when newer built-ins were absent. The compatibility entry runs in both the window and Markdown worker. Physical Monterey acceptance is outstanding. |
| Build and recover | A 2.7.1 rollback archive passed an integrity check. Saved a separate application profile backup with stored credentials and remote pairing excluded. On macOS 27, dyld rejected a stripped release host proc macro. Preserving host plugin symbols made the compiler load the same dependency successfully. The shipped program retains its release profile. |
| Prepare distribution | The project uses a version tag and independently reviewed signing-tool revision. Its previous signing policy covers through 2.7.1. The existing key’s proposed version extension is in [PR 23](https://github.com/ShadowfetchStudio/ShadowCode/pull/23). |
| Measure stability | Completed the one-hour isolated native workload, verified all 28,824 marker events and passed the SQLite integrity check. [Measurements](endurance.md) |

## Installed Mac application

The Apple Silicon qualification machine was a Mac mini with an Apple M6, 24 GB of memory and macOS 27.2.1. The first optimized 2.8.0 bundle replaced the verified 2.7.1 debug app in Applications. On relaunch, the project, selected local model, separate bot histories and custom profile image reopened.

| Installed workflow | Observed result |
| --- | --- |
| Local model and project files | Juniper Retest used Qwen3 0.6B Q8_0 on the Mac to read a newly created Markdown file and return its unique token. |
| Editor, Markdown and Quick Open | Opened the file from Files, verified its heading and text in the rendered preview, then reopened it with a filename and line number in Quick Open. |
| Integrated terminal | Opened a real zsh session, wrote a QA marker from that terminal, confirmed the exact bytes independently and closed the terminal tab. |
| Bot connections and keyboard focus | Connect apps opened Rowan’s profile with the chooser focused. The native picker saved the selected QA form’s bundle ID. Closing Conversation details returned focus to its button. |
| Activity, Library and appearance | Activity showed the connected app. Rowan’s empty Library explained which files would appear. The Appearance control saved the graphite-and-violet dark theme and returned to the bot conversation. |

[Profile migration and recovery results](profile-upgrade.md)

The same conversation was captured at 1,380 × 920 before the update and in the first optimized 2.8.0 Mac build with the supplied theme. Both screenshots use a disposable project. [Earlier light appearance](bots-before.jpg) · [Updated dark appearance](../../images/bots-2.8.png)

The signed local package, installed digest, runtime and rollback checks are recorded in the [final Mac package report](mac-package.md). The application uses ad-hoc signing. macOS can bind device-control access to a particular executable identity, so installing different bytes may require reselecting the application in Privacy & Security.

## Local acceptance notes

Calculator changed its keypad layout after the first digit was entered. ShadowCode rejected a stale Add target and accepted the updated control. Four individually approved commands produced 7 + 8 = 15 in Calculator. Freshly inspected controls also accepted the plain-English requests to press Percent and Equals. Calculator showed 0.15. A denied second Percent press left that value in place. The small model reported the equivalent expression 15% when asked to read the numeric field.

The 2.7.1 feature baseline ran 95 native test executables. It recorded 1,205 passes, 332 failures and 20 ignored tests. All 332 failures matched an earlier baseline by name. Of those, 313 explicitly reported port, permission or nested sandbox restrictions. The other 19 depended on socket-backed fixtures by source inspection. CI results and new candidate evidence are recorded separately.

Use **Settings → Your data** to back up or inspect a profile before replacing the app. An ad-hoc Mac binary can require refreshing its existing device-control grant after its signature changes. See [data and recovery](../../DATA.md) and [connected-app controls](../../API_CONTRACT.md#bots).
