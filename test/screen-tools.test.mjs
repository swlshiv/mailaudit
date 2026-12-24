// The screen tools: scripts/screen-check.sh, the headless screen check and its recorded base boxes.
// reads: scripts/*.sh test/screens.mjs test/a11y-base-boxes.json
//
// Run: node test/screen-tools.test.mjs
import { spawnSync } from "node:child_process";
import { readdirSync, readFileSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { fileURLToPath } from "node:url";
import { check, done } from "./expect.mjs";
import { failLine } from "./fail-line.mjs";
import { tempDir } from "./run-folder.mjs";

const root = fileURLToPath(new URL("..", import.meta.url));
const SCREEN_CHECK = join(root, "scripts", "screen-check.sh");

// A child that did not start or was stopped has no exit status, and often no output.
const ended = (run) => run.error ? `did not run: ${run.error.message}` : `exit ${run.status}: ${run.stdout}${run.stderr}`;

await check("every shell script parses", () => {
  const scripts = readdirSync(join(root, "scripts")).filter((f) => f.endsWith(".sh"));
  if (!scripts.length) return "no shell script found";
  return scripts.map((f) => {
    const run = spawnSync("bash", ["-n", join(root, "scripts", f)], { encoding: "utf8", timeout: 120000 });
    return run.status === 0 ? "" : `${f}: ${ended(run)}\n`;
  }).join("");
});

// `check-count` only, never a shoot. The caller's inputs are stripped.
function countRun(pngs, actions = true) {
  const out = tempDir("shots");
  for (let i = 0; i < pngs; i++) writeFileSync(join(out, `${i}.png`), "x");
  const env = { PATH: process.env.PATH, SCREEN_OUT: out, DEVICES: "18pro", SCREENS: "tally,packages" };
  if (actions) env.GITHUB_ACTIONS = "true";
  return spawnSync("bash", [SCREEN_CHECK, "check-count"], { env, encoding: "utf8", timeout: 120000 });
}

await check("screen-check.sh refuses to run outside GitHub Actions", () => {
  const run = countRun(2, false);
  return run.status !== 2 && `expected exit 2, ${ended(run)}`;
});

for (const [pngs, want] of [[0, 1], [1, 1], [2, 0]]) {
  await check(`check-count with ${pngs} of 2 shots exits ${want}`, () => {
    const run = countRun(pngs);
    return run.status !== want && ended(run);
  });
}

await check("screens.mjs parses", () => {
  const run = spawnSync(process.execPath, ["--check", join(root, "test", "screens.mjs")], { encoding: "utf8", timeout: 120000 });
  return run.status !== 0 && ended(run);
});

await check("the base boxes hold each width, the same states at each, and a whole box per control", () => {
  const boxes = JSON.parse(readFileSync(join(root, "test", "a11y-base-boxes.json"), "utf8"));
  const source = readFileSync(join(root, "test", "screens.mjs"), "utf8");
  const widths = Object.keys(boxes);
  if (widths.join() !== "402,440,466") return `widths: ${widths.join(", ")}`;
  const states = Object.keys(boxes[widths[0]]);
  if (!states.length) return "no state recorded";
  const unknown = states.filter((s) => !source.includes(`"${s}"`));
  if (unknown.length) return `screens.mjs names no state: ${unknown.join(", ")}`;
  for (const width of widths) {
    if (Object.keys(boxes[width]).join() !== states.join()) return `width ${width} holds other states than ${widths[0]}`;
    for (const [state, controls] of Object.entries(boxes[width])) {
      if (!Object.keys(controls).length) return `${width} ${state}: no control`;
      for (const [name, box] of Object.entries(controls)) {
        if (!["x", "y", "w", "h"].every((k) => Number.isFinite(box[k]))) return `${width} ${state} ${name}: a box lacks x, y, w or h`;
      }
    }
  }
});
done((failed, total) => failLine(failed, total));
