# 02 / Navigation, windows and global commands

## Primary shell
Main window title "ShadowCode". Standard macOS title bar, traffic lights and toolbar; platform owns window chrome. Show sidebar toggle, current room/title when useful, inspector toggle. Do not repeat room title in a large header plus toolbar unless context needs it. Main split:
1. Left navigation sidebar: prominent New Room (plus), four sections Rooms / Agents / Models / Activity, rooms list below Rooms (pinned then recent), one bottom Settings shortcut where appropriate. Avoid second permanent hierarchy. Rooms selected by UUID, not name.
2. Central content: room conversation (default), agent list/profile, model list/detail or activity list/detail. No separate giant Overview dashboard. New users see welcoming inline screen with New Room and Add Agent, not promotional carousel.
3. Optional right inspector: contextual room info/participants, task plan, selected artifact preview or agent profile. Hidden by default; open from toolbar or context action. One inspector mode at a time, dismiss to return. At compact width, present as overlay/sheet or navigable detail with a close/back action.

## Window inventory
| ID | Title | Entry | Behavior |
|---|---|---|---|
| W01 | Main workspace | App launch / Dock | Restore last valid route and split widths; no deleted IDs |
| W02 | Settings | Cmd+, / app menu | Native settings scene/window, standard tab/sidebar settings |
| W03 | Artifact preview | Select attachment / Space | Quick Look where supported or native preview; Close returns focus |
| W04 | Connection/setup sheet | Add Agent | Multi-step sheet (min ~480 × 400), escape/cancel safe |
| W05 | New/Edit Room sheet | New Room / Rename | 430pt preferred width, dynamic height; defaults and error inline |
| W06 | Confirm deletion/approval | Context action | Native alert/sheet, precise scope, cancel default for destructive |
| W07 | Optional About / diagnostics | Help menu | Native About and export logs with redaction preview |

## Layout at common widths
- 1440 × 900: sidebar 232, central flexible, inspector 292 when shown; center transcript to 760.
- 1200 × 760: 220/remaining/280; composer retained within conversation, inspector collapsible.
- 900 × 640: sidebar 196 or hidden, inspector off by default; open inspector as overlay/detail if transcript would be narrower than 460.
- 760 × 560: sidebar hidden or compact toggle, central with 16pt padding, inspector as separate route/sheet. Preserve navigation back.
- Larger windows: central max readable width not stretched; scrolling separate only for sidebar, transcript and inspector, never horizontal page scroll.
- Resize does not lose draft, selection, scroll anchored near active reader position, or room membership. Agent work continues independently of window visibility.

## Sidebar actions
New Room always available. Pinned rooms ordered by user, recents by meaningful last activity; unseen and active state communicated via small symbol/accessibility text. Context menu: Rename, Edit Participants, Pin/Unpin, Duplicate Setup, Archive, Delete. Keep archive discoverable via Rooms view filter rather than permanently adding a navigation item. Search rooms/agents via existing native search affordance, scope and clear. If last room deleted select next recent, else empty state. Sidebar resize/restore persists per user locally. Do not reset when roster changes.

## Global commands
Cmd+N New Room; Cmd+, Settings; Cmd+F Find in current room/list (scope appropriate), Cmd+K quick switch/search (optional after MVP; check conflicts); Cmd+Shift+I toggle inspector if not conflicting; Cmd+0 toggle sidebar (validate platform convention). Return sends configured message only when composer focused; Shift+Return newline, optional setting Cmd+Return sends. Esc dismisses modal, cancels search or inspector, never cancels running agent silently. Cmd+W closes window, not deletes room or stops task. Application Quit warns if managed jobs active and offers documented choice to save/stop or cancel quit; never kill a separately owned agent. File menu includes New Room, Import Files, Export selected artifact where available. Edit uses native undo/copy/paste. View includes Sidebar, Inspector, Appearance via Settings. Help includes guide/diagnostics. Context-specific shortcuts displayed in menus, VoiceOver reachable independently.

## Search/navigation
Primary routes enum/typed IDs; preserve valid selections across refresh, provider updates, sleep and app restart. Deep-linking optional; validate IDs and file access, no untrusted command URLs. If route missing, show explanatory empty state and select parent. Use predictable Back in compact layout, no navigation stack duplication. Do not place settings, memory, releases, task board and all advanced controls as equal sidebar tabs; they live in their contexts.
