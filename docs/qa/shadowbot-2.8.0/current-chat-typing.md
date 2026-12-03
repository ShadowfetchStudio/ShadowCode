# Typing with completed tasks in the transcript

The default React `memo` boundary around `TranscriptRows` avoids visiting unchanged messages every time the controlled composer updates. In a 100-task chat, typing a 23-character string previously caused 23 history renders and 1,725 per-task opinion renders. The same input now causes zero of either. The composer commits every character.

| Completed tasks | History boundary | Key p50 / p95, ms | 23-character string p50 / p95, ms |
| ---: | --- | ---: | ---: |
| 3 | Before | 0.099 / 0.187 | 2.452 / 3.293 |
| 3 | After | 0.089 / 0.172 | 2.341 / 2.850 |
| 100 | Before | 0.169 / 0.331 | 4.316 / 5.396 |
| 100 | After | 0.099 / 0.181 | 2.450 / 3.024 |

The Apple M6 Mac mini ran Node 24.22.1 and a production React bundle in Happy DOM. An isolated checkout of `2c79c02` mounted the actual ChatView, Composer, TranscriptRows and opinion components with stable history props. Each completed task contributed a user prompt and a verified command summary. The two arms differed only in wrapping the history component in React's default shallow `memo`. A textarea input sequence dispatched keydown, beforeinput, input and keyup separately for each character of `UI-03 keyboard probe 25`. The fixture checked the controlled React state after each character. Each arm used three fresh processes, each with three warm-up strings and ten measured strings. The table pools 690 keys and 30 strings for each configuration. These times cover the component event and update path in Happy DOM. They exclude browser transport, native event delivery, layout and screen presentation.

After typing, each trial checked a newly appended history event, an edit control becoming disabled, a changed copy callback receiving the clicked message, an approval appearing and delivering its Allow decision, and an updated opinion context reaching its consumers. The permanent regression test first reproduced six redundant reads on a draft-only update. The updated component passed that test and the related transcript, opinion, approval and accessible-chat suites (21 cases in 0.582 seconds). The TypeScript check passed. [Regression tests](../../../ui/src/components/shell/TranscriptRows.test.tsx)

The original hosted ARM64 run completed all 100 command tasks and reached its two-second keyboard gate after validating SQLite and task identity. That gate covers a complete WebDriver field replacement including focus, clearing, typing and value verification. Its console did not separate those phases. The component benchmark above measures one source of redundant application work. The native result remains a separate release check. [ARM64 run](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/46999735582/job/143888723115)
