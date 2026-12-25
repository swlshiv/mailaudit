// Cases for scripts/tests-for.mjs, which names the suites that cover one repo path.
//
// `node scripts/tests-for.mjs <repo-relative path>` prints the suites that cover the path, one per
// line, narrowest first, and exits 0 even with no match. A suite is a file the profile's tests regex
// names: test/<name>.test.mjs or worker/core.test.mjs.
//
// Tier 1: suites that import the path directly (a static import, an export from, or a dynamic
//   import of a string literal, resolved from the suite's folder).
// Tier 2: suites that call spawn, exec or read and name the path in a string literal, by its final
//   segment (a path built with join() still counts). Used only when tier 1 has no suite but app.
// test/app.test.mjs is listed only when no other suite covers the path at any tier. It reaches a
// path by a static or a dynamic import, so it is the last resort in both tiers.
//
// The pure function suitesFor(target, files) takes [{path, text}] and returns the suite paths.
// The fixture cases below use it with source text in memory, so they need no temp folder. The
// scanner traps (comment openers in strings, a multi-line template literal, a lone quote in text,
// import-looking text in a string) run against that text. The real-tree cases run the CLI.
//
// Every case here is red on a base without the script. A missing script is named, not crashed on.
//
// P3 rows: each named anchor in the selector has a planted mutant. TESTS_FOR_MUTANT=<anchor name> runs
// this file against that mutant. The anchor's pin and the rows named for it go red. L12 also goes red
// under regexScanStopsAtLineEnd, since both read the same line end. No other row goes red.
//
// A suite may declare the files it reads, in a comment alone on its line. The declaration cases run a copy of
// the script in a fixture repository.
//
// Run: node test/tests-for.test.mjs. Exits 1 on any failure.

import { randomUUID } from "node:crypto";
import { tmpdir } from "node:os";
import { copyFileSync, existsSync, mkdirSync, readFileSync, realpathSync, rmSync, utimesSync, writeFileSync } from "node:fs";
import { spawnSync } from "node:child_process";
import { register } from "node:module";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import { ok, eq, report } from "./harness.mjs";
import { runFolder, tempDir } from "./run-folder.mjs";

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), "..");
const SCRIPT = join(ROOT, "scripts", "tests-for.mjs");
const SCRIPT_PRESENT = existsSync(SCRIPT);

// One planted mutant per named anchor: the anchor text in the script, and the text that replaces it.
const MUTANTS = {
  regexAfterName: ['if (last.t === "id") return REGEX_AFTER_WORD.has(last.v);', 'if (last.t === "id") return true;'],
  regexScanStopsAtLineEnd: [String.raw`while (j < s.length && s[j] !== "\n") {`, "while (j < s.length) {"],
  regexCloseSlash: ['else if (s[j] === "/" && !inClass) break;', 'else if (s[j] === "/" && inClass) break;'],
  fromSpecifier: ['else if (a.v === "from" && b?.t === "str") specs.push(b.v);', 'else if (a.v === "from" && b.t === "str") specs.push(b.v);'],
};
const REAL_TEXT = SCRIPT_PRESENT ? readFileSync(SCRIPT, "utf8") : "";
const MUT = process.env.TESTS_FOR_MUTANT;
const MUTANT = MUT !== undefined && Object.hasOwn(MUTANTS, MUT) ? MUT : null;
const LOADED_TEXT = MUTANT ? REAL_TEXT.replace(...MUTANTS[MUTANT]) : REAL_TEXT;
ok(MUT === undefined || MUTANT !== null, `P3 env: TESTS_FOR_MUTANT names an anchor in MUTANTS (got ${JSON.stringify(MUT)})`);
// Each pin checks the text that loads, so a planted mutant reds the pin of its own anchor.
for (const [name, [from]] of Object.entries(MUTANTS)) {
  ok(LOADED_TEXT.split(from).length === 2, `P3 pin ${name}: the anchor occurs once in the loaded text`);
}

// The load hook swaps the mutant's anchor for its replacement as the script loads. The hook is data: no file is written.
function mutantHook(name) {
  const [from, to] = MUTANTS[name];
  const src = [
    "export async function load(url, context, nextLoad) {",
    "  const out = await nextLoad(url, context);",
    `  if (!url.endsWith(${JSON.stringify("/scripts/tests-for.mjs")})) return out;`,
    `  return { ...out, source: String(out.source).replace(${JSON.stringify(from)}, ${JSON.stringify(to)}), shortCircuit: true };`,
    "}",
  ].join("\n");
  return `data:text/javascript;base64,${Buffer.from(src).toString("base64")}`;
}
if (MUTANT) register(mutantHook(MUTANT));

// Loaded only when the script exists. A missing file is one named red per case, never an import crash.
const mod = SCRIPT_PRESENT ? await import(pathToFileURL(SCRIPT).href) : null;
const SUITES_READY = typeof mod?.suitesFor === "function";

const T = "src/fixture-target.mjs";
const IMPORT_STATIC = `import { a } from "../src/fixture-target.mjs";\n`;
const IMPORT_DYN = `const m = await import("../src/fixture-target.mjs");\n`;
const SPAWN_NAME = `import { spawnSync } from "node:child_process";\nconst CHECK = "scripts/fixture-target.mjs";\nspawnSync(process.execPath, [CHECK]);\n`;

// Each row: [case name, target, [[suite path, source text], ...], expected suite paths].
const PURE = [
  // Scanner traps for tier 1: text that looks like an import but is not one, and real imports that a naive scan would hide.
  ["TR1 import-looking text in a string is not an import", T, [["test/t.test.mjs", `const doc = 'import { a } from "../src/fixture-target.mjs";';\n`]], []],
  ["TR2 a /* in a string does not hide a later import", T, [["test/t.test.mjs", `const open = "/*";\n${IMPORT_STATIC}`]], ["test/t.test.mjs"]],
  ["TR3 a // in a string does not hide an import on the same line", T, [["test/t.test.mjs", `const url = "http://x"; ${IMPORT_STATIC}`]], ["test/t.test.mjs"]],
  ["TR4 import-looking text in a multi-line template is not an import", T, [["test/t.test.mjs", "const doc = `\nimport { a } from \"../src/fixture-target.mjs\";\n`;\n"]], []],
  ["TR5 a multi-line template does not end the scan before a real import", T, [["test/t.test.mjs", "const doc = `\nline\n`;\n" + IMPORT_STATIC]], ["test/t.test.mjs"]],
  ["TR6 a lone apostrophe in a comment does not hide a later import", T, [["test/t.test.mjs", `// Don't\n${IMPORT_STATIC}`]], ["test/t.test.mjs"]],
  ["TR7 import-looking text in comments is not an import", T, [["test/t.test.mjs", `// import { a } from "../src/fixture-target.mjs";\n/* import { a } from "../src/fixture-target.mjs"; */\n`]], []],
  ["TR8 a dynamic import of the path is an import", T, [["test/t.test.mjs", IMPORT_DYN]], ["test/t.test.mjs"]],
  ["TR9 a file with the same name in another folder is not the path", T, [["test/t.test.mjs", `import { a } from "../other/fixture-target.mjs";\n`]], []],

  ["TR10 a lone apostrophe in a template literal does not hide a later import", T, [["test/t.test.mjs", "const markup = `<p>Don't</p>`;\n" + IMPORT_STATIC]], ["test/t.test.mjs"]],
  ["TR11 a lone apostrophe in a regex literal does not hide a later import", T, [["test/t.test.mjs", "const re = /don't/;\n" + IMPORT_STATIC]], ["test/t.test.mjs"]],

  // Tier 2 traps: a path named only in a comment, or without a spawn, read or exec call, is not a cover.
  ["T2a a path named only in a comment is not a cover", T, [["test/t.test.mjs", `import { spawnSync } from "node:child_process";\n// spawnSync(process.execPath, ["scripts/fixture-target.mjs"]);\n`]], []],
  ["T2b a path named in a string with spawnSync is a cover", T, [["test/t.test.mjs", SPAWN_NAME]], ["test/t.test.mjs"]],
  ["T2c a path named in a string with readFileSync is a cover", T, [["test/t.test.mjs", `import { readFileSync } from "node:fs";\nconst src = readFileSync("scripts/fixture-target.mjs", "utf8");\n`]], ["test/t.test.mjs"]],
  ["T2d a path named with no spawn, read or exec call is not a cover", T, [["test/t.test.mjs", `const name = "fixture-target.mjs";\nconsole.log(name);\n`]], []],
  ["T2e a path built with join() still counts", T, [["test/t.test.mjs", `import { spawn } from "node:child_process";\nconst SCRIPT = join(ROOT, "scripts", "fixture-target.mjs");\nspawn(process.execPath, [SCRIPT]);\n`]], ["test/t.test.mjs"]],
  ["T2f a lone apostrophe in a comment does not hide a cover", T, [["test/t.test.mjs", `// Don't\nimport { spawnSync } from "node:child_process";\nspawnSync(process.execPath, ["scripts/fixture-target.mjs"]);\n`]], ["test/t.test.mjs"]],
  ["T2g a /* in a string does not hide a cover", T, [["test/t.test.mjs", `const open = "/*";\nimport { spawnSync } from "node:child_process";\nspawnSync(process.execPath, ["scripts/fixture-target.mjs"]);\n`]], ["test/t.test.mjs"]],

  // Tier logic: which tier answers, the app rule, and the order of the answer.
  ["L1 a static import is listed", T, [["test/a.test.mjs", IMPORT_STATIC]], ["test/a.test.mjs"]],
  ["L3 app is dropped beside a narrower suite", T, [["test/app.test.mjs", IMPORT_STATIC], ["test/narrow.test.mjs", IMPORT_STATIC]], ["test/narrow.test.mjs"]],
  ["L4 app alone is listed when no other suite covers the path at any tier", T, [["test/app.test.mjs", IMPORT_STATIC]], ["test/app.test.mjs"]],
  ["L5 tier 2 is not used when tier 1 names a suite", T, [["test/a.test.mjs", IMPORT_STATIC], ["test/c.test.mjs", SPAWN_NAME]], ["test/a.test.mjs"]],
  ["L6 tier 2 suites are listed in path order", T, [["test/d.test.mjs", SPAWN_NAME], ["test/c.test.mjs", SPAWN_NAME]], ["test/c.test.mjs", "test/d.test.mjs"]],
  ["L7 tier 1 suites are listed in path order, not input order", T, [["test/z.test.mjs", IMPORT_STATIC], ["test/a.test.mjs", IMPORT_STATIC]], ["test/a.test.mjs", "test/z.test.mjs"]],
  ["L8a a non-suite file is not listed", T, [["test/helper.mjs", IMPORT_STATIC]], []],
  ["L8b a suite outside test/ is not listed", T, [["tests/x.test.mjs", IMPORT_STATIC]], []],
  ["L8c a suite in a nested folder is not listed", T, [["test/nested/x.test.mjs", IMPORT_STATIC]], []],
  ["L8d worker/core.test.mjs is a suite", T, [["worker/core.test.mjs", IMPORT_STATIC]], ["worker/core.test.mjs"]],
  ["L8e a non-suite file with a spawn and a name is not listed", T, [["test/helper.mjs", SPAWN_NAME]], []],
  ["L9 app alone in tier 1 is dropped when a tier 2 suite covers the path", T, [["test/app.test.mjs", IMPORT_STATIC], ["test/c.test.mjs", SPAWN_NAME]], ["test/c.test.mjs"]],
  ["L10 an empty file set gives no suite", T, [], []],
  [
    "L11 full size: four importers, app dropped, the rest in path order",
    T,
    [
      ["test/app.test.mjs", IMPORT_STATIC],
      ["test/b.test.mjs", IMPORT_DYN],
      ["worker/core.test.mjs", IMPORT_STATIC],
      ["test/a.test.mjs", IMPORT_STATIC],
    ],
    ["test/a.test.mjs", "test/b.test.mjs", "worker/core.test.mjs"],
  ],
  // P3: the row named for an anchor goes red under that anchor's planted mutant, and no other row does.
  ["P3 regexAfterName: a division after a name is not a regex", T, [["test/t.test.mjs", "const r = n / d; " + IMPORT_STATIC]], ["test/t.test.mjs"]],
  ["P3 regexScanStopsAtLineEnd: a regex that runs to its line end leaves the next import", "scripts/x.mjs", [["test/t.test.mjs", 'const n = x.of / 2;\nimport y from "../scripts/x.mjs";\n']], ["test/t.test.mjs"]],
  ["P3 regexCloseSlash: a slash inside a class does not end a regex", T, [["test/t.test.mjs", "const re = /[/']/; " + IMPORT_STATIC]], ["test/t.test.mjs"]],
  ["P3 regexCloseSlash: a regex body ends at its closing slash", T, [["test/t.test.mjs", "const re = /'/; " + IMPORT_STATIC]], ["test/t.test.mjs"]],
  ["P3 fromSpecifier: a file that ends on a bare from name does not throw", T, [["test/t.test.mjs", "const from = 1;\nconst x = from"]], []],

  // An unclosed regex that stops at its line end must not eat the bare import on the next line.
  ["L12 a bare import after an unclosed regex is listed", "test/x.mjs", [["test/t.test.mjs", 'const n = x.of / 2;\nimport "./x.mjs";\n']], ["test/t.test.mjs"]],

  // F7: a tier-2 path in a template literal, and a misread regex on the import's own line. Regression rows.
  ["F7 a path named in a template literal is a cover", "scripts/fixture-target.mjs", [["test/t.test.mjs", "import { spawnSync } from \"node:child_process\";\nspawnSync(process.execPath, [`${ROOT}/scripts/fixture-target.mjs`]);\n"]], ["test/t.test.mjs"]],
  ["F7 a misread regex on the import's own line does not hide the import", "scripts/fixture-target.mjs", [["test/t.test.mjs", 'const n = a++ / 2; import x from "../scripts/fixture-target.mjs";\n']], ["test/t.test.mjs"]],
];

for (const [name, target, rows, want] of PURE) {
  if (!SCRIPT_PRESENT) {
    ok(false, `${name}: scripts/tests-for.mjs is missing`);
    continue;
  }
  if (!SUITES_READY) {
    ok(false, `${name}: scripts/tests-for.mjs does not export suitesFor`);
    continue;
  }
  const files = rows.map(([path, text]) => ({ path, text }));
  let got;
  try {
    got = mod.suitesFor(target, files);
  } catch (e) {
    ok(false, `${name}: suitesFor threw ${e.message}`);
    continue;
  }
  eq(got, want, name);
}

// The run folder's sweep, on a root of its own: a sibling older than one day goes, and a new one stays. This is
// the first request of the run, so it comes before any other temp folder.
const sweepRoot = join(tmpdir(), "mailaudit-tests-sweep", `${process.pid}-${randomUUID()}`);
for (const name of ["old", "new"]) mkdirSync(join(sweepRoot, name), { recursive: true });
const twoDaysAgo = new Date(Date.now() - 2 * 24 * 60 * 60 * 1000);
utimesSync(join(sweepRoot, "old"), twoDaysAgo, twoDaysAgo);
runFolder(sweepRoot);
ok(!existsSync(join(sweepRoot, "old")), "run folder: a sibling older than one day is removed");
ok(existsSync(join(sweepRoot, "new")), "run folder: a newer sibling stays");
process.on("exit", () => rmSync(sweepRoot, { recursive: true, force: true }));

// Declarations: a fixture repository holds a copy of the script, its suites and a few tracked files.
const GIT_ENV = Object.fromEntries(Object.entries(process.env).filter(([k]) => !k.startsWith("GIT_")));
function fixture(suites, tracked = [], untracked = []) {
  // The real path: the script runs only when its own path equals the one it was started by.
  const dir = realpathSync(tempDir("reads"));
  const put = (path, text) => {
    mkdirSync(dirname(join(dir, path)), { recursive: true });
    writeFileSync(join(dir, path), text);
  };
  for (const [path, text] of Object.entries(suites)) put(path, text);
  for (const path of tracked) put(path, "x\n");
  mkdirSync(join(dir, "scripts"), { recursive: true });
  copyFileSync(SCRIPT, join(dir, "scripts", "tests-for.mjs"));
  // A failed call here would read as a stale entry, which some cases expect.
  for (const args of [["init", "-q"], ["add", "-A"]]) {
    const git = spawnSync("git", args, { cwd: dir, env: GIT_ENV, encoding: "utf8", timeout: 120000 });
    if (git.status !== 0) throw new Error(`git ${args[0]} failed (exit ${git.status}): ${git.error?.message ?? git.stderr}`);
  }
  for (const path of untracked) put(path, "x\n");
  return (target) => {
    const r = spawnSync(process.execPath, [join(dir, "scripts", "tests-for.mjs"), target], { cwd: dir, env: GIT_ENV, encoding: "utf8", timeout: 120000 });
    return { status: r.status, picks: r.stdout.split("\n").filter(Boolean).sort(), out: `${r.stdout}${r.stderr}` };
  };
}

const R = "test/r.test.mjs";
const TRACKED = ["a.txt", "docs/top.page", "docs/x/y/deep.page", "shell/one.sh", "shell/sub/two.sh", "tree/a/b/c.bin", "q[1].txt"];
const declared = fixture({ [R]: "// reads: a.txt docs/**/*.page\n  // reads: shell/*.sh tree/** q[1].txt\n" }, TRACKED);
for (const [target, want, why] of [
  ["a.txt", [R], "a named path"],
  ["docs/top.page", [R], "**/ matches no folder"],
  ["docs/x/y/deep.page", [R], "**/ matches several folders"],
  ["shell/one.sh", [R], "a second declaration, indented"],
  ["shell/sub/two.sh", [], "* stays in one folder"],
  ["tree/a/b/c.bin", [R], "a /** at the end takes every depth"],
  ["q[1].txt", [R], "brackets are literal"],
  ["other.txt", [], "a path no entry matches"],
]) {
  const got = declared(target);
  eq([got.status, got.picks], [0, want], `reads: ${why} (${target})`);
}

// Only a comment alone on its line declares. Each source below holds one entry for a tracked file.
for (const [text, want, why] of [
  ['const s = "// reads: a.txt";\n', [], "text in a string"],
  ["const s = `\n// reads: a.txt\n`;\n", [], "a line of a multi-line template literal"],
  ["const n = 1; // reads: a.txt\n", [], "a comment after code"],
  ['const open = "/*";\n// reads: a.txt\n', [R], "a comment after a /* in a string"],
  ['const open = "//"; const t = `<p>Don\'t</p>`;\n// reads: a.txt\n', [R], "a comment after a lone quote in a template"],
  ["// Don't\n// reads: a.txt\n", [R], "a comment after a lone quote in a comment"],
]) {
  const got = fixture({ [R]: text }, ["a.txt"])("a.txt");
  eq([got.status, got.picks], [0, want], `reads: ${why} ${want.length ? "declares" : "declares nothing"}`);
}

// What the imports pick stays picked, beside a declaration.
const both = fixture({
  [R]: "// reads: src/m.mjs\n",
  "test/i.test.mjs": 'import "../src/m.mjs";\n',
}, ["src/m.mjs"]);
eq(both("src/m.mjs").picks, ["test/i.test.mjs", R], "reads: a declaring suite is picked beside the importing one");

// An entry that matches no tracked file stops the run, whatever path is asked about.
for (const [untracked, why] of [[[], "no file"], [["gone/x.txt"], "only an untracked file"]]) {
  const got = fixture({ [R]: "// reads: a.txt gone/*.txt\n" }, ["a.txt"], untracked)("a.txt");
  eq(got.status, 1, `reads: an entry that matches ${why} exits 1`);
  ok(got.out.split("\n").some((l) => l.includes(R) && l.includes("gone/*.txt")), `reads: an entry that matches ${why}: one line names the suite and the entry`);
}

// A deleted file that was an entry's only match still picks its suites, and the run still ends red.
{
  const got = fixture({ [R]: "// reads: gone/*.txt\n", "test/i.test.mjs": 'import "../gone/x.txt";\n' })("gone/x.txt");
  eq([got.status, got.picks], [1, ["test/i.test.mjs", R]], "reads: a deleted file that was an entry's only match is picked, then exits 1");
}

// Real-tree cases: the CLI reads the repository. The targets and expected lists live in
// test/tests-for-real.json, not in this file. A target named here would make this suite a tier-2
// cover for that target (it calls spawnSync). Each expected list is the suites that import or spawn
// that path today, with app dropped where a narrower suite exists.
const REAL = JSON.parse(readFileSync(join(ROOT, "test", "tests-for-real.json"), "utf8"));

for (const { target, suites: want, why } of REAL) {
  if (!SCRIPT_PRESENT) {
    ok(false, `REAL ${target} (${why}): scripts/tests-for.mjs is missing`);
    continue;
  }
  const r = spawnSync(process.execPath, [SCRIPT, target], { cwd: ROOT, encoding: "utf8", timeout: 120000 });
  ok(r.status === 0, `REAL exit ${target}: the CLI exits 0 (${why})`);
  eq(r.stdout.split("\n").filter(Boolean), want, `REAL ${target}: prints ${want.length ? want.join(", ") : "nothing"}`);
}

// F8: with no argument the CLI exits 2 and prints a usage line on stderr. Regression rows.
const NOARG = SCRIPT_PRESENT
  ? spawnSync(process.execPath, [SCRIPT], { cwd: ROOT, encoding: "utf8", timeout: 120000 })
  : { status: null, stderr: "" };
ok(NOARG.status === 2, "F8 no argument: scripts/tests-for.mjs exits 2");
ok(/usage/i.test(NOARG.stderr), "F8 no argument: a usage line goes to stderr");

report();
