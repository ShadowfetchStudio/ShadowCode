# ShadowBot profile and project room qualification

The December 2 Mac acceptance used generated project files, isolated profiles and the real native service dispatcher. No paid model or external messaging service took part. The room and profile tests use the same SQLite store and handlers as the desktop app.

| Workflow | Evidence on Apple Silicon |
| --- | --- |
| Concurrent edits | The same two-editor probe ran against the cached baseline debug core and the candidate debug core. Both editors began with one saved profile. Editor A changed its label. Editor B sent its original profile snapshot and a change to standing instructions. The baseline accepted B and erased A's label. The candidate rejected B and preserved A's label. A fresh read followed by a new save succeeded in the integration regression. Legacy callers can omit the precondition. |
| File references and teaching | Reopening a profile retained its project paths, previous standing instructions and named procedures. Only the owner's guidance included the available path name and steps. The guide's contents stayed out of the generated prompt. Removing a file omitted its path until the file returned. Clearing the profile lists removed them from both prompt and store. Invalid, duplicate, oversize and secret references left the original profile intact. |
| Knowledge picker | A native fixture held 15 matching files, a directory, a recognized secret filename, a symlink on Unix and an outside-project file. The picker returned eight or fifteen valid paths depending on the limit. Four React tests covered editing multiple lines, validation and correction, adding a matched file, failed searches, retry and stale response handling. |
| Project room | Two overlapping sends with one request ID produced one receipt. Reordering the same recipients returned that receipt. Reusing the ID for different text failed. Recipient snapshots survived deletion. Reopening preserved both history pages. A real profile backup held the committed posts and surviving recipient receipts. Posting left both bot job lists idle. |
| Local boundaries | The selected-project bot Library rejected ordinary conversations and other projects' bot IDs. The room rejected mismatched project selection and invalid recipients. Available room notes enter the addressed bot's later task prompt as untrusted historical data. |

The bot integration executable passed all nine cases in 0.12 seconds. Both API contract checks passed in 0.07 seconds. The independent room load fixture used eight concurrent clients and 64 distinct request IDs, persisted the receipts and checked them again after reopening. It completed in 0.20 seconds.

```sh
cargo test --offline --locked -p shadowcode-core --test bots --test api_contract
cargo test --offline --locked -p shadowcode-core --test bot_room_load
cargo test --offline --locked -p shadowcode-core --lib store::bot_room
cd ui && npm test -- src/components/BotKnowledgeFields.test.tsx
```

## Knowledge reference cost

A probe linked against the candidate debug core alternated two bots in one disposable project for 220 rounds, warming both profiles for 20 rounds. Each of the 200 timed calls prepared the real bot guidance and verified whether it contained the expected file name. With zero references, p50/p95 was 0.069/0.197 ms. With all 16 references targeting ordinary local files, p50/p95 was 0.673/1.132 ms. The measurements cover reference checks and prompt preparation on this Mac. Model inference and network-mounted project storage were outside the timed section.

## First-open index work

The room uses three sparse SQLite indexes over the existing event table. A disposable 95,154,176-byte WAL database held 1,000,000 pre-room events in 83 sessions, including 50 old peer messages. Each trial opened a fresh copy and executed the candidate's exact index definitions using Python SQLite 3.54.1 on the Mac. This measures the SQL portion of opening a large profile.

| Trial | Initial creation | Check on next open |
| --- | ---: | ---: |
| 1 | 296.60 ms | 0.033 ms |
| 2 | 182.58 ms | 0.019 ms |
| 3 | 193.02 ms | 0.034 ms |

Each copy grew by 12,288 bytes and retained every row. SQLite returned `ok` from `PRAGMA quick_check` in all three trials. The measurement covers a database with no existing room posts. The room load test separately exercises populated indexes. The existing [profile migration tests](../../../native/core/tests/upgrade_fixtures.rs) cover historical application formats.

## Grok Bot comparison

| Workflow | ShadowCode 2.8.0 candidate | Grok reference |
| --- | --- | --- |
| Group work | One room per project. The author picks 2–8 recipients for each note. The room records user-authored messages. A recipient can draw on its two latest addressed notes when its next task runs. A completed reply can be copied into a new note for review before posting. | Grok supports named group chats with editable memberships, 2–6 bots and replies directly in the group. [Group conversations](https://docs.grok.com/grok-bot/chat-and-collaboration) |
| Teach and repeat work | Save named steps or derive an editable procedure from a completed task's plan. The bot editor can search local project files and assign knowledge paths. The existing scheduler runs the bot's scheduled prompts while the host service is running. | Grok supports recorded demonstrations and account-backed service triggers, including selected Slack and GitHub events. [Skills and routines](https://docs.grok.com/grok-bot/skills-routines-and-automations) |
| Reuse bot identities | ShadowCode's editable local template carries the bot name, avatar, label and standing instructions. The imported bot starts with empty project connections, file references, procedures and conversation history. | Grok can publish and update a template link subject to team permissions. [Bot sharing](https://docs.grok.com/grok-bot/bots) |
| Computer and team services | ShadowCode uses the local host or an explicitly configured provider. The Mac app uses selected applications and its own approval policy. Its local project room has no team accounts, hosted computer or meeting attendees. | Grok has a separate cloud computer, local-computer controls, shared team bots and meeting integrations. [Computer and apps](https://docs.grok.com/grok-bot/computer-and-apps) |
| X integration | ShadowCode supports project-granted MCP tools and approved operations in connected Mac apps. It has no bundled X account connector or migration of a Grok login. [MCP and project grants](../../NATIVE_MCP.md) | Grok Bot 1.6.0 exposes a dedicated X plugin with account management, timelines, search, lists, bookmarks, Spaces and publishing tools. Its settings explain when account-backed reads use X API billing. The inspection covered the plugin page and its controls. The tester did not request a timeline, publish a post or change an account setting. |

## Windows handoff fixture

On Windows, the earlier integration run reached the handoff test and stopped at session lookup with `Session belongs to a different workspace`. The Windows job for `12c79078` reproduced the same error. In each job, all 59 other engine task tests passed and this was the sole failing case. The fixture used Rust's standard path canonicalization when inserting bots into SQLite. For ordinary Windows drive paths that can retain a verbatim prefix. Production bot creation and task startup both open the project through ShadowCode's `Workspace::open`, which stores the ordinary drive form when both representations refer to the same directory. [Earlier Windows job](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/46927445346/job/143627602146) · [12c79078 Windows job](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/46994107399/job/143870074174)

The fixture now obtains the saved project path through `Workspace::open` too. Its assertions still cover a named delivery, a prose-only response, a denied delivery and the wrong recipient. The engine continues to require an exact project match. The corrected integration target compiled on the Mac in 4.58 seconds. The managed shell denied its local fixture server permission to bind before any handoff ran. The corrected revision requires its own Windows runner receipt.
