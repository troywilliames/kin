// Captures Kin's web UI at desktop and phone viewports for PR evidence.
//
// Usage: pnpm exec tsx scripts/kin/screenshots.ts [--out=<dir>]
//
// Runs apps/web/e2e/kin/screenshots.spec.ts through the e2e harness (Postgres, the API with the
// scripted runtime and fake computer, and the web app), then lists what it wrote. Needs Docker for
// Postgres unless CI_POSTGRES_URL is set, and Playwright's Chromium.
import { spawn } from "node:child_process";
import { readdir, readFile } from "node:fs/promises";
import path from "node:path";
import { fileURLToPath } from "node:url";

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "../..");
const outArg = process.argv.slice(2).find((arg) => arg.startsWith("--out="));
const out = path.resolve(outArg?.slice("--out=".length) || "test-report/kin-screenshots");

const code = await new Promise<number>((resolve, reject) => {
  const child = spawn("pnpm", ["test:e2e", "--", "--spec=kin/screenshots.spec.ts"], {
    cwd: root,
    env: { ...process.env, KIN_SCREENSHOT_DIR: out },
    stdio: "inherit",
  });
  child.on("error", reject);
  child.on("exit", (exit) => resolve(exit ?? 1));
});

const files = await readdir(out).catch(() => [] as string[]);
for (const file of files.filter((name) => name.endsWith(".json")).sort()) {
  const { viewport, captured, skipped } = JSON.parse(await readFile(path.join(out, file), "utf8"));
  console.log(`${viewport}: captured ${captured.join(", ") || "nothing"}`);
  for (const { screen, reason } of skipped)
    console.log(`${viewport}: skipped ${screen} (${reason})`);
}
console.log(`${files.filter((name) => name.endsWith(".png")).length} screenshots in ${out}`);
process.exitCode = code;
