# ShadowCode 3 for Mac

Start with the [user guide](../README.md#shadowcode-30-for-mac) and [test setup](TESTING.md). This page describes the Swift package on the main branch. Public downloads can be older.

## Follow one message

1. [Composer](Sources/ShadowCodeApp/Views/Composer.swift) captures the text, mentions, file references and room. [AppModel](Sources/ShadowCodeApp/Model/AppModel.swift) registers the submission on the main actor before starting delivery. A second Return in that composer cannot submit the next draft until the first operation finishes. Quick Chat and the room editor are independent.
2. [Coordinator](Sources/ShadowCodeKit/Coordinator/Coordinator.swift) reads the room, saves its draft and resolves the audience. Quick Chat skips the room draft. Only the user's words and chosen mentions can address an agent.
3. [Store.commitTurn](Sources/ShadowCodeKit/Persistence/Store.swift) rechecks the room revision, branch and participants inside the transaction. It commits the message, agent tasks, initial transitions and any draft clear together. A later edit outranks the clear, even if the user retypes the same words. An empty draft row retains the last clear time so an older autosave cannot restore it.
4. Coordinator events reach the model. [RoomView](Sources/ShadowCodeApp/Views/RoomView.swift) displays the transcript and approval cards. A room switch invalidates older results and clears the old content before the next read. Each refresh checks the active room and request order before publishing.
5. [AppDelegate](Sources/ShadowCodeApp/ShadowCodeScene.swift) waits for accepted submissions before it counts active work on Quit. A failed send cancels that quit. Ordinary errors wait behind messages that still have a copy action. A successful quit flushes remaining drafts and shuts down the coordinator and helpers.

When debugging a missing message, check the submitted revision, the visible draft and the task-linked transcript independently. A clean shutdown marker can coexist with an unsuccessful send. Recovery alerts hold the original body in memory until dismissal. Room autosave writes the draft and its file references together. Reload restores references, not the underlying files. Quick Chat has no saved draft.

## Where latency comes from

| Observation | First place to look |
|---|---|
| Durable admission is slow | Time the writer, WAL maintenance and the coordinator separately. Compare equal queue sizes and prior history. |
| Admission finishes but the window lags | Measure the return to the main actor and the final refresh. Compare the first 25 sends with later turns. |
| A room goes stale | Check room identity, event delivery, cancelled requests and whether the last refresh drained the changes. |
| Memory grows across many short rooms | Inspect completed sessions and deadline waits. Measure a rapid replay and a paced session separately. |
| A restart changes what runs | Compare every objective, message order, task link, approval state and dispatch transition before and after reopening. |

**Library handoff.** Shutdown settles interrupted work and drains checkpoints before releasing the directory lock. Retained turns cannot write replies, usage or approval changes after retirement. The replacement connection opens only an existing file. It keeps a lock-compatible descriptor on macOS, sets SQLite query-only mode and authorizes reads, functions, transaction control and four metadata queries. This restricts application SQL. SQLite may still manage its own side files. Display readers and backup checks continue to open read-only. If reader setup fails, the old connection remains query-only and retains ownership.

The primary Store owns writes and migrations. For larger display reads the coordinator can use a separate read-only Store. It checks for a 513th message or tool call in the selected room, or a 513th task across the library. A writer with an open transaction also triggers the separate reader. A validated paused queue can reuse its task snapshot. For an unbranched main room in that queue, the short conversation path also requires at most 1,024 rows and 1 MiB of stored body, artifact and mention data. It reads fresh rows in the transaction that checks those bounds. Short reads reuse the primary page cache. The conversation query groups related reads in one transaction.

One approval can hold two complete files. A nonempty inbox always uses the display Store. Opening, denying and saving still use the writer. The event listener starts a refresh and continues to accept events. Any change during the read requests another pass. Only the newest load can publish a list and plan notifications. This also covers full reloads and changing the selected room.

The inbox and task history keep all live items and the latest 200 completed items in a single snapshot. The history subquery orders row IDs by creation time and insertion order. For approval lists and the global task list, the Store sorts the selected rows in memory. SQLite can order one room’s tasks using its existing index. This keeps large file bodies out of the approval sort on the temporary volume.

A conflict requires two authors. With fewer than two approval records in the library the coordinator skips the review, except when the writer is in a transaction. Otherwise, the display Store reads the room's approvals, author directory and resolved IDs together. It closes the transaction before comparing file contents outside the coordinator. The model publishes a comparison only for the current room and request. Approval cards update separately. When saving, ShadowCode loads a fresh snapshot and compares the selected path. A reader already in a transaction could be stale, so that case uses the writer. The journal transaction checks the IDs and states of both authors’ active proposals again and reserves the requests. Another window cannot answer either request while the save is in progress. A failed exchange releases the reservation. An ordinary answer looks up just one pending request.

[GuardedFileReplace](Sources/ShadowCodeKit/Support/GuardedFileReplace.swift) checks the actual displaced bytes after giving the old file descriptor to the recovery monitor. The final check of the live path catches a rename during that handoff. [RetiredFile](Sources/ShadowCodeKit/Support/RetiredFile.swift) uses timestamps to skip work during routine polling. Eviction, expiry and normal Quit also check the bytes. The monitor holds at most 32 displaced files for up to 30 seconds. A write through an old descriptor after monitoring ends, or a forced process exit before inspection, can still escape recovery.

A burst of tool status notifications leaves a single pending room ID on the paced refresh task. Full room reads also include tools. A room switch invalidates older loads. [ToolHistory](Sources/ShadowCodeApp/Model/ToolHistory.swift) groups row offsets by task off the main actor, so collapsed replies can display counts without scanning other replies. Expanded replies keep the original call order.

[SQLiteConnection](Sources/ShadowCodeKit/Persistence/SQLite.swift) schedules checkpoint work after growth reaches 1,000 WAL pages. After a 500 ms gap between commits, a utility worker tries a passive checkpoint on a separate, short-lived connection. It can open only an existing library. It receives the path, a maintenance lock and a cancellation flag. The actor retains exclusive ownership of the writer.

A new commit cancels a queued attempt. An in-flight copy may finish, but the writer accepts its page counts only if the commit time is unchanged and there is no open transaction. If the helper was unavailable and the library is still idle, the writer can perform the original copy. At 8,000 pages the writer attempts a passive checkpoint. Only checkpoint operations share the maintenance lock. A blocked attempt can retry after 128 more pages. A reader can pin older pages, so the threshold is not a file size guarantee.

A [shared alarm](Sources/ShadowCodeKit/Coordinator/DeadlineScheduler.swift) wakes the earliest pending deadline. Completed or cancelled waits release their continuations. Approval and token events remain separate from the paced room refresh.

## Reading and exporting a room

The composer reads its last committed draft on a dedicated lazy reader. This keeps that short lookup off both the writer and the actor decoding a long transcript. Short histories normally use just the writer and the draft reader. If opening a draft reader fails, fall back to the display path. Propagate query errors. An edit staged in memory takes precedence. Check the current room and task cancellation before issuing a read and check cancellation and edits again before applying it.

Each export opens a temporary read-only Store. Its transaction reads the room, project, sender names and message fields from one snapshot. The cursor visits every saved row in timestamp and insertion order, independent of the display limit. A memory export reads the project name, selected notes and their review state together. Both paths release the snapshot before encoding. The file and its projected records still require memory proportional to the exported content.

[FileExports](Sources/ShadowCodeApp/Model/FileExports.swift) registers each job synchronously. Each job waits for the preceding save before generating its data. Blocking file writes run on a dispatch queue. The app can accept further edits and show progress. Quit waits for outstanding saves before checking pending sends.

## When the library cannot open

[AppBootstrap](Sources/ShadowCodeApp/ShadowCodeScene.swift) returns a model or an error. A failed open needs neither a temporary store nor a second coordinator. The failure scene can reveal the data folder and quit. If bootstrap fails after the coordinator opens, remove workspace commands and keep the delegate responsible for shutdown.

A library has one open copy at a time. The coordinator locks the library folder ([LibraryLock](Sources/ShadowCodeKit/Coordinator/LibraryLock.swift)) before it reads or writes anything and lets go at the end of shutdown. A second copy gets the failure scene, with nothing to move or restore. macOS drops the lock when the process ends for any reason. The restore and move actions take the same lock.

The [SQLite wrapper](Sources/ShadowCodeKit/Persistence/SQLite.swift) distinguishes a full database from unreadable content. Only a failed quick check, `SQLITE_CORRUPT` or `SQLITE_NOTADB` on a closed library with an existing file can offer to set it aside. The operation requires confirmation. Move shared memory and the write-ahead log before moving the main file. On a failed move, undo prior renames in reverse order. If restoration also fails, preserve any replacement and report the backup name. Multiple file renames cannot guarantee recovery across power loss.

## Comparing proposed edits

[ReviewLines](Sources/ShadowCodeApp/Model/ReviewLines.swift) keeps the proposed text separate from the save and merge logic. Rows retain their original bytes, including line endings. Removing the added rows reproduces the original file. Removing the deleted rows reproduces the proposed file. The preview may keep only 400 rows. Both decision sheets retain the full comparison, render rows on demand and use positions in the original file for conflict navigation.

The view prepares rows off the main actor. It cancels work when a view disappears or its input changes and checks the exact input before showing a result. Common leading and trailing lines stay outside the detailed comparison. Above 768 lines in the remaining span, equal-length inputs use positional comparison. Unequal lengths can be displayed as a whole replaced block, so some unchanged context may appear on both sides.

## Downloading into the library

[ModelDownloader](Sources/ShadowCodeKit/Inference/ModelDownloader.swift) streams pinned files into unique partial files in the target directory. A private serial delegate writes each transfer. Progress updates include the first and last chunks, with intermediate updates spaced at least 100 ms apart. The downloader reserves the identifier and destination through verification. A cancelled task or shutdown can stop the download or the checksum pass. Only a complete file that matches the expected byte count and digest can replace the destination. The same-volume rename preserves the previous file if replacement fails.

## Data and build boundaries

[AppPaths](Sources/ShadowCodeKit/Coordinator/AppPaths.swift) selects the data root. The released app uses `~/Library/Application Support/ShadowCode`, with `shadowcode.sqlite` and its SQLite side files. Only the released bundle identifier gets that folder: the test bundle uses `ShadowCode.test`, and a copy with any other identifier or with none uses `ShadowCode.dev`. The test instructions set a disposable absolute `SHADOWCODE_HOME` and isolated home folders. A `SHADOWCODE_HOME` that is not a full path ends the start with one line; no other folder is used in its place. One that is the released app's library, or a folder inside it, ends the start too. The variable moves the library only. Settings and saved keys follow the bundle identifier, so the released app refuses to start when it is set, or when `CFFIXED_USER_HOME` names another home folder. Keep project files and agent profiles outside any cleanup of build products.

The [bundle builder](scripts/build-app.sh) assembles ShadowCode, the watchdog and the local model server. The scripted agent and [window fixture](Sources/ShadowCode/RoomProbe.swift) are for specially instrumented test bundles. A hosted test run does not certify a distributed ZIP. Verify each archive against its source revision, bundle identifier, build number, checksum, signatures, notarization ticket and Gatekeeper result. Keep the [release assessment](../.ai-learning/CRUCIBLE_2026-12-19_R20.md) separate from the [workflow assessment](../.ai-learning/PRODUCT_EXCELLENCE_R20.md).
