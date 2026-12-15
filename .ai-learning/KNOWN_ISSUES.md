# Known issues (found during the 2026-12-15 audit; nothing fixed yet)

1. `.cargo/config.toml` sets `GGML_AVX/AVX2/FMA/F16C=ON` for every target.
   They are x86-64 flags for whisper.cpp; on arm64 macOS they are not
   meaningful. Gate them by target when the build is reworked.
2. Integration tests `tests/data_care.rs` and `tests/qualification_real.rs`
   spawn `../../target/debug/shadowcode` (the Tauri desktop binary) relative
   to the repo, ignoring `CARGO_TARGET_DIR`. With build output outside the
   repo they cannot find it.
3. The only `shadowcode` executable is the Tauri crate (`src-tauri`); the CLI
   (`cli::run`) cannot be built without Tauri/WebKit. A headless binary
   needs its own target.
4. API keys default to `secrets.env` (plaintext, mode 600). The Keychain is
   opt-in per key.
5. Local-model recommendation treats GPU memory and RAM as separate pools;
   on Apple silicon both come from unified memory. Not measured on arm64.
6. Redaction's high-entropy rule masks macOS temporary paths
   (`/var/folders/...`), noted upstream in `docs/MACOS_PORT_ESTIMATE.md`.
7. Remote access serves the React bundle that Tauri embeds; without Tauri
   there is no web UI to serve.
8. `updates.rs` checks the deleted GitHub repository for releases.
9. Upstream QA reports (read from `ssh omarchy`, Linux distro team) on the
   Tauri window: first run forces the light theme and overwrites `ui.theme`;
   WebKitWebProcess idles at 120–180 % CPU without a DRM render node; the
   window opens larger than a 1366x768 work area and restores an oversized
   saved size. These are window-layer bugs, not engine bugs.
10. The 2.2.0-era macOS attempt on the iMac is the same Tauri app built for
    Intel macOS; its log shows a local model taking 402 s to first text on
    the Intel GPU. No native Swift code exists there.
