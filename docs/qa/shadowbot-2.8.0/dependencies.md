# ShadowCode dependency and platform compatibility review

Reviewed on December 1, 2026, against the published v2.7.1 tag at `f42063df` and the local 2.8.0 candidate. Release-number edits in the candidate update ShadowCode’s own package records. The selected third-party package versions match v2.7.1. The Mac ran macOS 27.2.1, Xcode 27.1, SDK 27.0, Node 24.22.1 and npm 11.19.1.

## Platform behavior corrected

The macOS package promises Monterey 12.0. The installed 2.7.1 feature build’s property list and all 24 arm64 Mach-O files declared a 12.0 minimum. Tauri uses the system WebKit on this platform. WebKit introduced `Array.prototype.at` and `Object.hasOwn` in Safari 15.4, which shipped in Monterey 12.3. The preceding UI build used Vite’s default target of Safari 16. The transcript code called `result.at(-1)` on its first event and the bundled Markdown parser used `Object.hasOwn` in both renderer and worker. In a JavaScript realm with the two later built-ins removed, the original transcript implementation threw “result.at is not a function”. [Apple Safari 15.4 release notes](https://developer.apple.com/documentation/safari-release-notes/safari-15_4-release-notes) · [WebKit feature changes](https://webkit.org/blog/12445/new-webkit-features-in-safari-15-4/) · [Tauri webview versions](https://v2.tauri.app/reference/webview-versions/)

The candidate explicitly targets Safari 15 for emitted JavaScript while retaining Chrome 107, Edge 107 and Firefox 104. It initializes the two missing language APIs in the renderer and Markdown worker and preserves native implementations where present. All 13 targeted tests passed and TypeScript passed. A fresh build’s actual worker parsed emphasis and a link in a realm with both APIs initially absent. The old-engine probe simulates the relevant APIs. Actual boot, CSS layout, and WebKit rendering on Monterey still need a Monterey machine. Apple documents support for macOS 12 deployments using Xcode 27.1. [Apple Xcode deployment targets](https://developer.apple.com/xcode/system-requirements)

## Version and provenance decisions

| Component | Locked version | Official comparison | Decision and evidence |
| --- | --- | --- | --- |
| React and React DOM | 19.3.0 | Current documented stable release is 19.3.0. | Keep the matching pair. The October server-function advisories list React server-DOM packages. None of those packages are in the UI lock. [Versions](https://react.dev/versions) · [Upstream advisories](https://github.com/react/react/security/advisories) |
| Tauri | Rust core 2.11.6, build 2.6.3, runtime 2.11.3, runtime-wry 2.11.4, JS API 2.11.1 and JS CLI 2.11.5 | The official release index lists core, API and CLI 2.13.0 on November 28. | Keep the current matching core/API minor for this candidate. The 2.13 core crate and CLI tarball are absent from the checked offline caches. Upstream requires the JS API and Rust core to share the minor version. A coordinated update needs ordinary dependency resolution, notices and multi-platform packager qualification. The locked core reaches the patched version for the September Fetch IPC advisory and the earlier May advisory. [Tauri releases](https://v2.tauri.app/release/) · [Dependency compatibility](https://v2.tauri.app/develop/updating-dependencies/) · [September advisory](https://github.com/tauri-apps/tauri/security/advisories/GHSA-w28w-mhc8-qvjv) · [May advisory](https://github.com/tauri-apps/tauri/security/advisories/GHSA-7gmj-67g7-phm9) |
| Vite and React plugin | 7.3.8 and 5.2.0 | Vite publishes regular patches for 8.4 and backports important fixes to 7.3. Current 8.4.0 introduces a different bundler from 7 and its default browser floor is higher. | Keep the supported 7.3 line and fix the observed platform target. The local cache has Vite 7.3.8 and 8.3.8 only, and plugin-react 5.2.0 only. A major migration needs the new bundler’s worker, manual chunking and WebKit output verified. The October middleware advisory lists a 7.3.7 fix. The other October advisory reviewed targets portions of 8.2 and 8.3. [Release policy](https://vite.dev/releases) · [Migration](https://vite.dev/guide/migration) · [Middleware advisory](https://github.com/vitejs/vite/security/advisories/GHSA-9jrq-w75r-8gcw) · [Wasm advisory](https://github.com/vitejs/vite/security/advisories/GHSA-vfpm-58rq-9qcg) |
| Rust | Build toolchain 1.95.0 and workspace minimum 1.95 | The official stable release notes list 1.100.1 on November 27. | Keep the existing compiler for this release reproduction. The project-specific Rust installation contains only 1.95.0. Raising the compiler minimum changes the build contract. A second CI compiler lane can qualify the newer toolchain while retaining the existing minimum. [Rust release notes](https://doc.rust-lang.org/releases.html) |

The ten selected npm tarballs, including React/DOM, TypeScript, Vite, plugin-react and both Tauri JS packages, verified against their SHA-512 lock integrities in npm’s local content-addressed cache. All four selected Tauri crates verified against their SHA-256 entries in Cargo.lock. This checks the cached bytes against the published-project pins. It does not authenticate the upstream signing identity. The project’s used local Rust registry archive cache contains only the current versions of these four Tauri crates.

The offline production npm audit returned no listed advisories. Its database freshness could not be established. No local Cargo advisory database or cargo-audit executable was present in the paths checked. Neither observation establishes a comprehensive current transitive security audit.

The Alpine Linux builder moved its existing libxml2 2.13.9 pin from revision r1 to r2 on x86-64. ARM64 already selected r2. Both v3.21 architecture indexes list the replacement from the same aports revision.

## Checks to reproduce

The targeted UI checks below run from `ui/`.

```sh
npm run typecheck
npm run test -- --run src/lib/webviewCompat.test.ts src/lib/jobEvents.test.ts src/components/Markdown.worker.test.tsx
npm run build
npm audit --offline --omit=dev --json
```

Use `xcrun vtool -show-build` on the installed Mach-O files and read `LSMinimumSystemVersion` in the bundle property list to check native deployment floors. The UI target lives in `ui/vite.config.ts`. The compatibility entry is imported by both `ui/src/main.tsx` and `ui/src/workers/markdown.worker.ts`.
