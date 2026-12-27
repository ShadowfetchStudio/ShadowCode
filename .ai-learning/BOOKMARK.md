# Bookmark Learning Loop — ShadowCode

Read the rules and unresolved issues before each production run. Only verified corrections count as eliminated work.

The initial six entries cover local diagnostics in UTC. The detailed timings measure selected actions or tests. Whole builds and category scores remain pending. Keep qualification evidence outside the frozen source tree.

## Run History

| Run | Date | Version | Build+Test (s) | Crucible Score | Mistakes / Retries | Time-Wasting Tasks Eliminated | Pre-Flight Rule Added |
| --- | --- | --- | ---: | ---: | --- | --- | --- |
| 1 | 2026-12-27 | e77cb884f9ab + local patch · diagnostic | pending | pending | None recorded | None verified | Repeat agent setup and edit recovery under matched load. Inspect each user path separately. <!-- measured --> |
| 2 | 2026-12-27 | 82a560b2640f + local patch · diagnostic | pending | pending | None recorded | None verified | Repeat agent setup and edit recovery under matched load. Inspect each user path separately. <!-- measured --> |
| 3 | 2026-12-27 | 3.0.2 (1292) · diagnostic | pending | pending | setup-discard ×1 | None verified | Verify the external temporary volume, keep test deadlines and rerun the full workspace. <!-- measured --> |
| 4 | 2026-12-27 | 3.0.2 (1292) · diagnostic | pending | pending | independent-checkout ×1, close-after-scan ×1 | None verified | Verify the external temporary volume, keep test deadlines and rerun the full workspace. <!-- measured --> |
| 5 | 2026-12-27 | 3.0.2 (1292) · diagnostic | pending | pending | None recorded | None verified | Verify the external temporary volume, keep test deadlines and rerun the full workspace. <!-- measured --> |
| 6 | 2026-12-27 | 3.0.2 (1292) · diagnostic | pending | pending | None recorded | None verified | Verify the external temporary volume, keep test deadlines and rerun the full workspace. <!-- measured --> |
| 7 | 2026-12-27 | 3.0.2 (1292) | 5400.039989 | pending | sc26-90 ×1, sc26-93 ×1, sweep-timeout ×1 | None verified | Verify the external SSD for temporary test data before the next sweep. Keep builds on Scratch and surface relay compile failures. <!-- measured --> |
| 8 | 2026-12-27 | 3.0.2 (1293) working candidate | 4.900053 | pending | sc26-92 ×1, sc26-91 ×1 | None verified | Inspect the actual compiler result, both refusal codes and the missing command marker. Require full test identities and check the queue in both styles before scoring. <!-- measured --> |

## Bookmark evidence

<details><summary>Run 1 · ShadowCode scripted workflows · passed · 1.78065 s</summary>

~~~json
{
  "job": "ShadowCode scripted workflows",
  "profile": "macOS stamped / new and returning / one sample",
  "unit": "action",
  "units": 10,
  "seconds": 1.780647667,
  "outcome": "passed",
  "evidence": "k13-inspector-stamped · result 97aafc9eeed1ac33e873f35dff28f9537381dd996607d8c94aa0d74c1819d76f · patch 9e5cac5e446dca035aee2aab66a58d33e6d314c513286e69043952b2feb6685c",
  "issues": {},
  "verified": {},
  "metrics": {
    "new / Open or relaunch (s)": 0.02082675,
    "new / Verify agents (s)": 0.621105375,
    "new / Assign separate tasks (s)": 0.062760833,
    "new / Resolve and undo edits (s)": 0.062869208,
    "new / Interrupt and retry (s)": 0.175398834,
    "returning / Open or relaunch (s)": 0.431191791,
    "returning / Verify agents (s)": 0.105857208,
    "returning / Assign separate tasks (s)": 0.063052417,
    "returning / Resolve and undo edits (s)": 0.055911959,
    "returning / Interrupt and retry (s)": 0.181673292
  },
  "quality": {
    "Workflow efficiency": "partial | Sum of ten scripted durations. Human effort is unmeasured.",
    "Usability": "pending",
    "Reliability": "pending",
    "Performance": "partial | One observation per action. Surrounding method selections differ.",
    "Visual craftsmanship": "pending",
    "Distinctive value": "pending",
    "Accessibility": "pending",
    "Testing": "partial | 19 selected methods passed on a working patch.",
    "Security and data integrity": "pending",
    "Distribution readiness": "pending"
  },
  "next": "Repeat agent setup and edit recovery under matched load. Inspect each user path separately.",
  "run": 1,
  "date": "2026-12-27",
  "version": "e77cb884f9ab + local patch · diagnostic",
  "crucible": null,
  "build_test_seconds": null
}
~~~

</details>

<details><summary>Run 2 · ShadowCode scripted workflows · passed · 2.25178 s</summary>

~~~json
{
  "job": "ShadowCode scripted workflows",
  "profile": "macOS stamped / new and returning / one sample",
  "unit": "action",
  "units": 10,
  "seconds": 2.251782207,
  "outcome": "passed",
  "evidence": "k13-task-stamped · result 5dad342155717d9cbda2049cab5e203641366d759dedca04f4b6910e29e46da0 · patch 9100b3373311c4c869c750cfd4e4d90b899f6d229a123e21a36bfe4a3a32c61a",
  "issues": {},
  "verified": {},
  "metrics": {
    "new / Open or relaunch (s)": 0.020571209,
    "new / Verify agents (s)": 1.304041333,
    "new / Assign separate tasks (s)": 0.065188,
    "new / Resolve and undo edits (s)": 0.157724833,
    "new / Interrupt and retry (s)": 0.127404,
    "returning / Open or relaunch (s)": 0.172985916,
    "returning / Verify agents (s)": 0.098948875,
    "returning / Assign separate tasks (s)": 0.064097541,
    "returning / Resolve and undo edits (s)": 0.104125791,
    "returning / Interrupt and retry (s)": 0.136694709
  },
  "quality": {
    "Workflow efficiency": "partial | Sum of ten scripted durations. Human effort is unmeasured.",
    "Usability": "pending",
    "Reliability": "pending",
    "Performance": "partial | One observation per action. Surrounding method selections differ.",
    "Visual craftsmanship": "pending",
    "Distinctive value": "pending",
    "Accessibility": "pending",
    "Testing": "partial | 21 selected methods passed on a working patch.",
    "Security and data integrity": "pending",
    "Distribution readiness": "pending"
  },
  "next": "Repeat agent setup and edit recovery under matched load. Inspect each user path separately.",
  "run": 2,
  "date": "2026-12-27",
  "version": "82a560b2640f + local patch · diagnostic",
  "crucible": null,
  "build_test_seconds": null
}
~~~

</details>

<details><summary>Run 3 · ShadowCode temporary worktrees · failed · 40.07 s</summary>

~~~json
{
  "job": "ShadowCode temporary worktrees",
  "profile": "Scratch image / 1 worker(s) / 8df8c721f15c",
  "unit": "test",
  "units": 3,
  "seconds": 40.07,
  "outcome": "failed",
  "evidence": "k13-wt-one · result 7f25afe5ddb3aa070a69da77f22ad0abf3b44ae176de6611e6b731297f826d26",
  "issues": {
    "setup-discard": {
      "kind": "rework",
      "count": 1,
      "seconds": null,
      "cause": "The worktree check exceeded its deadline on the Scratch image. Attribution is pending.",
      "change": "Repeat setup-discard with the same binary and deadlines on separately verified storage."
    }
  },
  "verified": {},
  "metrics": {
    "Supervisor elapsed (s)": 62.624139
  },
  "quality": {
    "Workflow efficiency": "pending",
    "Usability": "pending",
    "Reliability": "fail | Worktree timeout observed.",
    "Performance": "partial | libtest time excludes supervisor startup. Different media are separate profiles.",
    "Visual craftsmanship": "pending",
    "Distinctive value": "pending",
    "Accessibility": "pending",
    "Testing": "partial | 2 of three selected checks passed.",
    "Security and data integrity": "pending",
    "Distribution readiness": "pending"
  },
  "next": "Verify the external temporary volume, keep test deadlines and rerun the full workspace.",
  "run": 3,
  "date": "2026-12-27",
  "version": "3.0.2 (1292) · diagnostic",
  "crucible": null,
  "build_test_seconds": null
}
~~~

</details>

<details><summary>Run 4 · ShadowCode temporary worktrees · failed · 20.54 s</summary>

~~~json
{
  "job": "ShadowCode temporary worktrees",
  "profile": "Scratch image / 4 worker(s) / 8df8c721f15c",
  "unit": "test",
  "units": 3,
  "seconds": 20.54,
  "outcome": "failed",
  "evidence": "k13-wt-group · result 46c0419bf96801d6ddfdd8dd8bc491aa5367179b5b25f19360e5f0c14a7741ff",
  "issues": {
    "independent-checkout": {
      "kind": "rework",
      "count": 1,
      "seconds": null,
      "cause": "The worktree check exceeded its deadline on the Scratch image. Attribution is pending.",
      "change": "Repeat independent-checkout with the same binary and deadlines on separately verified storage."
    },
    "close-after-scan": {
      "kind": "rework",
      "count": 1,
      "seconds": null,
      "cause": "The worktree check exceeded its deadline on the Scratch image. Attribution is pending.",
      "change": "Repeat close-after-scan with the same binary and deadlines on separately verified storage."
    }
  },
  "verified": {},
  "metrics": {
    "Supervisor elapsed (s)": 20.568865
  },
  "quality": {
    "Workflow efficiency": "pending",
    "Usability": "pending",
    "Reliability": "fail | Worktree timeout observed.",
    "Performance": "partial | libtest time excludes supervisor startup. Different media are separate profiles.",
    "Visual craftsmanship": "pending",
    "Distinctive value": "pending",
    "Accessibility": "pending",
    "Testing": "partial | 1 of three selected checks passed.",
    "Security and data integrity": "pending",
    "Distribution readiness": "pending"
  },
  "next": "Verify the external temporary volume, keep test deadlines and rerun the full workspace.",
  "run": 4,
  "date": "2026-12-27",
  "version": "3.0.2 (1292) · diagnostic",
  "crucible": null,
  "build_test_seconds": null
}
~~~

</details>

<details><summary>Run 5 · ShadowCode temporary worktrees · passed · 2.66 s</summary>

~~~json
{
  "job": "ShadowCode temporary worktrees",
  "profile": "external SSD / 1 worker(s) / 8df8c721f15c",
  "unit": "test",
  "units": 3,
  "seconds": 2.66,
  "outcome": "passed",
  "evidence": "k13-wt-sweep-nv1 · result 56d948763ecb4f416ac6ebd5e4e2e69aab63cb5fb0c285cb06847d627bf7abb2",
  "issues": {},
  "verified": {},
  "metrics": {
    "Supervisor elapsed (s)": 2.675991
  },
  "quality": {
    "Workflow efficiency": "pending",
    "Usability": "pending",
    "Reliability": "partial | One focused pass on different storage. Original failures remain open.",
    "Performance": "partial | libtest time excludes supervisor startup. Different media are separate profiles.",
    "Visual craftsmanship": "pending",
    "Distinctive value": "pending",
    "Accessibility": "pending",
    "Testing": "partial | 3 of three selected checks passed.",
    "Security and data integrity": "pending",
    "Distribution readiness": "pending"
  },
  "next": "Verify the external temporary volume, keep test deadlines and rerun the full workspace.",
  "run": 5,
  "date": "2026-12-27",
  "version": "3.0.2 (1292) · diagnostic",
  "crucible": null,
  "build_test_seconds": null
}
~~~

</details>

<details><summary>Run 6 · ShadowCode temporary worktrees · passed · 1.3 s</summary>

~~~json
{
  "job": "ShadowCode temporary worktrees",
  "profile": "external SSD / 4 worker(s) / 8df8c721f15c",
  "unit": "test",
  "units": 3,
  "seconds": 1.3,
  "outcome": "passed",
  "evidence": "k13-wt-sweep-nv4 · result 59c81188500f91525eacfce18524ff093278e0b3565cfc7996fcb0a81148481e",
  "issues": {},
  "verified": {},
  "metrics": {
    "Supervisor elapsed (s)": 1.316325
  },
  "quality": {
    "Workflow efficiency": "pending",
    "Usability": "pending",
    "Reliability": "partial | One focused pass on different storage. Original failures remain open.",
    "Performance": "partial | libtest time excludes supervisor startup. Different media are separate profiles.",
    "Visual craftsmanship": "pending",
    "Distinctive value": "pending",
    "Accessibility": "pending",
    "Testing": "partial | 3 of three selected checks passed.",
    "Security and data integrity": "pending",
    "Distribution readiness": "pending"
  },
  "next": "Verify the external temporary volume, keep test deadlines and rerun the full workspace.",
  "run": 6,
  "date": "2026-12-27",
  "version": "3.0.2 (1292) · diagnostic",
  "crucible": null,
  "build_test_seconds": null
}
~~~

</details>

<details><summary>Run 7 · ShadowCode Rust workspace sweep · failed · 5400.04 s</summary>

~~~json
{
  "job": "ShadowCode Rust workspace sweep",
  "profile": "mac-mini-1292-physical-scratch-serial",
  "unit": "sweep",
  "units": 1,
  "seconds": 5400.039989,
  "outcome": "failed",
  "evidence": "k13-wt-sweep · result ccc0b89bc25dd74a0927bf6d95c14264c0b5d18331246c3615b9a63bd25dbe69 · reconciliation f8bb27e8716e98a6e0537a3199be9d5465adb2158d7e1b575877aef8e1e34f8a",
  "issues": {
    "sc26-90": {
      "kind": "rework",
      "seconds": null,
      "count": 1,
      "cause": "The concurrent settings case timed out on the physical Scratch image.",
      "change": "Retain the original 20-second assertion and check the entire group on verified external storage."
    },
    "sc26-93": {
      "kind": "mistake",
      "seconds": null,
      "count": 1,
      "cause": "A failed relay compilation returned early as success. The identity did not reconcile.",
      "change": "Require compilation and verify both refusal paths without discarding compiler errors."
    },
    "sweep-timeout": {
      "kind": "rework",
      "seconds": null,
      "count": 1,
      "cause": "The supervisor stopped at 90 minutes with 404 identities unmatched.",
      "change": "Inspect each missing identity. Use fresh temporary storage for file-heavy fixtures."
    }
  },
  "verified": {},
  "metrics": {
    "Configuration group (s)": 70.09,
    "Recovery group (s)": 2477.14,
    "Unmatched tests (count)": 404
  },
  "quality": {
    "Workflow efficiency": "pending",
    "Usability": "pending",
    "Reliability": "fail | Concurrent settings failed. Six focused checks later passed on another device. Verify on the new build.",
    "Performance": "partial | 17 recovery checks took 2477.14 seconds here. The same executable took 59.75 seconds in a separate SSD probe. Neither measures application launch speed.",
    "Visual craftsmanship": "pending",
    "Distinctive value": "pending",
    "Accessibility": "pending",
    "Testing": "fail | 45 groups ended. 1111 success identities, 15 ignored, one timeout failure, 404 unmatched. No campaign credit.",
    "Security and data integrity": "fail | The relay refusal test returned early on a compiler error. No claim of relay coverage.",
    "Distribution readiness": "pending"
  },
  "next": "Verify the external SSD for temporary test data before the next sweep. Keep builds on Scratch and surface relay compile failures.",
  "run": 7,
  "date": "2026-12-27",
  "version": "3.0.2 (1292)",
  "build_test_seconds": 5400.039989,
  "crucible": null
}
~~~

</details>

<details><summary>Run 8 · ShadowCode local update · partial · timing pending</summary>

~~~json
{
  "job": "ShadowCode local update",
  "profile": "mac-mini-queue-recovery-v1",
  "unit": "build",
  "units": 1,
  "seconds": null,
  "outcome": "partial",
  "evidence": "k13-1293-native-a · result 3c576231f80fb93a6e9c22071a90bfaecfb880dc3750b9119ea85bfae233a62b · working sources before candidate freeze",
  "issues": {
    "sc26-92": {
      "kind": "mistake",
      "seconds": null,
      "count": 1,
      "cause": "Restore could overwrite an omitted original or lose a database journal after a failed swap.",
      "change": "Require the safety copy to cover each original and preserve the recovery directory on a failed journal rollback."
    },
    "sc26-91": {
      "kind": "rework",
      "seconds": null,
      "count": 1,
      "cause": "Repeated task prompts could share the same spoken control label.",
      "change": "Verify one, three and four tasks, duplicate prompts and live renumbering with both Swift control styles."
    }
  },
  "verified": {},
  "metrics": {
    "Focused source checks (s)": 4.900053
  },
  "quality": {
    "Workflow efficiency": "pending",
    "Usability": "pending",
    "Reliability": "partial | Recovery and restart assertions revised. Compilation and execution pending.",
    "Performance": "pending",
    "Visual craftsmanship": "pending",
    "Distinctive value": "pending",
    "Accessibility": "pending",
    "Testing": "partial | Strict C compilation and two refusal probes passed. Rust formatting and Swift parsing only.",
    "Security and data integrity": "partial | Missing proxy and busy port both returned 125. Neither started its command. Database rollback verification remains open.",
    "Distribution readiness": "pending"
  },
  "next": "Inspect the actual compiler result, both refusal codes and the missing command marker. Require full test identities and check the queue in both styles before scoring.",
  "run": 8,
  "date": "2026-12-27",
  "version": "3.0.2 (1293) working candidate",
  "build_test_seconds": 4.900053,
  "crucible": null
}
~~~

</details>
