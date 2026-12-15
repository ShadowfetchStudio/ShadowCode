# 09 / Component contracts and state inventory

## Component library
Use small reusable SwiftUI views around native primitives, not a custom framework. Previews with synthetic fixtures are permitted only in test/preview or clearly marked concept. Production state derives from real services. Each component has accessibility label/value, focus indicator, action state, error semantics.
| Component | Anatomy and behavior |
|---|---|
| SidebarRow | 16pt leading icon/avatar, 13pt single-line title with full accessibility label, trailing status when meaningful; 30–34pt target, native selection, context menu, keyboard selection |
| AgentAvatar | Resolved approved art or initial fallback, size tokens, rounded square, status external not baked into image; label agent name |
| AgentRow | Avatar 40pt, name, runtime/model subtitle, status text and disclosure; optional contextual menu |
| RoomHeader | Title, participant stack max 4, state if active, inspector menu; truncate long name accessible |
| AgentMessage | Avatar 32pt, sender/time/model metadata, selectable sanitized rich text, code, artifacts, state, context actions |
| UserMessage | Content, attachment chips, sent/pending state; subtly different background; no giant bubble |
| Composer | Multiline growable editor, attach, mention selector, agent/model selection, send/stop, draft validation |
| AttachmentChip | Thumbnail/type, filename/size, progress and remove; preview after import; no file deletion from chip |
| ArtifactBlock | Thumbnail/type, revision, source/tool, status, open/export actions using validated refs |
| ApprovalCard | Human-readable action, agent, scope, consequences, review, deny, approve once; state and expiry |
| TaskRow | Status icon+text, title, owner, dependency info when relevant, duration if known; compact |
| ConnectionStatus | Text + semantic icon, last checked, recheck; liveness separate from reply |
| ModelRow | Name/source/format/size/state, load/unload and menu conditional capability |
| ErrorBanner | Plain-language reason, relevant next action, retry/dismiss where appropriate; details disclosure |
| EmptyState | Specific heading, one explanatory sentence, one primary relevant action; no filler |
| Progress | Native progress determinate only if reliable denominator; cancel where supported |
| Inspector | Native contextual pane, title, segmented section only if multiple; scroller, close, meaningful actions |
| Confirmation | Native alert/sheet with exact scope, destructive role, safe default Cancel |
| Toast/notice | Native inline status for transient nonblocking feedback; no disappearing important error |
| SettingsField | Labeled control, description if needed, disabled reason, validation; explicit Save for secrets |
| ImagePreview | Fit/zoom, actual content, provenance, tool/edit options, revision/compare, export copy |
| Search | Native searchable field/clear, debounce and cancel stale queries, filter scopes, empty results |

## Common state matrix (all data-driven screens)
| State | Expected visual and interaction |
|---|---|
| Initial restore | Quiet placeholder only until local state resolves; do not show stale claims |
| Loaded | Stable selection and content, normal actions |
| Refreshing | Previous valid content visible, subtle real progress |
| Empty | Reason-specific, one useful action |
| No search results | Query shown, clear filters/retry; never confused with no data |
| Offline/stale | Last valid data, text last checked, retry; no misleading connected badge |
| Permission denied | Exact scope and how to authorize, preserve form |
| Incompatible | Explain unsupported runtime/model/tool, omit action or disabled reason |
| Pending action | Disable duplicate submissions, progress, cancel if supported |
| Error | Actionable reason, preserve draft/original state, Retry if safe |
| Partial | Show which items/services failed, remaining content usable |
| Interrupted | Reconcile, show unknown where applicable, no duplicate execution |
| Deletion confirmed | Only after successful service result remove row; choose next valid route |
| Busy/queue | Show actual queue/target, limits, wait/stop |
| Authentication expired | Reauthorize explicitly, no credential reuse beyond scope |
| Accessibility | Controls reachable/focused; reduced motion and high contrast honored |

## Copy rules
Use “Connect Hermes”, “Test connection”, “Choose Model”, “Needs approval”, “Connection timed out”, “Retry”, “Open original”, not raw enum names. Status cannot promise safety or completion without actual evidence. Use progress labels tied to events. Error example: “Hermes is installed, but its model server is not responding. Check that the server is running, then retry.” Detail disclosure includes sanitized error code, time, endpoint origin only when safe. No emojis as status in production. Use localized strings. Confirmation shows affected records and original files untouched where guaranteed. Empty rooms should not contain fake sample messages; synthetic preview fixture is separate.
