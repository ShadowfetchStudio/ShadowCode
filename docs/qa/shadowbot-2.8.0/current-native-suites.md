# Mac native test matrix

The exact baseline was PR 24 at `a58628b`. The tested application source matches `d4e36c1`. The final test tree includes the updated custom-endpoint, remote-access, remote-security and engine-handoff fixtures. Its joint native source-and-test SHA-256 was `3be1ee00bb7e3f3979ade870b622a1d0630552af869fb5b6c57d46a2bbc62e1d` before and after the run. The candidate contains the integrated project room, bot knowledge, procedures and permission changes. Each row is one Rust test executable on the Apple M6 Mac mini (macOS 27.2.1, 24 GB). Counts read **passed / failed / ignored**. Test executables with zero Mac cases are marked explicitly. The grouped failure counts include only each parent executable’s final summary. Some tests start a nested copy of the test runner. Its diagnostic output is retained in the raw log and excluded from these totals.

Baseline ran 95 executables in 587.97 seconds, including compilation, with **1211 / 333 / 20**. Candidate ran 96 in 232.88 seconds with **1229 / 333 / 20**. Both used a locked offline dependency set, `-j 4` / `-j 2` compilation (candidate / baseline), and four threads per test process. Cargo returned 101 and 101, respectively.

Comparing exact case names gives 0 new failures and 0 cleared failures. The suite is **red** on this host. See the [native report](current-native.md) for environment diagnostics and targeted checks.

| Native test target | Baseline | Candidate | Candidate result |
| --- | ---: | ---: | --- |
| [acp_server](../../../native/core/tests/acp_server.rs) | 0 / 2 / 0 | 0 / 2 / 0 | Failures recorded |
| [agent_quality](../../../native/core/tests/agent_quality.rs) | 0 / 4 / 0 | 0 / 4 / 0 | Failures recorded |
| [antigravity_acp](../../../native/core/tests/antigravity_acp.rs) | 1 / 0 / 1 | 1 / 0 / 1 | Pass with optional cases ignored |
| [api_contract](../../../native/core/tests/api_contract.rs) | 2 / 0 / 0 | 2 / 0 / 0 | Pass |
| [approvals_always](../../../native/core/tests/approvals_always.rs) | 5 / 0 / 0 | 5 / 0 / 0 | Pass |
| [approvals_checkpoints](../../../native/core/tests/approvals_checkpoints.rs) | 5 / 0 / 0 | 5 / 0 / 0 | Pass |
| [automations](../../../native/core/tests/automations.rs) | 1 / 8 / 0 | 1 / 8 / 0 | Failures recorded |
| [autonomy_021](../../../native/core/tests/autonomy_021.rs) | 16 / 0 / 0 | 16 / 0 / 0 | Pass |
| [background_processes](../../../native/core/tests/background_processes.rs) | 11 / 1 / 0 | 11 / 1 / 0 | Failures recorded |
| [background_tools](../../../native/core/tests/background_tools.rs) | 4 / 1 / 0 | 4 / 1 / 0 | Failures recorded |
| [bot_room_load](../../../native/core/tests/bot_room_load.rs) | New suite | 1 / 0 / 0 | Pass |
| [bots](../../../native/core/tests/bots.rs) | 3 / 0 / 0 | 9 / 0 / 0 | Pass |
| [ci_action](../../../native/core/tests/ci_action.rs) | 6 / 0 / 0 | 6 / 0 / 0 | Pass |
| [claude_permissions](../../../native/core/tests/claude_permissions.rs) | 7 / 0 / 0 | 7 / 0 / 0 | Pass |
| [cli_agent](../../../native/core/tests/cli_agent.rs) | 20 / 0 / 0 | 20 / 0 / 0 | Pass |
| [cli_docs](../../../native/core/tests/cli_docs.rs) | 2 / 0 / 0 | 2 / 0 / 0 | Pass |
| [code_intel](../../../native/core/tests/code_intel.rs) | 10 / 0 / 2 | 10 / 0 / 2 | Pass with optional cases ignored |
| [compare](../../../native/core/tests/compare.rs) | 0 / 15 / 0 | 0 / 15 / 0 | Failures recorded |
| [composer_review](../../../native/core/tests/composer_review.rs) | 2 / 5 / 0 | 2 / 5 / 0 | Failures recorded |
| [config_concurrency](../../../native/core/tests/config_concurrency.rs) | 6 / 0 / 0 | 6 / 0 / 0 | Pass |
| [config_keys](../../../native/core/tests/config_keys.rs) | 9 / 0 / 0 | 9 / 0 / 0 | Pass |
| [control](../../../native/core/tests/control.rs) | 0 / 14 / 0 | 0 / 14 / 0 | Failures recorded |
| [control_owned](../../../native/core/tests/control_owned.rs) | 1 / 5 / 0 | 1 / 5 / 0 | Failures recorded |
| [custom_endpoints](../../../native/core/tests/custom_endpoints.rs) | 1 / 1 / 0 | 2 / 1 / 0 | Failures recorded |
| [data_care](../../../native/core/tests/data_care.rs) | 15 / 2 / 0 | 15 / 2 / 0 | Failures recorded |
| [ecosystem](../../../native/core/tests/ecosystem.rs) | 8 / 0 / 0 | 8 / 0 / 0 | Pass |
| [engine_failures](../../../native/core/tests/engine_failures.rs) | 0 / 3 / 0 | 0 / 3 / 0 | Failures recorded |
| [engine_tasks](../../../native/core/tests/engine_tasks.rs) | 3 / 57 / 0 | 3 / 57 / 0 | Failures recorded |
| [feed](../../../native/core/tests/feed.rs) | 3 / 0 / 0 | 3 / 0 / 0 | Pass |
| [flagship_complete](../../../native/core/tests/flagship_complete.rs) | 7 / 0 / 1 | 7 / 0 / 1 | Pass with optional cases ignored |
| [flagship_hardening](../../../native/core/tests/flagship_hardening.rs) | 9 / 0 / 0 | 9 / 0 / 0 | Pass |
| [forge](../../../native/core/tests/forge.rs) | 3 / 2 / 0 | 3 / 2 / 0 | Failures recorded |
| [foundations](../../../native/core/tests/foundations.rs) | 22 / 0 / 0 | 22 / 0 / 0 | Pass |
| [full_undo](../../../native/core/tests/full_undo.rs) | 12 / 0 / 0 | 12 / 0 / 0 | Pass |
| [goals](../../../native/core/tests/goals.rs) | 2 / 6 / 0 | 2 / 6 / 0 | Failures recorded |
| [hooks](../../../native/core/tests/hooks.rs) | 7 / 6 / 0 | 7 / 6 / 0 | Failures recorded |
| [issues](../../../native/core/tests/issues.rs) | 3 / 0 / 0 | 3 / 0 / 0 | Pass |
| [live_steering](../../../native/core/tests/live_steering.rs) | 0 / 8 / 0 | 0 / 8 / 0 | Failures recorded |
| [local_engine](../../../native/core/tests/local_engine.rs) | 10 / 23 / 3 | 10 / 23 / 3 | Failures recorded |
| [mcp_application](../../../native/core/tests/mcp_application.rs) | 9 / 3 / 0 | 9 / 3 / 0 | Failures recorded |
| [mcp_http](../../../native/core/tests/mcp_http.rs) | 0 / 6 / 0 | 0 / 6 / 0 | Failures recorded |
| [mcp_http_server](../../../native/core/tests/mcp_http_server.rs) | 1 / 4 / 0 | 1 / 4 / 0 | Failures recorded |
| [mcp_native_server](../../../native/core/tests/mcp_native_server.rs) | 0 / 9 / 0 | 0 / 9 / 0 | Failures recorded |
| [mcp_stdio](../../../native/core/tests/mcp_stdio.rs) | 10 / 0 / 0 | 10 / 0 / 0 | Pass |
| [memory](../../../native/core/tests/memory.rs) | 4 / 1 / 0 | 4 / 1 / 0 | Failures recorded |
| [model_quality](../../../native/core/tests/model_quality.rs) | 2 / 11 / 0 | 2 / 11 / 0 | Failures recorded |
| [model_routing](../../../native/core/tests/model_routing.rs) | 5 / 5 / 0 | 5 / 5 / 0 | Failures recorded |
| [model_streams](../../../native/core/tests/model_streams.rs) | 16 / 8 / 2 | 16 / 8 / 2 | Failures recorded |
| [native_tools](../../../native/core/tests/native_tools.rs) | 22 / 0 / 0 | 22 / 0 / 0 | Pass |
| [openrouter](../../../native/core/tests/openrouter.rs) | 0 / 1 / 0 | 0 / 1 / 0 | Failures recorded |
| [permission_modes](../../../native/core/tests/permission_modes.rs) | 10 / 3 / 0 | 10 / 3 / 0 | Failures recorded |
| [picker_responsiveness](../../../native/core/tests/picker_responsiveness.rs) | 8 / 1 / 0 | 8 / 1 / 0 | Failures recorded |
| [plugins](../../../native/core/tests/plugins.rs) | 6 / 1 / 0 | 6 / 1 / 0 | Failures recorded |
| [preview](../../../native/core/tests/preview.rs) | 0 / 3 / 0 | 0 / 3 / 0 | Failures recorded |
| [process_stress](../../../native/core/tests/process_stress.rs) | 6 / 0 / 0 | 6 / 0 / 0 | Pass |
| [project_inspection](../../../native/core/tests/project_inspection.rs) | 9 / 1 / 0 | 9 / 1 / 0 | Failures recorded |
| [qualification_git](../../../native/core/tests/qualification_git.rs) | 3 / 0 / 0 | 3 / 0 / 0 | Pass |
| [qualification_real](../../../native/core/tests/qualification_real.rs) | 1 / 4 / 0 | 1 / 4 / 0 | Failures recorded |
| [remote_access](../../../native/core/tests/remote_access.rs) | 0 / 14 / 0 | 0 / 14 / 0 | Failures recorded |
| [remote_security_regressions](../../../native/core/tests/remote_security_regressions.rs) | 0 / 3 / 0 | 0 / 3 / 0 | Failures recorded |
| [request_overhead](../../../native/core/tests/request_overhead.rs) | 0 / 1 / 0 | 0 / 1 / 0 | Failures recorded |
| [roles](../../../native/core/tests/roles.rs) | 0 / 9 / 0 | 0 / 9 / 0 | Failures recorded |
| [rulebook](../../../native/core/tests/rulebook.rs) | 8 / 2 / 0 | 8 / 2 / 0 | Failures recorded |
| [sandbox_isolation](../../../native/core/tests/sandbox_isolation.rs) | 2 / 2 / 0 | 2 / 2 / 0 | Failures recorded |
| [scheduled_resume](../../../native/core/tests/scheduled_resume.rs) | 1 / 2 / 0 | 1 / 2 / 0 | Failures recorded |
| [second_opinions](../../../native/core/tests/second_opinions.rs) | 3 / 4 / 1 | 3 / 4 / 1 | Failures recorded |
| [service_commands](../../../native/core/tests/service_commands.rs) | 19 / 3 / 0 | 21 / 3 / 0 | Failures recorded |
| [session_titles](../../../native/core/tests/session_titles.rs) | 1 / 0 / 0 | 1 / 0 / 0 | Pass |
| [Desktop unit tests](../../../src-tauri/src/main.rs) | 23 / 0 / 0 | 26 / 0 / 0 | Pass |
| [Core unit tests](../../../native/core/src/lib.rs) | 666 / 34 / 8 | 670 / 34 / 8 | Failures recorded |
| [spending](../../../native/core/tests/spending.rs) | 0 / 6 / 0 | 0 / 6 / 0 | Failures recorded |
| [sqlite](../../../native/core/tests/sqlite.rs) | 6 / 0 / 0 | 6 / 0 / 0 | Pass |
| [subagents](../../../native/core/tests/subagents.rs) | 2 / 10 / 0 | 2 / 10 / 0 | Failures recorded |
| [supply_chain](../../../native/core/tests/supply_chain.rs) | 0 / 1 / 0 | 0 / 1 / 0 | Failures recorded |
| [terminals](../../../native/core/tests/terminals.rs) | 3 / 0 / 0 | 3 / 0 / 0 | Pass |
| [tester_route_budget](../../../native/core/tests/tester_route_budget.rs) | 4 / 1 / 0 | 4 / 1 / 0 | Failures recorded |
| [updates](../../../native/core/tests/updates.rs) | 0 / 1 / 0 | 0 / 1 / 0 | Failures recorded |
| [upgrade_fixtures](../../../native/core/tests/upgrade_fixtures.rs) | 3 / 0 / 0 | 4 / 0 / 0 | Pass |
| [vendor_accounts](../../../native/core/tests/vendor_accounts.rs) | 15 / 0 / 0 | 15 / 0 / 0 | Pass |
| [vendor_acp_catalog](../../../native/core/tests/vendor_acp_catalog.rs) | 8 / 0 / 0 | 8 / 0 / 0 | Pass |
| [vendor_approval_stream](../../../native/core/tests/vendor_approval_stream.rs) | 18 / 0 / 0 | 18 / 0 / 0 | Pass |
| [vendor_auth](../../../native/core/tests/vendor_auth.rs) | 4 / 0 / 0 | 4 / 0 / 0 | Pass |
| [vendor_codex_scope](../../../native/core/tests/vendor_codex_scope.rs) | 11 / 0 / 0 | 11 / 0 / 0 | Pass |
| [vendor_golden](../../../native/core/tests/vendor_golden.rs) | 12 / 0 / 0 | 12 / 0 / 0 | Pass |
| [vendor_handoff](../../../native/core/tests/vendor_handoff.rs) | 4 / 0 / 0 | 4 / 0 / 0 | Pass |
| [vendor_login_lifecycle](../../../native/core/tests/vendor_login_lifecycle.rs) | 13 / 0 / 0 | 13 / 0 / 0 | Pass |
| [vendor_rewind_user_edits](../../../native/core/tests/vendor_rewind_user_edits.rs) | 2 / 0 / 0 | 2 / 0 / 0 | Pass |
| [vendor_transport](../../../native/core/tests/vendor_transport.rs) | 14 / 0 / 0 | 14 / 0 / 0 | Pass |
| [vendor_usage](../../../native/core/tests/vendor_usage.rs) | 5 / 0 / 0 | 5 / 0 / 0 | Pass |
| [verification_refresh](../../../native/core/tests/verification_refresh.rs) | 1 / 0 / 0 | 1 / 0 / 0 | Pass |
| [voice](../../../native/core/tests/voice.rs) | 5 / 1 / 0 | 5 / 1 / 0 | Failures recorded |
| [web](../../../native/core/tests/web.rs) | 7 / 7 / 2 | 7 / 7 / 2 | Failures recorded |
| [windows_sandbox](../../../native/core/tests/windows_sandbox.rs) | 0 / 0 / 0 | 0 / 0 / 0 | No Mac cases |
| [workflows](../../../native/core/tests/workflows.rs) | 5 / 3 / 0 | 5 / 3 / 0 | Failures recorded |
| [worktree_tasks](../../../native/core/tests/worktree_tasks.rs) | 0 / 5 / 0 | 0 / 5 / 0 | Failures recorded |
| [worktrees](../../../native/core/tests/worktrees.rs) | 18 / 0 / 0 | 18 / 0 / 0 | Pass |

## Reproduce

```sh
cargo test --workspace --offline --locked --tests --no-fail-fast -j 4 -- --test-threads=4
```

The desktop crate expects `npm --prefix ui run build` first. On a fresh checkout omit `--offline` while fetching the locked dependencies. The baseline’s raw Cargo output has SHA-256 `50c92b5d0811c7345b650ec5ac50cae48019ba01a3b491fd0479bc4f794effe3`, and the candidate’s has SHA-256 `3da69a36374ba3f49f743615363de643fd409cb912260d4b3a87556b7a3fe706`. Raw logs are retained locally because they contain paths from this machine.
