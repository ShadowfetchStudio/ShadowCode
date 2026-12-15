# Third-party notices: ShadowCode for Mac

ShadowCode is licensed under the Apache License 2.0 (`LICENSE` at the repository root).
The Mac app bundles the following third-party material. Each license text ships in
`ShadowCode.app/Contents/Resources/Licenses/`.

| Component | Used for | License | Copyright | License file in the app |
|---|---|---|---|---|
| llama.cpp (ggml), b13331, commit 9a576d6078994d9aa1af51e33daaa3bba677a5b2 | `Contents/Helpers/llama-server`, the local model runtime (Metal) | MIT | The ggml authors | `llama.cpp-LICENSE.txt` |
| Hermes Agent icon (`assets/icon-master.svg`, `icon-master-dark.svg`, hermes-agent v1.0.1) | Hermes avatar | MIT | Copyright (c) 2025 Nous Research | `Hermes-Agent-LICENSE.txt` |
| OpenClaw "Molty" mark (`apps/macos/Icon.icon/Assets/molty.svg`, openclaw v2026.12.8) and its icon.json tile colour and scale | OpenClaw avatar | MIT | Copyright (c) 2026 OpenClaw Foundation | `OpenClaw-LICENSE.txt` |

The Hermes and OpenClaw marks are used unmodified and only to identify those agents. Their
use does not imply endorsement by Nous Research or the OpenClaw Foundation. Provenance and
checksums: `macos/Resources/AgentArt/ATTRIBUTION.md`.

The Muse, Dot and Grok avatars and the ShadowCode app icon are original artwork drawn in
code for ShadowCode (`macos/Sources/ShadowCodeApp/Art/`), not official logos.

Local models are not bundled. A model the user downloads or imports keeps its own license,
which ShadowCode shows before the download (for example Apache-2.0 for Qwen3 4B Instruct and
for Muse Glimmer 30B Heretic).

Agents themselves (Hermes Agent, Grok Build, OpenClaw, Muse Code) are separate programs the
user installs; ShadowCode does not bundle them.
