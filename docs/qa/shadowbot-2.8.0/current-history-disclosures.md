# Closed history details and long-chat typing

Opening a finished task's timings or command activity now mounts its structured rows, links and output controls on demand. An unvisited, collapsed disclosure retains its searchable evidence text. Once opened, the rich content remains mounted so reopening preserves expanded output. Running activity continues to show live controls. The summaries retain the native HTML disclosure keyboard and accessibility behavior.

## Controlled WebKit comparison

The same 100-command history was mounted in the production React app on an Apple Silicon Mac using private, offscreen WebKit. Its original 150-row window displayed 50 timing receipts and 50 expandable activity steps. Both builds used the renderer at `9cd81308`; the candidate substituted only TaskTimingDetails and ActivityTimeline from `5f5fb6b7`. The fixture used the repository's fake engine with the app's recorded command event format, including successful tool completions and output. No network, model, or command process ran in this measurement.

| Before opening a disclosure | Before | After |
| --- | ---: | ---: |
| Elements in document | 5,503 | 4,053 |
| Descendants of timing disclosures | 1,000 | 50 |
| Descendants of activity disclosures | 750 | 250 |
| Mounted nested output controls | 50 | 0 |
| Individual key p50 / p95, ms | 1.362 / 1.552 | 1.363 / 1.523 |
| 24-character input p50 / p95, ms | 34.681 / 37.016 | 34.079 / 36.735 |

Three fresh documents per build ran in alternating order. Each typed three warm-up strings and 12 measured strings, for 864 measured keys per build. Each character delivered keydown, input and keyup to the composer, flushed React's event update, yielded to the next message task, read field geometry, and checked focus and the complete controlled draft. Native WebKit search found text in unopened timing disclosures in all six documents. Opening each kind of disclosure produced its original controls. Closing it retained the mounted details. The comparison took 4.774 seconds. The clearest effect was 1,450 fewer elements (26.35%); the observed local input time changes were small.

An independent focused WebKit fixture with 100 completed activity timelines mounted 2,617 elements before and 1,614 after. Native search matched closed command output both times. Across 2,160 keys per build, 24-character input p50/p95 was 8.850/9.768 ms before and 8.743/9.532 ms after. Interactive tests cover live output, updated evidence, reopening a long output after expanding it, and opening the recorded source URL. The focused activity/output/find suite passed 31 cases in 0.360 seconds. The timing, task summary, transcript and Find suite passed 43 cases in 0.504 seconds. TypeScript passed. [Activity tests](../../../ui/src/components/ActivityTimeline.test.tsx) · [Timing tests](../../../ui/src/components/TaskTimingDetails.test.tsx)

## Packaged release measurement

Linux ARM64 still has a separate two-second native WebDriver field-replacement gate. Before these disclosure changes, one feature-branch attempt passed its 100-task input at 1,933.787 ms. Two combined-branch attempts failed: the first at task 100 (2,039.487 ms), and the second at tasks 50 and 75 (2,008.666 and 2,012.139 ms). This Mac renderer measurement excludes WebDriver transport and native event injection; the unchanged packaged test determines release qualification. [Feature retry](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/47007650019/job/144090034881) · [Combined run](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/47007721296/job/143917230228) · [Combined retry](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/47007721296/job/144231691255)
