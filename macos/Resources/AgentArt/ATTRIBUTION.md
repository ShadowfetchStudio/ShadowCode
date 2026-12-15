# Official agent artwork used by ShadowCode

Owner's decision (2026-12-15): use the official Hermes and OpenClaw icons, as both are open-source projects. Taken from the owner's offline source archives (not downloaded), unmodified.

| Agent | Source | Files | License |
|---|---|---|---|
| Hermes Agent | Nous Research, hermes-agent v1.0.1 source (`assets/icon-master*.svg`, `apps/desktop/assets/icon*.png`) | hermes/ | MIT, Copyright (c) 2025 Nous Research (hermes/LICENSE) |
| OpenClaw ("Molty") | OpenClaw Foundation, openclaw v2026.12.8 source (`apps/macos/Icon.icon/Assets/molty.svg`; default macOS style "Original" = `paper-*.icns`; iOS `AppIcon` 1024) | openclaw/ | MIT, Copyright (c) 2026 OpenClaw Foundation (openclaw/LICENSE) |

Rules for ShadowCode:
- Ship each project's LICENSE text in ShadowCode's acknowledgements (About > Licenses / THIRD_PARTY_NOTICES) when the artwork is bundled.
- Use the marks only to identify that agent. Don't recolor or alter them to look like ShadowCode's own brand, and don't imply endorsement. The names are the projects' own; no trademark files exist in either source tree (checked).
- Prefer the SVG masters for rendering at 24/32/40/72pt; PNGs are fallbacks. Avatar is identity only: connection status stays outside the image (UI kit spec 01, 09).
- The user may still replace any avatar with their own picture (private normalized copy).
- Muse, Dot, Grok and the ShadowCode mark keep the UI kit's original concept art until official or owner-approved art is provided.

## Agent directory logos (2026-12-15)

The owner asked that every open-source agent show its own logo and icons (ONBOARDING_SPEC).
Files, pinned sources, SHA-256 checksums, licences and brand terms: `macos/THIRD_PARTY_NOTICES.md`.
All files were checked before use: plain SVG (no scripts, no external references), used
unmodified. Renderings: OpenCode uses its brand kit's square logos (dark logo on light square in
light mode, the reverse in dark mode); Pi its logo on the system fill its macOS icon.json names;
OpenHands its app icon as is; Open Interpreter, goose and nanobot their marks on a plain backing
(goose's black mark needs a white one in dark mode). AutoGPT (logo only under the Polyform
Shield platform licence) gets a neutral tile; Grok and Grok Bot (no xAI licence) get
ShadowCode's own original badges.
