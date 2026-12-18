# Crucible 15 follow-up • ShadowCode for Mac

This continues the [build 905 review](CRUCIBLE_2026-12-17_R15.md). All local trials use disposable projects and memory-only test secrets. The separate Shadow Studio repository owns media workflows.

## Keep a concurrent editor's version discoverable

Build 906 added a Reveal in Finder action to the error and Activity log. A kept copy and the activity link are recorded together in the existing schema. A room cannot claim another project's file. A removed copy, a new file at the same name and links to another file all fail closed.

A writer may keep a descriptor open across an atomic replacement. The coordinator watches the last 32 displaced files for up to 30 seconds, polling every half second and checking again at quit. The monitor retains file descriptors, not complete file bodies. It cannot recover every late write. Examples include writes after expiry, a process killed before a poll and a same-size update whose modification time has been restored. A separate copy never silently replaces the reviewed version.

Build 906 passed locally, but [the hosted run](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/50211635005) failed two reveal tests. An aliased ancestor reproduced the local denial. Build 907 checks the original leaf with lstat, resolves the parent within the selected project and verifies that the canonical leaf still names the same regular file. Only that relative path and file identity are kept. A new test retargets the alias, tries a symlink in place of the saved file and attempts a path outside the project. The combined local development tree passed 23 focused tests, including this previously failing case. A successful lookup in a test does not establish Finder or VoiceOver usability.
