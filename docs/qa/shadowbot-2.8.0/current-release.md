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

`bash -n scripts/install-macos.sh` and `bash scripts/test-install-macos.sh` passed on arm64 macOS 27.2.1. The 18 installer invocations use real ad hoc signed bundles, copy them with ditto and run the system signature verifier. The downloads, mounts and process-enumeration outcomes are controlled fixtures.

## Rollback and baseline

The privately retained rollback bundle passed strict signature verification and matched the installed executable digest above. The normal live-service backup command returned a permission error. A read-only SQLite online snapshot fed the same native backup implementation used by Settings. Its versioned backup contained schema 28 history and the app settings. The installed executable's `restore` dry run verified the manifest, payloads and restorable state. The backup excluded account keys and pairing secrets. The Mac preferences and window position were copied and compared; one WebKit local-storage database passed a separate snapshot and integrity check. All private rollback material lives outside Git.

The isolated renderer previously passed a custom directory that WKWebView ignores. The locked Wry implementation then selected the default website data store, allowing explicit profiles to share browser drafts. Default launches now retain their existing store. Explicit profiles use a named store on macOS 14 and later and an ephemeral store where named storage is unavailable. Three regression tests exercised XDG configuration/data/state overrides, cache-only and relative overrides, stable identity on reopened directories, independent and recreated profiles, default launches and compatibility fallback. The underlying native database continues to use the explicit profile. [Tauri WebView storage API](https://docs.rs/tauri/2.11.6/tauri/webview/struct.WebviewWindowBuilder.html#method.data_store_identifier)

The baseline used a deterministic 12,000-row, 3,293,184-byte SQLite fixture with two warm-up runs. The installed program's 20 invocations had median/p95 of 9.92/11.00 ms for `--version` and 78.74/110.96 ms for a full CLI database snapshot. Every output passed SQLite integrity and row-count checks. Acceptance targets for the paired comparison are a warm median below 100 ms for CLI startup and p95 below 250 ms for this snapshot. These operations exercise process startup and the backup path.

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

The packaging script verifies the embedded signature. Ad hoc signing is the established local distribution identity and provides no Apple notarization. The version tag workflow qualifies both Linux architectures and submits its artifacts to a protected signing environment. The trust policy on the base revision covers releases through 2.7.1. The reviewed trust extension, portable builds, final checks and the repository’s publication workflow must be verified for the exact revision before publishing 2.8.0. [Tauri macOS signing](https://v2.tauri.app/distribute/sign/macos/) · [Release procedure](../../RELEASING.md)
