// The repo's own setup files: what git ignores, and the cloud environment's setup script.
// reads: .gitignore docs/plans/*.sh
//
// Run: node test/repo-config.test.mjs
import { spawnSync } from "node:child_process";
import { chmodSync, copyFileSync, mkdirSync, readlinkSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { fileURLToPath } from "node:url";
import { check, done } from "./expect.mjs";
import { failLine } from "./fail-line.mjs";
import { tempDir } from "./run-folder.mjs";

const root = fileURLToPath(new URL("..", import.meta.url));
// An inherited GIT_DIR would point each call at another repository.
const env = Object.fromEntries(Object.entries(process.env).filter(([k]) => !k.startsWith("GIT_")));
const git = (cwd, ...args) => spawnSync("git", args, { cwd, env, encoding: "utf8", timeout: 120000 });
const gitFailed = (name, run) => `git ${name} failed (exit ${run.status}): ${run.error?.message ?? run.stderr}`;

await check("git ignores what a build or a session writes", () => {
  const paths = ["node_modules/x", "native/build/x", "native/ManifestKit/.build/x", "native/Manifest.xcodeproj/x",
    ".claude/worktrees/x", ".claude/settings.local.json"];
  // .gitignore alone, in an empty repository. In the checkout, git stops on a path beyond a linked node_modules,
  // as CI makes one. No template and no excludes file, so a rule of this computer cannot stand in for a missing one.
  const dir = tempDir("ignore");
  const init = git(dir, "init", "-q", "--template=");
  if (init.status !== 0) return gitFailed("init", init);
  copyFileSync(join(root, ".gitignore"), join(dir, ".gitignore"));
  const run = git(dir, "-c", "core.excludesFile=/dev/null", "check-ignore", ...paths);
  // 1 says that no path is ignored.
  if (run.status !== 0 && run.status !== 1) return gitFailed("check-ignore", run);
  const ignored = run.stdout.split("\n");
  const left = paths.filter((p) => !ignored.includes(p));
  return left.length && `not ignored: ${left.join(", ")}`;
});

await check("no tracked file is ignored", () => {
  const run = git(root, "ls-files", "-ci", "--exclude-standard");
  if (run.status !== 0) return gitFailed("ls-files", run);
  return run.stdout && `tracked and ignored:\n${run.stdout}`;
});

// The setup script, with the network down: every outside command is a stub, and HOME is empty but for `verdict`.
function setup() {
  const dir = tempDir("setup");
  const [stubs, home, bin, pw] = ["stubs", "home", "bin", "pw"].map((n) => join(dir, n));
  for (const d of [stubs, join(home, ".claude", "bin"), bin, pw]) mkdirSync(d, { recursive: true });
  writeFileSync(join(pw, "INSTALLATION_COMPLETE"), "");
  const script = (path, body) => {
    writeFileSync(path, `#!/bin/sh\n${body}\n`);
    chmodSync(path, 0o755);
  };
  script(join(stubs, "curl"), "exit 7");
  script(join(stubs, "timeout"), 'shift; exec "$@"');
  script(join(stubs, "npx"), `echo "  Install location:    ${pw}"`);
  script(join(home, ".claude", "bin", "verdict"), "exit 0");
  const run = spawnSync("bash", [join(root, "docs/plans/cloud-setup.sh")], {
    cwd: dir, encoding: "utf8", timeout: 120000,
    env: { PATH: `${stubs}:/usr/bin:/bin`, HOME: home, SETUP_BIN_DIR: bin, CLAUDE_SETTINGS_SEARCH_ROOTS: join(dir, "none"), TMPDIR: dir },
  });
  return { run, home, bin };
}

await check("cloud-setup.sh exits 0 with GitHub down, says so, and links the commands it has", () => {
  const { run, home, bin } = setup();
  if (run.status !== 0) return `exit ${run.status}: ${run.error?.message ?? run.stderr}`;
  if (!/claude-settings setup: no source/.test(run.stdout)) return `the failed download is not reported:\n${run.stdout}`;
  if (!/merge missing/.test(run.stdout)) return `the missing command is not reported:\n${run.stdout}`;
  if (readlinkSync(join(bin, "verdict")) !== join(home, ".claude", "bin", "verdict")) return "verdict is not linked";
  return run.stderr && `the script wrote to stderr:\n${run.stderr}`;
});
done((failed, total) => failLine(failed, total));
