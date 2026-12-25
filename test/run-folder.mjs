// One temp folder per test run, named <pid>-<UUID>, under one root for this repo. The first request of a run
// removes sibling run folders older than one day. The folder is removed when the process exits.
import { randomUUID } from "node:crypto";
import { mkdirSync, mkdtempSync, readdirSync, rmSync, statSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";

const DAY_MS = 24 * 60 * 60 * 1000;
export const TEMP_ROOT = join(tmpdir(), "mailaudit-tests");
let run = null;

export function runFolder(root = TEMP_ROOT) {
  if (run) return run;
  mkdirSync(root, { recursive: true });
  for (const name of readdirSync(root)) {
    const old = join(root, name);
    try {
      if (Date.now() - statSync(old).mtimeMs > DAY_MS) rmSync(old, { recursive: true, force: true });
    } catch {} // another run removed it first
  }
  run = join(root, `${process.pid}-${randomUUID()}`);
  mkdirSync(run);
  process.on("exit", () => rmSync(run, { recursive: true, force: true }));
  return run;
}

export const tempDir = (prefix) => mkdtempSync(join(runFolder(), `${prefix}-`));
