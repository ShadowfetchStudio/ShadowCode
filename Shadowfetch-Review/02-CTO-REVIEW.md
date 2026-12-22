# Reviewer 01 · Chief Technology Officer · ShadowCode for Mac

Reviewer: Victoria Sterling. Round 1, independent, read-only. Baseline 92eb5ffc.

## 1. Executive summary

The application architecture is sound. It has one coordinator, one database writer, additive migrations and a UI layer kept apart from the core. I would fund that base for five years. Agent and model downloads are pinned by checksum.

The path from source to shipped app is weaker:

- The app is built with the macOS 27 SDK but stamped as built with 15.0. macOS therefore gives it older appearance rules, by accident.
- The documented source build depends on a folder that exists only on the owner's drive.
- A cached model-server binary is packaged without proof of how it was built.
- Two required license texts are missing from the bundle.

**Would I stake my reputation on this architecture? On the application design, yes. On the current build and release process, not yet.**

**Score: 77/100. Recommendation: reject until the P2 items are closed.**

## 2. Scoring criteria (locked) and initial score

| # | Criterion | Weight | Score | Reason |
|---|---|---:|---:|---|
| 1 | Architecture, boundaries and technical decisions | 20 | 18 | Clean layering and a single writer. Coordinator and Store are very large |
| 2 | Data formats and migration readiness | 15 | 14 | Eight additive, atomic migrations. Newer schemas are refused. No copy is made before a migration |
| 3 | Dependencies, pins and license obligations | 15 | 11 | Strong pins. Two missing license texts and an unverified helper |
| 4 | Build and release reproducibility | 15 | 10 | Clean-tree checks and receipts exist. The build is tied to one drive, and receipts omit the toolchain |
| 5 | Platform and toolchain compatibility | 15 | 10 | Deployment targets are right and strict Swift 6 is used. The linked SDK is accidental and unchecked |
| 6 | Maintainability and five-year sustainability | 10 | 8 | About 16,500 lines of tests, warnings as errors. Pinned agents need steady upkeep |
| 7 | Engineering and release documentation | 10 | 6 | Excellent architecture page. The release page describes 2.3.1 |
| | **Total** | **100** | **77** | |

The owner removed checks that need older Macs or a second Mac. Criteria 4 and 5 now cover only what can be built, inspected or traced here. Their weights did not change.

## 3. Areas inspected

Package manifest, layering, SQLite wrapper, Store schema and migrations, coordinator structure, agent pins, packaging scripts, Info.plist, entitlements, CI, README, and the contributor, architecture and release documents. I also read the separate local release tool and its receipts.

## 4. Evidence collected

- Inspected the app that the shared baseline packaged from 92eb5ffc, and notarized build 985 extracted to scratch. I launched neither.
- Built a one-file Swift package with both SwiftPM build systems.
- Ran one AppKit measuring program stamped with SDK 27.0 and then 15.0.
- Ran the real `build-llama.sh` against a disposable clone at the pinned commit, with a substitute binary.
- Ran that script with a volume name that does not exist.
- Compared the shipped `llama-server` in build 985 with the cached binary.
- Read the shared baseline test log. 483 core tests ran with one failure, and 89 app tests passed. The migration and newer-schema tests passed.
- Traced that one failure. The test expects a full folder path in a log line, and the app shortens the path to 300 characters. The review's scratch path makes it about 342. I read this as a test-environment effect and do not count it as a product defect.
- Ran 41 focused Store and startup tests myself. All passed.

## 5. Confirmed deficiencies

| ID | Severity | Category | Location | Defect |
|---|---|---|---|---|
| CTO-C1 | P2 | Platform | `macos/scripts/build-app.sh:32-35` | App is stamped with SDK 15.0, which selects compatibility appearance on newer macOS |
| CTO-C2 | P2 | Build | `macos/scripts/build-app.sh:11`, `build-llama.sh:8`, `install.sh:13`, `README.md:286-300` | Documented build needs a folder on the owner's drive |
| CTO-C3 | P2 | Licensing | `macos/scripts/build-app.sh:61-65`, `macos/THIRD_PARTY_NOTICES.md` | License texts for two compiled-in libraries are missing |
| CTO-C4 | P2 | Supply chain | `macos/scripts/build-llama.sh:16` | Any existing executable is accepted as the pinned model server |
| CTO-C5 | P3 | CI | `.github/workflows/ci.yml:36` | No job compiles Release or assembles the app |
| CTO-C6 | P3 | Documentation | `docs/RELEASING.md:1-3`, `CONTRIBUTING.md` (last line) | Release page names 2.3.1 as current and omits the Mac process |

### CTO-C1 · Accidental linked SDK

- **Evidence.** The app and watchdog report `minos 15.0, sdk 15.0` in both bundles. `llama-server`, built by CMake, reports `sdk 27.2`. A one-file package gives 15.0 with SwiftPM's default build system and 27.0 with `--build-system native`.
- **Reproduce.** Run `vtool -show-build` on the app's executable.
- **Expected.** The stamp is the SDK used to compile, or a recorded choice.
- **Actual.** It equals the deployment target. Nothing in the repository mentions or checks it.
- **Impact.** macOS uses this value to choose appearance rules. The same probe measured a title bar and toolbar of 66 points with 27.0 and 52 with 15.0. A button was 24 and 20 points high, and a switch 54 and 38 points wide. A toolchain change could alter the whole interface with no source change.
- **Root cause.** The default build system in Swift 6.4 stamps the deployment target. I did not trace it further.
- **Smallest complete correction.** Set the linker's platform version explicitly and fail the build when the result differs. `-platform_version macos 15.0 27.0`, passed through `-Xlinker`, produced 27.0 in my test package. If the older appearance is wanted, record and assert 15.0 instead. Moving to 27 needs a fresh visual pass.
- **Regression test.** Assert `minos` and `sdk` on the app and both helpers after assembly.

### CTO-C2 · Build tied to one drive

- **Evidence.** The scripts default to an absolute path on the owner's external volume. README tells the public to run `scripts/build-app.sh` without saying that `SHADOWCODE_BUILD_ROOT` must be set. Only a script comment and TESTING.md mention it.
- **Reproduce.** Leave the variable unset where that volume is absent. I simulated this with an unmounted volume name. The llama.cpp step stopped with `could not create leading directories ... Permission denied`, exit 128. SwiftPM refused such a path for a small package too. I did not run the whole app build this way.
- **Expected and actual.** README commands should produce an app. They stop with a permission error.
- **Impact.** Contributors cannot build an open-source product as documented.
- **Root cause.** A personal default was committed as the general one.
- **Correction.** Default to a per-user cache folder. The owner can keep the current location through the variable.
- **Regression test.** Search the scripts for `/Volumes/`, and run the build with the variable unset.

### CTO-C3 · Missing license texts

- **Evidence.** The packaged `llama-server` contains 259 symbols from nlohmann/json and 2,872 from cpp-httplib. Both are MIT, which requires the notice to travel with copies. No file in the bundle's Licenses folder mentions either. The 2.x script `scripts/build-llama.cpp.sh:170-172` copies both, so the requirement was once met.
- **Reproduce.** Search the helper's symbols and the Licenses folder for both names.
- **Expected and actual.** Every compiled-in component should have its text. Two do not.
- **Impact.** Distribution does not meet the license terms.
- **Root cause.** The Mac packaging script copies only the top-level llama.cpp license.
- **Correction.** Copy both texts from the pinned checkout, extend the notices table and check the other vendored code.
- **Regression test.** Fail assembly when an expected license file is missing or empty.

### CTO-C4 · Unverified model-server binary

- **Evidence.** The script checks the checkout's commit, then skips the build if `llama-server` is already executable. I put a program there that only returns 42. The script exited 0 and printed its path. The release tool points at a shared checkout in the workspace's throwaway folder. The code in build 985 is identical to the binary cached there.
- **Reproduce.** Place any arm64 executable that links only system libraries at `build-rel/bin/llama-server`.
- **Expected.** The helper is built from the pinned source with the current flags.
- **Actual.** An earlier or altered binary would be signed and notarized. Changed flags have no effect until the cache is deleted.
- **Impact.** The pin promises more than it proves. I found no sign that the current binary is wrong.
- **Root cause.** The cache check tests existence only.
- **Correction.** Build into a clean folder for releases. For development, key the cache by commit, flags and compiler, and reject a modified checkout. Record the helper digest and toolchain in the release receipt.
- **Regression test.** Repeat the substitute case and require a rebuild or failure.

### CTO-C5 · Release build not covered by CI (documented)

- **Evidence.** The Mac job runs debug `swift test` only. README says packaging is separate.
- **Expected and actual.** Optimized compilation, assembly and signing should run per change. They first run by hand.
- **Impact.** CTO-C1 to CTO-C4 all sit in this gap.
- **Root cause.** Packaging was left as a manual step.
- **Correction and test.** Add a job that runs `build-app.sh --test` with ad hoc signing and verifies the bundle.

### CTO-C6 · Outdated release documentation

- **Evidence.** `docs/RELEASING.md` says the current release is 2.3.1. README says 3.0.1. CONTRIBUTING sends everyone to the older page. No product document I searched describes Mac signing and notarization. The release tool's repository has no Git remote.
- **Expected and actual.** The page should describe the current process. It describes the previous generation's.
- **Impact.** Losing one disk would lose the Mac release process.
- **Root cause.** The page was not updated when the Mac app became the current product.
- **Correction.** Label the page as 2.x, add a short Mac page and back up the release tool remotely.
- **Regression test.** Check that the documented Mac version matches Info.plist.

## 6. Concerns needing verification

- **Upgrades from every older schema.** Tests cover a new library, refusal of a newer one and one older message index. I found no populated library upgraded from each earlier version. The steps look right on reading.
- **Unreadable stored values.** Some JSON columns fall back to defaults when they cannot be decoded. I did not establish whether a user would notice.
- **Agent pins age.** Agent versions are fixed in source and the app has no update check. An agent security fix needs a new ShadowCode release that users must find.
- **2.x release workflow.** `release.yml` starts on any `v*` tag, including Mac tags. I did not check whether it is disabled on GitHub.

## 7. Preferences and P4 enhancements

- Split `Coordinator.swift` (2,282 lines) along its existing sections when those areas next change. A rewrite for its own sake is not justified.
- Give each distributed build its own marketing version. Many notarized candidates share 3.0.1.
- Move the 2.x trees to their own branch or repository.
- Copy the library before the first migration of an upgrade.
- Make the Open Interpreter log test independent of path length.

## 8. Required tests

1. Linked SDK assertion on the finished bundle.
2. Build with no environment variables set.
3. License inventory check.
4. Substitute helper rejection.
5. Release bundle job in CI.
6. Upgrade of a populated library from every earlier schema version.

## 9. Unverified areas

Live window appearance under each SDK stamp, hosted CI state, notarization of the current commit and a full license audit.

**Out of scope by the owner's decision:** real microphones and cameras, live broadcasts, paid providers and agent accounts, a clean second Mac, older Macs, drive removal, power loss, spoken VoiceOver review and first-time users.

## 10. Initial release recommendation

**Reject at 77.** The minimum is 95. Four P2 items are open. All are in build scripts, packaging or documents, and none needs an application redesign.
