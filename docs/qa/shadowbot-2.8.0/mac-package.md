# Installed Mac package

On December 2, 2026, `/Applications/ShadowCode.app` reported **ShadowCode 2.8.0** on the Apple M6 Mac mini. Its executable contains source revision `6d8b4527b88e6a25ba8c52495951783cb8e019ef`. The installed bundle, release build, staged copy and independently extracted Apple Silicon ZIP matched across all 44 entries. The comparison included file contents, symbolic-link targets and executable bits. Each bundle passed `codesign --verify --deep --strict`.

| Artifact | Bytes | SHA-256 |
| --- | ---: | --- |
| Installed executable | 48,444,656 | `b2536e6aec0dc4beb5b38c80cc0769d677365fa6d2ad4f1d968b32f79cde8ef1` |
| Local Apple Silicon ZIP | 41,903,501 | `75527ef5a4b825fc7841abd36d957a5a528465e2db578121cae3fcc8b0acb9b2` |
| Previous 2.7.1 ZIP | 59,597,722 | `cc16e4a45b7e530a94ce2f10dba8e78a3a3b15f88a4ebb5640598d42a658ccac` |

## Runtime and compatibility

The application retains bundle identifier `com.shadowfetch.shadowcode`, ad-hoc signing, hardened runtime and the previous build’s empty code-signing entitlements. The bundle declares macOS 12.0. All 24 Mach-O images were arm64 and recorded 12.0 as their minimum OS. Their dynamic-library references used bundle-relative paths or Apple system paths. Physical hardware validation ran on macOS 27.2.1. Monterey runtime behavior requires a separate run.

The installed llama.cpp server launched and reported the expected revision. The runtime’s packaged commit matched the repository pin `18f9f7bef960b76b693d8dcbb33cbbd6148c1631`. The package includes the Metal and CPU backends and both Metal shader libraries. The local ZIP passed its integrity check. This build has no Developer ID signature or notarization. [Mac build and verification](../../../scripts/build-macos-app.sh)

## Recovery and concurrent writes

The installed executable migrated a disposable profile from schema 27 to 28. It preserved 212 historical rows in 21 tables and all five session identities. Only the stored application version changed among the original column values. Restoring with the saved snapshot recovered the original database. A pre-restore backup retained a later marker. Damaged and future-format backups were refused with the original data intact. A reset and subsequent restore preserved working files, cache and backup material. The fresh-profile CLI doctor encountered the host’s local socket restriction and exited 1. [CLI and native service results](profile-upgrade.md)

Four concurrent clients exercised the installed executable’s snapshot command while a WAL writer committed eight related rows per transaction. All 40 snapshots retained the 28,824 original events, contained complete committed batches, had private file permissions, and passed SQLite integrity checks. Median snapshot time was 44.90 ms, p95 was 52.27 ms and the longest was 59.98 ms. The fixture used a temporary copy of the endurance database and removed it after the checks. [Endurance measurements](endurance.md)

For rollback, the workspace retains `artifacts/ShadowCode-Bots-Apple-Silicon.zip`. The archive was independently extracted and its strict signature verified. The recovered executable reported 2.7.1 and matched the pre-replacement SHA-256, `cf14068b775340a0436a427516837dd85a85d95e792f3a5dc7d6f720432ed1e8`. Restore the matching data backup where rollback crosses a schema change. [Backup and restore](../../DATA.md)

## Startup measurement

The same warm packaged CLI benchmark launched each executable 15 times using `--version`. The 2.7.1 debug build had a median of 7.82 ms and p95 of 19.25 ms. The installed optimized 2.8.0 build measured 8.95 ms and 13.41 ms respectively. Both met the 100 ms median target. The baseline executable was 140,755,504 bytes. The two build profiles differ, and these times measure command startup only. [Installed desktop checks](release-checkpoint.md)
