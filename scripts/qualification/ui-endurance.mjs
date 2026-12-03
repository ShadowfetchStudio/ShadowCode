// Run the opt-in renderer workload in a disposable copy of the UI source.
import { spawn } from "node:child_process";
import { cp, mkdtemp, open, rm, symlink } from "node:fs/promises";
import { tmpdir } from "node:os";
import path from "node:path";
import { fileURLToPath } from "node:url";

const [mode, duration, output] = process.argv.slice(2);
const limits = { library: 3600, room: 720 };
const seconds = Number(duration);
if (
  !Object.hasOwn(limits, mode) ||
  !Number.isInteger(seconds) ||
  seconds < 1 ||
  seconds > limits[mode] ||
  !output ||
  process.argv.length !== 5
) {
  throw new Error(
    "Usage: node scripts/qualification/ui-endurance.mjs <library|room> <seconds> <new-output.jsonl>. Maximum duration is 3600 s for library or 720 s for room.",
  );
}

const ui = fileURLToPath(new URL("../../ui/", import.meta.url));
const test = "src/ui-endurance.test.tsx";
const trace = path.resolve(output);
const temp = await mkdtemp(path.join(tmpdir(), "shadowcode-ui-qa-"));
try {
  for (const entry of [
    "src",
    "e2e",
    "package.json",
    "tsconfig.json",
    "vitest.config.ts",
  ]) {
    await cp(path.join(ui, entry), path.join(temp, entry), { recursive: true });
  }
  await symlink(
    path.join(ui, "node_modules"),
    path.join(temp, "node_modules"),
    "junction",
  );
  await cp(
    new URL("ui-endurance.fixture.tsx", import.meta.url),
    path.join(temp, test),
  );
  const file = await open(trace, "wx");
  await file.close();
  const child = spawn(
    process.execPath,
    [path.join(ui, "node_modules", "vitest", "vitest.mjs"), "run", test],
    {
      cwd: temp,
      stdio: "inherit",
      env: {
        ...process.env,
        QA_UI_MODE: mode,
        QA_UI_MS: String(seconds * 1000),
        QA_UI_TRACE: trace,
      },
    },
  );
  const stop = () => child.kill("SIGTERM");
  process.once("SIGINT", stop);
  process.once("SIGTERM", stop);
  try {
    process.exitCode = await new Promise((resolve, reject) => {
      child.once("error", reject);
      child.once("close", (code) => resolve(code ?? 1));
    });
  } finally {
    process.removeListener("SIGINT", stop);
    process.removeListener("SIGTERM", stop);
  }
} finally {
  await rm(temp, { recursive: true, force: true });
}
