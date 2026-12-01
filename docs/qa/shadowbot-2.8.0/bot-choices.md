# Project bots on the Mac

Open a project, choose a ready model in the composer, then click **Bots → New bot**. For a local-model check, name it *Release reviewer*, choose **Upload photo**, and enter *Release editor* as its label. Give it the standing instruction “Summarize changes in this project and ask before editing.” Create the bot and ask it to read a project file you know. The composer shows the selected model. Switching bots restores each bot’s conversation and model choice. [Setup and native app controls](../../USER_GUIDE.md#work-with-project-bots)

## Desktop choices in 2.8.0

| What you want to do | ShadowCode control and behavior |
| --- | --- |
| Organize several bots | The left roster supports a main bot, pins, named sections and hidden bots. The chat header opens the profile. Choose from 13 character shapes and 12 colors or upload a local JPEG or PNG. The role label appears in the roster. Standing instructions accompany the bot’s tasks. |
| Choose who runs a task | Select a ready model in the conversation picker. A bot starts with the selection active at creation. A local target processes its model requests on the Mac. Configured hosted targets send the request to the chosen provider. Provider subscription CLI routes use their own tools. |
| Work in an open Mac app | **Connect apps → Choose app…** selects the Mac application for that bot. Open it, request an inspection and review the approval. On a writable native-tool turn, the bot can inspect an accessible window, press a named control or fill an eligible field. Each operation has its own approval. Look at the real app for the outcome. |
| Review files and artifacts | **Conversation details → Library** lists attachments and paths from the bot’s work. Search by filename, filter **All**, **Media** or **Files**, order by name or recency, or show starred items. Opening a path uses the project file view. Hosted pages with public or team sharing are outside this Library. |
| Repeat a task | **Conversation details → Activity → Teach a task** saves a procedure you type. **New routine** schedules a prompt in this bot’s conversation with the bot’s current model or a specified target. The Mac must be awake with the desktop app or headless service running to dispatch work. The bot routine editor supports schedules. Service-event subscriptions are outside that editor. |
| Hand another bot work | A bot using ShadowCode’s native tools can send a short message to a bot in the same project. The recipient sees it on its next turn. Both can work with the same project files. Each has its own conversation history. |
| Speak to a bot | **Voice chat → Talk → Finish and send** transcribes a turn using the configured voice input. **Speak new replies** uses an available local system voice. Input setup and system voice availability determine which controls work. |
| Reuse a role | **Activity → Duplicate profile** opens a local draft using the bot’s profile, including its selected Mac apps. **Share → Copy template** exports identity, avatar, role and standing instructions as text. **Import template** opens a draft for review. Imported templates start with fresh connections and history. Routines are managed separately. |

## How the Mac workflow differs from Grok Bot

Grok’s desktop guide shows a live preview with a separate screen per bot on one shared cloud computer. ShadowCode uses the windows already open on the Mac. **Activity → This computer** opens project files. There is no embedded live desktop preview or separate screen for each bot. [Grok computer guide](https://docs.grok.com/grok-bot/computer-and-apps)

Grok provides a group conversation with named participants and visible replies. ShadowCode’s peer handoff does not start a second bot automatically or create a shared transcript. Voice on the Mac is also turn-based. [Grok collaboration guide](https://docs.grok.com/grok-bot/chat-and-collaboration)

Grok can record a demonstration to build a skill, offer service-event triggers, and publish a bot configuration through a template link. The local equivalents here are a written procedure, a scheduled prompt, and a template you copy. ShadowCode’s **Skills** button opens its existing skills catalog. **Connect apps** is a Mac application picker for the active bot. Configured MCP integrations remain available through ShadowCode’s settings. [Grok skills and routines](https://docs.grok.com/grok-bot/skills-routines-and-automations) · [Grok profiles and templates](https://docs.grok.com/grok-bot/bots)

The supplied REA repository describes an application-analysis toolkit. Grok’s product documentation supplied the external comparison. The ShadowCode controls above were traced through the Mac bot workspace, profile editor, voice and template code and native service. See the qualification report for the installed workflows that were exercised. [REA](https://github.com/morluto/rea) · [Installed-app qualification](coverage.md) · [Native persistence and peer tests](../../../native/core/tests/bots.rs) · [Interface integration tests](../../../ui/src/App.navigation.test.tsx)
