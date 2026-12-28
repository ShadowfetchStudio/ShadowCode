# Third-party notices: ShadowCode for Mac

ShadowCode is licensed under the Apache License 2.0 (`LICENSE` at the repository root).
The Mac app bundles the following third-party material. Each license text ships in
`ShadowCode.app/Contents/Resources/Licenses/`.

| Component | Used for | License | Copyright | License file in the app |
|---|---|---|---|---|
| llama.cpp (ggml), b13331, commit 9a576d6078994d9aa1af51e33daaa3bba677a5b2 | `Contents/Helpers/llama-server`, the local model runtime (Metal) | MIT | The ggml authors | `llama.cpp-LICENSE.txt` |
| YaRN, inside llama.cpp | Rotary embedding scaling | MIT | Copyright (c) 2023 Jeffrey Quesnelle and Bowen Peng | `YaRN-LICENSE.txt` |
| ggllm.cpp, adapted in llama.cpp | Tokenizer | MIT | Copyright (c) 2023 cmp-nct and Georgi Gerganov | `ggllm.cpp-LICENSE.txt` |
| nlohmann/json, inside llama.cpp | JSON in `llama-server` | MIT | Copyright (c) 2013-2025 Niels Lohmann | `nlohmann-json-LICENSE.txt` |
| cpp-httplib, inside llama.cpp | the local HTTP server in `llama-server` | MIT | Copyright (c) 2017 yhirose | `cpp-httplib-LICENSE.txt` |
| Wuffs, inside llama.cpp | image decoding in `llama-server` | MIT or Apache-2.0 | Copyright 2023 The Wuffs Authors | `Wuffs-LICENSE.txt` |
| xxHash, inside llama.cpp | hashing in `llama-server` | BSD-2-Clause | Copyright (c) 2012-2021 Yann Collet | `xxHash-LICENSE.txt` |
| rotate-bits, inside llama.cpp | hashing in `llama-server` | MIT | Copyright (c) 2021 William Casarin | `rotate-bits-LICENSE.txt` |
| miniaudio, inside llama.cpp | audio decoding in `llama-server` | Public domain or MIT-0 | Copyright 2026 David Reid | `miniaudio-LICENSE.txt` |
| subprocess.h, inside llama.cpp | helper processes in `llama-server` | Public domain (Unlicense) | sheredom | `subprocess.h-LICENSE.txt` |
| llamafile matrix code (`sgemm.cpp`), inside llama.cpp | CPU arithmetic in `llama-server` | MIT | Copyright 2024 Mozilla Foundation | `llamafile-sgemm-LICENSE.txt` |
| Hermes Agent icon (`assets/icon-master.svg`, `icon-master-dark.svg`, hermes-agent v1.0.1) | Hermes avatar | MIT | Copyright (c) 2025 Nous Research | `Hermes-Agent-LICENSE.txt` |
| OpenClaw "Molty" mark (`apps/macos/Icon.icon/Assets/molty.svg`, openclaw v2026.12.8) and its icon.json tile colour and scale | OpenClaw avatar | MIT | Copyright (c) 2026 OpenClaw Foundation | `OpenClaw-LICENSE.txt` |
| OpenCode logo (`opencode-logo-dark-square.svg`, `opencode-logo-light-square.svg`) | OpenCode in the agent directory | MIT | Copyright (c) 2025 opencode | `OpenCode-LICENSE.txt` |
| Pi logo (`pi-logo.svg`) and its macOS icon definition (`icon.json`) | Pi in the agent directory | MIT | Copyright (c) 2026 Earendil Inc. | `Pi-LICENSE.txt` |
| OpenHands app icon (`public/favicon.svg`) | OpenHands in the agent directory | MIT | Copyright (c) 2025 OpenHands contributors | `OpenHands-LICENSE.txt` |
| Open Interpreter site icon (`icon.svg` from www.openinterpreter.com; the repository has no logo file) | Open Interpreter in the agent directory | Apache-2.0 (project licence; the site icon carries no separate licence) | Open Interpreter | `OpenInterpreter-LICENSE.txt` |
| goose desktop icon (`ui/desktop/src/images/icon.svg`) | goose in the agent directory | Apache-2.0 | Copyright 2024 Block, Inc. | `Goose-LICENSE.txt` |
| nanobot mark (`images/nanobot_mark.svg`) | nanobot in the agent directory | MIT | Copyright (c) 2025-present Xubin Ren and the nanobot contributors | `Nanobot-LICENSE.txt` |

The build copies the llama.cpp texts from the pinned source and stops if one is missing or empty.
`llama-server` also contains SHA-1 code by Steve Reid and SHA-256 code by Igor Pavlov, both public
domain. The pinned source credits two additional projects in ggml/src/ggml-cpu/ops.cpp and
src/llama-vocab.cpp. Resources/RuntimeLicenses supplies their MIT texts from the
[YaRN license](https://github.com/jquesnelle/yarn/blob/master/LICENSE) (Git blob
`bf8c87304a63657d159dabdf69d029d035c6b639`) and the
[ggllm.cpp license](https://github.com/cmp-nct/ggllm.cpp/blob/master/LICENSE) (Git blob
`68f6a806a02f1e46d23c4dddc779eb01f0882766`). Only trailing whitespace and final
newlines were normalized.

Agent programs are not bundled. When the person clicks Install for OpenCode (MIT, Anomaly),
Pi (MIT, Earendil), Open Interpreter (Apache-2.0, Open Interpreter), goose (Apache-2.0,
Agentic AI Foundation) or nanobot (MIT, HKUDS), ShadowCode downloads that project's own release asset from GitHub
(github.com/anomalyco/opencode, github.com/earendil-works/pi,
github.com/openinterpreter/openinterpreter, github.com/aaif-goose/goose, github.com/HKUDS/nanobot), checks its pinned SHA-256,
and keeps it in ShadowCode's data folder (`Runtimes/<agent>`), unmodified, under the
project's licence. nanobot's release is a Python wheel: ShadowCode installs it into its own
virtual environment with nanobot's Python dependencies from PyPI (pypi.org), each pinned by
version and SHA-256 in `NanobotLock.swift` and kept under its own licence (their licence
files are inside the installed packages).

The Hermes and OpenClaw marks are used unmodified and only to identify those agents. Their
use does not imply endorsement by Nous Research or the OpenClaw Foundation. Provenance and
checksums: `macos/Resources/AgentArt/ATTRIBUTION.md`.

Every open-source agent in the directory (onboarding and Agents) shows its own official logo,
unmodified, only to identify that agent, with no words next to it and no suggestion of
endorsement by its project. Where a logo has no tile of its own, ShadowCode draws it on a plain
backing taken from the project's app icon definition (Pi) or a neutral white or grey tile.
Brand terms checked on 2026-12-15:
- OpenCode (opencode.ai/brand): don't recolour, add gradients or shadows, put other words next
  to the logo, or imply that Anomaly endorses you. ShadowCode follows all of these.
- goose is a project of the Agentic AI Foundation (Linux Foundation). The LF trademark policy
  asks for official, unaltered versions of a logo; other uses need written permission
  (trademarks@linuxfoundation.org). ShadowCode shows the official icon unaltered, to identify
  goose only (owner's decision, 2026-12-15).
- Pi, OpenHands, Open Interpreter, nanobot: no brand guidelines published in their
  repositories or sites (checked); the marks are used unmodified for identification only.
- AutoGPT: its only logo files sit in `autogpt_platform/`, licensed Polyform Shield (not open
  source), so ShadowCode shows a neutral tile with its initials instead.
- Grok and Grok Bot: no xAI marks are licensed; both use ShadowCode's own original badges
  (Grok: a planet with an orbit; Grok Bot: a result arriving in a tray), drawn in code.

Pinned sources (downloaded 2026-12-15 with the owner's approval; SHA-256 of each file):

| File | Source | SHA-256 |
|---|---|---|
| opencode-logo-dark-square.svg | anomalyco/opencode@bf7ecf04f9ae47843ffc3ddd17b3a65fbd043db0 `services/site/public/brand/files/` | 6a5e91d7e8f306280a4f4f6acd32e8761fae698e56165602c7f0714ef1a315b3 |
| opencode-logo-light-square.svg | same | 0f8453ea2f603a1e4f1a62b640f3b54ba4a6bdc5c8ed0904cebaacc704f0d134 |
| pi-logo.svg | earendil-works/pi@04367122270305ccee83e5bb53c89941255a4702 `apps/p4-mac/App/AppIcon.icon/Assets/` | 6d88e263d766447efcdb9b21ed64725310f72e79dca009b49859e2c7a0161de1 |
| pi-icon.json | same, `apps/p4-mac/App/AppIcon.icon/icon.json` | a1af1d52e5128a29fc84601b41eaf98733422c7b99e945a41f8d819beec65ea6 |
| openhands-favicon.svg | OpenHands/OpenHands@484c5984b6c58ddf3ba132a4c525bb4356ebcbe0 `public/favicon.svg` | c932042b36a7a18c8585dc41e0e03fbff86096ec78718243ccac9fe1c4e110b7 |
| openinterpreter-icon.svg | https://www.openinterpreter.com/icon.svg | c2767d6f61e3ec6b1de5a4a5c4df58a1175f50172ea591acd42d03aaf0aabcbf |
| goose-icon.svg | aaif-goose/goose@9bcbc7ea28f9d40a4c8856492ed8dfd633440f19 `ui/desktop/src/images/icon.svg` | b4a9ab0aa1da378732f41c0e00733e7a37c9b97bab368ea6fddc25821ddbefc2 |
| nanobot_mark.svg | HKUDS/nanobot@f1b84f9d6b4dc662584f08f61be20702c59f6075 `images/nanobot_mark.svg` | 5c06d6f3d33c11555e6bf5fb2a58b35a030bb0c348e2810db1e2368b0343dbd7 |
| OpenCode-LICENSE.txt | anomalyco/opencode@bf7ecf04… `LICENSE` | 625f0f619133f89bbbb2abe37369613dfa1885eba1e50d02170deb62bb42cb6b |
| Pi-LICENSE.txt | earendil-works/pi@04367122… `LICENSE` | 4780a6e9d4b2213784027092b8f305d49059728495fab1ddb93f3c6fb8b283c7 |
| OpenHands-LICENSE.txt | OpenHands/OpenHands@484c5984… `LICENSE` | e1d1fa9f3a8d7bef24449d488fcd8f00f8f272cac297bb9bed161eb6175b876a |
| OpenInterpreter-LICENSE.txt | openinterpreter/openinterpreter@60fe0c1209337e5b38000907ee2ea8139923c303 `LICENSE` | d17f227e4df5da1600391338865ce0f3055211760a36688f816941d58232d8dc |
| Goose-LICENSE.txt | aaif-goose/goose@9bcbc7ea… `LICENSE` | 44459b86c2e96fdbfd8a6b5c33d30d4b04b5293fcb2ec96fe4dcc4e0f90b8962 |
| Nanobot-LICENSE.txt | HKUDS/nanobot@f1b84f9d… `LICENSE` | f69260cd9a0a4e074c3d5e7140989303042fa3626a7564d9bb6893043e0d4fce |

The Muse, Dot and Grok avatars and the ShadowCode app icon are original artwork drawn in
code for ShadowCode (`macos/Sources/ShadowCodeApp/Art/`), not official logos.

Local models are not bundled. A model the user downloads or imports keeps its own license,
which ShadowCode shows before the download (for example Apache-2.0 for Qwen3 4B Instruct and
for Muse Glimmer 30B Heretic).

Agents themselves (Hermes Agent, Grok Build, OpenClaw, Muse Code and the agents in the
directory) are separate programs the
user installs; ShadowCode does not bundle them.
