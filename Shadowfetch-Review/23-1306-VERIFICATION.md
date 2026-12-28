# ShadowCode 3.0.2 (1306) · Mac arm64 · 28 December 2026

**VERIFICATION INCOMPLETE** · The signed app is available as a GitHub recovery draft. No public release or merge.

Source 0a916b160f23d19bf4993d0b29e94bc47e586132, clean checkout. [Checks run](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/52224759466) passed 10/10. The Mac engine executed 866 and skipped 30. Queue and long export each passed in separate targeted runs. Each app style executed 374 and skipped six. The Mac assembly and startup check, UI, packaging scripts, change detection, two Linux dry runs and Flatpak also passed. No CI failure or unresolved review thread at inspection. One round on this exact commit.

Local distribution build took 111 seconds with Swift 6.4. Developer ID signatures, timestamps and hardened runtime passed for the app and both helpers. All three signed hashes matched the pre-upload build receipt and its metadata matched the app. Xcode Developer ID upload and notarized export succeeded. Entitlements matched. On ZIP extraction the stapled ticket validated, Gatekeeper accepted the app, all resources and three executable UUIDs matched, and the package verified with 19 third-party license texts. An independent reviewer re-extracted the archive, verified SHA-256, embedded revision, signature, ticket, Gatekeeper, notices, and absence of review records. The production app was never launched.

ShadowCode-3.0.2-1306.zip SHA-256 is fac56795b99d71051f656e69ce3fc9a305cc1b5dfe9b68f3505cd2edc85a5814. Keep the signing receipt and Apple submission metadata private.

The local board preflight detected a competing Swift test workload. The prior scq08 failure belongs to build 1300. Use a new scope on the exact 1306 source with updated contributor exclusions. Complete three clean passes, eight active hours, live assistive technology and real workflow checks, independent clean installation and upgrade from 1249 on another authorized Mac, register reconciliation and fresh board votes before release. No new score or formal defect closure. Do not infer these checks from notarization. Preserve the original tested commit when qualifying any merge.

## GitHub recovery check · V2

Build 1306 is preserved as a GitHub release draft with the notarized Mac ZIP, a full Git bundle of the tested revision and their two SHA-256 files. It is accessible to repository maintainers with release access. The public download remains 1249 at this check. Never place private Apple receipts or personal libraries in release assets.

I downloaded all four assets through GitHub into an empty folder. The ZIP and checksum were byte-identical to the originals. After extraction, the app and its helpers passed signature and runtime checks, 19 third-party texts passed the bundle check, the stapled ticket validated and Gatekeeper accepted the build. The embedded commit matched a separate full clone from GitHub.

The downloaded source bundle had SHA-256 `94d73fd86d7bf10379be8be067c93b16afe512a59d486b9c0eb6183623a4c035`. An offline clone from it passed Git object verification and matched the direct clone across all 1,802 tracked files, with 1,306 reachable commits. Follow the [recovery instructions](../docs/RELEASING.md#recover-a-source-checkout).

An independent install check used the previous GitHub archive and the new signed archive in disposable folders. Clean placement and replacement from 1249 to 1306, back to 1249, and again to 1306 preserved both generations' bytes, modes and signatures. This verifies package exchange only. The signed production app was never launched. A personal library backup is separate from code recovery.

I rebuilt an isolated arm64 Release test app directly from the downloaded Git bundle in a new build root. The build downloaded the pinned llama.cpp source at 9a576d6078994d9aa1af51e33daaa3bba677a5b2. It used the Mac's existing developer tools. CMake reported missing ccache, OpenMP and web UI assets. The native app disables the runtime web UI. The installer verified the staged test app and its clean 1306 receipt. The launch check opened a fresh library and stayed running through the five-second observation window. Build, install and launch took 198 seconds together. This was a functional restore check, not an isolated speed benchmark.
