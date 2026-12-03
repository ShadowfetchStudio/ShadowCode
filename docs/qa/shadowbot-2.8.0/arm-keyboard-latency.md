# Native composer input after 100 tasks

On the post-2.8.0 main commit `d84166c7`, the final Linux ARM64 keyboard probe took 2,046.32 ms against a strict 2,000 ms limit. The real native Send Keys operation took 1,826.36 ms, and the final value read took 3.77 ms. All 100 sequential task completions preceded this check. At task 100 the probe has 24 characters. The probes at tasks 25, 50 and 75 have 23. [Failed job and original seven phases](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/47160477863/job/144446218024)

Across eight ARM64 runs (32 gated observations), median replacement was 1,896.90 ms, including median Send Keys of 1,658.03 ms. Seven x86-64 runs (28 observations) had medians of 968.03 ms and 858.95 ms respectively. These architecture-specific timings include OS event delivery and application handling.

The composer previously stored its draft in the root React component. Each ordinary character reran the desktop shell. The draft now updates synchronously in its own per-window store. The input observes the full text. Other controls subscribe to the distinctions they need for readiness, commands and estimates. Send and navigation read the latest draft immediately.

## Controlled WebKit comparison

A production React bundle on the Apple Silicon Mac opened a 100-task fixture with the normal 45-row transcript window. The backend was a disposable in-memory fixture. The baseline and candidate each ran in three fresh, private WebKit views in alternating order. After three warm-up strings per view, each typed twelve 24-character strings. The fixture dispatched keyboard and input events, yielded between keys, read the field geometry, and verified focus and the complete draft at each key. It also exercised native text search and opened timing and activity details. This compares local application handling. The hosted native test also includes WebDriver transport and operating-system keyboard delivery.

| Metric | Baseline | Isolated draft |
| --- | ---: | ---: |
| Single key, median | 1.641 ms | 0.407 ms |
| Single key, p95 | 2.463 ms | 0.904 ms |
| 24-character input, median | 41.917 ms | 11.493 ms |
| 24-character input, p95 | 54.325 ms | 16.026 ms |

An independent Cocoa keyboard-input fixture measured 36 strings per arm. Its median fell from 44.12 to 18.56 ms and its p95 from 55.69 to 32.69 ms. App, Stage and Sidebar renders fell from 24 to one for the first 24-character message. An App regression checks that Enter submits the full draft after successive edits.

Each arm contributed 864 individual keys and 36 complete measured strings. The packaged native gate retains its complete field replacement, original probe strings, seven phases and two-second limit. A separate plain-textarea measurement on a failed checkpoint records how the same driver behaves without the React composer.
