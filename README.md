# ShadowCode

ShadowCode is a free, open-source app where AI agents work together on your project in shared rooms. [Install it on a Mac](#install-on-a-mac), read the [Mac guide](docs/USER_GUIDE.md#start-on-mac) or [get help](#get-help). The older 2.x app for Linux and Windows is [described below](#shadowcode-2x-for-linux-and-windows).

**One harness. All models.**

**Download:** [ShadowCode 3.0.2 for Mac](https://github.com/ShadowfetchStudio/ShadowCode/releases/latest) (Apple silicon, macOS 15 or later) · [how to install it](#install-on-a-mac)

**Mac source build 3.0.2 (1307)** · For the latest published build, use the download above. Check its build number before updating. See [changes](CHANGELOG.md) and [verification results](Shadowfetch-Review/16-REGRESSION-REPORT.md).

### An open-source project by Shadowfetch

ShadowCode is a free, open-source harness for AI agents. ShadowCode 3.0 for Mac lets
independent agents work together in rooms on your project, share one local model that runs
on your Mac, and request approval for supported actions. Permission controls vary by agent. Grok Bot runs outside ShadowCode’s approval system.

**Your computer. Your models. Your workflow.**

Developed and maintained by **Shadowfetch**.

Licensed under Apache 2.0.

Official project: https://github.com/ShadowfetchStudio/ShadowCode

Publisher: https://shadowfetch.com

Official website: https://shadowcode.org

The code is open source; the Shadowfetch and ShadowCode product identity is covered by the [trademark and branding policy](TRADEMARKS.md).

<p align="center">
  <img src="assets/branding/shadowcode-original.png" alt="ShadowCode — One Harness. All Models." width="420" />
</p>

ShadowCode **3.0.2** for Mac is the current release, on
[GitHub releases](https://github.com/ShadowfetchStudio/ShadowCode/releases/latest).
What changed: [CHANGELOG](CHANGELOG.md). The earlier 2.x app for Linux and Windows is
described in [ShadowCode 2.x](#shadowcode-2x-for-linux-and-windows) below.

## ShadowCode 3.0 for Mac

*Different agents. One workspace.* ShadowCode 3.0 is a native Mac app (SwiftUI and AppKit)
in [`macos/`](macos/). It is a multi-agent harness: it doesn't write code itself. You add
agents, put them in rooms that belong to a project folder, and message them together or one
at a time with @mentions. ShadowCode:

- **runs one local model for every local agent.** llama.cpp with Metal is built into the
  app, behind a private gateway on 127.0.0.1 with a key per agent and no cloud fallback.
  Agents take turns on the model; rooms, Activity, Models and the menu bar show who has it
  and who waits.
- **reviews proposed edits.** A file edit sent to ShadowCode for approval waits as an
  approval card with the diff. If ShadowCode can't tell exactly what would change, it
  declines the request without a card. ShadowCode refuses edit requests outside the project
  folder. Commands and external tools can still change files elsewhere. Unanswered requests expire after 15 minutes by default. You can change this
  in Settings › Permissions. An agent can stop waiting sooner (OpenClaw's file changes
  expire after just under 10 minutes). Hermes, OpenCode, Pi, nanobot and
  OpenClaw can't run commands unless you allow them (Settings › Permissions). Most agents
  ask before each command. Hermes asks only before commands it considers dangerous; its
  others run without a card and can change files or use the network. Open Interpreter runs
  read-only commands without a card, inside its no-network sandbox, and Activity lists
  them. See [what each agent does](SECURITY.md#shadowcode-3-for-mac).
- **keeps each agent apart.** Each open-source agent runs in its own private profile
  inside ShadowCode's data folder and uses only ShadowCode's local model; your own settings
  for it, such as `~/.openclaw` or `~/.config/opencode`, are not read. Grok runs on xAI's
  service with your own Grok sign-in, which ShadowCode doesn't see or store.
- **keeps work durable.** Messages become tasks with limits for turns, tokens and time.
  Activity shows every agent's work, the Inbox holds approvals and tasks that couldn't
  finish, and work interrupted by a quit or crash is labelled and never re-sent on its own.
- **remembers what you approve.** Workspace memory shows where each record came from; only
  records you approve reach agents.

It does not use the 2.x Tauri app or the Rust engine; those remain for Linux and Windows.
What 3.0 does and doesn't do yet: [docs/MAC_PARITY.md](docs/MAC_PARITY.md).

### Requirements

- A Mac with Apple silicon. The app is arm64 only; Intel Macs are not supported.
- macOS 15 Sequoia or later. Don't use 3.0.0 or 3.0.1 on macOS 15: they have a
  [known problem](#install-on-a-mac) there, which 3.0.2 corrects. 3.0.2 was tested on macOS 27.3
  (Mac mini, 24 GB). Its automated tests also passed on macOS 15.8.3, on GitHub's virtual Mac.
  No real Mac with macOS 15 was tried, and macOS 26 was not tested.
- For local agents, enough memory for the local model. The model ShadowCode suggests,
  Qwen3 4B Instruct (a 2.5 GB download, Apache 2.0), needs about 8 GB with its 64K context
  by ShadowCode's estimate. Use a Mac with 16 GB of unified memory or more; on an 8 GB Mac
  it is over the memory limit (Settings › Local Models) and isn't loaded.
- The agents themselves. ShadowCode can install some of them for you; others you install
  first (see [Agents](#agents)).

### Install on a Mac

> **Known problem on macOS 15:** ShadowCode 3.0.0 and 3.0.1 can quit by themselves when they
> show agents' pictures, for example for a room in the sidebar. This may happen each time you
> open the app, and we know of no setting that avoids it. Version 3.0.2 corrects
> it. If it happens to you, install 3.0.2 and keep the folder
> `~/Library/Application Support/ShadowCode`. It holds your rooms and settings, and deleting
> it does not solve the problem. We have not seen it on macOS 27.

1. From the [3.0.2 release](https://github.com/ShadowfetchStudio/ShadowCode/releases/latest),
   download the Mac app ZIP and its matching `.zip.sha256` file into a new folder. You do not need a source archive, Git or Xcode to run the app.
2. Check the download in Terminal, in the folder you saved both files to:

   ```bash
   shasum -a 256 -c ShadowCode-3.0.2-*.zip.sha256
   ```

   It should print the ZIP's name followed by `OK`. Stop if the name or checksum differs.
3. Open the ZIP and drag **ShadowCode** to Applications. It replaces a 2.x ShadowCode for
   Mac if you have one (see [Your data](#your-data)).
4. Open **ShadowCode**. Use the Developer ID signed, Apple-notarized app from the release.
   If macOS cannot verify the app, stop and check the download and checksum
   against the release page before trying again.

**Moving to a new Mac?** The app download includes the program. Keep a separate backup of your library, project folders and any local models. Quit ShadowCode before copying the library. You may need to sign in to your agents again. See [Your data](#your-data).

ShadowCode doesn't check for updates. Before you update to 3.0.2, quit ShadowCode and copy
the whole `~/Library/Application Support/ShadowCode` folder, so that you can go back.
Version 3.0.2 changes the format of your library when it first opens it, and versions 3.0.0
and 3.0.1 can't open the new format. ShadowCode normally keeps its own copy in the old
format, but offers it only if the library can't be read. If you go back to 3.0.1 without
your copy and it offers **Move Damaged Database Aside…**, don't choose it: your library
isn't damaged. Quit and install 3.0.2 again. If you already moved it aside,
follow the [recovery steps](docs/USER_GUIDE.md#recover-a-library-moved-aside-by-301).

To update, choose **Help › Download Updates**, get the new release and replace the app;
your data stays where it is. To go back to an earlier version, quit ShadowCode, move the
present folder somewhere else, put your copy in its place and install the earlier version.
Anything added after you made the copy is not in it.

### Get help

- **ShadowCode Help** in the Help menu covers rooms, approvals and shortcuts. The
  [Mac guide](docs/USER_GUIDE.md#start-on-mac) has more, and lists
  [known problems](docs/USER_GUIDE.md#known-problems-on-mac).
- To report a problem, open an [issue](https://github.com/ShadowfetchStudio/ShadowCode/issues).
  Include the version and build number, your macOS version and the steps. Issues are
  public. Read a diagnostics file before you attach it, and leave out anything private.
- Don't describe a security problem in an issue. [Security](SECURITY.md#supported-versions-and-reporting)
  says how to report it privately.

### Remove ShadowCode

Quit ShadowCode and move it from Applications to the Trash. Your rooms, settings and
downloaded models stay on the Mac. To remove those too, delete
`~/Library/Application Support/ShadowCode` in the Finder. That can't be undone, so export
any conversation you want first. If you used 2.x on this Mac, its history is in the same
folder. Appearance, notification, Quick Chat shortcut and menu bar choices are in
`~/Library/Preferences/com.shadowfetch.shadowcode.plist`; delete that file as well. In
Keychain Access, delete the items whose names start with "ShadowCode:". Results
from Grok Bot stay in `~/ShadowCode Drop`.

### First run

The first launch opens a short setup. **Skip** works on every step, and **File › Set Up
Agents…** (or **Set Up Agents** in Agents) brings it back.

1. **Choose agents.** Your subscriptions come first (Grok, Grok Bot), then open-source
   agents ranked by GitHub stars (a snapshot from 2026-12-15 that ships with the app), each
   with its own logo and one status, such as Installed, Not installed, Preview or Coming
   soon. ShadowCode finds agents already on your Mac by looking for their programs; it
   doesn't run anything to find them.
2. **Local model**, only if an agent you chose needs one and none is installed. ShadowCode
   recommends one for your Mac's memory and shows its size, licence and source before
   anything downloads; the file is checked against its pinned SHA-256.
3. **Connect.** An agent counts as Connected only after it really answers. If something is
   missing, the step says what and shows the next action, such as **Install**, **Sign in to
   Grok**, **Set Up Grok Bot…** or **Check Again**. An agent that needs a local model
   connects when the model is ready, as long as setup stays open. Check the
   participants before opening the first room. In the review build, Grok asks
   you to confirm **Send Test Message** before using your plan for a test.
4. **First room.** A room opens with the connected agents and a starter prompt waiting in
   the message field. Nothing is sent until you send it.

After that: Return sends and Shift-Return adds a line; type `@` to address one agent; ⌘K
searches rooms, agents, memory, messages and commands. On an approval card, **Approve Once**
(⌘Y) allows that one action, **Review…** (⌘R) shows the whole change and **Deny** (⌘D)
refuses it. **Add Agent…** (⇧⌘A) adds more agents later, and **Help › ShadowCode Help**
lists the shortcuts. You can also open a project folder with ShadowCode from the Finder, or
a `.gguf` file if it is a model listed in **Models**. Other model files are refused.

### Agents

On the current Mac source build, click a supported agent in **Agents** to go straight to its
connection step. **Back** opens the full list. **Add Agent…** (⇧⌘A) opens that list directly.
If discovery misses a copy, use **Locate** where available, then **Check Connection**.
On the **Discover** step, **Command-Return** runs **Check Connection** or **Check Again**.
It starts the selected program for a handshake without sending a prompt. Changing the
program clears previous checks. Adding an agent requires a successful test reply and
your final confirmation. Escape cancels setup.

**Supported** means ShadowCode has an adapter for the agent and it passed a live,
end-to-end test on a Mac: the real agent, at the version shown, working through
ShadowCode's gateway with Qwen3 4B Instruct (Grok: on xAI's service with a real sign-in),
replied, made an approved edit, and left the file unchanged after a denied edit. A copy you
installed yourself in another version is used as found and may behave differently.

**Preview** means the adapter exists and passed its tests against a stand-in, but its live
round trip with the real agent hasn't run. You can choose it and set it up; the first real
run is yours. Grok Bot is the only Preview in 3.0.2.

| Agent | Status | How ShadowCode runs it | How you get it | Verified live |
| --- | --- | --- | --- | --- |
| [OpenClaw](https://github.com/openclaw/openclaw) | Supported | Its ACP bridge and a private Gateway on loopback; file changes go through ShadowCode's guard plugin | An OpenClaw you installed (with Node.js 24.16 or later in the 24 series, or 26.1 or later), or **Set Up from Archive…** with the OpenClaw 2026.12.8 offline archive (each file checked; nothing downloaded) | 2026.12.8 |
| [Hermes Agent](https://github.com/NousResearch/hermes-agent) | Supported | `hermes acp` (Agent Client Protocol); it can also use ShadowCode's tools (below) | Install it yourself; ShadowCode finds `hermes` | 1.0.1 |
| [OpenCode](https://github.com/anomalyco/opencode) | Supported | `opencode acp`; a project's `opencode.json` is ignored | **Install** (2.5.1) or your own | 2.5.1 |
| [Pi](https://github.com/earendil-works/pi) | Supported | RPC mode, with ShadowCode's approval gate (Pi doesn't ask before acting on its own) | **Install** (1.10.0) or your own | 1.10.0 |
| [Open Interpreter](https://github.com/openinterpreter/openinterpreter) | Supported | `app-server` (Codex app-server protocol); its commands run in a read-only sandbox with no network | **Install** (rust-v0.0.71) or your own | rust-v0.0.71 |
| [goose](https://github.com/aaif-goose/goose) | Supported | `goose-acp` in Manual Approval mode | **Install** (1.63.0) or your own | 1.63.0 |
| [nanobot](https://github.com/HKUDS/nanobot) | Supported | Its ACP server, through ShadowCode's approval gate (nanobot doesn't ask before acting on its own) | **Install** (0.5.1; needs Python 3.15 from Homebrew or python.org) | 0.5.1 |
| [OpenHands](https://github.com/OpenHands/OpenHands) | Coming soon | Not connectable in 3.0.2 | | |
| [AutoGPT](https://github.com/Significant-Gravitas/AutoGPT) | Not supported | A Docker-hosted web platform, not an agent ShadowCode can start on your Mac | | |
| Grok (Grok Build, xAI) | Supported | `grok agent stdio` (Agent Client Protocol), on xAI's service with your Grok sign-in | Install Grok Build, then sign in (`grok login`; the setup's **Sign in to Grok** runs it) | 1.0.112 |
| Grok Bot | Preview, **not verified end to end** | A routine webhook out, a watched drop folder back | Create a routine in Grok Bot and paste its webhook address and key | Against a stand-in only |

- **Install** downloads the agent's pinned official release from its GitHub releases only
  when you click. The panel shows the version, size and source first; the archive must
  match its pinned size and SHA-256 before it is unpacked into ShadowCode's own folder.
  **Use My Archive…** runs the same checks on a copy you already have. In testing, the real
  release archives were installed from local copies and the download itself from a local
  test server; a download straight from GitHub inside the app hasn't been run yet.
  nanobot's install also fetches 108 hash-locked packages from PyPI (that part ran live,
  in under a minute).
- **Grok** was verified live with a real Grok sign-in: web research, an approved edit, a
  denied edit and Stop. The setup's **Sign in to Grok** button itself was not run live.
- **Grok Bot** sends your message to the routine's webhook, with the path of the folder for
  its results. That path normally contains your Mac account name. The key is kept in your
  Keychain; results come back to `~/ShadowCode Drop/Grok Bot/`. It is marked **Preview**:
  it has been tested only against a stand-in, not with Grok Bot itself, and it shows
  Connected only after its own check task comes back.
- **Last live runs.** OpenCode, Pi, goose, Open Interpreter and nanobot were run live again
  on 2026-12-16 for 3.0.1. Hermes, OpenClaw and Grok were last run live on
  2026-12-15 and not after the final hardening pass. None of them was run live again for
  3.0.2, which was tested with stand-ins.
- **Small models.** With Qwen3 4B, Open Interpreter can't write its patch format unaided
  (its live test gives it the patch); OpenClaw needs a context budget of 16K or more; and
  in a busy room a small model may answer from the room's history instead of acting.
- **Not connectable yet:** Muse Code and DotBot appear in Add Agent as arriving with
  ShadowCode's general ACP connection.

**ShadowCode's tools for agents.** Hermes can search Wikipedia, read a public web page, or
make a PDF (with a Markdown copy) for the room. Each use waits for your approval: the card
shows the search, the full address or the start of the document. Pages are read without
cookies or sign-ins, and addresses on your Mac or your local network are refused. Hermes
gives up on a tool call after 30 seconds, so its cards expire after 27. These tools are not
offered to Grok or OpenClaw in 3.0.2.

### Working with agents

**Sharing one model.** All local agents share the one loaded model and take turns, so a
busy agent can't starve another; the room says, for example, "Waiting for the local model
(2nd in line, behind Hermes)". Each agent's profile has a context budget; a request that
doesn't fit is refused with a note in the room. When macOS reports memory pressure, no
model is loaded and the room says why.

**While agents work.** ShadowCode stays in the menu bar (Settings › General): it shows which
agents are working, what waits for you, and measured memory and model speed. Closing the
window leaves agents working; quit from the menu bar item or ShadowCode › Quit, which asks
first if work is open. **Quick Chat** (⌃⌥⌘Space, changeable) opens a small window over any
app to message a room. Notifications for finished tasks and waiting approvals are off until
you turn them on in Settings › General (macOS asks then).

**ShadowBridge (T3 Code).** File › Connect T3 Code… links ShadowCode to T3 Code through
T3 Code's official MCP endpoint and sign-in. Paste the MCP URL from T3 Code › Settings ›
Sharing & access, approve **Read only** on T3 Code's page in your browser, and choose which
projects to share (none are preselected). **Mission Control** then appears in the sidebar
with the threads of those projects, what waits for you and recent events. ShadowBridge is
read-only: it never starts, messages or stops threads or answers approvals. T3 Code sets the
sign-in expiry. ShadowCode keeps its sign-in in your Keychain. Disconnect requests revocation
from T3 Code and removes the connection from the active library. If you see a warning,
follow it to finish local cleanup or revoke access in T3 Code. Older library copies can
retain project and thread data. Protect those copies separately.

### Your data

Your rooms, tasks, memory, models and agent profiles are in
`~/Library/Application Support/ShadowCode/`; keys for the local gateway and for connected
services are in your login Keychain. Settings › Privacy & Storage shows disk use and makes a
diagnostics file for you to review. Saving it does not send a report. Filters can miss
private details. Share only a reviewed excerpt if needed.

ShadowCode 3.0 uses the same app name and data folder as the 2.x Mac app. It doesn't read,
migrate or remove 2.x settings and history (the `config`, `data` and `state` folders there).

### Known limitations

- These source changes are under review. For the notarized public build see [Install on a Mac](#install-on-a-mac).
- Grok Bot is a Preview: it hasn't completed a live round trip with Grok Bot itself.
- An agent's **Install** button hasn't yet downloaded from GitHub in testing (see
  [Agents](#agents)). OpenClaw running commands (off by default) wasn't exercised live.
- In 3.0.2, if the library is full, free space on its disk and try again. If a newer
  ShadowCode wrote it, update the app. Only an unreadable library that failed to open
  offers **Move Damaged Database Aside…**. Use **Reveal Data Folder** to find your files.
  Moving a library keeps a dated backup and starts a fresh one when you reopen ShadowCode.
  It does not repair the original. ShadowCode tries to save a copy before changing the
  library format. It normally keeps three automatic copies. Older formats and
  interrupted upgrades can leave more copies when the original is uncertain. An update can proceed
  even if the backup fails. **Restore Copy** checks a selected file before replacing
  the library. Choose only a copy you trust. Later changes will be missing.
  In the review build, if a drive cannot lock your library, ShadowCode stops before opening it for
  changes. Quit every copy and move a complete copy of the data folder to a
  local drive that supports locking. Keep the original intact.
  Make your own backup before updating. To do that,
  quit ShadowCode, then copy the whole `~/Library/Application Support/ShadowCode` folder to
  another disk. To go back, quit ShadowCode and put that folder back in the same place. Keys
  stay in your login Keychain and aren't in the copy. Neither are your project folders, Grok Bot's
  results in `~/ShadowCode Drop`, or the appearance, notification and shortcut choices,
  which are in the Mac's preferences. If you
  see a warning about an incomplete move, keep all files with the displayed backup name
  together with the original folder.
- In the review build, only one copy of ShadowCode can have a library open. A second copy, such as a
  download opened beside the installed app, says that ShadowCode is already open and changes
  nothing. Quit the other copy first to use it. If the drive cannot lock folders,
  leave the original intact. With every copy closed, restore the complete folder
  at the location above on a Mac whose home folder supports locking. Preserve any
  existing library there separately first. Reopen and check rooms, drafts and files.
- When Hermes reads a web page, the address is checked before and after the request, but a
  name that changes its address in between (DNS rebinding) could still make the request
  itself reach a private address; its answer is then discarded.
- [Checks](https://github.com/ShadowfetchStudio/ShadowCode/actions/workflows/ci.yml) builds
  and tests the Swift package on macOS, then assembles the Mac app with a local signature
  and starts it. Release signing, notarization, sanitizer runs, endurance checks and live
  agent tests are separate from that workflow.
- Not reviewed by a person for this release: VoiceOver, keyboard-only use and the dark
  appearance (light renders and accessibility audits were automated).

The full list, with causes: [`.ai-learning/KNOWN_ISSUES.md`](.ai-learning/KNOWN_ISSUES.md).

### Using the current Mac source build

**Mac source preview** · [Round 31](.ai-learning/CRUCIBLE_R31.md) enforces `Limits.gatewayBodyBytes` on non-streaming `InferenceGateway` responses, bounds `MCPClient.listTools()` pagination against repeated/empty cursors, and coalesces duplicate keys in `JSONObjectEdit.setting(_:in:)`. Live human checks (VoiceOver, dark-mode sidebar contrast, five-job workflows) are owner-confirmed complete; public distribution remains held pending hosted CI and a notarized archive on this exact commit.

**Local verification** · Full `swift test --no-parallel` passed **973 tests in 169 suites** with 0 failures and 0 warnings (Release `QueueFillBenchmark` `over50ms=0`, TSan 28/28, ASan 28/28, 0 secrets in 1,740 tracked files; isolated `arm64` test bundle verified). See [Round 31](.ai-learning/CRUCIBLE_R31.md), [Round 30](.ai-learning/CRUCIBLE_R30.md), [Round 29](.ai-learning/CRUCIBLE_R29.md), [Round 28](.ai-learning/CRUCIBLE_R28.md), [test instructions](macos/TESTING.md) and [R27 endurance](.ai-learning/R27_ENDURANCE.md).

ShadowCode 3.0.1 and earlier can omit the earliest messages when a room has more than 100,000 messages. Keep the original library if you need to export a long conversation again.

**Start on Mac.** Use **Choose Agents** to pick a connection, even if you skipped setup earlier. A provider account can work without a local download. **Get a Local Model** is available for agents that use one. Choose **Open a Project Folder** in the sidebar and then **New Conversation**. [See setup and data handling](docs/USER_GUIDE.md#start-on-mac).

**Focus on the current room.** Press ⌥⌘P to enter or leave [Presentation Mode](docs/USER_GUIDE.md#focus-on-a-conversation-on-mac). ShadowCode restores the sidebar and inspector when you return.

**Change command access on Mac.** Use Settings → Permissions and review the agent’s own override. Stop an active turn before changing access if you need it to end now. The next turn uses the new permissions. If access changes while an agent opens, review the message and retry if prompted.

**Choose who replies.** In a new, empty room, select **Add an Agent** to connect your first agent or **Choose Participants** to invite an existing one. Use **Participants** in the toolbar to change the group later. In an approval card, press ⌘R to review the change. Escape closes the review without approving it.

**Save a conversation.** Choose **Room → Export** for Markdown or JSON. You can keep working while the file saves. Check the saved text for private file names and paths before sharing. [What the export includes](docs/USER_GUIDE.md#save-a-conversation-on-mac).

**Check a message before sending.** A mention asks that participant to respond. Mentions don’t make messages private. A new session may receive room history, but an ongoing session may miss other agents’ replies. Paste just the decision you want reviewed. Use **Recipients** to check who will reply, especially if the pasted text includes @names. If an agent leaves, check Participants and select a new recipient. Quick Chat leaves the main window’s draft alone.

**While a message is saving**, the Send arrow changes to circular arrows after a short delay. You can keep typing. Return won’t submit another message until the first save finishes, even if you leave the room and come back. If the send fails, including when the selected recipient has left, choose **Copy Unsent Text** before dismissing the alert to keep the original text. Check what’s in the composer before retrying. The copy excludes attachments.

**Quitting during a save.** ShadowCode waits for the message before checking what Quit would interrupt. If the save fails, the app stays open so you can copy the original message. If several sends fail together, review each room’s alert. Paste any text you want to keep before copying the next message. Then you can quit again.

**If a draft cannot be saved**, copy your text before changing it. A conflicting save keeps your version in the composer and stops Quit. Review the text, then edit it to save a new version. This build also handles a clock moving backward. It cannot recover text already lost on an earlier build.

**Switch rooms.** ShadowCode clears the previous room’s transcript as soon as the selection changes. Quick Chat can follow the main window or keep a different room selected. When a burst of work arrives, the room list updates in groups. Approval requests still have their own event path.

**Keep an unsent draft.** A room saves typed text locally after a short pause. Switching rooms or quitting normally also saves pending text. If the save fails on Quit, ShadowCode stays open. Fix the storage issue and try again. Messages over 32,000 characters or containing a null character stay in the draft until you correct them. A saved draft keeps file references. After reopening, check for moved or missing files and replace those references before sending. Quick Chat is temporary.

**Keep a turn waiting.** While an agent is working or waiting for approval in a room, later messages to that agent in that room stay queued. You can pause or stop an unsent turn. Other agents and rooms can continue independently. Pause and Stop All include work older than the recent history list. When you quit, unsent turns wait for Resume and dispatched work stays stopped.

**Recover a conversation.** After an unexpected exit, **Resume Paused** restarts eligible messages in submission order for each agent in its room. A paused room or an earlier version can still have messages waiting. In Activity, use **Open Version** to inspect a different version. Opening it does not send anything. [Read the recovery steps](docs/USER_GUIDE.md#review-paused-messages-on-mac).

**Review proposed edits on the Mac source build.** Use **Review…** to read beyond the preview. Jump between changes with **Next change** and **Previous change**, or press **Escape** to leave the decision open. [See how to review a proposal](docs/USER_GUIDE.md#check-an-agents-file-edit-on-mac) and [check the latest Round 20 evidence](.ai-learning/CRUCIBLE_2026-12-19_R20.md).

**Revisit a Mac conflict.** Use Command-K to find the original room. The inspector shows the latest undoable resolution for that room when there is no active conflict. Check the filename, both agents and the chosen result. Use **Undo** in that row to revisit the decision. Command-Z only undoes typing. Compare the saved file in your editor before continuing. If another program holds a lock, finish its save first. Keep a separate copy if the file has multiple hard links or the volume cannot exchange files safely. If another editor saves during the exchange, ShadowCode tries to restore that version or keep a separate copy. Choose **Reveal in Finder** in the warning or Activity log. Check both versions before you continue. A pending approval stays in view when you resize at the end of a room. Scroll back to check an earlier message without following each new token. The late-save monitor covers at most the last 32 replacements for 30 seconds while ShadowCode is open.

**Release review of 3.0.1** · [Crucible Round 2 report](.ai-learning/CRUCIBLE_2026-12-16_R2.md) ([Round 1](.ai-learning/CRUCIBLE_2026-12-16.md)).

### Build from source (Mac)

See the [Swift architecture](macos/ARCHITECTURE.md) for the message and quit paths. Use [Mac verification](macos/TESTING.md) for isolated profiles, reproducible queue measurements, crash recovery and long-session tests.

Xcode 16 or later with Swift 6, and CMake for llama.cpp (the script clones the pinned
llama.cpp release the first time):

```bash
cd macos
swift test --no-parallel        # unit and integration tests, matching Checks
scripts/build-app.sh            # Release build, signed, in $SHADOWCODE_BUILD_ROOT/dist
scripts/install.sh              # build, verify, install into /Applications (keeps .previous)
INSTALL_DIR=~/Applications scripts/install.sh --skip-build   # another folder
scripts/endurance.sh 30         # 30-minute endurance run of the shared-gateway stress test
```

`SHADOWCODE_BUILD_ROOT` is where builds go. It defaults to
`~/Library/Caches/ShadowCode-Build`. Set `LLAMA_SRC` to use a llama.cpp checkout you
already have; it must be unchanged and at the pinned commit.

`install.sh` refuses while ShadowCode is running (`--force` overrides). It stages the
replacement and a copy of the current app on the destination volume. Allow room for
both. It checks the bundle identifiers before replacing a matching `.previous` backup,
then exchanges the staged and installed apps atomically. An unrelated folder in
either location or a volume without atomic exchange support stops the update.
Signing uses your Apple Development identity
(`scripts/signing-identity.sh`), or ad hoc if you have none. A `--test` build is signed
ad hoc and never asks the login Keychain; set `SIGNING_IDENTITY` to sign one with an
identity you name. The build number is the
repository's commit count at the commit you build.

# ShadowCode 2.x for Linux and Windows

ShadowCode 2.x is a local-first AI coding agent for Linux and Windows (and, until 3.0,
macOS). Work with Codex, Claude Code, Cursor, Antigravity, Grok, OpenRouter, and supported
local AI models from one desktop application. Bring your existing subscriptions, use API
keys, or run open-weight models on your own hardware.

![ShadowCode workspace](docs/images/workspace-light.png)

- **One picker.** The composer lists **Subscriptions** (or **Vendor CLIs** when billing is unconfirmed), **On this computer**
  and **API keys** in one menu. Each row shows whether it is ready, whether it
  runs locally or in the cloud, and the usage figures the vendor reports.
- **Usage figures come from the vendor.** If a vendor exposes no usage, the row
  says *Usage unavailable* and gives the reason. ShadowCode never makes up a
  figure.
- **Local models run on your hardware.** A bundled, pinned llama.cpp runs on
  Vulkan GPUs or the CPU. A short list of free, Apache-2.0 models (Granite,
  Gemma 4, gpt-oss, Qwen3.6) downloads on request, with a recommendation for
  your memory and graphics card. Models already in an Ollama store can be
  imported by reference without copying.
- **You approve actions.** Choose *Ask before actions* or *Allow project edits*.
  Approval cards show the actual diff or command, say in one sentence what it
  does, how much it can affect and whether Rewind can undo it. After a task
  you review just what it changed (riskiest files first, with **Explain this
  change**), keep or undo each change, and rewind shell commands and
  subscription edits too.
- **Nothing leaves by accident.** Commits, pushes and pull requests are
  checked for secrets first, new packages are looked up before they are
  installed, API keys can be kept in the system keyring, and paid models
  stop to ask at a spending limit you set.
- **Explicit execution boundaries.** ShadowCode's native agent uses the
  configured command sandbox. Vendor agents and your own terminal follow
  their own execution rules; their tools do not inherit that sandbox.
- **A capable agent.** Subagents, language-server error checking after each
  edit, a repo map and code search over projects of up to 250,000 files, one
  rulebook for every agent, roles (a model to plan, one to implement, one to
  review), second opinions from another model, and support for `CLAUDE.md`,
  Cursor rules and Claude Code skills.
- **Help when it goes wrong.** A failed task says what went wrong in plain
  words with the next step, a stuck task pauses and asks, heads-ups point
  out skipped tests or changed CI, and Help (`?`) explains the words the app
  uses.
- **Edit and verify.** The editor highlights code and preserves drafts; attached
  context shows bounded content and estimates. **Run a check…** starts an explicit
  command from a completed task without another model turn, keeping your draft.
- **Everything in one window.** Run tasks side by side in worktrees, use your
  own terminal, go from commit to pull request, preview the app you're
  building, dictate with your voice, and follow along from your phone.

ShadowCode **2.3.1** is the latest 2.x version. Its source is tagged
[v2.3.1](https://github.com/ShadowfetchStudio/ShadowCode/tree/v2.3.1). No 2.x packages are
published on this repository's GitHub releases page at the moment, so the download and
installer instructions below describe the 2.3.1 packages but can't currently fetch them
from here; [Build from source](#build-from-source) works from the tag. See the
[2.x release notes](docs/RELEASE_NOTES.md), the
[Windows qualification record](docs/WINDOWS_LAPTOP_QUALIFICATION.md) and the
[release history](CHANGELOG.md).


## Install

Linux releases target x86_64 Linux with glibc 2.39 or newer (Ubuntu 24.04 or later).
From 2.1.0, aarch64 (64-bit ARM) packages are built and qualified too:
`ShadowCode_VERSION_aarch64.AppImage` and `ShadowCode_VERSION_arm64.deb`.
Each is signed for its own target and
published next to the x86_64 files, with its signature files named
`RELEASE-AUTH-aarch64`, `RELEASE-AUTH-aarch64.sig`,
`RELEASE-MANIFEST-aarch64.json` and `SHA256SUMS-aarch64`; download those with
the package and use the same installer and verifier commands with the aarch64
file name. See
[Distributing](docs/DISTRIBUTING.md#arm64-aarch64).
From 2.2.0 each release also carries Flatpak bundles for both architectures
(`ShadowCode_VERSION_x86_64.flatpak`, `ShadowCode_VERSION_aarch64.flatpak`,
checked with `ShadowCode_VERSION_flatpak.sha256`; see [Flatpak](docs/FLATPAK.md))
and macOS disk images (see [macOS](#macos)).
These x86_64 packages and checksums were built for 2.3.1. They are not currently published
here:

- `ShadowCode_2.3.1_amd64.AppImage`
- `ShadowCode_2.3.1_amd64.deb`
- `SHA256SUMS`, `RELEASE-MANIFEST.json`, `RELEASE-AUTH` and
  `RELEASE-AUTH.sig` (download these beside the package; the installer checks
  the publisher's signature before running anything)

### macOS

On a Mac, use [ShadowCode 3.0 for Mac](#shadowcode-30-for-mac). The 2.x Tauri app
(`ShadowCode_VERSION_aarch64.dmg` and `ShadowCode_VERSION_x64.dmg`, macOS 12 or later) is
deprecated on macOS and was never notarized. Its one-line installer,
`scripts/install-macos.sh`, installs a 2.x release's `.dmg` after checking it against that
release's `ShadowCode_VERSION_macos.sha256`; it can't install 3.0, and with no 2.x release
published here it stops without installing anything. Its 2.x settings and history are in
`~/Library/Application Support/ShadowCode` (`config`, `data` and `state`); shell commands
ran under the macOS sandbox (Seatbelt). To build the 2.x app yourself, run
`scripts/build-macos-app.sh` on a Mac with Xcode, Rust 1.95, Node 22 and cmake.

### Windows

`ShadowCode_2.3.1_x64-setup.exe` was built for 64-bit Windows 10 (version 1809 or later)
and 11, with its SHA-256 checksum in `ShadowCode_VERSION_windows.sha256`. It is not
currently published here. It installs for your user only (no
administrator rights) and includes llama.cpp for local models (CPU) and the
shell used by the Windows sandbox (busybox-w32, GPL-2.0; its complete source
is published beside the installer as
`ShadowCode_VERSION_busybox-w32-source.tar.gz`).

Install or update with one command in PowerShell; it checks the installer
against the release's checksums, installs it for the current user and adds
the `shadowcode` command to your PATH:

```powershell
irm https://raw.githubusercontent.com/ShadowfetchStudio/ShadowCode/main/scripts/install-windows.ps1 | iex
```

Or download the installer from the release page and run it. It is
distributed on GitHub only and is not code-signed, so Windows SmartScreen
shows **Windows protected your PC** for a copy downloaded in a browser:
choose **More info**, then **Run anyway** (the command above does not need
this).

On Windows the app is in `%LOCALAPPDATA%\ShadowCode`, settings in
`%APPDATA%\ShadowCode\config` and history in `%LOCALAPPDATA%\ShadowCode`.
Shell commands run in an AppContainer sandbox with busybox `sh`, so they
keep their POSIX syntax; the network allow-list is not available on
Windows. The Windows version is new: it is tested on GitHub's Windows
runners and one Windows 11 laptop, not yet on a wide range of PCs. See
[the Windows port notes](docs/WINDOWS_PORT.md).

### AppImage (recommended)

The installer requires signed release packages. Published 0.32.0
assets are checksum-only and cannot be installed by this new entry point; use
the instructions shipped with that released version for those existing assets.
The 0.33.0 release attempt failed before signing and publication. Its tag stays
unchanged. Version 0.33.1 was the first signed release; the public trust policy
in `release/trust` now authorizes 0.33.0 through 2.3.1.
For development, use [Build from source](#build-from-source).

Obtain an independently authenticated installer bundle as described below,
then put the signed release AppImage, `SHA256SUMS`, `RELEASE-MANIFEST.json`,
`RELEASE-AUTH` and `RELEASE-AUTH.sig` in one folder. Run the installer from the
reviewed bundle, which supplies its own verifier, public keys and installation
policy. Never obtain those trusted keys from the candidate download itself.
See [publisher authentication](docs/RELEASE_AUTHENTICATION.md) for the exact
bundle and bootstrap requirements.

From that independently authenticated installer bundle, run:

```bash
bash /path/to/trusted-bundle/scripts/install-appimage.sh /path/to/downloads/ShadowCode_2.3.1_amd64.AppImage
```

The installer takes the AppImage path (or `--recover`), resolves its own trusted
policy and keys, and verifies the adjacent release metadata. It installs only
the AppImage for the machine it runs on: `_amd64.AppImage` on x86_64 and
`_aarch64.AppImage` on aarch64, whose signed target must match the machine. Verifier flags such
as `--trust-dir` are not installer options.

[`scripts/install-appimage.sh`](scripts/install-appimage.sh):

- verifies the publisher signature, release identity and exact private AppImage
  snapshot before executing it. Checksum-only packages, checksum overrides and
  `--unverified` are refused; the flag is not a signature bypass.
- records the highest authenticated release durably and refuses downgrades or
  changed bytes under the same version. Restoring an older working app after
  failure does not lower this record.
- starts the new AppImage (`--version`) before replacing anything.
- extracts the bundled llama.cpp runtime (`usr/lib/shadowcode`) and checks it:
  no absolute or dangling symlinks, `COMMIT`, `architectures.txt` and `NOTICES`
  present, and `llama-server --version` reports the pinned commit.
- swaps the runtime into `~/.local/lib/shadowcode` with a rename. The old runtime
  is kept as `~/.local/lib/shadowcode.previous` until the install succeeds and is
  put back if a later step fails.
- installs the AppImage as `~/Applications/ShadowCode.AppImage`, the `shadow`
  and `shadowcode` launchers in `~/.local/bin`, and the desktop entry.
- leaves settings, history and project data alone. It removes older ShadowCode
  AppImages only after a successful install.
- records interrupted replacement before activation and restores the prior
  AppImage/runtime on retry when all recorded identities still match. Run
  `./ShadowCode/scripts/install-appimage.sh --recover` to attempt that recovery
  without the original download, using the same trusted installer bundle. Changed, ambiguous or activation-stage states
  are preserved for manual recovery.
- when a display is available, checks the first window: before activation it
  snapshots the profile database with SQLite's `VACUUM INTO` (close ShadowCode
  first; the installer refuses while it runs), then starts the new version,
  which must report that its database opened and its main window loaded
  within 120 seconds. Otherwise it is stopped and the AppImage, runtime,
  launchers and database snapshot are all restored; `--recover` does the same
  after an installer crash during the check. `SHADOWCODE_FIRST_START_CHECK`
  (`auto`, `require`, `skip`) and `SHADOWCODE_FIRST_START_TIMEOUT` (seconds)
  change this. Without a display the check is skipped and says so. An older
  version never opens a database a newer version changed, so a rollback
  cannot corrupt it.

After obtaining and verifying the intended package, run the AppImage without installing it:
`./ShadowCode_2.3.1_amd64.AppImage --appimage-extract-and-run`. FUSE is not
required.

### Debian package

The recommended route is the signed APT repository, which delivers updates
through `apt upgrade`:

```sh
sudo install -d -m 0755 /etc/apt/keyrings
curl -fsSLo /tmp/shadowcode-archive-keyring.gpg \
  https://shadowfetchstudio.github.io/ShadowCode/apt/shadowcode-archive-keyring.gpg
gpg --show-keys --with-fingerprint /tmp/shadowcode-archive-keyring.gpg
# Compare the fingerprint with release/trust/APT-SIGNING-KEY in a reviewed
# copy of the repository at a release tag; stop if it differs.
sudo install -m 0644 /tmp/shadowcode-archive-keyring.gpg /etc/apt/keyrings/
sudo tee /etc/apt/sources.list.d/shadowcode.sources >/dev/null <<'EOF'
Types: deb
URIs: https://shadowfetchstudio.github.io/ShadowCode/apt
Suites: stable
Components: main
Architectures: amd64 arm64
Signed-By: /etc/apt/keyrings/shadowcode-archive-keyring.gpg
EOF
sudo apt update && sudo apt install shadow-code
```

The keyring is fetched once, over HTTPS, and must be checked against the
fingerprint in a reviewed copy of the repository: like the AppImage
installer's trust bundle, a key downloaded beside the packages does not
authenticate itself. `Signed-By` scopes the key to this one source; it is not
added to APT's global trusted keys. The repository key is a separate OpenPGP
key from the Ed25519 publisher key: CI indexes only a `.deb` that already
passed `verify-native-release.sh` against `release/trust`, then signs
`InRelease` and `Release.gpg`.

Downgrade and rollback protection comes from APT. It verifies `InRelease` with
the keyring, checks every index and package against the SHA-256 sums in the
signed `Release`, and never replaces an installed version with a lower one
during `apt upgrade`; a downgrade needs an explicit `shadow-code=VERSION` and
`--allow-downgrades`. Earlier versions stay in the pool so an administrator can
roll back deliberately. `Release` carries no `Valid-Until` by default, so a
mirror or network attacker could keep serving an old signed `Release` (a
freeze); that withholds updates but cannot install anything older than what is
installed. The repository is published by the release workflow only; nothing
in ShadowCode adds or contacts it by itself.

To install one release by hand instead, verify the Debian artifact using the independently trusted verifier bundle.
`verified-deb-2.3.1` must not already exist; install the verified snapshot:

```bash
bash /path/to/trusted-bundle/scripts/verify-native-release.sh \
  --bundle-dir /path/to/downloads \
  --trust-dir /path/to/trusted-bundle/release/trust \
  --artifact ShadowCode_2.3.1_amd64.deb \
  --stage-dir ./verified-deb-2.3.1 \
  --expect-version 2.3.1
sudo apt install ./verified-deb-2.3.1/ShadowCode_2.3.1_amd64.deb
```

A `.deb` installed by hand this way gets no updates and none of the APT
repository's rollback protection; add the repository above to get both.
Checksums alone do not authenticate a publisher.

The deb installs `shadowcode` and the same llama.cpp runtime in
`/usr/lib/shadowcode`, with a manual page (`man shadowcode`) and bash, zsh and
fish completions. It depends on `git`, `libgomp1`, `libssl3`, `libasound2`,
WebKitGTK and `libc6 (>= 2.39)`, and recommends `libvulkan1`, which is needed
for GPU inference, and `bubblewrap`, which the shell sandbox uses. Removing or
purging it leaves your settings and history in place.
For the AppImage, `shadowcode completions bash|zsh|fish` prints the
completion script.

Distributions and administrators: see [Distributing ShadowCode](docs/DISTRIBUTING.md)
for verification, dependencies, default settings and the update-check switch.

### Updates

At most once a day, and when you press **Check now** in **Settings ›
About**, ShadowCode asks GitHub for the latest release. The request carries
no version or identifier, and nothing is downloaded or installed for you.
When a newer version exists, **Update available** appears in the status bar;
**Settings › About** links the release notes and shows how to update this
installation (the authenticated installer for the AppImage, `apt upgrade` from the
ShadowCode APT repository or your package manager for the deb, the macOS
installer command for the Mac app). Turn it off there with **Check for updates once a
day**; Offline mode pauses it. Distributions can turn it off for everyone.

If GitHub reports ShadowCode 3.0.0 for Mac as this repository's latest release, a 2.x
installation may show **Update available: 3.0.0**. That release is the new Mac app for
Apple silicon, not a 2.x update: keep 2.x on Linux and Windows, and on an Apple silicon Mac
install 3.0 by hand ([Install on a Mac](#install-on-a-mac)). In that case the one-line macOS
and Windows installers stop without installing anything, because that release has no 2.x
packages.

## First run

1. Choose a project folder. The first time, you are asked to trust it, because
   project instructions, hooks and plugins can influence or run work.
2. Choose a permission mode. *Ask before actions* is the default for new
   installs.
3. If no model is ready (no subscription signed in, no OpenRouter key, no
   local model), choose how ShadowCode should think: **Download a free model
   to run on this computer** (recommended for your hardware and preselected;
   size and time are shown, and nothing downloads until you press Download),
   **Use an OpenRouter key**, or **Sign in to a subscription**. A downloaded
   model is selected as soon as it is ready.
4. Open the picker with `Ctrl+M` or the model button in the composer. Rows that
   aren't ready yet point you to **Settings › Accounts** (sign in) or
   **Settings › Local models** (download a free model or add a GGUF).

## The picker

![Model picker](docs/images/picker.png)

The picker groups vendor routes under **Subscriptions** or **Vendor CLIs**, alongside **On this computer** and **API
keys** (OpenRouter, clearly marked as billed per token). Every row is a
concrete target with a stable ID, for example `cli:cursor:auto`,
`local:gguf:<hash>` or `api:openrouter:qwen/qwen3-coder`. Selecting it applies to the current
conversation, and ShadowCode remembers the choice per conversation. Rows
show:

- **Local** or **Cloud**.
- **Availability**: *Ready*, *Sign in*, *Setup required* or *Unavailable*. A
  row that isn't ready stays visible and tells you why.
- **Vision** if the model and the runtime both accept images.
- **Chat only** if a model has no tool support (a local chat template
  without tool calls, or an OpenRouter model that doesn't list `tools`), so it
  can answer questions but can't read or edit files.
- **Usage**: see below.

Send stays disabled until a ready row is selected. If you switch to a
different provider during a conversation, ShadowCode asks before sending local
content to the cloud. See [the user guide](docs/USER_GUIDE.md#switch-models-mid-conversation).

## Accounts and usage

![Accounts](docs/images/accounts.png)

**Settings › Accounts** checks each vendor CLI with its own documented status
command or protocol handshake. ShadowCode never opens credential files.
**Connect** runs the vendor's official login command and relays the URL or
device code it prints. **Disconnect** runs the vendor's logout command, after a
confirmation, because that signs the CLI out everywhere on this computer. It
then forgets ShadowCode's cached status, stored usage and resumable session IDs
for that vendor.

Active sign-ins remain available when you leave Accounts and return. Each
provider keeps its own progress and Cancel control, so connecting another
provider does not hide the first. A connected account alone does not establish
subscription billing; the app shows unknown billing when the vendor supplies
no evidence.

| Vendor | Runtime ShadowCode starts | Connect runs | Models come from | Image input | Approvals reach ShadowCode | Usage shown |
| --- | --- | --- | --- | --- | --- | --- |
| Codex | `codex app-server` (JSON-RPC) | `codex login` | app-server `model/list` | Yes (`localImage`), per model | Yes: command and file-change requests. Codex runs in its own sandbox (`workspace-write`, or `read-only` for Plan/Review) | Rate-limit windows per quota pool (for example 5-hour and weekly), reset times, plan, and credits only when reported |
| Claude Code | `claude -p --output-format stream-json --input-format stream-json --permission-prompts host` | `claude auth login` | Claude Code's own model list (SDK `initialize`): *Default*, aliases and full model names | Yes (image blocks) | Yes, through `--permission-prompts host`. Claude's own settings can pre-approve tools without asking | 5-hour and weekly plan windows and reset times, reported during tasks |
| Cursor | `cursor-agent acp` (Agent Client Protocol) | `cursor-agent login` | ACP session models, with exact IDs | When ACP `initialize` advertises image support | Yes, through ACP permission requests | *Usage unavailable*: Cursor reports its plan tier, not the remaining allowance |
| Antigravity | Google's ACP agent server `agy_acp_server.par` (installed from Accounts) | Google sign-in through the server's `authenticate` | The `model` config option of the ACP session | Yes (ACP image support) | Yes, through ACP permission requests | *Usage unavailable*: the server reports no plan usage |
| Grok | `grok agent stdio` (ACP) | `grok login` | ACP session models (falls back to `grok models`) | No: ACP reports `image: false` | Yes, through ACP. Grok has no read-only mode, so Plan/Review is not enforced by Grok | *Usage unavailable*: Grok reports token counts per task only |

- **API keys are never used.** Vendor CLIs start with provider API-key
  variables such as `OPENAI_API_KEY` and `ANTHROPIC_API_KEY` removed from their
  environment, so a subscription turn is never quietly billed per token. If a
  CLI itself is signed in with an API key, its rows say
  *API key login · billed per token* and show no plan usage.
- **Usage is saved.** The last usage snapshot is stored locally and shown as
  *Last checked …* after a restart, until the next check.
- **Plan limits stop the task.** If a vendor reports its plan limit, the task
  stops with *Plan limit reached* and you pick another model. ShadowCode never
  buys credits, redeems resets or turns on overages.

Setup details: [subscriptions](docs/SUBSCRIPTIONS.md).

**Antigravity** runs through Google's official ACP agent server instead of the
`agy` CLI, so it asks ShadowCode before running commands or editing files.
**Install** on its Accounts card downloads the server once (334 MB from
dl.google.com, checksum-verified); **Connect** signs in with Google.
**Disconnect** deletes ShadowCode's private Antigravity sign-in and leaves the
`agy` CLI and the Antigravity app signed in. Details:
[subscriptions](docs/SUBSCRIPTIONS.md#antigravitys-agent-server).

## Allowance and plan limits

The **Allowance** button in the status bar lists every way you can run a
model and how much of it is left: each subscription's reported usage windows
and reset times (or *Usage not reported*), OpenRouter credits left (the
smaller of your key's limit and your account balance), and the local models
that are ready (no quota). Only reported figures are shown.

When a subscription reports its plan limit, ShadowCode can keep going on a
local model: the same conversation continues on a model on this computer,
with the usual summary of earlier turns. This is the default; set **When a
plan runs out** to **Ask me** to choose each time. Details:
[user guide](docs/USER_GUIDE.md#when-a-plan-limit-is-reached).

## Compare

**Compare** (in the composer's **More** menu) runs one task on 2 or 3
models, each in its own Git worktree that starts from your latest commit plus your
uncommitted work. Your checkout is not touched while they work. The
**Comparisons** view shows the lanes side by side: files changed, checks run,
time and usage, and a link to each lane's conversation. **Keep** one result to
apply its changes to your working tree (nothing is committed), and **Wins in
this project** counts which model you kept. Managed local models run one after
another; cloud lanes can run concurrently. If cleanup cannot finish, retained
copies remain visible for retry. Save unsaved app editor drafts before starting
a comparison. Details: [compare](docs/COMPARE.md).

## Second opinions

Another model can review a change or an answer without touching your files:
it runs read-only, like **Ask**. In the Git tab, **Review staged changes**
(or **Review before every commit**) lists findings next to the diff they
point at, with **Ask the agent to fix this** and **Dismiss**; the commit waits
until you have seen them, never longer than you want. A task's **Review
changes** has **Review with another model**, and **Ask another model** under
an answer adds a labelled second opinion to the conversation that you can
continue on that model. ShadowCode suggests a different model from the one
that wrote the change, records usage and cost like any task, keeps offline
mode local, and asks before local work goes to a cloud reviewer. Details:
[user guide](docs/USER_GUIDE.md#get-a-second-opinion).

## Working in the window

- **Composer.** Type `@` to attach project files or folders (or a
  subagent), ↑ for earlier prompts, and switch between **Code**, **Plan**
  and **Ask**. Model, mode, permission and web controls stay visible; **More**
  holds reasoning effort, Compare and Worktree to keep the message area clear.
  A non-default effort remains marked on the **More** button.
  Your messages can be edited and resent, retried or copied.
- **Editor.** Open project files with syntax highlighting, find/replace,
  undo/redo and recovery drafts. Saving checks whether the file changed on
  disk before replacing it.
- **Run a check.** A completed task offers **Run a check…** for a command you
  choose. It uses the usual approvals, keeps your composer draft and records
  fresh output without another model turn. A passing check confirms that
  command only.
- **Drawer.** Your own terminals (a real shell, never shown to the model), a
  **Git** tab (branches, a suggested commit message, push, pull requests
  through `gh` or `glab` with CI checks), a **Preview** of your dev server
  where **Pick element** puts an element into your next message, and
  **Tools** (goals, automations, issues, background processes, worktrees).
- **Voice.** See [Voice input](#voice-input) below.

Details: [user guide](docs/USER_GUIDE.md), [app preview](docs/PREVIEW.md).

## What the agent can do

These apply to ShadowCode's own agent (local, OpenRouter and API models);
subscription CLIs bring their own agents.

- **Subagents** explore, plan or review in parallel, or make changes in an
  isolated worktree that come back as a diff for your approval. Define your
  own in `.shadow/agents`, `.claude/agents` or `.opencode/agent`
  ([subagents](docs/SUBAGENTS.md)).
- **Code intelligence.** Language servers (rust-analyzer, TypeScript,
  Pyright, gopls, clangd) report the errors an edit introduced; a ranked repo
  map and `search_code` help the agent find its way; an optional small
  embedding model adds search by meaning
  ([code intelligence](docs/CODE_INTELLIGENCE.md)).
- **Your project's instructions.** `AGENTS.md`, `CLAUDE.md` (also nested),
  Cursor rules, and Claude Code commands and skills are read; MCP tools are
  offered directly and your enabled MCP servers reach the subscription CLIs
  too.
- **One rulebook for every agent.** Your profile's rules, skills, commands
  and agents (`~/.config/shadowcode/profile/`) reach ShadowCode's own agent
  and every subscription CLI through each CLI's own per-run option, merged
  with the project's files. **Settings › Rules & skills** switches items on
  and off, shows what each agent reads, imports a profile from Git and adds
  starter skills; a skill checker reports problems
  ([rules and skills](docs/RULES_AND_SKILLS.md)).
- **Long conversations** are summarized by the model rather than cut,
  OpenRouter requests use prompt caching, and each task records its tokens
  and cost.

## Parallel tasks

Choose **Worktree** in the composer's **More** menu (or press
`Ctrl+Shift+Enter`) to start a task in its own worktree of the project, so it
runs while another task works in your checkout. When it is done, **Apply to project** (checked with `git apply
--check` first; conflicting files are listed and nothing is written), **Keep
as branch** or **Discard**. A worktree task can start from another branch,
and **Tools › Worktrees › Setup for new worktrees** copies files such as
`.env`, runs setup and teardown commands and gives each task its own `PORT`.
The sidebar marks conversations that are running,
need your approval, failed or finished while you were elsewhere; desktop
notifications cover the same, and clicking one opens its conversation. The
chip in the status bar shows context use and cost, e.g.
`42% · 38k / 128k · $0.12`. Details:
[user guide](docs/USER_GUIDE.md#run-tasks-side-by-side).

## Automations

**Tools › Automations** runs a saved prompt on a schedule (hourly, daily,
weekdays, weekly or cron) while ShadowCode or `shadowcode serve` is open,
each run in a fresh worktree with a time limit and a history of results and
cost. **Tools › Issues** turns a GitHub or GitLab issue into a task on its
own branch and offers a pull request that closes it. A
[GitHub Action](integrations/github-action/README.md) runs ShadowCode in CI
from an issue comment or a label. Details:
[automations](docs/AUTOMATIONS.md).

## Remote access (phone)

Follow and steer tasks from your phone or another computer in a browser:
**Settings › Remote access** (or `shadowcode serve --remote` without a
window) serves the same interface, off by default and on `127.0.0.1` unless
you choose another address. Pair a device by scanning a QR code; each device
gets its own access key that you can unpair. Terminals stay off remotely
unless you allow them, and secrets are never shown. Use Tailscale
(`tailscale serve` for HTTPS): plain HTTP on a local network is not
encrypted. Optional phone notifications through [ntfy](https://ntfy.sh)
say when a task needs approval, finishes, fails or reaches a plan limit.
Details: [docs/REMOTE.md](docs/REMOTE.md).

## Voice input

Hold the microphone button in the composer (or `Ctrl+Shift+Space`) and talk;
let go and the words are inserted at the cursor, never sent on their own.
Transcription runs on this computer with whisper.cpp after you install a
model in **Settings › Voice** (74 MB or 141 MB, downloaded only when you click
Install and checked against a pinned SHA-256), so the audio never leaves the
machine. With an OpenRouter key you can instead choose OpenRouter, about
$0.001 per minute of speech. Details: [voice input](docs/VOICE.md).

## API keys (OpenRouter)

No subscription? Create a key at [openrouter.ai/keys](https://openrouter.ai/keys)
and paste it into **Settings › Accounts › OpenRouter**. ShadowCode checks it
with OpenRouter, stores it only in your profile (or, if you choose, in the
system keyring), and never shows it again. The
picker's **API keys** group then lists OpenRouter's text models, with price
per million tokens, *Vision* when the model accepts images and *Chat only*
when it has no tool support. Search the picker by name or slug to find one.

These models run on ShadowCode's own agent loop, the same one local models
use, so your permission mode, approvals, checkpoints, the **Web** toggle,
image attachments (*Vision* rows) and review all apply. Every token is billed to your OpenRouter account; the Accounts card
shows credits used, your key's limit and the account balance, and a refused
request shows OpenRouter's own explanation (for example that the account is
out of credits). Each job and conversation records its
tokens and cost (`/cost`), Claude and Gemini requests use prompt caching, and
rate limits are retried automatically. Spending limits (by default $1 a task
and $10 a day) pause a task and ask before it spends more, and the composer
shows a price before you send. Details: [OpenRouter](docs/OPENROUTER.md).

## Local models

![Local models](docs/images/local-models.png)

**Settings › Local models** shows the runtime, the detected hardware, the
loaded model, your models, free models to download, and GGUF files you add
(a single file or a folder).

- **Free models to download.** A short list of Apache-2.0 GGUF models, from
  Granite 4.2 3B (2.1 GB) to Qwen3.6 35B-A3B (19 GB), each pinned to one
  Hugging Face commit and SHA-256. One is recommended for this computer's
  memory and graphics card. A download starts only when you choose
  **Download**, checks the free disk space first, can be paused, resumed
  (even after a restart) or cancelled, and is verified before the model
  appears. Offline mode refuses downloads. **Delete** removes a downloaded
  file. See [free models](docs/LOCAL_MODELS.md#download-a-free-model).
- **Your own files.** Removing a file you added never deletes it.

- **Model metadata comes from the file.** ShadowCode reads the GGUF header for
  architecture, trained context, chat template and tensors, never the file name.
  A model whose architecture the bundled llama.cpp doesn't support is listed as
  incompatible, with the reason.
- **Tool-template compatibility.** The exact supported Hermes 2 Pro Llama-3
  metadata and plain-chat template select a bundled upstream tool template.
  ShadowCode confirms the runtime's reported template identity before enabling
  tools and shows the applied template provenance. It does not rewrite model
  files or Ollama settings. Other models keep their embedded template; a
  compatibility profile alone does not establish coding quality.
- **Import from Ollama.** Models in an existing Ollama store can be imported
  by reference: ShadowCode registers the store's blob paths, including any
  vision projector. It never copies the blobs, never writes to the store and
  doesn't need the Ollama daemon. The store is found through `OLLAMA_MODELS`,
  the Ollama systemd user unit, or `~/.ollama/models`.
- **GPU or CPU.** The runtime has a Vulkan module and CPU variants for every
  x86-64 level. When the memory estimate fits in VRAM, all layers go to the GPU.
  When it doesn't, llama.cpp offloads what fits. If the GPU start fails, ShadowCode
  retries once on the CPU and the row says *CPU fallback*. Only one model is
  loaded at a time. The model can't be swapped or unloaded while a task is
  using it.
- **Memory estimate.** Context starts at the lower of the trained context and
  16,384 tokens (`local_engine.context_size`). It is halved until the estimate
  fits in VRAM (1 GiB kept free) or RAM (2 GiB kept free), but not below 4,096
  tokens. The number shown is the context the server actually runs with.
- **Vision.** Only a model with a paired vision projector (mmproj) is marked
  Vision. A projector is paired by file name (`<model>.mmproj.gguf`,
  `<model>-mmproj.gguf`, `mmproj-<model>.gguf`) or when a folder holds exactly
  one model and one projector, and it must match the model's embedding width.
  After loading, the flag comes from what the server reports.
  Vision models also get a `view_image` tool.
- **Chat only.** If the chat template has no tool calling, no tools are sent to
  the model.

The runtime runs `llama-server` on `127.0.0.1` with a new random key for each
launch, passed through its environment. The server's web UI is disabled.
Details: [local models](docs/LOCAL_MODELS.md).

## Web and network

ShadowCode's own agent loop has `web_fetch` and `web_search`. They are offered
only for a task started with web turned on: in the window, the **Web** chip in
the composer, which appears for local rows. Vendor CLIs use their own web
tools. Web access refuses loopback, private, link-local and metadata
addresses, CGNAT, multicast and non-standard ports. It re-checks every
redirect and caps time and size.
`web_search` uses DuckDuckGo's HTML page. DuckDuckGo often answers automated
requests with a bot check; ShadowCode then asks
[Marginalia Search](https://www.marginalia.nu/)'s public API, a keyless API
for programs (an independent index, so results lean toward smaller sites). If
both fail, the tool says no results were retrieved and never makes any up. If
you run your own [SearXNG](https://docs.searxng.org/) instance, set
`network.searxng_url` (for example `http://localhost:8888`, with `json`
enabled under `search.formats`) and `web_search` asks it first.
`web_fetch` works independently of search.

**Settings › Permissions & network** has three network modes:

| Mode | Effect |
| --- | --- |
| Online | Everything allowed by other settings |
| Web tools off | ShadowCode's own agent loop gets no web tools. Subscriptions still work |
| Offline | Only models on this computer run. Cloud rows are unavailable, and no vendor process is started for status, models or usage |

## Permissions

| Mode | ShadowCode's own tools (local and OpenRouter models) |
| --- | --- |
| Ask before actions | File edits and shell commands wait for your approval |
| Allow project edits | File edits inside the project run without asking. Shell commands, deletes and Git history changes still ask |

These rules apply to ShadowCode's own tools. Privileged commands (`sudo`, `su`,
`pkexec`, `doas`, `run0`) are blocked unless you allow them, and then they
still ask. Destructive Git commands ask. Edits outside the project are refused.
Plan and Review tasks are read-only.

Approval cards show the diff of a file change or the full command and its
folder. **Allow for this task** covers the same kind of action (all file
edits, or one program and subcommand such as `cargo test`) until the task
ends; chained, privileged and destructive commands always ask. **Deny with
note** tells the agent why. After a task, **Review changes** shows only that
task's files, with per-change Keep and Undo; **Rewind** asks first and can be
undone.

Vendor CLIs enforce their own sandbox. ShadowCode shows the approval requests
they send and denies them automatically in read-only tasks. Each vendor
decides which of its actions ask; the table above shows how its requests reach
ShadowCode.

ShadowCode's shell commands run in a bubblewrap sandbox when it is
available: an empty home folder with read-only toolchains, a writable
project, and the network off, on or limited to an allow-list of hosts. Turn
on **Require sandbox** to refuse commands when bubblewrap is missing;
otherwise Landlock applies with a warning. This is not a complete
operating-system sandbox, and background processes and hooks are not
sandboxed. See [SECURITY.md](SECURITY.md).

## Use it from Zed or JetBrains

`shadowcode acp` runs ShadowCode as an [Agent Client
Protocol](https://agentclientprotocol.com) agent, so it appears in Zed's and
JetBrains' agent panels with the same models, approvals, plans and history as
the window. `shadowcode acp --print-config zed` prints the entry to paste into
Zed's `settings.json`:

```json
{
  "agent_servers": {
    "ShadowCode": { "type": "custom", "command": "/usr/bin/shadowcode", "args": ["acp"], "env": {} }
  }
}
```

The editor's project must be trusted in ShadowCode (or start the agent with
`--trust`). It works with the desktop open or closed. See
[ACP_SERVER.md](docs/ACP_SERVER.md) for JetBrains and other clients.

## Data locations

| What | Where |
| --- | --- |
| Settings | `~/.config/shadow-agent/config.yaml` ([example](config.example.yaml)) |
| Secrets for HTTP providers, including the OpenRouter key (`OPENROUTER_API_KEY`) | `~/.config/shadow-agent/secrets.env` (mode 600) |
| Remote access: switches, paired devices (token digests only), phone notifications | `~/.config/shadow-agent/remote.json` (mode 600) |
| Conversations, jobs, events, goals, usage snapshots | `~/.local/state/shadow-agent/shadow-agent.db` (SQLite, database format 27; copied to `shadow-agent.pre-native-<id>.sqlite` before an upgrade changes it) |
| Backups (Settings › Your data, `shadowcode backup`) | `~/.local/share/shadow-agent/backups` |
| OpenRouter model list (cache) | `~/.local/state/shadow-agent/openrouter-models.json` |
| The update check's last answer | `~/.local/state/shadow-agent/update-check.json` |
| Webview storage | `~/.local/share/shadow-agent/webview` |
| llama.cpp runtime (AppImage install) | `~/.local/lib/shadowcode` |
| Free local models (downloaded from Settings › Local models or the first run) | `~/.local/share/shadow-agent/local-models` |
| Voice models (installed from Settings › Voice) | `~/.local/share/shadow-agent/voice/models` |
| Code intelligence: language servers, embedding models, search vectors (installed from Settings › Code intelligence) | `~/.local/share/shadow-agent/code-intel` |
| Antigravity agent server (installed from Accounts) | `~/.local/share/shadowcode/antigravity-acp/1.2.1` |
| Antigravity sign-in (ShadowCode's private profile) | `~/.local/share/shadowcode/antigravity-acp/profile` |
| Project notes, skills, attachments | `<project>/.shadow/` |
| Your rules, skills, commands and agents for every project, Git imports | `~/.config/shadowcode/profile/` |
| Rules & skills switches, imports and export links | `~/.config/shadow-agent/rulebook.json` (mode 600) |

On macOS, 2.x settings, data and state are the `config`, `data` and `state`
folders in `~/Library/Application Support/ShadowCode`, the cache is
`~/Library/Caches/ShadowCode`, and a llama.cpp runtime you build yourself goes
to `~/Library/Application Support/ShadowCode/llama.cpp` (the app carries its
own).

The directories are named `shadow-agent`, and keep that name in every 1.x
version so every upgrade finds your data. `--profile DIR` keeps a separate
set, for example for development. The Antigravity directories follow
`XDG_DATA_HOME` and are shared by all profiles. Backing up, restoring,
repairing and resetting are in [Your data](docs/DATA.md).

## Build from source

Requirements: Rust 1.95, Node.js 22.12 or newer, and on Ubuntu 24.04:

```bash
sudo apt-get install build-essential pkg-config cmake clang libgtk-3-dev \
  libwebkit2gtk-4.1-dev librsvg2-dev libayatana-appindicator3-dev \
  libasound2-dev patchelf
```

`cmake`, a C++ compiler and libclang build the whisper.cpp inside
`whisper-rs-sys` (voice input); `libasound2-dev` is for microphone capture.
`.cargo/config.toml` builds it for x86-64 with AVX2 rather than for the
build machine's CPU.

```bash
npm --prefix ui ci
npm --prefix ui run build
cargo build -p shadowcode-desktop --locked
./target/debug/shadowcode --profile /tmp/shadowcode-dev --workspace /path/to/project
```

Local models also need the managed llama.cpp runtime.
[`scripts/build-llama.cpp.sh`](scripts/build-llama.cpp.sh) builds the commit
pinned in [`tools/llama.cpp.pin`](tools/llama.cpp.pin) without root. It writes
`packaging/llama.cpp/bin` and, unless you pass `--no-user-install`, installs to
`~/.local/lib/shadowcode`.

- **Toolchain:** `git`, a C/C++ compiler and `cmake`. For cmake, the script
  uses `SHADOWCODE_CMAKE`, then `.venv/bin/cmake` in this checkout, then
  `cmake` on `PATH`. `ninja` is used if present.
- **Vulkan module:** needs the `libvulkan-dev` headers and a `glslc` shader
  compiler. `tools/glslc-flatpak.sh` looks for `SHADOWCODE_GLSLC`, then
  `glslc` on `PATH` (Ubuntu package `glslc`), then the compiler inside a
  user-installed `org.freedesktop.Sdk` flatpak runtime. SPIRV-Headers is
  fetched automatically at the pinned commit. If glslc or the Vulkan headers
  are missing, the script builds a CPU-only runtime and prints a warning.
  `--cpu-only` or `SHADOWCODE_LLAMA_VULKAN=0` asks for that explicitly.
- **Licenses:** the license texts of everything compiled in are copied into the
  runtime's `NOTICES/`. `--notices-only` refreshes them without recompiling.

Release packaging is described in [docs/RELEASING.md](docs/RELEASING.md).

## Tests

```bash
cargo +1.95.0 fmt --all --check
cargo +1.95.0 clippy --workspace --all-targets --locked -- -D warnings
cargo +1.95.0 build -p shadowcode-desktop --locked   # process tests launch this binary
cargo +1.95.0 test --workspace --locked
npm --prefix ui run typecheck
npm --prefix ui test
(cd ui && npx playwright install chromium && npm run test:e2e)
node --test scripts/test-llama-runtime.mjs
bash scripts/test-install-appimage.sh
node scripts/check-secrets.mjs
```

The Rust tests use fake vendor CLIs and a fake `llama-server`, so they need no
account or GPU. The Playwright suite runs against `vite preview` of a test
build with a fake engine. `ui/e2e/check-bundle.mjs` checks that the fake engine is
not in the production bundle. `scripts/check-secrets.mjs` fails if a tracked
file looks like it holds a real API key or private key, or if a `.env` or
`secrets.env` file is tracked. See [CONTRIBUTING.md](CONTRIBUTING.md).

Live checks use real accounts and cost a little plan allowance or credit, so
they are not part of the suite. `live_vendor_turn` runs one short real turn
through the same service the window uses, in a throwaway profile and project:

```bash
cargo run -p shadowcode-core --example live_vendor_turn -- <picker id> [--second|--command|--file|--mcp|--web|--image|--switch <id>|--model-switch <id>] [--effort <level>] [--binary <path>]
```

`--second` sends a follow-up to check resume. `--command` asks for one
harmless shell command and approves it through the approval API. `--web`
gives the task web tools (ShadowCode's own loop only). `--image` attaches a
small red PNG. `--switch <id>` continues the conversation on another row and
checks that consent is asked before the handoff. `--model-switch <id>` sends
the follow-up on another model of the same vendor (its own session is
resumed). `--file` asks for one file edit and `--mcp` enables a small stdio
MCP server for the project and asks the vendor to call it, both approved
through the approval API. `--effort <level>` sends the composer's reasoning
effort, `--prompt <text>` replaces the first prompt, and `--binary <path>`
runs another copy of the vendor CLI (a newer release in a scratch folder).
`--openrouter-cache <file>` starts from a saved OpenRouter model list. Vendor CLIs keep their own
sign-in; OpenRouter rows read the key from `OPENROUTER_API_KEY`, because the
throwaway profile has no `secrets.env`.

`live_roles_turn` runs one small Plan → Implement → Review task (fix a
one-line bug) with a model per role, answering approvals yes and printing
each role's model, cost, verdict and the approvals' labels. `--ollama <model>`
makes the conversation's model an Ollama model on this computer, so consent
is asked before a cloud role runs; a role left out uses the conversation's
model and `skip` skips plan or review:

```bash
cargo run -p shadowcode-core --example live_roles_turn -- --plan cli:grok --implement "" --review "" --ollama qwen3:8b-q8_0 [--conversation <picker id>]
```

The free-model list has two network checks and one window check, all opt-in
(they download from Hugging Face). The first re-checks every pin; the second
downloads one model with a pause and a resume; the third drives the real
window through a first run with no account (vendor CLIs hidden, empty `HOME`),
downloads the smallest model (about 2 GB, into a scratch profile), runs one
short task on it and deletes it:

```bash
cargo test -p shadowcode-core --lib catalog_matches_hugging_face -- --ignored
SHADOWCODE_LIVE_DOWNLOAD_DIR=/tmp/models cargo test -p shadowcode-core --lib live_download_pause_resume_verify -- --ignored
xvfb-run -a dbus-run-session -- node scripts/test-native-first-run.mjs
```

## More

- Mac (3.0): [what it does and doesn't do yet](docs/MAC_PARITY.md) ·
  [release review (Crucible, 2026-12-16)](.ai-learning/CRUCIBLE_2026-12-16.md) ·
  [known issues](.ai-learning/KNOWN_ISSUES.md) ·
  [third-party notices](macos/THIRD_PARTY_NOTICES.md)
- 2.x: [User guide](docs/USER_GUIDE.md) · [Architecture](ARCHITECTURE.md) ·
  [Security](SECURITY.md) · [Subscriptions](docs/SUBSCRIPTIONS.md) ·
  [Local models](docs/LOCAL_MODELS.md) · [Voice input](docs/VOICE.md)
- The drawer has your own terminals, a Git tab (branch, commit with a
  suggested message, push, pull requests with CI status), a **Preview** of
  your dev server where you can pick an element (or a console error) to put
  in your next message ([app preview](docs/PREVIEW.md)), and **Tools** (goals,
  scheduled automations, start a task from a GitHub/GitLab issue, background
  processes, worktrees): [automations and issues](docs/AUTOMATIONS.md).
- Run ShadowCode in GitHub Actions (`/shadowcode <task>` in an issue comment,
  or a label for a pull request review) with the
  [GitHub Action](integrations/github-action/README.md). Integrations (skills, MCP, plugins, hooks,
  Guardian, vendor tools, health) are under **Settings › Advanced**. The same executable
  also has a CLI (`shadowcode run`, `shadowcode tui`, `shadowcode mcp serve`,
  `shadowcode acp`): [native CLI](docs/NATIVE_CLI.md), [terminal
  UI](docs/NATIVE_TUI.md), [MCP](docs/NATIVE_MCP.md), [editors over
  ACP](docs/ACP_SERVER.md).
- Package notices: [licenses/native](licenses/native/README.md). Packaging
  for distributions: [Distributing ShadowCode](docs/DISTRIBUTING.md).

## Support the project

If ShadowCode is useful to you, you can [buy me a coffee](https://www.buymeacoffee.com/shadowfetcu).

## License

ShadowCode is licensed under the [Apache License 2.0](LICENSE) · Copyright
2026 Shadowfetch. If you share a copy or a modified version, include the
[NOTICE](NOTICE) file, which credits Shadowfetch as ShadowCode's original
creator, and mark the files you changed. The license doesn't grant use of
the ShadowCode name for other products. Releases up to 0.31.0 were
published under the MIT License.

## Continuous quality review

[Testing history and next experiments](.ai-learning/LEARNING_LOOP.md) · [Round 12 findings](.ai-learning/CRUCIBLE_2026-12-17_R12.md). Run `python3 -B .ai-learning/loop.py` to review open risks before contributing.
