"""Fixture-only regression tests for room-quit.py. No app or provider required."""
import os
import runpy
import sqlite3
import tempfile
import unittest
from pathlib import Path
from unittest import mock

probe = runpy.run_path(str(Path(__file__).with_name("room-quit.py")))
check_store = probe["check_store"]


class WindowMeasurements(unittest.TestCase):
    rows = [
        "ROOM-PROBE ready queued=230 approvals=1 enqueue_ms=614 settle_ms=80",
        "ROOM-PROBE history=0 p99_ms=39.5 max_ms=90 over50=2 tick_gap_ms=112.5",
        "ROOM-PROBE slow_send=25 enter_ms=0.5 coordinator_ms=4.5 return_ms=85",
        "ROOM-PROBE slow_send=26 enter_ms=0.2 coordinator_ms=55 return_ms=1.8",
    ]

    def test_all_durations_match_misses_and_workload(self):
        rows = [
            "ROOM-PROBE ready queued=3 approvals=1 enqueue_ms=140 settle_ms=20",
            "ROOM-PROBE history=10000 p99_ms=50.000001 max_ms=50.000001 over50=1 tick_gap_ms=64",
            "ROOM-PROBE slow_send=2 enter_ms=1 coordinator_ms=2.000001 return_ms=47",
            "ROOM-PROBE durations_ns=50000000,50000001,1000000",
            "ROOM-PROBE observed ordered=3 trace=0 stream=1 warm=0",
            "ROOM-PROBE stream active=1 before=2 during_fill=3 ui_during_fill=0 delivered=10 cancelled=1",
            "ROOM-PROBE observer_drops=0",
        ]
        def cycle(lines):
            return probe["cycle_measurement"](lines, "kill", 3, 10000, stream=True)
        actual = cycle(rows)
        self.assertEqual((actual["over50"], actual["p50_ms"], actual["max_ms"], actual["stream_chunks"]), (1, 50, 50.000001, 3))
        self.assertEqual((actual["stream_ui_updates"], actual["stream_delivered"]), (0, 10))
        for old, new in (("50000000,", ""), ("50000000,", "50000001,"), ("50000001", "50500001"),
                         ("ordered=3", "ordered=2"), ("warm=0", "warm=1"), ("cancelled=1", "cancelled=0"),
                         ("before=2", "before=0"), ("stream=1", "stream=0"), ("send=2", "send=1"),
                         ("delivered=10", "delivered=4"), ("ui_during_fill=0", "ui_during_fill=-1")):
            with self.subTest(change=new), self.assertRaises(ValueError):
                cycle([row.replace(old, new) for row in rows])
        with self.assertRaises(ValueError):
            cycle(rows + [rows[3]])
        for changed in [rows[:-1], rows + [rows[-1]], rows[:-1] + ["ROOM-PROBE observer_drops=1"]]:
            with self.subTest(observer_evidence=changed[-1]), self.assertRaises(ValueError):
                cycle(changed)

    def test_rejects_recorded_gaps_outside_the_window(self):
        for history, ready, timing in (
            (10000, "ROOM-PROBE ready queued=230 approvals=1 enqueue_ms=103 settle_ms=58",
             "ROOM-PROBE history=10000 p99_ms=0.798625 max_ms=4.072375 over50=0 tick_gap_ms=215.151209"),
            (0, "ROOM-PROBE ready queued=230 approvals=1 enqueue_ms=93 settle_ms=53",
             "ROOM-PROBE history=0 p99_ms=0.562375 max_ms=0.899375 over50=0 tick_gap_ms=197.791583"),
        ):
            with self.subTest(history=history), self.assertRaisesRegex(ValueError, "Tick gap"):
                probe["window_measurement"]([ready, timing], 230, history)

    def test_tick_gap_uses_the_full_truncated_window(self):
        def measure(ready, gap):
            rows = [
                f"ROOM-PROBE ready queued=1 approvals=1 enqueue_ms={ready} settle_ms=0",
                f"ROOM-PROBE history=0 p99_ms=0.125 max_ms=0.125 over50=0 tick_gap_ms={gap}",
            ]
            return probe["window_measurement"](rows, 1, 0)

        for ready, gap in ((0, "0.999999"), (93, "93"), (93, "93.999999")):
            with self.subTest(ready=ready, gap=gap):
                self.assertIn(f"tickGapMs={gap} ", measure(ready, gap))
        for ready, gap in ((0, "1"), (93, "94"), (93, "94.000001")):
            with self.subTest(ready=ready, gap=gap), self.assertRaisesRegex(ValueError, "Tick gap"):
                measure(ready, gap)

    def test_checks_phases_and_positions(self):
        summary = probe["window_measurement"](self.rows, 230, 0)
        self.assertIn("over50ms=2 first25=1 enter=0 coordinator=1 return=1", summary)
        fast = self.rows[1].replace("max_ms=90 over50=2", "max_ms=42 over50=0")
        self.assertIn("over50ms=0", probe["window_measurement"]([self.rows[0], fast], 230, 0))

    def test_checks_window_percentile_against_slow_sends(self):
        # In 100 sends, two over 50 ms make the second slowest the 99th percentile.
        records = [s.replace("queued=230", "queued=100").replace("p99_ms=39.5", "p99_ms=57") for s in self.rows]
        self.assertIn("p99Ms=57", probe["window_measurement"](records, 100, 0))
        for value in ("42", "58", "90"):
            with self.subTest(value=value), self.assertRaises(ValueError):
                wrong = [s.replace("p99_ms=57", "p99_ms=" + value) for s in records]
                probe["window_measurement"](wrong, 100, 0)
        with self.assertRaises(ValueError):
            wrong = [s.replace("p99_ms=39.5", "p99_ms=57") for s in self.rows]
            probe["window_measurement"](wrong, 230, 0)

    def test_rejects_missing_mixed_or_duplicated_records(self):
        log = "\n".join(self.rows)
        for old, new in [
            ("history=0", "history=10000"), ("queued=230", "queued=30"), ("max_ms=90", "max_ms=91"),
            ("settle_ms=80", "settle_ms=900"), ("return_ms=85", "return_ms=nan"),
            ("over50=2", "over50=1"), ("send=26", "send=25"), ("send=26", "send=231"),
            ("coordinator_ms=55", "coordinator_ms=4"), (self.rows[2], ""),
            (self.rows[0], self.rows[0] + "\n" + self.rows[0]),
        ]:
            with self.subTest(change=new), self.assertRaises(ValueError):
                probe["window_measurement"](log.replace(old, new).splitlines(), 230, 0)


class RoomRecoveryChecks(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.root = Path(folder.name).resolve()
        (self.root / "data").mkdir()
        self.db = sqlite3.connect(self.root / "data/shadowcode.sqlite")
        self.addCleanup(self.db.close)
        self.db.executescript("""
            CREATE TABLE tasks(id INTEGER PRIMARY KEY, state TEXT, dispatched_at REAL, objective TEXT, room_id INTEGER DEFAULT 1);
            CREATE TABLE messages(sender TEXT, body TEXT, task_id INTEGER, room_id INTEGER DEFAULT 1);
            CREATE TABLE approvals(state TEXT, task_id INTEGER, room_id INTEGER);
            CREATE TABLE settings(key TEXT, value TEXT);
            CREATE TABLE task_transitions(id INTEGER PRIMARY KEY, task_id INTEGER, to_state TEXT);
            INSERT INTO approvals VALUES ('expired', 1, 1);
            INSERT INTO settings VALUES ('app.running', '0');
            INSERT INTO tasks(id,state,dispatched_at,objective) VALUES (1, 'failed', 10, 'EDIT note.txt'),
                (2, 'paused', NULL, 'Waiting 1'), (3, 'paused', NULL, 'Waiting 2');
            INSERT INTO messages(sender,body,task_id) SELECT 'user', objective, id FROM tasks ORDER BY id;
            INSERT INTO task_transitions VALUES (1, 1, 'running');
        """)

    def test_state_and_dispatch_are_bound_to_each_task(self):
        self.db.executescript("""
            UPDATE tasks SET state=CASE id WHEN 2 THEN 'failed' ELSE 'paused' END,
                             dispatched_at=CASE id WHEN 2 THEN 10 END;
        """)
        with self.assertRaisesRegex(RuntimeError, "task state"):
            check_store(self.root, "verify", 2)

    def test_approval_belongs_to_only_the_edit(self):
        for change in ("task_id=2", "room_id=2"):
            with self.subTest(change=change), self.assertRaisesRegex(RuntimeError, "approval"):
                self.db.executescript(f"UPDATE approvals SET task_id=1, room_id=1; UPDATE approvals SET {change};")
                check_store(self.root, "verify", 2)

    def test_queued_prompts_and_tasks_cannot_move_to_another_room(self):
        for table in ("tasks", "messages"):
            with self.subTest(table=table), self.assertRaisesRegex(RuntimeError, "room|transcript"):
                self.db.executescript(f"UPDATE tasks SET room_id=1; UPDATE {table} SET room_id=2 WHERE rowid=3;")
                check_store(self.root, "verify", 2)

    def test_swapping_waiting_tasks_and_prompts_together_still_fails(self):
        self.db.executescript("""
            UPDATE tasks SET objective=CASE id WHEN 2 THEN 'Waiting 2' ELSE 'Waiting 1' END WHERE id>1;
            UPDATE messages SET body=(SELECT objective FROM tasks WHERE id=task_id);
        """)
        with self.assertRaisesRegex(RuntimeError, "queue contents"):
            check_store(self.root, "verify", 2)

    def test_saved_transcript_matches_task_ids_even_with_equal_counts(self):
        for change in ("body='Waiting 1'", "task_id=2", "sender='system'"):
            self.db.executescript(f"""
                UPDATE messages SET body='Waiting 2', task_id=3, sender='user' WHERE rowid=3;
                UPDATE messages SET {change} WHERE rowid=3;
            """)
            with self.subTest(change=change), self.assertRaisesRegex(RuntimeError, "transcript"):
                check_store(self.root, "verify", 2)

    def test_prior_history_must_be_preserved_in_order(self):
        self.db.executescript("""
            DELETE FROM messages;
            INSERT INTO messages(sender,body,task_id) VALUES ('user', 'Earlier 0', NULL), ('user', 'Earlier 1', NULL);
            INSERT INTO messages(sender,body,task_id) SELECT 'user', objective, id FROM tasks ORDER BY id;
        """)
        check_store(self.root, "quit", 2, history=2)
        self.db.executescript("UPDATE messages SET body='Earlier 0' WHERE rowid=2;")
        with self.assertRaisesRegex(RuntimeError, "transcript"):
            check_store(self.root, "verify", 2, history=2)

    def test_long_prior_messages_are_checked_whole(self):
        bodies = [probe["earlier"](i, 1000) for i in range(2)]
        self.assertEqual([(len(b), b[:9]) for b in bodies], [(1000, "Earlier 0"), (1000, "Earlier 1")])
        self.assertEqual(probe["launch_environment"](self.root, "quit", 2, 2, 1000)["SHADOWCODE_PROBE_LENGTH"], "1000")
        self.db.execute("DELETE FROM messages")
        self.db.executemany("INSERT INTO messages(sender,body,task_id) VALUES ('user', ?, NULL)", [(b,) for b in bodies])
        self.db.execute("INSERT INTO messages(sender,body,task_id) SELECT 'user', objective, id FROM tasks ORDER BY id")
        self.db.commit()
        check_store(self.root, "quit", 2, history=2, length=1000)
        self.db.executescript("UPDATE messages SET body=substr(body, 1, 999) WHERE rowid=2;")
        with self.assertRaisesRegex(RuntimeError, "transcript"):
            check_store(self.root, "quit", 2, history=2, length=1000)

    def test_quit_and_reopen_preserve_each_objective(self):
        for mode in ("quit", "verify"):
            check_store(self.root, mode, 2)
        self.db.executescript("UPDATE tasks SET objective='Waiting 1' WHERE id=3;")
        for mode in ("quit", "verify"):
            with self.subTest(mode=mode), self.assertRaisesRegex(RuntimeError, "queue contents"):
                check_store(self.root, mode, 2)

    def test_kill_cannot_hide_reordering(self):
        self.db.executescript("""
            UPDATE settings SET value='1';
            UPDATE approvals SET state='pending';
            UPDATE tasks SET state=CASE id WHEN 1 THEN 'awaiting_approval' ELSE 'queued' END;
        """)
        check_store(self.root, "kill", 2)
        self.db.executescript("""
            UPDATE tasks SET objective=CASE id WHEN 2 THEN 'Waiting 2' ELSE 'Waiting 1' END WHERE id>1;
        """)
        with self.assertRaisesRegex(RuntimeError, "queue contents"):
            check_store(self.root, "kill", 2)

    def test_early_dispatch_and_orphan_transition(self):
        for task in (2, 999):
            self.db.executescript(f"""
                DELETE FROM task_transitions WHERE id=2;
                INSERT INTO task_transitions VALUES (2, {task}, 'running');
            """)
            with self.subTest(task=task), self.assertRaisesRegex(RuntimeError, "dispatch"):
                check_store(self.root, "verify", 2)

    def test_delayed_send_needs_exactly_one_undispatched_task_and_next_draft(self):
        self.db.execute("CREATE TABLE drafts(body TEXT)")
        fixture = """
            DELETE FROM drafts;
            UPDATE settings SET value='0';
            DELETE FROM task_transitions;
            DELETE FROM messages;
            DELETE FROM tasks;
            INSERT INTO drafts VALUES ('Keep this draft 🌲');
            INSERT INTO tasks(id,state,dispatched_at,objective) VALUES (7, 'paused', NULL, 'One delivery 🦉');
            INSERT INTO messages(sender,body,task_id) VALUES ('user', 'One delivery 🦉', 7);
        """
        for mode in ("slow-send", "failed-send", "saving-quit"):
            self.db.executescript(fixture)
            check_store(self.root, mode, 30)
            for change in (
                "DELETE FROM drafts", "UPDATE drafts SET body='One delivery 🦉'",
                "UPDATE messages SET task_id=8", "UPDATE messages SET sender='agent'",
                "INSERT INTO tasks(id,state,dispatched_at,objective) VALUES (8, 'paused', NULL, 'One delivery 🦉')",
                "UPDATE tasks SET dispatched_at=1", "INSERT INTO task_transitions VALUES (2, 7, 'running')",
                "UPDATE settings SET value='1'",
            ):
                with self.subTest(mode=mode, change=change):
                    self.db.execute(change)
                    self.db.commit()
                    with self.assertRaisesRegex(RuntimeError, "delivery"):
                        check_store(self.root, mode, 30)
                    self.db.executescript(fixture)

    def test_quit_waits_for_active_or_failed_send(self):
        self.db.executescript("""
            CREATE TABLE drafts(body TEXT);
            INSERT INTO drafts VALUES ('Keep this draft 🌲');
            DELETE FROM messages WHERE task_id>1;
            DELETE FROM tasks WHERE id>1;
        """)
        check_store(self.root, "active-quit", 30)
        with self.assertRaisesRegex(RuntimeError, "delivery"):
            check_store(self.root, "failed-quit", 30)
        self.db.executescript("UPDATE approvals SET state='pending';")
        with self.assertRaisesRegex(RuntimeError, "delivery"):
            check_store(self.root, "active-quit", 30)
        self.db.executescript("DELETE FROM approvals; DELETE FROM tasks; DELETE FROM task_transitions;")
        with self.assertRaisesRegex(RuntimeError, "delivery"):
            check_store(self.root, "failed-quit", 30)
        self.db.executescript("DELETE FROM messages;")
        check_store(self.root, "failed-quit", 30)
        self.db.executescript("DELETE FROM drafts;")
        with self.assertRaisesRegex(RuntimeError, "delivery"):
            check_store(self.root, "failed-quit", 30)

    def test_simultaneous_failures_keep_drafts_in_their_own_rooms(self):
        self.db.executescript("""
            DELETE FROM approvals;
            DELETE FROM messages;
            DELETE FROM tasks;
            DELETE FROM task_transitions;
            CREATE TABLE rooms(id INTEGER, title TEXT);
            CREATE TABLE drafts(room_id INTEGER, body TEXT);
            INSERT INTO rooms VALUES (1, 'Review'), (2, 'Other');
            INSERT INTO drafts VALUES (1, 'Keep this draft 🌲'), (2, 'Other draft 🌊');
        """)
        check_store(self.root, "pair-quit", 30)
        self.db.executescript("UPDATE drafts SET room_id = 3 - room_id;")
        with self.assertRaisesRegex(RuntimeError, "simultaneous"):
            check_store(self.root, "pair-quit", 30)

    def test_secondary_stream_is_cancelled_once_and_separate(self):
        self.db.executescript("""
            CREATE TABLE rooms(id INTEGER, title TEXT);
            INSERT INTO rooms VALUES (1, 'Review'),(2,'Stream');
            INSERT INTO tasks VALUES (0,'cancelled',1,'HANG',2);
            INSERT INTO messages(rowid,sender,body,task_id,room_id) VALUES (0,'user','HANG',0,2);
            INSERT INTO task_transitions VALUES (0,0,'running');
        """)
        check_store(self.root, "verify", 2, stream=True)
        for change in ("room_id=1", "state='running'", "dispatched_at=NULL"):
            with self.subTest(change=change), self.assertRaisesRegex(RuntimeError, "stream"):
                self.db.execute(f"UPDATE tasks SET {change} WHERE id=0")
                self.db.commit()
                try:
                    check_store(self.root, "verify", 2, stream=True)
                finally:
                    self.db.execute("UPDATE tasks SET room_id=2,state='cancelled',dispatched_at=1 WHERE id=0")
                    self.db.commit()
        self.db.executescript("INSERT INTO task_transitions VALUES (3,0,'running');")
        with self.assertRaisesRegex(RuntimeError, "dispatch"):
            check_store(self.root, "verify", 2, stream=True)

    def test_resume_exactly_once(self):
        self.db.executescript("""
            UPDATE tasks SET state='succeeded', dispatched_at=20 WHERE id>1;
            INSERT INTO task_transitions VALUES (2, 2, 'running'), (3, 3, 'running');
        """)
        check_store(self.root, "resume", 2)
        self.db.executescript("INSERT INTO task_transitions VALUES (4, 3, 'running');")
        with self.assertRaisesRegex(RuntimeError, "dispatch"):
            check_store(self.root, "resume", 2)


class LaunchEnvironment(unittest.TestCase):
    def test_a_probe_start_is_private_and_takes_no_shortcut_or_menu_bar_item(self):
        root = Path("/made-up/room-1")
        shell = {"PATH": "/usr/bin:/bin", "HOME": "/made-up/own-home", "SHADOWCODE_LIVE_MADE_UP": "1"}
        with mock.patch.dict(os.environ, shell, clear=True):
            env = probe["launch_environment"](root, "quit", 30, 0)
        self.assertEqual(env["HOME"], str(root / "home"))
        self.assertEqual(env["CFFIXED_USER_HOME"], env["HOME"])
        self.assertEqual(env["TMPDIR"], str(root / "tmp") + "/")
        self.assertEqual(env["SHADOWCODE_HOME"], str(root / "data"))
        self.assertEqual(env["SHADOWCODE_PROBE_ROOT"], str(root))
        self.assertEqual((env["SHADOWCODE_PROBE_MODE"], env["SHADOWCODE_PROBE_COUNT"], env["SHADOWCODE_PROBE_HISTORY"]), ("quit", "30", "0"))
        # The global shortcut and the menu bar belong to the person's own ShadowCode.
        self.assertEqual(env["SHADOWCODE_SKIP_SYSTEM_UI"], "1")
        self.assertNotIn("SHADOWCODE_LIVE_MADE_UP", env)
        self.assertEqual(env["PATH"], "/usr/bin:/bin")


if __name__ == "__main__":
    unittest.main()
