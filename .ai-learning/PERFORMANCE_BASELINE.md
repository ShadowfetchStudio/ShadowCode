# Performance baseline (Apple M6, 12 cores, 24 GB unified memory, macOS 27.2.1)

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
