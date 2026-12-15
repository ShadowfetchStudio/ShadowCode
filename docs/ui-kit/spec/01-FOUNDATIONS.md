# 01 / Visual foundations and product language

## Principle
The interface should feel thoughtfully native, calm, precise and responsive. Powerful capabilities are revealed only in context. A first-time user should be able to connect an agent, choose an available model and create a room without understanding sockets, provider runtimes or process supervision. Do not imitate Apple branding or recreate another app's proprietary interface; use native conventions and the shared patterns of conversation-based tools.

### Non-negotiable
- Apple Silicon ARM64; SwiftUI with AppKit bridges for precise menu, focus, panels, drag/drop and keyboard behavior.
- System font, semantic colors, native materials when appropriate; system Light/Dark default, explicit appearance override optional.
- No web wrapper, custom traffic lights, forced theme, giant dashboard cards, full-bleed gradients, omnipresent badges or decorative text.
- Each text label either communicates content, navigation, status, a necessary decision or an action.
- No dummy success, fake connected state, fabricated agent response, or unavailable control appearing functional.
- Balance density and legibility: a data-rich conversation is the main canvas, not an endless set of cards.

## Layout tokens
Use design-tokens.json as canonical proposed scale. Measurements are points, not screen pixels. Sidebar default 232 (min 196, max 320). Inspector default 292 (min 248, max 380). Minimum window 760 × 560, ideal 1160 × 780. At narrow widths collapse inspector first, then sidebar before shrinking main content below usable width. Conversation maximum readable width 760; center inside remaining canvas; 24pt horizontal padding (16pt at narrow widths), 20pt top, 16pt between distinct messages, 8pt within related items. Keep composer pinned above bottom safe area, not over last message. Use native resizable split views; preserve user widths and visibility.

## Typography
Native system SF family via SwiftUI .font, not third-party SF redistributions. Suggested sizes in points: workspace title 17 semibold; screen title 22 semibold; sidebar row 13 regular; messages 14 regular with ~20 leading; metadata 11.5 regular; button 13 medium; code monospaced 12.5 with selection, horizontal scroll only if necessary. Use system text styles and dynamic adaptation where supported; readable line lengths ~65–85 characters; no all-cap prose, no thin small text. Long headings truncate only in sidebar and show full accessible name/tooltip; conversation wraps. Use monospaced digits for elapsed time and counts. Respect localization/bidirectional and longer labels; standard English UI v1, no fixed widths that clip expanded text.

## Color and surfaces
Light warm-neutral workspace, subtle sidebar, white/near-white content; dark charcoal sidebar and canvas, low contrast borders but readable foreground. Use semantic native label/secondaryLabel/separator/controlBackground colors where feasible; approximate tokens are preview palette, not license to override accessibility. Accent blue for interaction/selection, red for destructive/failure, amber for waiting/attention, green for verified health. Do not use color alone. Agent colors identify sender/avatar only; no giant tinted cards. Selection follows system accent where supported. Focus ring uses native focus. Buttons retain standard destructive roles.

## Material and motion
Use native toolbar/titlebar, NSVisualEffectView or current native materials sparingly, mostly in sidebar/toolbar; do not add transparency below readable chat body. If newer Liquid Glass APIs unavailable use standard native material; verify OS availability with installed SDK rather than increasing minimum deployment without approval. Reduced motion disables decorative transitions; ordinary crossfade/split-view resizing, composer expansion and scroll should avoid jank. No animated spinner for inactive state; use a native progress view when actual work in progress.

## Agent identity system
Original concept avatar PNGs in assets/avatars: Muse violet spark, Hermes amber flow, Dot teal signal ring, Grok blue orbital glyph, OpenClaw coral claw abstract, ShadowCode graphite mark. These are not official marks or endorsement. Use owner-provided or authorized official assets if given; preserve rights/attribution. 256px masters, rounded square optical padding; 24pt sidebar, 32pt chat, 48pt list, 72pt profile. Use matte/system backgrounds, no harsh gradients behind text. Avatar editable via NSOpenPanel/drop image; preview crop/zoom, save a private normalized copy, reset default, no original file alteration. Identity independent of connection and status; show text + indicator.

## App icon and assets
Design original icon with graphite rounded tile and abstract connecting signal/angle mark. Native icon set appropriate sizes generated from approved art. Template or system symbol for menu bar if implemented. Use asset catalog with appearance variants where required; not random internet assets. Human Interface Guidelines and current SDK are reference starting points, not a tested runtime claim.
