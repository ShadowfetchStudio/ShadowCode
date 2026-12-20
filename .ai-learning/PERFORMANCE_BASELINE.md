# Performance baseline

[Crucible R23](CRUCIBLE_2026-12-20_R23.md) · With 10,000 earlier messages, quiet optimized median fills took 19.4 ms for 230 and 45.6 ms for 500. The packaged window peaked at 66.53 ms for one send in the quiet repeat. Track these measurements separately.

[Round 20](CRUCIBLE_2026-12-19_R20.md#short-drafts-and-long-transcripts) · In 72 matched Release reads per build, 68 → 0 draft waits exceeded 50 ms during a 50,000-message conversation read. The extra reader used two descriptors in these large rooms. History p95 increased in two of three comparisons. This is a draft lookup measurement, separate from window rendering.

[Round 20, window observations](CRUCIBLE_2026-12-19_R20.md#sidebar-responsiveness) · An instrumented low-priority test window eventually responded after 84.8 seconds during extreme system load. Record this as a failure against the five-second limit. Compare input, time to resume on the main actor, the reverse action and layout separately at normal priority.

[Round 20, idle maintenance](CRUCIBLE_2026-12-19_R20.md#idle-maintenance-on-its-own-connection) · Under a forced wait, the original store was unavailable for eight seconds. A separate worker allowed reads and writes to complete. In the repeated Debug comparison, 16 → 1 of 48 sends exceeded 50 ms. Keep the cost of later cleanup, the shared Mac and the different build drivers visible. Recheck with equivalent Release binaries.

[Round 20, checkpoint comparison](CRUCIBLE_2026-12-19_R20.md#when-maintenance-and-a-send-meet) · Moving work into a burst improved the recurring room simulation but increased slow sends in the window. Preserve the 8,000-frame safety limit. Measure a new send during idle maintenance separately from a continuous burst.

[Round 20, build 958](CRUCIBLE_2026-12-19_R20.md#first-run-with-the-common-load-driver) · With a refresh listener, the optimized library had zero sends over 50 ms out of 14,600 across four conditions. In the window with 10,000 earlier messages, 17 of 2,000 sends exceeded 50 ms, up to 1,230.51 ms. The counts come from different fixtures. Report both and keep window measurements with their reopen checks.

[Round 20](CRUCIBLE_2026-12-19_R20.md) · macOS 27.3, Apple M6, 12 cores and 24 GiB. Builds 930 → 947, Release kit, external APFS, scripted approval, three competing compute workers and a writer. In 20 fills per cell the 10,000-message median batches fell from 140.95 to 35.50 ms at 230 turns and from 344.60 to 75.50 ms at 500. Across both histories and sizes, 58 → 1 sends exceeded 50 ms in 29,200 sends per build. With no added workers a larger repeat measured 103 → 4 in 58,400. In a fresh-only reversed repeat the count rose from 1 to 6 in 46,720. These times exclude the Mac window. At 6,000 rapidly replaced rooms the shared scheduler used 14.173 MiB versus 35.204 MiB. See the report for host load, maximums and display catch-up.

[Round 15 · build 909](R15_FOLLOWUP.md) · 230 queued messages, median 8,890 ms before and 2,918.5 ms after. Peak sampled resident memory went from 281.2 to 186.3 MiB. Workload and concurrency caveats accompany the measurements.

[Round 15 · build 905](CRUCIBLE_2026-12-17_R15.md) · Guarded save, five ABCCBA rounds: build 904 219.2, 230.7, 450.9, 5129.9 µs at 4 KiB, 64 KiB, 1 MiB, 16 MiB; first fix with `fcopyfile` 272.5, 279.0, 528.9, 4743.2; final 237.1, 245.2, 488.8, 4813.2. Direct metadata calls save 8–13% below 16 MiB; the safety checks cost 15–38 µs against build 904.

**Round 12 · 3.0.1 build 899** · [Review](CRUCIBLE_2026-12-17_R12.md). In five interleaved runs per watchdog on a busy machine, the new-user "connect a permitted test agent" job took a median 1211.8 ms with the round 11 watchdog and 337.8 ms with the new one; interrupting one task took 335.4 and 132.8 ms, and the returning retry 440.0 and 267.8 ms. Stopping `/bin/cat` after end of input under the watchdog fell from 305.3 to 11.5 ms (median of five). Other jobs varied with load and are not compared.

**Round 11 · 3.0.1 build 898** · [Review](CRUCIBLE_2026-12-17_R11.md). One isolated replay took 45.2, 948.5, 87.9, 180.9 and 332.1 ms for the five jobs. Returning launch took 9.0 ms and interrupted retry took 396.3 ms. Gateway p95 measured 56.8 and 61.1 ms under concurrent load. Both waves returned zero incorrect responses. Small samples do not establish a latency improvement.

**Round 10 · 3.0.1 build 897** · [Review](CRUCIBLE_2026-12-17_R10.md). Three matched 200-cycle runs per revision: resolve medians 5.48, 5.62, 5.88 ms before and 5.59, 6.64, 5.22 ms after; Undo medians 0.32 ms before and 0.37, 0.53, 0.34 ms after. The saved journal adds little time under concurrent load. No speedup is claimed.

**Round 9 · 3.0.1 build 896** · [Review](CRUCIBLE_2026-12-17_R9.md). Across 25 new profiles the five job medians were 23.8, 730.2, 71.1, 144.0, 324.6 ms. Returning startup took 2.6 ms. Concurrent retry through a second failure took 372.0 ms. Ten gateway p95 samples ranged from 3.7 to 617.6 ms with no wrong responses. Full-suite p95 was 57.6 and 3.9 ms. These small waves cannot establish a latency guarantee. The ten-minute isolated endurance test reported `ENDURANCE done rounds=16 served=1512 footprintMB first=14.5 last=16.8 slopeMBperHour=9.06 filesFirst=27 filesLast=27 filesPerHour=-24.86`.

**Round 8 · 3.0.1 build 895** · [Review](CRUCIBLE_2026-12-17_R8.md). Across 25 fresh fixture runs, job medians in milliseconds were 23.9, 770.6, 95.0, 178.2, 328.3 for opening, connecting, assigning, resolving with Undo and interrupting one agent. Returning startup took 4.8 ms and reaching a second isolated failure took 396.2 ms. Ten post-burst p95 samples ranged from 9.4 to 612.6 ms. The two full-suite samples reached 610.2 and 617.5 ms under concurrent load. Each percentile uses only ten sequential requests. No speedup is claimed.

The separate 30-minute local gateway endurance run started on the pre-change revision. It is baseline evidence only. Its final counters were `ENDURANCE done rounds=47 served=4473 footprintMB first=14.0 last=18.0 slopeMBperHour=3.37 filesFirst=31 filesLast=31 filesPerHour=0.56`.

**Round 5 · 3.0.1 build 892** · [Review](CRUCIBLE_2026-12-16_R5.md). See the minute samples, app process scans and action timings under Acceleration and Refinement.

All figures measured on this Mac on 2026-12-15 unless marked otherwise. Tools: `top`,
`footprint`, `vmmap`, llama-server's own timings, `scratch/shadowcode-build/bench/bench.py`
(same OpenAI-compatible requests for each backend: load until /health is ok, a ~1,870-token
prefill, three 256-token streamed generations).

## Native app (ShadowCode Test 3.0.0, Release, signed)
| Measure | Result | How |
|---|---|---|
| Launch, exec to first window | 0.39, 0.41, 0.55 s warm; 0.86-1.82 s earlier runs; 2.3 s and 6.6 s on the first launch after a fresh signature | `ctl.sh start`: process start to `CGWindowList` showing the window |
| Idle CPU, room open, model unloaded | 0.0, 0.1, 0.3, 0.0 % | `top -l 4 -s 5 -pid` after 20 s idle |
| Idle memory (app) | 56 MB physical footprint (peak 60 MB) | `footprint -p` |
| Helper processes at idle | none (llama-server starts on the first agent request; Hermes per room session) | `pgrep` |
| Processes left after Quit | none (every run) | `pgrep -fl "hermes_cli|llama-server|shadowcode-watchdog"` |
| Bundle size | 32 MB (app 3.0.0 incl. llama-server with embedded Metal shaders) | `du -sh` |
| Release zip | 13.2 MB | `ditto -c -k` |

## After UI milestone 1.5a (same Mac, Release `.test` build, 2026-12-15)
| Measure | M1 | 1.5a | How |
|---|---|---|---|
| Launch, exec to first window | 0.39-0.55 s warm | 0.40, 0.41, 0.43 s warm | `perf/perf.sh` (3 launches) |
| Idle CPU, room open, model unloaded | 0.0-0.3 % | 0.0, 0.0, 0.1 % | `top -l 4 -s 5 -pid` |
| Idle memory (app) | 56 MB | 59-63 MB | `footprint -p` |
| Open a 1,000-message room (to the last message in AX) | — | 0.17 s; 63-67 MB | synthetic room (`perf/make_transcript.py`: Markdown, code blocks, lists) |
| Scroll the whole 1,000-message transcript, bottom to top in ~7 s (360 scroll-bar steps) | — | 69-82 % of one core while moving, 0 % within 2 s of stopping | `ax_driver scrollbar`, `top` 2 s samples |
| Memory after scrolling the whole transcript both ways | — | 91 MB (84 MB at the top) | `footprint -p` |
| Idle after scrolling and find | — | 0.0-0.1 % CPU | `top` |
| Find "Reply 4" in 1,000 messages | — | 1 of 55 matches (correct count) | find bar |
| Processes left after Quit | none | none | `pgrep` |

Notes: wheel events posted to a background app's pid were not delivered (the transcript
didn't move), so scrolling was driven by the scroll bar's AX value; frame times were not
measured. Qwen3 4B "Measure Speed" in the app: 40.8 tok/s generation, 1,147 tok/s prompt
(394-token prompt, 128 tokens), 15.0 s load, 7.80 GB footprint incl. weights.

## After UI milestone 1.5b (same Mac, Release `.test` build, 2026-12-15)
| Measure | 1.5a | 1.5b | How |
|---|---|---|---|
| Launch, exec to first window | 0.40-0.43 s | 0.43, 0.43, 0.41 s warm | `perf/perf-15b.sh` (3 launches) |
| Idle CPU, room open, menu bar item on | 0.0-0.1 % | 0.0, 0.0, 0.0 % | `top -l 4 -s 5 -pid` |
| Idle memory (app) | 59-63 MB | 62 MB | `footprint -p` |
| Menu bar popover open (2 s resource polling) | — | 0.1-0.2 %, 69 MB | same |
| Popover closed again (polling stopped) | — | 0.0 % | same; also `CompanionModelTests` |
| Quick Chat panel open | — | 0.0 %, 72 MB | same |
| Models page (resource polling) / Inbox after it | — | 0.1-0.5 % / 0.0 %, 73-74 MB | same |
| Processes left after Quit | none | none | `pgrep` |
| Helpers after kill -9 of the app | — | llama-server gone at once (watchdog); Hermes `gateway run --idle-exit` exits by itself ~30 s later | `pgrep` |

Regression caught before release: an App-level `@AppStorage` made the main thread spin at
~98 % CPU right after launch (LEARNINGS, FAILED_APPROACHES); measured 0.0 % after the fix.
Live resource monitor readings (Qwen3 4B, 64K context): model 7.56-7.74 GB, generation
57.8 tok/s "now" during a short reply, 33.7 tok/s since-load average after the approval
run; Measure Speed (1.5a) gave 40.8 tok/s on its fixed 128-token benchmark.

## Inference backend choice (Qwen3 4B Instruct 2507)
| Backend | Decode tok/s | Prefill tok/s | Server footprint | Extra runtime |
|---|---|---|---|---|
| llama.cpp b13331 Metal, Q4_K_M | 33.5 | 948 | 2,158 MB | none (one binary) |
| MLX LM, 4-bit | 35 | 1,155 | 3,534 MB | 466 MB Python runtime |
Chosen: llama.cpp (DESIGN_DECISIONS D5).

## Qwen3 4B in the app (64K context, flash attention, q8_0 KV cache)
- Model "Using 4.92 GB" footprint (KV + compute) + 2.50 GB mapped weights; estimate 7.68 GB.
- Hermes wizard reply check: 42.0 s (first request includes Hermes start and model load).
- Room question ("What does calc.py do?"): about 22 s, 2 tool calls.
- Edit request to approval card: 6 s after send.
- Server timings during Hermes turns: prompt 540-1,278 tok/s, generation 35-47 tok/s.

## Muse Glimmer 30B Heretic IQ3_M (owner's test model, 12,818,272,608 bytes)
Architecture `muse-glimmer` (dense, 52 layers, 2 KV heads x 128, sliding window 2,048 on 39
of 52 layers, 13 full-attention layers), so 64K context costs ~0.46 GB of q8_0 KV cache.
Hermes requires at least 64,000 tokens of context (`agent/model_metadata.py`
MINIMUM_CONTEXT_LENGTH), so 64K was used rather than 8-16K.

Standalone (`bench.py`, ctx 65,536, `--flash-attn on`, q8_0 K/V, 6 threads):
| Measure | Result |
|---|---|
| Server ready (cold, weights read from the NVMe) | 55.9 s (about 46 s loading weights) |
| Prefill, 1,821-token prompt | 150 tok/s average (141-199 per run) |
| Time to first token, short prompt | 1.22 s |
| Decode, 256 tokens x 3 | 7.8 tok/s (8.5, 7.6, 7.8) |
| Server physical footprint after runs | 1,111 MB (weights are file-mapped and not counted) |

In the app through Hermes (same settings):
| Measure | Result |
|---|---|
| Model load (in the app's log) | 46.2 s |
| Wizard reply check (Hermes start + load + 4,024-token prompt + reply) | 96.9 s; prompt 182 tok/s, generation 8.2 tok/s |
| Edit task: send to approval card | 136 s |
| Edit task: approve to finished | 89 s; 9 turns, 6,794 tokens; file changed correctly |
| Memory shown in Models | footprint 0.95-1.05 GB + 12.82 GB mapped weights (the panel now adds the weights) |
| System pressure | swap used rose from 4.25 GB to 7.4 GB of 8 GB during the session, 14 % memory free (other apps were open). It fits the 16 GB budget but leaves little headroom on 24 GB. |

## Tauri 2.x comparison: not run
- No 2.x Tauri build exists on this Mac (`/Applications/ShadowCode.app` is not present), and
  building and launching it under the real bundle id would use the owner's real
  `~/Library` data and WebKit storage. Not done; numbers from the upstream Linux QA notes
  (`KNOWN_ISSUES` 2.x #9: WebKitWebProcess idle 120-180 % CPU without a DRM render node) are
  a different platform and are not comparable.

## Milestone 1.6: one shared model, two agents (2026-12-15)
Muse Glimmer 30B Heretic IQ3_M (referenced in place, 64K context, one slot), Hermes Agent
and OpenClaw 2026.12.8 in one room, one message to both (`LiveOpenClawTests.
hermesAndOpenClawShareOneLoadedModel`, log `logs/live-shared-glimmer-2.log`). Other apps
were open; swap was already 11.6 GB used of 12 GB before the run.

| Measure | Result | How |
|---|---|---|
| llama-server processes during the run | 1 (one pid seen serving; `pgrep -x llama-server` = 1) | test assertion |
| Queue | most waiting at once 1; holders OpenClaw then Hermes; Hermes waited behind OpenClaw | gateway queue updates |
| Model load (cold, under swap pressure) | 88.8 s | llama-server log |
| Time to first token, OpenClaw (first in line) | 135 s from send (prompt 7,477 tokens) | first streamed text |
| Time to first token, Hermes (second in line) | 203 s from send (prompt 4,050-4,680 tokens, after OpenClaw's turn) | first streamed text |
| Both replies done | 208 s | test |
| Prefill | 117-160 tok/s (7,477 tokens in 57-64 s) | llama-server timings |
| Decode | 6.0-7.1 tok/s (6.67 tok/s over the run) | llama-server timings, `/metrics` |
| Memory, peak | llama-server footprint 0.68 GB + 12.8 GB file-mapped weights; agents 0.76 GB over 5 processes (Hermes, OpenClaw Gateway, ACP bridge, watchdogs); ShadowCodeKit test host 16 MB; macOS reported 3.35 GB available of 24 GB | `Coordinator.resourceSnapshot` sampled every second |
| Swap | 11.64 GB used before, 9.78 GB after (total grew 12 → 14 GB during the run) | `sysctl vm.swapusage` |
| Gateway | served 5, cancelled 1, context refusals 0, refused loads 0 | `gatewayStats()` |

Notes:
- With one slot and two agents, each turn change re-reads the whole prompt: OpenClaw's
  ~7.5K-token prompt costs about a minute of prefill each time on this model, so the
  second agent's first token arrives after the first agent's whole turn plus its own
  prefill. Keeping both prompts' KV cache (llama-server slot save/restore or prompt-cache
  reuse) is in IMPROVEMENT_BACKLOG.
- An earlier run of the same test (`logs/live-openclaw-glimmer-1.log`) counted the
  watchdog as a second llama-server (`pgrep -f` matched its arguments); the count now
  matches the process name.

OpenClaw alone (Muse Glimmer, `logs/live-openclaw-glimmer-1.log`): connection check 137 s
with a cold load; a trivial reply 69 s (prompt ~8,700 tokens); approved edit and denied
edit each 1-3 minutes depending on the model's retries. With Qwen3 4B (`live-openclaw-qwen-3.log`):
check 18 s, reply 9.7 s, whole approve/deny test 41 s.

Same shared-room test with Qwen3 4B Instruct 2507 Q4_K_M (`logs/live-openclaw-qwen-4.log`,
the model the owner allowed for the remaining live runs): one llama-server; most waiting
1; OpenClaw's first token 18.5 s and Hermes's 24.2 s after the send (Hermes waited behind
OpenClaw); both done 27.8 s; 31.6 tok/s; model footprint 7.71 GB, agents 0.55 GB over 4
processes; gateway served 5, cancelled 0 (after the served-then-closed fix); swap 6.56 →
9.60 GB used (other apps open). OpenClaw alone with Qwen3 4B: check 45.8 s (cold load),
reply 26.1 s, whole approve/deny test 101 s.

### App launch and idle, 1.6 against 1.5b (same Mac, same data folder, `.test` builds)
1.5b built from 7fbb8ec into `b15b/` for a like-for-like run (`perf/perf-16-baseline15b.sh`,
`logs/perf-1.6-baseline-15b.log`); 1.6 `perf/perf-16.sh` twice (`logs/perf-1.6*.log`).
The data folder now holds more rooms and messages than at the 1.5b measurement, so both
are slower than the 1.5b figures above.

| Measure | 1.5b | 1.6 (run 1 / run 2) |
|---|---|---|
| Launch to window, warm (runs 2-3) | 0.55, 0.54 s | 0.62, 0.54 / 0.47, 0.47 s |
| First launch after a new signature | 1.06 s | 1.33 / 0.86 s |
| Idle CPU, room open, menu bar item on | 0.0 % | 0.3, 0.0, 0.0 / 0.0 % |
| Idle footprint | 63 MB | 71 / 64 MB |
| Menu bar popover open (2 s polling) | 0.1 %, 70 MB | 0.0-0.1 %, 74 / 71 MB |
| Models page (polling) | 0.1 %, 80 MB | 0.1-0.2 %, 83 / 82 MB |
| Inbox | 0.0 % | 0.0 / 1.1, 1.1, 0.0 % (settling after the page change) |
| Helpers left after Quit | none | none (OpenClaw included) |

## Milestone 2: ShadowBridge connected (same Mac, `.test` Release build, 2026-12-15)
`perf/perf-m2.sh` (`logs/perf-m2.log`): the same build launched three times with a data
folder that has no bridge (`ui/data-m2-off`) and three times connected to the isolated T3
Code server with three shared projects and 15 threads (`ui/data-m2`).

| Measure | No bridge | Bridge connected |
|---|---|---|
| Launch to window, 3 runs | 0.44, 0.42, 0.41 s | 0.43, 0.43, 0.43 s |
| Idle CPU on Inbox (6 x 5 s samples) | 0.0 % each | 1.7 % (first sample, connecting), then 0.0 % x5 |
| Idle footprint on Inbox | 51 MB | 50 MB |
| Mission Control on screen (20 s refresh), 8 x 5 s | — | 0.1-0.5 % (0.5 % on the samples with a refresh) |
| Footprint with Mission Control shown | — | 62 MB |
| TCP connections to T3 Code | — | 4 (three event streams + one request connection) |

Event latency (`LiveT3BridgeTests`, logs `live-t3-bridge-1..3.log`): T3 Code's `occurredAt`
to the event arriving in ShadowCode, and to Mission Control's data being updated (thread
re-read and stored). 9 `thread.run_settled` events over 3 runs:
received 3.5-5.7 ms (median 5.0 ms) except the first event of the first run, 163.8 ms;
applied 9.8-15.4 ms (median 11.6 ms), first event 192.0 ms. Launch of a thread with T3
Code's CLI to Mission Control updated: 0.29-2.54 s (mostly the fake agent's run).


## Milestone 3 close-out (same Mac, Release `.test` build at d1a7ba9, 2026-12-15)
`perf/perf-m3.sh` (`logs/perf-m3.log`), data folder from the Actions UI run (Hermes
connected, a room with a document card, a fetch card and a PDF link).

| Measure | M2 | M3 | How |
|---|---|---|---|
| Launch to window, 3 runs | 0.41-0.44 s | 0.61, 0.41, 0.57 s | `ax_driver window-id` polling |
| Idle CPU, room open | 0.0 % | 0.0 % x5 | `top -l 6 -s 5` |
| Idle footprint | 50-51 MB | 60 MB (63 MB on Activity) | `footprint -p` |
| Helpers at idle | none | none | `pgrep` |
| Processes left after Quit | none | none | `pgrep` |
| Bundle | — | 42 MB (32 MB at M1; agent logos, licences, new code) | `du -sh` |
| Release zip | 15.0 MB | 15.7 MB | `ditto -c -k --keepParent` |

ShadowCode's tools with Hermes + Qwen3 4B (live tests and the UI run): document card
8-13 s after Send, PDF saved and reply 3-4 s after approval; fetch card 2.0 s after Send
with `tool_search` off (4.2-4.7 s with it on); a 3-page PDF renders in about 0.1 s (debug
build, `rendersAReadablePDFWithPagesAndATitle`).

## Stress check (2026-12-15, commit 24228b8; fake model server)
| Measure | Result |
|---|---|
| Gateway storm, 8 agents x 30 mixed steps | 46-57 s a run; 135-146 served, about 50 cancelled by design; open, active and waiting 0 afterwards |
| Same storm after the restart fix (8ec4b84) | 53.2 s; 144 served, 56 cancelled |
| Crash recovery, fake server | first success 0.42 s after the crash (0.49-0.51 s after the fix, with every request in the window answered 200 instead of 502) |
| Idle test app footprint | 112 MB, flat for 8 minutes, 0 leaks |
| Test process during the storm | 18.9 to 19.0 MB |

## Crucible 2026-12-16 (branch `crucible/2026-12-16`; same Mac, shared with other agents)
Every timing has its `uptime` beside it; load was high for most of the day, so compare with
care. Report: `.ai-learning/CRUCIBLE_2026-12-16.md`; logs in `scratch/crucible/work/shadowcode/logs/`.

| Measure | Before | After | How |
|---|---|---|---|
| `swift build --build-tests` (debug, clean scratch) | 18.95 s (9:04, load 7.7-9.9) | — | `logs/build-plain-baseline.log` |
| Full suite (test time) | 265 + 38 tests: 15.2, 15.3 s (9:04) | 299 + 39 tests: 15.6, 16.0 s (10:04, load ~8) | `swift test`, twice each |
| Thread Sanitizer, full suite | 48.7 s, 0 warnings | 39.8 s wall, 0 warnings | `heavy.lock` |
| Address Sanitizer, full suite | 46.4 s, passed | 26.3 s wall, 0 errors | `heavy.lock` |
| HTML to text, hostile input (debug) | 32 KB of "<": 13.3 s; 8,000 "<!--": 8.8 s; 4,000 "<script>": 2.45 s | seven hostile 2 MB pages: 3.8 s in all | `HTMLTextHardeningTests` |
| Markdown heading line of 16,000 spaces (debug) | 4.3 s | under 0.1 s | `MarkdownHardeningTests` |
| Half-sent gateway connections | 300 of 300 held after 11 s | at most 64 at once; each closed after 30 s | `probes/d6-before.txt`, `GatewayConnectionLimitTests` |
| Stop during a real Qwen3 4B load, second agent waiting | 2 loads, "didn't start: CancellationError" | 1 load, waiting agent served | `LiveSchedulerTests`, `model.lock` 9:42 |
| Launch to first window, installed `.test` Release build, fresh home | — | 0.78 s first launch of the new signature; 0.33, 0.40 s warm; 0.38 s after SIGKILL | `launch-check.sh` (CGWindowList), `perf.lock`, 10:03, load 9.6-14.2 |
| Idle (onboarding), fresh home | — | 0.0-0.1 % CPU, 44-45 MB footprint | `top`, `footprint -p` |
| Gateway storm (fake server), 8 agents x 30 | 46-57 s (2026-12-15) | 51.0 s; 142 served, 45 cancelled, 0 wrong (9:35, load 5.6) | `SHADOWCODE_STRESS=1` |
| Crash recovery, fake server | 0.49-0.51 s | 0.46 s | same |
| Endurance 30 min, fake model, nice 10 (`scripts/endurance.sh 30`) | — | 4,523 replies, 0 wrong; footprint 14.4 to 18.7 MB, slowing; CPU 1.4-5.7 % | 9:40 load 9.8 to 10:11 load 3.7 |
| Endurance 60 min | — | 8,487 replies, 0 wrong; footprint 15.0 to 18.7 MB, 0.76 MB/h after the first quarter; RSS from outside 53 to 29 MB; CPU 1.2-3.7 %; open files flat | 10:11 load 3.6 to 11:11 load 17.8 |
| Gateway memory kept after 60 s idle (malloc in use) | — | chat request 0.7 KB, GET /v1/models 0.19 KB, refused 0.02 KB; 7-8 KB per closed connection for 40-60 s (Network.framework) | probes, KNOWN_ISSUES 65 |
