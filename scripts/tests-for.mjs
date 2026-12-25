// Names the suites that cover one repo path, for the mutation report.
//
//   node scripts/tests-for.mjs <repo-relative path>
//
// Prints the suites of the narrowest tier that has one, and each suite that declares the path,
// sorted by path, one per line. It exits 0 even with no match, 2 with no argument, and 1 when a
// declared entry matches no tracked file: after the picks, a line names the suite and the entry. A suite is a file the profile's tests regex names (claude-settings hooks/mutate_guard.py, profile
// "mailaudit"): test/<name>.test.mjs or worker/core.test.mjs.
//
//   Tier 1: a suite that imports the path: a static import, an export from, or a dynamic
//           import of a string literal, resolved from the suite's folder.
//   Tier 2: only when tier 1 names no suite but app. A suite that calls spawn, exec, fork or
//           a read function and holds a string or template literal whose text names the path by
//           its final segment. A template counts by the static text around its ${ }.
//   test/app.test.mjs is listed only when no other suite covers the path at any tier.
//
// A suite may declare the files it reads, in `//` comments alone on their line:
// `// reads: a/b.sh native/**/*.swift`. A suite may have several. Entries are repo-relative and split
// by spaces. `*` stays in one folder, `**/` is zero or more folders, a `/**` at the end is every file
// below the folder at any depth, and `[` and `]` are literal. In a string or after code, the text
// declares nothing. The `reads:` parser is a copy of ios-adblock's (scripts/tests-for.mjs there),
// kept because each repo owns its selector.
//
// The scan is a tokenizer, so a comment opener inside a string, a template literal, a lone
// quote in a comment or a regex, and import-looking text inside a string never read as code.
// It imports nothing from npm: the replay checkout has no node_modules.

import { execFileSync } from "node:child_process";
import { readdirSync, readFileSync, existsSync } from "node:fs";
import { dirname, join, relative, resolve, sep, posix } from "node:path";
import { fileURLToPath } from "node:url";

const APP = "test/app.test.mjs";
const SUITE = /^(test\/[^/]+|worker\/core)\.test\.mjs$/;
const CALLS = new Set(["spawn", "spawnSync", "exec", "execSync", "execFile", "execFileSync", "fork", "readFile", "readFileSync"]);

const ID_START = /[A-Za-z_$]/;
const ID_PART = /[A-Za-z0-9_$]/;
// After one of these a "/" opens a regex literal. After an identifier, number, ")" or "]" it divides.
const REGEX_AFTER_WORD = new Set(["return", "typeof", "instanceof", "in", "of", "new", "delete", "void", "throw", "case", "do", "else", "yield", "await"]);

// tokens(text) -> [{ t: "id"|"str"|"tpl"|"re"|"num"|"p", v }]. Comments are dropped, and the entries
// that `reads:` comments declare are on the array's `reads`. A string token carries its value; a
// template token carries none, and the code inside its ${ } is scanned too.
export function tokens(text) {
  const out = [];
  out.reads = [];
  scan(text, 0, out, false);
  return out;
}

function regexAllowed(out) {
  const last = out[out.length - 1];
  if (!last) return true;
  if (last.t === "id") return REGEX_AFTER_WORD.has(last.v);
  if (last.t === "str" || last.t === "tpl" || last.t === "re" || last.t === "num") return false;
  // After a postfix ++ or -- a slash divides: a regex cannot follow a prefix one.
  return last.v !== ")" && last.v !== "]" && last.v !== "}" && last.v !== "++" && last.v !== "--";
}

// Scans from i. With inTemplate, stops at the "}" that closes a ${ and returns its index.
function scan(s, i, out, inTemplate) {
  let depth = 0;
  while (i < s.length) {
    const c = s[i];
    if (c === "/" && s[i + 1] === "/") {
      const start = i;
      while (i < s.length && s[i] !== "\n") i++;
      // Only a comment alone on its line declares.
      const comment = s.slice(start + 2, i).trim();
      if (comment.startsWith("reads:") && s.slice(s.lastIndexOf("\n", start) + 1, start).trim() === "") {
        out.reads.push(...comment.slice("reads:".length).split(/\s+/).filter(Boolean));
      }
    } else if (c === "/" && s[i + 1] === "*") {
      const end = s.indexOf("*/", i + 2);
      i = end < 0 ? s.length : end + 2;
    } else if (c === '"' || c === "'") {
      let j = i + 1;
      let v = "";
      while (j < s.length && s[j] !== c && s[j] !== "\n") {
        if (s[j] === "\\") {
          v += s[j + 1] ?? "";
          j += 2;
        } else v += s[j++];
      }
      out.push({ t: "str", v });
      i = j + 1;
    } else if (c === "`") {
      i = template(s, i + 1, out);
    } else if (c === "/" && regexAllowed(out)) {
      let j = i + 1;
      let inClass = false;
      while (j < s.length && s[j] !== "\n") {
        if (s[j] === "\\") j += 2;
        else if (s[j] === "[" || s[j] === "]") {
          inClass = s[j] === "[";
          j++;
        }
        else if (s[j] === "/" && !inClass) break;
        else j++;
      }
      const closed = s[j] === "/"; // no closing slash on the line: a division misread as a regex, so take it alone
      i = closed ? j + 1 : i + 1;
      while (closed && i < s.length && ID_PART.test(s[i])) i++;
      out.push(closed ? { t: "re", v: "" } : { t: "p", v: c });
    } else if (ID_START.test(c)) {
      let j = i + 1;
      while (j < s.length && ID_PART.test(s[j])) j++;
      out.push({ t: "id", v: s.slice(i, j) });
      i = j;
    } else if (/[0-9]/.test(c)) {
      let j = i + 1;
      while (j < s.length && /[0-9A-Za-z_.]/.test(s[j])) j++;
      out.push({ t: "num", v: "" });
      i = j;
    } else if (/\s/.test(c)) {
      i++;
    } else if ((c === "+" || c === "-") && s[i + 1] === c) {
      out.push({ t: "p", v: c + c });
      i += 2;
    } else {
      if (c === "{") depth++;
      // A } at depth 0 inside a ${ } closes the substitution.
      if (c === "}" && inTemplate && depth === 0) return i;
      if (c === "}") depth--;
      out.push({ t: "p", v: c });
      i++;
    }
  }
  return i;
}

// Reads a template literal body from just after its opening backtick; returns the index after the closing
// one. Each run of static text is a tpl token, and the code inside a ${ } is scanned between them.
function template(s, i, out) {
  let chunk = "";
  while (i < s.length) {
    if (s[i] === "\\") {
      chunk += s[i + 1] ?? "";
      i += 2;
    } else if (s[i] === "`") break;
    else if (s[i] === "$" && s[i + 1] === "{") {
      out.push({ t: "tpl", v: chunk });
      chunk = "";
      i = scan(s, i + 2, out, true) + 1;
    } else chunk += s[i++];
  }
  out.push({ t: "tpl", v: chunk });
  return i + 1;
}

// The string literals that an import, an export from, or a dynamic import names.
function importSpecs(toks) {
  const specs = [];
  for (let k = 0; k < toks.length; k++) {
    const a = toks[k];
    const b = toks[k + 1];
    const c = toks[k + 2];
    if (a.t !== "id") continue;
    if (a.v === "import" && b?.t === "str") specs.push(b.v);
    else if (a.v === "from" && b?.t === "str") specs.push(b.v);
    else if (a.v === "import" && b?.v === "(" && c?.t === "str") specs.push(c.v);
  }
  return specs;
}

const importsPath = (toks, suitePath, target) =>
  importSpecs(toks).some((s) => s.startsWith(".") && posix.join(posix.dirname(suitePath), s) === target);

// A string names the path by its final segment: the bare file name, or a path that ends in it. A path
// built with join() or resolve() is several strings, and the last one is the file name.
function namesPath(value, target) {
  const last = (p) => p.slice(p.lastIndexOf("/") + 1);
  return value !== "" && last(value) === last(target);
}

function spawnsPath(toks, target) {
  const calls = toks.some((t, k) => t.t === "id" && CALLS.has(t.v) && toks[k + 1]?.v === "(");
  return calls && toks.some((t) => (t.t === "str" || t.t === "tpl") && namesPath(t.v, target));
}

// A regular expression for one declared entry. Every character but `*` is literal.
function entryPattern(entry) {
  const body = entry.replace(/\*\*\/|\/\*\*$|\*|[.+?^${}()|[\]\\]/g, (m) =>
    m === "**/" ? "(?:[^/]+/)*" : m === "/**" ? "/.+" : m === "*" ? "[^/]*" : `\\${m}`,
  );
  return new RegExp(`^${body}$`);
}

// suitesFor(target, files) where files is [{ path, text }]. Returns suite paths in path order.
export function suitesFor(target, files) {
  const tier1 = [];
  const tier2 = [];
  const declared = [];
  let app = false;
  for (const { path, text } of files) {
    if (!SUITE.test(path)) continue;
    const toks = tokens(text);
    if (toks.reads.some((entry) => entryPattern(entry).test(target))) declared.push(path);
    const imports = importsPath(toks, path, target);
    const spawns = !imports && spawnsPath(toks, target);
    if (path === APP) app = imports || spawns;
    else if (imports) tier1.push(path);
    else if (spawns) tier2.push(path);
  }
  const pick = tier1.length ? tier1 : tier2.length ? tier2 : app ? [APP] : [];
  return [...new Set([...pick, ...declared])].sort();
}

// Every file under a folder, repo-relative, past .git and node_modules.
function walk(root, dir = root, out = []) {
  for (const e of readdirSync(dir, { withFileTypes: true })) {
    if (e.name === ".git" || e.name === "node_modules") continue;
    const p = join(dir, e.name);
    if (e.isDirectory()) walk(root, p, out);
    else out.push(relative(root, p).split(sep).join("/"));
  }
  return out;
}

// The files git tracks. A folder with no .git, such as a test fixture, lists every file in it.
function trackedFiles(root) {
  if (!existsSync(join(root, ".git"))) return walk(root);
  return execFileSync("git", ["ls-files", "-z"], { cwd: root, encoding: "utf8", maxBuffer: 1 << 26 }).split("\0").filter(Boolean);
}

// One line per declared entry that matches no tracked file.
function staleEntries(root, files) {
  const stale = [];
  let tracked;
  for (const { path, text } of files) {
    for (const entry of tokens(text).reads) {
      const pattern = entryPattern(entry);
      tracked ??= trackedFiles(root);
      if (!tracked.some((file) => pattern.test(file))) stale.push(`tests-for: ${path} reads ${entry}, which matches no tracked file`);
    }
  }
  return stale;
}

function main() {
  const target = process.argv[2];
  if (!target) {
    console.error("usage: node scripts/tests-for.mjs <repo-relative path>");
    process.exitCode = 2;
    return;
  }
  const root = resolve(dirname(fileURLToPath(import.meta.url)), "..");
  const rels = [
    ...(existsSync(join(root, "test")) ? readdirSync(join(root, "test")).map((f) => `test/${f}`) : []),
    "worker/core.test.mjs",
  ].filter((p) => SUITE.test(p) && existsSync(join(root, p)));
  const files = rels.map((path) => ({ path, text: readFileSync(join(root, path), "utf8") }));
  const stale = staleEntries(root, files);
  // The picks go first: a deleted file that was an entry's only match makes that entry stale.
  for (const suite of suitesFor(target, files)) console.log(suite);
  if (stale.length) {
    console.error(stale.join("\n"));
    process.exitCode = 1;
  }
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) main();
