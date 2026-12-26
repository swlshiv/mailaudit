// The repo's own rules on its files: what git ignores, the cloud environment's setup script, no native dialog,
// and no storage API in the component.
// reads: .gitignore docs/plans/*.sh
//
// Run: node test/repo-config.test.mjs
import { spawnSync } from "node:child_process";
import { chmodSync, copyFileSync, mkdirSync, readFileSync, readdirSync, readlinkSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { fileURLToPath } from "node:url";
import { transformSync } from "esbuild";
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
// Invariant no-native-dialogs. esbuild parses each source and renames every use of a dialog global to DIALOG, so
// a name in a comment or a string is not a use, and a parameter or property of the same name is not the global.
const usesGlobal = (names) => {
  const MARK = "__banned_global__";
  const define = Object.fromEntries(names.flatMap((n) => ["", "window.", "globalThis.", "self."].map((p) => [p + n, MARK])));
  return (code) => transformSync(code, { loader: "jsx", define, logLevel: "silent" }).code.includes(MARK);
};
const usesDialog = usesGlobal(["confirm", "alert", "prompt"]);
// extension/build.mjs writes these two.
const BUILT = new Set(["extension/pull.js", "extension/badge-colors.mjs"]);

await check("the dialog scan sees a call, and not a name in a comment, a string or a template", () => {
  const calls = ['confirm("a")', "window.alert(1)", 'window?.prompt("a")', 'window["confirm"]("a")', "globalThis.alert()",
    "self.prompt()", "const a = <p>Don't {alert(1)}</p>;", 'const u = "/*"; confirm(); const v = "*/";',
    'const u = "//"; alert();', "const t = `\n${prompt()}\n`;"];
  const clean = ['// alert("a")\n/* window.confirm() */', 'const s = "window.alert() // prompt()";', "const t = `\nconfirm()\n`;",
    "const a = <p>Don't alert()</p>;", "const f = (confirm) => confirm();", "const o = { alert: 1 }; o.alert;"];
  const missed = calls.filter((c) => !usesDialog(c));
  const flagged = clean.filter(usesDialog);
  return (missed.length || flagged.length) && `missed: ${JSON.stringify(missed)}; flagged: ${JSON.stringify(flagged)}`;
});

await check("no source in src/ or extension/ calls a native dialog", () => {
  const files = ["src", "extension"]
    .flatMap((d) => readdirSync(join(root, d), { recursive: true }).map((n) => `${d}/${n}`.replaceAll("\\", "/")))
    .filter((f) => /\.(m?js|jsx)$/.test(f) && !BUILT.has(f));
  if (!files.includes("src/app.jsx") || !files.includes("extension/options.mjs")) return `the walk missed a source: ${files.join(", ")}`;
  const bad = files.filter((f) => usesDialog(readFileSync(join(root, f), "utf8")));
  return bad.length && `a native dialog in: ${bad.join(", ")}`;
});

// Decision storage-split-three-adapters: the component reaches storage only through the adapters of entry.jsx.
// Any use of either name in code fails, whatever object it is read from. `define` sees the bare global, and
// `mangleProps` sees the name as a property or a destructured key.
const STORAGE = ["localStorage", "indexedDB"];
const usesBareStorage = usesGlobal(STORAGE);
const usesStorage = (code) => {
  const { mangleCache } = transformSync(code, {
    loader: "jsx", mangleProps: new RegExp(`^(${STORAGE.join("|")})$`), mangleQuoted: true, mangleCache: {}, logLevel: "silent",
  });
  return usesBareStorage(code) || Object.keys(mangleCache).length > 0;
};

await check("the storage scan sees a use, and not a name in a comment, a string or a template", () => {
  const uses = ['localStorage.getItem("k")', 'window.localStorage.setItem("k", 1)', 'globalThis["indexedDB"].open("d")',
    "const s = localStorage;", "const {localStorage: s} = window;", "const {indexedDB} = window;",
    "const w = window; w.localStorage.clear();", 'document.defaultView.localStorage.clear()', 'const w = window; w["indexedDB"];', 'const u = "/*"; indexedDB.open("d"); const v = "*/";', "const a = <p>Don't {localStorage.length}</p>;"];
  const clean = ["// localStorage\n/* indexedDB.open() */", 'const s = "localStorage // indexedDB";', "const t = `\nlocalStorage\n`;",
    "const a = <p>Don't use localStorage</p>;"];
  const missed = uses.filter((c) => !usesStorage(c));
  const flagged = clean.filter(usesStorage);
  return (missed.length || flagged.length) && `missed: ${JSON.stringify(missed)}; flagged: ${JSON.stringify(flagged)}`;
});

await check("src/app.jsx uses neither localStorage nor indexedDB", () =>
  usesStorage(readFileSync(join(root, "src/app.jsx"), "utf8")) && "the component calls a storage API; use an adapter of src/entry.jsx");
done((failed, total) => failLine(failed, total));
