# Mac access in the bot workspace

Open **Bots → Local Mac → Check Mac computer-use access**. A bot with no connected apps can use **Conversation details → Activity** to reach the same check. On Apple Silicon, each permission shows its purpose, current status and a Settings button when access is needed. The two results describe macOS privacy grants for the running desktop app. macOS can also request permission to control System Events during an action.

After the first check, returning to the panel's window refreshes the results. A failed check clears the previous grants and offers a retry. When a Settings button disappears because access was granted, keyboard focus returns to **Recheck Mac access**.

| 2.9.0 | 2.9.1 |
| --- | --- |
| ![Compact permission badges with a generic Open button](before-light.jpg) | ![Separate Access rows, the scope of each grant, and the settings action](after-light.jpg) |

![Apple Silicon access panel at a 390-pixel viewport in dark appearance](after-dark-390.jpg)

## Verification

- Exercised the actual React interface in Brave on Apple Silicon with a disposable test bridge reporting Accessibility granted and Screen Recording pending. These images show the layout with fixture grants.
- Opened results with the keyboard in light appearance and the pointer in dark appearance. At a 390 CSS-pixel viewport the results had 305 pixels of content in 305 pixels of available width.
- The computer-use component passed 13 tests including picker release, malformed replies, stale results, named Settings links, focus restoration, and 100 rapid focus events while a native check was pending. Only one recheck reached the mocked bridge. The component, bot abilities and roster suites together passed 19 tests.
