# 05 / Files, images and artifact studio

## Intent
Rooms support text, project files, screenshots, generated visuals, documents, media and tool-produced artifacts. Agents may request actual tools to manipulate approved copies; models by themselves do not necessarily edit images. Shared artifact registry with provenance, revisions and permission check. No arbitrary file reads or automatic uploads. Agent avatar editing is separate from editing room images.

## Attach and import
Composer + → Select Files, Paste Image if pasteboard supports, optional Capture via SnapShadows only after genuine integration. Drag/drop to composer with clear highlight; resolve supported URL types, security-scoped access as applicable, validate ownership/type/size and quotas. Preview attachment chip: thumbnail or file icon, filename, size/type, remove (before send not delete original). For unsupported type show original metadata and reason; reject executables/security-sensitive paths by policy. Copy into authorized managed workspace only with consent; record original reference separately and never alter it. For images generate bounded thumbnail on background queue; strip EXIF from outbound copy only when user chooses/required policy, disclose. Never load arbitrary remote images from messages without explicit safe policy.

## Artifact message block
Inline in transcript: thumbnail if real, filename/type, creator/tool, revision and status. Image max width 440pt within transcript, height fit preserving aspect; thumbnail no forced crop if important. Open/Quick Look, Reveal in Finder (if scoped local file), Share/Export Copy, context menu View provenance, Rename display, Remove reference; destructive removal only room-owned generated copy and confirmation. Artifact generation progress with actual stage; no fake percentage. Cancel where supported; partial/failed artifact labeled and not presented as finished. Missing/moved file placeholder with Relocate or Remove Reference.

## Studio entry
Click image → native preview/optional separate preview window. Toolbar at top: Back/close, title, Fit, zoom (25/50/100/200), compare button when revision exists, export. Main stage neutral system background checkerboard only when image alpha visible. Inspector context: Original dimensions, format, size, creator, source and revision, available tools. Inspector closed by default if only viewing; image editor/tool request opened explicitly. At small widths toolbar condenses into overflow menus; stage retains scroll/zoom and keyboard focus.

## Editing
### User-directed local basic tools (only if engine implements)
- Crop: aspect choices Original, Free, 1:1, 4:3, 16:9; drag handles, reset, cancel, Apply. Preview and keyboard accessible number fields. No destructive write; new revision.
- Resize: width/height field in px, lock aspect ratio default, valid limits and estimated size; apply with correct image orientation and alpha.
- Rotate/flip: 90° increments, horizontal/vertical flip, undo; no quality degradation without export.
- Exposure/contrast/saturation: sliders, reset individual, preview, apply; Core Image candidate with checked color-space semantics.
- Format conversion: PNG/JPEG/HEIC as supported; quality where lossy and alpha warning; choose export folder via native panel.
- OCR/background removal: only if actual on-device Vision capability verified; clearly distinguish text extraction, segmentation and editable output.
### Agent tool request
User can ask “Muse, remove the background from this image.” Message attaches artifact reference, target agent and proposed tool. Registry resolves actual supported tool, agent permission and model vision/remote constraints. Show approval if tool sends media outside machine or edits/exports files. Tool operates on scoped copy, stores new revision with parent hash and tool metadata, returns file reference. Output available in chat and preview; original remains unchanged. If unsupported explain alternatives (e.g. switch to compatible tool) without fabricating an edited picture. Generation providers require disclosure of network/cost and prompt/image transfer; output provenance/model recorded. No copyrighted-brand replicas implied.

## Revision controls
Compare original vs selected revision side-by-side or swipe only when both assets available; labels "Original" and accurate revision. Never use unrelated stock images as a true before/after. Revision list newest first, date, tool/agent, operation, dimensions, original hash. Select/restore by making a new revision or changing active pointer, not rewriting history. Undo/redo draft edits only, committed actions through revision history; clarify scope. Export Copy native save panel, sanitized metadata options, no overwrite default; overwrite explicit macOS confirmation. Removing artifact reference keeps elsewhere-referenced artifacts; prune owned copies only when no references and user approves. Deleting room offers exact scope.

## Accessibility and failures
All tool functions accessible through labelled buttons, keyboard fields and menu; do not rely on drag handles alone. Unsupported image type, corrupted input, permission denied, remote policy denied, missing model/tool, memory/disk limit, cancellation, partial output and export failure must preserve original and show next action. Thumbnail loading cancellable and bounded; placeholder not fake result. Verify output file decodes and dimensions/hash match before success. Test large Retina images, portrait, alpha, Unicode filenames, orientation and color profile.
