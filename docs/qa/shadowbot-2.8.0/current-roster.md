# Bot roster and profile verification

December 2, 2026 · macOS 27.2.1 arm64 · baseline `a58628b`.

## Using the workspace

- Open **Bots → New bot**. Set the name, job title and standing instructions. Upload a local JPEG or PNG, or choose a character shape and color. The first bot becomes the main bot for this project.
- After choosing a photo, use **Zoom**, **Horizontal position** and **Vertical position** to frame its square preview. Use the arrow keys on any slider. **Reset crop** recenters it. **Discard crop** returns to the prior avatar. Saving stores only the 160-pixel JPEG thumbnail. Select **Adjust framing** to work from an existing thumbnail, or select the original file again to recover areas outside that thumbnail.
- Use **Find a bot** to search names, job titles and sections, including hidden bots. Separate words can match different fields. Down Arrow moves from search into the results. Up Arrow returns from the first result to search. Enter opens a sole match. Escape closes the finder.
- **More bots** extends long rosters. Opening a search result also keeps the current bot visible on the sidebar. At narrow widths the search, create and hidden-roster buttons keep their icons and accessible names.
- Select the chat header to edit a profile. **Roster and connections** controls sections, pins, the main bot and visibility. Hiding a main bot clears its main status. Making a hidden bot the main bot restores it to the visible roster.
- If someone edits the same profile in another view, saving shows the conflict and preserves the current draft. Copy any changes you want to keep before selecting **Discard edits and reload profile**. That action fetches the latest saved profile.

## Workflow coverage

| Workflow | Baseline observation | Candidate evidence |
| --- | --- | --- |
| Create and assign a role | Creating a bot placed its role behind a folded disclosure. | Identity, job title and instructions are editable together. The create form enforces the store's 8,000-byte instruction limit. A Unicode boundary test accepts exactly 8,000 bytes and rejects 8,001. |
| Custom avatar framing | Uploads always used a center crop. | Native range inputs support 100–400% zoom and two-axis positioning. Canvas coordinate tests verify corner crops from one decode, failed uploads and stale completions preserve drafts, and the crop test checks keyboard-accessible fields, reset and discard. |
| Main bot visibility | In an isolated baseline component, selecting Hide on a main bot submitted both flags as true. The native store always cleared Hide when Main was true. | The identity regression checks both directions of the toggle and first-bot state. The sidebar follows the canonical visibility returned by the native store. |
| Find or reuse a bot | The roster rendered every visible row. Identifying a teammate in another section required scanning. The hidden-roster control lost all visual content under the compact layout. | Finder tests search across pages, open a hidden bot by role and section, exercise Arrow keys, handle empty results and respect session locks. The compact hidden-roster control has a distinct icon. |
| Select a bot during startup | A transient lock at the time the bot list arrived skipped the automatic switch. The last-bot preference was written before activation. | A delayed-selection regression checks one activation after unlock. Persistence follows the active session. A keyboard create request also waits for the roster before determining first-bot status. |
| Concurrent profile editing | A stale profile form submitted the full profile without checking its initial revision. | The store compares the expected saved fields inside the write transaction. The UI test simulates a stale response and verifies draft retention, explicit reload and a save with the refreshed original fields. |
| Grow the roster | A 1,000-bot fixture mounted 1,000 row controls on initial open. | The initial page contains 40 rows and can include the active bot beyond that page. A 120-bot test opens every page, retaining the selected bot and reaching all rows. |

## Rendering measurement

Vitest ran the actual React workspace component with Happy DOM on the connected Mac, mounting a new instance for every observation. A fixture returned 1,000 consistent bot profiles across eight equal sections, with the first bot active, default shape avatars and no chat transcript. Each observation timed the mount until the first roster row was committed. Baseline and candidate ran in a single process in A/B/B/A order, repeated three times. Both read the full fixture list. The acceptance criterion was 40 initial rows, plus at most one current row outside the page, with every bot remaining reachable.

| Build | Raw observations in milliseconds | Median | Initial rows |
| --- | --- | ---: | ---: |
| Baseline | 234, 132, 129, 179, 119, 114 | 130.5 | 1,000 |
| Candidate | 17, 19, 12, 19, 7, 7 | 14.5 | 40 |

This measured React mounting, grouping and DOM updates. Native rendering, model latency, network and database access require separate measurements.

Run the affected interaction tests from `ui/`:

```sh
node_modules/.bin/vitest run src/components/BotFinder.test.tsx \
  src/components/BotProfileDialog.identity.test.tsx \
  src/components/BotProfileDialog.photo.test.tsx \
  src/components/BotProfileDialog.delete.test.tsx \
  src/components/BotsWorkspace.roster.test.tsx src/App.navigation.test.tsx
```

The integrated run passed 23 tests across six files in 2.74 seconds. The navigation tests exercise the React app with a fixture backend. Native package and screenshot results are tracked in the [current cycle](current-cycle.md).

## Safari contrast verification

Safari rendered the seeded candidate in both appearances. The Finder and identity placeholders originally measured 4.33 to 1 in light mode. The shared placeholder rule applied 85% opacity to the muted text color. Setting its opacity to 100% raised both to 6.11 to 1. In dark mode the ratio increased from 6.00 to 7.82. The rebuilt renderer produced the following ratios from computed foregrounds and backgrounds. Measurements included placeholder opacity and used the lower contrast gradient endpoint where applicable.

| State | Light | Dark |
| --- | ---: | ---: |
| Finder, identity and room filter placeholders | 6.11 | 7.82 |
| Composer placeholder | 5.59 | 7.11 |
| Selected roster role | 5.06 | 6.28 |
| Other roster roles, lowest gradient contrast | 5.31 | 8.16 |
| Chat header role, Finder count and room recipients | 6.11 | 7.82 |
| Identity name label and room note | 15.60 | 15.51 |
| Enabled Create label | 6.56 | 6.56 |
| Room follow-up text and Finder focus outline | 6.74 | 8.75 |

Visible ordinary text met 4.5 to 1 across 14 roster, 11 Finder, 11 identity and 20 room elements per appearance. The Finder focus indicator exceeded 3 to 1 against its surrounding surface. This sample covers the shown controls in the standard themes. Thirteen existing appearance regressions passed in 0.53 seconds. The compact browser suite also checks the composited Finder placeholder against its field in both themes. [WCAG text contrast](https://www.w3.org/WAI/WCAG22/Understanding/contrast-minimum.html) · [WCAG non-text contrast](https://www.w3.org/WAI/WCAG22/Understanding/non-text-contrast.html)
