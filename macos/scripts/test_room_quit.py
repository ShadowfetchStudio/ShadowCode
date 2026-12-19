"""Fixture-only regression tests for room-quit.py. No app or provider required."""
import runpy
import sqlite3
import tempfile
import unittest
from pathlib import Path

check_store = runpy.run_path(str(Path(__file__).with_name("room-quit.py")))["check_store"]


class RoomRecoveryChecks(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.root = Path(folder.name).resolve()
        (self.root / "data").mkdir()
        self.db = sqlite3.connect(self.root / "data/shadowcode.sqlite")
        self.addCleanup(self.db.close)
        self.db.executescript("""
            CREATE TABLE tasks(id INTEGER PRIMARY KEY, state TEXT, dispatched_at REAL, objective TEXT);
            CREATE TABLE messages(sender TEXT, body TEXT, task_id INTEGER);
            CREATE TABLE approvals(state TEXT);
            CREATE TABLE settings(key TEXT, value TEXT);
            CREATE TABLE task_transitions(id INTEGER PRIMARY KEY, task_id INTEGER, to_state TEXT);
            INSERT INTO approvals VALUES ('expired');
            INSERT INTO settings VALUES ('app.running', '0');
            INSERT INTO tasks VALUES (1, 'failed', 10, 'EDIT note.txt'),
                (2, 'paused', NULL, 'Waiting 1'), (3, 'paused', NULL, 'Waiting 2');
            INSERT INTO messages SELECT 'user', objective, id FROM tasks ORDER BY id;
            INSERT INTO task_transitions VALUES (1, 1, 'running');
        """)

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
            INSERT INTO messages VALUES ('user', 'Earlier 0', NULL), ('user', 'Earlier 1', NULL);
            INSERT INTO messages SELECT 'user', objective, id FROM tasks ORDER BY id;
        """)
        check_store(self.root, "quit", 2, history=2)
        self.db.executescript("UPDATE messages SET body='Earlier 0' WHERE rowid=2;")
        with self.assertRaisesRegex(RuntimeError, "transcript"):
            check_store(self.root, "verify", 2, history=2)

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
            INSERT INTO tasks VALUES (7, 'paused', NULL, 'One delivery 🦉');
            INSERT INTO messages VALUES ('user', 'One delivery 🦉', 7);
        """
        for mode in ("slow-send", "failed-send", "saving-quit"):
            self.db.executescript(fixture)
            check_store(self.root, mode, 30)
            for change in (
                "DELETE FROM drafts", "UPDATE drafts SET body='One delivery 🦉'",
                "UPDATE messages SET task_id=8", "UPDATE messages SET sender='agent'",
                "INSERT INTO tasks VALUES (8, 'paused', NULL, 'One delivery 🦉')",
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

    def test_resume_exactly_once(self):
        self.db.executescript("""
            UPDATE tasks SET state='succeeded', dispatched_at=20 WHERE id>1;
            INSERT INTO task_transitions VALUES (2, 2, 'running'), (3, 3, 'running');
        """)
        check_store(self.root, "resume", 2)
        self.db.executescript("INSERT INTO task_transitions VALUES (4, 3, 'running');")
        with self.assertRaisesRegex(RuntimeError, "dispatch"):
            check_store(self.root, "resume", 2)


if __name__ == "__main__":
    unittest.main()
