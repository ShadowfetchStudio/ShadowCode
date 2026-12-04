# ShadowCode 2.9.1 Apple Silicon release verification

The Mac package targets arm64 and macOS 12 or later. The release source is `e5647189068a2bd742cd586e584026f2fa33d832`. The bundle identifier is `com.shadowfetch.shadowcode`. The build uses the project's hardened-runtime ad-hoc signature.

## Published release

[Download ShadowCode 2.9.1 for Apple Silicon](https://github.com/ShadowfetchStudio/ShadowCode/releases/tag/macos-arm64-v2.9.1). The published disk image contains only the arm64 app and bundled runtime. Publishing kept the repository’s existing default release selection. The README links directly to the last coordinated Intel, Windows and Linux release.

| Item | Verified value |
| --- | --- |
| GitHub tag | `macos-arm64-v2.9.1` |
| Merge on main | [dba26912](https://github.com/ShadowfetchStudio/ShadowCode/commit/dba269122b74da7b84f38dcada0057b88df68cc4) |
| Public download | `ShadowCode_2.9.1_aarch64.dmg`, 38,640,348 bytes |
| Disk image SHA-256 | `bef1bef63eac77cfddf73605b208a20e1c9aea65640fd9f46bcca2623c91db50` |
| Executable SHA-256 inside the public image | `f0bd4b5134db8feed7aec8f5c19736340db6995049c2e111078a527366a79af2` |

The public download matched GitHub's asset digest and the published checksum. `hdiutil verify` passed. The extracted bundle passed deep strict macOS signature verification, reported version 2.9.1 and contained a single arm64 executable. Verification of the GitHub build attestation used the exact tag and release source, and required a GitHub-hosted runner.

```sh
gh attestation verify ShadowCode_2.9.1_aarch64.dmg \
  --repo ShadowfetchStudio/ShadowCode \
  --source-ref refs/tags/macos-arm64-v2.9.1 \
  --source-digest e5647189068a2bd742cd586e584026f2fa33d832 \
  --deny-self-hosted-runners
```

## Qualification

| Check | Observed result |
| --- | --- |
| Public app upgrade | The executable extracted from the public image passed fresh-profile initialization, restore from 2.9.0, checks for trust, context and project memory, a new backup, and SQLite integrity checks on both profiles. |
| Local release build | Deep strict signature verification passed. The native executable contains the tagged source revision and declares macOS 12.0 as its minimum deployment target. |
| User interface | 181 test files and 1,039 tests passed locally. The production desktop bundle opened the existing QA workspace, displayed 2.9.1, and returned real OS permission states from its Computer panel. |
| Mac core | GitHub passed the core unit suite, Clippy with warnings as errors, AX and Quartz fixtures, bot service dispatch, profile persistence and consent. The restricted local test shell could not run the five nested Seatbelt checks. |
| Startup | Across 25 interleaved optimized runs per version, median CLI version latency was 4.78 ms in 2.9.0 and 4.85 ms in 2.9.1. Median isolated status latency was 8.49 ms and 8.45 ms respectively. |
| Concurrency | The combined concurrent CLI and persistence test completed 990 operations in 60.1 seconds. The 2.9.0 executable had failed this workload. A second run using the executable extracted from the public download passed all 990 operations in 60.2 seconds, including the final SQLite integrity check. |
| One-hour mixed workload | The locally signed release executable completed 300 cycles in 3,602.2 seconds. Each cycle ran three concurrent readers, wrote and verified a project-memory entry, and ran the Mac automation fixture. Peak engine resident memory was 21.42 MiB. The engine exited cleanly and the final database integrity check passed. |
| Local vision | The runtime extracted from the public image, using the SmolVLM-256M Q8_0 model with its projector and two CPU threads, identified red (2.49 s), blue (2.45 s) and green (2.50 s). It also described a gradient absent from the green image. The restricted shell’s independent Metal probe found no accessible device, and a direct GPU run could not create a command queue. These timings measure CPU inference. |
| Live input | The staged desktop app reported that both Accessibility and Screen Recording needed access. Fixtures cover routing, window identity and refusal cases. Live third-party app input and capture require the permissions of the installed copy. |

The Apple Silicon checks passed on both the pull request and merged main. The separate [Linux ARM desktop check](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/47307365704) completed 100 tasks with a healthy database. Its final keyboard measurement was 2,020 ms against a 2,000 ms limit. A [previous 2.9.0 run](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/47234351151) recorded 2,052 ms at the same point. This release publishes no Linux binaries.

[Mac PR CI](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/47307365680) · [Merged main Mac CI](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/47315938711) · [Apple Silicon package qualification](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/47307365575) · [Tag build and attestation](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/47311809943) · [Full coverage and workload measurements](coverage.md) · [Permission panel screenshots](mac-access.md)
