# ShadowBot release and installer verification

## Candidate provenance

December 2, 2026. The starting revision was `a58628b64809227bc602b633e94e0d1ad04ca9e0`. The existing Apple Silicon installation reported 2.8.0, bundle ID `com.shadowfetch.shadowcode` and a Monterey 12.0 deployment floor. Its executable SHA-256 was `a154c14ca4c055a4b6670825b40b2855b88f86f84ed04d8ad82719ac2a1cb8f1`, identical to the archived local release build. The ad hoc signature with hardened runtime passed `codesign --verify --deep --strict`. These properties distinguish the installed candidate from the public 2.7.1 release. [Published releases](https://github.com/ShadowfetchStudio/ShadowCode/releases)

## Installer regression

The old macOS installer reported success when the CLI destination was an existing directory. The system link command created a nested link inside that directory. A CLI installation error after the bundle swap could also occur after deletion of the previous bundle.

The installer now checks the staged bundle identifier, executable name, requested version and strict code signature. It stages the command link in its destination filesystem, preserves existing regular files and directories, and retains the old bundle until the link has been published. A failed link swap restores the original bundle or the original empty application destination.

| Check | Evidence |
| --- | --- |
| Baseline reproduction | With a temporary directory at the expected CLI path, the old installer exited zero and left the command unusable. |
| Package identity and integrity | A signed fixture with a different version and one modified after signing were rejected before activation. |
| Existing app and active work | A different bundle identifier was refused. The installer refused an active process and two process-enumeration failures. It also checks the executable by file identity. A real macOS check found a running process started through a different symlink name and confirmed it became idle after exit. |
| Existing files, directories and links | CLI collisions with regular files, directories or links to other programs were refused and the original installation was retained. An older ShadowCode bundle link could be updated. |
| Rollback | Injected failures during the bundle move and command-link move restored the old generation. When the rollback move itself failed, the previous bundle remained available in the private staging folder. A first-install link failure left the application destination empty. |
| Interruption and filesystem changes | A directory appearing just before link publication retained its contents and caused rollback. Termination immediately after atomic link publication left the new bundle and link usable. |
| Normal upgrade | The replacement executable was reachable through the published link, the installer released its lock, and neighboring files retained their contents. |

`bash -n scripts/install-macos.sh` and `bash scripts/test-install-macos.sh` passed on arm64 macOS 27.2.1. The initial 18 installer invocations used real ad hoc signed bundles, copy them with ditto and run the system signature verifier. The downloads, mounts and process-enumeration outcomes are controlled fixtures. The final standalone installer passed 27 cases, including competing regular files and directories, interrupted rollback and an unavailable system rename API. [Final installer verification](installer-concurrency.md)

## Rollback and baseline

The privately retained rollback ZIP was extracted outside the synced Documents folder. Its bundle passed strict signature verification and matched the installed executable digest above. The normal live-service backup command returned a permission error. A read-only SQLite online snapshot fed the same native backup implementation used by Settings. Its versioned backup contained schema 28 history and the app settings. The installed executable's `restore` dry run verified the manifest, payloads and restorable state. The backup excluded account keys and pairing secrets. The Mac preferences and window position were copied and compared; one WebKit local-storage database passed a separate snapshot and integrity check. All private rollback material lives outside Git.

The isolated renderer previously passed a custom directory that WKWebView ignores. The locked Wry implementation then selected the default website data store, allowing explicit profiles to share browser drafts. Default launches now retain their existing store. Explicit profiles use a named store on macOS 14 and later and an ephemeral store where named storage is unavailable. Three regression tests exercised XDG configuration/data/state overrides, cache-only and relative overrides, stable identity on reopened directories, independent and recreated profiles, default launches and compatibility fallback. The underlying native database continues to use the explicit profile. [Tauri WebView storage API](https://docs.rs/tauri/2.11.6/tauri/webview/struct.WebviewWindowBuilder.html#method.data_store_identifier)

The baseline used a deterministic 12,000-row, 3,293,184-byte SQLite fixture with two warm-up runs. The installed program's 20 invocations had median/p95 of 9.92/11.00 ms for `--version` and 78.74/110.96 ms for a full CLI database snapshot. Every output passed SQLite integrity and row-count checks. Acceptance targets for the paired comparison are a warm median below 100 ms for CLI startup and p95 below 250 ms for this snapshot. These operations exercise process startup and the backup path.

## Packaged Apple Silicon qualification

The production-path local QA archive was built from commit `d4e36c1579af6393ed8ca1f1ab7abc9f11a8749e`, tree `1fa0b77cdb4129583c56a985ab0a99972d1814ea`. The official app-bundle target compiled the optimized application in 5 minutes 31 seconds. The SHA-256 of the 41,963,007-byte ZIP was `55d422210255895bb247924a914d8ba48a3e96c867d5f704ac2d3bf07f74d858`. The extracted 109,067,410-byte bundle passed strict deep signature verification. Its executable SHA-256 was `2ae06cb8a07c2b86fd7e453670a42be9c6da487e8d22880caf7a81afb5281a0f` and CDHash was `656fd7eb24d1def7213ffe5dd54169fda801b07a`. All 24 Mach-O images were arm64, declared macOS 12.0 and linked only to bundle-relative or system libraries. The extracted executable contained the requested source commit. The production renderer check also found no test transport or fake engine code.

| Paired workload, 20 samples per executable | Installed baseline, median / p95 | Extracted d4e36c1, median / p95 |
| --- | --- | --- |
| Warm CLI version | 9.16 / 10.72 ms | 9.42 / 11.00 ms |
| 12,000-row database snapshot | 23.72 / 31.41 ms | 22.59 / 27.20 ms |

The paired benchmark used the same Mac mini, two warm-up rounds and interleaved execution ordered with seed 280. Every 3,293,184-byte SQLite snapshot retained all rows and passed an integrity check. These paired measurements meet both acceptance targets. The figures in the baseline section came from a separate, earlier workload window.

The extracted executable inspected and restored the historical 1.0.0 schema-27 fixture, then migrated it to 28 at first open. All five original session IDs were preserved and SQLite returned `ok`. The signed package's CPU inference libraries and the real Qwen3-0.6B Q8_0 model reproduced eight baseline tokens at 100.47 tokens/second in a direct native C API probe with a two-thread limit. The managed bot flow uses additional local services. One offline packaged task on an isolated project returned `Operation not permitted (os error 1)` before it could generate a reply. The host refused local endpoints.

A launch with an explicit disposable profile returned LaunchServices error `-10827`. An independently extracted, byte-identical backup of the existing installation returned the same error. Direct GUI execution failed at macOS application registration. No process started from the verified candidate path. The active installed application continued running from `/Applications/ShadowCode.app`. The UI report records visual coverage of the original native application and the changed renderer separately. [UI verification](current-ui.md)

The workspace's synced Documents folder attaches File Provider and Finder metadata to generated `.app` directories, invalidating strict signing. The release was signed and extracted in a private, unsynced output directory. The local QA ZIP was preserved in Documents and passed independent archive verification. The system verified a historical official DMG's checksums, while mounting that same image returned `Device not configured`. The installation sequence below uses the release downloaded from GitHub.

The fixture-only qualification head `12c79078c714e7b5fc5e1c761cedb28197a14555`, tree `d92a347da58c58317a7333420b37a6d393ca19b6`, also received a fresh optimized build (4 minutes 29 seconds). The 41,959,118-byte local ZIP SHA-256 was `cb356b44c3ecf1b20c6cb86bc8ca6ffc193fe37eeaa297869b1b334c6ec8ce3b`. The extracted executable SHA-256 was `3fb2e07858fb57d3cd5ed8f6ed16f2c4832ab2f4ce0193fd380292cef6153f23`, with CDHash `c9d76d95d1c4e4cf2d0f74ed359def6082ea895d`. The identifiers, signature, 24 binaries, deployment floor, dependencies and five-session restore passed again. The packaged CPU libraries reproduced the same eight output tokens (107.19 tokens/second). In another 20 paired runs, baseline/candidate CLI medians were 7.53/7.92 ms and p95s 8.26/8.76 ms. Snapshot medians were 40.62/39.09 ms and p95s 61.58/62.49 ms. Each snapshot passed the same integrity checks. The local bundle is available independently of the GitHub-built disk image.

## Dependency and platform review

The desktop manifest now requires Tauri 2.11.6 or later on its compatible major; the web build requires Vite 7.3.8 or later on its compatible major. Their previous declaration permitted Tauri 2.0 and Vite 7.1.5 respectively. Both lockfiles were already resolving to the patched versions. The revised minimums exclude older affected resolutions without changing the versions delivered in this build.

| Surface | Locked build and decision |
| --- | --- |
| React / React DOM | Both lock to 19.3.0 on the current documented stable minor. [React versions](https://react.dev/versions) |
| Tauri | Core 2.11.6 and JS API 2.11.1 share the required minor. The core includes the published Fetch IPC and origin-check patches. Moving to the 2.13 line requires synchronized packages, new crate downloads, notices and independent checks on all three operating systems. The available Cargo archive contains only core 2.11.6. [Release index](https://v2.tauri.app/release/) · [Version compatibility](https://v2.tauri.app/develop/updating-dependencies/) · [Fetch advisory](https://github.com/tauri-apps/tauri/security/advisories/GHSA-w28w-mhc8-qvjv) · [Origin advisory](https://github.com/tauri-apps/tauri/security/advisories/GHSA-7gmj-67g7-phm9) |
| Vite | The 7.3.8 lock contains the November critical dev-server fix. Vite continues important and security backports to 7.3. Moving the existing manual chunks, worker and explicit Safari 15 target to Vite 8 requires testing the new Rolldown output on the oldest supported WebKit. [Release policy](https://vite.dev/releases) · [Migration](https://vite.dev/guide/migration) · [November advisory](https://github.com/vitejs/vite/security/advisories/GHSA-p4f5-76q4-ffq7) |
| Native compiler, SDK and runtime | Build with the repository's pinned Rust 1.95.0, the macOS 27 SDK from Xcode 27.1, and a 12.0 deployment target. Preserve the Metal/CPU runtime revision `18f9f7bef960b76b693d8dcbb33cbbd6148c1631` and its notices. Changing it requires GGUF, Metal, Vulkan and CPU qualification. [Previous compatibility evidence](dependencies.md) |
| Supply-chain audit | The frozen Cargo lock was compared against all 1,576 records at RustSec advisory database revision `9f3c50ad`. The security review records 11 unmaintained notices, the existing verified GLib backport and no outstanding vulnerability-class matches. The test dependency `ws` was updated from 8.21.3 to 8.23.0 and passed a clean locked offline install. Registry DNS blocked a comprehensive current npm production advisory scan. [Advisory verification](current-security.md) |

## Distribution gates

The updated npm manifest and lock passed a clean offline `npm ci` against an empty installation directory (254 packages in 12 seconds). Cargo accepted the manifest under `cargo metadata --offline --locked`. The macOS packaging notice generator collected 620 host dependencies. Eight repository credential-scanner fixtures passed. The native Linux release-authentication suite needs its Ubuntu runners; Apple's Bash 3.2 lacks the associative arrays used by the Linux verifier.

All 26 optimized desktop unit tests passed on macOS 27.2.1. A separate probe constructed real named and ephemeral WebKit stores, confirmed that independent identifiers stayed distinct and that reopening a named identifier retained it. No test web page was loaded. The locked Linux backend uses WebKitGTK’s website-data directory API. The macOS store selection is compiled only on macOS, with a runtime availability check for version 14.

An isolated one-file DMG probe failed because the host sandbox prevented Apple's disk-image service from starting `hdiejectd`. The supported `SHADOWCODE_MACOS_BUNDLES=app` variant builds the application separately from a DMG. System Applications and the existing app bundle are outside the local process's write permissions.

The packaging script verifies the embedded signature. Ad hoc signing is the established local distribution identity and provides no Apple notarization. The version tag workflow qualifies both Linux architectures and submits its artifacts to a protected signing environment. The trust policy on the base revision covers releases through 2.7.1. The owner [reviewed and approved the one-line key extension](https://github.com/ShadowfetchStudio/ShadowCode/pull/23#issuecomment-7362508826). The policy branch needs the qualified base for its Linux x86 build. The exact reviewed tooling pin, tag permission, protected signing approval and published assets must be verified for 2.8.0. [Tauri macOS signing](https://v2.tauri.app/distribute/sign/macos/) · [Release procedure](../../RELEASING.md)

## Download and activation on the release Mac

The stable macOS workflow uploads an Apple Silicon disk image named `ShadowCode_2.8.0_aarch64.dmg` and a checksum file named `ShadowCode_2.8.0_macos.sha256`. The reusable workflow attests the disk image. A PR rehearsal makes its DMG available for seven days as the Actions artifact `macos-dmg-aarch64`. A PR build embeds GitHub's temporary merge revision. The checksum and provenance jobs run on the tagged workflow. [macOS workflow](../../../.github/workflows/release-macos.yml) · [GitHub artifact downloads](https://docs.github.com/en/actions/how-tos/manage-workflow-runs/download-workflow-artifacts) · [GitHub CLI attestation verification](https://cli.github.com/manual/gh_attestation_verify)

1. After merge, confirm the intended version and exact commit in the published GitHub release. Download the Apple Silicon image and checksum file from that release. Compare the image's SHA-256 with its exact filename entry. Verify the GitHub provenance, then run `hdiutil verify ShadowCode_2.8.0_aarch64.dmg`.
2. Save active work, refresh **Settings › Your data › Back up now** if the profile has changed, and quit all ShadowCode windows and CLI workers. Retain the previous bundle and its matching data backup.
3. Mount the verified DMG and copy **ShadowCode.app** into **Applications** in Finder, choosing **Replace**. Compare the installed executable's SHA-256 with the one in the mounted, verified DMG. Verify the installed signature with `codesign --verify --deep --strict /Applications/ShadowCode.app`. Launch **Applications › ShadowCode** and verify the existing project, selected model and bot history. A repository-built local ZIP is separate QA evidence and has its own digest.
4. For rollback after making new changes, first save a fresh data backup. Quit the candidate, extract the retained original ZIP outside File Provider storage, verify the original signature and digest, and replace the app in Finder. Use the old app's **Your data › Restore** with the matching retained pre-update backup before editing bots. Both builds report version 2.8.0 and schema 28. The earlier profile serializer drops the later structured knowledge and procedure fields when it rewrites a bot.

For the stable artifact, run the following in the download directory after `v2.8.0` has been published and its commit has been verified.

```sh
gh attestation verify ShadowCode_2.8.0_aarch64.dmg \
  --repo ShadowfetchStudio/ShadowCode \
  --signer-workflow ShadowfetchStudio/ShadowCode/.github/workflows/release-macos.yml \
  --source-ref refs/tags/v2.8.0
```

## Public publication and Mac activation receipt (2026-12-03)

- **GitHub release:** [v2.8.0](https://github.com/ShadowfetchStudio/ShadowCode/releases/tag/v2.8.0), published at `2026-12-03 16:14:26 UTC` (27 assets, non-draft, non-prerelease, resolved by `releases/latest`).
- **Source and tag:** annotated tag `v2.8.0` peeled to `935398e0887abc584c4a74c0979b56052643ce28` ([release workflow run 47131765790](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/47131765790), attempt 1 — all platform builds, protected `sign`, `publish`, and `apt-repository` jobs passed).
- **APT repository:** `InRelease` published at `2026-12-03 16:28:29 UTC`; live `amd64` (`1a6191f34ccd85de2a40747c5939b5817f5f8d367d941a84ac0773aa4bd1ec22`) and `arm64` (`661c5b41b44eefbd1c45135befab0d2cc82f4abd623d6739675526b65a7ae380`) pool `.deb` hashes match the public GitHub release assets byte-for-byte.
- **Verified Apple Silicon DMG:** `ShadowCode_2.8.0_aarch64.dmg` SHA-256 `7e6a6d93d2f46a5b4d177bb3f1b015f12a0b5dbfe6a510ee15b8f71439fb6a58` matched `ShadowCode_2.8.0_macos.sha256` and passed `gh attestation verify` against `refs/tags/v2.8.0` (`.github/workflows/release.yml` / `.github/workflows/release-macos.yml`).
- **Installed application:** `/Applications/ShadowCode.app` (`com.shadowfetch.shadowcode`, version `2.8.0`, embedded revision `935398e0887abc584c4a74c0979b56052643ce28`). Strict code signature verification (`codesign --verify --deep --strict`) passed before and after replacement. The installed and running executable SHA-256 (`8ae5c64a7abe1113f8ce943ea7fc1bdd48cf42c0b330ffb92d8844cd3b59a13d`) matched the mounted release DMG binary byte-for-byte; `ShadowCode 2.8.0` launched cleanly and SQLite profile integrity checked `ok`.
- **Rollback availability:** a verified pre-activation backup of the prior application bundle (`a154c14ca4c055a4b6670825b40b2855b88f86f84ed04d8ad82719ac2a1cb8f1`) and SQLite state (secrets excluded) is retained outside Git in the local rollback directory.
