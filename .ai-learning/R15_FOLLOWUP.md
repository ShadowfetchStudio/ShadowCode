# Crucible 15 follow-up • ShadowCode for Mac

This continues the [build 905 review](CRUCIBLE_2026-12-17_R15.md). All local trials use disposable projects and memory-only test secrets. The separate Shadow Studio repository owns media workflows.

## Keep a concurrent editor's version discoverable

Build 906 added a Reveal in Finder action to the error and Activity log. A kept copy and the activity link are recorded together in the existing schema. A room cannot claim another project's file. A removed copy, a new file at the same name and links to another file all fail closed.

A writer may keep a descriptor open across an atomic replacement. The coordinator watches the last 32 displaced files for up to 30 seconds, polling every half second and checking again at quit. The monitor retains file descriptors, not complete file bodies. It cannot recover every late write. Examples include writes after expiry, a process killed before a poll and a same-size update whose modification time has been restored. A separate copy never silently replaces the reviewed version.

Build 906 passed locally, but [the hosted run](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/50211635005) failed two reveal tests. An aliased ancestor reproduced the local denial. Build 907 checks the original leaf with lstat, resolves the parent within the selected project and verifies that the canonical leaf still names the same regular file. Only that relative path and file identity are kept. A new test retargets the alias, tries a symlink in place of the saved file and attempts a path outside the project. The combined local development tree passed 23 focused tests, including this previously failing case. A successful lookup in a test does not establish Finder or VoiceOver usability.

## Queue boundary • build 908

At 231 turns, the oldest approval and 30 queued turns fell outside a 200-row history window. Tests exposed missed work in Pause, Stop All and Quit. Reading only pending approvals also missed two of 202 cards. After 201 decisions the final pending card disappeared from the default list.

The coordinator now selects every outstanding turn or pending request plus at most 200 completed records for display. Room actions and agent checks use the open set. Quit and restart settle turns, approvals and partial replies in one transaction with separate reasons. A failed settlement leaves the running marker set. Unsent turns wait for Resume. Dispatched turns do not replay. The direct storage query with a caller-specified limit still returns exactly a history page.

- All 77 focused tests across 10 suites passed after the changes. In the 231-row local debug fixture, shutdown took 155.6 ms before the fix and missed work. After the change it took 1.96 and 1.93 ms in two runs and the next recovery had nothing left to repair. These are observations under concurrent load, not a general speed ratio.
- An instrumented release-mode test bundle exercised Cancel then Quit and SIGKILL in a real Mac app process with a local scripted agent, disposable homes and memory-only secrets. Four 30-turn and six 230-turn launches reopened with one interrupted turn, every unsent turn paused, no outstanding approval, no project edit and no lingering fixture process. The final two large trials also checked the WAL before launch repair. The four initial 230-turn fills took 8,138–9,425 ms.
- To reproduce from macos, point SHADOWCODE_BUILD_ROOT, HOME, CFFIXED_USER_HOME, TMPDIR and SHADOWCODE_HOME to disposable workspace folders. Build with SHADOWCODE_ROOM_PROBE=1 bash scripts/build-app.sh --test. Then run python3 -B scripts/room-quit.py "$SHADOWCODE_BUILD_ROOT/dist/ShadowCode Test.app" "$TMPDIR" --count 230 --rounds 2. Production bundles omit this entry point and the fixture.
