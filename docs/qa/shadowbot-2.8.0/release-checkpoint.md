# ShadowCode 2.8.0 release qualification

This candidate brings persistent project bots and the graphite-and-violet theme to ShadowCode. The reference theme is commit `6387b4f`. Its parent `d3d9a74` includes the current security contact. The last published version at the start of qualification was 2.7.1.

## Sequence and evidence

| Stage | Work and verification |
| --- | --- |
| Establish a baseline | Ran the packaged 2.7.1 feature build on an Apple Silicon Mac mini using a disposable project and Qwen3 0.6B Q8_0. Captured the bot roster and a real answer from the local model. |
| Inspect and repair | Tested live app inspection, action approvals, rejection of stale controls, cancellation, separate bot histories, project-file reads and writes, routines, photo upload and reopen. Added targeted regression coverage. |
| Integrate the UI | Merged the supplied theme, repaired the connection chooser and keyboard focus, and separated Library loading, empty, filtered and failed states. |
| Qualify compatibility | An isolated JavaScript realm reproduced failures when newer built-ins were absent. The compatibility entry runs in both the window and Markdown worker. Physical Monterey acceptance is outstanding. |
| Build and recover | A 2.7.1 rollback archive passed an integrity check. Saved a separate application profile backup with stored credentials and remote pairing excluded. On macOS 27, dyld rejected a stripped release host proc macro. Preserving host plugin symbols made the compiler load the same dependency successfully. The shipped program retains its release profile. |
| Prepare distribution | The project uses a version tag and independently reviewed signing-tool revision. Its previous signing policy covers through 2.7.1. The existing key’s proposed version extension is in [PR 23](https://github.com/ShadowfetchStudio/ShadowCode/pull/23). |
| Measure stability | Start an isolated mixed service workload and periodic recovery, process and migration tests. Record elapsed workload, resource usage, errors and shutdown results after the run. |

## Local acceptance notes

Calculator changed its keypad layout after the first digit was entered. ShadowCode rejected a stale Add target and accepted the updated control. Four individually approved commands produced 7 + 8 = 15 in Calculator. Freshly inspected controls also accepted the plain-English requests to press Percent and Equals. Calculator showed 0.15. A denied second Percent press left that value in place. The small model reported the equivalent expression 15% when asked to read the numeric field.

The 2.7.1 feature baseline ran 95 native test executables. It recorded 1,205 passes, 332 failures and 20 ignored tests. All 332 failures matched an earlier baseline by name. Of those, 313 explicitly reported port, permission or nested sandbox restrictions. The other 19 depended on socket-backed fixtures by source inspection. CI results and new candidate evidence are recorded separately.

Use **Settings → Your data** to back up or inspect a profile before replacing the app. An ad-hoc Mac binary can require refreshing its existing device-control grant after its signature changes. See [data and recovery](../../DATA.md) and [connected-app controls](../../API_CONTRACT.md#bots).
