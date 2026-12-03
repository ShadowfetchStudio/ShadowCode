# Your data: upgrades, backups, restore, repair and reset

ShadowCode keeps your settings, conversations and history on your computer.
This page says where, what happens to them when you upgrade, and how to back
them up, restore them, repair them and start over. Everything here is in
**Settings › Your data**, and on the command line.

## Where your data is

| Folder | Holds |
| --- | --- |
| `~/.config/shadow-agent` | `config.yaml` (settings, [every key](../config.example.yaml)), `secrets.env` (API keys, mode 600), `remote.json` (remote access and paired devices) |
| `~/.local/state/shadow-agent` | `shadow-agent.db` (conversations, tasks, jobs, events, goals, automations, comparisons, usage), automatic copies made before upgrades, small caches |
| `~/.local/share/shadow-agent` | backups, managed worktrees, downloaded models (local, voice, code search), webview storage |

`XDG_CONFIG_HOME`, `XDG_STATE_HOME` and `XDG_DATA_HOME` move them when set.
`shadowcode --profile DIR` uses `DIR/config`, `DIR/state` and `DIR/data`
instead, for a separate profile. Your own agent definitions live in
`~/.config/shadowcode/agents`, next to the profile.

On macOS, a normal launch keeps the existing WebKit store for drafts and browser preferences. An explicit `--profile DIR` or an absolute XDG override for data, configuration or state gets its own persistent WebKit store on macOS 14 and later. Moving or replacing a profile root starts a fresh browser store. On macOS 12 and 13, or when the filesystem cannot identify the profile directory, browser-only state lasts for that window session. Conversations and bot settings are still saved in the selected native profile. Earlier explicit profiles that used the default browser store start with fresh browser preferences when upgraded.

**The folder names are permanent.** They are still called `shadow-agent`, the
app's name before ShadowCode, and they keep that name in every 1.x version so
that every upgrade finds your data. Don't rename them.

Bot knowledge references and named procedures are saved in the owning conversation’s SQLite profile metadata. New optional fields require no manual conversion. Profiles from earlier versions open with empty lists. A profile backup preserves the references, procedures and posted room history. Room posts belong to the project. Removing a recipient bot leaves the original note and the recipients’ names in the room history. An unsent room draft stays in the current client’s local storage until it is posted, cleared, or the client’s site data is removed. Back up referenced project files separately. The shared bot template carries identity and standing instructions; it excludes local file references and saved procedures. For rollback across versions, restore the matching application and profile backup together before editing a bot in an older release.

## Upgrades

If you roll back from 2.8.0 to an earlier 2.8.0 preview, check the source revision in Settings → About. Two builds can display 2.8.0 and share SQLite schema 28 while using different bot profile fields. An older editor can discard knowledge references or procedures when it saves a bot. Save a separate backup of any new work, quit the app and restore the earlier bundle together with its matching pre-update profile before editing bots.

- **Every version since 0.28 upgrades in place.** When a new version opens an
  older database it first copies it to
  `shadow-agent.pre-native-<id>.sqlite` in the state folder (only your account
  can read it), then upgrades it in one step that either finishes or changes
  nothing. Settings from older versions are read as they are; keys a version
  no longer uses are kept and ignored.
- **Migration coverage.** The test suite opens 12 saved profiles from releases
  between 0.28.0 and 1.0.0, covering database formats 25 through 27. It checks
  conversations, tasks, jobs, goals, automations, comparisons, editor drafts,
  usage, settings and placeholder API keys against the fixture records.
  [Upgrade fixtures](../native/core/tests/fixtures/upgrade)
- **Going back to an older version.** An older version refuses a database a
  newer version has changed, and says which version to use (the app shows it
  in a message and closes); it changes nothing. To go back, restore a backup
  made by the older version, or one of the copies made before the upgrade
  (below), with `shadowcode restore FOLDER` in a terminal: the older app
  cannot open Settings on that profile.
- **AppImage installer rollback.** Before it activates a new version (with a
  display, or `SHADOWCODE_FIRST_START_CHECK=require`), the
  [AppImage installer](../README.md#appimage-recommended) copies
  `~/.local/state/shadow-agent/shadow-agent.db` with SQLite's `VACUUM INTO`
  (a consistent copy of the live WAL database, without migrating it) into its
  private staging folder. It refuses while ShadowCode runs on the profile. If
  the new version does not report that its database opened and its window
  loaded in time, the installer stops it and puts the copy back (removing the
  `-wal`/`-shm` files first) together with the previous AppImage and runtime,
  so the older version gets the database format it reads. The copy is deleted
  after a successful install; data written by the new version during a failed
  first start is not kept.

## Back up

**Settings › Your data › Back up now** (or `shadowcode backup`) writes a
folder named `shadowcode-backup-<date>-<time>` in
`~/.local/share/shadow-agent/backups`. **Back up to another folder…** (or
`shadowcode backup -o FOLDER`) puts it somewhere else, for example a USB
drive. The folder you choose is left as it is (it may be shared, or a link to
another disk); a missing one is created. It holds:

- a consistent copy of the database, taken while ShadowCode keeps working;
- `config.yaml`, your agent definitions and plugin records (hidden files and
  folders such as `.git` are skipped);
- `manifest.json`, with the size and SHA-256 of every file, so a damaged or
  incomplete copy is noticed before it is restored.

Files larger than 4 MB, and small files past the first 4,096, are left out;
the backup says which, and it never fails because of them.

API keys (`secrets.env`, and the keys you moved to the desktop keyring) and
remote-access pairing with the phone notification settings (`remote.json`)
are left out unless you tick **Include API keys and remote-access pairing**
(or pass `--include-secrets`). If the keyring is locked, the keys it holds
are left out and the backup says so. Anyone who gets such a backup can use
your keys: keep it private. Only your account can open the backup folder. In
a folder other accounts can change, ShadowCode makes sure the new backup
folder is its own and keeps writing into it even if someone renames it or
puts a link in its place (the backup is then refused). Downloaded models,
worktrees and your project files are not included.

## Restore

Choose **Restore…** next to a backup, or **Restore from another folder…**
(`shadowcode restore FOLDER`). ShadowCode first checks the backup and shows
what it holds: the version that made it, the number of conversations, tasks,
goals and automations. It refuses a backup that is incomplete, changed or
damaged, that was made by a newer version, or whose settings don't load, and
says why.

The restore happens the next time ShadowCode starts, because the running app
has the database open. Quit what holds your data and open ShadowCode again:
Settings › Your data says which process it is (the app, `shadowcode serve`,
ShadowCode in a terminal, or an editor running `shadowcode acp`). **Quit
ShadowCode now** is offered when it is this window. Until then you can cancel
it. When it runs, ShadowCode:

1. checks the copied files again;
2. backs up what it is about to replace (`…-before-restore`): `secrets.env`
   as it is when the API keys are replaced (keys in the keyring stay there
   and are not copied), and `remote.json` when remote access is replaced;
3. puts the backup's database and settings in place; your API keys only if
   you ticked **Also restore the API keys in this backup** (restored keys are
   read from `secrets.env`: move them to the keyring again in Settings ›
   Accounts if you like); and remote access with its paired devices and phone
   notification settings only if you ticked **Also restore remote access,
   paired devices and phone notifications**;
4. upgrades the database if the backup came from an older version.

Remote access comes back switched off, and what came back with it waits for
you, because devices you removed since the backup was made are back in the
list and the notification topic may be one a lost phone still follows:

- the restored devices cannot connect, not even through
  `shadowcode serve --remote`, until you turn remote access on in Settings ›
  Remote access. Unpair the ones you no longer use there first; with
  `serve --remote` alone, pair your devices again instead;
- phone notifications are not sent until you save the server and topic again
  in Settings › Remote access, or turn remote access on.

`shadowcode restore FOLDER --yes` restores right away when ShadowCode is not
running; without `--yes` it only checks the backup. Add `--include-secrets`
for the API keys and `--include-remote` for remote access, paired devices and
phone notifications. **Copies made before upgrades** can be restored the same
way; they bring back your history as it was, and leave your settings as they
are.

## Check and repair

**Check and repair** (or `shadowcode doctor --repair`) backs up the database
first (`…-before-repair`), then:

- checks the whole database for damage;
- counts records that point to ones that no longer exist (they are kept);
- rebuilds the search indexes and statistics;
- merges the write-ahead log into the database;
- moves caches ShadowCode can download again (the OpenRouter model list) into
  the repair backup, and forgets cached sign-in states.

Nothing you made is removed. If it finds damage, it says so: restore a
backup.

## Start over

**Reset ShadowCode…** (or `shadowcode reset --yes`) moves your settings, API
keys, conversations and history into folders named `<folder>.reset-<date>-<time>`
next to the three folders above, so ShadowCode starts as if it was just
installed. Nothing is deleted. Backups, worktrees and downloaded models stay
where they are, also when the `XDG_*` variables put the three folders in one
place. Like a restore, it happens the next time ShadowCode starts
(right away from the command line when ShadowCode is not running), and you
can cancel it until then. To undo a reset, quit ShadowCode and move the files
back.

## For developers

- Routes: `/api/data…` in [API_CONTRACT.md](API_CONTRACT.md#your-data-backup-restore-repair-reset),
  refused over remote access. Code: `native/core/src/data.rs`.
- A scheduled restore or reset is a marker (`pending-data-operation.json`) and,
  for a restore, the checked files (`pending-restore/`) in the state folder.
  The engine finishes it when it opens the profile, holding the profile lock
  and before it opens the database. The outcome is kept in
  `last-data-operation.json`.
- Database changes: add a numbered migration in `native/core/src/store.rs`
  (each step idempotent, run in one transaction after the automatic copy) and
  raise `SCHEMA_VERSION`. After each release, add its tag to `RELEASES` in
  `scripts/generate-upgrade-fixtures.mjs` and run
  `node scripts/generate-upgrade-fixtures.mjs v<version>`; the fixture is
  written by that release's own engine.
