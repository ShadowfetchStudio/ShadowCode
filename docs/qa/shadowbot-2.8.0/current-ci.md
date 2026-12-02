# Hosted qualification for the ShadowBot release candidate

The [application commit](https://github.com/ShadowfetchStudio/ShadowCode/commit/dbb4a116321ba795a5e344008555ac89708de50c) belongs to [pull request 24](https://github.com/ShadowfetchStudio/ShadowCode/pull/24). GitHub lists six pull-request workflows against this SHA. The Mac and Windows release jobs on a pull request rehearse packaging. Publishing a tag and its downloadable release is a separate workflow.

| Workflow | State at first observation | Evidence |
| --- | --- | --- |
| [macOS release](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/46990296667) | Pending | Waiting for a runner or concurrency slot |
| [Windows release](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/46990296802) | Pending | Waiting for a runner or concurrency slot |
| [Native desktop](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/46990296697) | Running | [verify (aarch64)](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/46990296697/job/143855161442), [verify (x86_64)](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/46990296697/job/143855162019) |
| [Checks](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/46990296693) | Running | [ui](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/46990296693/job/143855161473), [packaging-scripts](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/46990296693/job/143855161825), [packaging-changes](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/46990296693/job/143855161927), [flatpak](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/46990296693/job/143855320594), [packaging dry run (x86_64)](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/46990296693/job/143855320603), [packaging dry run (aarch64)](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/46990296693/job/143855320661) |
| [macOS](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/46990296722) | Running | [build](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/46990296722/job/143855366902) |
| [Windows](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/46990296776) | Running | [busybox](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/46990296776/job/143855391777) |

Runs from earlier source revisions are excluded from this table. The [native Linux release workflow](../../../.github/workflows/release.yml) and [Flatpak release workflow](../../../.github/workflows/release-flatpak.yml) publish separately. The Checks workflow includes the PR's Flatpak verification and packaging dry runs.
