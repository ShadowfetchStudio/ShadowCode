# Online dependency audit

On December 2, 2026 at 7:53 p.m. Eastern, npm 11.19.1 queried the public npm registry from the Apple Silicon Mac. Source revision `2c79c029ff7f907b00b436ff08f449e45e1f6c1b` contained two npm locks. Each was checked with `npm audit --package-lock-only --json` and again with `--omit=dev`, using a fresh cache for each request.

| Lock and scope | Before | After |
| --- | --- | --- |
| `ui/package-lock.json`, production | 0 | 0 |
| `ui/package-lock.json`, full graph | 0 | 0 |
| `scripts/native-mcp-peer/package-lock.json`, production | 0 | 0 |
| `scripts/native-mcp-peer/package-lock.json`, full graph | 1 critical | 0 |

Both MCP test clients accepted `cross-spawn` 7.0.6 through their existing `^7.0.5` range. Its advisory covers Windows batch-file execution in versions 7.0.0 through 7.0.6. The release’s native MCP peer helper is a development fixture. The UI and desktop runtime do not ship it. Updating this one transitive lock entry to 7.1.2 retains Node 8 as its minimum and preserves its child dependency ranges. The official 8,790-byte archive matched the registry and lock SHA-512, `sha512-8BPK2r+sKWC8sDinRwLwrFMq2lXTBBwzYYEB9LiCznfMurOi4FOvQflq3XOLGG+HPdMSVpe+k/s96+AtDEOgPg==`. A six-package local check matched every installed version and integrity value to the revised lock and verified a native child executable’s output and exit status. The revision-specific hosted workflow exercises the full MCP protocol. [Reviewed advisory](https://github.com/advisories/GHSA-ghv9-86vm-4v8m) · [Official package metadata](https://registry.npmjs.org/cross-spawn/7.1.2)

The fresh RustSec revision changed one advisory since the previous matching run. Its revised `cookie` entry retains a patched floor of 0.18.3, exactly the version in this Cargo lock. Rechecking 145 package-version/advisory pairs produced the same 11 maintenance notices and one verified GLib backport described in the earlier report. The live databases reported no further applicable vulnerability-class records in these locks. [Database revision](https://github.com/RustSec/advisory-db/commit/95ffa3a6ea9f8b8b614bc6c85eff2937f9cc758b) · [Prior RustSec method and maintenance decisions](current-security.md)

| Checked input | SHA-256 |
| --- | --- |
| `ui/package-lock.json` | `5655753cddb57a6d98988e835d66aa60432e587e7eb04a01d55b20d40b118a27` |
| MCP peer lock before the update | `f426e87daecf2d63363b643d7e382d752503464a9cb1bcddc2195e437ff7c3ba` |
| MCP peer lock after the update | `689a9341d655b9032cd57618df954a42d2267f2dfd17c20bbc2301501135b93e` |
| `Cargo.lock` | `35f6010dbdff395aebb4b4d327e3ad0745b4fcd8742950cdc622a179b66298ee` |
