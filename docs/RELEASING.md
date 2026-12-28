# Release procedure

## ShadowCode 3 for Mac

The current Mac release is
[**3.0.2**](https://github.com/ShadowfetchStudio/ShadowCode/releases/latest). Check the build number on that page. No
workflow publishes the Mac app. The owner approves and publishes each release by hand.

1. Set the version in `macos/Resources/Info.plist.in`, and update `CHANGELOG.md` and the
   README. The build number is the commit count, so commit first.
2. Wait for **Checks** to pass on that commit. It tests the package, assembles the app and
   starts it.
3. From a clean checkout, run `SIGNING_IDENTITY="Developer ID Application: …" macos/scripts/build-app.sh --distribution` with the
   full certificate name. This mode requires a clean tree and requests secure timestamps. The script rebuilds llama.cpp from the pinned commit, checks
   the bundle and writes a receipt beside the app.
4. Resolve the artwork and attribution questions in [the notices](../macos/THIRD_PARTY_NOTICES.md)
   before sharing the app. Confirm the project's NOTICE is present in Resources/Licenses.
5. Create a submission ZIP with `ditto -c -k --keepParent ShadowCode.app submission.zip`.
   Submit it with `xcrun notarytool submit submission.zip --wait` using the authorized
   signing account. Require Accepted, then run `xcrun stapler staple ShadowCode.app`
   and `xcrun stapler validate ShadowCode.app`. The build script does not submit or staple.
6. Create a fresh release ZIP from the stapled app using `ditto -c -k --keepParent`.
   Generate its companion `.sha256` with `shasum -a 256`. On another Mac verify the
   checksum, extract the ZIP, run `macos/scripts/check-distribution.sh ShadowCode.app`,
   validate the ticket, and verify first launch and upgrade from the previous release.

7. Set the GitHub release target to the full commit recorded in the signed app. Keep the ZIP and its checksum together. Download both back into an empty folder, repeat verification and compare the embedded ShadowCodeCommit to the Git tag. Keep signing receipts and Apple submission logs private.

### Recover a source checkout

The app ZIP can be installed without a source checkout. For development, make a full clone of the repository and check out the release tag. A shallow clone gives an incorrect build number.

If a recovery bundle is available, download it and its checksum to an empty folder, verify the checksum and use Git to clone the included branch. For example, for build 1306 run

```bash
shasum -a 256 -c ShadowCode-3.0.2-1306-source.bundle.sha256 &&
git clone -b review/board97-sc ShadowCode-3.0.2-1306-source.bundle ShadowCode &&
git -C ShadowCode fsck --full &&
git -C ShadowCode rev-parse HEAD
```

Compare the resulting commit with the release record. The bundle preserves Git history through that revision. Personal libraries, credentials, project files and model downloads need separate backups.

# ShadowCode 2.x

Everything below describes the 2.x release for Linux and Windows.

The latest 2.x release is [**2.3.1**](https://github.com/ShadowfetchStudio/ShadowCode/releases/tag/v2.3.1),
from `e7fdef1b774affa2d288944b4384dba21a806d46`. The
[Linux release and signed APT workflow](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/41248454973),
[Windows installer](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/41253795862),
[macOS disk images](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/41253793352),
and [Flatpak bundles](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/41253794538)
all passed and published their assets. Public downloads were verified against
their release checksums; Linux packages and the APT indexes also passed
publisher-signature verification. The Windows laptop checks are recorded
separately in [the qualification record](WINDOWS_LAPTOP_QUALIFICATION.md).
Updating version files or these instructions does not publish or sign a release.
Bind final build, test and authentication receipts to the exact candidate before
publication.

Pushing a `v*` tag starts `.github/workflows/release.yml`. Publication follows
build/qualification, protected signing review and verification of all seven
public assets for each Linux architecture. The signing environment must permit the tag being released. As verified
for 2.3.1, it permits `v2.3.1`, updated after PR #12 passed
Windows, both macOS architectures, and both Linux qualification jobs. Every later version needs reviewed trust-policy,
deployment-rule and tooling-pin updates. The workflow uses
`docs/RELEASE_NOTES.md` as the release text.

## 1. Version files

All four must carry the same version, and the tag must be `v<version>`.
`release.yml` checks each of them:

| File | Field |
| --- | --- |
| `Cargo.toml` | `[workspace.package] version` |
| `src-tauri/tauri.conf.json` | `version` |
| `ui/package.json` | `version` |
| `packaging/shadow-agent.desktop` | `X-ShadowCode-Version=` |

Update the workspace package entries in `Cargo.lock` and the root package
versions in `ui/package-lock.json` alongside those four files; keep locked
builds reproducible. Update `CHANGELOG.md` and `docs/RELEASE_NOTES.md`. The notes file becomes the
GitHub release text as it is, so it should start with this release. Notes of
earlier releases may follow below it, as they do now.

## 2. Managed llama.cpp runtime

The runtime is built from `tools/llama.cpp.pin` (`commit=` and
`spirv_headers_commit=`). On Ubuntu 24.04:

```sh
sudo apt-get install cmake ninja-build libssl-dev libvulkan-dev glslc spirv-headers
bash scripts/build-llama.cpp.sh --no-user-install
node --test scripts/test-llama-runtime.mjs
```

- **glslc.** Without it or the Vulkan headers, the script falls back to a
  CPU-only runtime with only a warning. Before packaging, check that
  `packaging/llama.cpp/bin/COMMIT` says `backend=vulkan+cpu`. The script looks
  for glslc in `SHADOWCODE_GLSLC`, then on `PATH`, then in a user-installed
  `org.freedesktop.Sdk` flatpak (`tools/glslc-flatpak.sh`).
- **cmake.** Found in `SHADOWCODE_CMAKE`, then `.venv/bin/cmake`, then on
  `PATH`.
- **Notices.** The script copies the license texts of llama.cpp/ggml,
  cpp-httplib, nlohmann/json, stb_image, miniaudio, subprocess.h and
  SPIRV-Headers into `NOTICES/`. The same texts are pinned with SHA-256 digests
  in [licenses/native](../licenses/native/README.md) (`llama.cpp-<short>/`,
  `SPIRV-Headers-<short>/`).
- **Moving the pin.** Update `tools/llama.cpp.pin` and those notice
  directories together. Run `--notices-only` to refresh `NOTICES/` and `COMMIT`
  of an existing build without recompiling. Packaging refuses a runtime whose
  commit or notices don't match the pin.

## 3. Local checks

```sh
npm --prefix ui ci
npm --prefix ui run typecheck
npm --prefix ui test
npm --prefix ui run build
(cd ui && npm run test:e2e)
cargo +1.95.0 fmt --all --check
cargo +1.95.0 clippy --workspace --all-targets --locked -- -D warnings
cargo +1.95.0 build -p shadowcode-desktop --locked
cargo +1.95.0 test --workspace --locked
node scripts/test-native-cli.mjs
node scripts/test-native-stress.mjs
node scripts/test-native-tui.mjs
node scripts/check-secrets.mjs
```

Build the desktop executable before running the Rust suite: the process tests
launch `target/debug/shadowcode`. The scripts need Node.js 22.12 or newer,
like the UI: with an older `node` first on `PATH`, `test-native-cli.mjs`
stops with `ERR_UNKNOWN_BUILTIN_MODULE` (`node:sqlite`). A change to the
window also needs the window test on X11 and on a private Wayland
compositor (see [NATIVE_DESKTOP.md](NATIVE_DESKTOP.md); Weston 13 and
WebKitWebDriver can be unpacked copies):

```sh
node scripts/run-native-x11.mjs node scripts/test-native-desktop.mjs
node scripts/run-native-wayland.mjs node scripts/test-native-desktop.mjs
```

`check-secrets.mjs` also runs in the CI
"Checks" workflow, not in `release.yml`; run it before pushing the tag.
Live turns against real accounts (`live_vendor_turn`) are described under
[Tests](../README.md#tests) in the README.

## 4. Packages

On the pinned Ubuntu 24.04 build environment, with Docker, or Podman plus
`SHADOW_CONTAINER_ENGINE=podman`, for the pinned AppImage runtime build:

```sh
node --test scripts/test-native-packaging-env.mjs
node scripts/build-native.mjs
node scripts/check-native-package.mjs \
  target/release/bundle/appimage/ShadowCode_VERSION_amd64.AppImage \
  target/release/bundle/deb/ShadowCode_VERSION_amd64.deb
node scripts/test-native-runtime-write-errors.mjs
node scripts/test-native-runtime-sources.mjs
node scripts/test-native-runtime.mjs
bash scripts/test-install-appimage.sh
```

- **`build-native.mjs`** checks `packaging/llama.cpp/bin` (pin, SPIRV-Headers
  commit, `architectures.txt`, notices) before it builds. It copies the runtime
  into the AppDir with its relative links kept, and repacks the deb with
  `/usr/lib/shadowcode`. It sets its own clean `PATH` and records the Git
  commit (`SHADOWCODE_COMMIT`, `-dirty` for local changes) for Settings ›
  About. The deb repack (`scripts/native-deb.mjs`) adds the Debian copyright
  and changelog (from the AppStream releases), the manual page and shell
  completions generated by the packaged executable, hicolor icons, lintian
  overrides and the `libc6` floor, strips the runtime and fixes modes.
- **`check-native-package.mjs`** checks both packages:
  - no absolute, escaping or dangling links;
  - `COMMIT` matches the pin;
  - every `NEEDED` library is bundled or an allowed system library;
  - `llama-server --version` prints the pinned commit and `--list-devices` runs
    with `LD_LIBRARY_PATH` unset;
  - notice digests match, and there are no Python or Node sidecars;
  - the deb depends on `libgomp1` and `libssl3`;
  - the deb is what distributions expect: root-owned 0755/0644 modes, no
    maintainer scripts or conffiles, copyright with the NOTICE, changelog,
    manual page and completions matching the executable, icons at every
    hicolor size, a stripped runtime and `libc6 (>= …)` covering every
    binary. When installed, `lintian` must report no errors
    (`SHADOWCODE_REQUIRE_LINTIAN=1` makes it mandatory) and
    `desktop-file-validate` must pass. `node --test scripts/test-native-deb.mjs`
    covers these checks. See [Distributing ShadowCode](DISTRIBUTING.md).
- **`test-install-appimage.sh`** uses fake AppImages in a temporary `HOME`. It
  covers checksum refusal, broken runtimes, `--unverified`, rollback after the
  runtime swap and a changed download. If `packaging/llama.cpp/bin` exists, it
  also runs the real `llama-server`. Scenarios 20–24 cover the first-window
  check: a version that hangs, exits or reports another version is stopped and
  the AppImage, runtime, launchers and database snapshot are restored without
  lowering the accepted-release record; the check refuses while ShadowCode
  holds the profile lock; and `--recover` after an installer killed during the
  check waits for the started version to close, then restores all of it. Run
  it as an ordinary user: as root, permission-based failure injection
  (scenario 5) cannot fail. The real `VACUUM INTO` snapshot and the
  first-start marker are covered by `cargo test -p shadowcode-core --lib --
  install_snapshot first_start`.

## 5. Protected signing review and tag

The `v0.33.0` attempt at `9e385cb` failed before signing/publication in
[run 36414378697](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/36414378697).
Do not move or overwrite that tag. The `v0.34.0` attempt at `3409d59` likewise
stopped in the `native-source` gate ([run 36499751141](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/36499751141))
because two new opt-in network tests were not on the optional-test list, and
the `v0.34.1` attempt at `206fd03` stopped in `native-window` ([run 36507326107](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/36507326107))
because the window test expected a ready model on the clean CI host; nothing
was signed and both tags stay unchanged. Version 0.33.1 was published from
`e15c4480e65db5650af012bb2a9773dbe89acf84`, with all 15 required build gates and
protected signing passing in [run 36427024374](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/36427024374).
The workflow publication job failed on a transient draft-listing response;
publication resumed locally with the same frozen publisher and signed artifact, verifying
all seven remote asset files before publication. This does not make that workflow
run green. Existing 0.33.0 receipts do not qualify the new package bytes.
The first-authenticated install boundary remains 0.33.0; do not silently move
this durable boundary.

The release workflow also runs every required gate on aarch64 (`build-aarch64`,
on `ubuntu-24.04-arm`) and hands off its packages and receipts unsigned, exactly
like x86_64 (`unsigned-release-aarch64-RUN-ATTEMPT`). The trust policy trusts
both targets (`target=x86_64-unknown-linux-gnu,aarch64-unknown-linux-gnu`).
`sign` waits for both builds and signs each target separately with the same
key: `node scripts/sign-native-release.mjs BUNDLE TRUST OUTPUT [TARGET]`, where
the aarch64 bundle's receipts are checked against the aarch64 gate scripts (the
package names in three gates differ by architecture) and its metadata is
written as `RELEASE-AUTH-aarch64`, `RELEASE-AUTH-aarch64.sig`,
`RELEASE-MANIFEST-aarch64.json` and `SHA256SUMS-aarch64`. `publish` takes the
x86_64 bundle and then the aarch64 bundle, authenticates each for its own
target and stages all fourteen assets in one draft before publishing; the
x86_64 bundle is required and no asset name may repeat. `apt-repository`
verifies and indexes both `.deb` files. The pinned tooling commit must include
this multi-target signer and publisher; an older pin refuses the aarch64
signing call, so the release fails rather than shipping x86_64 alone.

Public trust in `release/trust` currently allows the x86_64 and aarch64 targets, epoch 1 and versions 0.33.0–2.3.1
(raise the key's maximum version in the release commit, as for earlier releases);
`release/install-policy` fixes the first authenticated version at 0.33.0.
The `release-signing` environment has the signing secret and requires review by
`ShadowfetchStudio` (User ID `209457103`). Self-review is allowed and GitHub's
default administrator override remains unchanged. For 2.3.1 its sole
deployment rule is `v2.3.1`, updated after candidate qualification on
October 31, 2026. `NATIVE_RELEASE_SIGNING_ENVIRONMENT` points to
`release-signing`. Before pushing the tag, set `NATIVE_RELEASE_TOOLING_COMMIT`
to the reviewed tagged release commit itself and read it back. The verified
2.3.1 pin is `e7fdef1b774affa2d288944b4384dba21a806d46`. A permitted tag
does not prove publication.

Before tagging, finish review and push the tooling commit, then set
`NATIVE_RELEASE_TOOLING_COMMIT` to that exact 40-character SHA. Read back this pin from GitHub configuration before dispatching the release. Verify the environment protections and source/candidate
receipts before approving signing. Neither the public key nor configured secret
proves that a package has been built, signed or published. See the
[authentication contract](RELEASE_AUTHENTICATION.md) for bootstrap and custody.

```sh
git tag -a vVERSION -m "ShadowCode VERSION"
git push origin vVERSION
```

`release.yml` then:

1. Checks the tag against the version files.
2. Builds and tests the UI.
3. Runs Rust fmt, clippy and tests.
4. Exercises the CLI, stress suite, TUI, both MCP transports and the real
   WebKit window.
5. Builds the llama.cpp runtime, then both packages, and inspects them.
6. Rebuilds the AppImage runtime sources without network access.
7. Runs the packaged CLI, TUI, window and MCP checks.
8. Writes `SHA256SUMS` and runs the installer test.
9. Prepares an unsigned handoff with required receipts. After protected review,
   a fresh runner verifies that immutable handoff using pinned tooling and signs
   private snapshots; the build job never receives the key.
10. A separate publisher verifies and stages these seven assets in a draft,
    compares every remote asset's bytes, then publishes:
   - `ShadowCode_VERSION_amd64.AppImage`
   - `ShadowCode_VERSION_amd64.deb`
   - `ShadowCode_VERSION_appimage-runtime-sources.tar.gz`
   - `SHA256SUMS`
   - `RELEASE-MANIFEST.json`
   - `RELEASE-AUTH`
   - `RELEASE-AUTH.sig`

Identical published retries are read-only; changed bytes under an existing
version are refused. Do not overwrite published versioned assets.

Don't announce a tag until this job succeeds. Afterwards, compare the uploaded
checksums and the release text with what you expect.

### APT repository

After `publish`, the `apt-repository` job re-verifies the `.deb` with
`verify-native-release.sh` against `release/trust`, rebuilds the repository
with `scripts/build-apt-repo.mjs` (keeping every package already in the
`gh-pages` pool; changed bytes under an existing file name are refused), checks
`InRelease` with `gpgv` and pushes `apt/` to `gh-pages`. Pages must be set to
deploy from that branch.

It needs, in the protected signing environment:

- `secrets.NATIVE_APT_SIGNING_KEY`: the ASCII-armored OpenPGP secret key
  (`gpg --armor --export-secret-keys FPR`), without a passphrase. Generate it
  offline; never commit it or a copy of it.
- `vars.NATIVE_APT_SIGNING_FINGERPRINT`: its 40-digit uppercase primary
  fingerprint. The builder refuses a secret holding any other key.

Record the public fingerprint in `release/trust/APT-SIGNING-KEY` through a
reviewed commit before the first repository publication, so users can check
the keyring they download. Rotating the key is a reviewed change to that file
and the two settings; announce it, since every installed source must import
the new keyring.

Check afterwards:

```sh
node --test scripts/test-build-apt-repo.mjs   # locally, before tagging
curl -fsSL https://shadowfetchstudio.github.io/ShadowCode/apt/dists/stable/InRelease | gpgv --keyring ./shadowcode-archive-keyring.gpg
```

## 6. Install check

Use the complete independently authenticated installer bundle, including its
`release/trust`, install policy, verifier helpers, icon and desktop entry. Keep
the downloaded AppImage beside `SHA256SUMS`, `RELEASE-MANIFEST.json`,
`RELEASE-AUTH` and `RELEASE-AUTH.sig`.

```sh
bash /path/to/trusted-bundle/scripts/install-appimage.sh /path/to/downloads/ShadowCode_0.33.1_amd64.AppImage
```

The installer accepts a single AppImage path or `--recover`; it does not accept
`--bundle-dir`, `--trust-dir` or `--expect-version`. Those belong to the separate
read-only verifier. No checksum-only or `--unverified` bypass is supported.
For manual Debian verification/install, see the [README](../README.md#debian-package).

With a display, the installer starts the new version itself and waits for its
first window (see the [README](../README.md#appimage-recommended)); a failed first start
rolls back the AppImage, runtime and database snapshot. Then use the
ShadowCode it opened, or open it from the desktop entry, and check:

- Settings, conversations and accounts are still there.
- **Settings › Local models › Runtime** shows the pinned commit and the
  `vulkan+cpu` backend.
- A local model loads.
