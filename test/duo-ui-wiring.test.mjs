// Cases for the Duo UI workflow, the Makefile targets it runs and the Duo test classes it names.
//
// The Duo UI tests run on an iPhone Duo simulator in two poses: a flat pass and a closed pass. Four
// pro passes run the Pro simulator's classes, one job each. These checks read .github/workflows/duo-ui.yml, the
// Makefile (through make), native/ManifestUITests/*.swift, scripts/ci-sim.sh when a step runs it,
// and the ci-done pin in .github/workflows/checks.yml. Each failure names one cause:
//   d1  duo-ui.yml exists and parses; its triggers are pull_request and workflow_dispatch (a-d);
//   d2  top-level permissions are contents: read only; the duo-ui job runs on xcode-27
//       and its if: gate runs on a hand dispatch or a PR with the duo-ui label, never on an unlabelled
//       ready PR, and still runs on a labeled event for another label (a-d). Owner, 2026-12-24 16:04 CST,
//       on loosening the Duo tests to the shared milestone rule: "ok u have my permission to loosen it up
//       then have it bend to ours";
//   d3  DUO_CLOSED_TESTS is set and equals the Class/method ids of the Duo test methods whose body
//       calls requirePose(.closed) (a-b);
//   d4  make -n ui-duo-flat and make -n ui-duo-closed pass exactly the ids the two sets name (a-d);
//   d5  the flat, closed and pro passes run xcodebuild test-without-building with
//       -retry-tests-on-failure and -resultBundlePath; a step runs its make target when its run:
//       text names it once each $VAR and ${VAR} is read from the step, job or workflow env; the
//       flags may sit in the step, its env, the workflow env or scripts/ci-sim.sh; the closed pass's
//       if: holds !cancelled() and reads env otherwise, never success(), failure() or always(); a
//       step fetches hinge at its pinned sha (a-d); each pro pass runs its own make target (e-h); each pro job
//       reads its result under its own job name (i), uploads its artifact under its own name (j), and names
//       its result bundle with its own suffix (k);
//   d6  every uses: of a claude-settings action is at @stable, every other uses: is pinned by a 40-hex
//       sha, every checkout keeps no credentials, and no run: block in any job holds a GitHub expression (a-c);
//   d7  ci-done needs duo-ui, pro-ui-a, pro-ui-b, pro-ui-c and pro-ui-d, and uses ci-done-comment at @stable,
//       the one ref checks.yml names (a-b), and runs only on a PR that carries a UI label (c);
//   d8  pro-ui-a to pro-ui-d run on xcode-27 (a, b, e, f), and each if: requires
//       the pro-ui label, never the draft gate alone, and still runs on a labeled event for another
//       label (c, d, g, h);
//   d9  the concurrency group sets cancel-in-progress to the literal true, not an if: expression (a),
//       and its group holds the PR draft state, so a draft run never cancels a ready run (b), and no two
//       hand dispatches share a group, a labeled event gets its own, and the pushes of one PR share one (c);
//   d10 the summary names the head under test: the PR head, or github.sha on a hand dispatch.
//
// The fixtures prove the checker: a good set passes, each mutant fails its named check, and the
// scanners get the comment-opener, multi-line string and lone-quote cases.
//
//   st1, st3 to st7  the stacked poses (laptop and held tall): the make target, the test list, the two pose passes, their
//       counts. Live files only, near the end of this file;
//   sp1 to sp4  the split of the duo-ui job: every Duo test is in exactly one part and every part selects a test (sp1),
//       the matrix, its env and the artifact names (sp2), the pose passes a part has no test for are skipped (sp3), and
//       duo-counts reads the part's own ids (sp4). duo-part-list, which duo-counts counts from, names in each part and pose
//       the ids that pose's pass runs (sp5), and a pass that selects no test stops make (sp6). Live files only;
//   kr5  duo-ui.yml sets KNOWN_RED=1 on PRO_A_CMD, PRO_B_CMD, PRO_C_CMD and PRO_D_CMD, the four pro shards;
//   kr6  KNOWN_RED appears on no workflow line but those four pro command lines, in any workflow file (comment lines aside);
//   pc1 to pc5  scripts/ci-sim.sh pose closed, run for real with a fake hinge, xcrun and sleep: a healthy close closes
//       once and never opens (pc1); a stuck first close shuts down and boots the job's own simulator and closes once more
//       (pc2); one that is stuck after the restart too fails with the last read (pc3, and pc4 for an angle never
//       reached); a restart command that fails ends the job with the last read (pc5);
// The workflow reader is a copy of the subset reader in test/ci-wiring.test.mjs. That file runs its
// checks when it loads and exports nothing, and another lane owns it, so this file carries its own
// copy. The Swift reader, the make probe and the if: evaluator are new here.
//
// Run: npm run test:duo-ui-wiring (also chained from npm run test:ci-wiring). Exits 1 on any failure.

import { spawnSync } from "node:child_process";
import { chmodSync, copyFileSync, mkdirSync, readFileSync, readdirSync, writeFileSync } from "node:fs";
import { dirname, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { failLine } from "./fail-line.mjs";
import { tempDir } from "./run-folder.mjs";
import { evalExpr, ifTokens, interpolate, stripWrap } from "./gha-expr.mjs";
import { matchBrace, swiftCode } from "./swift-code.mjs";

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), "..");
const WORKFLOW_PATH = ".github/workflows/duo-ui.yml";
const CHECKS_PATH = ".github/workflows/checks.yml";
const SWIFT_DIR = "native/ManifestUITests";
const SCRIPT_PATH = "scripts/ci-sim.sh";
const DUO_JOB = "duo-ui";
const PRO_A = "pro-ui-a";
const PRO_B = "pro-ui-b";
const PRO_C = "pro-ui-c";
const PRO_D = "pro-ui-d";
const CI_DONE = "ci-done";
const XCODE = "xcode-27";
const TRIGGER_TYPES = ["opened", "synchronize", "reopened", "ready_for_review", "labeled"];
const PASS_FLAGS = ["-retry-tests-on-failure", "-resultBundlePath"];
const HINGE_REPO = "artemnovichkov/hinge";
const HINGE_SHA = "afb8f0bd277cb12187f0844a79542cbac35e7385";
const CI_DONE_ACTION = "swlshiv/claude-settings/actions/ci-done-comment";
const UPLOAD = "actions/upload-artifact";
// Every claude-settings action is called at this branch ref, not a sha (owner ruling R44 part 1).
const CLAUDE_SETTINGS = "swlshiv/claude-settings/";
const STABLE = "stable";
const SHA = /^[0-9a-f]{40}$/;
const DUO_FILE = /^Duo.*UITests\.swift$/;
const KEY = /^([A-Za-z0-9_.-]+):(?:\s+(.*))?$/;
const BLOCK = /^[|>][-+0-9]*$/;
const ONLY_FLAG = /-only-testing:ManifestUITests\/(\S+)/g;
const SKIP_FLAG = /-skip-testing:ManifestUITests\/(\S+)/g;
// The target name ends where the name does, so make ui-duo-flat-old is not the flat pass.
const FLAT_RUN = /\bmake\s+ui-duo-flat(?![\w-])/;
const CLOSED_RUN = /\bmake\s+ui-duo-closed(?![\w-])/;
const PRO_A_RUN = /\bmake\s+ui-a(?![\w-])/;
const PRO_B_RUN = /\bmake\s+ui-b1(?![\w-])/;
const PRO_C_RUN = /\bmake\s+ui-b2(?![\w-])/;
const PRO_D_RUN = /\bmake\s+ui-b3(?![\w-])/;
// Each pro job, the make target its pass runs, the pattern that names that target, and the suffix its result files carry.
const PRO_JOBS = [
  { job: PRO_A, suffix: "pro-a" },
  { job: PRO_B, suffix: "pro-b" },
  { job: PRO_C, suffix: "pro-c" },
  { job: PRO_D, suffix: "pro-d" },
];
// The result reader: its second argument is the label the job reads its result under.
const CHECK_RESULTS = /\bcheck-results\s+"\$RESULT_BUNDLE"\s+(\S+)\s+nonzero\b/;

const isMap = (v) => v !== null && typeof v === "object" && !Array.isArray(v);
const show = (v) => (v === undefined ? "nothing" : JSON.stringify(v));
const listOf = (v) => (Array.isArray(v) ? v.filter((x) => typeof x === "string") : typeof v === "string" ? [v] : []);
const words = (s) => s.split(/\s+/).filter((w) => w !== "");
const stepsOf = (job) => (isMap(job) && Array.isArray(job.steps) ? job.steps.filter(isMap) : []);
const jobsOf = (doc) => (isMap(doc) && isMap(doc.jobs) ? Object.entries(doc.jobs).filter(([, j]) => isMap(j)) : []);
const pass = { ok: true, detail: "" };
const fail = (detail) => ({ ok: false, detail });

// Copied from the subset reader in test/ci-wiring.test.mjs (see the header for why it is not imported).
// A # starts a comment only after a space and outside a quoted scalar. A quote starts a scalar only
// where a YAML value or list item starts, so a lone apostrophe in plain text (don't) opens none.
function stripComment(line) {
  let quote = null;
  for (let i = 0; i < line.length; i++) {
    const c = line[i];
    if (quote) {
      if (c === quote) {
        if (quote === "'" && line[i + 1] === "'") i++;
        else quote = null;
      }
      continue;
    }
    if (c === "#" && (i === 0 || /\s/.test(line[i - 1]))) return line.slice(0, i);
    if ((c === '"' || c === "'") && /(^|[:[,-])\s*$/.test(line.slice(0, i))) quote = c;
  }
  return line;
}

// Reads the workflow subset: mappings, lists, flow lists and maps, quoted and plain scalars, and
// block scalars (kept as text). Anything else throws, so a shape the checks do not read fails loudly.
function parseYaml(text) {
  const lines = text.split(/\r?\n/).map((raw) => ({
    raw,
    n: raw.length - raw.trimStart().length,
    t: stripComment(raw).trim(),
  }));
  let p = 0;
  const skip = () => {
    while (p < lines.length && lines[p].t === "") p++;
  };
  const isItem = (t) => t === "-" || t.startsWith("- ");

  function unquote(s) {
    const q = s[0];
    if ((q === '"' || q === "'") && s.length >= 2 && s.endsWith(q)) {
      const body = s.slice(1, -1);
      return q === "'" ? body.replaceAll("''", "'") : body;
    }
    return s;
  }
  function scalar(s) {
    if (s.startsWith("[") && s.endsWith("]")) {
      const inner = s.slice(1, -1).trim();
      return inner === "" ? [] : inner.split(",").map((x) => unquote(x.trim()));
    }
    if (s.startsWith("{") && s.endsWith("}")) {
      const inner = s.slice(1, -1).trim();
      const out = {};
      if (inner === "") return out;
      for (const entry of inner.split(",")) {
        const i = entry.indexOf(":");
        if (i < 0) throw new Error(`flow map entry has no key: ${entry.trim()}`);
        const key = entry.slice(0, i).trim();
        if (Object.hasOwn(out, key)) throw new Error(`flow map repeats key ${key}`);
        out[key] = unquote(entry.slice(i + 1).trim());
      }
      return out;
    }
    return unquote(s);
  }
  // A block scalar's lines are blank or indented past the key that opened it. They are kept as
  // written, trimmed per line, so a comment-looking line inside a run: block is still its text.
  function blockText(n) {
    const got = [];
    while (p < lines.length) {
      const { raw } = lines[p];
      if (raw.trim() !== "" && raw.length - raw.trimStart().length <= n) break;
      got.push(raw.trim());
      p++;
    }
    return got.join("\n");
  }
  function child(n, itemsAtSameIndent) {
    skip();
    if (p >= lines.length) return null;
    const { n: m, t } = lines[p];
    if (m > n || (itemsAtSameIndent && m === n && isItem(t))) return block(m);
    return null;
  }
  function block(n) {
    skip();
    return isItem(lines[p].t) ? seq(n) : map(n);
  }
  function map(n) {
    const out = {};
    for (;;) {
      skip();
      if (p >= lines.length || lines[p].n !== n || isItem(lines[p].t)) return out;
      const m = KEY.exec(lines[p].t);
      if (!m) throw new Error(`line ${p + 1} is not a key: ${lines[p].raw.trim()}`);
      if (Object.hasOwn(out, m[1])) throw new Error(`line ${p + 1} repeats key ${m[1]}`);
      const rest = m[2] ?? "";
      p++;
      if (rest === "") out[m[1]] = child(n, true);
      else if (BLOCK.test(rest)) out[m[1]] = blockText(n);
      else out[m[1]] = scalar(rest);
    }
  }
  function seq(n) {
    const out = [];
    for (;;) {
      skip();
      if (p >= lines.length || lines[p].n !== n || !isItem(lines[p].t)) return out;
      const line = lines[p];
      const rest = line.t.slice(1).trimStart();
      if (rest === "") {
        p++;
        out.push(child(n, false));
      } else if (KEY.test(rest)) {
        // The first key of a list item sits where the text after "- " starts.
        lines[p] = { ...line, n: n + line.t.length - rest.length, t: rest };
        out.push(map(lines[p].n));
      } else {
        p++;
        out.push(scalar(rest));
      }
    }
  }

  skip();
  const doc = p < lines.length ? map(lines[p].n) : {};
  skip();
  if (p < lines.length) throw new Error(`line ${p + 1} is not reached by the parser: ${lines[p].raw.trim()}`);
  return doc;
}

const CLASS_DECL = /\bclass\s+(\w+)\s*:\s*\w+/g;
const TEST_FUNC = /\bfunc\s+(test\w*)\s*\(\s*\)[^{]*\{/g;
const CLOSED_CALL = /\brequirePose\s*\(\s*\.closed\s*\)/;

// The Class/method ids of the Duo test methods whose body matches `call`. Only files named
// Duo*UITests.swift are read, and each method belongs to the last class declared before it.
function swiftIdsCalling(files, call) {
  const ids = [];
  for (const name of Object.keys(files).sort()) {
    if (!DUO_FILE.test(name)) continue;
    const code = swiftCode(files[name]);
    const classes = [...code.matchAll(CLASS_DECL)];
    for (const m of code.matchAll(TEST_FUNC)) {
      const open = m.index + m[0].length - 1;
      const body = code.slice(open, matchBrace(code, open) + 1);
      if (!call.test(body)) continue;
      const cls = classes.filter((c) => c.index < m.index).pop();
      ids.push(`${cls ? cls[1] : "?"}/${m[1]}`);
    }
  }
  return ids;
}
const swiftClosedIds = (files) => swiftIdsCalling(files, CLOSED_CALL);

// Runs make with a Makefile given on stdin. The UI_TEST variable of the caller's environment is
// removed, so only the arguments set it.
function makeRun(makefile, args) {
  const env = { ...process.env };
  delete env.UI_TEST;
  delete env.DUO_PART;
  delete env.DUO_PARTS;
  const r = spawnSync("make", ["-f", "-", ...args], { input: makefile, cwd: ROOT, encoding: "utf8", env });
  if (r.error) return { ok: false, out: "", err: `make cannot run: ${r.error.message}` };
  return { ok: r.status === 0, out: r.stdout ?? "", err: (r.stderr ?? "").trim().split("\n")[0] };
}

// The origin and value of each named variable, read by make itself. An origin of "undefined" means
// the name is not set. The probe is $(info) text after the file, so no shell reads a value.
function readVars(makefile, names) {
  const probe = names.map((n) => `$(info DUO_VAR ${n}=$(origin ${n})|$(${n}))`).join("\n");
  const r = makeRun(`${makefile}\n.DEFAULT_GOAL := duo-ui-wiring-probe\nduo-ui-wiring-probe: ;\n${probe}\n`, ["-n"]);
  if (!r.ok) return { error: `make could not read the Makefile: ${r.err}` };
  const vars = {};
  for (const line of r.out.split("\n")) {
    const m = /^DUO_VAR (\w+)=([^|]+)\|(.*)$/.exec(line);
    if (m) vars[m[1]] = { origin: m[2], value: m[3].trim() };
  }
  return { vars };
}

const flagsIn = (out, re) => [...out.matchAll(re)].map((m) => m[1]);

// Compares two id lists. Names what is only in one list, what is only in the other, and any repeat.
function compareSets(actual, expected, actualName, expectedName) {
  const extra = actual.filter((x) => !expected.includes(x));
  const missing = expected.filter((x) => !actual.includes(x));
  const repeats = actual.length !== new Set(actual).size;
  if (extra.length === 0 && missing.length === 0 && !repeats) return pass;
  const parts = [];
  if (missing.length) parts.push(`in ${expectedName} but not ${actualName}: ${missing.join(", ")}`);
  if (extra.length) parts.push(`in ${actualName} but not ${expectedName}: ${extra.join(", ")}`);
  if (repeats) parts.push(`${actualName} repeats an id`);
  return fail(parts.join("; "));
}

// What an expression reads in one run. A hand dispatch has no pull request, so those names are empty.
const contextOf = (sc) => {
  const dispatch = sc.event === "workflow_dispatch";
  return {
    cancelled: false,
    "github.workflow": "duo-ui",
    "github.event_name": sc.event ?? "pull_request",
    "github.run_id": sc.runId ?? "100",
    "github.sha": "sha-of-run",
    "github.ref": dispatch ? "refs/heads/main" : "refs/pull/7/merge",
    "github.event.pull_request.number": dispatch ? null : 7,
    "github.event.pull_request.head.sha": dispatch ? null : "sha-of-pr-head",
    "github.event.pull_request.draft": dispatch ? null : sc.draft,
    "github.event.pull_request.labels.*.name": dispatch ? [] : sc.labels,
    "github.event.action": dispatch ? null : sc.action,
    "github.event.label.name": dispatch ? null : sc.labelName,
  };
};
// The boolean value of a job-level if: over one run.
const ifRuns = (cond, sc) => cond === "" || Boolean(evalExpr(cond, contextOf(sc)));

// The closed pass's if: as a tree of its terms. A term is !cancelled(), an env comparison, or a group of those
// joined by && and ||. Any other term throws, and the throw names it.
function guardTree(cond) {
  const t = ifTokens(cond);
  let i = 0;
  const peek = (k = 0) => t[i + k];
  const eat = (x) => {
    if (t[i] !== x) throw new Error(`the closed pass if: expects ${x} and finds ${t[i] ?? "the end"}`);
    i++;
  };
  const joined = (op, parts) =>
    parts.length === 1 ? parts[0] : { op, items: parts.flatMap((p) => (p.op === op ? p.items : [p])) };
  const orExpr = () => {
    const parts = [andExpr()];
    while (peek() === "||") {
      i++;
      parts.push(andExpr());
    }
    return joined("||", parts);
  };
  const andExpr = () => {
    const parts = [unary()];
    while (peek() === "&&") {
      i++;
      parts.push(unary());
    }
    return joined("&&", parts);
  };
  const unary = () => {
    if (peek() === "!" && peek(1) === "cancelled") {
      i += 2;
      eat("(");
      eat(")");
      return { op: "!cancelled" };
    }
    if (peek() === "!") {
      i++;
      return { op: "!", inner: unary() };
    }
    return primary();
  };
  const primary = () => {
    const tok = t[i++];
    if (tok === undefined) throw new Error("the closed pass if: ends before its last term");
    if (tok === "(") {
      const v = orExpr();
      eat(")");
      return v;
    }
    if (peek() === "(") {
      if (tok === "cancelled") throw new Error("the closed pass if: calls cancelled() without !, so only a cancelled job runs it");
      throw new Error(`the closed pass if: calls ${tok}(), but only !cancelled() and env reads may gate it`);
    }
    if (tok.startsWith("env.")) {
      const op = t[i++];
      if (op !== "==" && op !== "!=") throw new Error(`the closed pass if: compares ${tok} with ${op ?? "nothing"}, not == or !=`);
      if (!/^'[^']*'$/.test(t[i] ?? "")) throw new Error(`the closed pass if: compares ${tok} with ${t[i] ?? "the end"}, not a quoted string`);
      i++;
      return { op: "env" };
    }
    throw new Error(`the closed pass if: reads ${tok}, which is neither !cancelled() nor an env read`);
  };
  const tree = orExpr();
  if (i !== t.length) throw new Error(`the closed pass if: has an extra term ${t[i]}`);
  return tree;
}
const holdsCancelled = (n) =>
  n.op === "!cancelled" ||
  (n.op === "!" ? holdsCancelled(n.inner) : (n.op === "&&" || n.op === "||") && n.items.some(holdsCancelled));
// The one cause the closed pass's if: fails on, or "" when it gates every run on !cancelled() and reads env otherwise.
// Its value is then !cancelled() and an env condition, so no earlier step's outcome can change when the pass runs.
function closedGuardFault(cond) {
  if (cond === "") return "the closed pass has no if:, so GitHub's default success() skips it after a red flat pass";
  let tree;
  try {
    tree = guardTree(cond);
  } catch (e) {
    return e.message;
  }
  const conjuncts = tree.op === "&&" ? tree.items : [tree];
  if (!conjuncts.some((c) => c.op === "!cancelled")) {
    return "the closed pass if: does not require !cancelled() on every run, so a cancelled job could run it";
  }
  const nested = conjuncts.some((c) => c.op !== "!cancelled" && holdsCancelled(c));
  return nested ? "the closed pass if: puts !cancelled() inside an OR or a NOT, so it does not gate every run" : "";
}

const describe = (sc) =>
  sc.event === "workflow_dispatch" ? "event=workflow_dispatch" : `draft=${sc.draft}, labels=[${sc.labels.join(", ")}], action=${sc.action}${sc.labelName ? `, labelName=${sc.labelName}` : ""}`;

// The runs a gate must start on, and the ones it must not. A label-gated job starts on no unlabelled PR, draft or
// ready. A labeled event for another label still runs the job: the merge tool judges the newest run, so a skipped
// job hides a red one.
const DISPATCH = { event: "workflow_dispatch", draft: false, labels: [], action: "", labelName: "" };
const onPr = (draft, labels, action = "opened", labelName = "") => ({ draft, labels, action, labelName });
const DUO_GATE = {
  mustRun: [
    onPr(false, ["duo-ui"]),
    onPr(true, ["duo-ui"], "labeled", "duo-ui"),
    onPr(false, ["duo-ui", "pro-ui"], "labeled", "pro-ui"),
    DISPATCH,
  ],
  mustNotRun: [onPr(false, []), onPr(false, [], "ready_for_review"), onPr(false, ["pro-ui"]), onPr(true, [])],
};
const PRO_GATE = {
  mustRun: [
    onPr(false, ["pro-ui"]),
    onPr(false, ["pro-ui"], "labeled", "pro-ui"),
    onPr(false, ["duo-ui", "pro-ui"], "labeled", "duo-ui"),
  ],
  mustNotRun: [onPr(false, []), onPr(true, []), onPr(false, ["duo-ui"]), DISPATCH],
};
// ci-done posts on a pull request, and only when one of its jobs was due.
const DONE_GATE = {
  mustRun: [onPr(false, ["duo-ui"]), onPr(true, ["duo-ui"]), onPr(false, ["pro-ui"])],
  mustNotRun: [onPr(false, []), onPr(true, []), DISPATCH],
};
function gateResult(job, gate) {
  const cond = stripWrap(job.if);
  const bad = [];
  for (const sc of gate.mustRun) if (!ifRuns(cond, sc)) bad.push(`does not run on ${describe(sc)}`);
  for (const sc of gate.mustNotRun) if (ifRuns(cond, sc)) bad.push(`runs on ${describe(sc)}`);
  return bad.length === 0 ? pass : fail(bad[0]);
}

// Every uses: value in the workflow, with the job or step it sits in.
function usesOf(doc) {
  return jobsOf(doc).flatMap(([name, job]) => {
    const refs = typeof job.uses === "string" ? [{ where: `job ${name}`, uses: job.uses }] : [];
    stepsOf(job).forEach((s, k) => {
      if (typeof s.uses === "string") refs.push({ where: `job ${name} step ${s.name ?? k + 1}`, uses: s.uses });
    });
    return refs;
  });
}
const checkoutsOf = (doc) =>
  jobsOf(doc).flatMap(([name, job]) =>
    stepsOf(job)
      .filter((s) => typeof s.uses === "string" && s.uses.startsWith("actions/checkout@"))
      .map((step) => ({ where: `job ${name}`, step }))
  );

// The one ci-done-comment pin checks.yml names.
function checksPinOf(text) {
  if (text === null) return { error: `${CHECKS_PATH} is missing, so no ci-done-comment pin can be read` };
  let doc;
  try {
    doc = parseYaml(text);
  } catch (e) {
    return { error: `${CHECKS_PATH} does not parse in the subset: ${e.message}` };
  }
  const pins = [
    ...new Set(
      usesOf(doc)
        .map((r) => r.uses)
        .filter((u) => u.startsWith(CI_DONE_ACTION + "@"))
        .map((u) => u.slice(CI_DONE_ACTION.length + 1))
    ),
  ];
  if (pins.length !== 1) return { error: `${CHECKS_PATH} names ${pins.length} ci-done-comment pins, not one` };
  if (pins[0] !== STABLE) return { error: `${CHECKS_PATH} pins ci-done-comment at ${pins[0]}, not @${STABLE}` };
  return { pin: pins[0] };
}

// The env a step sees: the workflow's, then the job's, then the step's, so the step's value wins, as GitHub reads it.
const envOf = (wf, job, step) => {
  const out = {};
  for (const env of [wf?.env, job.env, step.env]) {
    if (isMap(env)) for (const [k, v] of Object.entries(env)) out[k] = String(v);
  }
  return out;
};

// A run text as its shell reads it, line by line: comment lines are dropped, and each $VAR or ${VAR} the env
// sets becomes its value, once. A name no env sets stays as written, so the caller can name it.
const RUN_REF = /\$\{([A-Za-z_]\w*)\}|\$([A-Za-z_]\w*)/g;
const runLines = (run) => run.split("\n").filter((l) => !/^\s*#/.test(l)).join("\n");
const runText = (run, env) =>
  runLines(run).replace(RUN_REF, (whole, braced, bare) => {
    const name = braced ?? bare;
    return Object.hasOwn(env, name) ? env[name] : whole;
  });

// The names the operands of a ci-sim.sh run command read that no env sets. Only those operands are read, so a
// name a step sets at run time, such as one read by check-results, is not named as a fault.
const unsetRunNames = (run, env) => {
  const names = [];
  for (const cmd of runLines(run).matchAll(/ci-sim\.sh\s+run\b([^\n]*)/g)) {
    for (const ref of cmd[1].matchAll(RUN_REF)) {
      const name = ref[1] ?? ref[2];
      if (!Object.hasOwn(env, name)) names.push("$" + name);
    }
  }
  return names;
};

// The check of one pass step: the step that runs make target must hold the xcodebuild pass flags.
// Its text is the workflow, job and step env and the run text, plus scripts/ci-sim.sh when the run names it.
function checkDuo(input) {
  const out = [];
  const check = (id, label, fn) => {
    let r;
    try {
      r = fn();
    } catch (e) {
      r = fail(`the check could not read its input: ${e.message}`);
    }
    out.push({ id, label, ok: r.ok, detail: r.ok ? "" : r.detail });
  };

  let wf = null;
  let wfError = "";
  if (input.workflow === null) {
    wfError = `${WORKFLOW_PATH} is missing`;
  } else {
    try {
      const doc = parseYaml(input.workflow);
      if (isMap(doc)) wf = doc;
      else wfError = `${WORKFLOW_PATH} is not a mapping`;
    } catch (e) {
      wfError = `${WORKFLOW_PATH} does not parse in the subset: ${e.message}`;
    }
  }
  const wfCheck = (id, label, fn) => check(id, label, () => (wf === null ? fail(wfError) : fn()));
  const jobOf = (name) => (isMap(wf?.jobs) && isMap(wf.jobs[name]) ? wf.jobs[name] : null);
  const jobMiss = (name) => fail(`${WORKFLOW_PATH} has no job ${name}`);

  const vars = readVars(input.makefile, ["DUO_UI_TESTS", "DUO_CLOSED_TESTS", "DUO_STACKED_TESTS"]);
  const varWords = (name) => {
    if (vars.error) return { error: vars.error };
    const v = vars.vars[name];
    if (!v || v.origin !== "file") return { error: `${name} is not set in the Makefile` };
    return { words: words(v.value) };
  };
  const flatRun = makeRun(input.makefile, ["-n", "ui-duo-flat", "UI_TEST=echo"]);
  const closedRun = makeRun(input.makefile, ["-n", "ui-duo-closed", "UI_TEST=echo"]);

  // The env of the workflow, the job and the step each hold a value a pass can inherit: make reads
  // UI_TEST from the environment, so one shared value at the top of the workflow is a valid home.
  const passText = (job, step) => {
    const parts = [];
    for (const env of [wf?.env, job.env, step.env]) if (isMap(env)) parts.push(...Object.values(env).map(String));
    const run = typeof step.run === "string" ? step.run : "";
    parts.push(run);
    if (run.includes(SCRIPT_PATH) && input.script !== null) parts.push(input.script);
    return parts.join("\n").replace(/\\\n/g, " ");
  };
  const passFlags = (text) => {
    const lines = text.split("\n").filter((l) => l.includes("xcodebuild test-without-building"));
    if (lines.length === 0) {
      return fail("no xcodebuild test-without-building command in the step, its env or scripts/ci-sim.sh");
    }
    const count = (l) => PASS_FLAGS.filter((f) => l.includes(f)).length;
    const best = lines.reduce((a, b) => (count(b) > count(a) ? b : a));
    const missing = PASS_FLAGS.filter((f) => !best.includes(f));
    return missing.length === 0
      ? pass
      : fail(`the xcodebuild test-without-building command lacks ${missing.join(", ")}`);
  };
  // A step runs the target when its run text, with each $VAR and ${VAR} read from the env, names the target.
  const stepRunning = (job, re) =>
    stepsOf(job).find((s) => typeof s.run === "string" && re.test(runText(s.run, envOf(wf, job, s))));
  // The detail when no step runs the target. It names an unset variable in a ci-sim.sh run command, when there is one.
  const noStepDetail = (jobName, job, target) => {
    const unset = [
      ...new Set(stepsOf(job).flatMap((s) => (typeof s.run === "string" ? unsetRunNames(s.run, envOf(wf, job, s)) : []))),
    ];
    const base = `no step in ${jobName} runs make ${target}`;
    return unset.length === 0 ? base : `${base}; a ci-sim.sh run command names ${unset.join(", ")}, which no env block sets`;
  };
  const passStepCheck = (jobName, re, target) => {
    const j = jobOf(jobName);
    if (j === null) return jobMiss(jobName);
    const s = stepRunning(j, re);
    if (s === undefined) return fail(noStepDetail(jobName, j, target));
    return passFlags(passText(j, s));
  };
  const runsOnXcode = (name) => {
    const j = jobOf(name);
    if (j === null) return jobMiss(name);
    if (j["runs-on"] !== XCODE) return fail(`${name} runs-on is ${show(j["runs-on"])}`);
    return pass;
  };

  // d1: the file, its triggers and its secrets.
  check("d1a", `${WORKFLOW_PATH} exists and parses in the subset`, () => (wf === null ? fail(wfError) : pass));
  wfCheck("d1b", "its triggers are pull_request and workflow_dispatch", () => {
    const keys = isMap(wf.on) ? Object.keys(wf.on) : listOf(wf.on);
    return keys.slice().sort().join() === "pull_request,workflow_dispatch"
      ? pass
      : fail(`triggers on ${keys.join(", ") || "nothing"}`);
  });
  wfCheck("d1c", "its pull_request types include opened, synchronize, reopened, ready_for_review and labeled", () => {
    const pr = isMap(wf.on) ? wf.on.pull_request : undefined;
    const types = isMap(pr) ? listOf(pr.types) : [];
    const missing = TRIGGER_TYPES.filter((t) => !types.includes(t));
    return missing.length === 0 ? pass : fail(`types lack ${missing.join(", ")}`);
  });
  wfCheck("d1d", "it names no secrets. context", () =>
    /secrets\./.test(input.workflow) ? fail(`${WORKFLOW_PATH} names secrets.`) : pass
  );

  // d2: the top-level permissions and the duo-ui job's runner and gate.
  wfCheck("d2a", "top-level permissions are contents: read and nothing else", () => {
    const p = wf.permissions;
    return isMap(p) && Object.keys(p).join() === "contents" && p.contents === "read"
      ? pass
      : fail(`permissions are ${show(p)}`);
  });
  wfCheck("d2b", `job ${DUO_JOB} runs on ${XCODE}`, () => {
    const j = jobOf(DUO_JOB);
    if (j === null) return jobMiss(DUO_JOB);
    return j["runs-on"] === XCODE ? pass : fail(`runs-on is ${show(j["runs-on"])}`);
  });
  wfCheck("d2d", `job ${DUO_JOB} runs on a hand dispatch or a PR with the duo-ui label, not on an unlabelled ready PR`, () => {
    const j = jobOf(DUO_JOB);
    if (j === null) return jobMiss(DUO_JOB);
    return gateResult(j, DUO_GATE);
  });

  // d3: DUO_CLOSED_TESTS against the test methods that call requirePose(.closed).
  check("d3a", "DUO_CLOSED_TESTS is set in the Makefile", () => {
    if (vars.error) return fail(vars.error);
    const v = vars.vars.DUO_CLOSED_TESTS;
    return v && v.origin === "file" ? pass : fail("DUO_CLOSED_TESTS is not set in the Makefile");
  });
  check("d3b", "DUO_CLOSED_TESTS equals the Duo test ids whose body calls requirePose(.closed)", () => {
    const scanned = swiftClosedIds(input.swift);
    const listed = varWords("DUO_CLOSED_TESTS");
    if (listed.error) return fail(`${listed.error}; the tests call requirePose(.closed) in: ${scanned.join(", ") || "none"}`);
    return compareSets(listed.words, scanned, "DUO_CLOSED_TESTS", "the tests");
  });

  // d4: the flags the two make targets pass to xcodebuild.
  check("d4a", "make -n ui-duo-flat runs and prints the flat pass", () => {
    if (!flatRun.ok) return fail(`make -n ui-duo-flat failed: ${flatRun.err}`);
    return flatRun.out.trim() === "" ? fail("make -n ui-duo-flat printed nothing") : pass;
  });
  check("d4b", "make -n ui-duo-flat passes -only-testing for exactly the DUO_UI_TESTS classes", () => {
    if (!flatRun.ok) return fail("make -n ui-duo-flat did not run, so it passes no flags");
    const want = varWords("DUO_UI_TESTS");
    if (want.error) return fail(want.error);
    return compareSets(flagsIn(flatRun.out, ONLY_FLAG), want.words, "the flat pass", "DUO_UI_TESTS");
  });
  // The flat pass also skips the DUO_STACKED_TESTS ids, which run in the stacked poses (st3 holds that list).
  check("d4c", "make -n ui-duo-flat passes -skip-testing for exactly the DUO_CLOSED_TESTS and DUO_STACKED_TESTS ids", () => {
    if (!flatRun.ok) return fail("make -n ui-duo-flat did not run, so it passes no flags");
    const want = varWords("DUO_CLOSED_TESTS");
    if (want.error) return fail(want.error);
    const stacked = words(vars.vars?.DUO_STACKED_TESTS?.value ?? "");
    return compareSets(flagsIn(flatRun.out, SKIP_FLAG), [...want.words, ...stacked], "the flat pass skip", "DUO_CLOSED_TESTS and DUO_STACKED_TESTS");
  });
  check("d4d", "make -n ui-duo-closed passes -only-testing for exactly the DUO_CLOSED_TESTS ids", () => {
    if (!closedRun.ok) return fail(`make -n ui-duo-closed failed: ${closedRun.err}`);
    const want = varWords("DUO_CLOSED_TESTS");
    if (want.error) return fail(want.error);
    return compareSets(flagsIn(closedRun.out, ONLY_FLAG), want.words, "the closed pass", "DUO_CLOSED_TESTS");
  });

  // d5: the pass steps, the closed pass's guard and the hinge pin.
  wfCheck("d5a", "the flat pass runs make ui-duo-flat with the xcodebuild pass flags", () =>
    passStepCheck(DUO_JOB, FLAT_RUN, "ui-duo-flat")
  );
  wfCheck("d5b", "the closed pass runs make ui-duo-closed with the xcodebuild pass flags", () =>
    passStepCheck(DUO_JOB, CLOSED_RUN, "ui-duo-closed")
  );
  wfCheck("d5c", "the closed pass's if: requires !cancelled() and reads env otherwise, so a red flat pass does not skip it", () => {
    const j = jobOf(DUO_JOB);
    if (j === null) return jobMiss(DUO_JOB);
    const s = stepRunning(j, CLOSED_RUN);
    if (s === undefined) return fail(noStepDetail(DUO_JOB, j, "ui-duo-closed"));
    const fault = closedGuardFault(stripWrap(s.if));
    return fault === "" ? pass : fail(fault);
  });
  wfCheck("d5d", `a ${DUO_JOB} step fetches ${HINGE_REPO} pinned at ${HINGE_SHA}`, () => {
    const j = jobOf(DUO_JOB);
    if (j === null) return jobMiss(DUO_JOB);
    const hit = stepsOf(j).some((s) => {
      const t = passText(j, s);
      return t.includes(HINGE_REPO) && t.includes(HINGE_SHA);
    });
    return hit ? pass : fail(`no ${DUO_JOB} step names ${HINGE_REPO} at ${HINGE_SHA}`);
  });
  wfCheck("d5e", `${PRO_A} runs make ui-a with the xcodebuild pass flags`, () =>
    passStepCheck(PRO_A, PRO_A_RUN, "ui-a")
  );
  wfCheck("d5f", `${PRO_B} runs make ui-b1 with the xcodebuild pass flags`, () =>
    passStepCheck(PRO_B, PRO_B_RUN, "ui-b1")
  );
  wfCheck("d5g", `${PRO_C} runs make ui-b2 with the xcodebuild pass flags`, () =>
    passStepCheck(PRO_C, PRO_C_RUN, "ui-b2")
  );
  wfCheck("d5h", `${PRO_D} runs make ui-b3 with the xcodebuild pass flags`, () =>
    passStepCheck(PRO_D, PRO_D_RUN, "ui-b3")
  );
  // d5i to d5k: each pro job reads its result, uploads its artifact and names its result bundle after
  // itself. Each rule runs on every pro job, and a missing job fails the rule as missing.
  const proCheck = (id, label, rule) =>
    wfCheck(id, label, () => {
      const bad = PRO_JOBS.flatMap(({ job, suffix }) => {
        const j = jobOf(job);
        return j === null ? [`${job} is missing`] : rule(j, job, suffix);
      });
      return bad.length === 0 ? pass : fail(bad.join("; "));
    });
  proCheck("d5i", "each pro job reads its result under its own job name", (j, job) => {
    const labels = stepsOf(j)
      .map((s) => (typeof s.run === "string" ? CHECK_RESULTS.exec(s.run)?.[1] : undefined))
      .filter((l) => l !== undefined);
    if (labels.length === 0) return [`${job} has no check-results step`];
    return labels.includes(job) ? [] : [`${job} reads its result as ${labels.join(", ")}`];
  });
  proCheck("d5j", "each pro job uploads its artifact under its own job name", (j, job) => {
    const up = stepsOf(j).find((s) => typeof s.uses === "string" && s.uses.startsWith(UPLOAD + "@"));
    if (up === undefined) return [`${job} has no upload-artifact step`];
    const name = isMap(up.with) ? up.with.name : undefined;
    return name === job ? [] : [`${job} uploads its artifact as ${name ?? "no name"}`];
  });
  proCheck("d5k", "each pro job names every result bundle it holds with its own suffix", (j, job, suffix) => {
    const names = stepsOf(j)
      .flatMap((s) => [s.run, ...(isMap(s.env) ? Object.values(s.env) : [])])
      .filter((v) => typeof v === "string")
      .flatMap((v) => [...v.matchAll(/([\w-]+)\.xcresult\b/g)].map((m) => m[1]));
    if (names.length === 0) return [`${job} names no result bundle`];
    const wrong = [...new Set(names.filter((n) => n !== suffix))];
    return wrong.length === 0 ? [] : [`${job} names ${wrong.join(", ")}.xcresult, not ${suffix}.xcresult`];
  });

  // d6: pins, checkout credentials and GitHub expressions in run blocks, across every job.
  wfCheck("d6a", `every claude-settings uses: is at @${STABLE}, every other uses: is pinned by a 40-hex sha`, () => {
    const refs = usesOf(wf);
    if (refs.length === 0) return fail(`${WORKFLOW_PATH} has no uses: line`);
    const bad = refs.flatMap((r) => {
      const ref = r.uses.slice(r.uses.lastIndexOf("@") + 1);
      if (r.uses.startsWith(CLAUDE_SETTINGS)) return ref === STABLE ? [] : [`${r.where} ${r.uses} is not at @${STABLE}`];
      return SHA.test(ref) ? [] : [`${r.where} ${r.uses} is not a 40-hex sha`];
    });
    return bad.length === 0 ? pass : fail(bad.join("; "));
  });
  wfCheck("d6b", "every actions/checkout step has persist-credentials: false", () => {
    const cos = checkoutsOf(wf);
    if (cos.length === 0) return fail(`${WORKFLOW_PATH} has no actions/checkout step`);
    const bad = cos.filter((c) => !(isMap(c.step.with) && c.step.with["persist-credentials"] === "false"));
    return bad.length === 0 ? pass : fail(`checkout keeps credentials in ${bad.map((c) => c.where).join(", ")}`);
  });
  wfCheck("d6c", "no run: block in any job holds a GitHub expression", () => {
    const bad = jobsOf(wf).flatMap(([name, job]) =>
      stepsOf(job)
        .filter((s) => typeof s.run === "string" && s.run.includes("${{"))
        .map(() => `job ${name}`)
    );
    return bad.length === 0 ? pass : fail(`a run: block in ${bad.join(", ")} holds a GitHub expression`);
  });

  // d7: ci-done waits on the three jobs and uses the shared action at checks.yml's pin.
  wfCheck("d7a", `${CI_DONE} needs ${DUO_JOB} and the four pro jobs`, () => {
    const j = jobOf(CI_DONE);
    if (j === null) return jobMiss(CI_DONE);
    const missing = [DUO_JOB, ...PRO_JOBS.map((p) => p.job)].filter((n) => !listOf(j.needs).includes(n));
    return missing.length === 0 ? pass : fail(`${CI_DONE} does not need ${missing.join(", ")}`);
  });
  wfCheck("d7b", `${CI_DONE} uses ${CI_DONE_ACTION} at @${STABLE}, the ref ${CHECKS_PATH} names`, () => {
    const pin = checksPinOf(input.checks);
    if (pin.error) return fail(pin.error);
    const j = jobOf(CI_DONE);
    if (j === null) return jobMiss(CI_DONE);
    const refs = stepsOf(j)
      .filter((s) => typeof s.uses === "string" && s.uses.startsWith(CI_DONE_ACTION + "@"))
      .map((s) => s.uses.slice(CI_DONE_ACTION.length + 1));
    if (refs.length === 0) return fail(`${CI_DONE} has no step that uses ${CI_DONE_ACTION}`);
    const wrong = refs.filter((r) => r !== pin.pin);
    return wrong.length === 0 ? pass : fail(`${CI_DONE} pins ${wrong.join(", ")}, not @${pin.pin}`);
  });

  wfCheck("d7c", `${CI_DONE} runs only on a pull request that carries a UI label`, () => {
    const j = jobOf(CI_DONE);
    if (j === null) return jobMiss(CI_DONE);
    return gateResult(j, DONE_GATE);
  });

  // d8: the four pro jobs.
  wfCheck("d8a", `${PRO_A} runs on ${XCODE}`, () => runsOnXcode(PRO_A));
  wfCheck("d8b", `${PRO_B} runs on ${XCODE}`, () => runsOnXcode(PRO_B));
  wfCheck("d8c", `${PRO_A} runs on the pro-ui label, never on the draft gate alone`, () => {
    const j = jobOf(PRO_A);
    if (j === null) return jobMiss(PRO_A);
    return gateResult(j, PRO_GATE);
  });
  wfCheck("d8d", `${PRO_B} runs on the pro-ui label, never on the draft gate alone`, () => {
    const j = jobOf(PRO_B);
    if (j === null) return jobMiss(PRO_B);
    return gateResult(j, PRO_GATE);
  });
  wfCheck("d8e", `${PRO_C} runs on ${XCODE}`, () => runsOnXcode(PRO_C));
  wfCheck("d8f", `${PRO_D} runs on ${XCODE}`, () => runsOnXcode(PRO_D));
  wfCheck("d8g", `${PRO_C} runs on the pro-ui label, never on the draft gate alone`, () => {
    const j = jobOf(PRO_C);
    if (j === null) return jobMiss(PRO_C);
    return gateResult(j, PRO_GATE);
  });
  wfCheck("d8h", `${PRO_D} runs on the pro-ui label, never on the draft gate alone`, () => {
    const j = jobOf(PRO_D);
    if (j === null) return jobMiss(PRO_D);
    return gateResult(j, PRO_GATE);
  });
  // d9: the concurrency group cancels older runs with the literal true, so no event's if: decides it.
  wfCheck("d9a", "concurrency.cancel-in-progress is the literal true", () => {
    const c = isMap(wf.concurrency) ? wf.concurrency["cancel-in-progress"] : undefined;
    return c === "true" ? pass : fail(`cancel-in-progress is ${show(c)}`);
  });
  wfCheck("d9b", "concurrency.group holds github.event.pull_request.draft", () => {
    const g = isMap(wf.concurrency) ? wf.concurrency.group : undefined;
    return typeof g === "string" && g.includes("github.event.pull_request.draft") ? pass : fail(`group is ${show(g)}`);
  });

  const groupOf = (sc) => interpolate(wf.concurrency?.group ?? "", contextOf(sc));
  wfCheck("d9c", "two hand dispatches and a labeled event each get their own group, and two pushes of one PR share one", () => {
    if (groupOf({ ...DISPATCH, runId: "1" }) === groupOf({ ...DISPATCH, runId: "2" })) {
      return fail("two hand dispatches share a group, so the second cancels the first");
    }
    const pr = onPr(false, ["duo-ui"]);
    const labeled = onPr(false, ["duo-ui"], "labeled", "duo-ui");
    if (groupOf({ ...labeled, runId: "1" }) === groupOf({ ...pr, runId: "2" })) {
      return fail("a labeled event shares a group with the pull request's push runs, so a label cancels one");
    }
    return groupOf({ ...pr, runId: "1" }) === groupOf({ ...pr, runId: "2" })
      ? pass
      : fail("two runs of one pull request get two groups, so a push cancels nothing");
  });
  wfCheck("d10", `the ${DUO_JOB} summary step names the head under test`, () => {
    const j = jobOf(DUO_JOB);
    if (j === null) return jobMiss(DUO_JOB);
    const s = stepsOf(j).find((x) => typeof x.run === "string" && x.run.includes("summary-head"));
    if (s === undefined) return fail(`no ${DUO_JOB} step runs summary-head`);
    const headOn = (sc) => interpolate(s.env?.HEAD_SHA ?? "", contextOf(sc));
    if (headOn(DISPATCH) !== "sha-of-run") return fail("on a hand dispatch HEAD_SHA is not github.sha");
    return headOn(onPr(false, ["duo-ui"])) === "sha-of-pr-head" ? pass : fail("on a pull request HEAD_SHA is not the PR head");
  });

  return out;
}

// ---- Live run: the repo as it stands.
function readRepo(rel) {
  try {
    return readFileSync(resolve(ROOT, rel), "utf8");
  } catch {
    return null;
  }
}
function readSwift() {
  const dir = resolve(ROOT, SWIFT_DIR);
  let names;
  try {
    names = readdirSync(dir).filter((n) => n.endsWith(".swift"));
  } catch {
    return {};
  }
  return Object.fromEntries(names.map((n) => [n, readFileSync(resolve(dir, n), "utf8")]));
}

let failures = 0;
let total = 0;
function expect(label, cond, detail = "") {
  total++;
  if (cond) {
    console.log(`ok   ${label}`);
  } else {
    failures++;
    console.log(`FAIL ${label}${detail ? `\n     ${detail}` : ""}`);
  }
}

const LIVE = {
  workflow: readRepo(WORKFLOW_PATH),
  makefile: readRepo("Makefile") ?? "",
  swift: readSwift(),
  checks: readRepo(CHECKS_PATH),
  script: readRepo(SCRIPT_PATH),
};
for (const r of checkDuo(LIVE)) expect(`${r.id} ${r.label}`, r.ok, r.detail);

// ---- Fixtures. The good set is what a correct lane writes, with the traps the readers must get right.

function mutate(src, from, to) {
  if (!src.includes(from)) throw new Error(`fixture edit did not apply: ${from.slice(0, 60)}`);
  return src.replace(from, () => to);
}
function mutateAll(src, from, to) {
  if (!src.includes(from)) throw new Error(`fixture edit did not apply: ${from.slice(0, 60)}`);
  return src.split(from).join(to);
}

const CHECKOUT_SHA = "1".repeat(40);
// A 40-hex call to a claude-settings action: the form the old rule wanted, now a negative case.
const SHA_CALL = "2".repeat(40);
const XB = "xcodebuild test-without-building -destination id=$SIM_UDID -collect-test-diagnostics never";
const FLAT_TEST = XB + " -retry-tests-on-failure -test-iterations 2 -resultBundlePath flat.xcresult";
const CLOSED_TEST = XB + " -retry-tests-on-failure -test-iterations 2 -resultBundlePath closed.xcresult";
const PRO_A_TEST = XB + " -retry-tests-on-failure -test-iterations 2 -resultBundlePath pro-a.xcresult";
const PRO_B_TEST = XB + " -retry-tests-on-failure -test-iterations 2 -resultBundlePath pro-b.xcresult";
const PRO_C_TEST = XB + " -retry-tests-on-failure -test-iterations 2 -resultBundlePath pro-c.xcresult";
const PRO_D_TEST = XB + " -retry-tests-on-failure -test-iterations 2 -resultBundlePath pro-d.xcresult";
const DUO_IF = "${{ github.event_name == 'workflow_dispatch' || contains(github.event.pull_request.labels.*.name, 'duo-ui') }}";
const PRO_IF = "${{ contains(github.event.pull_request.labels.*.name, 'pro-ui') }}";
const CLOSED_IF = "        if: ${{ !cancelled() }}";
const CHECKOUT = "      - uses: actions/checkout@" + CHECKOUT_SHA;
const HINGE_LINE = '          git -C "$RUNNER_TEMP/hinge" checkout -q ' + HINGE_SHA;

const UPLOAD_SHA = "3".repeat(40);
// One pro job. Its result is read under its job name, and its artifact is uploaded under the same name.
const proLines = (name, target, test, suffix) => [
  "  " + name + ":",
  "    if: " + PRO_IF,
  "    runs-on: xcode-27",
  "    steps:",
  CHECKOUT,
  "        with:",
  "          persist-credentials: false",
  "      - name: " + name + " pass",
  "        env:",
  "          UI_TEST: " + test,
  '        run: make ' + target + ' UI_TEST="$UI_TEST"',
  "      - name: read the " + suffix + " result",
  "        if: ${{ !cancelled() && env.SIM_UDID != '' }}",
  "        env:",
  "          RESULT_BUNDLE: ${{ runner.temp }}/results/" + suffix + ".xcresult",
  '        run: scripts/ci-sim.sh check-results "$RESULT_BUNDLE" ' + name + " nonzero",
  "      - uses: actions/upload-artifact@" + UPLOAD_SHA,
  "        with:",
  "          name: " + name,
  "          path: out/",
];

const WF_GOOD =
  [
    "name: duo-ui",
    "",
    "on:",
    "  pull_request:",
    "    types: [opened, synchronize, reopened, ready_for_review, labeled]",
    "    paths:",
    '      - "native/**"',
    "      - Makefile",
    '      - "shared/**"',
    '      - ".github/workflows/duo-ui.yml"',
    "  workflow_dispatch:",
    "",
    "permissions:",
    "  contents: read",
    "",
    "concurrency:",
    "  group: ${{ github.workflow }}-${{ github.event.action == 'labeled' && github.run_id || github.event.pull_request.number || github.run_id }}-${{ github.event.pull_request.draft }}",
    "  cancel-in-progress: true",
    "",
    "jobs:",
    "  duo-ui:",
    "    if: " + DUO_IF,
    "    runs-on: xcode-27",
    "    steps:",
    CHECKOUT,
    "        with:",
    "          persist-credentials: false",
    "      - name: Fetch hinge",
    "        run: |",
    '          git clone -q https://github.com/artemnovichkov/hinge "$RUNNER_TEMP/hinge"',
    HINGE_LINE,
    "      - name: Duo's flat pass # don't panic",
    "        env:",
    "          UI_TEST: " + FLAT_TEST,
    '        run: make ui-duo-flat UI_TEST="$UI_TEST"',
    "      - name: Closed pass",
    CLOSED_IF,
    "        env:",
    "          UI_TEST: " + CLOSED_TEST,
    '        run: make ui-duo-closed UI_TEST="$UI_TEST"',
    "      - name: record the result",
    "        env:",
    "          HEAD_SHA: ${{ github.event.pull_request.head.sha || github.sha }}",
    '        run: scripts/ci-sim.sh summary-head "Duo UI tests"',
    ...proLines(PRO_A, "ui-a", PRO_A_TEST, "pro-a"),
    ...proLines(PRO_B, "ui-b1", PRO_B_TEST, "pro-b"),
    ...proLines(PRO_C, "ui-b2", PRO_C_TEST, "pro-c"),
    ...proLines(PRO_D, "ui-b3", PRO_D_TEST, "pro-d"),
    "  ci-done:",
    "    needs: [duo-ui, pro-ui-a, pro-ui-b, pro-ui-c, pro-ui-d]",
    "    if: ${{ !cancelled() && github.event_name == 'pull_request' && (contains(github.event.pull_request.labels.*.name, 'duo-ui') || contains(github.event.pull_request.labels.*.name, 'pro-ui')) }}",
    "    runs-on: ubuntu-latest",
    "    permissions:",
    "      pull-requests: write",
    "    steps:",
    "      - uses: " + CI_DONE_ACTION + "@" + STABLE + " # tracks claude-settings stable",
    "        with:",
    "          needs: ${{ toJSON(needs) }}",
  ].join("\n") + "\n";

const CHECKS_GOOD = [
  "name: checks",
  "",
  "on:",
  "  pull_request:",
  "",
  "jobs:",
  "  ci-done:",
  "    runs-on: ubuntu-latest",
  "    steps:",
  "      - uses: " + CI_DONE_ACTION + "@" + STABLE + " # tracks claude-settings stable",
  "        with:",
  "          needs: ${{ toJSON(needs) }}",
  "",
].join("\n");

const MAKEFILE = (closedIds) =>
  [
    "UI_TEST ?= sim-test",
    "APP := Manifest",
    "NATIVE := native",
    "DUO_UI_TESTS := DuoHandUITests DuoSpreadUITests DuoShellUITests",
    "DUO_CLOSED_TESTS := " + closedIds.join(" "),
    "DUO_FLAT_ONLY := $(addprefix -only-testing:ManifestUITests/,$(DUO_UI_TESTS))",
    "DUO_FLAT_SKIP := $(addprefix -skip-testing:ManifestUITests/,$(DUO_CLOSED_TESTS))",
    "DUO_CLOSED_ONLY := $(addprefix -only-testing:ManifestUITests/,$(DUO_CLOSED_TESTS))",
    "",
    "ui-a:",
    "\tcd $(NATIVE) && $(UI_TEST) -project $(APP).xcodeproj -scheme $(APP) -derivedDataPath build CODE_SIGNING_ALLOWED=NO",
    "",
    "ui-b:",
    "\tcd $(NATIVE) && $(UI_TEST) -project $(APP).xcodeproj -scheme $(APP) -derivedDataPath build CODE_SIGNING_ALLOWED=NO",
    "",
    "ui-duo-flat:",
    "\tcd $(NATIVE) && $(UI_TEST) -project $(APP).xcodeproj -scheme $(APP) -derivedDataPath build CODE_SIGNING_ALLOWED=NO $(DUO_FLAT_ONLY) $(DUO_FLAT_SKIP)",
    "",
    "ui-duo-closed:",
    "\tcd $(NATIVE) && $(UI_TEST) -project $(APP).xcodeproj -scheme $(APP) -derivedDataPath build CODE_SIGNING_ALLOWED=NO $(DUO_CLOSED_ONLY)",
    "",
  ].join("\n");

// The ids the good Swift set names. Typed here, so a scanner that misreads a trap fails the good set.
const CLOSED_IDS = [
  "DuoShellUITests/testBracesInBody",
  "DuoShellUITests/testClosedKeepsSystemBar",
  "DuoShellUITests/testLoneQuoteInComment",
  "DuoShellUITests/testUrlBeforeRealCall",
  "DuoSpreadUITests/testClosedTallyIsOnePage",
];

const SWIFT_GOOD = {
  "DuoHandUITests.swift": [
    "import XCTest",
    "",
    "final class DuoHandUITests: XCTestCase {",
    "    func testHandShowsTwoButtons() throws {",
    '        let label = "guard app.requirePose(.closed) else { return }"',
    "        guard app.requirePose(.flat) else { return }",
    "    }",
    "}",
    "",
  ].join("\n"),
  "DuoSpreadUITests.swift": [
    "import XCTest",
    "",
    "final class DuoSpreadUITests: XCTestCase {",
    "    func testOpenSpreadIsFlat() throws {",
    "        guard app.requirePose(.flat) else { return }",
    "    }",
    "    func testClosedTallyIsOnePage() throws {",
    "        guard app.requirePose(.closed) else { return }",
    "    }",
    "}",
    "",
  ].join("\n"),
  "DuoShellUITests.swift": [
    "import XCTest",
    "",
    "final class DuoShellUITests: XCTestCase {",
    "    func testClosedKeepsSystemBar() throws {",
    "        guard app.requirePose(.closed) else { return }",
    "    }",
    "    func testBlockTextIsNotACall() throws {",
    '        let text = """',
    "        guard app.requirePose(.closed) else { return }",
    '        """',
    "        guard app.requirePose(.flat) else { return }",
    "    }",
    "    func testUrlBeforeRealCall() throws {",
    '        let url = "http://example.test"; guard app.requirePose(.closed) else { return }',
    "    }",
    "    func testLoneQuoteInComment() throws {",
    '        // he said "no',
    "        guard app.requirePose(.closed) else { return }",
    "    }",
    "    func testCommentedCall() throws {",
    "        // guard app.requirePose(.closed) else { return }",
    "        /* guard app.requirePose(.closed) else { return } */",
    "        guard app.requirePose(.flat) else { return }",
    "    }",
    "    func testBracesInBody() throws {",
    "        if true { }",
    '        let s = "}"',
    "        guard app.requirePose(.closed) else { return }",
    "    }",
    "}",
    "",
  ].join("\n"),
  "TallyUITests.swift": [
    "import XCTest",
    "",
    "final class TallyUITests: XCTestCase {",
    "    func testClosedTally() throws {",
    "        guard app.requirePose(.closed) else { return }",
    "    }",
    "}",
    "",
  ].join("\n"),
};

const SCRIPT_GOOD = [
  "#!/usr/bin/env bash",
  "# Prints the xcodebuild test command for a Duo or pro pass.",
  "test-command() {",
  '  echo "' + XB + ' -retry-tests-on-failure -test-iterations 2 -resultBundlePath $RESULT_BUNDLE"',
  "}",
  "",
].join("\n");

// Moves the flags out of the env blocks and into scripts/ci-sim.sh, as one shared command.
const viaScript = (text) =>
  text.replace(
    / {8}env:\n {10}UI_TEST: [^\n]*\n( {8}run: make \S+) UI_TEST="\$UI_TEST"/g,
    '$1 UI_TEST="$(scripts/ci-sim.sh test-command)"'
  );

const GOOD = { workflow: WF_GOOD, makefile: MAKEFILE(CLOSED_IDS), swift: SWIFT_GOOD, checks: CHECKS_GOOD, script: null };
const SCRIPT_INPUT = { ...GOOD, workflow: viaScript(WF_GOOD), script: SCRIPT_GOOD };

// One shared value in the top-level env, read by every pass through the environment. The step-level
// UI_TEST blocks move up into it.
const SHARED_TEST = XB + " -retry-tests-on-failure -test-iterations 2 -resultBundlePath $RESULT_BUNDLE";
const toWorkflowEnv = (text) =>
  text
    .replace(/ {8}env:\n {10}UI_TEST: [^\n]*\n/g, "")
    .replace("\njobs:\n", () => "\nenv:\n  UI_TEST: " + SHARED_TEST + "\n\njobs:\n");
const WF_ENV_INPUT = { ...GOOD, workflow: toWorkflowEnv(WF_GOOD) };

// The live shape: the four commands sit in the workflow env, and each pass runs one through scripts/ci-sim.sh run.
// The closed pass names its command as ${VAR}, so the braced form is read too.
const toCmdEnv = (text) => {
  let t = mutate(text, '        run: make ui-duo-flat UI_TEST="$UI_TEST"', "        run: scripts/ci-sim.sh run $DUO_FLAT_CMD");
  t = mutate(t, '        run: make ui-duo-closed UI_TEST="$UI_TEST"', "        run: scripts/ci-sim.sh run ${DUO_CLOSED_CMD}");
  t = mutate(t, '        run: make ui-a UI_TEST="$UI_TEST"', "        run: scripts/ci-sim.sh run $PRO_A_CMD");
  t = mutate(t, '        run: make ui-b1 UI_TEST="$UI_TEST"', "        run: scripts/ci-sim.sh run $PRO_B_CMD");
  t = mutate(t, '        run: make ui-b2 UI_TEST="$UI_TEST"', "        run: scripts/ci-sim.sh run $PRO_C_CMD");
  t = mutate(t, '        run: make ui-b3 UI_TEST="$UI_TEST"', "        run: scripts/ci-sim.sh run $PRO_D_CMD");
  return mutate(
    t,
    "\nenv:\n  UI_TEST: ",
    "\nenv:\n  DUO_FLAT_CMD: make ui-duo-flat\n  DUO_CLOSED_CMD: make ui-duo-closed\n  PRO_A_CMD: make ui-a\n  PRO_B_CMD: make ui-b1\n  PRO_C_CMD: make ui-b2\n  PRO_D_CMD: make ui-b3\n  UI_TEST: "
  );
};
const CMD_WF = toCmdEnv(WF_ENV_INPUT.workflow);
const CMD_INPUT = { ...GOOD, workflow: CMD_WF };
const FLAT_STEP_RUN = "        run: scripts/ci-sim.sh run $DUO_FLAT_CMD";
// Each good variant moves one thing about where the command sits or how its line reads. Each passes every check.
const jobEnvCmd = mutate(
  mutate(CMD_WF, "  DUO_CLOSED_CMD: make ui-duo-closed\n", ""),
  "    runs-on: xcode-27\n    steps:\n",
  "    runs-on: xcode-27\n    env:\n      DUO_CLOSED_CMD: make ui-duo-closed\n    steps:\n"
);
const stepEnvCmd = mutate(
  mutate(CMD_WF, "  DUO_FLAT_CMD: make ui-duo-flat\n", ""),
  FLAT_STEP_RUN,
  "        env:\n          DUO_FLAT_CMD: make ui-duo-flat\n" + FLAT_STEP_RUN
);
const quotedHashCmd = mutate(CMD_WF, FLAT_STEP_RUN, "        run: \"echo '#' && scripts/ci-sim.sh run $DUO_FLAT_CMD\"");
const apostropheCmd = mutate(
  CMD_WF,
  FLAT_STEP_RUN,
  "        run: |\n          echo don't\n          scripts/ci-sim.sh run $DUO_FLAT_CMD"
);

const methodLines = (name, pose) => [
  "    func " + name + "() throws {",
  "        guard app.requirePose(." + pose + ") else { return }",
  "    }",
];
const classFile = (cls, lines) => ["final class " + cls + ": XCTestCase {", ...lines, "}", ""].join("\n");
const EMPTY_SWIFT = {
  "DuoHandUITests.swift": classFile("DuoHandUITests", methodLines("testHandShowsTwoButtons", "flat")),
  "DuoSpreadUITests.swift": classFile("DuoSpreadUITests", methodLines("testOpenSpreadIsFlat", "flat")),
  "DuoShellUITests.swift": classFile("DuoShellUITests", methodLines("testKeepsBar", "flat")),
};
// Full size: three classes of thirty methods, and every fifth method closed.
const FULL_SWIFT = {};
const FULL_CLOSED = [];
for (const cls of ["DuoHandUITests", "DuoSpreadUITests", "DuoShellUITests"]) {
  const lines = [];
  for (let k = 0; k < 30; k++) {
    const name = "testItem" + k;
    const closed = k % 5 === 0;
    lines.push(...methodLines(name, closed ? "closed" : "flat"));
    if (closed) FULL_CLOSED.push(cls + "/" + name);
  }
  FULL_SWIFT[cls + ".swift"] = classFile(cls, lines);
}

// Mutants. Each changes one piece of the good set, and the named check must go red on it. A row's optional
// fourth field is the cause its red detail must contain.
const onWf = (from, to) => (g) => ({ ...g, workflow: mutate(g.workflow, from, to) });
// An edit that lands in one named job: from is its first match after that job's header.
const inJob = (job, from, to) => (g) => {
  const start = g.workflow.indexOf("\n  " + job + ":\n");
  const at = start < 0 ? -1 : g.workflow.indexOf(from, start);
  if (at < 0) throw new Error(`fixture edit did not apply in ${job}: ${from.slice(0, 60)}`);
  return { ...g, workflow: g.workflow.slice(0, at) + to + g.workflow.slice(at + from.length) };
};
const onMk = (from, to) => (g) => ({ ...g, makefile: mutate(g.makefile, from, to) });
const onSwift = (name, from, to) => (g) => ({ ...g, swift: { ...g.swift, [name]: mutate(g.swift[name], from, to) } });
const onChecks = (from, to) => (g) => ({ ...g, checks: mutate(g.checks, from, to) });
// Two edits at once, for a defect that moves the workflow and checks.yml together.
const onBoth = (first, second) => (g) => second(first(g));
// Edits the live-shape fixture, whose commands sit in the env. The good set is not read.
const onCmd = (from, to) => () => ({ ...CMD_INPUT, workflow: mutate(CMD_WF, from, to) });

// The job ifs with the labeled-event narrowing: a labeled event runs a job only for its own label. A
// narrowed label run skips the other job, so the newest run on a head can pass while an earlier run is red.
const DUO_IF_NARROW = "${{ (github.event_name == 'workflow_dispatch' || contains(github.event.pull_request.labels.*.name, 'duo-ui')) && (github.event.action != 'labeled' || github.event.label.name == 'duo-ui') }}";
const PRO_IF_NARROW = "${{ contains(github.event.pull_request.labels.*.name, 'pro-ui') && (github.event.action != 'labeled' || github.event.label.name == 'pro-ui') }}";
const narrowDuo = (g) => ({ ...g, workflow: mutate(g.workflow, "    if: " + DUO_IF, "    if: " + DUO_IF_NARROW) });
const narrowPro = (g) => ({ ...g, workflow: mutateAll(g.workflow, "    if: " + PRO_IF, "    if: " + PRO_IF_NARROW) });

const MUTANTS = [
  ["workflow file missing", "d1a", (g) => ({ ...g, workflow: null })],
  ["push trigger added after a comment with a lone apostrophe", "d1b", onWf("on:\n  pull_request:", "on:\n  # Don't add push here\n  push:\n    branches: [main]\n  pull_request:")],
  ["labeled type dropped", "d1c", onWf(", labeled]", "]")],
  ["a secrets. reference in a top-level env", "d1d", onWf("permissions:\n  contents: read\n", "env:\n  TOKEN: ${{ secrets.TOKEN }}\npermissions:\n  contents: read\n")],
  ["permissions add actions: write", "d2a", onWf("permissions:\n  contents: read\n", "permissions:\n  contents: read\n  actions: write\n")],
  ["duo job runs on macos", "d2b", onWf("  duo-ui:\n    if: " + DUO_IF + "\n    runs-on: xcode-27", "  duo-ui:\n    if: " + DUO_IF + "\n    runs-on: macos-15")],
  ["duo if needs the dispatch event and the label", "d2d", onWf(DUO_IF, DUO_IF.replace(" || ", " && "))],
  ["duo if keeps the ready clause", "d2d", onWf(DUO_IF, DUO_IF.replace("${{ ", "${{ !github.event.pull_request.draft || ")), "runs on draft=false, labels=[]"],
  ["duo if drops the dispatch event", "d2d", onWf(DUO_IF, DUO_IF.replace("github.event_name == 'workflow_dispatch' || ", "")), "does not run on event=workflow_dispatch"],
  ["dispatch trigger dropped", "d1b", onWf("  workflow_dispatch:\n", "")],
  ["pro-ui-a also runs on a hand dispatch", "d8c", onWf("  pro-ui-a:\n    if: " + PRO_IF, "  pro-ui-a:\n    if: " + PRO_IF.replace("${{ ", "${{ github.event_name == 'workflow_dispatch' || ")), "runs on event=workflow_dispatch"],
  ["ci-done keeps the ready clause", "d7c", onWf("&& (contains(", "&& (!github.event.pull_request.draft || contains("), "runs on draft=false, labels=[]"],
  ["the group has no run id for a dispatch", "d9c", onWf(" || github.run_id", ""), "two hand dispatches share a group"],
  ["the group takes the run id on every run", "d9c", onWf("github.event.pull_request.number || github.run_id", "github.run_id"), "two runs of one pull request get two groups"],
  ["a labeled event takes the pull request's group", "d9c", onWf("github.event.action == 'labeled' && github.run_id || ", ""), "a labeled event shares a group"],
  ["the summary reads only the PR head", "d10", onWf(" || github.sha }}", " }}"), "is not github.sha"],
  ["flat pass drops -retry-tests-on-failure", "d5a", onWf(FLAT_TEST, FLAT_TEST.replace(" -retry-tests-on-failure", ""))],
  ["closed pass drops its -resultBundlePath", "d5b", onWf(CLOSED_TEST, CLOSED_TEST.replace(" -resultBundlePath closed.xcresult", ""))],
  ["closed pass is guarded by success()", "d5c", onWf(CLOSED_IF, "        if: ${{ success() }}")],
  ["closed pass is guarded by !cancelled() and success()", "d5c", onWf(CLOSED_IF, "        if: ${{ !cancelled() && success() }}"), "calls success()"],
  ["closed pass is guarded by !cancelled() and failure()", "d5c", onWf(CLOSED_IF, "        if: ${{ !cancelled() && failure() }}"), "calls failure()"],
  ["closed pass is guarded by !cancelled() or an env read", "d5c", onWf(CLOSED_IF, "        if: ${{ !cancelled() || env.SIM_UDID != '' }}"), "does not require !cancelled()"],
  ["hinge is checked out at another sha", "d5d", onWf(HINGE_LINE, HINGE_LINE.replace(HINGE_SHA, "b".repeat(40)))],
  ["pro-ui-a pass drops -retry-tests-on-failure", "d5e", onWf(PRO_A_TEST, PRO_A_TEST.replace(" -retry-tests-on-failure", ""))],
  ["pro-ui-b pass drops -resultBundlePath", "d5f", onWf(PRO_B_TEST, PRO_B_TEST.replace(" -resultBundlePath pro-b.xcresult", ""))],
  ["checkout pinned to a tag", "d6a", onWf(CHECKOUT, "      - uses: actions/checkout@v4")],
  ["ci-done-comment pinned to a branch", "d6a", onWf("@" + STABLE, "@main"), "not at @stable"],
  ["ci-done-comment pinned to a sha", "d6a", onWf("@" + STABLE, "@" + SHA_CALL), "not at @stable"],
  ["checkout pinned to stable", "d6a", onWf(CHECKOUT, "      - uses: actions/checkout@stable"), "is not a 40-hex sha"],
  ["duo checkout keeps credentials", "d6b", onWf("persist-credentials: false", "persist-credentials: true")],
  ["pro-ui-b checkout keeps credentials", "d6b", inJob(PRO_B, "persist-credentials: false", "persist-credentials: true")],
  ["pro-ui-c checkout keeps credentials", "d6b", inJob(PRO_C, "persist-credentials: false", "persist-credentials: true")],
  ["pro-ui-d checkout keeps credentials", "d6b", inJob(PRO_D, "persist-credentials: false", "persist-credentials: true")],
  ["a run block holds a GitHub expression", "d6c", onWf('        run: make ui-duo-closed UI_TEST="$UI_TEST"', '        run: make ui-duo-closed UI_TEST="$UI_TEST" && echo "${{ github.sha }}"')],
  ["a quoted # hides a GitHub expression in a run", "d6c", onWf('        run: make ui-a UI_TEST="$UI_TEST"', '        run: make ui-a UI_TEST="$UI_TEST"\n      - name: Trap\n        run: "echo a # ${{ github.sha }}"')],
  ["a lone apostrophe does not hide a GitHub expression in a run", "d6c", onWf('        run: make ui-b1 UI_TEST="$UI_TEST"', '        run: make ui-b1 UI_TEST="$UI_TEST"\n      - name: Trap\n        run: echo don\'t ${{ github.sha }}')],
  ["a # line in a run block still holds a GitHub expression", "d6c", onWf('        run: make ui-b1 UI_TEST="$UI_TEST"', '        run: |\n          make ui-b1 UI_TEST="$UI_TEST"\n          # ${{ github.sha }}')],
  ["ci-done needs drops pro-ui-b", "d7a", onWf("    needs: [duo-ui, pro-ui-a, pro-ui-b, pro-ui-c, pro-ui-d]", "    needs: [duo-ui, pro-ui-a, pro-ui-c, pro-ui-d]"), "does not need pro-ui-b"],
  ["ci-done needs drops pro-ui-c", "d7a", onWf("    needs: [duo-ui, pro-ui-a, pro-ui-b, pro-ui-c, pro-ui-d]", "    needs: [duo-ui, pro-ui-a, pro-ui-b, pro-ui-d]"), "does not need pro-ui-c"],
  ["ci-done needs drops pro-ui-d", "d7a", onWf("    needs: [duo-ui, pro-ui-a, pro-ui-b, pro-ui-c, pro-ui-d]", "    needs: [duo-ui, pro-ui-a, pro-ui-b, pro-ui-c]"), "does not need pro-ui-d"],
  ["ci-done needs drops duo-ui", "d7a", onWf("    needs: [duo-ui, pro-ui-a, pro-ui-b, pro-ui-c, pro-ui-d]", "    needs: [pro-ui-a, pro-ui-b, pro-ui-c, pro-ui-d]"), "does not need duo-ui"],
  ["ci-done pins a sha, checks.yml names stable", "d7b", onWf(CI_DONE_ACTION + "@" + STABLE, CI_DONE_ACTION + "@" + SHA_CALL), "not @stable"],
  ["ci-done pins @main, checks.yml names stable", "d7b", onWf(CI_DONE_ACTION + "@" + STABLE, CI_DONE_ACTION + "@main"), "not @stable"],
  ["checks.yml names no ci-done-comment pin", "d7b", onChecks("      - uses: " + CI_DONE_ACTION + "@" + STABLE, "      - run: echo none")],
  ["checks.yml pins ci-done-comment at a sha", "d7b", onChecks("      - uses: " + CI_DONE_ACTION + "@" + STABLE, "      - uses: " + CI_DONE_ACTION + "@" + SHA_CALL), "not @stable"],
  ["checks.yml pins ci-done-comment at @main", "d7b", onChecks("      - uses: " + CI_DONE_ACTION + "@" + STABLE, "      - uses: " + CI_DONE_ACTION + "@main"), "not @stable"],
  ["both files pin @main", "d7b", onBoth(onWf(CI_DONE_ACTION + "@" + STABLE, CI_DONE_ACTION + "@main"), onChecks("      - uses: " + CI_DONE_ACTION + "@" + STABLE, "      - uses: " + CI_DONE_ACTION + "@main")), "not @stable"],
  ["both files pin one 40-hex sha", "d7b", onBoth(onWf(CI_DONE_ACTION + "@" + STABLE, CI_DONE_ACTION + "@" + SHA_CALL), onChecks("      - uses: " + CI_DONE_ACTION + "@" + STABLE, "      - uses: " + CI_DONE_ACTION + "@" + SHA_CALL)), "not @stable"],
  ["pro-ui-a runs on macos", "d8a", onWf("  pro-ui-a:\n    if: " + PRO_IF + "\n    runs-on: xcode-27", "  pro-ui-a:\n    if: " + PRO_IF + "\n    runs-on: macos-15")],
  ["pro-ui-b runs on macos-15", "d8b", inJob(PRO_B, "runs-on: xcode-27", "runs-on: macos-15"), "pro-ui-b runs-on is"],
  ["pro-ui-a if is the draft gate alone", "d8c", onWf("  pro-ui-a:\n    if: " + PRO_IF, "  pro-ui-a:\n    if: ${{ !github.event.pull_request.draft }}")],
  ["pro-ui-b if asks for another label", "d8d", onWf("  pro-ui-b:\n    if: " + PRO_IF, "  pro-ui-b:\n    if: ${{ contains(github.event.pull_request.labels.*.name, 'pro-ui-x') }}")],
  ["pro-ui-a job is renamed", "d8a", onWf("  pro-ui-a:\n", "  pro-ui-z:\n")],
  ["pro-ui-c runs make ui-b1, not its own ui-b2", "d5g", onWf('        run: make ui-b2 UI_TEST="$UI_TEST"', '        run: make ui-b1 UI_TEST="$UI_TEST"'), "no step in pro-ui-c runs make ui-b2"],
  ["pro-ui-d runs plain make ui-b, not ui-b3", "d5h", onWf('        run: make ui-b3 UI_TEST="$UI_TEST"', '        run: make ui-b UI_TEST="$UI_TEST"'), "no step in pro-ui-d runs make ui-b3"],
  ["pro-ui-c pass drops -retry-tests-on-failure", "d5g", onWf(PRO_C_TEST, PRO_C_TEST.replace(" -retry-tests-on-failure", "")), "lacks -retry-tests-on-failure"],
  ["pro-ui-d pass drops -resultBundlePath", "d5h", onWf(PRO_D_TEST, PRO_D_TEST.replace(" -resultBundlePath pro-d.xcresult", "")), "lacks -resultBundlePath"],
  ["pro-ui-c runs on macos-15", "d8e", onWf("  pro-ui-c:\n    if: " + PRO_IF + "\n    runs-on: xcode-27", "  pro-ui-c:\n    if: " + PRO_IF + "\n    runs-on: macos-15"), "pro-ui-c runs-on is"],
  ["pro-ui-d runs on macos-15", "d8f", inJob(PRO_D, "runs-on: xcode-27", "runs-on: macos-15"), "pro-ui-d runs-on is"],
  ["pro-ui-c if is the draft gate alone", "d8g", onWf("  pro-ui-c:\n    if: " + PRO_IF, "  pro-ui-c:\n    if: ${{ !github.event.pull_request.draft }}"), "runs on draft=false, labels=[], action=opened"],
  ["pro-ui-d if asks for another label", "d8h", onWf("  pro-ui-d:\n    if: " + PRO_IF, "  pro-ui-d:\n    if: ${{ contains(github.event.pull_request.labels.*.name, 'pro-ui-x') }}"), "does not run on draft=false, labels=[pro-ui], action=opened"],
  ["pro-ui-c reads its result under pro-ui-b", "d5i", onWf('check-results "$RESULT_BUNDLE" pro-ui-c nonzero', 'check-results "$RESULT_BUNDLE" pro-ui-b nonzero'), "pro-ui-c reads its result as pro-ui-b"],
  ["pro-ui-c uploads its artifact as pro-ui-b", "d5j", inJob(PRO_C, "          name: pro-ui-c\n", "          name: pro-ui-b\n"), "pro-ui-c uploads its artifact as pro-ui-b"],
  ["pro-ui-d names a pro-b result bundle", "d5k", onWf(PRO_D_TEST, PRO_D_TEST.replace("pro-d.xcresult", "pro-b.xcresult")), "pro-ui-d names pro-b.xcresult, not pro-d.xcresult"],
  ["DUO_CLOSED_TESTS is unset", "d3a", onMk("DUO_CLOSED_TESTS := ", "# DUO_CLOSED_TESTS := ")],
  ["DUO_CLOSED_TESTS lists a call that sits in a comment", "d3b", onMk(" DuoSpreadUITests/testClosedTallyIsOnePage", " DuoSpreadUITests/testClosedTallyIsOnePage DuoShellUITests/testCommentedCall")],
  ["DUO_CLOSED_TESTS lists a call that sits in a multi-line string", "d3b", onMk(" DuoSpreadUITests/testClosedTallyIsOnePage", " DuoSpreadUITests/testClosedTallyIsOnePage DuoShellUITests/testBlockTextIsNotACall")],
  ["a closed test loses its call in Swift", "d3b", onSwift("DuoSpreadUITests.swift", ".closed", ".flat")],
  ["the flat pass -only-testing lists part of DUO_UI_TESTS", "d4b", onMk("$(addprefix -only-testing:ManifestUITests/,$(DUO_UI_TESTS))", "$(addprefix -only-testing:ManifestUITests/,DuoHandUITests DuoSpreadUITests)")],
  ["the flat pass -skip-testing names one closed id only", "d4c", onMk("$(addprefix -skip-testing:ManifestUITests/,$(DUO_CLOSED_TESTS))", "$(addprefix -skip-testing:ManifestUITests/,DuoShellUITests/testBracesInBody)")],
  ["the closed pass -only-testing names one closed id only", "d4d", onMk("$(addprefix -only-testing:ManifestUITests/,$(DUO_CLOSED_TESTS))", "$(addprefix -only-testing:ManifestUITests/,DuoShellUITests/testBracesInBody)")],
  ["the flat target is renamed", "d4a", onMk("ui-duo-flat:", "ui-duo-flat-old:")],
  ["the flat pass's script drops -retry-tests-on-failure", "d5a", (g) => ({ ...SCRIPT_INPUT, script: mutate(SCRIPT_GOOD, " -retry-tests-on-failure", "") })],
  ["the workflow env drops -retry-tests-on-failure", "d5a", (g) => ({ ...WF_ENV_INPUT, workflow: mutate(WF_ENV_INPUT.workflow, SHARED_TEST, SHARED_TEST.replace(" -retry-tests-on-failure", "")) })],
  ["the workflow env drops its -resultBundlePath", "d5f", (g) => ({ ...WF_ENV_INPUT, workflow: mutate(WF_ENV_INPUT.workflow, " -resultBundlePath $RESULT_BUNDLE", "") })],
  // The four rows below edit the live-shape fixture. Each names its cause in the fourth field, so a crash or another failure cannot pass as the red.
  ["the env names the wrong target for the flat pass", "d5a", onCmd("  DUO_FLAT_CMD: make ui-duo-flat\n", "  DUO_FLAT_CMD: make ui-duo-closed\n"), "no step in duo-ui runs make ui-duo-flat"],
  ["the flat step names a variable no env sets", "d5a", onCmd(FLAT_STEP_RUN, "        run: scripts/ci-sim.sh run $DUO_FLAT_COMMAND"), "$DUO_FLAT_COMMAND, which no env block sets"],
  ["the env names a longer target than the flat pass", "d5a", onCmd("  DUO_FLAT_CMD: make ui-duo-flat\n", "  DUO_FLAT_CMD: make ui-duo-flat-old\n"), "no step in duo-ui runs make ui-duo-flat"],
  ["the flat command sits only on a comment line", "d5a", onCmd(FLAT_STEP_RUN, "        run: |\n          # scripts/ci-sim.sh run $DUO_FLAT_CMD\n          true"), "no step in duo-ui runs make ui-duo-flat"],
  ["labeled-event narrowing on the duo-ui if", "d2d", narrowDuo, "does not run on draft=false, labels=[duo-ui, pro-ui], action=labeled, labelName=pro-ui"],
  ["labeled-event narrowing on the pro-ui ifs", "d8c", narrowPro, "does not run on draft=false, labels=[duo-ui, pro-ui], action=labeled, labelName=duo-ui"],
  ["labeled-event narrowing on the pro-ui ifs", "d8d", narrowPro, "does not run on draft=false, labels=[duo-ui, pro-ui], action=labeled, labelName=duo-ui"],
  ["labeled-event narrowing on the pro-ui ifs", "d8g", narrowPro, "does not run on draft=false, labels=[duo-ui, pro-ui], action=labeled, labelName=duo-ui"],
  ["labeled-event narrowing on the pro-ui ifs", "d8h", narrowPro, "does not run on draft=false, labels=[duo-ui, pro-ui], action=labeled, labelName=duo-ui"],
  ["the group drops the draft state", "d9b", onWf("-${{ github.event.pull_request.draft }}", ""), "group is"],
  ["cancel-in-progress is an if: expression", "d9a", onWf("  cancel-in-progress: true", "  cancel-in-progress: ${{ github.event.action != 'labeled' }}"), "cancel-in-progress is \"${{ github.event.action != 'labeled' }}\""],
];

for (const [name, id, build, cause] of MUTANTS) {
  let res;
  try {
    res = checkDuo(build(GOOD));
  } catch (e) {
    expect(`fixture red: ${name} fails ${id}`, false, `fixture edit failed: ${e.message}`);
    continue;
  }
  const hit = res.find((r) => r.id === id);
  const caught = hit !== undefined && !hit.ok && (cause === undefined || hit.detail.includes(cause));
  const got = hit ? (hit.ok ? "passed" : hit.detail) : "no such check";
  expect(`fixture red: ${name} fails ${id}`, caught, `${id}: ${got}${cause && !caught ? `; want the cause "${cause}"` : ""}`);
  if (caught) console.log(`     named cause: ${hit.detail}`);
}

// The good set passes every check. The variants reach the empty set and the full-size set, and
// the flags moved into scripts/ci-sim.sh.
const FULL ={ ...GOOD, swift: FULL_SWIFT, makefile: MAKEFILE(FULL_CLOSED) };
const VARIANTS = [
  ["fixture good: the good set", GOOD],
  ["fixture good: the closed pass if: reads env beside !cancelled()", { ...GOOD, workflow: mutate(GOOD.workflow, CLOSED_IF, "        if: ${{ !cancelled() && env.SIM_UDID != '' }}") }],
  ["fixture good: no closed test (empty DUO_CLOSED_TESTS)", { ...GOOD, swift: EMPTY_SWIFT, makefile: MAKEFILE([]) }],
  ["fixture good: full size (90 methods, 18 closed)", FULL],
  ["fixture good: flags in scripts/ci-sim.sh", SCRIPT_INPUT],
  ["fixture good: flags in the workflow env", WF_ENV_INPUT],
  ["fixture good: commands in the workflow env, one braced", CMD_INPUT],
  ["fixture good: the closed command in the duo-ui job env", { ...GOOD, workflow: jobEnvCmd }],
  ["fixture good: the flat command in its step env", { ...GOOD, workflow: stepEnvCmd }],
  ["fixture good: a # inside quotes on the flat command line", { ...GOOD, workflow: quotedHashCmd }],
  ["fixture good: a lone apostrophe on an earlier run line", { ...GOOD, workflow: apostropheCmd }],
  ["fixture good: commands from the env, full size", { ...CMD_INPUT, swift: FULL_SWIFT, makefile: MAKEFILE(FULL_CLOSED) }],
];
for (const [name, input] of VARIANTS) {
  const bad = checkDuo(input).filter((r) => !r.ok);
  expect(name, bad.length === 0, bad.map((r) => `${r.id} (${r.detail})`).join("; "));
}

// Scanner cases. Each names the closed ids its Swift text must produce.
const scanCase = (body) => ({
  "DuoScanUITests.swift": ["final class DuoScanUITests: XCTestCase {", ...body, "}", ""].join("\n"),
});
const SCAN_CASES = [
  ["a comment opener inside a string keeps the real call after it", scanCase(["    func testA() throws {", '        let u = "http://x"; guard app.requirePose(.closed) else { return }', "    }"]), ["DuoScanUITests/testA"]],
  ["a call inside a multi-line string is not a call", scanCase(["    func testB() throws {", '        let t = """', "        guard app.requirePose(.closed) else { return }", '        """', "    }"]), []],
  ["a lone quote in a comment opens no string", scanCase(["    func testC() throws {", '        // he said "no', "        guard app.requirePose(.closed) else { return }", "    }"]), ["DuoScanUITests/testC"]],
  ["a call inside a nested block comment is not a call", scanCase(["    func testD() throws {", "        /* outer /* inner */ guard app.requirePose(.closed) else { return } */", "    }"]), []],
  ["a brace inside a string does not end the body early", scanCase(["    func testE() throws {", '        let s = "}"', "        guard app.requirePose(.closed) else { return }", "    }"]), ["DuoScanUITests/testE"]],
  ["a call belongs to the method that holds it", scanCase(["    func testF() throws {", "        guard app.requirePose(.flat) else { return }", "    }", "    func testG() throws {", "        guard app.requirePose(.closed) else { return }", "    }"]), ["DuoScanUITests/testG"]],
  ["a non-Duo file is outside the scan", { "TallyUITests.swift": "final class TallyUITests: XCTestCase {\n    func testH() throws {\n        guard app.requirePose(.closed) else { return }\n    }\n}\n" }, []],
];
for (const [name, files, want] of SCAN_CASES) {
  const got = swiftClosedIds(files);
  expect(
    `scanner: ${name}`,
    JSON.stringify([...got].sort()) === JSON.stringify([...want].sort()),
    `got ${JSON.stringify(got)}, want ${JSON.stringify(want)}`
  );
}

// kr5 and kr6, the known-red flag. duo-ui.yml sets KNOWN_RED=1 on all four pro commands, so each pro shard skips the
// listed ids, and no other workflow line names KNOWN_RED. The owner's answer is page item 133, option a, 2026-11-28 21:53 CST.
{
  const KNOWN_RED_CMDS = { PRO_A_CMD: "ui-a", PRO_B_CMD: "ui-b1", PRO_C_CMD: "ui-b2", PRO_D_CMD: "ui-b3" };
  const duoText = readRepo(WORKFLOW_PATH) ?? "";
  const cmdValue = (name) => {
    const m = new RegExp(`^\\s*${name}:[ \\t]*(.*?)[ \\t]*$`, "m").exec(duoText);
    return m ? words(m[1]).join(" ") : undefined;
  };
  const bad5 = Object.entries(KNOWN_RED_CMDS).filter(([name, target]) => {
    const v = cmdValue(name);
    return v !== `make ${target} KNOWN_RED=1` && v !== `make KNOWN_RED=1 ${target}`;
  });
  expect(
    "kr5 duo-ui.yml sets KNOWN_RED=1 on PRO_A_CMD, PRO_B_CMD, PRO_C_CMD and PRO_D_CMD",
    bad5.length === 0,
    bad5.map(([name, target]) => `${name} is "${cmdValue(name) ?? "unset"}", want make ${target} KNOWN_RED=1`).join("; ")
  );
  const dir = resolve(ROOT, ".github/workflows");
  const stray = [];
  for (const file of readdirSync(dir).filter((n) => n.endsWith(".yml"))) {
    readFileSync(resolve(dir, file), "utf8")
      .split("\n")
      .forEach((line, i) => {
        if (!line.includes("KNOWN_RED") || /^\s*#/.test(line)) return;
        const pro = file === "duo-ui.yml" && /^\s*PRO_(A|B|C|D)_CMD:/.test(line);
        if (!pro) stray.push(`${file}:${i + 1}`);
      });
  }
  expect(
    "kr6 KNOWN_RED appears on no workflow line but the PRO_A, PRO_B, PRO_C and PRO_D command lines of duo-ui.yml",
    stray.length === 0,
    `KNOWN_RED outside those lines at ${stray.join(", ")}`
  );
}

// The workflow reader keeps a quoted # and a lone apostrophe as text, and keeps a comment-looking
// line inside a block scalar.
const tryParse = (text) => {
  try {
    return parseYaml(text);
  } catch (e) {
    return { error: e.message };
  }
};
{
  const doc = tryParse('k: "a # b"\n');
  expect("yaml: a quoted # is not a comment", doc.k === "a # b", `got ${show(doc.k)}`);
}
{
  const doc = tryParse("k: Duo's pass # don't panic\n");
  expect("yaml: a lone apostrophe in a plain scalar is text, and the # after a space is a comment", doc.k === "Duo's pass", `got ${show(doc.k)}`);
}
{
  const doc = tryParse("run: |\n  echo ok\n  # ${{ github.sha }}\n");
  expect("yaml: a # line inside a block scalar stays in its text", String(doc.run).includes("# ${{ github.sha }}"), `got ${show(doc.run)}`);
}

// The stacked poses (decision duo-card-in-hand, item 28): laptop (hinge half) and held tall (hinge open), each turned so
// the window is 669 x 951 pt. The two give one window, so one list of tests runs once in each pose. The list is empty
// until the Swift tests exist, and st3 goes red when a test calls requirePose(.stacked) and the list lacks it. Live files only.
//   st1  make -n ui-duo-stacked passes -only-testing for exactly the DUO_STACKED_TESTS ids;
//   st3  DUO_STACKED_TESTS lists exactly the Duo test methods that call requirePose(.stacked);
//   st4  for each pose, duo-ui runs make ui-duo-stacked with the xcodebuild pass flags after scripts/ci-sim.sh pose <pose>;
//   st5  the script's laptop arm half-opens the hinge and its tall arm opens it flat, and each sets an orientation;
//   st6  duo-ui reads each pose's result as an exact count, exact:$DUO_STACKED_EXPECTED;
//   st7  scripts/ci-sim.sh duo-counts writes DUO_STACKED_EXPECTED to GITHUB_ENV, the count st6 names.
{
  const STACKED_CALL = /\brequirePose\s*\(\s*\.stacked\s*\)/;
  const STACKED_RUN = /\bmake\s+ui-duo-stacked(?![\w-])/;
  const POSES = [["laptop", "half"], ["tall", "open"]];
  const mk = readRepo("Makefile") ?? "";
  const listed = words(readVars(mk, ["DUO_STACKED_TESTS"]).vars?.DUO_STACKED_TESTS?.value ?? "");
  const run = makeRun(mk, ["-n", "ui-duo-stacked", "UI_TEST=echo"]);
  const only = run.ok ? compareSets(flagsIn(run.out, ONLY_FLAG), listed, "the stacked pass", "DUO_STACKED_TESTS") : null;
  expect("st1 make -n ui-duo-stacked passes -only-testing for exactly the DUO_STACKED_TESTS ids", run.ok && only.ok, !run.ok ? `make -n ui-duo-stacked failed: ${run.err}` : only.detail);

  const same = compareSets(listed, swiftIdsCalling(readSwift(), STACKED_CALL), "DUO_STACKED_TESTS", "the tests");
  expect("st3 DUO_STACKED_TESTS lists exactly the Duo tests that call requirePose(.stacked)", same.ok, same.detail);

  const doc = tryParse(readRepo(WORKFLOW_PATH) ?? "");
  const duo = doc && !doc.error && isMap(doc.jobs) && isMap(doc.jobs[DUO_JOB]) ? doc.jobs[DUO_JOB] : null;
  const steps = duo ? stepsOf(duo) : [];
  const textOf = (s) => (typeof s.run === "string" ? runText(s.run, envOf(doc, duo, s)) : "");
  const script = readRepo(SCRIPT_PATH) ?? "";
  for (const [pose, hinge] of POSES) {
    const at = steps.findIndex((s) => new RegExp(`\\bscripts/ci-sim\\.sh\\s+pose\\s+${pose}\\b`).test(textOf(s)));
    // The pass is the first stacked run after the pose step, with no other pose step between them.
    const next = at < 0 ? undefined : steps.slice(at + 1).find((s) => STACKED_RUN.test(textOf(s)) || /\bci-sim\.sh\s+pose\b/.test(textOf(s)));
    const passText = next && STACKED_RUN.test(textOf(next)) ? [Object.values(envOf(doc, duo, next)).join("\n"), next.run].join("\n") : "";
    const flagged = passText.split("\n").some((l) => l.includes("xcodebuild test-without-building") && PASS_FLAGS.every((f) => l.includes(f)));
    expect(
      `st4 duo-ui runs make ui-duo-stacked with the xcodebuild pass flags after the ${pose} pose step`,
      flagged,
      at < 0 ? `no ${DUO_JOB} step runs scripts/ci-sim.sh pose ${pose}` : passText === "" ? `no make ui-duo-stacked step follows the ${pose} pose step` : "the stacked pass lacks the xcodebuild pass flags"
    );
    const arm = new RegExp(`^\\s*${pose}\\)([^\\n]*?);;`, "m").exec(script);
    expect(
      `st5 ${SCRIPT_PATH} pose ${pose} runs hinge ${hinge} and sets an orientation`,
      arm !== null && new RegExp(`\\bhinge_do\\s+${hinge}\\b`).test(arm[1]) && /\bhinge_do\s+orient\s+\S/.test(arm[1]),
      arm === null ? `${SCRIPT_PATH} pose has no ${pose} arm` : `the ${pose} arm does not run hinge ${hinge} and hinge orient`
    );
    const read = new RegExp(`check-results\\s+"\\$RESULT_BUNDLE"\\s+duo-${pose}\\s+"?exact:\\$\\{?DUO_STACKED_EXPECTED\\b`);
    expect(`st6 duo-ui reads the ${pose} result as exact:$DUO_STACKED_EXPECTED`, steps.some((s) => read.test(typeof s.run === "string" ? s.run : "")), `no ${DUO_JOB} step reads duo-${pose} with that exact count`);
  }
  const counts = /^duo_counts\(\) \{([\s\S]*?)^\}/m.exec(script);
  expect(
    "st7 scripts/ci-sim.sh duo-counts writes DUO_STACKED_EXPECTED to GITHUB_ENV",
    counts !== null && /\becho\s+"DUO_STACKED_EXPECTED=/.test(counts[1]),
    counts === null ? `${SCRIPT_PATH} has no duo_counts function` : "duo_counts does not write DUO_STACKED_EXPECTED"
  );
}

// The split of the duo-ui job over parts. The matrix is the one home of the number of parts.
{
  const MAX_PARTS = 8;
  const mk = readRepo("Makefile") ?? "";
  const doc = tryParse(readRepo(WORKFLOW_PATH) ?? "");
  const duo = doc && !doc.error && isMap(doc.jobs) && isMap(doc.jobs[DUO_JOB]) ? doc.jobs[DUO_JOB] : {};
  const matrix = listOf(duo.strategy?.matrix?.part).map(Number);
  const total = matrix.length;

  // Every test method of a Duo*UITests class or extension, in any UI test file, read without the Makefile's scan.
  const swift = readSwift();
  const want = [];
  for (const name of Object.keys(swift).sort()) {
    const code = swiftCode(swift[name]);
    const owners = [...code.matchAll(/\b(?:class|extension)\s+(?!(?:func|var)\b)(\w+)/g)];
    for (const m of code.matchAll(TEST_FUNC)) {
      const owner = owners.filter((c) => c.index < m.index).pop()?.[1] ?? "?";
      if (DUO_FILE.test(`${owner}.swift`)) want.push(`${owner}/${m[1]}`);
    }
  }

  // The ids each part's three passes would run, as make selects them. A pass with no id prints no flag.
  const partsOf = (makefile, n) =>
    Array.from({ length: n }, (_, i) =>
      ["ui-duo-flat", "ui-duo-closed", "ui-duo-stacked"].flatMap((target) => {
        const r = makeRun(makefile, ["-n", target, "UI_TEST=echo", `DUO_PART=${i + 1}`, `DUO_PARTS=${n}`]);
        if (!r.ok) throw new Error(`make -n ${target} failed: ${r.err}`);
        return flagsIn(r.out, ONLY_FLAG);
      })
    );
  const splitFaults = (parts) => {
    const faults = [];
    const where = new Map();
    parts.forEach((ids, i) => {
      if (ids.length === 0) faults.push(`part ${i + 1} selects no test`);
      for (const id of ids) where.set(id, [...(where.get(id) ?? []), i + 1]);
    });
    for (const id of want) if (!where.has(id)) faults.push(`${id} is in no part`);
    for (const [id, at] of where) {
      if (at.length > 1) faults.push(`${id} is in two parts or twice (${at.join(", ")})`);
      if (!want.includes(id)) faults.push(`${id} is no Duo test`);
    }
    return faults;
  };
  const live = want.length > 0 && total > 0 ? splitFaults(partsOf(mk, total)) : ["no Duo test or no matrix"];
  expect(`sp1 each of ${want.length} Duo tests is in exactly one of ${total} parts, and each part selects a test`, live.length === 0, live.slice(0, 5).join("; "));
  // Seen red: each mutant of the live Makefile breaks the split one way.
  const SELECT = "'n > 0 && (NR - 1) % n == p - 1'";
  for (const [name, to, parts, cause] of [
    ["a test in no part", "'n > 0 && NR > 1 && (NR - 1) % n == p - 1'", total, "is in no part"],
    ["a test in two parts", "'n > 0 && ((NR - 1) % n == p - 1 || NR == 1)'", total, "is in two parts"],
    ["a part with no test", SELECT, want.length + 1, `part ${want.length + 1} selects no test`],
  ]) {
    let faults = [];
    try {
      faults = splitFaults(partsOf(mk.replace(SELECT, () => to), parts));
      if (!mk.includes(SELECT)) faults = ["the mutant did not apply"];
    } catch (e) {
      faults = [`could not run: ${e.message}`];
    }
    const hit = faults.find((f) => f.includes(cause));
    expect(`sp1 goes red on ${name}`, hit !== undefined, `want "${cause}", got ${faults.slice(0, 3).join("; ") || "no fault"}`);
    if (hit) console.log(`     named cause: ${hit}`);
  }

  // The expected counts, and so the skipped passes, come from duo-part-list. It names what each pass would run.
  const listFaults = (makefile) => {
    const faults = [];
    for (let i = 1; i <= total; i++) {
      for (const pose of ["flat", "closed", "stacked"]) {
        const args = [`DUO_PART=${i}`, `DUO_PARTS=${total}`];
        const list = makeRun(makefile, ["-s", "duo-part-list", `POSE=${pose}`, ...args]);
        const pass = makeRun(makefile, ["-n", `ui-duo-${pose}`, "UI_TEST=echo", ...args]);
        if (!list.ok || !pass.ok) throw new Error(`make failed: ${list.err || pass.err}`);
        const same = compareSets(words(list.out), flagsIn(pass.out, ONLY_FLAG), "duo-part-list", "the pass");
        if (!same.ok) faults.push(`part ${i} ${pose}: ${same.detail}`);
      }
    }
    return faults;
  };
  const listed = total > 0 ? listFaults(mk) : ["no matrix"];
  expect("sp5 duo-part-list names, for each part and pose, the ids that pose's pass runs", listed.length === 0, listed.slice(0, 3).join("; "));
  const CLOSED_POSE = "$(filter closed,$(POSE))";
  const mistyped = mk.includes(CLOSED_POSE) && total > 0 ? listFaults(mk.replace(CLOSED_POSE, () => "$(filter close,$(POSE))")) : [];
  expect("sp5 goes red on a list that drops the closed ids", mistyped.some((f) => f.includes("closed:")), mistyped.slice(0, 2).join("; ") || "no fault");

  // A real run, not -n: the stop is a recipe line. UI_TEST=: runs no test.
  const none = makeRun(mk, ["ui-duo-flat", "UI_TEST=:", `DUO_PART=${want.length + 1}`, `DUO_PARTS=${want.length + 1}`]);
  expect("sp6 a pass that selects no test stops make", !none.ok && none.out.includes("no test selected"), none.ok ? "make ui-duo-flat passed with no test" : none.err);

  const env = isMap(duo.env) ? duo.env : {};
  const upload = stepsOf(duo).find((s) => String(s.uses ?? "").startsWith(`${UPLOAD}@`));
  const shape = [
    [total >= 1 && total <= MAX_PARTS && matrix.every((v, i) => v === i + 1), `matrix.part is ${show(matrix)}, want 1 to at most ${MAX_PARTS} in order`],
    [String(duo.strategy?.["fail-fast"]) === "false", "strategy.fail-fast is not false, so one red part cancels the others"],
    [env.DUO_PART === "${{ matrix.part }}", "the job env DUO_PART is not ${{ matrix.part }}"],
    [env.DUO_PARTS === "${{ strategy.job-total }}", "the job env DUO_PARTS is not ${{ strategy.job-total }}"],
    [upload?.with?.name === "duo-ui-${{ matrix.part }}", "the artifact name does not carry matrix.part, so the parts collide"],
  ].filter(([ok]) => !ok);
  expect("sp2 the duo-ui matrix, its env and its artifact name give each part one job", shape.length === 0, shape.map(([, d]) => d).join("; "));

  const ungated = stepsOf(duo)
    .map((s) => [typeof s.run === "string" ? runText(s.run, envOf(doc, duo, s)) : "", String(s.if ?? "")])
    .filter(([run, cond]) => (/\bui-duo-closed\b|duo-closed /.test(run) && !cond.includes("env.DUO_CLOSED_EXPECTED != '0'")) || (/\bui-duo-stacked\b|duo-(laptop|tall) /.test(run) && !cond.includes("env.DUO_STACKED_EXPECTED != '0'")));
  expect("sp3 a part with no closed or stacked test skips those passes", ungated.length === 0, `ungated: ${ungated.map(([run]) => run.trim()).join("; ")}`);

  const script = readRepo(SCRIPT_PATH) ?? "";
  expect(
    "sp4 duo-counts reads the part's own ids for each pose",
    script.includes('$DUO_PART_LIST_CMD POSE="$pose"') && /for pose in flat closed stacked; do/.test(script) && /^\s*DUO_PART_LIST_CMD: make -s duo-part-list$/m.test(readRepo(WORKFLOW_PATH) ?? ""),
    "duo-counts does not count from make -s duo-part-list"
  );
}

// ---- pose closed, run for real. The fake hinge holds the angle and the active display in files. MODE names what
// goes wrong:
//   healthy     nothing
//   until-boot  each close leaves the inner display active, until xcrun boots the simulator
//   never       each close leaves the inner display active
//   no-angle    each close leaves the angle at 180 and the inner display active
//   boot-fails  as until-boot, and xcrun simctl boot exits 1
const UDID = "FAKE-UDID-1234";
const FAKE_HINGE = `#!/usr/bin/env bash
echo "hinge $*" >> "$FIX/calls"
shift 2
case "$1" in
  close)
    echo 0 > "$FIX/angle"; stuck=0
    case "$MODE" in
      until-boot|boot-fails) [ ! -f "$FIX/booted" ] && stuck=1 ;;
      never) stuck=1 ;;
      no-angle) stuck=1; echo 180 > "$FIX/angle" ;;
    esac
    if [ "$stuck" = 1 ]; then echo LCD-1 > "$FIX/display"; else echo LCD > "$FIX/display"; fi ;;
  open) echo 180 > "$FIX/angle"; echo LCD-1 > "$FIX/display" ;;
  posture)
    r=$(( $(cat "$FIX/reads") + 1 )); echo "$r" > "$FIX/reads"
    line="{\\"angle\\": $(cat "$FIX/angle"), \\"orientation\\": \\"portrait\\", \\"activeDisplay\\": \\"$(cat "$FIX/display")\\", \\"read\\": $r}"
    [ "\${2:-}" != --json ] || echo "$line" > "$FIX/last-read"
    echo "$line" ;;
esac
`;
const FAKE_XCRUN = `#!/usr/bin/env bash
echo "xcrun $*" >> "$FIX/calls"
if [ "$1 $2" = "simctl boot" ]; then [ "$MODE" != boot-fails ] || exit 1; : > "$FIX/booted"; echo 180 > "$FIX/angle"; echo LCD-1 > "$FIX/display"; fi
`;
// The three values pose sources from claude-settings bin/duo-fold. CI holds no checkout of that repo to copy it from.
const FAKE_DUO_FOLD = `DUO_FOLD_TOLERANCE="0.5"
DUO_FOLD_HALF_TOLERANCE="10"
DUO_FOLD_ANGLE_RE='^[[:blank:]]*(-?[0-9]+(\\.[0-9]+)?)[[:blank:]]*$'
`;

function poseClosed(mode) {
  const fix = tempDir(`pose-${mode}`);
  const put = (rel, text, exec = false) => {
    const path = resolve(fix, rel);
    mkdirSync(dirname(path), { recursive: true });
    writeFileSync(path, text);
    if (exec) chmodSync(path, 0o755);
    return path;
  };
  // The script is copied so that its out/ folder lands in the fixture.
  const script = put("repo/scripts/ci-sim.sh", "", true);
  copyFileSync(resolve(ROOT, SCRIPT_PATH), script);
  put("work/_actions/swlshiv/claude-settings/stable/bin/duo-fold", FAKE_DUO_FOLD);
  const hinge = put("bin/hinge", FAKE_HINGE, true);
  put("bin/xcrun", FAKE_XCRUN, true);
  put("bin/sleep", "#!/usr/bin/env bash\n", true);
  for (const [name, text] of [["calls", ""], ["reads", "0"], ["angle", "180"], ["display", "LCD-1"], ["last-read", ""]]) put(name, `${text}\n`);
  const env = {
    PATH: `${resolve(fix, "bin")}:${process.env.PATH}`,
    FIX: fix,
    MODE: mode,
    GITHUB_ACTIONS: "true",
    RUNNER_TEMP: resolve(fix, "temp"),
    RUNNER_WORKSPACE: resolve(fix, "work/repo"),
    HINGE: hinge,
    SIM_UDID: UDID,
  };
  // The timeout is a hang guard only: a run takes seconds.
  const r = spawnSync("bash", [script, "pose", "closed"], { env, encoding: "utf8", timeout: 300000 });
  const calls = readFileSync(resolve(fix, "calls"), "utf8").split("\n").filter((l) => l !== "");
  const text = `${r.stdout}${r.stderr}`;
  return {
    status: r.status,
    stderr: r.stderr ?? "",
    calls,
    warnings: text.split("\n").filter((l) => l.startsWith("ci-sim: warning:")),
    display: readFileSync(resolve(fix, "display"), "utf8").trim(),
    lastRead: readFileSync(resolve(fix, "last-read"), "utf8").trim(),
    tail: text.trim().split("\n").slice(-2).join(" | "),
    root: resolve(fix, "repo"),
  };
}

const move = (verb) => `hinge -d ${UDID} ${verb}`;
const MOVE = new RegExp(`^hinge -d ${UDID} (open|close)$`);
const READ = move("posture --json");
const movesIn = (calls) => calls.map((c) => MOVE.exec(c)?.[1]).filter(Boolean);
const simctlIn = (calls) => calls.filter((c) => /^xcrun simctl (shutdown|boot|bootstatus) /.test(c)).map((c) => c.replace(/ -b$/, ""));
const RESTART = ["shutdown", "boot", "bootstatus"].map((v) => `xcrun simctl ${v} ${UDID}`);
// The moves before the shutdown and after the bootstatus, so a close inside the restart shows in neither.
function aroundRestart(calls) {
  const down = calls.indexOf(`xcrun simctl shutdown ${UDID}`);
  const ready = calls.findIndex((c) => c.startsWith(`xcrun simctl bootstatus ${UDID}`));
  const before = movesIn(down < 0 ? calls : calls.slice(0, down)).join(" ");
  const after = ready < 0 ? "" : movesIn(calls.slice(ready)).join(" ");
  return { ok: down >= 0 && before === "close" && after === "close" && movesIn(calls).length === 2, text: `moves ${movesIn(calls).join(" ")}; before the shutdown "${before}", after the bootstatus "${after}"` };
}
const failed = (r) => typeof r.status === "number" && r.status !== 0;
// The script's failure line holds the last posture the fake hinge answered.
const holdsLastRead = (r, field) => r.lastRead.includes(field) && r.stderr.includes(`last read: ${r.lastRead}`);
const readDetail = (r) => `last read ${r.lastRead}; stderr ends ${r.stderr.trim().split("\n").slice(-1)}`;

{
  const r = poseClosed("healthy");
  const shot = (display, side) => `xcrun simctl io ${UDID} screenshot --display=${display} ${r.root}/out/pose/closed-${side}.png`;
  const want = [move("close"), READ, move("posture"), move("get"), shot("LCD", "outer"), shot("LCD-1", "inner")];
  expect("pc1 a healthy closed pose exits 0", r.status === 0, `exit ${r.status}: ${r.tail}`);
  expect("pc1 a healthy closed pose closes once, never opens and makes no more calls than these", JSON.stringify(r.calls) === JSON.stringify(want), `calls ${show(r.calls)}`);
  expect("pc1 a healthy closed pose warns of nothing", r.warnings.length === 0, r.warnings.join(" | "));
}
{
  const r = poseClosed("until-boot");
  const moves = aroundRestart(r.calls);
  expect("pc2 a first close that only a restart frees does not fail the job", r.status === 0, `exit ${r.status}: ${r.tail}`);
  expect("pc2 it shuts down, boots and waits for the job's own simulator, by UDID, once each", JSON.stringify(simctlIn(r.calls)) === JSON.stringify(RESTART), `simctl calls ${show(simctlIn(r.calls))}`);
  expect("pc2 it closes once before the restart and once after it, never opens, and ends on the outer display", moves.ok && r.display === "LCD", `${moves.text}, display ${r.display}`);
  expect("pc2 the restart prints one ci-sim warning line", r.warnings.length === 1, `${r.warnings.length} warning lines: ${r.warnings.join(" | ")}`);
}
{
  const r = poseClosed("never");
  const moves = aroundRestart(r.calls);
  expect("pc3 a close that the restart does not free fails the job", failed(r), `exit ${r.status}: ${r.tail}`);
  expect("pc3 it restarts the simulator once and closes once after it, with no open", JSON.stringify(simctlIn(r.calls)) === JSON.stringify(RESTART) && moves.ok, `simctl calls ${show(simctlIn(r.calls))}; ${moves.text}`);
  expect("pc3 the failure message holds the last read", holdsLastRead(r, '"activeDisplay": "LCD-1"'), readDetail(r));
}
{
  const r = poseClosed("no-angle");
  const moves = aroundRestart(r.calls);
  expect("pc4 an angle that is never reached fails the job", failed(r), `exit ${r.status}: ${r.tail}`);
  expect("pc4 a missed angle restarts the simulator once and closes once more first", JSON.stringify(simctlIn(r.calls)) === JSON.stringify(RESTART) && moves.ok, `simctl calls ${show(simctlIn(r.calls))}; ${moves.text}`);
  expect("pc4 the failure message holds the last read, with the missed angle", holdsLastRead(r, '"angle": 180'), readDetail(r));
}
{
  const r = poseClosed("boot-fails");
  expect("pc5 a restart command that fails fails the job", failed(r), `exit ${r.status}: ${r.tail}`);
  expect("pc5 it closes once before the failed restart and never after it", movesIn(r.calls).join(" ") === "close" && r.calls.includes(`xcrun simctl boot ${UDID}`), `moves ${movesIn(r.calls).join(" ")}; simctl calls ${show(simctlIn(r.calls))}`);
  expect("pc5 the failure message names the simulator and holds the last read", r.stderr.includes(UDID) && holdsLastRead(r, '"activeDisplay": "LCD-1"'), readDetail(r));
}

if (failures) {
  console.log(failLine(failures, total));
  process.exit(1);
}
console.log("duo-ui-wiring: all green");
