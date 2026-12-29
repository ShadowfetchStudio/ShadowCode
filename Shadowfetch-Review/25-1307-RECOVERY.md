# ShadowCode 3.0.2 · Mac 1307 recovery verification

28 December 2026 · Apple silicon · macOS 15 and later

**GitHub recovery verified. Public release verification incomplete.** The [source revision](https://github.com/ShadowfetchStudio/ShadowCode/tree/145e62d3538849cbc5bae9fe12ab7b7bc9dc72e8) is the head of [PR 3](https://github.com/ShadowfetchStudio/ShadowCode/pull/3) at this check. The commit recorded in the notarized app is `145e62d3538849cbc5bae9fe12ab7b7bc9dc72e8`. This evidence branch is separate so it does not change the commit count of the tested source.

## Recover after replacing the computer

1. Sign in with repository release access. In [Releases](https://github.com/ShadowfetchStudio/ShadowCode/releases), open the recovery draft for **3.0.2 (1307)**. The earlier 1306 recovery set remains intact. [1249](https://github.com/ShadowfetchStudio/ShadowCode/releases/tag/v3.0.2-1249) remains the public build.
2. Save the application ZIP and the checksum beside it. Run `shasum -a 256 -c ShadowCode-3.0.2-1307.zip.sha256` in the download directory and require OK. Unzip and drag ShadowCode to Applications. Back up the entire library separately before replacing an installation.
3. For development, download the Git bundle and its checksum. Restore the complete history with the commands below. The bundle contains the tested branch and its ancestors. It excludes unrelated branches, untracked files, local settings, private credentials, agent accounts, projects, personal rooms and model downloads.

```sh
shasum -a 256 -c ShadowCode-3.0.2-1307-source.bundle.sha256 &&
git clone -b review/board97-sc ShadowCode-3.0.2-1307-source.bundle ShadowCode &&
git -C ShadowCode fsck --strict --full &&
git -C ShadowCode rev-parse HEAD
```

| Recovery asset | Bytes | SHA-256 |
|---|---:|---|
| ShadowCode-3.0.2-1307.zip | 14,511,979 | `709d77052e348b3caa887de09eeac7e3aee7b205155a26e51e5e0ba883c09135` |
| ShadowCode-3.0.2-1307-source.bundle | 21,931,762 | `48953b4f8262fbfebe0f39ad4c4ea6c21fab7db4ce4729c3c6c297fcec30df05` |

## Evidence

- [All ten checks](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/52412065774) passed on the specified head. [Engine](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/52412065774/job/162126314535) verified 896 discovered, 866 executed and 30 skipped. Separate queue and export runs each executed one test. [Standard](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/52412065774/job/162126314827) and [shipped-style](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/52412065774/job/162126314832) app suites each verified 388 discovered, 382 executed and six skipped. [Assembly and startup](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/52412065774/job/162126314953) verified the bundle and opened a new library. These results include a single hosted pass. The remaining six checks covered UI, packaging scripts, change detection, two Linux packaging dry runs and Flatpak.
- The [targeted regression report](16-REGRESSION-REPORT.md) records failures followed by 60 passing methods per control style, including the recipient, draft and keyboard changes. See the [twenty-category comparison](24-EVOLUTION-V2.md) for measurement scope. No new performance score follows from packaging timings.
- The local distribution build took 94 s using the Release build cache and a clean rebuild of the pinned runtime. The app, watchdog and local runtime had matching receipt hashes, timestamps, Developer ID signatures and hardened runtime. The signed-in Xcode account completed the upload and notarized export in 58 s. The extracted ZIP passed the ticket, Gatekeeper, signatures, resource and three executable UUID checks. All 19 third-party license texts, LICENSE, NOTICE and notices matched source inputs. The application archive excluded review files and private distribution records.
- Downloading and checking all four assets took 11 s. An independent check compared the bytes to the originals. Strict Git verification in a new repository with only local file transport recovered the entire 1,307-commit ancestry. All 1,805 tracked files matched, including Git executable modes. Local checkout permissions for group and other users varied with umask. No missing submodules or LFS placeholders.
- The independent installer check placed 1307 in a clean temporary directory, then exchanged downloaded builds 1249 → 1307 → 1249 → 1307. Both copies retained their expected bytes, permissions and signatures after each exchange. The promotion utility passed its separate 1,000-swap check.
- A second build from the downloaded Git bundle used an empty build directory, isolated home, developer tools already on the Mac and a new checkout of llama.cpp at `9a576d6078994d9aa1af51e33daaa3bba677a5b2`. CMake reported missing ccache, OpenMP and web assets. The package intentionally disables the runtime web UI. The Release test app built, installed and opened a fresh library in 163 s including dependency retrieval and the five-second launch observation. The production app was never launched.

## Remaining gates

No separate authorized Mac was linked for the distribution procedure. Repeat checksum, distribution and ticket checks there, then verify first launch, existing library upgrade and recovery with backed-up data. Confirm live assistive technology, the required independent workflow and repetition checks, endurance and board reassessment. Do not transfer scores to this revision or treat archived package exchange as library migration. No public tag or merge was made.
