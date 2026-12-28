// The screen tools: the shell scripts, the headless screen check and its recorded base boxes.
// reads: scripts/*.sh test/screens.mjs test/a11y-base-boxes.json
// The simulator wait runs the real script with stub xcrun and sleep on PATH.
//
// Run: node test/screen-tools.test.mjs
import { spawnSync } from "node:child_process";
import { chmodSync, readdirSync, readFileSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { fileURLToPath } from "node:url";
import { check, done } from "./expect.mjs";
import { failLine } from "./fail-line.mjs";
import { tempDir } from "./run-folder.mjs";

const root = fileURLToPath(new URL("..", import.meta.url));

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

// A folder with a stub xcrun and a sleep that logs its argument before it sleeps.
function stubs(xcrun) {
  const dir = tempDir("stubs");
  const bodies = { xcrun, sleep: 'echo "$1" >> "$STUB_LOG/sleeps"\nexec /bin/sleep "$1"' };
  for (const [name, body] of Object.entries(bodies)) {
    writeFileSync(join(dir, name), `#!/bin/bash\n${body}\n`);
    chmodSync(join(dir, name), 0o755);
  }
  writeFileSync(join(dir, "sleeps"), "");
  const env = { PATH: `${dir}:${process.env.PATH}`, STUB_LOG: dir };
  const lines = (name) => readFileSync(join(dir, name), "utf8").split("\n").filter(Boolean);
  return { dir, env, lines };
}

await check("ci-sim.sh create-sim waits on bootstatus, with no sleep loop", () => {
  const { dir, env, lines } = stubs(`echo "$*" >> "$STUB_LOG/calls"
case "$*" in
  "simctl list devicetypes -j") echo '{"devicetypes":[{"name":"iPhone 18 Pro","identifier":"T"}]}' ;;
  "simctl list runtimes available -j") echo '{"runtimes":[{"identifier":"x.SimRuntime.iOS-27-1","version":"27.1","supportedDeviceTypes":[{"identifier":"T"}]}]}' ;;
  "simctl create"*) echo UDID-1 ;;
esac`);
  const run = spawnSync("bash", [join(root, "scripts", "ci-sim.sh"), "create-sim", "iPhone 18 Pro"], {
    env: { ...env, GITHUB_ACTIONS: "true", RUNNER_TEMP: dir, GITHUB_ENV: join(dir, "github-env") },
    encoding: "utf8", timeout: 120000,
  });
  if (run.status !== 0) return ended(run);
  if (!lines("calls").includes("simctl bootstatus UDID-1 -b")) return "no simctl bootstatus -b call";
  return lines("sleeps").length > 0 && `it slept ${lines("sleeps").length} times after the boot`;
});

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
