# 11 / UI-to-engine boundary and data contract

The currently running build agent owns the actual architecture. Do not reimplement or rename its types blindly. Read existing Swift sources, tests, .ai-learning and repository instructions. Map proposals below to real APIs and document gaps. No disconnected demo UI in production. Use the engine as sole source of truth; fixtures only in previews/tests.

## Conceptual data
RoomSummary(id, name, objective?, participantIDs, archived, pinned, unread, activeTaskCount, lastActivity, revision). RoomDetail(summary, instructions, policy, scopedBookmark refs, memoryPolicy). AgentProfile(id, displayName, avatarRef, runtimeKind, verifiedCapabilities, effectiveModelRef, connectionState, lastCheck, policyRevision). Message(id, roomId, senderId, kind, parts, timestamp, deliveryState, taskId?, correlationId, revision). Parts text/code/artifact/approval/status with sanitized data. Artifact(id, workspaceId, originalRef?, revisionId, parentRevisionId, mime, byteSize, hash, provenance, status). Task(id, ownerAgent, roomId, objective, dependencyIDs, status, budgets, approvalID?, evidence, correlationID). Model(id, backend, providerOrigin, format, capabilities, health, loadState, measurements?).
All IDs stable and typed, timestamps unambiguous, optional unknown values remain unknown. Local vs remote provenance explicit. Do not store credentials in Codable view state.

## Service operations (conceptual names, verify actual engine)
- Rooms list/detail/create/update participants/pin/archive/delete with version check and idempotency. Deletion atomic with artifact ownership, never delete source files by default.
- Messages paginated history, submit with client correlation, event stream, cancel, retry with safe deduplication. Preserve draft when send ambiguous; reconcile before retry.
- Agents list, discover, configure, verify, connect/disconnect, test reply, capabilities, scoped permissions. Credential operations via secure adapter, not view.
- Models inventory, compatibility, download/verify/load/unload/cancel, assignment, benchmark.
- Artifacts import/preview/transform/export/remove reference, lineage, ownership, permission validation.
- Tasks/proposals/approval status with idempotent dispatch, deadlines, cancellation, event stream, evidence.
- Memory inspect/propose/approve/reject/edit/export/delete.
- ShadowBridge optional MCP capability negotiation, scoped auth, project/thread snapshot, event deduplication/reconcile, supervised launch.
Use protocol-based injected services (actual names TBD), MainActor Observable view models or equivalent current engine style, async work outside UI. Serialize mutations, cancel superseded searches, debounce expensive queries, coalesce streaming updates. Persist operations before external effects if recovery requires. On ambiguous completion do not blindly rerun. Version conflict show reload/reapply. No manual secure filesystem access from view; use existing bounded path/process controls. No arbitrary shell commands in UI. Respect sleep, network, permission, low disk, memory pressure. Error presentation maps structured errors to safe actions; no raw token or private reasoning.

## Integration review
Create a mapping table for each screen: service method, actual types, state/events, test, unsupported gaps. Unavailable features are hidden or truthfully disabled with explanation (no fake connected agent). Do not create two databases, one view-only model engine or third coordinator. Align with current SQLite journal, local model service and adapter protocols. Use only scoped real source references in UI. Test previews with fixtures, release builds without demo data.
