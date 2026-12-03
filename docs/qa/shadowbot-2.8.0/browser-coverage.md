# Browser and accessibility qualification

The Chromium suite uses the built interface with a simulated backend. The installed Mac and real-model tests are recorded in the [candidate qualification](coverage.md).

## What the browser run found

The first GitHub run completed 173 of 175 tests successfully. The failures appeared when switching from light to dark during scheduled resume and model comparison. The new 140 ms transition briefly blended control text and fill through intermediate grays. Axe measured 1.73:1 and 1.91:1 on the permission and model chips, 3.58:1 on secondary comparison buttons and 2.85:1 on the danger button. The requirement for these 12 px labels is 4.5:1. Both scenarios passed their functional assertions before the contrast check. [Original hosted job](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/46772238463/job/143088468607)

The repair switches text and fill together and preserves border and shadow transitions. The design's endpoint colors are unchanged. Calculated contrast for the model, secondary and danger labels on their normal button fill is 13.94:1, 6.62:1 and 5.29:1 in light mode and 14.00:1, 9.29:1 and 6.91:1 in dark mode. A new browser regression observes the model and permission controls' running CSS transitions immediately after switching themes. The full suite also retains its axe scans. [Control styles](../../../ui/src/flagship.css) · [Browser regression](../../../ui/e2e/flagship.spec.ts)

The corrected hosted run passed all 985 component tests and all 176 Chromium end-to-end cases, including both theme-transition regressions. The browser uses a simulated backend. The installed Mac checks exercise the packaged native service. [Hosted test job](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/46774786247/job/143097326762)


## Local checks

The normal `npm run test:e2e` command passed the production-bundle check and built the test interface. The local shell denied the Vite preview listener at `127.0.0.1:4178` before a browser test could run. The installed Chromium and WebKit revisions matched the Playwright lockfile. In separate headless launch probes Chromium reported a denied Mach port registration, and WebKit aborted during AppKit registration. The full Chromium job uses GitHub's Ubuntu runner. Windows separately runs the editor and Markdown worker browser cases. [Ubuntu workflow](../../../.github/workflows/ci.yml) · [Windows workflow](../../../.github/workflows/windows.yml)

A focused local run passed 13 existing DOM checks covering the Mac app chooser, focus recovery after dialogs, Library loading and retry, navigation and conversation announcements. An additional local DOM exercise checked accessible names on 84 displayed buttons and form controls across the active bot chat, Activity, Teach, Library, Duplicate and Share. It also verified that Teach preserved prior instructions, the selected file star reported its pressed state, Duplicate retained the character color, and the shared template excluded connected apps. These checks use simulated data and the DOM accessibility-name algorithm. Physical screen-reader speech, pointer geometry and rendered color contrast require separate measurements. [Navigation tests](../../../ui/src/App.navigation.test.tsx) · [Focus tests](../../../ui/src/components/Dialog.focus.test.tsx) · [Transcript semantics](../../../ui/src/components/shell/ChatView.a11y.test.tsx)
