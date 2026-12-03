# Undo in folders without Git

A Linux release check caught a newly created file missing from the undo record. The old implementation inferred prior existence from modification time. Local fixtures also reproduced incorrect treatment of pre-existing ignored names and missed edits with preserved size and timestamps.

The replacement records a bounded inventory of immediate names in visited directories before execution. If the inventory cannot establish prior absence, rewind skips the file. Bounded reads compare captured contents even when file metadata matches.

A focused Rust harness against the actual functions passed four cases after the repair. A fixture containing 256 files of 4 KiB and 1,000 ignored entries took 4.45 ms to capture and 4.13 ms to compare. A fixture containing 63 files of 1 MiB took 11.34 ms to capture and 7.61 ms to compare. These figures measure the copy functions on the development Mac. The hosted full undo test additionally checks that it reports the previously ignored file as skipped.

The x86 Linux ACP catalog test also failed during this qualification. Its log omitted the vendor error. Eight local cases passed with a checked-in executable fixture, which removes a previously documented Linux executable-write race. Failure diagnostics now report the synthetic vendor, case and observed methods. The original failure's specific operating-system error remains unknown.
