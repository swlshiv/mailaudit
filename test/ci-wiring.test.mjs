// Cases for the CI wiring of the all-jobs-passed rollup and its required check.
//
// The rollup is the one check branch protection requires, so it must report on
// every run that should pass. These checks read .github/workflows/checks.yml and
// .github/stamp.json. They prove:
//   0  the workflow file is readable and parses in the indentation subset;
//   1  the rollup job exists with no name key, so its check name is its id;
//   2  its job-level if: is exactly always() && (github.event_name == 'merge_group' || !github.event.pull_request.draft);
//   3a its step pins the shared action at @stable;
//   3b its with: needs is ${{ toJSON(needs) }};
//   3c every claude-settings pin in the file names @stable, and checks.yml has one ste-lint
//      uses: at @stable;
//   4  its needs are every other job except ci-done and milestone-proof (staged, see i2);
//   5  no job it needs has a job-level if: with github.event_name or .outputs.;
//   6  the stamp's merge.requiredChecks is exactly ["all-jobs-passed"];
//   7  every job, ci-done included, has !github.event.pull_request.draft in its
//      job-level if:, so a draft starts no runner;
//   8  the screens job needs scope, and its job-level if: reads no .outputs.
//   9  ci-alarm.yml triggers are schedule (one cron, after checks.yml's nightly cron)
//      and workflow_dispatch, nothing else;
//  10  its permissions are exactly actions: read, contents: read and issues: write,
//      at job or workflow level;
//  10b its top-level permissions are read-only, so issues: write sits on the job;
//  11  its one job has one step, which uses the shared ci-alarm action at @stable, with no
//      checkout;
//  12  every claude-settings pin in every .github/workflows/*.yml names @stable, read from the
//      repo, so a workflow added later is covered too.
//  13  checks.yml has a job mutation-report, which runs the shared mutation report;
//  14  its step uses the shared action at @stable with profile: mailaudit;
//  15  its checkout has fetch-depth: 0 and persist-credentials: false;
//  16  an actions/setup-node step that reads .tool-versions runs before the action, and
//      .tool-versions names a node version;
//  17  its job-level if: is only the draft guard;
//  19  ci-done needs mutation-report. The rollup's needs are assertion 4, which already requires
//      every job it does not exclude, so the job's place in the rollup is not checked twice;
//  20  .github/known-defects.json is a readable, non-empty list;
//  21  every defect has id, name, file, old, new, argv and classify;
//  22  every defect's classify is fail_line;
//  23  every defect's id starts with a 7+ hex short hash of a commit in history. A shallow clone
//      cannot read that history, so the check is unknown there, and an unknown read is red in CI
//      (decision ci-unknown-is-red);
//  24  every defect's file is in the repo. This one is outside the brief.
//  25  the ship job of testflight.yml has one actions/checkout step, and its with: ref is
//      ${{ github.ref }}, so a run queued behind a merge checks out the branch tip at run start.
//  26 to 34 read the signing identity in testflight.yml's ship job. Each names one cause per failure:
//  26  one step named "Import the signing identity" runs before Fetch ios-ship and before Ship;
//  27  it reads ASC_DEV_CERT_P12 and ASC_DEV_CERT_PASSWORD only through its env:, never in run:;
//  28  it makes its keychain under RUNNER_TEMP and runs set-key-partition-list;
//  29  it reads the search list before it sets one, and sets the list it read, so the user's keychains stay on it;
//  30  it removes the .p12 after the security import;
//  31  "Delete the keys" runs if: always(), removes dev.p12 and deletes the signing keychain;
//  32  "Certificate count" fails when the count after Ship exceeds the count before, with an identity
//      imported, and exits 1 with "could not read the identity counts" when a count is empty (the import
//      and count scripts run in a sandbox, see the fixtures for 26 to 34);
//  33  the workflow names both secrets and holds no secret value: no base64 blob, no literal password;
//  34  with ASC_DEV_CERT_PASSWORD set and ASC_DEV_CERT_P12 empty or blank after trimming whitespace, the
//      import step exits non-zero and its output names ASC_DEV_CERT_P12, so no run quietly lets Xcode create
//      a certificate. With both blank after trimming, it prints the notice and exits 0, the optional case.
//      A P12 with content still imports. The sandbox runs the step for each state.
//
// main has a merge queue that requires all-jobs-passed, so a queued pull request merges only if checks.yml
// runs on the queue's group. These ids read it from the parsed workflow, so a comment does not count:
//  35  checks.yml has merge_group under on:;
//  36  the scope job's BASE env reads github.event.merge_group.base_sha;
//  37  the if or elif line of that step's script that sends pull_request to the diff sends merge_group too.
//
// A draft skips checks.yml, so .github/workflows/lane-touched-tests.yml runs the test files the pull
// request edits (decision ci-skips-draft-prs):
//  38  its job touched runs on a draft only, its touched-tests step has profile mailaudit, a push
//      (synchronize) starts it, and its checkout has fetch-depth: 0, since this file reads history.
//
// The milestone workflow (.github/workflows/milestone.yml) and its job in checks.yml
// are checked the same way, with letter ids:
//   a   its only trigger is workflow_dispatch; any other trigger fails it;
//   a2  it has two jobs, and each job-level if: has the draft guard;
//   b   every job runs on xcode-27 and selects Xcode 27.1;
//   c   every job has a run line that starts with make;
//   d   scope and milestone-due read one native path regex file, and neither job inlines it;
//   f   the rollup needs milestone-due, and that job exists in checks.yml;
//   g   every step of milestone-due has an if: that requires a push to main;
//   h   scope's native regex file matches its own path, and README.md does not match it;
//   n   every checkout step of milestone-due has fetch-depth: 0, so its git log reaches back.
//
// The milestone-proof job fails a pull request until the newest milestone run on main passed.
// It is checked with these ids:
//   i1  the job exists;
//   i2  the rollup does not need it until its first green hosted run (coordinator 2026-11-01 22:06);
//   i3  its permissions are a map with actions: read and no write value;
//   i4  one run line is node scripts/milestone-due.mjs proof, with arguments allowed after it;
//   i5  until it joins the rollup, its job-level if: runs it on a push only, so it can turn no pull request red,
//       and no step if: names github.event_name or github.ref. Once the rollup needs it, the job-level if: names no
//       event, so the pull request that adds it to the rollup lifts the push-only guard;
//   j   ci-done needs it, and it stays out of the rollup until its first green hosted run (staged with i2).
//
// The UI-test checks read the Makefile through make, the Swift classes and milestone.yml:
//   k1  DUO_UI_TESTS in the Makefile lists exactly the Duo classes in native/ManifestUITests;
//   k2  make -n ui-test skips each Duo class;
//   k3  milestone.yml has two UI-test jobs, part-a and part-b, and neither runs a Duo class;
//   k4  each UI-test job creates its simulator on runtime iOS-27-1;
//   k5  UI_TESTS_A holds no Duo class, part-a runs it, and part-b runs the rest;
//   k6  each UI-test job's xcodebuild gets the simulator id that CI sets, as its -destination;
//   k7  UI_TESTS_B1 and UI_TESTS_B2 are set, non-empty, name only UI test classes outside Duo and A, and do not overlap;
//   k8  each UI test class outside Duo runs in exactly one pro shard (make ui-a, ui-b1, ui-b2, ui-b3), no Duo class runs
//       in one, and the B shards together run what make ui-b runs.
//
//   k8flag  the k8 claim with KNOWN_RED=1 on the make line, so the known-red shards keep each class in one shard;
//   kr1 to kr4 and kr7  the known-red list, UI_KNOWN_RED: each id is a real Class/method, the four pro shards ui-a, ui-b1,
//       ui-b2 and ui-b3 skip exactly those ids when KNOWN_RED=1 and no target skips one without it, each granted id is named
//       in its own debt and in no other, and the list holds exactly the two ids the owner's grants name, so a Tally audit back
//       in the list fails. The three Tally audits are not granted: their contrast cause is fixed (coordinator, 2026-11-29
//       12:05 CST, page item 132 a). The owner's answers are page item 133, option a, 2026-11-28 21:53 CST, which grants the
//       armed audit, and page item 134 d, 2026-11-28 23:48 CST, which grants the Orphaned composer audit under its own debt.
//       Item 134 d reaches that audit by the coordinator's reading (2026-11-28 23:54 CST), not by its own words.
//       A method-level skip (Class/method) cuts its class in k5 and k8. The one exemption is a granted id on a pro shard
//       with KNOWN_RED=1, which skips that test alone.
//   kr8  each method-level skip in any make target, with KNOWN_RED off and on, is a granted id on a
//        pro shard with KNOWN_RED=1, or a DUO_CLOSED_TESTS or DUO_STACKED_TESTS id on ui-duo-flat, and no other;
//   kr9  no workflow file or script a UI job runs holds a method-level skip, so every skip is read through the Makefile.
// The dispatch switch and the merge ignore list are read from the repo:
//   m1  milestone-due's dispatch step needs MILESTONE_AUTO_DISPATCH to be 'on', and that env
//       value is 'on' exactly when milestone-proof is in the rollup's needs;
//   m2  no merge.ignoreChecks entry in the stamp names a workflow, a job the rollup needs, or a required check.
//       One workflow is exempt: `pages`, which writes the records page after a push and is no merge gate.
//
// The suite job runs as a matrix of shards under one job id. A step with no shard if: runs in every
// shard, and a step in no shard never runs, so CI stays green when a check is lost or doubled. These
// ids read the split:
//   s1  the matrix lists at least two distinct whole-number shards;
//   s2  each checkout, setup-node and npm ci step has no shard if:, so every shard has a tree and its modules;
//   s3  each other step has if: matrix.shard == N with N a listed shard, so it runs in exactly one shard;
//   s4  each command in SUITE_WORK is exactly one step, so no check is dropped and none runs twice;
//   s5  each part of the app suite (PART_COUNT in test/app-parts.mjs) runs in exactly one step;
//   s6  MAILDAY_TEST_PART picks one part, or every part when unset, and refuses any other value;
//   s7  the docs job runs npm run check:docs --silent in exactly one step, so the part logs are summed;
//   s8  the rollup and ci-done each need the docs job.
// A new check in the suite job goes into one shard and into SUITE_WORK in the same commit.
// A step that only downloads hang-shell (if: false) never runs, so s3 and g leave it out.
//
// The app-build job of checks.yml compiles the app, since duo-ui.yml no longer starts on each ready pull request
// (owner, 2026-12-24 16:04 CST: "ok u have my permission to loosen it up then have it bend to ours"):
//  42  the job exists and a step runs make app-build;
//  43  on a ready pull request that touches native code, or whose scope job failed, it compiles on xcode-27;
//  44  on a docs-only pull request it passes, compiles nothing and takes no xcode-27 Mac;
//  45  on a draft it does not run;
//  46  the rollup and ci-done both need it;
//  47  no step of it boots or creates a simulator;
//  48  a change to the Makefile alone is native, since make app-build lives in it, and so is a change to
//      each script a step of the job runs, read from the workflow;
//  49  duo-ui.yml and the job give XCODE_APP, XCODEGEN_VERSION and XCODEGEN_SHA256 the same values, since GitHub
//      cannot share an env block across workflow files.
//
// A change that cannot be read runs the work:
//  50  the scope job's script, run by bash -e in a planted git repo, writes native and screens as the diff says,
//      and leaves an output true when its grep or git fails: a missing or invalid native regex file, a grep that
//      cannot run, a base git cannot read;
//  51  each read of a scope output in a runs-on, a job env or a step if:, in any job, is != 'false', so an
//      empty output keeps the work.
//
// No workflow caps a job or a step (owner, 23:30 CST Dec 13, 2026, claude-settings decision
// hang-stop). Every workflow in .github/workflows is read:
//  39  no job and no step sets timeout-minutes;
//  40  each run: step's shell, its own or a default, is the hang stop line of
//      skills/ci-hygiene/snippets.md, "Hang stop in a child repo";
//  41  each job with a run: step uses a claude-settings action at @stable, which is what
//      downloads bin/hang-shell. Without it the line only warns.
//
// The CI audit rows (claude-settings skill ci-hygiene):
//  52  cancel-on-close.yml cancels a pull request's runs on a close and on a return to draft, with the script of the
//      claude-settings@stable download, no other workflow starts on closed, and checks.yml is named checks;
//  53  testflight.yml runs ios-ship from that download, and no workflow names claude-settings at a fixed commit;
//  54  the scope job's native and screens path lists, both ways: each file the native tests or the screen check
//      load turns its list on, and each alternative of a list names such a file or a build input;
//  56  the screens job runs the screen check in the 3 parts of test/app-parts.mjs, under one job id;
//  57  each phase of the screen check runs in exactly one part;
//  58  no job of any workflow has its workflow's own concurrency group, the workflow name filled in.
//  59  each checkout step of every workflow has GIT_HTTP_LOW_SPEED_LIMIT "1" and GIT_HTTP_LOW_SPEED_TIME "600" in
//      force, so git ends a silent transfer (claude-settings decision hang-stop).
//
// No YAML library is in node_modules, and none may be added. The workflow is read as
// text by indentation: jobs sit under jobs: at 2 spaces, job keys at 4, step keys at 8.
// A # starts a comment only after a space and outside a quoted scalar. A quote starts a
// scalar only where a YAML value or list item starts. A run: | block is text, not steps.
//
// Scanner cases: the good fixture holds a quoted if: with a comment opener inside the
// quotes, a lone apostrophe before a comment, and a run: | block with a fake pin. The
// red fixtures hide a forbidden word after a quoted comment opener and after a lone
// apostrophe. A scanner that cuts at any # goes green on a red case it must catch.
//
// Run: npm run test:ci-wiring. Exits 1 on any failure. CI_WORKFLOW, CI_STAMP and
// MILESTONE_WORKFLOW name other files; a relative path resolves from the repo root.

import { spawnSync } from "node:child_process";
import { randomUUID } from "node:crypto";
import { chmodSync, existsSync, mkdirSync, readFileSync, readdirSync, rmSync, statSync, utimesSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { failLine } from "./fail-line.mjs";
import { evalExpr, interpolate } from "./gha-expr.mjs";
import * as appParts from "./app-parts.mjs";
import { PART_COUNT, partFromEnv, partGate } from "./app-parts.mjs";

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), "..");
const WORKFLOW = resolve(ROOT, process.env.CI_WORKFLOW || ".github/workflows/checks.yml");
const STAMP = resolve(ROOT, process.env.CI_STAMP || ".github/stamp.json");
const MILESTONE = resolve(ROOT, process.env.MILESTONE_WORKFLOW || ".github/workflows/milestone.yml");
const ALARM = resolve(ROOT, ".github/workflows/ci-alarm.yml");
const TESTFLIGHT_WORKFLOW = resolve(ROOT, ".github/workflows/testflight.yml");

const ROLLUP = "all-jobs-passed";
const CI_DONE = "ci-done";
const ACTIONS = "swlshiv/claude-settings/actions/";
const ALARM_ACTION = ACTIONS + "ci-alarm";
const STE_LINT = ACTIONS + "ste-lint";
// The ref every claude-settings action is called at: the branch stable, not a sha (owner ruling R44 part 1).
// Written as a literal, never read from checks.yml, so a workflow moved to another ref fails against it.
const ACTION_PIN = "stable";
// A 40-hex call to a claude-settings action: the form the old rule wanted, now a negative case.
const SHA_CALL = "f".repeat(40);
// The ste-lint uses: refs checks.yml names. A pin is a uses: value, so a comment or a run: block
// that names one does not count. A file that is missing or does not parse gives none, so the
// repo-files block fails its 3c expect by name and nothing throws at load.
function steLintRefsIn(text) {
  if (text === null) return [];
  let uses;
  try {
    uses = usesValues(parseWorkflow(text), []);
  } catch {
    return [];
  }
  return [
    ...new Set(
      uses.filter((u) => u === STE_LINT || u.startsWith(STE_LINT + "@")).map((u) => u.slice(STE_LINT.length + 1))
    ),
  ];
}
// Assertion 3c for ste-lint: checks.yml has exactly one ste-lint uses:, and it names ACTION_PIN.
const steLintAtStable = (text) => {
  const refs = steLintRefsIn(text);
  return refs.length === 1 && refs[0] === ACTION_PIN;
};
const ROLLUP_IF = "always() && (github.event_name == 'merge_group' || (github.event_name == 'pull_request' && !github.event.pull_request.draft))";
const DRAFT_GUARD = "!github.event.pull_request.draft";
// A needed job may read the draft guard, since a draft run skips it on purpose. An
// event name or a job output in its job-level if: skips a run that should pass.
const FORBIDDEN_IF = ["github.event_name", ".outputs."];
const KEY = /^([A-Za-z0-9_.-]+):(?:\s+(.*))?$/;
const BLOCK = /^[|>][-+0-9]*$/;
const isMap = (v) => v !== null && typeof v === "object" && !Array.isArray(v);
const steps = (job) => (isMap(job) && Array.isArray(job.steps) ? job.steps.filter(isMap) : []);
const ifText = (job) => (isMap(job) && job.if != null ? String(job.if) : "");
const needsOf = (job) => {
  const v = isMap(job) ? job.needs : undefined;
  if (typeof v === "string") return [v];
  if (Array.isArray(v)) return v.filter((x) => typeof x === "string");
  return [];
};
// An if: expression with its ${{ }} wrapper and all spacing removed.
const normIf = (s) => s.trim().replace(/^\$\{\{([\s\S]*)\}\}$/, "$1").replace(/\s+/g, "");

// A # starts a comment only after a space and outside a quoted scalar. A quote starts
// a scalar only where a YAML value or list item starts, so a lone apostrophe in plain
// text (don't) does not open one.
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

// Reads the workflow subset: mappings, lists, flow lists, quoted and plain scalars,
// and block scalars (kept as text). Anything else throws, so a shape the checks do
// not understand fails loudly instead of passing by accident.
function parseWorkflow(text) {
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
      // A flat flow map, such as {actions: read, issues: write}.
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
  // A block scalar's lines are blank or indented past the key that opened it. Its text is
  // kept as written, trimmed per line, so a run script reads as its lines.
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
  if (p < lines.length) {
    throw new Error(`line ${p + 1} is not reached by the parser: ${lines[p].raw.trim()}`);
  }
  return doc;
}

// A shell test that "$EVENT" equals one event name.
const isEvent = (name) => new RegExp(`\\[ "\\$EVENT" = "?${name}"? \\]`);

function workflowChecks(text) {
  const out = [];
  const add = (id, what, ok, detail = "") =>
    out.push({ id, label: `${id} ${what}`, ok: Boolean(ok), detail });

  if (text === null) {
    add("0", "workflow file is readable", false, "no readable file");
    return out;
  }
  let doc;
  try {
    doc = parseWorkflow(text);
  } catch (e) {
    add("0", "workflow parses in the indentation subset", false, e.message);
    return out;
  }

  const jobs = isMap(doc.jobs) ? doc.jobs : {};
  const ids = Object.keys(jobs);
  const roll = Object.hasOwn(jobs, ROLLUP) && isMap(jobs[ROLLUP]) ? jobs[ROLLUP] : undefined;

  add(
    "1",
    `rollup job ${ROLLUP} exists with no name key`,
    roll && !Object.hasOwn(roll, "name"),
    !roll ? "no job with that id" : Object.hasOwn(roll, "name") ? "it has a name key" : ""
  );

  const ifRaw = roll?.if;
  const ifNorm = typeof ifRaw === "string" ? normIf(ifRaw) : null;
  add(
    "2",
    `rollup job-level if: is exactly "${ROLLUP_IF}", bare or in a \${{ }} wrapper, spacing ignored`,
    ifNorm === ROLLUP_IF.replace(/\s+/g, ""),
    `if: is ${JSON.stringify(ifRaw ?? null)}`
  );

  const rollPin = ACTIONS + ROLLUP + "@";
  const rollStep = steps(roll).find((s) => typeof s.uses === "string" && s.uses.startsWith(rollPin));
  const rollUses = rollStep?.uses;
  const rollSha = rollUses === undefined ? undefined : rollUses.slice(rollPin.length);
  add(
    "3a",
    `rollup step uses ${ACTIONS}${ROLLUP} at @${ACTION_PIN}`,
    rollSha === ACTION_PIN,
    `uses is ${JSON.stringify(rollUses ?? null)}`
  );

  const withNeeds = isMap(rollStep?.with) ? rollStep.with.needs : undefined;
  add(
    "3b",
    "rollup step with: needs is ${{ toJSON(needs) }}",
    typeof withNeeds === "string" && withNeeds.replace(/\s+/g, "") === "${{toJSON(needs)}}",
    `with.needs is ${JSON.stringify(withNeeds ?? null)}`
  );

  const others = [];
  for (const id of ids) {
    for (const s of steps(jobs[id])) {
      if (typeof s.uses === "string" && s.uses.startsWith(ACTIONS) && s !== rollStep) {
        others.push({ id, uses: s.uses });
      }
    }
  }
  const off = others.filter((o) => o.uses.split("@")[1] !== ACTION_PIN);
  add(
    "3c",
    `every claude-settings pin in the file names @${ACTION_PIN}`,
    off.length === 0,
    off.map((o) => `${o.id} ${o.uses}`).join("; ")
  );

  // Assertions 5 and 8 check the set assertion 4 names, so they still bite when the
  // rollup is missing or short.
  const expected = ids.filter((id) => id !== ROLLUP && id !== CI_DONE).sort();
  // milestone-proof stays out of the rollup until its first green hosted run (coordinator 2026-11-01 22:06).
  const expectedNeeds = expected.filter((id) => id !== PROOF);
  const needs = needsOf(roll);
  const missing = expectedNeeds.filter((id) => !needs.includes(id));
  const extra = needs.filter((id) => !expectedNeeds.includes(id));
  const dup = needs.length !== new Set(needs).size;
  add(
    "4",
    `rollup needs are every other job except ${CI_DONE} and ${PROOF}, which is staged out`,
    roll && missing.length === 0 && extra.length === 0 && !dup,
    `missing: ${missing.join(", ") || "none"}; extra: ${extra.join(", ") || "none"}` +
      (dup ? "; a job is listed twice" : "")
  );

  const badIfs = [];
  for (const id of expectedNeeds) {
    const cond = ifText(jobs[id]);
    for (const frag of FORBIDDEN_IF) if (cond.includes(frag)) badIfs.push(`${id} if: has ${frag}`);
  }
  add(
    "5",
    "no job the rollup needs has a job-level if: with an event name or an output",
    badIfs.length === 0,
    badIfs.join("; ")
  );

  const noGuard = ids.filter((id) => !ifText(jobs[id]).replace(/\s+/g, "").includes(DRAFT_GUARD));
  add(
    "7",
    `every job, ${CI_DONE} included, has ${DRAFT_GUARD} in its job-level if:`,
    noGuard.length === 0,
    `no draft guard: ${noGuard.join(", ") || "none"}`
  );

  const screens = jobs.screens;
  const screensIf = ifText(screens);
  add(
    "8",
    `screens job needs scope and its job-level if: reads no .outputs.`,
    isMap(screens) && needsOf(screens).includes("scope") && !screensIf.includes(".outputs."),
    `needs: ${JSON.stringify(needsOf(screens))}; if: ${JSON.stringify(screensIf)}`
  );

  add(
    "35",
    "on: has the merge_group trigger",
    isMap(doc.on) && Object.hasOwn(doc.on, "merge_group"),
    `triggers: ${isMap(doc.on) ? Object.keys(doc.on).join(", ") : "none"}`
  );

  const baseStep = steps(jobs.scope).find((s) => isMap(s.env) && typeof s.env.BASE === "string");
  const base = baseStep?.env.BASE;
  add(
    "36",
    "scope job's BASE reads github.event.merge_group.base_sha",
    base !== undefined && normIf(base).split("||").includes("github.event.merge_group.base_sha"),
    `BASE is ${JSON.stringify(base ?? null)}`
  );

  const prBranches = shellLines(baseStep?.run ?? "").filter((l) => /^(el)?if\b/.test(l) && isEvent("pull_request").test(l));
  add(
    "37",
    "scope script treats the merge_group event as a diff event, as it does pull_request",
    prBranches.length > 0 && prBranches.every((l) => isEvent("merge_group").test(l) && l.includes("||")),
    `pull_request condition: ${JSON.stringify(prBranches)}`
  );
  return out;
}

function stampCheck(text) {
  const label = `6 stamp merge.requiredChecks is exactly ["${ROLLUP}"]`;
  if (text === null) return [{ id: "6", label, ok: false, detail: "no readable stamp file" }];
  let stamp;
  try {
    stamp = JSON.parse(text);
  } catch (e) {
    return [{ id: "6", label, ok: false, detail: `not JSON: ${e.message}` }];
  }
  const got = stamp?.merge?.requiredChecks;
  return [
    {
      id: "6",
      label,
      ok: JSON.stringify(got) === JSON.stringify([ROLLUP]),
      detail: `requiredChecks is ${JSON.stringify(got ?? null)}`,
    },
  ];
}

// Assertions 9 to 11 read the alarm workflow. The nightly cron comes from checks.yml, its
// one home, so the alarm keeps running after it when that cron moves.
const ALARM_WHAT = {
  9: "ci-alarm.yml triggers are schedule (one cron, after checks.yml's nightly cron) and workflow_dispatch, nothing else",
  10: "ci-alarm.yml permissions are exactly actions: read, contents: read and issues: write, at job or workflow level",
  "10b": "ci-alarm.yml top-level permissions are a map with no write value (the issues write lives on the job)",
  11: "ci-alarm.yml has one job with one step, which uses the shared ci-alarm action at the shared pin, with no checkout",
};
const CRON_TIME = /^(\d{1,2}) (\d{1,2}) \* \* \*$/;
const minutesOf = (m) => Number(m[2]) * 60 + Number(m[1]);
const cronTimeOk = (m) => m !== null && Number(m[1]) < 60 && Number(m[2]) < 24;

function alarmChecks(alarmText, nightlyText) {
  const out = [];
  const add = (id, ok, detail = "") =>
    out.push({ id, label: `${id} ${ALARM_WHAT[id]}`, ok: Boolean(ok), detail });

  if (alarmText === null) {
    for (const id of ["9", "10", "11"]) add(id, false, "no readable ci-alarm.yml");
    return out;
  }
  let alarm;
  try {
    alarm = parseWorkflow(alarmText);
  } catch (e) {
    for (const id of ["9", "10", "11"]) add(id, false, `does not parse: ${e.message}`);
    return out;
  }
  let nightlyCron = null;
  try {
    nightlyCron = parseWorkflow(nightlyText)?.on?.schedule?.[0]?.cron ?? null;
  } catch {
    nightlyCron = null;
  }

  const on = isMap(alarm.on) ? alarm.on : {};
  const triggers = Object.keys(on).sort();
  const sched = Array.isArray(on.schedule) ? on.schedule : [];
  const entry = sched.length === 1 && isMap(sched[0]) ? sched[0] : {};
  const cron = typeof entry.cron === "string" ? entry.cron : null;
  const mine = cron === null ? null : CRON_TIME.exec(cron);
  const nightly = CRON_TIME.exec(nightlyCron ?? "");
  const after = cronTimeOk(mine) && cronTimeOk(nightly) && minutesOf(mine) > minutesOf(nightly);
  const oneCron = sched.length === 1 && Object.keys(entry).join() === "cron";
  add(
    "9",
    triggers.join() === "schedule,workflow_dispatch" && oneCron && after,
    `triggers: ${triggers.join(", ") || "none"}; schedule entries: ${sched.length}; ` +
      `cron: ${JSON.stringify(cron)}; nightly checks.yml cron: ${JSON.stringify(nightlyCron)}`
  );

  const jobs = isMap(alarm.jobs) ? alarm.jobs : {};
  const jobIds = Object.keys(jobs);
  const job = jobIds.length === 1 && isMap(jobs[jobIds[0]]) ? jobs[jobIds[0]] : null;
  // A job-level permissions map replaces the workflow-level one for that job.
  const perms = job && Object.hasOwn(job, "permissions") ? job.permissions : alarm.permissions;
  const permsOk =
    isMap(perms) &&
    Object.keys(perms).length === 3 &&
    perms.actions === "read" &&
    perms.contents === "read" &&
    perms.issues === "write";
  add("10", permsOk, `effective permissions: ${JSON.stringify(perms ?? null)}`);
  const top = alarm.permissions;
  add(
    "10b",
    isMap(top) && Object.keys(top).length > 0 && Object.values(top).every((v) => v === "read"),
    `top-level permissions: ${JSON.stringify(top ?? null)}`
  );

  const steps = Array.isArray(job?.steps) ? job.steps : [];
  const step = steps.length === 1 && isMap(steps[0]) ? steps[0] : {};
  const uses = typeof step.uses === "string" ? step.uses : null;
  const checkout = steps.some(
    (s) => isMap(s) && typeof s.uses === "string" && s.uses.startsWith("actions/checkout")
  );
  add(
    "11",
    job !== null && steps.length === 1 && uses === ALARM_ACTION + "@" + ACTION_PIN && !checkout,
    `jobs: ${jobIds.length}; steps: ${steps.length}; uses: ${JSON.stringify(uses)}; ` +
      `checkout: ${checkout}`
  );
  return out;
}

// Each result is { id, label, ok, detail }. The ids are the assertion numbers above.
function checkAll(workflowText, stampText) {
  return [...workflowChecks(workflowText), ...stampCheck(stampText)].sort(
    (a, b) => parseInt(a.id, 10) - parseInt(b.id, 10) || a.id.localeCompare(b.id)
  );
}

// The milestone workflow (decision tci-5: the full Swift suite at milestones) and the
// milestone-due job, which reads the same native path regex file as scope.
const MILESTONE_OWN = ".github/workflows/milestone.yml";
const MILESTONE_DUE = "milestone-due";
const XCODE = "xcode-27";
const XCODE_SELECT = "xcode-select -s /Applications/Xcode_27.1.app";
// The regex file must hold every alternative of the native path regex scope uses today.
const NATIVE_HOLDS = ["native/", "shared/", "view-rules", "checks\\.yml"];
// A job that inlines that regex carries one of these fragments of it.
const NATIVE_INLINE = ["native/|", "|shared/", "view-rules"];

const readRepo = (rel) => readOrNull(resolve(ROOT, rel));
const runsOf = (job) => steps(job).filter((s) => typeof s.run === "string").map((s) => s.run);
const runText = (job) => runsOf(job).join("\n");

// The repo files a run script names. A token counts when read() finds it. Quotes, ;, |, &,
// $ and brackets end a token, so a path inside "..." or beside a lone apostrophe still counts.
function filesNamedIn(text, read) {
  const found = new Set();
  for (const tok of text.split(/[\s"'`;|&()<>=$]+/)) {
    if (!/[./]/.test(tok) || tok.startsWith("/") || tok.includes("..")) continue;
    const rel = tok.replace(/^\.\//, "");
    if (rel !== "" && read(rel) !== null) found.add(rel);
  }
  return found;
}

// Assertion a: the only trigger is workflow_dispatch. A pull_request or push trigger fails it.
function triggerCheck(doc) {
  const on = isMap(doc.on) ? doc.on : {};
  const events = Object.keys(on).sort();
  return {
    ok: JSON.stringify(events) === JSON.stringify(["workflow_dispatch"]),
    detail: `events: ${events.join(", ") || "none"}`,
  };
}

// The first file in files that holds every alternative of the native path regex.
const holderIn = (files, read) => [...files].find((f) => NATIVE_HOLDS.every((s) => read(f).includes(s)));

// Assertion d: scope and milestone-due read one regex file, and neither job inlines it.
function sharedRegexCheck({ scopeJob, milestoneJob, read }) {
  const scopeRun = runText(scopeJob);
  const msRun = runText(milestoneJob);
  const msFiles = filesNamedIn(msRun, read);
  const shared = [...filesNamedIn(scopeRun, read)].filter((f) => msFiles.has(f));
  const holder = holderIn(shared, read);
  const inline = NATIVE_INLINE.filter((frag) => scopeRun.includes(frag) || msRun.includes(frag));
  return {
    ok: holder !== undefined && inline.length === 0,
    detail:
      `files both read: ${shared.join(", ") || "none"}; ` +
      `one of them holds every alternative: ${holder ?? "none"}; ` +
      `inline fragments: ${inline.join(", ") || "none"}`,
  };
}

// Assertion f: the rollup needs milestone-due, and that job exists in checks.yml.
function rollupCheck(jobs) {
  const needs = needsOf(jobs[ROLLUP]);
  const present = Object.hasOwn(jobs, MILESTONE_DUE);
  return {
    ok: present && needs.includes(MILESTONE_DUE),
    detail: `job present: ${present}; rollup needs: ${needs.join(", ") || "none"}`,
  };
}

// A step that only makes the runner download hang-shell (assertion 41). Its if: is false, so it never runs.
const isHangDownload = (s) =>
  isMap(s) && s.if === "false" && s.run === undefined &&
  String(s.uses ?? "").startsWith("swlshiv/claude-settings/") && String(s.uses).endsWith("@" + ACTION_PIN);

// Assertion g: every step of milestone-due has an if: that can be true only on a push to main.
// The job holds actions: write on every event, so an unguarded step can run on a pull request.
const PUSH_MAIN_TERMS = ["github.event_name=='push'", "github.ref=='refs/heads/main'"];
// True when the expression is an && of both terms and has no ||. Parentheses are dropped.
function pushToMainOnly(cond) {
  const norm = normIf(cond).replace(/"/g, "'");
  if (norm.includes("||")) return false;
  const terms = norm.replace(/[()]/g, "").split("&&");
  return PUSH_MAIN_TERMS.every((t) => terms.includes(t));
}
function pushOnlyStepsCheck(jobs) {
  const job = isMap(jobs[MILESTONE_DUE]) ? jobs[MILESTONE_DUE] : undefined;
  if (job === undefined) return { ok: false, detail: `no ${MILESTONE_DUE} job` };
  const list = Array.isArray(job.steps) ? job.steps : [];
  if (list.length === 0) return { ok: false, detail: `${MILESTONE_DUE} has no steps` };
  const bad = [];
  list.forEach((s, i) => {
    if (!isMap(s) || (!isHangDownload(s) && !pushToMainOnly(ifText(s)))) bad.push(String(s?.name ?? s?.uses ?? `step ${i + 1}`));
  });
  return {
    ok: bad.length === 0,
    detail: `steps: ${list.length}; without the push-to-main guard: ${bad.join(", ") || "none"}`,
  };
}

// Assertion n: every checkout step of milestone-due has fetch-depth: 0, and the job has one. The
// dispatch step runs git log back to the last milestone's base commit, and a shallow checkout may
// not hold that commit, so the step fails and main goes red.
const CHECKOUT_ACTION = "actions/checkout@";
function checkoutHistoryCheck(jobs) {
  const job = isMap(jobs[MILESTONE_DUE]) ? jobs[MILESTONE_DUE] : undefined;
  if (job === undefined) return { ok: false, detail: `no ${MILESTONE_DUE} job` };
  const checkouts = steps(job).filter((s) => typeof s.uses === "string" && s.uses.startsWith(CHECKOUT_ACTION));
  const shallow = checkouts.filter((s) => !isMap(s.with) || String(s.with["fetch-depth"]) !== "0");
  return {
    ok: checkouts.length > 0 && shallow.length === 0,
    detail: `checkout steps: ${checkouts.length}; without fetch-depth: 0: ${shallow.length}`,
  };
}

// Assertion h: scope counts a change to its native regex file as native. scope greps the changed
// paths with that file as its pattern, so the file's own path must match it. README.md is a
// control: a regex that matched every path would pass the first half alone.
const NATIVE_CONTROL = "README.md";
function selfMatchCheck(path, text) {
  if (text === null) return { ok: false, detail: `no regex text for ${path}` };
  const hits = (p) => spawnSync("grep", ["-Eq", "-e", text.trim()], { input: `${p}\n` }).status === 0;
  const self = hits(path);
  const control = hits(NATIVE_CONTROL);
  return { ok: self && !control, detail: `${path} matches: ${self}; ${NATIVE_CONTROL} matches: ${control}` };
}
function nativeSelfCheck({ scopeJob, read }) {
  const file = holderIn(filesNamedIn(runText(scopeJob), read), read);
  if (file === undefined) return { ok: false, detail: "scope names no native regex file that holds every alternative" };
  return selfMatchCheck(file, read(file));
}

// Returns { label, ok, detail } for a, a2, b, c, d, f, g, h, n and the UI-test checks. A missing or unparsable file
// fails every check that reads it. ciFiles lists the other workflow files and the scripts a UI job runs (kr9).
function milestoneChecks({ msText, wfText, read, makefile, classes, ciFiles }) {
  const parsed = (text, what) => {
    if (text === null) return { err: `${what} is missing` };
    try {
      return { doc: parseWorkflow(text) };
    } catch (e) {
      return { err: `${what} does not parse: ${e.message}` };
    }
  };
  const ms = parsed(msText, MILESTONE_OWN);
  const wf = parsed(wfText, ".github/workflows/checks.yml");
  const msJobList = ms.doc && isMap(ms.doc.jobs) ? Object.values(ms.doc.jobs).filter(isMap) : [];
  const jobs = wf.doc && isMap(wf.doc.jobs) ? wf.doc.jobs : {};
  const onMs = (label, fn) => (ms.doc ? { label, ...fn() } : { label, ok: false, detail: ms.err });
  const onWf = (label, fn) => (wf.doc ? { label, ...fn() } : { label, ok: false, detail: wf.err });
  return [
    onMs("a milestone.yml runs by dispatch only until its first green run (coordinator 2026-11-01 22:44)", () =>
      triggerCheck(ms.doc)
    ),
    onMs("a2 milestone.yml has two jobs, and each job-level if: has the draft guard", () => ({
      ok: msJobList.length === 2 && msJobList.every((j) => ifText(j).replace(/\s+/g, "").includes(DRAFT_GUARD)),
      detail: `jobs: ${msJobList.length}; if: ${JSON.stringify(msJobList.map((j) => ifText(j)))}`,
    })),
    onMs("b every job runs on xcode-27 and selects Xcode 27.1", () => ({
      ok: msJobList.length > 0 && msJobList.every((j) => j["runs-on"] === XCODE && runText(j).includes(XCODE_SELECT)),
      detail: `runs-on: ${JSON.stringify(msJobList.map((j) => j["runs-on"] ?? null))}`,
    })),
    onMs("c every job reaches its tests through a make target", () => ({
      ok: msJobList.length > 0 && msJobList.every((j) => shellLines(runText(j)).some((l) => /^make(\s|$)/.test(l))),
      detail: "a job has no run line that starts with make",
    })),
    onWf("d scope and milestone-due read one regex file, and neither job inlines it", () =>
      sharedRegexCheck({ scopeJob: jobs.scope, milestoneJob: jobs[MILESTONE_DUE], read })
    ),
    onWf("f the rollup needs milestone-due, and that job exists in checks.yml", () => rollupCheck(jobs)),
    onWf("g every step of milestone-due has an if: that requires a push to main", () => pushOnlyStepsCheck(jobs)),
    onWf("n every checkout step of milestone-due has fetch-depth: 0, so its git log reaches back", () =>
      checkoutHistoryCheck(jobs)
    ),
    onWf("h scope counts its native regex file as native, and README.md as not native", () =>
      nativeSelfCheck({ scopeJob: jobs.scope, read })
    ),
    ...uiTestChecks({ makefile, classes, msDoc: ms.doc, msErr: ms.err }),
    ...knownRedChecks({ makefile, classes, debtTexts: readKnownRedDebts(), swiftTexts: swiftSources() }),
    ...methodSkipChecks({
      makefile,
      ownFiles: [
        { file: MILESTONE_OWN, text: msText },
        { file: ".github/workflows/checks.yml", text: wfText },
      ],
      ciFiles,
    }),
  ];
}

// The milestone-proof job fails until the newest milestone run on main passed. A job that cannot
// read its proof must fail. Until it joins the rollup it runs on a push only, since a job off the
// rollup must turn no pull request red. Its token holds no write scope.
const PROOF = "milestone-proof";
const PROOF_RUN = "node scripts/milestone-due.mjs proof";
const PROOF_EVENT_TERMS = ["github.event_name", "github.ref"];
// Assertions i1 to i5 and j, on a parsed jobs map.
function milestoneProofChecks(jobs) {
  const map = isMap(jobs) ? jobs : {};
  const job = isMap(map[PROOF]) ? map[PROOF] : undefined;
  const perms = isMap(job?.permissions) ? job.permissions : undefined;
  const writes = perms ? Object.keys(perms).filter((k) => perms[k] === "write") : [];
  const runLines = runText(job).split("\n").map((l) => l.trim());
  const ran = runLines.some((l) => l === PROOF_RUN || l.startsWith(`${PROOF_RUN} `));
  const jobIf = normIf(ifText(job)).replace(/"/g, "'");
  const pushOnly = !jobIf.includes("||") && jobIf.replace(/[()]/g, "").split("&&").includes("github.event_name=='push'");
  const joined = needsOf(map[ROLLUP]).includes(PROOF);
  const conds = steps(job).map((s) => ifText(s).replace(/\s+/g, ""));
  const narrowed = conds.filter((c) => PROOF_EVENT_TERMS.some((t) => c.includes(t)));
  const rollNeeds = needsOf(map[ROLLUP]);
  const doneNeeds = needsOf(map[CI_DONE]);
  return [
    {
      label: `i1 job ${PROOF} exists in checks.yml`,
      ok: job !== undefined,
      detail: `job present: ${job !== undefined}`,
    },
    {
      label: `i2 ${PROOF} stays out of ${ROLLUP} until its first green hosted run (coordinator 2026-11-01 22:06)`,
      ok: !rollNeeds.includes(PROOF),
      detail: `rollup needs: ${rollNeeds.join(", ") || "none"}`,
    },
    {
      label: `i3 ${PROOF} has permissions with actions: read and no write value`,
      ok: perms !== undefined && perms.actions === "read" && writes.length === 0,
      detail: `permissions: ${JSON.stringify(perms ?? null)}; write values: ${writes.join(", ") || "none"}`,
    },
    {
      label: `i4 ${PROOF} has a run line that starts with ${PROOF_RUN}`,
      ok: ran,
      detail: `no run line starts with ${PROOF_RUN}`,
    },
    {
      label: `i5 ${PROOF} runs on a push only until it joins ${ROLLUP}, and no step if: names an event or ref`,
      ok: job !== undefined && (joined ? !jobIf.includes("github.event_name") : pushOnly) && narrowed.length === 0,
      detail: joined ? `${ROLLUP} needs it, and its job if: is ${JSON.stringify(ifText(job))}` : pushOnly ? `step if: ${JSON.stringify(conds)}` : `job if: ${JSON.stringify(ifText(job))} can run it on a pull request`,
    },
    {
      label: `j ${CI_DONE} needs ${PROOF}, which stays out of ${ROLLUP} until its first green hosted run (coordinator 2026-11-01 22:06)`,
      ok: doneNeeds.includes(PROOF) && !rollNeeds.includes(PROOF),
      detail: `${CI_DONE} needs: ${doneNeeds.join(", ") || "none"}; ${ROLLUP} needs: ${rollNeeds.join(", ") || "none"}`,
    },
  ];
}

// ---- The dispatch switch (m1) and the merge ignore list (m2) ----
// milestone-due dispatches milestone.yml on a push to main. Until the join PR (the PR that adds
// milestone-proof to all-jobs-passed's needs) it dispatches nothing: a red dispatch run on main
// reads as red-main to the merge tool and stops every merge. The job env MILESTONE_AUTO_DISPATCH
// holds the switch, "off" until the join and "on" after it. The dispatch step must read it.
const SWITCH = "MILESTONE_AUTO_DISPATCH";
const SWITCH_TERM = `env.${SWITCH}=='on'`;
const DISPATCH_RUN = "milestone-due.mjs --native-paths";
const DISPATCH_LABEL = "m1 milestone-due dispatches nothing until the join PR (coordinator 2026-11-01 23:00)";
// The merge tool skips a red newest main run of a workflow that .github/stamp.json lists in
// merge.ignoreChecks. No entry may name a workflow that gates, so no red gate is ever skipped. `pages` writes the records
// page after a push and gates nothing, so it may be named (claude-settings decision records-index-at-merge).
const NOT_A_GATE = new Set(["pages"]);
const IGNORE_LABEL =
  "m2 no merge.ignoreChecks entry names a workflow, a job in all-jobs-passed's needs, or a required check";

// The parsed inputs. A missing or unreadable input throws with its reason, and each check that needs it fails.
function ignoreInputs({ stampText, msText, wfText, otherNames }) {
  if (stampText === null) throw new Error("no readable stamp file");
  if (msText === null) throw new Error("no readable milestone workflow");
  if (wfText === null) throw new Error("no readable test workflow");
  if (otherNames === null) throw new Error("cannot read the other workflows' names");
  let stamp;
  try {
    stamp = JSON.parse(stampText);
  } catch (e) {
    throw new Error(`stamp is not JSON: ${e.message}`);
  }
  const list = stamp?.merge?.ignoreChecks ?? [];
  if (!Array.isArray(list)) throw new Error("merge.ignoreChecks is not a list");
  const msName = parseWorkflow(msText).name;
  if (typeof msName !== "string") throw new Error("the milestone workflow has no name");
  return {
    list,
    msName,
    otherNames,
    required: stamp?.merge?.requiredChecks ?? [],
    rollNeeds: needsOf(parseWorkflow(wfText).jobs?.[ROLLUP]),
  };
}

// m2. Each result is { label, ok, detail }. The milestone's name comes from its file, never from this code.
function ignoreChecks(inputs) {
  let r;
  try {
    const v = ignoreInputs(inputs);
    const gates = v.otherNames.filter((n) => !NOT_A_GATE.has(n));
    const taken = new Set([v.msName, ...gates, ...v.rollNeeds, ...v.required]);
    const names = v.list.map((e) => (isMap(e) ? e.name : undefined));
    const bad = names.filter((n) => typeof n !== "string" || taken.has(n));
    r = { ok: bad.length === 0, detail: `names not allowed: ${bad.map(String).join(", ") || "none"}` };
  } catch (e) {
    r = { ok: false, detail: e.message };
  }
  return [{ label: IGNORE_LABEL, ok: r.ok, detail: r.detail }];
}

// m1, on the test workflow text. The dispatch step must read the switch, and the job env must hold
// "on" exactly when the proof is in the rollup's needs, and "off" otherwise.
function dispatchCheck(wfText) {
  const fail = (detail) => ({ label: DISPATCH_LABEL, ok: false, detail });
  if (wfText === null) return fail("no readable test workflow");
  let jobs;
  try {
    jobs = parseWorkflow(wfText).jobs;
  } catch (e) {
    return fail(`test workflow does not parse: ${e.message}`);
  }
  const job = isMap(jobs) ? jobs[MILESTONE_DUE] : undefined;
  if (!isMap(job)) return fail(`no ${MILESTONE_DUE} job`);
  const dispatch = steps(job).filter((s) => typeof s.run === "string" && s.run.includes(DISPATCH_RUN));
  if (dispatch.length !== 1) return fail(`dispatch steps: ${dispatch.length}`);
  const cond = normIf(ifText(dispatch[0])).replace(/"/g, "'");
  const wired = !cond.includes("||") && cond.replace(/[()]/g, "").split("&&").includes(SWITCH_TERM);
  const value = isMap(job.env) ? job.env[SWITCH] : undefined;
  const want = needsOf(jobs[ROLLUP]).includes(PROOF) ? "on" : "off";
  return {
    label: DISPATCH_LABEL,
    ok: wired && value === want,
    detail: `dispatch step reads ${SWITCH}: ${wired}; job env ${SWITCH}: ${JSON.stringify(value ?? null)}; want ${JSON.stringify(want)}`,
  };
}

// ---- The UI-test checks k1 to k6, and the readers they use ----
// GNU make reads the Makefile itself. make -f - takes the text on stdin, so no file is written, and
// make -n prints a recipe without running it. A make that cannot run throws, and the check that
// needed it fails with that reason.
const MAKEFILE = resolve(ROOT, "Makefile");
const UI_DIR = resolve(ROOT, "native/ManifestUITests");
// An xcodebuild test run, or the sim-test wrapper that runs one.
const UI_RUN = /xcodebuild test\b|\bsim-test\b/;
const SIM_IOS_27_1 = /\bxcrun simctl create\b.*\bcom\.apple\.CoreSimulator\.SimRuntime\.iOS-27-1(?![\w-])/;
const ONLY_FLAG = /-only-testing:ManifestUITests\/(\w+)/g;
// A skip names its class. A method-level skip, Class/method, names one test, and the class it sits in is cut too, as
// main's check reads it. skippedClasses holds the one exemption. CLASS_SKIP_FLAG counts only class-level skips (k2, kr2).
const SKIP_ID = /-skip-testing:ManifestUITests\/(\w+)(\/\w+)?/g;
const CLASS_SKIP_FLAG = /-skip-testing:ManifestUITests\/(\w+)(?![\w/])/g;
const METHOD_SKIP_FLAG = /-skip-testing:ManifestUITests\/(\w+\/\w+)(?![\w/])/g;
const UI_JOB_IDS = ["part-a", "part-b"];
const duoOf = (classes) => classes.filter((c) => c.startsWith("Duo")).sort();
const listOf = (value) => value.split(/\s+/).filter((w) => w !== "");
const flagsIn = (text, re) => new Set([...text.matchAll(re)].map((m) => m[1]));
// The classes one make expansion skips. A method-level skip cuts its class too. The one exemption: a granted id on a pro
// shard with KNOWN_RED=1 skips that test alone, and its class still runs. Nothing else gets the exemption.
function skippedClasses(text, target, args = []) {
  const granted = KNOWN_RED_SHARDS.includes(target) && args.includes("KNOWN_RED=1") ? Object.keys(KNOWN_RED_GRANTS) : [];
  const out = new Set();
  for (const m of String(text).matchAll(SKIP_ID)) {
    if (m[2] !== undefined && granted.includes(m[1] + m[2])) continue;
    out.add(m[1]);
  }
  return out;
}
const joinContinued = (text) => text.replace(/\\\r?\n/g, " ");
const sameList = (a, b) => JSON.stringify([...a].sort()) === JSON.stringify([...b].sort());
const stepEnv = (job, step, name) => {
  if (isMap(step.env) && typeof step.env[name] === "string") return step.env[name];
  if (isMap(job.env) && typeof job.env[name] === "string") return job.env[name];
  return undefined;
};

// Runs make with the Makefile text on stdin. A UI_TEST from the environment is dropped, so the
// Makefile's own default applies unless a step sets one.
function makeRun(makefile, args, env = {}) {
  const base = { ...process.env };
  delete base.UI_TEST;
  // KNOWN_RED comes from the caller's argument list only, never from the environment of the run.
  delete base.KNOWN_RED;
  const r = spawnSync("make", ["-f", "-", ...args], {
    input: makefile,
    cwd: ROOT,
    encoding: "utf8",
    env: { ...base, ...env },
  });
  if (r.error) throw new Error(`make cannot run (${r.error.message})`);
  return { ok: r.status === 0, out: r.stdout ?? "", err: (r.stderr ?? "").trim() };
}

// The value and origin of each named Makefile variable. An origin of "undefined" means the name is
// not set. The probe is $(info) text at the end of the file, so no shell reads a value.
function makeVars(makefile, names) {
  const probe = names.map((n) => `$(info CI_VAR ${n}=$(origin ${n})|$(${n}))`).join("\n");
  const r = makeRun(`${makefile}\n.DEFAULT_GOAL := ci-wiring-probe\nci-wiring-probe: ;\n${probe}\n`, ["-n"]);
  if (!r.ok) throw new Error(`make could not read the Makefile: ${r.err}`);
  const vars = {};
  for (const line of r.out.split("\n")) {
    const m = /^CI_VAR (\w+)=(\w+)\|(.*)$/.exec(line);
    if (m) vars[m[1]] = { origin: m[2], value: m[3].trim() };
  }
  return vars;
}

// Swift source with comments removed and string contents blanked, so a class word in either is never
// read as code. A \( ... ) interpolation is code, and the quotes in it do not end the string around
// it. Block comments nest. A """ string ends at its own """, and a #"..."# raw string ends at "#.
function swiftCode(src) {
  let i = 0;
  const n = src.length;
  const at = (s) => src.startsWith(s, i);
  const isRawStart = (k) => {
    let j = k;
    while (src[j] === "#") j++;
    return j > k && src[j] === '"';
  };
  function blockComment() {
    let depth = 0;
    do {
      if (at("/*")) {
        depth++;
        i += 2;
      } else if (at("*/")) {
        depth--;
        i += 2;
      } else i++;
    } while (depth > 0 && i < n);
  }
  function literal(hashes) {
    // After hashes, three quotes open a multi-line string only at a line end: #"""# is one quote.
    const multi = at('"""') && (hashes === 0 || /^[ \t\r]*\n/.test(src.slice(i + 3)));
    const close = (multi ? '"""' : '"') + "#".repeat(hashes);
    const interp = `\\${"#".repeat(hashes)}(`;
    i += multi ? 3 : 1;
    while (i < n) {
      if (!multi && src[i] === "\n") return;
      if (at(interp)) {
        i += interp.length;
        code(true);
      } else if (hashes === 0 && src[i] === "\\") {
        i += 2;
      } else if (at(close)) {
        i += close.length;
        return;
      } else i++;
    }
  }
  function code(inInterp) {
    let out = "";
    let depth = 0;
    while (i < n) {
      if (at("//")) {
        while (i < n && src[i] !== "\n") i++;
      } else if (at("/*")) {
        blockComment();
        out += " ";
      } else if (src[i] === '"') {
        literal(0);
        out += '""';
      } else if (src[i] === "#" && isRawStart(i)) {
        const start = i;
        while (src[i] === "#") i++;
        literal(i - start);
        out += '""';
      } else {
        if (inInterp && src[i] === "(") depth++;
        if (inInterp && src[i] === ")") {
          if (depth === 0) {
            i++;
            return out;
          }
          depth--;
        }
        out += src[i];
        i++;
      }
    }
    return out;
  }
  return code(false);
}

const SWIFT_DECL = /\bclass\s+(\w+)\s*:\s*(\w+)/g;
const swiftDecls = (src) => [...swiftCode(src).matchAll(SWIFT_DECL)].map((m) => ({ name: m[1], superclass: m[2] }));

// The test classes: each class whose superclass is XCTestCase or another test class.
function testClassesOf(decls) {
  const tests = new Set();
  for (let grew = true; grew; ) {
    grew = false;
    for (const d of decls) {
      if (!tests.has(d.name) && (d.superclass === "XCTestCase" || tests.has(d.superclass))) {
        tests.add(d.name);
        grew = true;
      }
    }
  }
  return [...tests].sort();
}

// The UI test classes in every Swift file of a folder. An extension is not a class, so it adds none.
function swiftTestClasses(dir) {
  const files = readdirSync(dir).filter((f) => f.endsWith(".swift")).sort();
  return testClassesOf(files.flatMap((f) => swiftDecls(readFileSync(join(dir, f), "utf8"))));
}
// The UI test classes of this repo, or undefined when the folder cannot be read.
function repoTestClasses() {
  try {
    return swiftTestClasses(UI_DIR);
  } catch {
    return undefined;
  }
}
// The workflow files and the UI scripts of this repo, for kr9, or undefined when the folder cannot be read.
function repoCiFiles() {
  try {
    const dir = resolve(ROOT, ".github/workflows");
    const flows = readdirSync(dir)
      .filter((f) => /\.ya?ml$/.test(f))
      .sort()
      .map((f) => ({ file: `.github/workflows/${f}`, text: readFileSync(resolve(dir, f), "utf8") }));
    return [...flows, { file: "scripts/ci-sim.sh", text: readOrNull(resolve(ROOT, "scripts/ci-sim.sh")) }];
  } catch {
    return undefined;
  }
}

// ---- The audit call, aud1 and aud2 ----
// One call with every audit type judges contrast on a screen that its own text-size checks have moved
// (audit-contrast-sampling). auditContrastFirst splits the types into calls, so it is the one
// place that may call performAccessibilityAudit.
const AUDIT_TOKEN = /\bperformAccessibilityAudit\b/g;
// The helper's whole body, pinned: a looser match lets a filter or a condition drop the contrast call.
const AUDIT_BODY = 'guard Self.auditsOn else { return } for pass in auditPasses(types) { try performAccessibilityAudit(for: pass, handler) }';
// Its default is pinned too: a call that names no type must get them all.
const AUDIT_DEFAULT = /\bfunc auditContrastFirst\(for types: \w+ = \.all,/;
const auditCallsIn = (code) => (code.match(AUDIT_TOKEN) ?? []).length;

// The text between the braces of each func auditContrastFirst, in code that swiftCode has already read.
function auditHelperBodies(code) {
  return [...code.matchAll(/\bfunc auditContrastFirst\b[^{}]*\{/g)].map((head) => {
    const start = head.index + head[0].length;
    let i = start;
    for (let depth = 1; i < code.length; i++) {
      if (code[i] === "{") depth++;
      else if (code[i] === "}" && --depth === 0) break;
    }
    return code.slice(start, i);
  });
}

// files: one { name, text } per Swift file of the UI test target.
function auditCallChecks(files) {
  const read = files.map((f) => {
    const code = swiftCode(f.text);
    return { name: f.name, code, bodies: auditHelperBodies(code) };
  });
  const outside = read
    .map((f) => ({ name: f.name, n: auditCallsIn(f.code) - f.bodies.reduce((sum, b) => sum + auditCallsIn(b), 0) }))
    .filter((f) => f.n !== 0);
  const bodies = read.flatMap((f) => f.bodies);
  return [
    {
      id: "aud1",
      label: "aud1 performAccessibilityAudit is called only inside auditContrastFirst",
      ok: files.length > 0 && outside.length === 0,
      detail: files.length === 0 ? "no UI test sources" : outside.map((f) => `${f.name} calls it ${f.n} time(s) outside the helper`).join("; "),
    },
    {
      id: "aud2",
      label: "aud2 one auditContrastFirst makes one audit call per entry of auditPasses",
      ok: bodies.length === 1 && bodies[0].replace(/\s+/g, " ").trim() === AUDIT_BODY && read.some((f) => AUDIT_DEFAULT.test(f.code)),
      detail: bodies.length === 1 ? `its body is not "${AUDIT_BODY}", or its default is not .all` : `found ${bodies.length} func auditContrastFirst, want 1`,
    },
  ];
}
const auditSources = (dir = UI_DIR) => (existsSync(dir) ? readdirSync(dir, { recursive: true }).filter((n) => n.endsWith(".swift")).map((name) => ({ name, text: readFileSync(join(dir, name), "utf8") })) : []);

// The commands of a run script, one per line. A backslash at a line end joins the next line. A #
// starts a comment only outside quotes and after a space, as sh reads it.
function shellLines(text) {
  return joinContinued(String(text)).split("\n").map(shellStrip).map((l) => l.trim());
}
function shellStrip(line) {
  let quote = null;
  for (let i = 0; i < line.length; i++) {
    const c = line[i];
    if (quote) {
      if (c === quote) quote = null;
    } else if (c === '"' || c === "'") {
      quote = c;
    } else if (c === "#" && (i === 0 || /\s/.test(line[i - 1]))) {
      return line.slice(0, i);
    }
  }
  return line;
}

// The make -n expansion of one make line, with the UI_TEST that its step sets and any extra env.
// extraArgs are make variables on the command line, such as KNOWN_RED=1, as the pro workflow passes them.
function expandLine(makefile, targets, uiTest, extraEnv = {}, extraArgs = []) {
  if (targets.length === 0) return { error: "a make line names no target" };
  const env = uiTest === undefined ? { ...extraEnv } : { ...extraEnv, UI_TEST: uiTest };
  const r = makeRun(makefile, ["-n", ...targets, ...extraArgs], env);
  return r.ok ? { text: joinContinued(r.out) } : { error: `make -n ${targets.join(" ")} failed: ${r.err}` };
}

// What one job runs: the expansion of each make line in its run scripts, or the error that stopped it.
// extraEnv is the runner's env for the make run, such as SIM_UDID from $GITHUB_ENV.
function jobTests(job, makefile, classes, extraEnv = {}) {
  const parts = [];
  for (const step of steps(job)) {
    if (typeof step.run !== "string") continue;
    const uiTest = stepEnv(job, step, "UI_TEST");
    for (const line of shellLines(step.run)) {
      if (!/^make(\s|$)/.test(line)) continue;
      const targets = line
        .split(/\s+/)
        .slice(1)
        .filter((t) => t !== "" && !t.startsWith("-") && !t.includes("="));
      parts.push(expandLine(makefile, targets, uiTest, extraEnv));
    }
  }
  const error = parts.find((p) => p.error)?.error;
  const text = parts.map((p) => p.text ?? "").join("\n");
  // The classes a run selects: the -only-testing set, or every class, less the -skip-testing set.
  const only = flagsIn(text, ONLY_FLAG);
  const skip = skippedClasses(text);
  const base = only.size > 0 ? [...only] : classes;
  return { error, text, ui: UI_RUN.test(text), selected: base.filter((c) => !skip.has(c)).sort() };
}

// The simulator id that CI sets in $GITHUB_ENV. A test runs make and the shell with this fake one.
const CI_UDID = "TEST-UDID-1234";
const CI_DESTINATION = `platform=iOS Simulator,id=${CI_UDID}`;

// The argument list that xcodebuild gets from one printed command. sh runs the line, with xcodebuild
// set to a shell function that prints each argument on its own line, so no Xcode runs. sh expands
// $SIM_UDID from the environment, as the runner's shell does.
function xcodebuildArgs(line) {
  const shim = 'xcodebuild() { for a in "$@"; do printf "%s\\n" "$a"; done; }';
  const r = spawnSync("sh", ["-c", `${shim}\n${line}`], {
    cwd: ROOT,
    encoding: "utf8",
    env: { ...process.env, SIM_UDID: CI_UDID },
  });
  if (r.error) throw new Error(`sh cannot run (${r.error.message})`);
  if (r.status !== 0) throw new Error(`sh could not run the line (${(r.stderr ?? "").trim()})`);
  return r.stdout.replace(/\n$/, "").split("\n");
}

// The value after -destination in an argument list, or undefined when there is none.
function destinationOf(argv) {
  const i = argv.indexOf("-destination");
  return i < 0 ? undefined : argv[i + 1] ?? "";
}

// k6 for one UI-test job: each xcodebuild test line in its make expansion must get the real UDID.
function udidOfJob(job) {
  if (job.error) return { ok: false, detail: job.error };
  const lines = job.text.split("\n").filter((l) => /\bxcodebuild test\b/.test(l));
  if (lines.length === 0) return { ok: false, detail: "no xcodebuild test line in its make expansion" };
  const seen = [];
  for (const line of lines) {
    try {
      seen.push(destinationOf(xcodebuildArgs(line)) ?? "no -destination");
    } catch (e) {
      return { ok: false, detail: e.message };
    }
  }
  return {
    ok: seen.every((d) => d === CI_DESTINATION),
    detail: `xcodebuild gets destination ${seen.join(" | ")}; want ${CI_DESTINATION}`,
  };
}

// The checks k1 to k6. Each reads one input: the Makefile through make, the Swift classes, or the
// milestone workflow's jobs. A read that fails makes its check fail, and the detail says why.
function uiTestChecks({ makefile, classes, msDoc, msErr }) {
  const LABEL = {
    k1: "k1 DUO_UI_TESTS in the Makefile equals the Duo classes scanned from native/ManifestUITests",
    k2: "k2 make -n ui-test skips each Duo class",
    k3: "k3 milestone.yml has two UI-test jobs, part-a and part-b, and neither runs a Duo class",
    k4: "k4 each UI-test job creates its simulator on runtime iOS-27-1",
    k5: "k5 each UI test class is in exactly one of UI_TESTS_A, the B set and DUO_UI_TESTS; no class drops out",
    k6: "k6 each UI-test job's xcodebuild gets the simulator id that CI sets",
    k7: "k7 UI_TESTS_B1 and UI_TESTS_B2 are set, non-empty, and name only UI test classes outside Duo and A, with no overlap",
    k8: "k8 each UI test class outside Duo runs in exactly one pro shard, and the B shards run what make ui-b runs",
    k8flag: "k8flag with KNOWN_RED=1 each UI test class outside Duo still runs in exactly one pro shard",
  };
  const out = [];
  const add = (id, fn) => {
    let r;
    try {
      r = fn();
    } catch (e) {
      r = { ok: false, detail: e.message };
    }
    out.push({ label: LABEL[id], ok: Boolean(r.ok), detail: r.detail ?? "" });
  };
  if (typeof makefile !== "string" || !Array.isArray(classes)) {
    const why = [typeof makefile === "string" ? "" : "no Makefile", Array.isArray(classes) ? "" : "no UI test sources"]
      .filter(Boolean)
      .join("; ");
    for (const id of Object.keys(LABEL)) out.push({ label: LABEL[id], ok: false, detail: why });
    return out;
  }
  const duo = duoOf(classes);

  add("k1", () => {
    const v = makeVars(makefile, ["DUO_UI_TESTS"]).DUO_UI_TESTS;
    if (v.origin === "undefined") {
      return { ok: false, detail: `DUO_UI_TESTS is not set in the Makefile; scanned Duo classes: ${duo.join(" ") || "none"}` };
    }
    const listed = listOf(v.value);
    const missing = duo.filter((c) => !listed.includes(c));
    const extra = listed.filter((c) => !duo.includes(c));
    return {
      ok: missing.length === 0 && extra.length === 0,
      detail: `not listed: ${missing.join(" ") || "none"}; listed but not a Duo class: ${extra.join(" ") || "none"}`,
    };
  });

  add("k2", () => {
    const r = makeRun(makefile, ["-n", "ui-test"]);
    if (!r.ok) return { ok: false, detail: `make -n ui-test failed: ${r.err}` };
    const skipped = flagsIn(joinContinued(r.out), CLASS_SKIP_FLAG);
    const missing = duo.filter((c) => !skipped.has(c));
    return {
      ok: duo.length > 0 && missing.length === 0,
      detail: `ui-test does not skip: ${missing.join(" ") || (duo.length ? "none" : "no Duo class scanned")}`,
    };
  });

  const jobs = msDoc && isMap(msDoc.jobs) ? Object.entries(msDoc.jobs).filter(([, j]) => isMap(j)) : undefined;
  let ran = [];
  let ranErr;
  try {
    ran = (jobs ?? []).map(([id, job]) => ({ id, job, ...jobTests(job, makefile, classes, { SIM_UDID: CI_UDID }) }));
  } catch (e) {
    ranErr = e.message;
  }
  const uiJobs = ran.filter((j) => j.ui);
  const gate = () => {
    if (jobs === undefined) return { ok: false, detail: msErr ?? "no milestone workflow" };
    if (ranErr !== undefined) return { ok: false, detail: ranErr };
    return null;
  };

  add("k3", () => {
    const gated = gate();
    if (gated) return gated;
    const errs = ran.filter((j) => j.error).map((j) => `${j.id}: ${j.error}`);
    if (errs.length > 0) return { ok: false, detail: errs.join("; ") };
    const ids = uiJobs.map((j) => j.id).sort();
    const duoRuns = uiJobs.flatMap((j) =>
      j.selected.filter((c) => c.startsWith("Duo")).map((c) => `${j.id} runs ${c}`)
    );
    return {
      ok: JSON.stringify(ids) === JSON.stringify(UI_JOB_IDS) && duoRuns.length === 0,
      detail: `UI-test jobs: ${ids.join(", ") || "none"}; ${duoRuns.join("; ") || "no Duo class run"}`,
    };
  });

  add("k4", () => {
    const gated = gate();
    if (gated) return gated;
    const bad = uiJobs.filter((j) => !shellLines(runText(j.job)).some((l) => SIM_IOS_27_1.test(l))).map((j) => j.id);
    return {
      ok: uiJobs.length > 0 && bad.length === 0,
      detail: `UI-test jobs with no simctl create on iOS-27-1: ${bad.join(", ") || (uiJobs.length ? "none" : "no UI-test job")}`,
    };
  });

  add("k5", () => {
    const gated = gate();
    if (gated) return gated;
    const named = makeVars(makefile, ["UI_TESTS_A"]).UI_TESTS_A;
    if (named.origin === "undefined") return { ok: false, detail: "UI_TESTS_A is not set in the Makefile" };
    const a = listOf(named.value);
    const b = classes.filter((c) => !a.includes(c) && !duo.includes(c));
    const unknown = a.filter((c) => !classes.includes(c));
    const both = a.filter((c) => duo.includes(c));
    const first = uiJobs.find((j) => j.id === UI_JOB_IDS[0]);
    const second = uiJobs.find((j) => j.id === UI_JOB_IDS[1]);
    if (!first || !second) return { ok: false, detail: "no UI-test job part-a and one part-b" };
    const covered = [...first.selected, ...second.selected];
    const dropped = classes.filter((c) => !duo.includes(c) && !covered.includes(c));
    const twice = [...new Set(covered.filter((c, idx) => covered.indexOf(c) !== idx))];
    return {
      ok:
        a.length > 0 &&
        unknown.length === 0 &&
        both.length === 0 &&
        sameList(first.selected, a) &&
        sameList(second.selected, b) &&
        dropped.length === 0 &&
        twice.length === 0,
      detail:
        `A: ${a.join(" ") || "empty"}; part-a runs ${first.selected.join(" ") || "none"}; ` +
        `part-b runs ${second.selected.join(" ") || "none"}; unknown ${unknown.join(" ") || "none"}; ` +
        `in A and Duo ${both.join(" ") || "none"}; dropped ${dropped.join(" ") || "none"}; ` +
        `twice ${twice.join(" ") || "none"}`,
    };
  });

  // The pro shards: the A list and the two B lists are each set, non-empty and disjoint, and name no Duo class.
  add("k7", () => {
    const vars = makeVars(makefile, ["UI_TESTS_A", "UI_TESTS_B1", "UI_TESTS_B2"]);
    const problems = [];
    const lists = {};
    for (const name of ["UI_TESTS_B1", "UI_TESTS_B2"]) {
      const v = vars[name];
      if (v.origin === "undefined") {
        problems.push(`${name} is not set in the Makefile`);
        continue;
      }
      const words = listOf(v.value);
      lists[name] = words;
      if (words.length === 0) problems.push(`${name} is empty, so its target runs every class`);
      const unknown = words.filter((c) => !classes.includes(c));
      if (unknown.length > 0) problems.push(`${name} names ${unknown.join(" ")}, which is no UI test class`);
      const inDuo = words.filter((c) => duo.includes(c));
      if (inDuo.length > 0) problems.push(`${name} names Duo class ${inDuo.join(" ")}`);
    }
    if (vars.UI_TESTS_A.origin !== "undefined") lists.UI_TESTS_A = listOf(vars.UI_TESTS_A.value);
    for (const [x, y] of [["UI_TESTS_A", "UI_TESTS_B1"], ["UI_TESTS_A", "UI_TESTS_B2"], ["UI_TESTS_B1", "UI_TESTS_B2"]]) {
      if (!lists[x] || !lists[y]) continue;
      const both = lists[x].filter((c) => lists[y].includes(c));
      if (both.length > 0) problems.push(`${both.join(" ")} is in ${x} and in ${y}`);
    }
    return { ok: problems.length === 0, detail: problems.join("; ") };
  });

  // The four pro shards, one make target each. Each class outside Duo runs in exactly one of them, Duo in none, and the
  // three B shards together run what make ui-b runs (the milestone's part-b). UI_TEST is echo, so make prints each
  // flag with its leading dash: with no UI_TEST, make reads a dash that starts an expanded line as an ignore-error mark.
  const PRO_SHARDS = ["ui-a", "ui-b1", "ui-b2", "ui-b3"];
  // The pro-shard claim, with the make arguments given: [] for the default run, and KNOWN_RED=1 for the
  // pro workflow's run. Returns the problems, one string each.
  const proShardProblems = (extraArgs) => {
    const shards = PRO_SHARDS.map((target) => {
      const r = expandLine(makefile, [target], "echo", {}, extraArgs);
      if (r.error) return { target, error: r.error };
      const only = flagsIn(r.text, ONLY_FLAG);
      const skip = skippedClasses(r.text, target, extraArgs);
      return { target, selected: (only.size > 0 ? [...only] : classes).filter((c) => !skip.has(c)) };
    });
    const broken = shards.filter((s) => s.error).map((s) => s.error);
    if (broken.length > 0) return broken;
    const runsIn = (c) => shards.filter((s) => s.selected.includes(c)).map((s) => s.target);
    const outside = classes.filter((c) => !duo.includes(c));
    const problems = [];
    const none = outside.filter((c) => runsIn(c).length === 0);
    if (none.length > 0) problems.push(`${none.join(" ")} run in no pro shard`);
    const more = outside.filter((c) => runsIn(c).length > 1);
    if (more.length > 0) problems.push(`${more.join(" ")} run in more than one pro shard`);
    const inDuo = duo.filter((c) => runsIn(c).length > 0);
    if (inDuo.length > 0) problems.push(`Duo ${inDuo.join(" ")} runs in a pro shard`);
    const whole = expandLine(makefile, ["ui-b"], "echo", {}, extraArgs);
    if (whole.error) {
      problems.push(whole.error);
    } else {
      const only = flagsIn(whole.text, ONLY_FLAG);
      const skip = skippedClasses(whole.text, "ui-b", extraArgs);
      const partB = (only.size > 0 ? [...only] : classes).filter((c) => !skip.has(c));
      const bShards = [...new Set(shards.filter((s) => s.target !== "ui-a").flatMap((s) => s.selected))];
      if (!sameList(bShards, partB)) problems.push(`the B shards run ${bShards.sort().join(" ") || "none"}, not what make ui-b runs`);
    }
    return problems;
  };
  const verdict = (problems) => ({ ok: problems.length === 0, detail: problems.join("; ") });
  add("k8", () => verdict(proShardProblems([])));
  // k8flag: the same claim in the pro workflow's run, where the pro shards also skip the known-red methods.
  add("k8flag", () => verdict(proShardProblems(["KNOWN_RED=1"])));

  // k6 has one result per UI-test job, so a red shows which job's destination is wrong.
  const gated6 = gate();
  if (gated6) out.push({ label: `${LABEL.k6}: ${gated6.detail}`, ok: false, detail: gated6.detail });
  else if (uiJobs.length === 0) out.push({ label: `${LABEL.k6}: no UI-test job`, ok: false, detail: "" });
  else
    for (const j of uiJobs) {
      const r = udidOfJob(j);
      out.push({ label: `k6 ${j.id} the simulator id reaches xcodebuild as the real UDID`, ok: r.ok, detail: r.detail });
    }

  return out;
}

// ---- The known-red list, kr1 to kr4 and kr7 ----
// UI_KNOWN_RED names the Class/method ids that the pro-ui pull request run skips. Its four pro shards (ui-a, ui-b1,
// ui-b2, ui-b3) add one -skip-testing per id when KNOWN_RED=1 is on the make line, and no target skips a listed id without it.
// Source: the owner's answers, page item 133, option a, 2026-11-28 21:53 CST (the armed audit), and page item 134 d,
// 2026-11-28 23:48 CST, which the coordinator read as covering the Orphaned composer audit (2026-11-28 23:54 CST).
// Only the pro-ui run skips them: the milestone and local runs still run every class.
const KNOWN_RED_SHARDS = ["ui-a", "ui-b1", "ui-b2", "ui-b3"];
const KNOWN_RED_OFF = ["ui-test", "ui-b"];
// The two ids the owner's grants name, each with the debt slug that must name it. A listed id must be one of these.
// The debt names each id as Class.method (dotted), the form kr4 matches; the Makefile keeps Class/method.
const KNOWN_RED_GRANTS = {
  "PackageStampUITests/testAccessibilityAuditStampRemoveArmed": "native-armed-audit-misses-ask",
};
const KNOWN_RED_DEBT_SLUGS = [...new Set(Object.values(KNOWN_RED_GRANTS))];
const readKnownRedDebts = () =>
  Object.fromEntries(KNOWN_RED_DEBT_SLUGS.map((slug) => [slug, readOrNull(resolve(ROOT, "docs/debts", `${slug}.md`))]));
const KNOWN_RED_NONE = "UI_KNOWN_RED lists no id in the Makefile";
const swiftSources = () => (existsSync(UI_DIR) ? readdirSync(UI_DIR).filter((n) => n.endsWith(".swift")).map((n) => readFileSync(join(UI_DIR, n), "utf8")) : []);
const methodSkipsIn = (text) => [...new Set([...text.matchAll(METHOD_SKIP_FLAG)].map((m) => m[1]))];

function knownRedChecks({ makefile, classes, debtTexts, swiftTexts }) {
  const LABEL = {
    kr1: "kr1 each UI_KNOWN_RED id is Class/method, naming a UI test class and a test method in that class's file",
    kr2: "kr2 with KNOWN_RED=1, make ui-a, ui-b1, ui-b2 and ui-b3 skip exactly the listed ids, and add no other skip",
    kr3: "kr3 without KNOWN_RED no target skips a listed id, and ui-test and ui-b skip none even with it",
    kr4: "kr4 each id the owner's grants name is named, as Class.method, in its own debt and in no other debt",
    kr7: "kr7 UI_KNOWN_RED holds exactly the two ids the owner's grants name, no more and no fewer",
  };
  const out = [];
  const add = (id, fn) => {
    let r;
    try {
      r = fn();
    } catch (e) {
      r = { ok: false, detail: e.message };
    }
    out.push({ label: LABEL[id], ok: Boolean(r.ok), detail: r.detail ?? "" });
  };
  if (typeof makefile !== "string" || !Array.isArray(classes)) {
    for (const id of Object.keys(LABEL)) out.push({ label: LABEL[id], ok: false, detail: "no Makefile or no UI test sources" });
    return out;
  }
  const ids = listOf(makeVars(makefile, ["UI_KNOWN_RED"]).UI_KNOWN_RED.value);
  const verdict = (problems) => ({ ok: problems.length === 0, detail: problems.join("; ") });
  const expand = (target, args) => expandLine(makefile, [target], "echo", {}, args);

  add("kr1", () => {
    if (ids.length === 0) return { ok: false, detail: KNOWN_RED_NONE };
    const problems = [];
    for (const id of ids) {
      const [cls, method, ...rest] = id.split("/");
      if (!method || rest.length > 0) problems.push(`${id} is not Class/method`);
      else if (!classes.includes(cls)) problems.push(`${id} names ${cls}, which is no UI test class`);
      else {
        const file = swiftTexts.find((t) => new RegExp(`\\bclass ${cls}\\b`).test(t)) ?? "";
        if (!new RegExp(`\\bfunc ${method}\\s*\\(`).test(file)) problems.push(`${id} names no test method in ${cls}`);
      }
    }
    return verdict(problems);
  });

  add("kr2", () => {
    if (ids.length === 0) return { ok: false, detail: KNOWN_RED_NONE };
    const problems = [];
    for (const t of KNOWN_RED_SHARDS) {
      const plain = expand(t, []);
      const flagged = expand(t, ["KNOWN_RED=1"]);
      if (plain.error || flagged.error) {
        problems.push(plain.error ?? flagged.error);
        continue;
      }
      const want = [...flagsIn(plain.text, CLASS_SKIP_FLAG), ...ids].sort();
      const got = [...flagsIn(flagged.text, CLASS_SKIP_FLAG), ...methodSkipsIn(flagged.text)].sort();
      if (!sameList(got, want)) problems.push(`${t} with KNOWN_RED=1 skips ${got.join(" ") || "none"}; want ${want.join(" ")}`);
    }
    return verdict(problems);
  });

  add("kr3", () => {
    if (ids.length === 0) return { ok: false, detail: KNOWN_RED_NONE };
    const problems = [];
    const check = (t, args) => {
      const r = expand(t, args);
      if (r.error) return problems.push(r.error);
      const hit = methodSkipsIn(r.text).filter((x) => ids.includes(x));
      if (hit.length > 0) problems.push(`${t} skips ${hit.join(" ")}${args.length ? " with KNOWN_RED=1" : " without KNOWN_RED"}`);
    };
    for (const t of KNOWN_RED_SHARDS) check(t, []);
    for (const t of KNOWN_RED_OFF) check(t, ["KNOWN_RED=1"]);
    return verdict(problems);
  });

  add("kr4", () => {
    const gone = KNOWN_RED_DEBT_SLUGS.filter((slug) => debtTexts[slug] == null);
    if (gone.length > 0) return verdict(gone.map((slug) => `docs/debts/${slug}.md is missing`));
    const problems = [];
    // The grants are the claim, so a granted id the list lacks still gets its debt checked. kr7 fails any extra id.
    for (const id of Object.keys(KNOWN_RED_GRANTS)) {
      const dotted = new RegExp(`\\b${id.replace("/", "\\.")}(?!\\w)`);
      const named = KNOWN_RED_DEBT_SLUGS.filter((slug) => dotted.test(debtTexts[slug]));
      if (named.length !== 1 || named[0] !== KNOWN_RED_GRANTS[id]) {
        problems.push(`${id} is named as Class.method in ${named.join(", ") || "no debt"}, want only ${KNOWN_RED_GRANTS[id]}`);
      }
    }
    return verdict(problems);
  });

  add("kr7", () => {
    if (ids.length === 0) return { ok: false, detail: KNOWN_RED_NONE };
    const granted = Object.keys(KNOWN_RED_GRANTS);
    if (sameList(ids, granted)) return { ok: true };
    return { ok: false, detail: `UI_KNOWN_RED holds ${ids.join(" ")}; the owner's grants name ${granted.join(" ")}` };
  });
  return out;
}

// ---- The method-level skips, kr8 and kr9 ----
// A Class/method skip is allowed in two places: the granted ids, on a pro shard with KNOWN_RED=1, and the DUO_CLOSED_TESTS
// ids, on ui-duo-flat. kr8 reads every make target, with KNOWN_RED off and on. kr9 reads each workflow
// and script a UI job runs, so a skip written outside the Makefile fails too.
// Every make target, each rule head. A recipe can reach the test runner through any variable, so kr8 reads them all.
function makeTargetsOf(makefile) {
  const found = [];
  for (const line of makefile.split("\n")) {
    const head = /^([A-Za-z][\w.-]*)\s*:(?!=)/.exec(line);
    if (head && !found.includes(head[1])) found.push(head[1]);
  }
  return found;
}
// Every string in a parsed workflow, keys included, so a skip in any value is read.
function stringsIn(v, out = []) {
  if (typeof v === "string") out.push(v);
  else if (Array.isArray(v)) for (const x of v) stringsIn(x, out);
  else if (isMap(v)) {
    for (const [k, x] of Object.entries(v)) {
      out.push(k);
      stringsIn(x, out);
    }
  }
  return out;
}
// The method-level ids one target may skip. A pro shard takes the granted ids only with KNOWN_RED=1, and ui-duo-flat takes
// the DUO_CLOSED_TESTS and DUO_STACKED_TESTS ids the Makefile lists. Every other target takes none.
function methodSkipAllowed(target, args, duoClosed) {
  if (KNOWN_RED_SHARDS.includes(target)) return args.includes("KNOWN_RED=1") ? Object.keys(KNOWN_RED_GRANTS) : [];
  if (target === "ui-duo-flat") return duoClosed;
  return [];
}

function methodSkipChecks({ makefile, ownFiles, ciFiles }) {
  const LABEL = {
    kr8: "kr8 each method-level skip in any make target is a granted id on a pro shard with KNOWN_RED=1, or a DUO_CLOSED_TESTS or DUO_STACKED_TESTS id on ui-duo-flat",
    kr9: "kr9 no workflow or script a UI job runs holds a method-level skip; a skip belongs in the Makefile, where kr8 reads it",
  };
  const out = [];
  const add = (id, fn) => {
    let r;
    try {
      r = fn();
    } catch (e) {
      r = { ok: false, detail: e.message };
    }
    out.push({ label: LABEL[id], ok: Boolean(r.ok), detail: r.detail ?? "" });
  };

  add("kr8", () => {
    if (typeof makefile !== "string") return { ok: false, detail: "no Makefile" };
    const skipVars = makeVars(makefile, ["DUO_CLOSED_TESTS", "DUO_STACKED_TESTS"]);
    const duoClosed = [...listOf(skipVars.DUO_CLOSED_TESTS.value), ...listOf(skipVars.DUO_STACKED_TESTS.value)];
    const problems = [];
    for (const target of makeTargetsOf(makefile)) {
      for (const args of [[], ["KNOWN_RED=1"]]) {
        const r = expandLine(makefile, [target], "echo", {}, args);
        if (r.error) {
          problems.push(r.error);
          continue;
        }
        const allowed = methodSkipAllowed(target, args, duoClosed);
        const extra = methodSkipsIn(r.text).filter((id) => !allowed.includes(id));
        if (extra.length > 0) {
          problems.push(`${target}${args.length ? " with KNOWN_RED=1" : ""} skips ${extra.join(" ")}; the grants allow ${allowed.join(" ") || "none here"}`);
        }
      }
    }
    return { ok: problems.length === 0, detail: problems.join("; ") };
  });

  add("kr9", () => {
    if (!Array.isArray(ciFiles)) return { ok: false, detail: "the workflow files and scripts cannot be read" };
    if (ciFiles.length === 0) return { ok: false, detail: "the file list is empty" };
    const problems = [];
    const scanned = new Set();
    // A file named twice is read once. The milestone files are scanned when they read; a null one fails its own parse check.
    const scan = (file, text) => {
      if (scanned.has(file)) return;
      scanned.add(file);
      let lines;
      if (file.endsWith(".yml")) {
        try {
          lines = stringsIn(parseWorkflow(text)).flatMap((s) => shellLines(s));
        } catch (e) {
          problems.push(`${file} does not parse: ${e.message}`);
          return;
        }
      } else lines = shellLines(text);
      const ids = [...new Set(lines.flatMap((l) => methodSkipsIn(l)))];
      if (ids.length > 0) problems.push(`${file} holds a method-level skip ${ids.join(" ")}; a skip belongs in the Makefile, where kr8 reads it`);
    };
    for (const { file, text } of ownFiles) if (text != null) scan(file, text);
    for (const { file, text } of ciFiles) {
      if (text == null) problems.push(`${file} is unread`);
      else if (text === "") problems.push(`${file} is empty`);
      else scan(file, text);
    }
    return { ok: problems.length === 0, detail: problems.join("; ") };
  });
  return out;
}

let failures = 0;
let checks = 0;
function expect(label, cond, detail = "") {
  checks++;
  if (cond) {
    console.log(`ok   ${label}`);
  } else {
    failures++;
    console.log(`FAIL ${label}${detail ? `\n     ${detail}` : ""}`);
  }
}

const readOrNull = (path) => {
  try {
    return readFileSync(path, "utf8");
  } catch {
    return null;
  }
};

// checks.yml, read once. Every repo check on this file uses this text.
const WORKFLOW_TEXT = readOrNull(WORKFLOW);

// The repo's own files.
{
  const wf = WORKFLOW_TEXT;
  const st = readOrNull(STAMP);
  const al = readOrNull(ALARM);
  if (wf === null) expect(`cannot read ${WORKFLOW}`, false);
  if (st === null) expect(`cannot read ${STAMP}`, false);
  for (const r of checkAll(wf, st)) expect(r.label, r.ok, r.detail);
  expect(`3c checks.yml has one ste-lint uses: at @${ACTION_PIN}`, steLintAtStable(wf), `ste-lint refs: ${JSON.stringify(steLintRefsIn(wf))}`);
  for (const r of alarmChecks(al, wf)) expect(r.label, r.ok, r.detail);
}

// The milestone workflow and the milestone-due job, read from the repo.
{
  const results = milestoneChecks({
    msText: readOrNull(MILESTONE),
    wfText: WORKFLOW_TEXT,
    read: readRepo,
    makefile: readOrNull(MAKEFILE),
    classes: repoTestClasses(),
    ciFiles: repoCiFiles(),
  });
  for (const r of results) expect(r.label, r.ok, r.detail);
}

// The milestone-proof job and its place in the rollup and ci-done, read from the repo.
{
  let jobs;
  try {
    const text = WORKFLOW_TEXT;
    jobs = text === null ? undefined : parseWorkflow(text).jobs;
  } catch {
    jobs = undefined;
  }
  if (jobs === undefined) expect(`${PROOF} checks: ${WORKFLOW} parses`, false, "no parsed jobs map");
  else for (const r of milestoneProofChecks(jobs)) expect(r.label, r.ok, r.detail);
}

// The dispatch switch (m1) and the merge ignore list (m2), read from the repo. The other workflows' names come from their files.
{
  let names = [];
  let namesOk = true;
  try {
    const dir = resolve(ROOT, ".github/workflows");
    names = readdirSync(dir)
      .filter((f) => /\.ya?ml$/.test(f) && resolve(dir, f) !== MILESTONE)
      .map((f) => parseWorkflow(readFileSync(resolve(dir, f), "utf8")).name)
      .filter((n) => typeof n === "string");
  } catch {
    namesOk = false;
  }
  const wfText = WORKFLOW_TEXT;
  const results = [
    dispatchCheck(wfText),
    ...ignoreChecks({
      stampText: readOrNull(STAMP),
      msText: readOrNull(MILESTONE),
      wfText,
      otherNames: namesOk ? names : null,
    }),
  ];
  for (const r of results) expect(r.label, r.ok, r.detail);
}

// Self-test. Fixture text is built from arrays, not template literals, so the YAML
// ${{ }} expressions are never read as JS interpolation.
const NEEDS =["suite", "screens", "scope", "native", "zizmor", "checks"];
const DRAFT_IF = "    if: ${{ !github.event.pull_request.draft }}";
const NATIVE_IF =
  "    if: ${{ !cancelled() && needs.suite.result == 'success' && !github.event.pull_request.draft }} don't # github.event_name is only a comment here";
const STE_IF =
  "    if: \"${{ needs.suite.result == 'success' && !github.event.pull_request.draft && github.ref != 'refs/heads/x # y' }}\"";
const STE_IF_NO_DRAFT =
  "    if: \"${{ needs.suite.result == 'success' && github.ref != 'refs/heads/x # y' }}\"";
const STE_IF_RED =
  "    if: \"${{ needs.suite.result == 'success' && !github.event.pull_request.draft && github.ref != 'refs/heads/x # y' && github.event_name == 'push' }}\"";

const MERGE_GROUP = "  merge_group:";
const BASE_LINE =
  "          BASE: ${{ github.event.pull_request.base.sha || github.event.merge_group.base_sha || github.event.before }}";
const DIFF_IF = '          if [ "$EVENT" = pull_request ] || [ "$EVENT" = merge_group ]; then';

const PRE_TEXT =
  [
    "name: test",
    "on:",
    "  push:",
    "    branches: [main]",
    "  pull_request:",
    "    branches: [main]",
    "    # ready_for_review starts the native job once a draft is marked ready.",
    "    types: [opened, synchronize, reopened, ready_for_review]",
    MERGE_GROUP,
    "permissions:",
    "  contents: read",
    "jobs:",
    "  suite:",
    "    runs-on: ubuntu-latest",
    DRAFT_IF,
    "    steps:",
    "      - uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7.0.1",
    "        with:",
    "          persist-credentials: false",
    "      # A run block is text: the fake pin and the lone apostrophe below are not steps.",
    "      - name: block scalar text is not a step",
    "        run: |",
    "          # uses: swlshiv/claude-settings/actions/all-jobs-passed@main",
    "          echo \"don't read this line as a pin or a step\"",
    "      - run: npm test",
    "  scope:",
    "    runs-on: ubuntu-latest",
    DRAFT_IF,
    "    outputs:",
    "      native: ${{ steps.d.outputs.native }}",
    "    steps:",
    "      - id: d",
    "        env:",
    "          EVENT: ${{ github.event_name }}",
    BASE_LINE,
    "        run: |",
    DIFF_IF,
    "            git diff --name-only \"$BASE\" HEAD",
    "          fi",
    "          echo \"native=true\" >> \"$GITHUB_OUTPUT\"",
    "  screens:",
    "    needs: scope",
    DRAFT_IF,
    "    runs-on: macos-26",
    "    steps:",
    "      - name: path scope is step-level",
    "        if: ${{ needs.scope.outputs.native == 'true' }}",
    "        run: npm run check:screens",
    "  native:",
    "    needs: [suite, scope]",
    NATIVE_IF,
    "    runs-on: macos-26",
    "    steps:",
    "      - name: skip on a draft at step level",
    "        if: ${{ !github.event.pull_request.draft }}",
    "        run: swift test --package-path native/ManifestKit",
    "  zizmor:",
    "    runs-on: ubuntu-latest",
    DRAFT_IF,
    "    steps:",
    "      - uses: zizmorcore/zizmor-action@85b2b9fb8e3325e7a23d7d0a9d7ba5ae0f999e3e # v0.7.1",
    "  checks:",
    "    needs: suite",
    STE_IF,
    "    runs-on: ubuntu-latest",
    "    steps:",
    `      - uses: ${ACTIONS}ste-lint@${ACTION_PIN} # tracks claude-settings stable`,
    "  ci-done:",
    "    needs: [suite, screens, scope, native, zizmor, checks]",
    "    if: ${{ !cancelled() && !github.event.pull_request.draft && github.event_name == 'pull_request' }}",
    "    runs-on: ubuntu-latest",
    "    steps:",
    `      - uses: ${ACTIONS}ci-done-comment@${ACTION_PIN} # main 2026-11-03`,
    "        with:",
    "          needs: ${{ toJSON(needs) }}",
  ].join("\n") + "\n";

// The rollup job. Each red or green case varies one field.
function rollupJob(o = {}) {
  const {
    ifLine = "${{ " + ROLLUP_IF + " }}",
    pin = ACTIONS + ROLLUP + "@" + ACTION_PIN,
    withNeeds = "${{ toJSON(needs) }}",
    needs = NEEDS,
    nameLine = null,
  } = o;
  return (
    [
      `  ${ROLLUP}:`,
      ...(nameLine ? [nameLine] : []),
      "    needs:",
      ...needs.map((n) => `      - ${n}`),
      `    if: ${ifLine}`,
      "    runs-on: ubuntu-latest",
      "    steps:",
      `      - uses: ${pin}`,
      "        with:",
      `          needs: ${withNeeds}`,
    ].join("\n") + "\n"
  );
}

const wf = (o) => PRE_TEXT + rollupJob(o);
const GOOD = wf({});
const GOOD_STAMP = '{"merge":{"requiredChecks":["all-jobs-passed"]}}\n';

// Replaces one piece that must exist, so a fixture cannot go green by a silent no-op.
function mutate(src, from, to) {
  if (!src.includes(from)) throw new Error(`fixture edit did not apply: ${from}`);
  return src.replace(from, () => to);
}
// Moves every claude-settings call in a fixture to one ref, the rollup's included.
const everyPinAt = (src, ref) => src.split("@" + ACTION_PIN).join("@" + ref);

{
  const bad = checkAll(GOOD, GOOD_STAMP).filter((r) => !r.ok);
  expect(
    "fixture good: every assertion passes, with the draft guard, comment, quote and block-scalar controls",
    bad.length === 0,
    bad.map((r) => `${r.label} (${r.detail})`).join("; ")
  );
}

// The ste-lint existence and ref claim, which the repo-files block checks against the real file.
expect("fixture good: one ste-lint uses at @stable passes 3c", steLintAtStable(GOOD), `refs ${JSON.stringify(steLintRefsIn(GOOD))}`);
expect(
  "fixture red: no ste-lint uses line fails 3c",
  !steLintAtStable(mutate(GOOD, "      - uses: " + ACTIONS + "ste-lint@" + ACTION_PIN + " # tracks claude-settings stable\n", "")),
  "a checks.yml without ste-lint still passes"
);
expect(
  "fixture red: a ste-lint uses at a 40-hex sha fails 3c",
  !steLintAtStable(mutate(GOOD, "ste-lint@" + ACTION_PIN, "ste-lint@" + SHA_CALL)),
  "a 40-hex ste-lint call still passes"
);

const RED = [
  ["rollup job missing", PRE_TEXT, GOOD_STAMP, "1"],
  ["rollup job has a name key", wf({ nameLine: "    name: all jobs passed" }), GOOD_STAMP, "1"],
  ["rollup if: is !cancelled() alone", wf({ ifLine: "${{ !cancelled() }}" }), GOOD_STAMP, "2"],
  ["rollup if: is success() alone", wf({ ifLine: "${{ success() }}" }), GOOD_STAMP, "2"],
  ["rollup needs list missing zizmor", wf({ needs: NEEDS.filter((n) => n !== "zizmor") }), GOOD_STAMP, "4"],
  ["rollup needs milestone-proof before its first green run", wf({ needs: [...NEEDS, PROOF] }), GOOD_STAMP, "4"],
  ["rollup with: needs is not toJSON(needs)", wf({ withNeeds: "${{ toJSON(github) }}" }), GOOD_STAMP, "3b"],
  ["rollup pinned to @main", wf({ pin: ACTIONS + ROLLUP + "@main" }), GOOD_STAMP, "3a"],
  ["rollup pinned to a 40-hex sha", wf({ pin: ACTIONS + ROLLUP + "@" + SHA_CALL }), GOOD_STAMP, "3a"],
  ["every claude-settings pin at one 40-hex sha", everyPinAt(GOOD, SHA_CALL), GOOD_STAMP, "3a"],
  ["every claude-settings pin at @main", everyPinAt(GOOD, "main"), GOOD_STAMP, "3a"],
  ["ste-lint pinned to a 40-hex sha", mutate(GOOD, "ste-lint@" + ACTION_PIN, "ste-lint@" + SHA_CALL), GOOD_STAMP, "3c"],
  ["ste-lint pinned to @main", mutate(GOOD, "ste-lint@" + ACTION_PIN, "ste-lint@main"), GOOD_STAMP, "3c"],
  [
    "ci-done-comment pinned to a 40-hex sha",
    mutate(GOOD, "ci-done-comment@" + ACTION_PIN, "ci-done-comment@" + SHA_CALL),
    GOOD_STAMP,
    "3c",
  ],
  [
    "needed native reads a job output in its job-level if",
    mutate(GOOD, NATIVE_IF, "    if: ${{ needs.scope.outputs.native == 'true' }}"),
    GOOD_STAMP,
    "5",
  ],
  [
    "needed native has an event name after a lone apostrophe, in code",
    mutate(GOOD, NATIVE_IF, "    if: ${{ !cancelled() }} don't github.event_name"),
    GOOD_STAMP,
    "5",
  ],
  [
    "needed checks has an event name after a quoted comment opener, in code",
    mutate(GOOD, STE_IF, STE_IF_RED),
    GOOD_STAMP,
    "5",
  ],
  ["checks job-level if has no draft guard", mutate(GOOD, STE_IF, STE_IF_NO_DRAFT), GOOD_STAMP, "7"],
  ["screens does not need scope", mutate(GOOD, "    needs: scope\n", ""), GOOD_STAMP, "8"],
  [
    "screens job-level if reads an output",
    mutate(
      GOOD,
      "  screens:\n    needs: scope\n" + DRAFT_IF,
      "  screens:\n    needs: scope\n    if: ${{ needs.scope.outputs.native == 'true' && !github.event.pull_request.draft }}"
    ),
    GOOD_STAMP,
    "8",
  ],
  ["no merge_group trigger", mutate(GOOD, MERGE_GROUP + "\n", ""), GOOD_STAMP, "35"],
  ["merge_group trigger only in a comment", mutate(GOOD, MERGE_GROUP, "  # merge_group:"), GOOD_STAMP, "35"],
  [
    "BASE names the merge_group base_sha only in a comment",
    mutate(GOOD, BASE_LINE, "          BASE: ${{ github.event.pull_request.base.sha || github.event.before }} # github.event.merge_group.base_sha"),
    GOOD_STAMP,
    "36",
  ],
  [
    "scope script names merge_group only in a comment",
    mutate(GOOD, DIFF_IF, '          if [ "$EVENT" = pull_request ]; then # || [ "$EVENT" = merge_group ]'),
    GOOD_STAMP,
    "37",
  ],
  ["stamp requiredChecks names protection", GOOD, '{"merge":{"requiredChecks":["protection"]}}\n', "6"],
  ["stamp file missing", GOOD, null, "6"],
];

for (const [name, text, stamp, id] of RED) {
  const bad = checkAll(text, stamp).filter((r) => !r.ok);
  expect(
    `fixture red: ${name} fails assertion ${id}`,
    bad.some((r) => r.id === id),
    `failing: ${bad.map((r) => r.id).join(", ") || "none"}`
  );
}

const GREEN = [
  ["bare if: the rollup admits merge_group and a non-draft pull request", wf({ ifLine: ROLLUP_IF }), GOOD_STAMP],
  [
    "if: spacing inside the ${{ }} wrapper is ignored",
    wf({ ifLine: "${{always()&&(github.event_name=='merge_group'||(github.event_name=='pull_request'&&!github.event.pull_request.draft))}}" }),
    GOOD_STAMP,
  ],
  ["a merge_group trigger with types", mutate(GOOD, MERGE_GROUP, MERGE_GROUP + "\n    types: [checks_requested]"), GOOD_STAMP],
];

for (const [name, text, stamp] of GREEN) {
  const bad = checkAll(text, stamp).filter((r) => !r.ok);
  expect(`fixture green: ${name} passes`, bad.length === 0, bad.map((r) => r.label).join("; "));
}

// Milestone fixtures. The good file has two UI-test jobs, part-a and part-b. Each red case varies
// one field of it, so it fails only the assertion it names. The Makefile fixture holds the recipes
// the UI checks read, and the Swift classes are a fixed list.
const FIX_CLASSES = ["AuditSkippingTabBarUITests", "DuoHandUITests", "TallyUITests"];
// The -only-testing or -skip-testing flags for a space-separated list of class names.
const flagsFor = (flag, list) => listOf(list).map((c) => `-${flag}:ManifestUITests/${c}`).join(" ");
// One Makefile for the UI checks. Each option breaks one recipe or variable.
function fixtureMakefile(o = {}) {
  const duo = o.duo ?? "DuoHandUITests";
  const a = o.a ?? "AuditSkippingTabBarUITests";
  const uiTest = o.uiTest ?? `xcodebuild test -skip-testing:ManifestUITests/${duo}`;
  const uiA = o.uiA ?? "xcodebuild test -only-testing:ManifestUITests/AuditSkippingTabBarUITests";
  const uiB =
    o.uiB ??
    `xcodebuild test -skip-testing:ManifestUITests/${duo} -skip-testing:ManifestUITests/AuditSkippingTabBarUITests`;
  // The UI recipes run $(UI_TEST) with the test's arguments, as the Makefile does. Each uiA or uiB
  // text starts with "xcodebuild test", and that word is what the recipe swaps for $(UI_TEST).
  const runIt = (text) => `\t$(UI_TEST)${text.slice("xcodebuild test".length)}`;
  // The pro shards, only with shards: the B1 and B2 lists and their targets, and the rest target, which skips
  // Duo, A, B1 and B2. Each option breaks one of them.
  const b1 = o.b1 ?? "TallyUITests";
  const b2 = o.b2 ?? "PackageStampUITests";
  // knownRed: the ids the shard recipes skip only with KNOWN_RED=1, as UI_SKIP_KNOWN_RED does in the real Makefile.
  const kr = o.knownRed ? ` $(if $(filter 1,$(KNOWN_RED)),${flagsFor("skip-testing", o.knownRed)})` : "";
  const shards = o.shards
    ? [
        ...(o.noB1 ? [] : [`UI_TESTS_B1 := ${b1}`]),
        ...(o.noB2 ? [] : [`UI_TESTS_B2 := ${b2}`]),
        "ui-b1:",
        runIt((o.uiB1 ?? `xcodebuild test ${flagsFor("only-testing", b1)}`) + kr),
        "ui-b2:",
        runIt((o.uiB2 ?? `xcodebuild test ${flagsFor("only-testing", b2)}`) + kr),
        ...(o.noB3 ? [] : ["ui-b3:", runIt((o.uiB3 ?? `xcodebuild test ${flagsFor("skip-testing", `${duo} ${a} ${b1} ${b2}`)}`) + kr)]),
      ]
    : [];
  // duoFlat: a ui-duo-flat recipe, and the DUO_CLOSED_TESTS list it reads, set to duoClosed as the real Makefile sets it.
  const duoFlat =
    o.duoFlat === undefined
      ? []
      : [`DUO_CLOSED_TESTS := ${o.duoClosed ?? "DuoShellUITests/testClosedKeepsSystemBar"}`, ...(o.duoStacked ? [`DUO_STACKED_TESTS := ${o.duoStacked}`] : []), "ui-duo-flat:", runIt(o.duoFlat)];
  return [
    `DUO_UI_TESTS := ${duo}`,
    ...(o.noA ? [] : [`UI_TESTS_A := ${a}`]),
    // uiBIndirect: the ui-b recipe reaches the test runner through UI_RUN, so its line holds no $(UI_TEST) word.
    ...(o.uiBIndirect ? ["UI_RUN = $(UI_TEST)"] : []),
    "ui-test:",
    `\t@echo ${uiTest}`,
    "ui-a:",
    runIt(uiA),
    "ui-b:",
    o.uiBIndirect ? `\t$(UI_RUN)${uiB.slice("xcodebuild test".length)}` : runIt(uiB),
    ...shards,
    ...duoFlat,
    "",
  ].join("\n");
}
const FIX_MAKEFILE = fixtureMakefile();
// The workflow files and scripts a UI job runs, as kr9 reads them. Every fixture passes this explicit list.
const FIX_CI = [{ file: "scripts/ci-sim.sh", text: "make ui-a\n" }];
const FIX_INPUTS = { makefile: FIX_MAKEFILE, classes: FIX_CLASSES, ciFiles: FIX_CI };

// The pro-shard fixtures. The shard classes add PackageStamp (the B2 class) and Shelf (a class only the rest target runs).
// The full-size set has 30 classes: three in A, twelve in B1, nine in B2, six in the rest, and one Duo class.
const SHARD_CLASSES = [...FIX_CLASSES, "PackageStampUITests", "ShelfUITests"];
const shardInputs = (over = {}, classes = SHARD_CLASSES) => ({ makefile: fixtureMakefile({ shards: true, ...over }), classes });
const FULL_SHARD_CLASSES = ["DuoHandUITests", ...Array.from({ length: 30 }, (_, i) => `Item${String(i).padStart(2, "0")}UITests`)];
const itemNames = (from, n) => FULL_SHARD_CLASSES.slice(1 + from, 1 + from + n).join(" ");
const FULL_SHARD_INPUTS = shardInputs(
  {
    a: itemNames(0, 3),
    b1: itemNames(3, 12),
    b2: itemNames(15, 9),
    uiA: `xcodebuild test ${flagsFor("only-testing", itemNames(0, 3))}`,
    uiB: `xcodebuild test ${flagsFor("skip-testing", `DuoHandUITests ${itemNames(0, 3)}`)}`,
  },
  FULL_SHARD_CLASSES
);
const SIM_RUNTIME = "com.apple.CoreSimulator.SimRuntime.iOS-27-1";
// The UI_TEST value that milestone.yml sets: a $$ in the value is one $ after make expands it. The
// broken form has one $, so make reads $S and prints id=IM_UDID.
const UI_TEST_FIXED = 'xcodebuild test -destination "platform=iOS Simulator,id=$$SIM_UDID" -collect-test-diagnostics never';
const UI_TEST_BROKEN = 'xcodebuild test -destination "platform=iOS Simulator,id=$SIM_UDID" -collect-test-diagnostics never';
// One UI-test job. Its run creates the simulator with the line `sim` and runs one make line with the
// step env UI_TEST set to `ui`.
function msJob(id, target, sim = `xcrun simctl create ci-sim "iPhone 18 Pro" ${SIM_RUNTIME}`, ui = UI_TEST_FIXED) {
  return [
    `  ${id}:`,
    "    if: ${{ !github.event.pull_request.draft }}",
    "    runs-on: xcode-27",
    "    steps:",
    "      - name: select Xcode 27.1",
    "        run: |",
    "          sudo xcode-select -s /Applications/Xcode_27.1.app",
    "          xcodebuild -version",
    "      - name: create the iOS 27.1 simulator",
    "        run: |",
    `          ${sim}`,
    "      - name: the UI tests",
    "        env:",
    `          UI_TEST: ${ui}`,
    `        run: ${target}`,
  ];
}
const MS_HEAD = [
  "name: milestone",
  "on:",
  "  workflow_dispatch:",
  "permissions:",
  "  contents: read",
  "jobs:",
];
const msFile = (...jobs) => [...MS_HEAD, ...jobs.flat()].join("\n") + "\n";
const MS_GOOD = msFile(msJob("part-a", "make ui-a"), msJob("part-b", "make ui-b"));
// MS_GOOD with one more step after part-b's make line. The step text is YAML lines, each ending in a newline.
const msWithStep = (step) => mutate(MS_GOOD, "        run: make ui-b\n", "        run: make ui-b\n" + step);
const MS_RED = [
  ["a: a push trigger is added", mutate(MS_GOOD, "on:\n", "on:\n  push:\n    branches: [main]\n"), "a"],
  ["a: a schedule trigger is added", mutate(MS_GOOD, "on:\n", 'on:\n  schedule:\n    - cron: "0 5 * * *"\n'), "a"],
  [
    "a: a pull_request trigger on its own path is added",
    mutate(MS_GOOD, "on:\n", `on:\n  pull_request:\n    paths:\n      - ${MILESTONE_OWN}\n`),
    "a",
  ],
  [
    "a: a pull_request trigger with a widened path is added",
    mutate(MS_GOOD, "on:\n", 'on:\n  pull_request:\n    paths:\n      - "src/**"\n'),
    "a",
  ],
  ["a: a pull_request trigger with no paths is added", mutate(MS_GOOD, "on:\n", "on:\n  pull_request:\n"), "a"],
  ["a2: the part-a job-level if: has no draft guard", mutate(MS_GOOD, "    if: ${{ !github.event.pull_request.draft }}\n", ""), "a2"],
  ["a2: a third job is added", MS_GOOD + "  extra:\n    runs-on: ubuntu-latest\n    steps:\n      - run: echo hi\n", "a2"],
  ["b: part-a runs on macos-26", mutate(MS_GOOD, "runs-on: xcode-27", "runs-on: macos-26"), "b"],
  ["b: part-a selects Xcode 26", mutate(MS_GOOD, "Xcode_27.1", "Xcode_26.4"), "b"],
  ["c: part-b runs an echo, not a make target", mutate(MS_GOOD, "run: make ui-b", "run: echo ok"), "c"],
  ["c: make ui-b is only in a comment", mutate(MS_GOOD, "run: make ui-b", "run: echo ok # make ui-b"), "c"],
  ["k1: a Duo class is scanned but not listed", MS_GOOD, "k1", { classes: [...FIX_CLASSES, "DuoNewUITests"] }],
  ["k1: DUO_UI_TESTS is not set", MS_GOOD, "k1", { makefile: FIX_MAKEFILE.replace("DUO_UI_TESTS := DuoHandUITests\n", "") }],
  ["k2: ui-test skips no Duo class", MS_GOOD, "k2", { makefile: fixtureMakefile({ uiTest: "xcodebuild test" }) }],
  ["k3: part-a has another job id", mutate(MS_GOOD, "  part-a:", "  part-x:"), "k3"],
  [
    "k3: part-b runs a Duo class",
    MS_GOOD,
    "k3",
    { makefile: fixtureMakefile({ uiB: "xcodebuild test -skip-testing:ManifestUITests/AuditSkippingTabBarUITests" }) },
  ],
  [
    "k3: a third UI-test job is added",
    msFile(msJob("part-a", "make ui-a"), msJob("part-b", "make ui-b"), msJob("part-c", "make ui-a")),
    "k3",
  ],
  [
    "k4: part-b creates its simulator on iOS 27.0",
    msFile(
      msJob("part-a", "make ui-a"),
      msJob("part-b", "make ui-b", 'xcrun simctl create ci-sim "iPhone 18 Pro" com.apple.CoreSimulator.SimRuntime.iOS-27-0')
    ),
    "k4",
  ],
  [
    "k4: the runtime is only in a comment",
    msFile(
      msJob("part-a", "make ui-a", `# xcrun simctl create ci-sim "iPhone 18 Pro" ${SIM_RUNTIME}`),
      msJob("part-b", "make ui-b")
    ),
    "k4",
  ],
  [
    "k4: the runtime is only in a comment that has a lone apostrophe",
    msFile(
      msJob("part-a", "make ui-a", `# don't: xcrun simctl create ci-sim "iPhone 18 Pro" ${SIM_RUNTIME}`),
      msJob("part-b", "make ui-b")
    ),
    "k4",
  ],
  [
    "k4: the runtime is on a simctl boot, not a create",
    msFile(
      msJob("part-a", "make ui-a", `xcrun simctl boot "iPhone 18 Pro" ${SIM_RUNTIME}`),
      msJob("part-b", "make ui-b")
    ),
    "k4",
  ],
  [
    "k5: UI_TESTS_A names a class that does not exist",
    MS_GOOD,
    "k5",
    { makefile: fixtureMakefile({ a: "AuditSkippingTabBarUITests GhostUITests" }) },
  ],
  ["k5: UI_TESTS_A is not set", MS_GOOD, "k5", { makefile: fixtureMakefile({ noA: true }) }],
  [
    "k5: part-b skips only the Duo class, so a class of A runs twice",
    MS_GOOD,
    "k5",
    { makefile: fixtureMakefile({ uiB: "xcodebuild test -skip-testing:ManifestUITests/DuoHandUITests" }) },
  ],
  [
    "k5: a class is in neither job",
    MS_GOOD,
    "k5",
    {
      makefile: fixtureMakefile({
        uiB: "xcodebuild test -skip-testing:ManifestUITests/DuoHandUITests -skip-testing:ManifestUITests/AuditSkippingTabBarUITests -skip-testing:ManifestUITests/TallyUITests",
      }),
    },
  ],
  // k6: the UI_TEST value reaches xcodebuild with a wrong or empty id, or no xcodebuild runs at all.
  ["k6: part-a's destination is id=IM_UDID", msFile(msJob("part-a", "make ui-a", undefined, UI_TEST_BROKEN), msJob("part-b", "make ui-b")), "k6"],
  ["k6: part-b's destination is id=IM_UDID", msFile(msJob("part-a", "make ui-a"), msJob("part-b", "make ui-b", undefined, UI_TEST_BROKEN)), "k6"],
  ["k6: part-b's UI_TEST is sim-test, so no xcodebuild runs", msFile(msJob("part-a", "make ui-a"), msJob("part-b", "make ui-b", undefined, "sim-test")), "k6"],
  // k7 and k8, the pro shards. A row's fifth field is the cause its failing detail must contain.
  ["k7: UI_TESTS_B1 is not set", MS_GOOD, "k7", shardInputs({ noB1: true }), "UI_TESTS_B1 is not set"],
  ["k7: UI_TESTS_B2 is empty", MS_GOOD, "k7", shardInputs({ b2: "" }), "UI_TESTS_B2 is empty"],
  ["k7: a B1 name is no UI test class", MS_GOOD, "k7", shardInputs({ b1: "TallyUITests GhostUITests" }), "names GhostUITests, which is no UI test class"],
  ["k7: a B2 name is a Duo class", MS_GOOD, "k7", shardInputs({ b2: "DuoHandUITests PackageStampUITests" }), "names Duo class DuoHandUITests"],
  ["k7: a B1 class is also in A", MS_GOOD, "k7", shardInputs({ b1: "AuditSkippingTabBarUITests TallyUITests" }), "is in UI_TESTS_A and in UI_TESTS_B1"],
  ["k7: a class is in both B lists", MS_GOOD, "k7", shardInputs({ b2: "TallyUITests PackageStampUITests" }), "is in UI_TESTS_B1 and in UI_TESTS_B2"],
  ["k8: ui-b3 is missing", MS_GOOD, "k8", shardInputs({ noB3: true }), "make -n ui-b3 failed"],
  ["k8: ui-b2 runs every class, as an empty flag list would", MS_GOOD, "k8", shardInputs({ uiB2: "xcodebuild test" }), "run in more than one pro shard"],
  ["k8: ui-b3 does not skip the A class", MS_GOOD, "k8", shardInputs({ uiB3: "xcodebuild test -skip-testing:ManifestUITests/DuoHandUITests -skip-testing:ManifestUITests/TallyUITests -skip-testing:ManifestUITests/PackageStampUITests" }), "run in more than one pro shard"],
  ["k8: a class is in no pro shard", MS_GOOD, "k8", shardInputs({ uiB3: "xcodebuild test -skip-testing:ManifestUITests/DuoHandUITests -skip-testing:ManifestUITests/AuditSkippingTabBarUITests -skip-testing:ManifestUITests/TallyUITests -skip-testing:ManifestUITests/PackageStampUITests -skip-testing:ManifestUITests/ShelfUITests" }), "run in no pro shard"],
  ["k8: a Duo class runs in ui-b1", MS_GOOD, "k8", shardInputs({ uiB1: "xcodebuild test -only-testing:ManifestUITests/TallyUITests -only-testing:ManifestUITests/DuoHandUITests" }), "Duo DuoHandUITests runs in a pro shard"],
  ["k8: the B shards miss a class that make ui-b runs", MS_GOOD, "k8", shardInputs({ uiB: "xcodebuild test -skip-testing:ManifestUITests/DuoHandUITests -skip-testing:ManifestUITests/AuditSkippingTabBarUITests -skip-testing:ManifestUITests/ShelfUITests" }), "not what make ui-b runs"],
  // A method-level skip cuts its class in k5 and k8, as main's check reads it. Only a granted id on a pro shard with KNOWN_RED=1
  // leaves its class running, and a method no grant names does not get that exemption.
  ["k8: a method-level skip in ui-a cuts its class", MS_GOOD, "k8", shardInputs({ uiA: "xcodebuild test -only-testing:ManifestUITests/AuditSkippingTabBarUITests -skip-testing:ManifestUITests/AuditSkippingTabBarUITests/testAccessibilityAuditMastheadOnTally" }), "AuditSkippingTabBarUITests run in no pro shard"],
  ["k8flag: a method skip no grant names cuts its class with KNOWN_RED=1", MS_GOOD, "k8flag", shardInputs({ knownRed: "PackageStampUITests/testAccessibilityAuditUnlisted" }), "PackageStampUITests run in no pro shard"],
  ["k5: part-b skips one test of TallyUITests, which cuts the class", MS_GOOD, "k5", { makefile: fixtureMakefile({ uiB: "xcodebuild test -skip-testing:ManifestUITests/DuoHandUITests -skip-testing:ManifestUITests/AuditSkippingTabBarUITests -skip-testing:ManifestUITests/TallyUITests/testAccessibilityAuditTallyScreen" }) }, "dropped TallyUITests"],
  // kr8 reads every make target, so a recipe that reaches xcodebuild through a variable is read too.
  ["kr8: ui-b runs through UI_RUN = $(UI_TEST) and skips a PackageStamp method", MS_GOOD, "kr8", shardInputs({ uiB: "xcodebuild test -skip-testing:ManifestUITests/DuoHandUITests -skip-testing:ManifestUITests/AuditSkippingTabBarUITests -skip-testing:ManifestUITests/PackageStampUITests/testAccessibilityAuditStampEditor", uiBIndirect: true }), "ui-b skips PackageStampUITests/testAccessibilityAuditStampEditor"],
  // kr9 reads each workflow and script a UI job runs. An unread, empty or missing file or list fails it, never passes.
  ["kr9: scripts/ci-sim.sh is unread, so its text is null", MS_GOOD, "kr9", { ciFiles: [{ file: "scripts/ci-sim.sh", text: null }] }, "scripts/ci-sim.sh is unread"],
  ["kr9: scripts/ci-sim.sh is empty", MS_GOOD, "kr9", { ciFiles: [{ file: "scripts/ci-sim.sh", text: "" }] }, "scripts/ci-sim.sh is empty"],
  ["kr9: the file list is empty", MS_GOOD, "kr9", { ciFiles: [] }, "the file list is empty"],
  ["kr9: no file list is given", MS_GOOD, "kr9", { ciFiles: undefined }, "cannot be read"],
  // kr8 and kr9, the method-level skips. A Class/method skip is allowed only as a granted id on a pro shard with KNOWN_RED=1,
  // or as a DUO_CLOSED_TESTS id on ui-duo-flat. Each row breaks that rule, in a make target (kr8) or in a workflow text (kr9).
  ["kr8: ui-b skips a method no grant names", MS_GOOD, "kr8", { makefile: fixtureMakefile({ uiB: "xcodebuild test -skip-testing:ManifestUITests/DuoHandUITests -skip-testing:ManifestUITests/AuditSkippingTabBarUITests -skip-testing:ManifestUITests/TallyUITests/testAccessibilityAuditStampEditor" }) }, "ui-b skips TallyUITests/testAccessibilityAuditStampEditor"],
  ["kr8: ui-b skips the PackageStamp method the mutant names, with the shards", MS_GOOD, "kr8", shardInputs({ uiB: "xcodebuild test -skip-testing:ManifestUITests/DuoHandUITests -skip-testing:ManifestUITests/AuditSkippingTabBarUITests -skip-testing:ManifestUITests/PackageStampUITests/testAccessibilityAuditStampEditor" }), "ui-b skips PackageStampUITests/testAccessibilityAuditStampEditor"],
  ["kr8: ui-test skips a method no grant names", MS_GOOD, "kr8", { makefile: fixtureMakefile({ uiTest: "xcodebuild test -skip-testing:ManifestUITests/DuoHandUITests -skip-testing:ManifestUITests/TallyUITests/testAccessibilityAuditStampEditor" }) }, "ui-test skips TallyUITests/testAccessibilityAuditStampEditor"],
  ["kr8: a pro shard without KNOWN_RED skips a granted id", MS_GOOD, "kr8", shardInputs({ uiB2: "xcodebuild test -only-testing:ManifestUITests/PackageStampUITests -skip-testing:ManifestUITests/PackageStampUITests/testAccessibilityAuditStampRemoveArmed" }), "ui-b2 skips PackageStampUITests/testAccessibilityAuditStampRemoveArmed"],
  ["kr8: a pro shard with KNOWN_RED=1 adds an id no grant names", MS_GOOD, "kr8", shardInputs({ knownRed: "PackageStampUITests/testAccessibilityAuditStampRemoveArmed TallyUITests/testAccessibilityAuditUnlisted" }), "ui-b1 with KNOWN_RED=1 skips TallyUITests/testAccessibilityAuditUnlisted"],
  ["kr8: ui-b skips a Duo closed id", MS_GOOD, "kr8", { makefile: fixtureMakefile({ duoFlat: "xcodebuild test -only-testing:ManifestUITests/DuoHandUITests", uiB: "xcodebuild test -skip-testing:ManifestUITests/DuoHandUITests -skip-testing:ManifestUITests/AuditSkippingTabBarUITests -skip-testing:ManifestUITests/DuoShellUITests/testClosedKeepsSystemBar" }) }, "ui-b skips DuoShellUITests/testClosedKeepsSystemBar"],
  ["kr8: ui-duo-flat skips a method outside DUO_CLOSED_TESTS", MS_GOOD, "kr8", { makefile: fixtureMakefile({ duoFlat: "xcodebuild test -only-testing:ManifestUITests/DuoHandUITests -skip-testing:ManifestUITests/DuoShellUITests/testClosedKeepsSystemBar -skip-testing:ManifestUITests/DuoShellUITests/testUnlisted" }) }, "ui-duo-flat skips DuoShellUITests/testUnlisted"],
  // kr9: a workflow text holds a method skip. A YAML string, a quoted hash, a lone apostrophe, a block line and a script each fail.
  ["kr9: milestone.yml runs an inline xcodebuild with a method skip", msWithStep("      - name: extra\n        run: xcodebuild test -skip-testing:ManifestUITests/PackageStampUITests/testAccessibilityAuditStampEditor\n"), "kr9", {}, "holds a method-level skip PackageStampUITests/testAccessibilityAuditStampEditor"],
  ["kr9: a method skip after a quoted hash in a run line", msWithStep('      - name: extra\n        run: echo "# ok" && xcodebuild test -skip-testing:ManifestUITests/PackageStampUITests/testAccessibilityAuditStampEditor\n'), "kr9", {}, "holds a method-level skip PackageStampUITests/testAccessibilityAuditStampEditor"],
  ["kr9: a method skip after a lone apostrophe in a run line", msWithStep("      - name: extra\n        run: echo don't && xcodebuild test -skip-testing:ManifestUITests/PackageStampUITests/testAccessibilityAuditStampEditor\n"), "kr9", {}, "holds a method-level skip PackageStampUITests/testAccessibilityAuditStampEditor"],
  ["kr9: a method skip on the second line of a run block", msWithStep("      - name: extra\n        run: |\n          echo ok\n          xcodebuild test -skip-testing:ManifestUITests/PackageStampUITests/testAccessibilityAuditStampEditor\n"), "kr9", {}, "holds a method-level skip PackageStampUITests/testAccessibilityAuditStampEditor"],
  ["kr9: scripts/ci-sim.sh holds a method skip", MS_GOOD, "kr9", { ciFiles: [{ file: "scripts/ci-sim.sh", text: "xcodebuild test -skip-testing:ManifestUITests/PackageStampUITests/testAccessibilityAuditStampEditor\n" }] }, "holds a method-level skip PackageStampUITests/testAccessibilityAuditStampEditor"],
];
const MS_CHECKS = ["a", "a2", "b", "c", "k1", "k2", "k3", "k4", "k5", "k6", "kr8", "kr9"];
for (const [name, text, id, extra = {}, cause] of MS_RED) {
  const results = milestoneChecks({ msText: text, wfText: null, read: () => null, ...FIX_INPUTS, ...extra });
  const bad = results.filter((r) => !r.ok);
  const hit = bad.find((r) => r.label.split(" ")[0] === id && (cause === undefined || r.detail.includes(cause)));
  expect(
    `fixture red: ${name} fails assertion ${id}`,
    hit !== undefined,
    `failing: ${bad.map((r) => `${r.label.split(" ")[0]} (${r.detail})`).join("; ") || "none"}${cause === undefined ? "" : `; want the cause "${cause}"`}`
  );
}
// The good pro-shard sets: one class per shard with a rest class, a rest that is empty, and the full-size set.
const SHARD_GOOD = [
  ["fixture good: one class per shard, with a rest class", shardInputs()],
  ["fixture good: the rest is empty", shardInputs({}, [...FIX_CLASSES, "PackageStampUITests"])],
  ["fixture good: full size, 30 classes in four shards", FULL_SHARD_INPUTS],
];
for (const [name, extra] of SHARD_GOOD) {
  const bad = milestoneChecks({ msText: MS_GOOD, wfText: null, read: () => null, ...FIX_INPUTS, ...extra }).filter(
    (r) => ["k7", "k8"].includes(r.label.split(" ")[0]) && !r.ok
  );
  expect(name, bad.length === 0, bad.map((r) => `${r.label} (${r.detail})`).join("; "));
}
{
  const results = milestoneChecks({ msText: MS_GOOD, wfText: null, read: () => null, ...FIX_INPUTS });
  const bad = results.filter((r) => MS_CHECKS.includes(r.label.split(" ")[0]) && !r.ok);
  expect(
    "fixture good: the two-job milestone file passes a, a2, b, c, k1 to k6, kr8 and kr9",
    bad.length === 0,
    bad.map((r) => `${r.label} (${r.detail})`).join("; ")
  );
}

// The alarm fixtures. Each red case changes one field of the good text, through mutate.
const NIGHTLY_FIXTURE = [
  "name: test",
  "on:",
  "  schedule:",
  '    - cron: "17 5 * * *"',
  "  workflow_dispatch:",
  "jobs:",
  "  suite:",
  "    runs-on: ubuntu-latest",
  "    steps:",
  "      - run: npm test",
].join("\n") + "\n";
const NIGHTLY_LATER = NIGHTLY_FIXTURE.replace('"17 5 * * *"', '"50 8 * * *"');

// The comment, the quoted #, the lone apostrophe and the block scalar are the scanner
// controls: each must read as text, not as a comment, a quote or a key.
const GOOD_ALARM = [
  "name: CI alarm",
  "# A lone apostrophe in this comment (don't) is text, not a quote.",
  "description: >",
  "  Opens one issue when main is red. Nothing here runs on a pull request, and don't add a checkout.",
  "  # this line is block text, not a comment",
  "on:",
  "  schedule:",
  '    - cron: "47 7 * * *" # 07:47 UTC, after the nightly run at 05:17',
  "  workflow_dispatch:",
  "permissions:",
  "  actions: read",
  "  contents: read",
  "jobs:",
  "  alarm:",
  "    runs-on: ubuntu-latest",
  "    permissions:",
  "      actions: read",
  "      contents: read",
  "      issues: write",
  "    steps:",
  '      - name: "Alarm # on a red main"',
  `        uses: ${ALARM_ACTION}@${ACTION_PIN} # main 2026-11-03`,
].join("\n") + "\n";

{
  const bad = alarmChecks(GOOD_ALARM, NIGHTLY_FIXTURE).filter((r) => !r.ok);
  expect(
    "fixture good: alarm text passes 9, 10 and 11, with the comment, quote and block-scalar controls",
    bad.length === 0,
    bad.map((r) => `${r.label} (${r.detail})`).join("; ")
  );
}

const MS_GREEN = [
  [
    "a run line with a quoted hash before the create, which is not a comment",
    msFile(
      msJob("part-a", "make ui-a", `echo "#" && xcrun simctl create ci-sim "iPhone 18 Pro" ${SIM_RUNTIME}`),
      msJob("part-b", "make ui-b")
    ),
  ],
  [
    "a braced make reference to SIM_UDID, which make expands from the environment, reaches xcodebuild too",
    msFile(
      msJob("part-a", "make ui-a", undefined, UI_TEST_BROKEN.replace("$SIM_UDID", "${SIM_UDID}")),
      msJob("part-b", "make ui-b")
    ),
  ],
  // kr8 and kr9 controls. A granted id skips only with KNOWN_RED=1 on a pro shard, and a Duo closed id on ui-duo-flat. A method
  // skip in a YAML comment or a shell comment is text, not a skip, so it passes.
  ["the granted ids skip only with KNOWN_RED=1 on the pro shards", MS_GOOD, shardInputs({ knownRed: "PackageStampUITests/testAccessibilityAuditStampRemoveArmed" })],
  ["ui-duo-flat skips its DUO_CLOSED_TESTS id", MS_GOOD, { makefile: fixtureMakefile({ duoFlat: "xcodebuild test -only-testing:ManifestUITests/DuoHandUITests -skip-testing:ManifestUITests/DuoShellUITests/testClosedKeepsSystemBar" }) }],
  ["ui-duo-flat skips its DUO_STACKED_TESTS id", MS_GOOD, { makefile: fixtureMakefile({ duoStacked: "DuoHandUITests/testStacked", duoFlat: "xcodebuild test -only-testing:ManifestUITests/DuoHandUITests -skip-testing:ManifestUITests/DuoHandUITests/testStacked" }) }],
  ["a method skip in a YAML comment is text", mutate(MS_GOOD, "jobs:\n", "# -skip-testing:ManifestUITests/PackageStampUITests/testAccessibilityAuditStampEditor\njobs:\n")],
  ["a method skip in a shell comment in a run block is text", msWithStep("      - name: notes\n        run: |\n          # xcodebuild test -skip-testing:ManifestUITests/PackageStampUITests/testAccessibilityAuditStampEditor\n          echo ok\n")],
];
for (const [name, text, extra = {}] of MS_GREEN) {
  const results = milestoneChecks({ msText: text, wfText: null, read: () => null, ...FIX_INPUTS, ...extra });
  const bad = results.filter((r) => MS_CHECKS.includes(r.label.split(" ")[0]) && !r.ok);
  expect(`fixture good: ${name} passes the checks in MS_CHECKS`, bad.length === 0, bad.map((r) => `${r.label} (${r.detail})`).join("; "));
}

// Scanner cases. Each reader gets a comment opener inside a string, a multi-line string, and a lone
// quote in text. The Swift reader also gets an interpolation with nested quotes and a raw string.
const SWIFT_CASES = [
  ["a Duo class in a line comment is not a class", "// final class DuoOld: XCTestCase {}\nfinal class DuoReal: XCTestCase {}\n", ["DuoReal"]],
  ["a Duo class in a block comment is not a class", "/* final class DuoOld: XCTestCase {} */\nfinal class DuoReal: XCTestCase {}\n", ["DuoReal"]],
  ["a nested block comment ends at its own close", "/* a /* b */ final class DuoOld: XCTestCase {} */\nfinal class DuoReal: XCTestCase {}\n", ["DuoReal"]],
  ["a comment opener inside a string does not hide the class after it", 'let u = "http://x"; final class DuoReal: XCTestCase {}\n', ["DuoReal"]],
  ["a block opener inside a string does not hide the class after it", 'let s = "/* open"\nfinal class DuoReal: XCTestCase {}\n', ["DuoReal"]],
  ["a class inside a multi-line string is not a class", 'let t = """\nfinal class DuoFake: XCTestCase {}\n"""\nfinal class DuoReal: XCTestCase {}\n', ["DuoReal"]],
  ["a quote inside an interpolation does not end the string", 'let t = "\\(a ?? "-") x"\nfinal class DuoReal: XCTestCase {}\n', ["DuoReal"]],
  ["a lone quote in a comment does not open a string", '// say "hi and don\'t stop\nfinal class DuoReal: XCTestCase {}\n', ["DuoReal"]],
  ["a class inside a raw string is not a class", 'let r = #"final class DuoFake: XCTestCase {}"#\nfinal class DuoReal: XCTestCase {}\n', ["DuoReal"]],
  ["a subclass of a test class is a test class", "class DuoBase: XCTestCase {}\nfinal class DuoSub: DuoBase {}\n", ["DuoBase", "DuoSub"]],
  ["an extension of XCTestCase is not a class", "extension XCTestCase {\n  func helper() {}\n}\nfinal class DuoReal: XCTestCase {}\n", ["DuoReal"]],
  ["a class that is not a test class is left out", "final class DuoHelper: NSObject {}\nfinal class DuoReal: XCTestCase {}\n", ["DuoReal"]],
];
for (const [name, src, want] of SWIFT_CASES) {
  const got = testClassesOf(swiftDecls(src));
  expect(`swift reader: ${name}`, JSON.stringify(got) === JSON.stringify(want), `got ${JSON.stringify(got)}`);
}
// Audit call cases. Each case is the text of one or more Swift files, and the checks that must fail on them.
const AUD_HELPER = [
  "extension XCUIApplication {",
  "  func auditContrastFirst(for types: T = .all, _ handler: @escaping (I) throws -> Bool) throws {",
  "    guard Self.auditsOn else { return }",
  "    for pass in auditPasses(types) { try performAccessibilityAudit(for: pass, handler) }",
  "  }",
  "}",
  "",
].join("\n");
const auditBody = (body) => AUD_HELPER.replace("for pass in auditPasses(types) { try performAccessibilityAudit(for: pass, handler) }", body);
const AUD_ONE_CALL = AUD_HELPER.replace("for pass in auditPasses(types) { try performAccessibilityAudit(for: pass, handler) }", "try performAccessibilityAudit(for: types, handler)");
const AUD_BARE = "func t() throws { try app.performAccessibilityAudit() }\n";
const AUD_CASES = [
  ["the helper alone passes", [AUD_HELPER], []],
  ["a call in a line comment is not a call", [`${AUD_HELPER}// app.performAccessibilityAudit()\n`], []],
  ["a call in a nested block comment is not a call", [`${AUD_HELPER}/* a /* b */ app.performAccessibilityAudit() */\n`], []],
  ["a call named in a string after a comment opener is not a call", [`${AUD_HELPER}let s = "// performAccessibilityAudit()"\n`], []],
  ["a call named in a multi-line string is not a call", [`${AUD_HELPER}let t = """\nperformAccessibilityAudit()\n"""\n`], []],
  ["a call named in a raw string is not a call", [`${AUD_HELPER}let r = #"a "performAccessibilityAudit()" b"#\n`], []],
  ["a bare call outside the helper fails", [AUD_HELPER + AUD_BARE], ["aud1"]],
  ["a bare call in another file fails", [AUD_HELPER, AUD_BARE], ["aud1"]],
  ["a bare call after a line comment opener in a string fails", [`${AUD_HELPER}let u = "http://x"; ${AUD_BARE}`], ["aud1"]],
  ["a bare call after a block comment opener in a string fails", [`${AUD_HELPER}let u = "/* x"\n${AUD_BARE}`], ["aud1"]],
  ["a bare call after a lone quote in a comment fails", [`${AUD_HELPER}// say "no and don't\n${AUD_BARE}`], ["aud1"]],
  ["a helper that makes one call with every type fails", [AUD_ONE_CALL], ["aud2"]],
  ["a second helper fails", [AUD_HELPER, AUD_ONE_CALL], ["aud2"]],
  ["a bare call after a raw multi-line string fails", [`${AUD_HELPER}let j = #"""\n{ a: 1 }\n"""#\n${AUD_BARE}`], ["aud1"]],
  ["a call named in a raw multi-line string is not a call", [`${AUD_HELPER}let j = #"""\nperformAccessibilityAudit()\n"""#\n`], []],
  ["a bare call after a raw string that holds one quote fails", [`${AUD_HELPER}let q = #"""#\n${AUD_BARE}`], ["aud1"]],
  ["a bare call after a hash opener in a string fails", [`${AUD_HELPER}let u = "#\\" x"; ${AUD_BARE}`], ["aud1"]],
  ["a helper without the audits-off gate fails", [AUD_HELPER.replace("    guard Self.auditsOn else { return }\n", "")], ["aud2"]],
  ["a condition around the helper's call fails", [auditBody("for pass in auditPasses(types) { if pass != .contrast { try performAccessibilityAudit(for: pass, handler) } }")], ["aud2"]],
  ["a filter on the helper's loop fails", [auditBody("for pass in auditPasses(types) where pass != .contrast { try performAccessibilityAudit(for: pass, handler) }")], ["aud2"]],
  ["a shortened pass list fails", [auditBody("for pass in auditPasses(types).prefix(1) { try performAccessibilityAudit(for: pass, handler) }")], ["aud2"]],
  ["a call in a second loop over the types fails", [auditBody("for pass in auditPasses(types) { log(pass) }\n    for pass in [types] { try performAccessibilityAudit(for: pass, handler) }")], ["aud2"]],
  ["a skipped pass fails", [auditBody("for pass in auditPasses(types) { if pass == .contrast { continue }\n      try performAccessibilityAudit(for: pass, handler) }")], ["aud2"]],
  ["the helper's loop over several lines passes", [auditBody("for pass in auditPasses(types) {\n      // one call per pass\n      try performAccessibilityAudit(for: pass, handler)\n    }")], []],
  ["a helper whose default drops a type fails", [AUD_HELPER.replace("= .all,", "= .all.subtracting(.contrast),")], ["aud2"]],
  ["no helper fails both", [AUD_BARE], ["aud1", "aud2"]],
  ["no source file fails both", [], ["aud1", "aud2"]],
];
for (const [name, texts, want] of AUD_CASES) {
  const failed = auditCallChecks(texts.map((text, i) => ({ name: `F${i}.swift`, text }))).filter((r) => !r.ok).map((r) => r.id);
  expect(`audit call: ${name}`, JSON.stringify(failed) === JSON.stringify(want), `failed checks: ${JSON.stringify(failed)}, want ${JSON.stringify(want)}`);
}

// A UI test file in a subfolder is part of the target, so the reader must reach it.
{
  const dir = join(tmpdir(), `ci-wiring-audit-${process.pid}`);
  try {
    mkdirSync(join(dir, "sub"), { recursive: true });
    writeFileSync(join(dir, "Helper.swift"), AUD_HELPER);
    writeFileSync(join(dir, "sub", "Deep.swift"), AUD_BARE);
    const failed = auditCallChecks(auditSources(dir)).filter((r) => !r.ok).map((r) => r.id);
    expect("audit call: a bare call in a subfolder fails", JSON.stringify(failed) === JSON.stringify(["aud1"]), `failed checks: ${JSON.stringify(failed)}`);
  } finally {
    rmSync(dir, { recursive: true, force: true });
  }
}

const SHELL_CASES = [
  ["a # inside quotes is not a comment", 'echo "#" && make ui-a', ['echo "#" && make ui-a']],
  ["a comment after a command is cut", "echo ok # make ui-a", ["echo ok"]],
  ["a comment with a lone apostrophe is cut", "# don't make ui-a", [""]],
  ["a lone apostrophe in a comment after a command is cut", "echo ok # it's", ["echo ok"]],
  ["a backslash line end joins the next line", "echo one \\\n  two", ["echo one two"]],
];
for (const [name, text, want] of SHELL_CASES) {
  const got = shellLines(text).map((l) => l.replace(/\s+/g, " "));
  expect(`shell reader: ${name}`, JSON.stringify(got) === JSON.stringify(want), `got ${JSON.stringify(got)}`);
}
{
  const v = makeVars(FIX_MAKEFILE, ["DUO_UI_TESTS", "NOT_SET_HERE"]);
  expect(
    "make reader: a set name reads its value, and an unset name reads as undefined",
    v.DUO_UI_TESTS?.value === "DuoHandUITests" && v.NOT_SET_HERE?.origin === "undefined",
    JSON.stringify(v)
  );
  const w = makeVars("X := a\\#b\nY := don't\n", ["X", "Y"]);
  expect(
    "make reader: an escaped # is a value, and a lone apostrophe is a value",
    w.X?.value === "a#b" && w.Y?.value === "don't",
    JSON.stringify(w)
  );
}

// Assertion d fixtures. The reader is a fake, so each case names exactly the files it has.
const NATIVE_FILE = "^(native/|shared/|src/view-rules\\.mjs$|\\.github/workflows/checks\\.yml$)\n";
const fakeRead = (files) => (rel) => (Object.hasOwn(files, rel) ? files[rel] : null);
const READ = fakeRead({
  ".github/native-paths.regex": NATIVE_FILE,
  ".github/other.regex": NATIVE_FILE,
  ".github/short.regex": "^(native/)$\n",
});
const jobRun = (...runs) => ({ steps: runs.map((run) => ({ run })) });
const SHARED_READ = 'grep -Eq -f .github/native-paths.regex <<< "$files"';
const scopeGood = jobRun(`${SHARED_READ} || native=false`);
const msGood = jobRun(`${SHARED_READ} || echo skip`);
const dCheck = (scopeJob, msJob) => sharedRegexCheck({ scopeJob, milestoneJob: msJob, read: READ });

expect("fixture good: scope and milestone-due read one regex file and inline none", dCheck(scopeGood, msGood).ok, dCheck(scopeGood, msGood).detail);
{
  const cases = [
    [
      "scope reads the file and also inlines the regex",
      jobRun(`${SHARED_READ} || grep -Eq '^(native/|shared/)' <<< "$files"`),
      msGood,
    ],
    [
      "milestone-due inlines its own regex and reads no file",
      scopeGood,
      jobRun("grep -Eq '^(native/|shared/|src/view-rules\\.mjs$)' <<< \"$files\""),
    ],
    [
      "the two jobs read different regex files",
      scopeGood,
      jobRun('grep -Eq -f .github/other.regex <<< "$files"'),
    ],
    [
      "the shared file does not hold every alternative",
      jobRun('grep -Eq -f .github/short.regex <<< "$files"'),
      jobRun('grep -Eq -f .github/short.regex <<< "$files"'),
    ],
    ["milestone-due job is missing", scopeGood, undefined],
  ];
  for (const [name, s, m] of cases) {
    const r = dCheck(s, m);
    expect(`fixture red: ${name} fails assertion d`, !r.ok, r.detail);
  }
}

// The milestone-due job as checks.yml has it: each step carries the push-to-main guard. The f and g
// fixtures build on this one text. Each g red case changes one guard with mutate().
const PUSH_MAIN_IF = "        if: ${{ github.event_name == 'push' && github.ref == 'refs/heads/main' }}";
const MS_JOB_TEXT = [
  `  ${MILESTONE_DUE}:`,
  "    if: ${{ !github.event.pull_request.draft }}",
  "    runs-on: ubuntu-latest",
  "    timeout-minutes: 5",
  "    permissions:",
  "      contents: read",
  "      actions: write",
  "    steps:",
  "      - uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7.0.1",
  PUSH_MAIN_IF,
  "        with:",
  "          fetch-depth: 0",
  "          persist-credentials: false",
  "      - name: dispatch the full Swift suite when it is due",
  PUSH_MAIN_IF,
  "        env:",
  "          GITHUB_TOKEN: ${{ github.token }}",
  "        run: node scripts/milestone-due.mjs --native-paths .github/native-paths.regex",
].join("\n") + "\n";
// Assertion f fixtures, on the real checks.yml shape.
const fJobs = (text) => parseWorkflow(text).jobs;
expect(
  "fixture good: the rollup needs milestone-due and the job exists",
  rollupCheck(fJobs(PRE_TEXT + MS_JOB_TEXT + rollupJob({ needs: [...NEEDS, MILESTONE_DUE] }))).ok
);
expect(
  "fixture red: the rollup does not need milestone-due, though the job exists",
  !rollupCheck(fJobs(PRE_TEXT + MS_JOB_TEXT + rollupJob({ needs: NEEDS }))).ok
);
expect(
  "fixture red: the rollup needs milestone-due, but the job is missing",
  !rollupCheck(fJobs(PRE_TEXT + rollupJob({ needs: [...NEEDS, MILESTONE_DUE] }))).ok
);

// Assertion g fixtures. The controls keep a valid guard that holds a comment opener or an
// apostrophe. Each red case changes one guard, or removes the job.
const gOf = (jobText) => pushOnlyStepsCheck(fJobs(PRE_TEXT + jobText));
{
  const good = gOf(MS_JOB_TEXT);
  expect("fixture good: every milestone-due step carries the push-to-main guard", good.ok, good.detail);
  const controls = [
    [
      "a lone apostrophe in the trailing comment of a guard",
      mutate(MS_JOB_TEXT, `${PUSH_MAIN_IF}\n        with:`, `${PUSH_MAIN_IF} # don't\n        with:`),
    ],
    [
      "a comment opener inside the quotes of a double-quoted guard",
      mutate(
        MS_JOB_TEXT,
        `${PUSH_MAIN_IF}\n        env:`,
        "        if: \"${{ github.event_name == 'push' && github.ref == 'refs/heads/main' && github.ref != 'x # y' }}\"\n        env:"
      ),
    ],
  ];
  for (const [name, text] of controls) {
    const r = gOf(text);
    expect(`fixture good: ${name} still reads as the push guard`, r.ok, r.detail);
  }
  const download = "      - name: Download hang-shell\n        if: false\n        uses: swlshiv/claude-settings/actions/push-skip@stable\n";
  const downloaded = gOf(mutate(MS_JOB_TEXT, "    steps:\n", `    steps:\n${download}`));
  expect("fixture good: a hang-shell download step needs no push guard", downloaded.ok, downloaded.detail);
  const reds = [
    ["a run: step is if: false, which is no hang-shell download", mutate(MS_JOB_TEXT, `${PUSH_MAIN_IF}\n        env:`, "        if: false\n        env:")],
    ["the checkout step has no if:", mutate(MS_JOB_TEXT, `${PUSH_MAIN_IF}\n        with:`, "        with:")],
    ["the dispatch step has no if:", mutate(MS_JOB_TEXT, `${PUSH_MAIN_IF}\n        env:`, "        env:")],
    [
      "the guard exists only in a trailing comment",
      mutate(
        MS_JOB_TEXT,
        `${PUSH_MAIN_IF}\n        env:`,
        "        if: ${{ !github.event.pull_request.draft }} # github.event_name == 'push' && github.ref == 'refs/heads/main'\n        env:"
      ),
    ],
    [
      "the guard needs push or main, not both",
      mutate(
        MS_JOB_TEXT,
        `${PUSH_MAIN_IF}\n        env:`,
        "        if: ${{ github.event_name == 'push' || github.ref == 'refs/heads/main' }}\n        env:"
      ),
    ],
    [
      "the guard also admits a pull_request event",
      mutate(
        MS_JOB_TEXT,
        `${PUSH_MAIN_IF}\n        env:`,
        "        if: ${{ github.event_name == 'push' && github.ref == 'refs/heads/main' || github.event_name == 'pull_request' }}\n        env:"
      ),
    ],
    ["the milestone-due job is missing", ""],
    ["the milestone-due job has no steps", `  ${MILESTONE_DUE}:\n    runs-on: ubuntu-latest\n`],
  ];
  for (const [name, text] of reds) {
    const r = gOf(text);
    expect(`fixture red: ${name} fails assertion g`, !r.ok, r.detail);
  }
}

// Assertion n fixtures. The checkout block is cut from MS_JOB_TEXT, so each case edits one copy of it.
// The controls hold a lone apostrophe in a step name and in a trailing comment, a quoted comment
// opener in an earlier with: value, and a run: | block that names fetch-depth: 1. The red cases remove
// the line, make it shallow, put a comment that names the value, move the value into another step's
// run block, add a second checkout without it, or remove the checkout.
const nOf = (jobText) => checkoutHistoryCheck(fJobs(PRE_TEXT + jobText));
{
  const CHECKOUT_BLOCK = MS_JOB_TEXT.slice(
    MS_JOB_TEXT.indexOf("      - uses: actions/checkout@"),
    MS_JOB_TEXT.indexOf("      - name: dispatch")
  );
  const FD0 = "          fetch-depth: 0\n";
  const good = nOf(MS_JOB_TEXT);
  expect("fixture good: the milestone-due checkout carries fetch-depth: 0", good.ok, good.detail);
  const noteWith = (runLine) =>
    `      - name: don't skip the history\n${PUSH_MAIN_IF}\n        run: |\n          ${runLine}\n`;
  const controls = [
    [
      "a lone apostrophe in a step name, and a run: | block that names fetch-depth: 1",
      mutate(MS_JOB_TEXT, "      - name: dispatch", `${noteWith('echo "fetch-depth: 1 # don\'t"')}      - name: dispatch`),
    ],
    [
      "a quoted comment opener in an earlier with: value of the checkout",
      mutate(MS_JOB_TEXT, FD0, `          ref: "main # not a comment"\n${FD0}`),
    ],
    [
      "a lone apostrophe in the trailing comment of fetch-depth",
      mutate(MS_JOB_TEXT, FD0, "          fetch-depth: 0 # don't\n"),
    ],
    [
      "a full-line comment above the checkout that names the step",
      mutate(MS_JOB_TEXT, "      - uses: actions/checkout@", "      # don't drop this: git log needs the base commit\n      - uses: actions/checkout@"),
    ],
  ];
  for (const [name, text] of controls) {
    const r = nOf(text);
    expect(`fixture good: ${name} still passes n`, r.ok, r.detail);
  }
  const reds = [
    ["the checkout step has no fetch-depth line", mutate(MS_JOB_TEXT, FD0, "")],
    ["the checkout step is shallow, fetch-depth: 1", mutate(MS_JOB_TEXT, FD0, "          fetch-depth: 1\n")],
    [
      "a comment names fetch-depth: 0, but the value is 1",
      mutate(MS_JOB_TEXT, FD0, "          fetch-depth: 1 # fetch-depth: 0\n"),
    ],
    [
      "fetch-depth: 0 sits in a run: | block of another step, not in the checkout",
      mutate(
        mutate(MS_JOB_TEXT, FD0, ""),
        "      - name: dispatch",
        `${noteWith('echo "fetch-depth: 0"')}      - name: dispatch`
      ),
    ],
    [
      "a second checkout step has no fetch-depth",
      mutate(MS_JOB_TEXT, "      - name: dispatch", `${CHECKOUT_BLOCK.replace(FD0, "")}      - name: dispatch`),
    ],
    ["the milestone-due job has no checkout step", mutate(MS_JOB_TEXT, CHECKOUT_BLOCK, "")],
    ["the milestone-due job is missing", ""],
    ["the milestone-due job has no steps", `  ${MILESTONE_DUE}:\n    runs-on: ubuntu-latest\n`],
  ];
  for (const [name, text] of reds) {
    const r = nOf(text);
    expect(`fixture red: ${name} fails assertion n`, !r.ok, r.detail);
  }
}

// Assertion h fixtures. The fake reader holds the regex under the scope job's own file name. The
// first regex names its own path, so it passes. The second does not name it. The third matches
// every path, so it fails on README.md.
const NATIVE_SELF = readRepo(".github/native-paths.regex");
const NATIVE_ANY = "^(native/|shared/|view-rules|checks\\.yml|.*)$\n";
const hOf = (regexText) =>
  nativeSelfCheck({ scopeJob: scopeGood, read: fakeRead({ ".github/native-paths.regex": regexText }) });
{
  const good = hOf(NATIVE_SELF);
  expect("fixture good: the regex that names its own path matches it, and README.md does not", good.ok, good.detail);
  const noSelf = hOf(NATIVE_FILE);
  expect("fixture red: the regex without its own path does not match it", !noSelf.ok, noSelf.detail);
  const everything = hOf(NATIVE_ANY);
  expect("fixture red: a regex that matches every path is not a pass", !everything.ok, everything.detail);
}

// Assertions i and j fixtures. PROOF_JOB_TEXT is the job as the proof needs it: a draft guard,
// contents and actions read, a checkout, and one run line. Each red case changes one piece of
// it with mutate(). The green controls keep a valid run that holds a comment opener, a lone
// apostrophe or a CLI argument.
const PROOF_IF = "    if: ${{ github.event_name == 'push' && !github.event.pull_request.draft }}";
const PROOF_JOB_TEXT = [
  `  ${PROOF}:`,
  PROOF_IF,
  "    runs-on: ubuntu-latest",
  "    timeout-minutes: 5",
  "    permissions:",
  "      contents: read",
  "      actions: read",
  "    steps:",
  "      - uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7.0.1",
  "        with:",
  "          persist-credentials: false",
  "      - name: fail unless the newest milestone run on main passed",
  "        env:",
  "          GITHUB_TOKEN: ${{ github.token }}",
  `        run: ${PROOF_RUN}`,
].join("\n") + "\n";
const PROOF_BASE = mutate(
  PRE_TEXT + MS_JOB_TEXT + PROOF_JOB_TEXT + rollupJob({ needs: [...NEEDS, MILESTONE_DUE] }),
  "  ci-done:\n    needs: [suite, screens, scope, native, zizmor, checks]\n",
  "  ci-done:\n    needs: [suite, screens, scope, native, zizmor, checks, milestone-due, milestone-proof]\n"
);
const proofResults = (text) => milestoneProofChecks(fJobs(text));
{
  const r = proofResults(PROOF_BASE);
  expect(
    "fixture good: the proof job, its staged rollup and the ci-done need pass i1 to j",
    r.every((x) => x.ok),
    r
      .filter((x) => !x.ok)
      .map((x) => `${x.label} (${x.detail})`)
      .join("; ")
  );
}
const PROOF_RED = [
  ["the proof job is missing", mutate(PROOF_BASE, PROOF_JOB_TEXT, ""), "i1"],
  [
    "the rollup needs the proof before its first green run",
    mutate(PROOF_BASE, "      - milestone-due\n", "      - milestone-due\n      - milestone-proof\n"),
    "i2",
  ],
  [
    "the proof's permissions are write-all",
    mutate(PROOF_BASE, "    permissions:\n      contents: read\n      actions: read\n", "    permissions: write-all\n"),
    "i3",
  ],
  ["the proof has actions: write", mutate(PROOF_BASE, "      actions: read\n", "      actions: write\n"), "i3"],
  [
    "the proof also has id-token: write",
    mutate(PROOF_BASE, "      actions: read\n", "      actions: read\n      id-token: write\n"),
    "i3",
  ],
  ["the proof has no actions: read", mutate(PROOF_BASE, "      actions: read\n", ""), "i3"],
  [
    "the proof has no permissions block",
    mutate(PROOF_BASE, "    permissions:\n      contents: read\n      actions: read\n", ""),
    "i3",
  ],
  [
    "the proof runs the native-paths form",
    mutate(
      PROOF_BASE,
      `        run: ${PROOF_RUN}`,
      "        run: node scripts/milestone-due.mjs --native-paths .github/native-paths.regex"
    ),
    "i4",
  ],
  [
    "the proof command is only in a trailing YAML comment",
    mutate(PROOF_BASE, `        run: ${PROOF_RUN}`, `        run: echo ok # ${PROOF_RUN}`),
    "i4",
  ],
  [
    "the proof command is only after a quoted comment opener in a block",
    mutate(PROOF_BASE, `        run: ${PROOF_RUN}`, `        run: |\n          echo "# ${PROOF_RUN}"`),
    "i4",
  ],
  [
    "the proof step has the push-to-main guard",
    mutate(
      PROOF_BASE,
      "      - name: fail unless the newest milestone run on main passed\n",
      `      - name: fail unless the newest milestone run on main passed\n${PUSH_MAIN_IF}\n`
    ),
    "i5",
  ],
  [
    "the checkout step has an event guard",
    mutate(
      PROOF_BASE,
      "          persist-credentials: false\n      - name: fail unless",
      "          persist-credentials: false\n        if: ${{ github.event_name == 'push' }}\n      - name: fail unless"
    ),
    "i5",
  ],
  [
    "the job-level if holds the draft guard alone, so a ready pull request runs it",
    mutate(PROOF_BASE, PROOF_IF, "    if: ${{ !github.event.pull_request.draft }}"),
    "i5",
  ],
  [
    "the job-level if takes a push or a ready pull request",
    mutate(PROOF_BASE, PROOF_IF, "    if: ${{ github.event_name == 'push' || !github.event.pull_request.draft }}"),
    "i5",
  ],
  [
    "the job-level if reads a ref and no event",
    mutate(PROOF_BASE, PROOF_IF, "    if: ${{ !github.event.pull_request.draft && github.ref == 'refs/heads/main' }}"),
    "i5",
  ],
  ["ci-done does not need the proof", mutate(PROOF_BASE, "milestone-due, milestone-proof]", "milestone-due]"), "j"],
];
for (const [name, text, id] of PROOF_RED) {
  let r;
  try {
    r = proofResults(text);
  } catch (e) {
    r = [{ label: `0 parse: ${e.message}`, ok: false, detail: e.message }];
  }
  const bad = r.filter((x) => !x.ok);
  expect(
    `fixture red: ${name} fails assertion ${id}`,
    bad.some((x) => x.label.split(" ")[0] === id),
    `failing: ${bad.map((x) => x.label.split(" ")[0]).join(", ") || "none"}`
  );
}
// The join: the rollup needs the proof. i2 fails until then, and i5 says whether the push-only if: was lifted.
{
  const joinedText = mutate(PROOF_BASE, "      - milestone-due\n", "      - milestone-due\n      - milestone-proof\n");
  const i5 = (text) => proofResults(text).find((r) => r.label.startsWith("i5 "));
  expect("fixture red: a joined proof that keeps the push-only if: fails assertion i5", !i5(joinedText).ok, i5(joinedText).detail);
  const lifted = mutate(joinedText, PROOF_IF, "    if: ${{ !github.event.pull_request.draft }}");
  expect("fixture good: a joined proof with the draft guard alone passes assertion i5", i5(lifted).ok, i5(lifted).detail);
}
const PROOF_GREEN = [
  [
    "the proof command on a later line of a block, after a quoted comment opener and a lone apostrophe",
    mutate(
      PROOF_BASE,
      `        run: ${PROOF_RUN}`,
      `        run: |\n          echo "# not a comment"\n          echo don't\n          ${PROOF_RUN}`
    ),
  ],
  [
    "the proof command with a branch argument",
    mutate(PROOF_BASE, `        run: ${PROOF_RUN}`, `        run: ${PROOF_RUN} --branch main`),
  ],
  [
    "the proof command with a YAML trailing comment holding a lone apostrophe",
    mutate(PROOF_BASE, `        run: ${PROOF_RUN}`, `        run: ${PROOF_RUN} # don't`),
  ],
];
for (const [name, text] of PROOF_GREEN) {
  const r = proofResults(text);
  expect(
    `fixture good: ${name} passes i1 to j`,
    r.every((x) => x.ok),
    r
      .filter((x) => !x.ok)
      .map((x) => `${x.label} (${x.detail})`)
      .join("; ")
  );
}

// Scanner cases for the new readers. A comment opener inside quotes, a lone apostrophe and a
// second line of a block must each leave the path or the text in place.
{
  const fake = fakeRead({ "package.json": "{}\n" });
  expect(
    "path finder: a path after a quoted comment opener is found",
    filesNamedIn('echo "# x" package.json', fake).has("package.json")
  );
  expect(
    "path finder: a path beside a lone apostrophe is found",
    filesNamedIn("echo don't package.json", fake).has("package.json")
  );
  expect(
    "path finder: a path on a later line of a block is found",
    filesNamedIn("set -e\necho\n  package.json\n", fake).has("package.json")
  );
  const doc = parseWorkflow(
    [
      "jobs:",
      "  j:",
      "    steps:",
      "      - run: |",
      '          echo "# not a comment"',
      "          echo don't",
      "          make native-check",
      "",
    ].join("\n")
  );
  const got = runText(doc.jobs.j).split("\n");
  expect(
    "block scalar: a quoted comment opener, a lone apostrophe and a later line all stay as run text",
    got.includes('echo "# not a comment"') && got.includes("echo don't") && got.includes("make native-check"),
    JSON.stringify(got)
  );
}

// ---- Fixtures for m1 and m2. The milestone file is MS_GOOD. ----
// m1 builds on MS_JOB_TEXT, the one home of the milestone-due job text. switchJob adds the job env
// key when value is given, and the dispatch step's if: reads the switch unless wired is false.
function switchJob(value, wired = true) {
  let t = MS_JOB_TEXT;
  if (value !== undefined) t = mutate(t, "    steps:\n", `    env:\n      ${SWITCH}: "${value}"\n    steps:\n`);
  if (wired) {
    t = mutate(
      t,
      `${PUSH_MAIN_IF}\n        env:`,
      "        if: ${{ env." + SWITCH + " == 'on' && github.event_name == 'push' && github.ref == 'refs/heads/main' }}\n        env:"
    );
  }
  return t;
}
// The test workflow with the switched milestone-due job. The rollup needs the proof only when joined.
const dueWf = (value, { proofIn = false, wired = true } = {}) =>
  PRE_TEXT + switchJob(value, wired) + rollupJob({ needs: [...NEEDS, MILESTONE_DUE, ...(proofIn ? [PROOF] : [])] });
const M1_RED = [
  ["the dispatch is on while the proof is outside the rollup", dueWf("on")],
  ["the dispatch is off while the proof is inside the rollup", dueWf("off", { proofIn: true })],
  ["the dispatch step does not read the switch", dueWf("off", { wired: false })],
  ["the job env has no switch", dueWf(undefined)],
];
const M1_GREEN = [
  ["the switch is off and read, while the proof is outside", dueWf("off")],
  ["the switch is on and read, once the proof is inside", dueWf("on", { proofIn: true })],
];
for (const [name, text] of M1_RED) {
  const r = dispatchCheck(text);
  expect(`fixture red: ${name} fails assertion m1`, !r.ok, r.detail);
}
for (const [name, text] of M1_GREEN) {
  const r = dispatchCheck(text);
  expect(`fixture good: ${name} passes m1`, r.ok, r.detail);
}

// m2. Each case gives its stamp; the milestone file and the test workflow are the same in every case.
const IGNORE_ENTRY = (name) => ({ name });
const STAMP_MERGE = { method: "merge", requiredChecks: [ROLLUP], deadlineMinutes: 65 };
const stampWith = (list, required = [ROLLUP]) =>
  JSON.stringify({ merge: { ...STAMP_MERGE, requiredChecks: required, ...(list === undefined ? {} : { ignoreChecks: list }) } }) + "\n";
const WF_STAGED = wf({});
const IGNORE_RED = [
  ["the entry names the test workflow", { stampText: stampWith([IGNORE_ENTRY("test")]) }],
  ["the entry names the milestone workflow", { stampText: stampWith([IGNORE_ENTRY("milestone")]) }],
  ["the entry names the milestone workflow under its file's own name", { stampText: stampWith([IGNORE_ENTRY("nightly")]), msText: MS_GOOD.replace("name: milestone", "name: nightly") }],
  ["the entry names a job in all-jobs-passed's needs", { stampText: stampWith([IGNORE_ENTRY("suite")]) }],
  ["the entry names the required check", { stampText: stampWith([IGNORE_ENTRY(ROLLUP)]) }],
  ["the entry has no name", { stampText: stampWith([{ reason: "x" }]) }],
  // The pages exemption covers the workflow's name only. A job the rollup needs, or a required check, named pages still counts.
  ["the stamp ignores pages and the rollup needs a job pages", { stampText: stampWith([IGNORE_ENTRY("pages")]), otherNames: ["test", "pages"], wfText: wf({ needs: [...NEEDS, "pages"] }) }],
  ["the stamp ignores pages and requiredChecks names pages", { stampText: stampWith([IGNORE_ENTRY("pages")], [ROLLUP, "pages"]), otherNames: ["test", "pages"] }],
];
const IGNORE_GREEN = [
  ["no merge.ignoreChecks key", { stampText: stampWith(undefined) }],
  ["an empty merge.ignoreChecks list", { stampText: stampWith([]) }],
  ["an entry for the pages workflow", { stampText: stampWith([{ name: "pages", reason: "no merge gate" }]), otherNames: ["test", "pages"] }],
];
for (const [name, args] of IGNORE_RED) {
  const bad = ignoreChecks({ msText: MS_GOOD, otherNames: ["test"], wfText: WF_STAGED, ...args }).filter((r) => !r.ok);
  expect(`fixture red: ${name} fails assertion m2`, bad.length > 0, `failing: ${bad.map((r) => r.detail).join("; ") || "none"}`);
}
for (const [name, args] of IGNORE_GREEN) {
  const bad = ignoreChecks({ msText: MS_GOOD, otherNames: ["test"], wfText: WF_STAGED, ...args }).filter((r) => !r.ok);
  expect(`fixture good: ${name} passes m2`, bad.length === 0, bad.map((r) => `${r.label} (${r.detail})`).join("; "));
}

{
  const failing = alarmChecks(null, NIGHTLY_FIXTURE)
    .filter((r) => !r.ok)
    .map((r) => r.id)
    .join(",");
  expect("fixture red: a missing alarm file fails 9, 10 and 11", failing === "9,10,11", `failing: ${failing}`);
}

const ALARM_RED = [
  ["cron moved before the nightly cron", mutate(GOOD_ALARM, '"47 7 * * *"', '"47 4 * * *"'), NIGHTLY_FIXTURE, "9"],
  ["cron equal to the nightly cron", mutate(GOOD_ALARM, '"47 7 * * *"', '"17 5 * * *"'), NIGHTLY_FIXTURE, "9"],
  ["cron is not a daily time", mutate(GOOD_ALARM, '"47 7 * * *"', '"47 7 * * 1"'), NIGHTLY_FIXTURE, "9"],
  ["cron is before a later nightly cron", GOOD_ALARM, NIGHTLY_LATER, "9"],
  [
    "two cron entries",
    mutate(GOOD_ALARM, "  workflow_dispatch:\n", '    - cron: "0 12 * * *"\n  workflow_dispatch:\n'),
    NIGHTLY_FIXTURE,
    "9",
  ],
  ["push trigger added", mutate(GOOD_ALARM, "  workflow_dispatch:\n", "  push:\n  workflow_dispatch:\n"), NIGHTLY_FIXTURE, "9"],
  ["workflow_dispatch missing", mutate(GOOD_ALARM, "  workflow_dispatch:\n", ""), NIGHTLY_FIXTURE, "9"],
  [
    "permissions gain pull-requests: read",
    mutate(GOOD_ALARM, "      issues: write\n", "      issues: write\n      pull-requests: read\n"),
    NIGHTLY_FIXTURE,
    "10",
  ],
  [
    "contents is write, not read",
    mutate(GOOD_ALARM, "      contents: read\n", "      contents: write\n"),
    NIGHTLY_FIXTURE,
    "10",
  ],
  [
    "contents permission missing",
    mutate(GOOD_ALARM, "      contents: read\n", ""),
    NIGHTLY_FIXTURE,
    "10",
  ],
  [
    "permissions are write-all",
    mutate(GOOD_ALARM, "    permissions:\n      actions: read\n      contents: read\n      issues: write\n", "    permissions: write-all\n"),
    NIGHTLY_FIXTURE,
    "10",
  ],
  ["issues is read, not write", mutate(GOOD_ALARM, "      issues: write", "      issues: read"), NIGHTLY_FIXTURE, "10"],
  ["issues permission missing", mutate(GOOD_ALARM, "      issues: write\n", ""), NIGHTLY_FIXTURE, "10"],
  [
    "permissions are an empty map",
    mutate(GOOD_ALARM, "    permissions:\n      actions: read\n      contents: read\n      issues: write\n", "    permissions: {}\n"),
    NIGHTLY_FIXTURE,
    "10",
  ],
  [
    "job-level permissions drop issues",
    mutate(GOOD_ALARM, "    permissions:\n      actions: read\n      contents: read\n      issues: write\n", "    permissions: {actions: read, contents: read}\n"),
    NIGHTLY_FIXTURE,
    "10",
  ],
  [
    "flow map repeats a key",
    mutate(GOOD_ALARM, "    permissions:\n      actions: read\n      contents: read\n      issues: write\n", "    permissions: {actions: read, actions: write, issues: write}\n"),
    NIGHTLY_FIXTURE,
    "10",
  ],
  [
    "top-level permissions carry issues: write",
    mutate(GOOD_ALARM, "  contents: read\njobs:", "  contents: read\n  issues: write\njobs:"),
    NIGHTLY_FIXTURE,
    "10b",
  ],
  ["top-level permissions are write-all", mutate(GOOD_ALARM, "permissions:\n  actions: read\n  contents: read\njobs:", "permissions: write-all\njobs:"), NIGHTLY_FIXTURE, "10b"],
  ["top-level permissions are missing", mutate(GOOD_ALARM, "permissions:\n  actions: read\n  contents: read\njobs:", "jobs:"), NIGHTLY_FIXTURE, "10b"],
  ["pinned to @main", mutate(GOOD_ALARM, "@" + ACTION_PIN, "@main"), NIGHTLY_FIXTURE, "11"],
  ["pinned to a 40-hex sha", mutate(GOOD_ALARM, "@" + ACTION_PIN, "@" + SHA_CALL), NIGHTLY_FIXTURE, "11"],
  [
    "checkout step added",
    mutate(
      GOOD_ALARM,
      "    steps:\n",
      "    steps:\n      - uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7.0.1\n"
    ),
    NIGHTLY_FIXTURE,
    "11",
  ],
  ["second step added", GOOD_ALARM + "      - run: echo hi\n", NIGHTLY_FIXTURE, "11"],
  [
    "second job added",
    GOOD_ALARM + "  other:\n    runs-on: ubuntu-latest\n    steps:\n      - run: echo hi\n",
    NIGHTLY_FIXTURE,
    "11",
  ],
  ["file does not parse", mutate(GOOD_ALARM, "jobs:\n", "jobs:\n  ??? broken\n"), NIGHTLY_FIXTURE, "9"],
];

for (const [name, text, nightly, id] of ALARM_RED) {
  const bad = alarmChecks(text, nightly).filter((r) => !r.ok);
  expect(
    `fixture red: alarm ${name} fails assertion ${id}`,
    bad.some((r) => r.id === id),
    `failing: ${bad.map((r) => r.id).join(", ") || "none"}`
  );
}

const ALARM_GREEN = [
  [
    "job permissions in flow form",
    mutate(GOOD_ALARM, "    permissions:\n      actions: read\n      contents: read\n      issues: write\n", "    permissions: {actions: read, contents: read, issues: write}\n"),
  ],
  [
    "top-level permissions in flow form",
    mutate(GOOD_ALARM, "permissions:\n  actions: read\n  contents: read\njobs:", "permissions: {actions: read, contents: read}\njobs:"),
  ],
];

for (const [name, text] of ALARM_GREEN) {
  const bad = alarmChecks(text, NIGHTLY_FIXTURE).filter((r) => !r.ok);
  expect(
    `fixture green: alarm ${name} passes 9, 10 and 11`,
    bad.length === 0,
    bad.map((r) => `${r.label} (${r.detail})`).join("; ")
  );
}

// Assertion 12: every claude-settings pin in every workflow file names @stable. The
// files are read from the repo, so a workflow added later is covered too. The scan must
// find a pin before the pins are compared, or an empty scan would pass.
// A pin is a uses: value, read by the workflow parser above, so a comment or a run: block
// that names a pin is text and does not count.
function usesValues(node, out) {
  if (Array.isArray(node)) for (const n of node) usesValues(n, out);
  else if (isMap(node))
    for (const [k, v] of Object.entries(node)) {
      if (k === "uses" && typeof v === "string") out.push(v);
      else usesValues(v, out);
    }
  return out;
}
function pinRefs(files) {
  const found = [];
  for (const { name, text } of files) {
    for (const u of usesValues(parseWorkflow(text), [])) {
      if (!u.startsWith(ACTIONS)) continue;
      const rest = u.slice(ACTIONS.length);
      const at = rest.indexOf("@");
      found.push({ where: name, action: at < 0 ? rest : rest.slice(0, at), ref: at < 0 ? undefined : rest.slice(at + 1) });
    }
  }
  return found;
}
const offPins = (found) =>
  found.filter((f) => f.ref !== ACTION_PIN).map((f) => `${f.where} ${f.action}@${f.ref ?? "no ref"}`);

{
  let files = null;
  try {
    const dir = resolve(ROOT, ".github/workflows");
    files = readdirSync(dir)
      .filter((f) => /\.ya?ml$/.test(f))
      .sort()
      .map((f) => ({ name: `.github/workflows/${f}`, text: readFileSync(resolve(dir, f), "utf8") }));
  } catch {
    files = null;
  }
  if (files === null) expect("12 the workflow files can be read", false, "cannot read .github/workflows");
  else {
    let found = null;
    try {
      found = pinRefs(files);
    } catch (e) {
      expect("12 the workflow files parse", false, e.message);
    }
    if (found !== null) {
      expect("12 the scan finds a claude-settings pin in the workflow files", found.length > 0, "no pin found");
      const off = offPins(found);
      expect("12 every claude-settings pin in every workflow file names @stable", off.length === 0, off.join("; "));
    }
  }
}

// Assertions 39 to 41. HANG_STOP_LINE is a copy: its home is claude-settings, which this repo's
// tests cannot read. A shell may stand before {0}.
const HANG_STOP_LINE = String.raw`python3 -I -c "import os,runpy,shutil,subprocess,sys; p=os.path.dirname(os.environ['RUNNER_WORKSPACE'])+'/_actions/swlshiv/claude-settings/stable/bin/hang-shell'; os.path.exists(p) and runpy.run_path(p,run_name='__main__'); print('::warning::bin/hang-shell is missing, this step has no hang stop',flush=True); s=sys.argv[-1]; h=sys.argv[-2]; q=chr(39); n=os.name=='nt'; n and shutil.copy(s,s+'.ps1'); sys.exit(subprocess.call(['powershell' if h=='powershell' else 'pwsh','-command','$ErrorActionPreference='+q+'stop'+q+'; . '+q+s+'.ps1'+q+'; exit $LASTEXITCODE'] if n else ['bash','--noprofile','--norc','-e','-o','pipefail',s] if h=='bash' else ['bash','-e',s]))"`;
const HANG_SHELLS = ["", " bash", " pwsh", " powershell"].map((own) => `${HANG_STOP_LINE}${own} {0}`);
function hangStopScan(files) {
  const found = { runs: 0, 39: [], 40: [], 41: [] };
  for (const { name, text } of files) {
    const doc = parseWorkflow(text);
    for (const [id, job] of Object.entries(isMap(doc.jobs) ? doc.jobs : {})) {
      if (!isMap(job)) continue;
      const at = `${name} ${id}`;
      const steps = Array.isArray(job.steps) ? job.steps.filter(isMap) : [];
      if (job["timeout-minutes"] !== undefined) found[39].push(at);
      steps.forEach((step, i) => {
        const where = `${at} step ${i + 1}`;
        if (step["timeout-minutes"] !== undefined) found[39].push(where);
        if (step.run === undefined) return;
        found.runs++;
        const shell = step.shell ?? job.defaults?.run?.shell ?? doc.defaults?.run?.shell;
        if (!HANG_SHELLS.includes(shell)) found[40].push(where);
      });
      const downloads = steps.some((s) => {
        const uses = String(s.uses ?? "");
        return uses.startsWith("swlshiv/claude-settings/") && uses.endsWith("@" + ACTION_PIN);
      });
      if (steps.some((s) => s.run !== undefined) && !downloads) found[41].push(at);
    }
  }
  return found;
}

const HANG_WHAT = {
  39: "no job and no step in any workflow sets timeout-minutes",
  40: "every run: step in every workflow runs under the hang stop shell",
  41: "every job with a run: step downloads hang-shell through a claude-settings action at @stable",
};
{
  let found = null;
  try {
    const dir = resolve(ROOT, ".github/workflows");
    found = hangStopScan(
      readdirSync(dir)
        .filter((f) => /\.ya?ml$/.test(f))
        .sort()
        .map((f) => ({ name: f, text: readFileSync(resolve(dir, f), "utf8") }))
    );
  } catch (e) {
    expect("39 the workflow files can be read and parsed", false, e.message);
  }
  if (found !== null) {
    expect("40 the scan finds a run: step in the workflow files", found.runs > 0, "no run: step found");
    for (const id of [39, 40, 41]) expect(`${id} ${HANG_WHAT[id]}`, found[id].length === 0, found[id].join("; "));
  }
}

const HANG_DOWNLOAD = `      - name: Download hang-shell\n        if: false\n        uses: swlshiv/claude-settings/actions/push-skip@${ACTION_PIN}\n`;
const HANG_GOOD =
  `defaults:\n  run:\n    shell: ${HANG_STOP_LINE} {0}\njobs:\n  j:\n    runs-on: ubuntu-latest\n    steps:\n` +
  HANG_DOWNLOAD +
  "      - run: echo one\n      - name: two\n        run: |\n          timeout-minutes: 5\n          echo don't\n";
const HANG_RED = [
  ["a job cap", mutate(HANG_GOOD, "    steps:\n", "    timeout-minutes: 5\n    steps:\n"), 39],
  ["a step cap", mutate(HANG_GOOD, "      - run: echo one\n", "      - run: echo one\n        timeout-minutes: 5\n"), 39],
  ["no default shell", mutate(HANG_GOOD, `defaults:\n  run:\n    shell: ${HANG_STOP_LINE} {0}\n`, ""), 40],
  ["a step names plain bash", mutate(HANG_GOOD, "      - run: echo one\n", "      - run: echo one\n        shell: bash\n"), 40],
  ["a job default names plain bash", mutate(HANG_GOOD, "    steps:\n", "    defaults:\n      run:\n        shell: bash\n    steps:\n"), 40],
  ["the default line has lost its runpy call", mutate(HANG_GOOD, "runpy.run_path(p,run_name='__main__'); ", ""), 40],
  ["no claude-settings action in the job", mutate(HANG_GOOD, HANG_DOWNLOAD, ""), 41],
  ["the download is at another ref", mutate(HANG_GOOD, `push-skip@${ACTION_PIN}`, "push-skip@main"), 41],
];
for (const [name, text, id] of HANG_RED) {
  const found = hangStopScan([{ name: "x.yml", text }]);
  expect(`fixture red: ${name} fails assertion ${id}`, found[id].length > 0, "not found");
}
const HANG_GREEN = [
  ["the default line, with cap words and a lone quote in a run block", HANG_GOOD],
  ["a step names the line with bash", mutate(HANG_GOOD, "      - run: echo one\n", `      - run: echo one\n        shell: ${HANG_STOP_LINE} bash {0}\n`)],
  ["a comment names a cap", mutate(HANG_GOOD, "    steps:\n", "    # timeout-minutes: 5\n    steps:\n")],
  ["a job with no run: step needs no download", `jobs:\n  j:\n    runs-on: ubuntu-latest\n    steps:\n      - uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1\n`],
];
for (const [name, text] of HANG_GREEN) {
  const found = hangStopScan([{ name: "x.yml", text }]);
  const bad = [39, 40, 41].flatMap((id) => found[id].map((w) => `${id} ${w}`));
  expect(`fixture green: ${name}`, bad.length === 0, bad.join("; "));
}

const PIN_RED = [
  ["a test workflow pin names a 40-hex sha", ".github/workflows/checks.yml", mutate(GOOD, "ste-lint@" + ACTION_PIN, "ste-lint@" + SHA_CALL), "ste-lint"],
  ["a new workflow pin names a 40-hex sha", ".github/workflows/new-check.yml", mutate(GOOD_ALARM, "@" + ACTION_PIN, "@" + SHA_CALL), "ci-alarm"],
  ["a pin has no ref", ".github/workflows/ci-alarm.yml", mutate(GOOD_ALARM, "@" + ACTION_PIN, ""), "ci-alarm"],
  ["ste-lint pinned to @main", ".github/workflows/checks.yml", mutate(GOOD, "ste-lint@" + ACTION_PIN, "ste-lint@main"), "ste-lint"],
  ["ci-done-comment pinned to @main", ".github/workflows/checks.yml", mutate(GOOD, "ci-done-comment@" + ACTION_PIN, "ci-done-comment@main"), "ci-done-comment"],
];
for (const [name, file, text, action] of PIN_RED) {
  const off = offPins(pinRefs([{ name: file, text }]));
  expect(`fixture red: ${name} fails assertion 12`, off.some((d) => d.startsWith(`${file} ${action}@`)), `detail: ${off.join("; ") || "none"}`);
}

const PIN_GREEN = [
  ["every pin names @stable", [{ name: "checks.yml", text: GOOD }, { name: "ci-alarm.yml", text: GOOD_ALARM }]],
  [
    "a quoted pin names @stable",
    [{ name: "x.yml", text: `jobs:\n  j:\n    steps:\n      - uses: "swlshiv/claude-settings/actions/ste-lint@${ACTION_PIN}"\n` }],
  ],
  [
    "a comment and a run block name another pin",
    [
      {
        name: "x.yml",
        text: "# uses: swlshiv/claude-settings/actions/all-jobs-passed@main\njobs:\n  j:\n    runs-on: ubuntu-latest\n    steps:\n      - run: |\n          uses: swlshiv/claude-settings/actions/all-jobs-passed@main\n",
      },
    ],
  ],
  [
    "a file with no claude-settings pin",
    [{ name: "x.yml", text: "jobs:\n  build:\n    steps:\n      - uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7.0.1\n" }],
  ],
];
for (const [name, files] of PIN_GREEN) {
  const off = offPins(pinRefs(files));
  expect(`fixture good: ${name} passes assertion 12`, off.length === 0, off.join("; "));
}

// Assertions 13 to 24: the mutation-report job, the needs that gate it, and the known defects it
// replays. Each check returns { id, label, ok, detail, unknown }. unknown marks a read that could not
// run (a shallow clone has no whole history to read). It is printed as unknown, never as green.
const MUTATION_JOB = "mutation-report";
const MUTATION_ACTION = ACTIONS + MUTATION_JOB;
const MUTATION_PROFILE = "mailaudit";
const CHECKOUT = "actions/checkout@";
const SETUP_NODE = "actions/setup-node@";
const DRAFT_ONLY = "!github.event.pull_request.draft";
const KNOWN_DEFECTS = resolve(ROOT, ".github/known-defects.json");
const KD_FIELDS = ["id", "name", "file", "old", "new", "argv", "classify"];
const KD_CLASSIFY = "fail_line";
const SHORT_HASH = /^[0-9a-f]{7,40}/;

// The jobs map of a workflow text, or null when the text is absent or outside the parser's subset.
function parsedJobs(text) {
  if (text === null) return null;
  try {
    const doc = parseWorkflow(text);
    return isMap(doc.jobs) ? doc.jobs : {};
  } catch {
    return null;
  }
}
const jobOf = (jobs, id) => (jobs !== null && Object.hasOwn(jobs, id) && isMap(jobs[id]) ? jobs[id] : undefined);
const needsIn = (jobs, id) => needsOf(jobOf(jobs, id));

// Assertion 25: the ship job of testflight.yml checks out with ref: ${{ github.ref }}. A manual run can
// queue for a runner while a merge moves main, so the checkout names the branch and builds its tip at
// run start. The main-only guard in Pick apps reads GITHUB_REF and is a different check.
const TF_SHIP = "ship";
const TF_REF = "${{ github.ref }}";
// The one result for assertion 25. Each failure names its own cause; the scope (the ship job, its one
// checkout) is checked before the subject (the ref).
function testflightRefCheck(text) {
  const id = "25";
  const label = `${id} testflight.yml's ${TF_SHIP} job checks out with ref: ${TF_REF}`;
  const fail = (detail) => ({ id, label, ok: false, detail });
  if (text === null) return fail(`cannot read ${TESTFLIGHT_WORKFLOW}`);
  const jobs = parsedJobs(text);
  if (jobs === null) return fail(`${TESTFLIGHT_WORKFLOW} is outside the parser's subset`);
  const ship = jobOf(jobs, TF_SHIP);
  if (ship === undefined) return fail(`no ${TF_SHIP} job`);
  const checkouts = steps(ship).filter((s) => typeof s.uses === "string" && s.uses.startsWith(CHECKOUT));
  if (checkouts.length !== 1) return fail(`${TF_SHIP} job has ${checkouts.length} checkout steps; expected 1`);
  const cw = isMap(checkouts[0].with) ? checkouts[0].with : {};
  return { id, label, ok: cw.ref === TF_REF, detail: `checkout with: ${JSON.stringify(cw)}` };
}

function mutationJobChecks(text, toolVersions) {
  const out = [];
  const add = (id, what, ok, detail = "") => out.push({ id, label: `${id} ${what}`, ok: Boolean(ok), detail });
  const jobs = parsedJobs(text);
  const job = jobOf(jobs, MUTATION_JOB);
  add(
    "13",
    `checks.yml has a job ${MUTATION_JOB}`,
    job !== undefined,
    jobs === null ? "no readable workflow" : "no job with that id"
  );

  const js = steps(job);
  const at = js.findIndex((s) => typeof s.uses === "string" && s.uses.startsWith(MUTATION_ACTION + "@"));
  const action = at < 0 ? undefined : js[at];
  const ref = action ? action.uses.slice(MUTATION_ACTION.length + 1) : undefined;
  const profile = action && isMap(action.with) ? action.with.profile : undefined;
  add(
    "14",
    `its step uses ${MUTATION_ACTION} at @${ACTION_PIN} with profile: ${MUTATION_PROFILE}`,
    ref === ACTION_PIN && profile === MUTATION_PROFILE,
    `uses ${JSON.stringify(action?.uses ?? null)}; profile ${JSON.stringify(profile ?? null)}`
  );

  const checkout = js.find((s) => typeof s.uses === "string" && s.uses.startsWith(CHECKOUT));
  const cw = checkout && isMap(checkout.with) ? checkout.with : {};
  add(
    "15",
    "its checkout has fetch-depth 0 and persist-credentials false",
    checkout !== undefined && String(cw["fetch-depth"]) === "0" && String(cw["persist-credentials"]) === "false",
    `checkout with: ${JSON.stringify(cw)}`
  );

  const node = js.findIndex(
    (s) =>
      typeof s.uses === "string" &&
      s.uses.startsWith(SETUP_NODE) &&
      isMap(s.with) &&
      s.with["node-version-file"] === ".tool-versions"
  );
  add(
    "16",
    "an actions/setup-node step that reads .tool-versions runs before the action, and it names a node version",
    node >= 0 && at >= 0 && node < at && /^node +\d+(\.\d+)*[ \t]*$/m.test(toolVersions),
    `setup-node at step ${node}; the action at step ${at}; .tool-versions: ${JSON.stringify(toolVersions)}`
  );

  add(
    "17",
    "its job-level if: is only the draft guard",
    job !== undefined && normIf(ifText(job)) === DRAFT_ONLY,
    `if: ${JSON.stringify(job?.if ?? null)}`
  );

  return out;
}

function needsChecks(text) {
  const out = [];
  const add = (id, what, ok, detail = "") => out.push({ id, label: `${id} ${what}`, ok: Boolean(ok), detail });
  const jobs = parsedJobs(text);
  const done = needsIn(jobs, CI_DONE);
  add("19", `${CI_DONE} needs ${MUTATION_JOB}`, done.includes(MUTATION_JOB), `ci-done needs ${JSON.stringify(done)}`);
  return out;
}

// ---- The suite job's shards: assertions s1 to s6 ----
const SUITE_JOB = "suite";
// Every command the suite job runs, bar the app suite (s5 reads that one) and check:docs, which sums the
// part logs of three runners and so runs in the docs job (s7). Each is one step, in one shard. A command
// that moves to another shard stays here; one that is retired leaves.
const SUITE_WORK = [
  "npm run check:rules",
  "npm run test:rules",
  "npm run test:recent-rules",
  "npm run test:check-docs",
  "npm run test:check-records",
  "npm run test:worker",
  "npm run test:extension",
  "node extension/build.mjs --check",
  "npm run test:send-key",
  "npm run test:view-rules",
  "npm run test:ci-wiring",
  "npm run test:key-state",
  "npm run test:ask-focus",
  "npm run test:fail-line",
  "npm run test:tests-for",
  "npm run test:milestone-due",
  "npm run test:golden",
  "npm run check:golden --silent",
  "npm run check:build --silent",
  "npm run check:seed --silent",
  "npm run check:records --silent",
  "node test/photoget.test.mjs",
];
const SHARD_IF = /^matrix\.shard==(\d+)$/;
// Setup runs in every shard: the checkout, the node setup and the install.
const isSetupStep = (s) =>
  (typeof s.uses === "string" && (s.uses.startsWith(CHECKOUT) || s.uses.startsWith(SETUP_NODE))) ||
  (typeof s.run === "string" && s.run.trim() === "npm ci");
const stepLabel = (s) =>
  typeof s.name === "string"
    ? s.name
    : typeof s.run === "string"
      ? s.run.trim().split("\n").pop()
      : String(s.uses ?? "a step with no run or uses");

// The patterns that read a step as running the app suite: node on its file, and each package.json
// script that runs it. null when package.json has no scripts to read.
function appRunners(pkgText) {
  let scripts;
  try {
    scripts = JSON.parse(pkgText).scripts;
  } catch {
    return null;
  }
  if (!isMap(scripts)) return null;
  const esc = (x) => x.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
  const names = Object.keys(scripts).filter((n) => typeof scripts[n] === "string" && scripts[n].includes("test/app.test.mjs"));
  return [
    /\bnode\s+(?:\.\/)?test\/app\.test\.mjs\b/,
    ...names.map((n) => (n === "test" ? /\bnpm\s+(?:run\s+)?test(?![\w:-])/ : new RegExp(`\\bnpm\\s+run\\s+${esc(n)}(?![\\w:-])`))),
  ];
}
// The part a step selects: "all" with no MAILDAY_TEST_PART (or an empty one), the whole number written
// in its run line or env map, or null for any other value.
function stepPart(step) {
  const m = typeof step.run === "string" ? /\bMAILDAY_TEST_PART=(\S*)/.exec(step.run) : null;
  const fromEnv = isMap(step.env) && step.env.MAILDAY_TEST_PART !== undefined ? String(step.env.MAILDAY_TEST_PART) : undefined;
  const v = m ? m[1].replace(/^["']|["']$/g, "") : fromEnv;
  if (v === undefined || v === "") return "all";
  return /^[1-9]\d*$/.test(v) ? Number(v) : null;
}

function shardChecks({ wfText, pkgText, partCount }) {
  const out = [];
  const add = (id, what, ok, detail = "") => out.push({ id, label: `${id} ${what}`, ok: Boolean(ok), detail });
  const jobs = parsedJobs(wfText);
  const job = jobOf(jobs, SUITE_JOB);
  const js = steps(job);
  const none = job === undefined ? (jobs === null ? "no readable workflow" : `no ${SUITE_JOB} job`) : "";
  const matrix = isMap(job) && isMap(job.strategy) && isMap(job.strategy.matrix) ? job.strategy.matrix.shard : undefined;
  const shards = Array.isArray(matrix) ? matrix.map(String) : [];

  add(
    "s1",
    `the ${SUITE_JOB} job's matrix lists at least two distinct whole-number shards`,
    shards.length >= 2 && shards.every((x) => /^[1-9]\d*$/.test(x)) && new Set(shards).size === shards.length,
    none || `matrix shard: ${JSON.stringify(matrix ?? null)}`
  );

  const setup = js.filter(isSetupStep);
  const setupBad = setup.filter((s) => normIf(ifText(s)).includes("matrix.shard"));
  add(
    "s2",
    `every checkout, setup-node and npm ci step of the ${SUITE_JOB} job runs in every shard`,
    setup.length > 0 && setupBad.length === 0,
    none || (setup.length === 0 ? "the job has no setup step" : `a shard if: on ${setupBad.map(stepLabel).join(", ")}`)
  );

  const work = js.filter((s) => !isSetupStep(s) && !isHangDownload(s));
  const cause = (s) => {
    if (s.if === undefined) return `${stepLabel(s)} has no if:, so it runs in every shard`;
    const m = SHARD_IF.exec(normIf(ifText(s)));
    if (!m) return `${stepLabel(s)} has if: ${ifText(s)}, which is not matrix.shard == N`;
    if (!shards.includes(m[1])) return `${stepLabel(s)} names shard ${m[1]}, which the matrix does not list, so it runs in none`;
    return null;
  };
  const bad3 = work.map(cause).filter((x) => x !== null);
  add(
    "s3",
    `every other step of the ${SUITE_JOB} job runs in exactly one shard (if: matrix.shard == N, N a listed shard)`,
    work.length > 0 && bad3.length === 0,
    none || (work.length === 0 ? "the job has no work step" : bad3.join("; "))
  );

  const runs = js.map((s) => (typeof s.run === "string" ? s.run.trim() : null));
  const dropped = SUITE_WORK.filter((c) => !runs.includes(c));
  const twice = SUITE_WORK.filter((c) => runs.filter((r) => r === c).length > 1);
  add(
    "s4",
    `each of the ${SUITE_WORK.length} commands the ${SUITE_JOB} job must run is exactly one step`,
    dropped.length === 0 && twice.length === 0,
    [none, dropped.length ? `no step runs: ${dropped.join(", ")}` : "", twice.length ? `more than one step runs: ${twice.join(", ")}` : ""]
      .filter(Boolean)
      .join("; ")
  );

  const runners = appRunners(pkgText);
  const appParts = runners === null ? [] : js.filter((s) => typeof s.run === "string" && runners.some((re) => re.test(s.run))).map(stepPart);
  const coverage = (n) => appParts.filter((p) => p === "all" || p === n).length;
  const bad5 = [];
  for (let n = 1; n <= partCount; n++) if (coverage(n) !== 1) bad5.push(`part ${n} runs in ${coverage(n)} steps`);
  for (const p of appParts) {
    if (p === null) bad5.push("a step sets MAILDAY_TEST_PART to a value that is not a whole number");
    else if (p !== "all" && p > partCount) bad5.push(`a step selects part ${p}, beyond the count of ${partCount}`);
  }
  add(
    "s5",
    "each part of the app suite runs in exactly one step",
    runners !== null && Number.isInteger(partCount) && partCount >= 1 && bad5.length === 0,
    runners === null ? "package.json has no scripts to read" : [none, ...bad5].filter(Boolean).join("; ")
  );
  return out;
}

// s6: the part selector and its gate, passed in so a fixture can hand them a broken copy.
function partSelectChecks({ select, gateOf, count }) {
  const out = [];
  const add = (what, ok, detail = "") => out.push({ id: "s6", label: `s6 ${what}`, ok: Boolean(ok), detail });
  const pick = (v) => {
    try {
      return select(v === undefined ? {} : { MAILDAY_TEST_PART: v }, count);
    } catch {
      return "throws";
    }
  };
  for (const [v, want] of [[undefined, 0], ["", 0], ["1", 1], [String(count), count]])
    add(`MAILDAY_TEST_PART ${JSON.stringify(v ?? null)} selects ${want === 0 ? "every part" : `part ${want}`}`, pick(v) === want, `selected ${JSON.stringify(pick(v))}`);
  for (const v of ["0", String(count + 1), "x", "1 ", "01", "-1", "1.5"])
    add(`MAILDAY_TEST_PART ${JSON.stringify(v)} is refused`, pick(v) === "throws", `selected ${JSON.stringify(pick(v))}`);

  const parts = Array.from({ length: count }, (_, i) => i + 1);
  const asks = (env, ns) => {
    const g = gateOf(env, count);
    return [ns.map((n) => g.inPart(n)), g];
  };
  const [answers] = asks({ MAILDAY_TEST_PART: "2" }, parts);
  add("with part 2 chosen, only part 2's block runs", JSON.stringify(answers) === JSON.stringify(parts.map((n) => n === 2)), `blocks run: ${JSON.stringify(answers)}`);
  const [every] = asks({}, parts);
  add("with no part chosen, every block runs", every.every(Boolean), `blocks run: ${JSON.stringify(every)}`);
  const checkOf = (ns) => {
    const [, g] = asks({}, ns);
    try {
      g.check();
      return "passes";
    } catch {
      return "throws";
    }
  };
  add("the gate passes when each part asks once", checkOf(parts) === "passes", `check ${checkOf(parts)}`);
  add("the gate refuses a part that never asks", checkOf(parts.slice(1)) === "throws", `check ${checkOf(parts.slice(1))}`);
  add("the gate refuses a part that asks twice", checkOf([...parts, 1]) === "throws", `check ${checkOf([...parts, 1])}`);
  add("the gate refuses a block beyond the count", checkOf([...parts, count + 1]) === "throws", `check ${checkOf([...parts, count + 1])}`);
  return out;
}

// s7 and s8: check:docs sums the part logs the suite shards wrote on three runners, so it runs in its own
// job after them. A job that runs nothing, or that the rollup and ci-done do not wait for, would let a
// red check:docs pass.
const DOCS_JOB = "docs";
const DOCS_COMMAND = "npm run check:docs --silent";
function docsJobChecks(text) {
  const out = [];
  const add = (id, what, ok, detail = "") => out.push({ id, label: `${id} ${what}`, ok: Boolean(ok), detail });
  const jobs = parsedJobs(text);
  const job = jobOf(jobs, DOCS_JOB);
  const runs = steps(job).map((s) => (typeof s.run === "string" ? s.run.trim() : null));
  const count = runs.filter((r) => r === DOCS_COMMAND).length;
  add(
    "s7",
    `the ${DOCS_JOB} job runs ${DOCS_COMMAND} in exactly one step`,
    job !== undefined && count === 1,
    job === undefined ? (jobs === null ? "no readable workflow" : `no ${DOCS_JOB} job`) : `${count} steps run it`
  );
  const lacking = [ROLLUP, CI_DONE].filter((id) => !needsIn(jobs, id).includes(DOCS_JOB));
  add(
    "s8",
    `the ${ROLLUP} and ${CI_DONE} jobs each need the ${DOCS_JOB} job`,
    jobs !== null && jobOf(jobs, ROLLUP) !== undefined && jobOf(jobs, CI_DONE) !== undefined && lacking.length === 0,
    jobs === null ? "no readable workflow" : `no ${DOCS_JOB} in needs of: ${lacking.join(", ")}`
  );
  return out;
}

// true when the clone holds the whole history, false when shallow, null when git cannot say.
function historyWhole(root) {
  const r = spawnSync("git", ["rev-parse", "--is-shallow-repository"], { cwd: root, encoding: "utf8" });
  return r.status === 0 ? r.stdout.trim() === "false" : null;
}
function commitInHistory(prefix, root) {
  const r = spawnSync("git", ["rev-parse", "--verify", "--quiet", `${prefix}^{commit}`], { cwd: root, encoding: "utf8" });
  return r.status === 0;
}

// readHistory reads the commits even in a shallow clone. Only the fixtures pass it, and they name
// commits every clone holds (HEAD, and a hash that exists nowhere).
function knownDefectChecks(text, root, readHistory = false) {
  const out = [];
  const add = (id, what, ok, detail = "", unknown = false) =>
    out.push({ id, label: `${id} ${what}`, ok: Boolean(ok), detail, unknown });
  let parsed = null;
  let why = "no readable file";
  if (text !== null) {
    try {
      parsed = JSON.parse(text);
      why = Array.isArray(parsed) ? "the list is empty" : "not a list";
    } catch (e) {
      why = `not JSON: ${e.message}`;
    }
  }
  const rows = Array.isArray(parsed) ? parsed : [];
  const whose = (pred) => rows.flatMap((e, i) => (pred(e) ? [] : [i]));

  add("20", "known-defects.json is a readable, non-empty list", rows.length > 0, rows.length === 0 ? why : "");

  const hasFields = (e) =>
    isMap(e) &&
    KD_FIELDS.every((k) => Object.hasOwn(e, k)) &&
    ["id", "name", "file", "old", "new", "classify"].every((k) => typeof e[k] === "string") &&
    Array.isArray(e.argv) &&
    e.argv.length > 0 &&
    e.argv.every((a) => typeof a === "string");
  add(
    "21",
    "each defect has id, name, file, old, new, argv and classify",
    rows.length > 0 && whose(hasFields).length === 0,
    `defects without every field, by index: ${JSON.stringify(whose(hasFields))}`
  );

  const classifyOk = (e) => isMap(e) && e.classify === KD_CLASSIFY;
  add(
    "22",
    `each defect's classify is ${KD_CLASSIFY}`,
    rows.length > 0 && whose(classifyOk).length === 0,
    `defects with another classify, by index: ${JSON.stringify(whose(classifyOk))}`
  );

  const shortHash = (e) => isMap(e) && typeof e.id === "string" && SHORT_HASH.test(e.id);
  const what23 = "each defect's id starts with a 7+ hex short hash of a commit in history";
  const badShape = whose(shortHash);
  const whole = readHistory || historyWhole(root) === true;
  if (rows.length === 0 || badShape.length > 0) {
    add("23", what23, false, rows.length === 0 ? "no list" : `ids without a short hash, by index: ${JSON.stringify(badShape)}`);
  } else if (!whole) {
    add("23", what23, true, "the clone is shallow or git cannot say, so the commits are not read", true);
  } else {
    const missing = whose((e) => commitInHistory(e.id.match(SHORT_HASH)[0], root));
    add("23", what23, missing.length === 0, `ids naming no commit, by index: ${JSON.stringify(missing)}`);
  }

  const fileInRepo = (e) => isMap(e) && typeof e.file === "string" && existsSync(join(root, e.file));
  add(
    "24",
    "each defect's file is in the repo",
    rows.length > 0 && whose(fileInRepo).length === 0,
    `defects whose file is not in the repo, by index: ${JSON.stringify(whose(fileInRepo))}`
  );
  return out;
}

// An unknown read is printed as unknown locally. In CI it is red (decision ci-unknown-is-red).
const show = (r) => {
  if (!r.unknown) return expect(r.label, r.ok, r.detail);
  if (process.env.CI === "true") return expect(r.label, false, `${r.detail} (an unknown read is red in CI)`);
  console.log(`unknown ${r.label}${r.detail ? `: ${r.detail}` : ""}`);
};

{
  const wf = WORKFLOW_TEXT;
  for (const r of [...mutationJobChecks(wf, existsSync(resolve(ROOT, ".tool-versions")) ? readFileSync(resolve(ROOT, ".tool-versions"), "utf8") : ""), ...needsChecks(wf)]) show(r);
  for (const r of knownDefectChecks(readOrNull(KNOWN_DEFECTS), ROOT)) show(r);
}

// 38: a draft runs the test files its pull request edits.
{
  const text = readOrNull(resolve(ROOT, ".github/workflows/lane-touched-tests.yml"));
  const jobs = parsedJobs(text);
  const job = jobOf(jobs, "touched");
  const bad = [];
  if (jobs === null) bad.push("the workflow is missing or outside the parser's subset");
  else if (job === undefined) bad.push("no job touched");
  else {
    const types = parseWorkflow(text).on?.pull_request?.types;
    const profile = steps(job).find((s) => s.uses === `${ACTIONS}touched-tests@${ACTION_PIN}`)?.with?.profile;
    const depths = steps(job)
      .filter((s) => typeof s.uses === "string" && s.uses.startsWith(CHECKOUT))
      .map((s) => String(s.with?.["fetch-depth"]));
    if (normIf(ifText(job)) !== "github.event.pull_request.draft") bad.push(`job if: ${JSON.stringify(ifText(job))}`);
    if (profile !== MUTATION_PROFILE) bad.push(`touched-tests profile: ${JSON.stringify(profile ?? null)}`);
    if (!Array.isArray(types) || !types.includes("synchronize")) bad.push(`pull_request types: ${JSON.stringify(types ?? null)}`);
    if (depths.length === 0 || depths.some((d) => d !== "0")) bad.push(`checkout fetch-depth: ${JSON.stringify(depths)}`);
  }
  expect("38 lane-touched-tests.yml runs the edited test files of a draft", bad.length === 0, bad.join("; "));
}

// Fixtures for 13 to 25. Each red edit must move the named assertion, and the good text must pass all of them.
const PIN_CHECKOUT = "3d3c42e5aac5ba805825da76410c181273ba90b1";
const PIN_SETUP = "949feb2413d6458794dcd2491c4babbbce0c15c1";
const MUT_HEAD = [
  "jobs:",
  `  ${MUTATION_JOB}:`,
  "    if: ${{ !github.event.pull_request.draft }}",
  "    runs-on: ubuntu-latest",
  "    steps:",
];
const MUT_CHECKOUT = [`      - uses: ${CHECKOUT}${PIN_CHECKOUT} # v7.0.1`, "        with:", "          fetch-depth: 0", "          persist-credentials: false"];
const MUT_SETUP = [`      - uses: ${SETUP_NODE}${PIN_SETUP} # v7.1.0`, "        with:", "          node-version-file: .tool-versions"];
const MUT_ACTION = [`      - uses: ${MUTATION_ACTION}@${ACTION_PIN} # main`, "        with:", `          profile: ${MUTATION_PROFILE}`];
const MUT_GOOD = [...MUT_HEAD, ...MUT_CHECKOUT, ...MUT_SETUP, ...MUT_ACTION].join("\n") + "\n";
const MUT_TOOLS = "node 26\npython 3.15\n";
const MUT_LATE = [...MUT_HEAD, ...MUT_CHECKOUT, ...MUT_ACTION, ...MUT_SETUP].join("\n") + "\n";
const MUT_RED = [
  ["the job is missing", mutate(MUT_GOOD, `  ${MUTATION_JOB}:`, "  not-the-report:"), "13"],
  ["it names a 40-hex sha", mutate(MUT_GOOD, `@${ACTION_PIN} # main`, `@${SHA_CALL} # main`), "14"],
  ["it names @main", mutate(MUT_GOOD, `@${ACTION_PIN} # main`, "@main # main"), "14"],
  ["its profile is another", mutate(MUT_GOOD, `profile: ${MUTATION_PROFILE}`, "profile: other"), "14"],
  ["its checkout is shallow", mutate(MUT_GOOD, "fetch-depth: 0", "fetch-depth: 1"), "15"],
  ["its checkout keeps credentials", mutate(MUT_GOOD, "persist-credentials: false", "persist-credentials: true"), "15"],
  ["its setup-node states its own version", mutate(MUT_GOOD, "node-version-file: .tool-versions", 'node-version: "22"'), "16"],
  ["setup-node runs after the action", MUT_LATE, "16"],
  [
    "its if: adds always()",
    mutate(MUT_GOOD, "if: ${{ !github.event.pull_request.draft }}", "if: ${{ always() && !github.event.pull_request.draft }}"),
    "17",
  ],
];
for (const [name, text, id] of MUT_RED) {
  const hit = mutationJobChecks(text, MUT_TOOLS).find((r) => r.id === id);
  expect(`fixture red: ${name} fails assertion ${id}`, hit !== undefined && !hit.ok, `assertion ${id}: ${JSON.stringify(hit?.ok ?? null)}`);
}
for (const r of mutationJobChecks(MUT_GOOD, MUT_TOOLS)) expect(`fixture good: ${r.label}`, r.ok, r.detail);
{
  const hit = mutationJobChecks(MUT_GOOD, "python 3.15\n").find((r) => r.id === "16");
  expect("fixture red: .tool-versions names no node version fails assertion 16", hit !== undefined && !hit.ok, `assertion 16: ${JSON.stringify(hit?.ok ?? null)}`);
}

const NEEDS_GOOD = [
  "jobs:",
  `  ${ROLLUP}:`,
  `    needs: [suite, ${MUTATION_JOB}]`,
  "    runs-on: ubuntu-latest",
  `  ${CI_DONE}:`,
  `    needs: [suite, ${MUTATION_JOB}, ${ROLLUP}]`,
  "    runs-on: ubuntu-latest",
].join("\n") + "\n";
const NEEDS_RED = [
  [
    "ci-done does not need the job",
    mutate(NEEDS_GOOD, `needs: [suite, ${MUTATION_JOB}, ${ROLLUP}]`, `needs: [suite, ${ROLLUP}]`),
    "19",
  ],
];
for (const [name, text, id] of NEEDS_RED) {
  const hit = needsChecks(text).find((r) => r.id === id);
  expect(`fixture red: ${name} fails assertion ${id}`, hit !== undefined && !hit.ok, `assertion ${id}: ${JSON.stringify(hit?.ok ?? null)}`);
}
for (const r of needsChecks(NEEDS_GOOD)) expect(`fixture good: ${r.label}`, r.ok, r.detail);

// HEAD names a commit every clone holds, so the fixture's history read works in a shallow clone too.
const HEAD_SHORT = spawnSync("git", ["rev-parse", "--short=7", "HEAD"], { cwd: ROOT, encoding: "utf8" }).stdout.trim();
const KD_ENTRY = {
  id: `${HEAD_SHORT}-fixture`,
  name: "fixture defect",
  file: "src/sync-rules.mjs",
  old: "x",
  new: "y",
  argv: ["node", "test/fail-line.test.mjs"],
  classify: KD_CLASSIFY,
};
const kdJson = (entries) => JSON.stringify(entries, null, 2);
// The history case names a hash that exists nowhere. The fixtures read history in any clone.
const KD_RED = [
  ["the list is empty", kdJson([]), "20"],
  ["the file is not JSON", "[", "20"],
  ["an entry has no classify", kdJson([{ ...KD_ENTRY, classify: undefined }]), "21"],
  ["an entry names another classifier", kdJson([{ ...KD_ENTRY, classify: "node_tap" }]), "22"],
  ["an id has no short hash", kdJson([{ ...KD_ENTRY, id: "nothex" }]), "23"],
  ["an id names no commit in history", kdJson([{ ...KD_ENTRY, id: "fffffffffff-fixture" }]), "23"],
  ["a file is not in the repo", kdJson([{ ...KD_ENTRY, file: "src/no-such-file.mjs" }]), "24"],
];
for (const [name, text, id] of KD_RED) {
  const hit = knownDefectChecks(text, ROOT, true).find((r) => r.id === id);
  expect(`fixture red: ${name} fails assertion ${id}`, hit !== undefined && !hit.ok, `assertion ${id}: ${JSON.stringify(hit ?? null)}`);
}
for (const r of knownDefectChecks(kdJson([KD_ENTRY]), ROOT, true)) show({ ...r, label: `fixture good: ${r.label}` });

// Fixtures for 25. The good text names the ref. Each red edit moves assertion 25 and no other.
const TF_GOOD = [
  "name: testflight",
  "jobs:",
  "  ship:",
  "    runs-on: xcode-27",
  "    steps:",
  "      - uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7.0.1",
  "        with:",
  "          persist-credentials: false",
  "          ref: ${{ github.ref }}",
  "      - run: echo ship",
].join("\n") + "\n";
const TF_RED = [
  ["the checkout names no ref", mutate(TF_GOOD, "          ref: ${{ github.ref }}\n", "")],
  ["the ref is the dispatch sha", mutate(TF_GOOD, "${{ github.ref }}", "${{ github.sha }}")],
  ["the ref is a bare github.ref", mutate(TF_GOOD, "${{ github.ref }}", "github.ref")],
  ["the job has no checkout step", mutate(TF_GOOD, "- uses: actions/checkout@", "- uses: actions/cache@")],
];
for (const [name, text] of TF_RED) {
  const hit = testflightRefCheck(text);
  expect(`fixture red: ${name} fails assertion 25`, !hit.ok, hit.detail);
}
{
  const good = testflightRefCheck(TF_GOOD);
  expect(`fixture good: ${good.label}`, good.ok, good.detail);
}

// The real file: testflight.yml on this branch. Red until the workflow checks out with the ref.
{
  const real = testflightRefCheck(readOrNull(TESTFLIGHT_WORKFLOW));
  expect(real.label, real.ok, real.detail);
}

// Assertions 26 to 33: the signing identity in testflight.yml's ship job. The job imports one stored Apple
// Development identity into a throwaway keychain before Fetch ios-ship, and deletes it after. Each check
// reads the workflow text. The scope (the file, the ship job, the import step) is checked before the subject.
const SIGN_IMPORT = "Import the signing identity";
const SIGN_FETCH = "Fetch ios-ship";
const SIGN_SHIP = "Ship";
const SIGN_COUNT = "Certificate count";
const SIGN_DELETE = "Delete the keys";
const SIGN_P12 = "ASC_DEV_CERT_P12";
const SIGN_PASS = "ASC_DEV_CERT_PASSWORD";
// A whole ${{ secrets.NAME }} value, the only form a secret takes in an env: map.
const SECRET_REF = /^\$\{\{\s*secrets\.([A-Za-z0-9_]+)\s*\}\}$/;

const parsedDoc = (text) => {
  if (text === null) return null;
  try {
    return parseWorkflow(text);
  } catch {
    return null;
  }
};
const runOf = (step) => (typeof step?.run === "string" ? step.run : "");
const isSecretRef = (v, name) => {
  const m = SECRET_REF.exec(String(v ?? "").trim());
  return m !== null && m[1] === name;
};
// A token that could be a base64 blob: 40 or more base64 characters, with upper and lower case, digits, and a
// character a hex digest lacks. A pin holds @ or :, and a sha256 digest is hex, so neither matches.
const looksLikeBlob = (tok) =>
  /^[A-Za-z0-9+/]{40,}={0,2}$/.test(tok) &&
  /[a-z]/.test(tok) &&
  /[A-Z]/.test(tok) &&
  /[0-9]/.test(tok) &&
  /[^0-9a-fA-F]/.test(tok);
// The 1-based line of the first blob-like token, or 0. The token itself is never printed.
function blobLine(text) {
  const lines = text.split("\n");
  for (let i = 0; i < lines.length; i++) {
    for (const tok of lines[i].split(/\s+/)) {
      if (looksLikeBlob(tok.replace(/^["']+|["']+$/g, ""))) return i + 1;
    }
  }
  return 0;
}
// The cause for the keychain claim, read from the import step's run lines. The keychain comes from
// create-keychain. Its path is RUNNER_TEMP itself, or a variable set from RUNNER_TEMP.
function keychainCause(lines) {
  const create = lines.find((l) => /\bcreate-keychain\b/.test(l));
  if (create === undefined) return "no create-keychain in run:";
  const word = create.trim().split(/\s+/).pop().replace(/"/g, "");
  if (word.includes("RUNNER_TEMP")) return "";
  const name = /^\$\{?([A-Za-z_][A-Za-z0-9_]*)\}?$/.exec(word)?.[1];
  const set =
    name === undefined ? undefined : lines.find((l) => new RegExp(`^${name}=["']?\\$\\{?RUNNER_TEMP`).test(l.trim()));
  return set === undefined ? `the keychain ${word} is not under RUNNER_TEMP` : "";
}

// Test temp files follow the run-folder standard (test-temp-standard): one run folder per run, named
// <pid>-<UUID>, under one temp root for this repo. The first request of a run sweeps the sibling run folders
// older than a day, and teardown removes this run's folder.
const TEMP_ROOT = join(tmpdir(), "mailaudit-test-temp");
const TEMP_MAX_AGE_MS = 24 * 60 * 60 * 1000;
const RUN_FOLDER_RE = /^[0-9]+-[0-9a-f]{32}$/;
// Removes each sibling run folder older than a day at `now`. `own` stays, and so does a name that is no run folder.
function sweepRunFolders(root, own, now) {
  let names = [];
  try {
    names = readdirSync(root);
  } catch {
    return;
  }
  for (const name of names) {
    const path = join(root, name);
    if (path === own || !RUN_FOLDER_RE.test(name)) continue;
    try {
      const st = statSync(path);
      if (st.isDirectory() && now - st.mtimeMs > TEMP_MAX_AGE_MS) rmSync(path, { recursive: true, force: true });
    } catch {
      // A folder that vanished or cannot be read is left for a later sweep.
    }
  }
}
let ownRunFolder = null;
function runFolder() {
  if (ownRunFolder === null) {
    mkdirSync(TEMP_ROOT, { recursive: true });
    ownRunFolder = join(TEMP_ROOT, `${process.pid}-${randomUUID().replaceAll("-", "")}`);
    mkdirSync(ownRunFolder);
    sweepRunFolders(TEMP_ROOT, ownRunFolder, Date.now());
    process.on("exit", () => rmSync(ownRunFolder, { recursive: true, force: true }));
  }
  return ownRunFolder;
}
// The sweep proof. The sweep takes `now` as an argument, so the case reads no clock. An old sibling goes, a
// newer one stays, a name that is no run folder stays, and the run's own folder stays even when it is old.
{
  const root = join(runFolder(), "sweep-proof");
  const own = join(root, `${process.pid}-${"0".repeat(32)}`);
  const old = join(root, `1-${"a".repeat(32)}`);
  const fresh = join(root, `2-${"b".repeat(32)}`);
  const other = join(root, "not-a-run-folder");
  for (const d of [own, old, fresh, other]) mkdirSync(d, { recursive: true });
  const now = Date.parse("2026-11-03T00:00:00Z");
  const longAgo = new Date(Date.parse("2026-11-01T00:00:00Z"));
  const hourAgo = new Date(now - 60 * 60 * 1000);
  for (const d of [own, old, other]) utimesSync(d, longAgo, longAgo);
  utimesSync(fresh, hourAgo, hourAgo);
  sweepRunFolders(root, own, now);
  expect("sweep: an old sibling run folder goes", !existsSync(old));
  expect("sweep: a sibling run folder under a day old stays", existsSync(fresh));
  expect("sweep: a folder whose name is no run folder stays", existsSync(other));
  expect("sweep: the run's own folder stays, though it is old", existsSync(own));
}

// Assertion 29 runs the import script, and 32 the import and count scripts, in a sandbox. A stub security tool answers their calls:
// find-identity prints the after count, and list-keychains prints the search list unless it sets one. The stub
// logs each call, one argument per line and a "#" line after it, so a case reads the search list the step set.
// The only values are fakes, so no real secret reaches a script.
const SECURITY_STUB = [
  "#!/bin/bash",
  `printf '%s\\n' "$@" "#" >> "$STUB_LOG"`,
  'case "$1" in',
  '  find-identity) cat "$STUB_AFTER" ;;',
  '  list-keychains) case " $* " in *" -s "*) ;; *) cat "$STUB_KEYCHAINS" ;; esac ;;',
  "esac",
  "exit 0",
].join("\n") + "\n";
// The search list the stub prints for a read: two keychains in the macOS format of list-keychains.
const KEYCHAIN_PATHS = ["/Users/runner/Library/Keychains/login.keychain-db", "/Library/Keychains/System.keychain"];
const keychainsText = (paths) => paths.map((p) => `    "${p}"\n`).join("");
let sandboxCount = 0;
// A fresh sandbox under this run's folder. Its env replaces the caller's, so no caller variable reaches a
// script; PATH is kept only to find bash, openssl and base64. `readPaths` is the search list a read prints.
function sandboxDir(readPaths = KEYCHAIN_PATHS) {
  const root = join(runFolder(), `sandbox-${sandboxCount++}`);
  const bin = join(root, "bin");
  const rt = join(root, "runner-temp");
  const home = join(root, "home");
  for (const d of [bin, rt, home]) mkdirSync(d, { recursive: true });
  writeFileSync(join(bin, "security"), SECURITY_STUB);
  chmodSync(join(bin, "security"), 0o755);
  const after = join(root, "after.txt");
  const keychains = join(root, "keychains.txt");
  writeFileSync(keychains, keychainsText(readPaths));
  const log = join(root, "security.log");
  const env = {
    PATH: `${bin}:${process.env.PATH ?? ""}`,
    HOME: home,
    RUNNER_TEMP: rt,
    GITHUB_ENV: join(root, "github-env"),
    GITHUB_PATH: join(root, "github-path"),
    GITHUB_OUTPUT: join(root, "github-output"),
    STUB_AFTER: after,
    STUB_KEYCHAINS: keychains,
    STUB_LOG: log,
  };
  return { root, rt, after, log, env };
}
// Runs one step's run text with bash -e, as a runner does, in the sandbox, with `extraEnv` on top. The runner
// expands each secret expression before bash reads the text, so the sandbox does the same with the fake values.
function runStep(dir, name, run, values, extraEnv) {
  const file = join(dir.root, `${name}.sh`);
  const text = run.replace(/\$\{\{\s*secrets\.([A-Za-z0-9_]+)\s*\}\}/g, (_, n) => values[n] ?? "");
  writeFileSync(file, text.endsWith("\n") ? text : `${text}\n`);
  return spawnSync("bash", ["-e", file], { cwd: dir.root, env: { ...dir.env, ...extraEnv }, encoding: "utf8" });
}
// The env a step gets: each env: entry that is a whole secret reference gets that secret's value, and a literal
// entry is passed as written, as the runner does, so a literal password reaches the step.
function secretEnv(step, values) {
  const out = {};
  for (const [key, v] of Object.entries(isMap(step?.env) ? step.env : {})) {
    const m = SECRET_REF.exec(String(v).trim());
    out[key] = m !== null ? (values[m[1]] ?? "") : String(v).trim();
  }
  return out;
}
// The message for a count that cannot be read. A case with `msg` must exit 1 with it, not only exit 1.
const COUNT_UNREAD = "could not read the identity counts";
// The last line find-identity prints, as the count step reads it. An empty count is no line at all.
const countLine = (n) => (n === "" ? "" : `     ${n} valid identities found\n`);
// The fake secrets the sandbox runs with. The .p12 is base64 of "fake-p12"; no real identity reaches a script.
const FAKE_P12 = "ZmFrZS1wMTI=";
const FAKE_PASS = "fixture-password";
// `pass` defaults to the fake password. Both secrets empty is the optional case, so a case passes "" for both.
const fakeValues = (p12, pass = FAKE_PASS) => ({ [SIGN_P12]: p12, [SIGN_PASS]: pass });
// The cases: an identity imported with the count rising, with the count level, and no identity imported
// (both secrets empty: the count step must not fail on a run that imported nothing). The last two name an
// empty count beside a numeric one: the count step must say it could not read the counts.
const SIGN_CASES = [
  { what: "an identity was imported and the count rose from 1 to 2", p12: FAKE_P12, before: 1, after: 2, fails: true },
  { what: "an identity was imported and the count stayed at 1", p12: FAKE_P12, before: 1, after: 1, fails: false },
  { what: "no identity was imported and the count rose from 1 to 2", p12: "", pass: "", before: 1, after: 2, fails: false },
  {
    what: "an identity was imported and the count before was empty",
    p12: FAKE_P12,
    before: "",
    after: 2,
    fails: true,
    msg: COUNT_UNREAD,
  },
  {
    what: "an identity was imported and the count after was empty",
    p12: FAKE_P12,
    before: 1,
    after: "",
    fails: true,
    msg: COUNT_UNREAD,
  },
];
// The cause for one case, or "" when the count step does what the case expects.
function countCaseCause(imp, count, c) {
  const dir = sandboxDir();
  const values = fakeValues(c.p12, c.pass);
  writeFileSync(dir.after, countLine(c.after));
  const imported = runStep(dir, "import", runOf(imp), values, secretEnv(imp, values));
  if (imported.status !== 0) {
    return `the import step exits ${imported.status} in the sandbox (${c.what}): ${String(imported.stderr).split("\n")[0]}`;
  }
  writeFileSync(join(dir.rt, "ids-before"), countLine(c.before));
  const counted = runStep(dir, "count", runOf(count), values, {});
  if (c.msg !== undefined) {
    const err = String(counted.stderr);
    if (counted.status === 1 && err.includes(c.msg)) return "";
    const said = err.trim().split("\n").pop();
    return `the count step exits ${counted.status} with "${said}" when ${c.what}; expected exit 1 with "${c.msg}"`;
  }
  const failed = counted.status !== 0;
  if (failed === c.fails) return "";
  return `the count step ${failed ? "fails" : "passes"} when ${c.what}; expected it to ${c.fails ? "fail" : "pass"}`;
}
function sandboxCause(imp, count) {
  for (const c of SIGN_CASES) {
    const cause = countCaseCause(imp, count, c);
    if (cause) return cause;
  }
  return "";
}
// Assertion 34: the empty-P12 states of the import step. A value that is only whitespace is blank, so a P12 of
// spaces, tabs or newlines counts as empty, as does an empty one. A password set with a blank P12 must fail and
// name the P12, since a skip there lets Xcode create a certificate. Both blank is the optional case: a notice,
// exit 0. A whitespace-only password is unset, so it does not trip that failure. A P12 with content imports.
// `expect` is "fails", "notice" or "runs". The blank values are fakes; no real secret reaches a script.
const BLANK_P12 = ["   ", "\n", "\t\n "];
const blankOf = (v) => `${SIGN_P12} is blank (${JSON.stringify(v)})`;
const EMPTY_P12_CASES = [
  { what: `${SIGN_PASS} is set and ${SIGN_P12} is empty`, p12: "", pass: FAKE_PASS, expect: "fails" },
  ...BLANK_P12.map((p12) => ({ what: `${SIGN_PASS} is set and ${blankOf(p12)}`, p12, pass: FAKE_PASS, expect: "fails" })),
  { what: "both secrets are empty", p12: "", pass: "", expect: "notice" },
  { what: `${blankOf("   ")} and ${SIGN_PASS} is empty`, p12: "   ", pass: "", expect: "notice" },
  { what: `${SIGN_P12} is empty and ${SIGN_PASS} is blank ("   ")`, p12: "", pass: "   ", expect: "notice" },
  { what: `${blankOf("\t\n ")} and ${SIGN_PASS} is blank (${JSON.stringify("\n")})`, p12: "\t\n ", pass: "\n", expect: "notice" },
  { what: `${SIGN_P12} and ${SIGN_PASS} are set`, p12: FAKE_P12, pass: FAKE_PASS, expect: "runs" },
];
// The cause for one empty-secret state, or "" when the import step does what the case expects. The output is
// stdout and stderr together, so the message may go to either.
function emptySecretCase(imp, c) {
  const dir = sandboxDir();
  const values = fakeValues(c.p12, c.pass);
  const r = runStep(dir, "import", runOf(imp), values, secretEnv(imp, values));
  const out = `${r.stdout}${r.stderr}`;
  if (c.expect === "fails") {
    if (r.status === 0) return `the import step exits 0 when ${c.what}; expected it to exit non-zero`;
    if (!out.includes(SIGN_P12)) return `the import step exits ${r.status} when ${c.what} without naming ${SIGN_P12}`;
    return "";
  }
  if (c.expect === "notice") {
    if (r.status !== 0) return `the import step exits ${r.status} when ${c.what}; expected it to exit 0`;
    if (!out.includes(`::notice::secret ${SIGN_P12} is empty`)) return `the import step prints no notice when ${c.what}`;
    return "";
  }
  if (r.status !== 0) return `the import step exits ${r.status} when ${c.what}; expected it to exit 0`;
  if (out.includes("::error::") || out.includes(`${SIGN_P12} is empty`)) {
    return `the import step reports a blank secret when ${c.what}; a set P12 must import`;
  }
  return "";
}
function emptySecretCause(imp) {
  for (const c of EMPTY_P12_CASES) {
    const cause = emptySecretCase(imp, c);
    if (cause) return cause;
  }
  return "";
}

// The security calls a sandbox run logged: each call's arguments, one per line, then a "#" line.
function securityCalls(log) {
  const calls = [];
  let call = [];
  const text = existsSync(log) ? readFileSync(log, "utf8") : "";
  for (const line of text.split("\n").slice(0, -1)) {
    if (line === "#") {
      calls.push(call);
      call = [];
    } else call.push(line);
  }
  return calls;
}
// The cause for one read state, or "" when the search list the import step sets is the new keychain first and
// then each entry the read gave, in the read's order.
function searchListCase(imp, readPaths) {
  const dir = sandboxDir(readPaths);
  const values = fakeValues(FAKE_P12);
  const imported = runStep(dir, "import", runOf(imp), values, secretEnv(imp, values));
  if (imported.status !== 0) {
    return `the import step exits ${imported.status} in the sandbox: ${String(imported.stderr).split("\n")[0]}`;
  }
  const calls = securityCalls(dir.log);
  const kc = calls.filter((c) => c[0] === "create-keychain").at(-1)?.at(-1);
  const set = calls.filter((c) => c[0] === "list-keychains" && c.includes("-s")).at(-1);
  if (kc === undefined) return "the import step creates no keychain in the sandbox";
  if (set === undefined) return "the import step sets no search list in the sandbox";
  const words = set.slice(set.indexOf("-s") + 1);
  if (words[0] !== kc) return `the set does not put the new keychain first: it sets ${JSON.stringify(words)}`;
  const want = [kc, ...readPaths];
  if (JSON.stringify(words) === JSON.stringify(want)) return "";
  return `the set does not carry the list the read gave: it sets ${JSON.stringify(words)}, expected ${JSON.stringify(want)}`;
}
// Assertion 29's sandbox run, once with a read of two keychains and once with a read of none. An empty read is
// the state where a loop that adds an empty entry shows.
function searchListCause(imp) {
  for (const readPaths of [KEYCHAIN_PATHS, []]) {
    const cause = searchListCase(imp, readPaths);
    if (cause) return cause;
  }
  return "";
}

// The checks for 26 to 33 on one workflow text. A failing check's detail is its one cause; a passing check's
// detail is what it read.
function signingIdentityChecks(text) {
  const out = [];
  const add = (id, what, cause, detail = "") =>
    out.push({ id, label: `${id} ${what}`, ok: cause === "", detail: cause || detail });
  const doc = parsedDoc(text);
  const jobs = doc !== null && isMap(doc.jobs) ? doc.jobs : {};
  const ship = jobOf(jobs, TF_SHIP);
  const st = ship === undefined ? [] : steps(ship);
  const named = (name) => st.filter((s) => s.name === name);
  const imports = named(SIGN_IMPORT);
  const imp = imports[0];
  const fetch = named(SIGN_FETCH)[0];
  const shipStep = named(SIGN_SHIP)[0];
  const count = named(SIGN_COUNT)[0];
  const del = named(SIGN_DELETE)[0];
  const fileScope =
    doc === null
      ? `cannot read or parse ${TESTFLIGHT_WORKFLOW}`
      : ship === undefined
        ? `no ${TF_SHIP} job`
        : "";
  const scope =
    fileScope || (imports.length === 0 ? `no step named "${SIGN_IMPORT}" in the ${TF_SHIP} job` : "");
  const impRun = runOf(imp);
  const runLines = impRun.split("\n");
  const refs = (name) => JSON.stringify(doc).split(`secrets.${name}`).length - 1;
  const at = (s) => st.indexOf(s);

  add(
    "26",
    `one step named "${SIGN_IMPORT}" runs before ${SIGN_FETCH} and before ${SIGN_SHIP}`,
    fileScope ||
      (imports.length === 0 ? `no step named "${SIGN_IMPORT}" in the ${TF_SHIP} job` : "") ||
      (imports.length > 1 ? `${imports.length} steps named "${SIGN_IMPORT}"; expected 1` : "") ||
      (fetch === undefined ? `no step named "${SIGN_FETCH}"` : "") ||
      (shipStep === undefined ? `no step named "${SIGN_SHIP}"` : "") ||
      (at(imp) > at(fetch) ? `it runs after ${SIGN_FETCH}` : "") ||
      (at(imp) > at(shipStep) ? `it runs after ${SIGN_SHIP}` : ""),
    `import step at ${at(imp)}, ${SIGN_FETCH} at ${at(fetch)}, ${SIGN_SHIP} at ${at(shipStep)}`
  );

  const envValues = Object.values(isMap(imp?.env) ? imp.env : {});
  add(
    "27",
    `${SIGN_P12} and ${SIGN_PASS} are read only through the import step's env:, never in run:`,
    scope ||
      (!envValues.some((v) => isSecretRef(v, SIGN_P12)) ? `env: maps no value to secrets.${SIGN_P12}` : "") ||
      (!envValues.some((v) => isSecretRef(v, SIGN_PASS)) ? `env: maps no value to secrets.${SIGN_PASS}` : "") ||
      (/secrets/.test(impRun) ? "run: names a secret; secrets reach the step through env: only" : "") ||
      (refs(SIGN_P12) !== 1 ? `secrets.${SIGN_P12} is named ${refs(SIGN_P12)} times; expected 1` : "") ||
      (refs(SIGN_PASS) !== 1 ? `secrets.${SIGN_PASS} is named ${refs(SIGN_PASS)} times; expected 1` : ""),
    "env maps both secrets; run: names neither"
  );

  add(
    "28",
    "the import makes its keychain under RUNNER_TEMP and runs set-key-partition-list",
    scope ||
      keychainCause(runLines) ||
      (runLines.some((l) => /\bset-key-partition-list\b/.test(l)) ? "" : "no set-key-partition-list in run:"),
    "keychain under RUNNER_TEMP; partition list set"
  );

  const isSetList = (l) => /\blist-keychains\b/.test(l) && /(^|\s)-s(\s|$)/.test(l);
  const readAt = runLines.findIndex((l) => /\blist-keychains\b/.test(l) && !isSetList(l));
  const setAt = runLines.findIndex(isSetList);
  // The words after -s, less the new keychain: the list the set carries besides the keychain it adds. A word
  // is compared without its quotes, and ${kc} reads as $kc.
  const plainWord = (w) => w.replace(/["']/g, "").replace(/^\$\{(\w+)\}$/, "$$$1");
  const newKc = plainWord((runLines.find((l) => /\bcreate-keychain\b/.test(l)) ?? "").trim().split(/\s+/).pop() ?? "");
  const setWords = setAt < 0 ? [] : runLines[setAt].trim().split(/\s+/);
  const listWords = setWords
    .slice(setWords.indexOf("-s") + 1)
    .map(plainWord)
    .filter((w) => w !== "" && w !== newKc);
  // The variable the read's output lands in. A line between the read and the set must expand it.
  const readVar = /^\s*([A-Za-z_]\w*)=\$\(\s*security\s+list-keychains\s+-d\s+user\s*\)/.exec(runLines[readAt] ?? "")?.[1];
  const readUsed =
    readVar !== undefined &&
    setAt > readAt &&
    runLines.slice(readAt + 1, setAt).some((l) => new RegExp(`\\$\\{?${readVar}(?!\\w)`).test(l));
  add(
    "29",
    "the import reads the search list before it sets one, and sets the list it read",
    scope ||
      (readAt < 0 ? "the search list is never read: no list-keychains without -s" : "") ||
      (setAt < 0 ? "the search list is never set: no list-keychains -s" : "") ||
      (readAt > setAt ? "the search list is set before it is read" : "") ||
      (listWords.length === 0 ? "the search list is set to the new keychain alone, not the list read" : "") ||
      (!readUsed ? "the list read never reaches the set" : "") ||
      searchListCause(imp),
    `read at line ${readAt + 1}, set at line ${setAt + 1}`
  );

  const importAt = runLines.findIndex((l) => /\bsecurity\s+import\b/.test(l));
  const p12Arg =
    importAt < 0 ? "" : (/\bsecurity\s+import\s+(\S+)/.exec(runLines[importAt])?.[1] ?? "").replace(/"/g, "");
  const p12Removed =
    p12Arg !== "" && runLines.some((l, i) => i > importAt && /(^|[\s;&|])rm\s/.test(l) && l.includes(p12Arg));
  add(
    "30",
    "the import removes the .p12 after the security import",
    scope ||
      (importAt < 0 ? "no security import in run:" : "") ||
      (p12Arg === "" ? "the security import names no .p12 file" : "") ||
      (!p12Removed ? `the .p12 ${p12Arg} is not removed after the security import` : ""),
    `${p12Arg} removed after the import`
  );

  const delLines = runOf(del).split("\n");
  add(
    "31",
    `"${SIGN_DELETE}" runs if: always(), removes dev.p12 and deletes the signing keychain`,
    fileScope ||
      (del === undefined ? `no step named "${SIGN_DELETE}"` : "") ||
      (normIf(String(del.if ?? "")) !== "always()" ? `if: ${JSON.stringify(del.if ?? null)}; expected always()` : "") ||
      (!delLines.some((l) => /(^|[\s;&|])rm\s/.test(l) && l.includes("dev.p12")) ? "it does not remove dev.p12" : "") ||
      (!delLines.some((l) => /\bdelete-keychain\b/.test(l)) ? "it does not delete the signing keychain" : ""),
    "always(); removes dev.p12; deletes the keychain"
  );

  add(
    "32",
    `"${SIGN_COUNT}" fails when the count after ${SIGN_SHIP} exceeds the count before, with an identity imported`,
    scope ||
      (count === undefined ? `no step named "${SIGN_COUNT}"` : "") ||
      (shipStep === undefined ? `no step named "${SIGN_SHIP}"` : "") ||
      (at(count) < at(shipStep) ? `${SIGN_COUNT} runs before ${SIGN_SHIP}` : "") ||
      sandboxCause(imp, count),
    "sandbox: the count step passes when the count does not rise, and when no identity was imported"
  );

  const unnamed = [SIGN_P12, SIGN_PASS].find((n) => refs(n) < 1);
  const blob = blobLine(text);
  add(
    "33",
    "the workflow names both secrets and holds no secret value: no base64 blob, no literal password",
    fileScope ||
      (unnamed !== undefined ? `the workflow names no secrets.${unnamed}` : "") ||
      (blob > 0 ? `line ${blob} holds a base64-like token of 40 or more characters` : "") ||
      (runLines.some((l) => /(^|\s)-[pP]\s+["']?[^$\s"']/.test(l))
        ? "the import passes a literal password to -p or -P"
        : ""),
    "both secrets named; no base64-like token; no literal password"
  );

  add(
    "34",
    `the import step exits non-zero and names ${SIGN_P12} when ${SIGN_PASS} is set and ${SIGN_P12} is empty; with both empty it notices and exits 0`,
    scope || emptySecretCause(imp),
    "sandbox: a password with an empty P12 fails and names the P12; both empty notices and exits 0"
  );
  return out;
}

// The fixture workflow for 26 to 33: the ship job with its signing steps, laid out as the reference design
// lays them out. Each step is a block of lines, so a red edit moves whole steps. The good text passes all eight.
const SIGN_HEAD = [
  "name: testflight",
  "on:",
  "  workflow_dispatch:",
  "jobs:",
  "  ship:",
  "    runs-on: xcode-27",
  "    steps:",
  "      - uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7.0.1",
  "        with:",
  "          ref: ${{ github.ref }}",
  "          persist-credentials: false",
];
// The blank tests. Bash drops every whitespace character, so a value of spaces, tabs or newlines is blank. A
// guard that tests `-z` on the raw value misses a whitespace-only P12 (assertion 34).
const P12_BLANK_IF = '          if [ -z "${ASC_DEV_CERT_P12//[[:space:]]/}" ]; then';
const PASS_SET_IF = '            if [ -n "${ASC_DEV_CERT_PASSWORD//[[:space:]]/}" ]; then';
// The guard inside the blank-P12 branch: a password with no P12 fails and names the P12 (assertion 34).
const P12_GUARD = [
  PASS_SET_IF,
  '              echo "::error::secret ASC_DEV_CERT_P12 is empty but ASC_DEV_CERT_PASSWORD is set: set both or neither"',
  "              exit 1",
  "            fi",
];
const SIGN_IMPORT_STEP = [
  "      - name: Import the signing identity",
  "        env:",
  "          ASC_DEV_CERT_P12: ${{ secrets.ASC_DEV_CERT_P12 }}",
  "          ASC_DEV_CERT_PASSWORD: ${{ secrets.ASC_DEV_CERT_PASSWORD }}",
  "        run: |",
  P12_BLANK_IF,
  ...P12_GUARD,
  '            echo "::notice::secret ASC_DEV_CERT_P12 is empty: this run lets Xcode create a certificate"',
  "            exit 0",
  "          fi",
  "          umask 077",
  '          kc="$RUNNER_TEMP/signing.keychain-db"; p12="$RUNNER_TEMP/dev.p12"',
  '          kcpw=$(openssl rand -hex 24); echo "::add-mask::$kcpw"',
  '          security create-keychain -p "$kcpw" "$kc"',
  '          security set-keychain-settings -lut 21600 "$kc"',
  '          security unlock-keychain -p "$kcpw" "$kc"',
  "          printf '%s' \"$ASC_DEV_CERT_P12\" | base64 --decode > \"$p12\"",
  '          security import "$p12" -k "$kc" -f pkcs12 -P "$ASC_DEV_CERT_PASSWORD" -T /usr/bin/codesign -T /usr/bin/security',
  '          rm -f "$p12"',
  '          security set-key-partition-list -S apple-tool:,apple: -s -k "$kcpw" "$kc" > /dev/null',
  '          current=$(security list-keychains -d user) || exit 1',
  '          set -- "$kc"',
  "          while IFS= read -r l; do",
  '            l=${l#*\\"}; l=${l%\\"*}',
  '            [ -z "$l" ] || set -- "$@" "$l"',
  '          done <<< "$current"',
  '          security list-keychains -d user -s "$@"',
  '          touch "$RUNNER_TEMP/imported-identity"',
];
const SIGN_FETCH_STEP = [
  "      - name: Fetch ios-ship",
  "        run: |",
  '          security find-identity -v -p codesigning | tail -n1 > "$RUNNER_TEMP/ids-before"',
];
const SIGN_BLOB = "MIIKqQIBAzCCCm8GCSqGSIb3DQEHAaCCCmAEggpcMIIKWDCCCo8GCSqGSIb3DQEHBqCCCoAwggp8AgEAMIIKdQYJKoZIhvcNAQcBMF4GCSqG";
const SIGN_SHIP_STEP = [
  "      - name: Ship",
  "        env:",
  "          TEAM_ID: ${{ vars.TEAM_ID }}",
  "        run: |",
  '          echo "ship"',
];
const SIGN_CMP =
  '            [ "$na" -le "$nb" ] || { echo "xcodebuild created a certificate despite the imported identity ($nb before, $na after)" >&2; exit 1; }';
const SIGN_COUNT_STEP = [
  "      - name: Certificate count",
  "        if: ${{ !cancelled() }}",
  "        run: |",
  '          before=$(cat "$RUNNER_TEMP/ids-before" 2>/dev/null || echo unknown); after=$(security find-identity -v -p codesigning | tail -n1)',
  '          echo "codesigning identities before: $before; after: $after"',
  '          if [ -f "$RUNNER_TEMP/imported-identity" ]; then',
  '            read -r nb _ <<< "$before"; read -r na _ <<< "$after"',
  '            case "$nb,$na" in *[!0-9,]*|,*|*,) echo "could not read the identity counts" >&2; exit 1 ;; esac',
  SIGN_CMP,
  "          fi",
];
const SIGN_DELETE_STEP = [
  "      - name: Delete the keys",
  "        if: ${{ always() }}",
  "        run: |",
  '          rm -f "$RUNNER_TEMP"/asc/AuthKey_*.p8 "$RUNNER_TEMP/gitauth" "$RUNNER_TEMP/dev.p12"',
  '          if [ -f "$RUNNER_TEMP/signing.keychain-db" ]; then security delete-keychain "$RUNNER_TEMP/signing.keychain-db"; fi',
];
const signText = (...blocks) => blocks.map((b) => b.join("\n") + "\n").join("");
const SIGN_GOOD = signText(
  SIGN_HEAD,
  SIGN_IMPORT_STEP,
  SIGN_FETCH_STEP,
  SIGN_SHIP_STEP,
  SIGN_COUNT_STEP,
  SIGN_DELETE_STEP
);
// The loop line that keeps each read entry. The bad rows below replace it.
const LOOP_KEEP = '            [ -z "$l" ] || set -- "$@" "$l"\n';
// Each row: a name, the text, the assertions that must fail (in order), and the cause that the first one's detail names.
const SIGN_RED = [
  [
    "the import step runs after Fetch ios-ship",
    signText(SIGN_HEAD, SIGN_FETCH_STEP, SIGN_IMPORT_STEP, SIGN_SHIP_STEP, SIGN_COUNT_STEP, SIGN_DELETE_STEP),
    ["26"],
    "runs after",
  ],
  [
    "the import step runs after Ship",
    signText(SIGN_HEAD, SIGN_FETCH_STEP, SIGN_SHIP_STEP, SIGN_IMPORT_STEP, SIGN_COUNT_STEP, SIGN_DELETE_STEP),
    ["26"],
    "runs after",
  ],
  [
    "the import step is written twice",
    signText(SIGN_HEAD, SIGN_IMPORT_STEP, SIGN_IMPORT_STEP, SIGN_FETCH_STEP, SIGN_SHIP_STEP, SIGN_COUNT_STEP, SIGN_DELETE_STEP),
    ["26", "27"],
    "steps named",
  ],
  [
    "the import step is renamed",
    mutate(SIGN_GOOD, "      - name: Import the signing identity\n", "      - name: Import the identity\n"),
    ["26", "27", "28", "29", "30", "32", "34"],
    `no step named "${SIGN_IMPORT}"`,
  ],
  [
    "the password env is a literal",
    mutate(
      SIGN_GOOD,
      "          ASC_DEV_CERT_PASSWORD: ${{ secrets.ASC_DEV_CERT_PASSWORD }}\n",
      "          ASC_DEV_CERT_PASSWORD: fixture-literal\n"
    ),
    // A literal password is set in every sandbox state, so the no-identity runs of 32 and the both-empty run of 34 fail with it.
    ["27", "32", "33", "34"],
    "maps no value to secrets.ASC_DEV_CERT_PASSWORD",
  ],
  [
    "the run names a secret",
    mutate(SIGN_GOOD, "        run: |\n          if [ -z", "        run: |\n          # ${{ secrets.ASC_DEV_CERT_P12 }}\n          if [ -z"),
    ["27"],
    "run: names a secret",
  ],
  [
    "the keychain is not under RUNNER_TEMP",
    mutate(SIGN_GOOD, 'kc="$RUNNER_TEMP/signing.keychain-db"', 'kc="/tmp/signing.keychain-db"'),
    ["28"],
    "is not under RUNNER_TEMP",
  ],
  [
    "set-key-partition-list is not run",
    mutate(
      SIGN_GOOD,
      '          security set-key-partition-list -S apple-tool:,apple: -s -k "$kcpw" "$kc" > /dev/null\n',
      ""
    ),
    ["28"],
    "no set-key-partition-list",
  ],
  [
    "the search list is never read",
    mutate(SIGN_GOOD, "          current=$(security list-keychains -d user) || exit 1\n", '          current=""\n'),
    ["29"],
    "is never read",
  ],
  [
    "the search list is set before it is read",
    mutate(
      SIGN_GOOD,
      "          current=$(security list-keychains -d user) || exit 1\n",
      '          security list-keychains -d user -s "$kc"\n          current=$(security list-keychains -d user) || exit 1\n'
    ),
    ["29"],
    "set before it is read",
  ],
  [
    "the search list is set to the new keychain alone",
    mutate(
      SIGN_GOOD,
      '          security list-keychains -d user -s "$@"\n',
      '          security list-keychains -d user -s "$kc"\n'
    ),
    ["29"],
    "the new keychain alone",
  ],
  [
    "the list read never reaches the set",
    mutate(SIGN_GOOD, '          done <<< "$current"\n', '          done <<< ""\n'),
    ["29"],
    "never reaches the set",
  ],
  [
    "the loop drops every read entry",
    mutate(SIGN_GOOD, LOOP_KEEP, '            [ -z "$l" ] || :\n'),
    ["29"],
    "does not carry the list the read gave",
  ],
  [
    "the loop keeps only the last read entry",
    mutate(SIGN_GOOD, LOOP_KEEP, '            [ -z "$l" ] || set -- "$kc" "$l"\n'),
    ["29"],
    "does not carry the list the read gave",
  ],
  [
    "the loop adds an empty entry when the read gives none",
    mutate(SIGN_GOOD, LOOP_KEEP, '            set -- "$@" "$l"\n'),
    ["29"],
    "does not carry the list the read gave",
  ],
  [
    "the count step's guard lets an empty count through",
    mutate(
      SIGN_GOOD,
      'case "$nb,$na" in *[!0-9,]*|,*|*,) echo "could not read',
      "case $nb$na in *[!0-9]*|'') echo \"could not read"
    ),
    ["32"],
    'with "xcodebuild created a certificate',
  ],
  [
    "the .p12 is not removed",
    mutate(SIGN_GOOD, '          rm -f "$p12"\n', ""),
    ["30"],
    "is not removed after",
  ],
  [
    "the .p12 is removed before the import",
    mutate(
      mutate(SIGN_GOOD, '          rm -f "$p12"\n', ""),
      '          security import "$p12"',
      '          rm -f "$p12"\n          security import "$p12"'
    ),
    ["30"],
    "is not removed after",
  ],
  [
    "Delete the keys is not always()",
    mutate(SIGN_GOOD, "        if: ${{ always() }}\n", "        if: ${{ success() }}\n"),
    ["31"],
    "expected always()",
  ],
  [
    "Delete the keys leaves dev.p12",
    mutate(SIGN_GOOD, '"$RUNNER_TEMP/gitauth" "$RUNNER_TEMP/dev.p12"', '"$RUNNER_TEMP/gitauth"'),
    ["31"],
    "does not remove dev.p12",
  ],
  [
    "Delete the keys leaves the keychain",
    mutate(
      SIGN_GOOD,
      '          if [ -f "$RUNNER_TEMP/signing.keychain-db" ]; then security delete-keychain "$RUNNER_TEMP/signing.keychain-db"; fi\n',
      ""
    ),
    ["31"],
    "does not delete the signing keychain",
  ],
  [
    "the count step never fails",
    mutate(SIGN_GOOD, SIGN_CMP + "\n", ""),
    ["32"],
    "expected it to fail",
  ],
  [
    "the count step fails with no identity imported",
    mutate(SIGN_GOOD, 'if [ -f "$RUNNER_TEMP/imported-identity" ]; then', "if true; then"),
    ["32"],
    "expected it to pass",
  ],
  [
    "the workflow holds a base64 blob",
    mutate(SIGN_GOOD, '          echo "ship"\n', `          echo "ship"\n          echo ${SIGN_BLOB}\n`),
    ["33"],
    "base64-like token",
  ],
  [
    "the import passes a literal password",
    mutate(SIGN_GOOD, '-P "$ASC_DEV_CERT_PASSWORD"', "-P hunter2"),
    ["33"],
    "passes a literal password",
  ],
  [
    "the import skips quietly when only the password is set",
    mutate(SIGN_GOOD, P12_GUARD.join("\n") + "\n", ""),
    ["34"],
    "exits 0 when",
  ],
  [
    "the password-only failure does not name the P12",
    mutate(
      SIGN_GOOD,
      "secret ASC_DEV_CERT_P12 is empty but ASC_DEV_CERT_PASSWORD is set",
      "the signing secret is empty but ASC_DEV_CERT_PASSWORD is set"
    ),
    ["34"],
    "without naming ASC_DEV_CERT_P12",
  ],
  [
    "the P12 guard tests -z without trimming",
    mutate(SIGN_GOOD, P12_BLANK_IF, '          if [ -z "$ASC_DEV_CERT_P12" ]; then'),
    ["34"],
    `${SIGN_P12} is blank`,
  ],
  [
    "the P12 guard trims spaces but not newlines or tabs",
    mutate(SIGN_GOOD, P12_BLANK_IF, '          if [ -z "${ASC_DEV_CERT_P12// /}" ]; then'),
    ["34"],
    `${SIGN_P12} is blank`,
  ],
  [
    "the password guard tests -n without trimming",
    mutate(SIGN_GOOD, PASS_SET_IF, '            if [ -n "$ASC_DEV_CERT_PASSWORD" ]; then'),
    ["34"],
    `${SIGN_PASS} is blank`,
  ],
];

for (const r of signingIdentityChecks(SIGN_GOOD)) expect(`fixture good: ${r.label}`, r.ok, r.detail);
for (const [name, text, ids, cause] of SIGN_RED) {
  const results = signingIdentityChecks(text);
  const failed = results.filter((r) => !r.ok).map((r) => r.id);
  expect(
    `fixture red: ${name} fails assertion ${ids.join(" and ")}`,
    JSON.stringify(failed) === JSON.stringify(ids),
    `failed assertions: ${JSON.stringify(failed)}`
  );
  const first = results.find((r) => r.id === ids[0]);
  expect(
    `fixture red: ${name} fails assertion ${ids[0]} for its cause`,
    first !== undefined && !first.ok && first.detail.includes(cause),
    `assertion ${ids[0]}: ${first?.detail ?? "missing"}`
  );
}

// The real file: testflight.yml on this branch. Assertion 34 is red until the import step treats a P12 blank after
// trimming as empty, and a password blank after trimming as unset; the other assertions read the step as it stands.
for (const r of signingIdentityChecks(readOrNull(TESTFLIGHT_WORKFLOW))) expect(r.label, r.ok, r.detail);

// Fixtures for s1 to s5. The good texts pass all five; each red edit moves the named assertion, and the
// ones marked loose move another with it, because the edit breaks two things at once.
const shStep = (cmd, n) => [`      - run: ${cmd}`, `        if: matrix.shard == ${n}`];
const shText = (cmd, n) => shStep(cmd, n).join("\n") + "\n";
const shardOfCmd = (cmd) => (SUITE_WORK.indexOf(cmd) % 3) + 1;
const SH_HEAD = [
  "jobs:",
  `  ${SUITE_JOB}:`,
  "    runs-on: ubuntu-latest",
  "    strategy:",
  "      fail-fast: false",
  "      matrix:",
  "        shard: [1, 2, 3]",
  "    steps:",
];
const SH_SETUP = [
  `      - uses: ${CHECKOUT}${PIN_CHECKOUT} # v7.0.1`,
  "        with:",
  "          fetch-depth: 0",
  `      - uses: ${SETUP_NODE}${PIN_SETUP} # v7.1.0`,
  "        with:",
  '          node-version: "22"',
  "      - run: npm ci",
];
const SH_WORK = SUITE_WORK.flatMap((c) => shStep(c, shardOfCmd(c)));
// The app suite as three part steps, the selector written both ways it can be given.
const SH_PART2 = ["      - name: app part 2", "        if: matrix.shard == 2", "        env:", "          MAILDAY_TEST_PART: 2", "        run: npm test"];
const SH_PARTS = [...shStep("MAILDAY_TEST_PART=1 npm test", 1), ...SH_PART2, ...shStep("MAILDAY_TEST_PART=3 npm test", 3)];
// The app suite as one step that runs every part, with the if: in its ${{ }} form.
const SH_ONE_APP = ["      - run: npm test", "        if: ${{ matrix.shard == 1 }}"];
const shFile = (...bodies) => [...SH_HEAD, ...SH_SETUP, ...bodies.flat()].join("\n") + "\n";
const SH_GOOD = shFile(SH_WORK, SH_PARTS);
const SH_GOOD_ONE = shFile(SH_WORK, SH_ONE_APP);
const SH_PKG = JSON.stringify({ scripts: { test: "node test/app.test.mjs && node test/photoget.test.mjs", "test:rules": "node test/rules.test.mjs" } });
const C0 = SUITE_WORK[0];
const SH_RED = [
  { name: "the job has no matrix", id: "s1", only: false, wf: mutate(SH_GOOD, "    strategy:\n      fail-fast: false\n      matrix:\n        shard: [1, 2, 3]\n", "") },
  { name: "the matrix lists one shard", id: "s1", only: false, wf: mutate(SH_GOOD, "shard: [1, 2, 3]", "shard: [1]") },
  { name: "the matrix lists a shard twice", id: "s1", wf: mutate(SH_GOOD, "shard: [1, 2, 3]", "shard: [1, 2, 2, 3]") },
  {
    name: "the checkout runs in shard 1 only",
    id: "s2",
    wf: mutate(SH_GOOD, `${SH_SETUP[0]}\n`, `${SH_SETUP[0]}\n        if: matrix.shard == 1\n`),
  },
  { name: "npm ci runs in shard 2 only", id: "s2", wf: mutate(SH_GOOD, "      - run: npm ci\n", "      - run: npm ci\n        if: matrix.shard == 2\n") },
  { name: "a step has no if:", id: "s3", wf: mutate(SH_GOOD, shText(C0, 1), `      - run: ${C0}\n`) },
  { name: "a step names a shard the matrix does not list", id: "s3", wf: mutate(SH_GOOD, shText(C0, 1), shText(C0, 4)) },
  {
    name: "a step runs in two shards",
    id: "s3",
    wf: mutate(SH_GOOD, shText(C0, 1), `      - run: ${C0}\n        if: matrix.shard == 1 || matrix.shard == 2\n`),
  },
  {
    name: "a step reads another condition",
    id: "s3",
    wf: mutate(SH_GOOD, shText(C0, 1), `      - run: ${C0}\n        if: github.event_name == 'push'\n`),
  },
  { name: "a run: step is if: false, which is no hang-shell download", id: "s3", wf: mutate(SH_GOOD, shText(C0, 1), `      - run: ${C0}\n        if: false\n`) },
  { name: "a command is dropped", id: "s4", wf: mutate(SH_GOOD, shText(C0, 1), "") },
  { name: "a command runs in two shards", id: "s4", wf: mutate(SH_GOOD, shText(C0, 1), shText(C0, 1) + shText(C0, 2)) },
  { name: "a command is renamed", id: "s4", wf: mutate(SH_GOOD, `      - run: ${C0}\n`, "      - run: npm run check:rule\n") },
  { name: "part 2 is dropped", id: "s5", wf: mutate(SH_GOOD, SH_PART2.join("\n") + "\n", "") },
  { name: "part 1 runs in a second shard", id: "s5", wf: shFile(SH_WORK, SH_PARTS, shStep("MAILDAY_TEST_PART=1 npm test", 2)) },
  { name: "an unrestricted run sits beside the parts", id: "s5", wf: shFile(SH_WORK, SH_PARTS, SH_ONE_APP) },
  { name: "a step selects part 4 of 3", id: "s5", wf: mutate(SH_GOOD, "MAILDAY_TEST_PART=3 npm test", "MAILDAY_TEST_PART=4 npm test"), only: false },
  { name: "a step selects a part that is no number", id: "s5", only: false, wf: mutate(SH_GOOD, "MAILDAY_TEST_PART=3 npm test", "MAILDAY_TEST_PART=three npm test") },
  { name: "no step runs the app suite", id: "s5", wf: shFile(SH_WORK) },
  { name: "the count grew by one and no step runs part 4", id: "s5", wf: SH_GOOD, partCount: 4 },
  { name: "package.json is unreadable", id: "s5", wf: SH_GOOD, pkg: null },
];
for (const { name, id, wf, pkg = SH_PKG, partCount = 3, only = true } of SH_RED) {
  const failed = shardChecks({ wfText: wf, pkgText: pkg, partCount })
    .filter((r) => !r.ok)
    .map((r) => r.id);
  expect(
    `fixture red: ${name} fails assertion ${id}`,
    only ? JSON.stringify(failed) === JSON.stringify([id]) : failed.includes(id),
    `failed assertions: ${JSON.stringify(failed)}`
  );
}
const SH_DOWNLOAD = ["      - name: Download hang-shell", "        if: false", "        uses: swlshiv/claude-settings/actions/push-skip@stable"];
for (const text of [SH_GOOD, SH_GOOD_ONE, shFile(SH_DOWNLOAD, SH_WORK, SH_PARTS)])
  for (const r of shardChecks({ wfText: text, pkgText: SH_PKG, partCount: 3 })) expect(`fixture good: ${r.label}`, r.ok, r.detail);

// s6 on a selector that never refuses, and on a gate that never checks. Both must go red.
{
  const lax = (env) => Number(env.MAILDAY_TEST_PART || 0);
  const blind = () => ({ part: 0, inPart: () => true, check() {} });
  const laxRed = partSelectChecks({ select: lax, gateOf: partGate, count: 3 }).filter((r) => !r.ok);
  expect("fixture red: a selector that refuses nothing fails assertion s6", laxRed.length > 0, "every s6 case passed");
  const blindRed = partSelectChecks({ select: partFromEnv, gateOf: blind, count: 3 }).filter((r) => !r.ok);
  expect("fixture red: a gate that checks nothing fails assertion s6", blindRed.length > 0, "every s6 case passed");
}

// Fixtures for s7 and s8. Each red edit moves the named assertion and no other.
const DOCS_GOOD = [
  "jobs:",
  `  ${DOCS_JOB}:`,
  "    needs: [suite]",
  "    runs-on: ubuntu-latest",
  "    steps:",
  `      - run: ${DOCS_COMMAND}`,
  `  ${ROLLUP}:`,
  `    needs: [suite, ${DOCS_JOB}]`,
  "    runs-on: ubuntu-latest",
  `  ${CI_DONE}:`,
  `    needs: [suite, ${DOCS_JOB}, ${ROLLUP}]`,
  "    runs-on: ubuntu-latest",
].join("\n") + "\n";
const DOCS_RED = [
  ["the job is missing", mutate(DOCS_GOOD, `  ${DOCS_JOB}:\n`, "  not-docs:\n"), "s7"],
  ["the job runs another command", mutate(DOCS_GOOD, DOCS_COMMAND, "npm run check:records --silent"), "s7"],
  ["the job runs it twice", mutate(DOCS_GOOD, `      - run: ${DOCS_COMMAND}\n`, `      - run: ${DOCS_COMMAND}\n      - run: ${DOCS_COMMAND}\n`), "s7"],
  ["the rollup does not need the job", mutate(DOCS_GOOD, `needs: [suite, ${DOCS_JOB}]`, "needs: [suite]"), "s8"],
  ["ci-done does not need the job", mutate(DOCS_GOOD, `needs: [suite, ${DOCS_JOB}, ${ROLLUP}]`, `needs: [suite, ${ROLLUP}]`), "s8"],
];
for (const [name, text, id] of DOCS_RED) {
  const failed = docsJobChecks(text).filter((r) => !r.ok).map((r) => r.id);
  expect(`fixture red: ${name} fails assertion ${id}`, JSON.stringify(failed) === JSON.stringify([id]), `failed assertions: ${JSON.stringify(failed)}`);
}
for (const r of docsJobChecks(DOCS_GOOD)) expect(`fixture good: ${r.label}`, r.ok, r.detail);

// The real files: checks.yml's suite and docs jobs, package.json, test/app-parts.mjs.
{
  const wf = WORKFLOW_TEXT;
  const pkg = readOrNull(resolve(ROOT, "package.json"));
  for (const r of shardChecks({ wfText: wf, pkgText: pkg, partCount: PART_COUNT })) show(r);
  for (const r of partSelectChecks({ select: partFromEnv, gateOf: partGate, count: PART_COUNT })) show(r);
  for (const r of docsJobChecks(wf)) show(r);
}

// The app-build job (42 to 47): fixtures, then checks.yml.
const BUILD_JOB = "app-build";
function buildJobChecks(text) {
  const doc = text === null ? {} : parseWorkflow(text);
  const jobs = doc.jobs ?? {};
  const job = jobs[BUILD_JOB];
  const result = (id, label, fn) => {
    let detail;
    try {
      detail = fn();
    } catch (e) {
      detail = e.message;
    }
    return { id, label: `${id} ${label}`, ok: detail === "", detail };
  };
  const compiles = (s, stepEnv) =>
    String(s.run ?? "")
      .replace(/\$\{?(\w+)\}?/g, (whole, name) => stepEnv[name] ?? whole)
      .split("\n")
      .some((l) => !l.trim().startsWith("#") && /\bmake\s+app-build(?![\w-])/.test(l));
  const buildSteps = () => steps(job).filter((s) => compiles(s, { ...doc.env, ...job.env, ...s.env }));
  const exists = result("42", `job ${BUILD_JOB} exists and runs make app-build`, () => {
    if (!isMap(job)) return `no job ${BUILD_JOB}`;
    return buildSteps().length ? "" : "no step runs make app-build";
  });
  if (!exists.ok) return [exists];

  // What one run of the job does: whether it starts, on which runner, and whether a compile step runs.
  // A job reads nothing from a job it does not need: GitHub gives an empty string.
  const runOf = ({ event = "pull_request", draft = false, scope = "success", native = "true" }) => {
    const needed = (name, value) => (needsOf(job).includes(name) ? value : "");
    const queued = event === "merge_group";
    const ctx = {
      cancelled: false,
      "github.event_name": event,
      "github.event.pull_request.draft": queued ? null : draft,
      "github.ref": queued ? "refs/heads/gh-readonly-queue/main/pr-7" : "refs/pull/7/merge",
      "needs.suite.result": needed("suite", "success"),
      "needs.scope.result": needed("scope", scope),
      "needs.scope.outputs.native": needed("scope", scope === "success" ? native : ""),
    };
    const starts = job.if == null || Boolean(evalExpr(job.if, ctx));
    for (const [k, v] of Object.entries(job.env ?? {})) ctx[`env.${k}`] = interpolate(v, ctx);
    return {
      starts,
      runner: interpolate(job["runs-on"], ctx),
      builds: starts && buildSteps().some((s) => s.if == null || Boolean(evalExpr(s.if, ctx))),
    };
  };
  const nativeRuns = () => {
    for (const [what, sc] of [["a ready native pull request", {}], ["a failed scope job", { scope: "failure" }], ["a native merge_group run", { event: "merge_group" }]]) {
      const r = runOf(sc);
      if (!r.builds) return `it compiles nothing on ${what}`;
      if (r.runner !== XCODE) return `on ${what} it runs on ${r.runner}, not ${XCODE}`;
    }
    return "";
  };
  const docsOnly = () => {
    const r = runOf({ native: "false" });
    if (!r.starts) return "the job is skipped, so the rollup that needs it goes red";
    if (r.builds) return "it compiles on a docs-only pull request";
    return r.runner === XCODE ? `it takes an ${XCODE} Mac for a docs-only pull request` : "";
  };
  return [
    exists,
    result("43", `${BUILD_JOB} compiles on ${XCODE} for native code`, nativeRuns),
    result("44", `${BUILD_JOB} passes with no Mac on a docs-only pull request`, docsOnly),
    result("45", `${BUILD_JOB} does not run on a draft`, () => (runOf({ draft: true }).starts ? "it runs on a draft" : "")),
    result("46", `${ROLLUP} and ${CI_DONE} need ${BUILD_JOB}`, () =>
      [ROLLUP, CI_DONE].filter((n) => !needsOf(jobs[n]).includes(BUILD_JOB)).map((n) => `${n} does not need it`).join("; ")
    ),
    result("47", `${BUILD_JOB} uses no simulator`, () =>
      steps(job).some((s) => /simctl|create-sim|hinge/.test(String(s.run ?? ""))) ? "a step creates or boots a simulator" : ""
    ),
  ];
}

const BUILD_GOOD = [
  "jobs:",
  `  ${BUILD_JOB}:`,
  "    needs: [suite, scope]",
  "    if: ${{ !cancelled() && needs.suite.result == 'success' && !github.event.pull_request.draft }}",
  "    runs-on: ${{ (needs.scope.result != 'success' || needs.scope.outputs.native == 'true') && 'xcode-27' || 'ubuntu-latest' }}",
  "    env:",
  "      WORK: ${{ needs.scope.result != 'success' || needs.scope.outputs.native == 'true' }}",
  "      BUILD_CMD: make app-build",
  "    steps:",
  "      - run: scripts/ci-sim.sh run $BUILD_CMD",
  "        if: env.WORK == 'true'",
  `  ${ROLLUP}:`,
  `    needs: [${BUILD_JOB}]`,
  `  ${CI_DONE}:`,
  `    needs: [${BUILD_JOB}, ${ROLLUP}]`,
].join("\n") + "\n";
const BUILD_RED = [
  ["the job runs no compile", mutate(BUILD_GOOD, "BUILD_CMD: make app-build", "BUILD_CMD: make kit-test"), "42"],
  ["a failed scope job skips the compile", mutate(BUILD_GOOD, "      WORK: ${{ needs.scope.result != 'success' || ", "      WORK: ${{ "), "43"],
  ["the Mac starts for every pull request", mutate(BUILD_GOOD, "|| 'ubuntu-latest'", "|| 'xcode-27'"), "44"],
  ["the draft guard is gone", mutate(BUILD_GOOD, " && !github.event.pull_request.draft", ""), "45"],
  ["ci-done does not need it", mutate(BUILD_GOOD, `needs: [${BUILD_JOB}, ${ROLLUP}]`, `needs: [${ROLLUP}]`), "46"],
  ["it does not need scope", mutate(BUILD_GOOD, "needs: [suite, scope]", "needs: [suite]"), "44"],
  ["the merge queue skips the job", mutate(BUILD_GOOD, "if: ${{ !cancelled()", "if: ${{ github.event_name == 'pull_request' && !cancelled()"), "43"],
  ["a step creates a simulator", mutate(BUILD_GOOD, "    steps:\n", "    steps:\n      - run: scripts/ci-sim.sh create-sim x\n"), "47"],
];
for (const [name, text, id] of BUILD_RED) {
  const failed = buildJobChecks(text).filter((r) => !r.ok).map((r) => r.id);
  expect(`fixture red: ${name} fails assertion ${id}`, JSON.stringify(failed) === JSON.stringify([id]), `failed assertions: ${JSON.stringify(failed)}`);
}
for (const r of buildJobChecks(BUILD_GOOD)) expect(`fixture good: ${r.label}`, r.ok, r.detail);
for (const r of buildJobChecks(WORKFLOW_TEXT)) expect(r.label, r.ok, r.detail);

// Assertion 48: scope greps the changed paths with the regex file, and assertion 43 compiles on native=true.
// A script is any word of a run line that names a file of the repo.
function scriptsRunBy(wfText, isFile) {
  const job = wfText === null ? undefined : parseWorkflow(wfText).jobs?.[BUILD_JOB];
  const words = steps(job)
    .flatMap((s) => shellLines(s.run ?? ""))
    .flatMap((l) => l.split(/[\s;|&()<>]+/))
    .map((w) => w.replace(/["']/g, "").replace(/^(\$\{?GITHUB_WORKSPACE\}?\/|\.\/)/, ""));
  return [...new Set(words.filter((w) => w !== "" && !w.startsWith("/") && isFile(w)))];
}
function nativeInputsCheck(regexText, wfText, isFile) {
  const hits = (p) => regexText !== null && spawnSync("grep", ["-Eq", "-e", regexText.trim()], { input: `${p}\n` }).status === 0;
  const missed = ["Makefile", ...scriptsRunBy(wfText, isFile)].filter((p) => !hits(p));
  const detail = missed.length
    ? `a change to only ${missed.join(" or ")} is not native`
    : hits("README.md")
      ? "README.md is native"
      : "";
  return { label: `48 the Makefile alone, and each script ${BUILD_JOB} runs, is native, so ${BUILD_JOB} compiles`, ok: detail === "", detail };
}
const isRepoFile = (rel) => existsSync(resolve(ROOT, rel)) && statSync(resolve(ROOT, rel)).isFile();
{
  // The run block holds a # and a lone apostrophe inside quotes, a quoted string over two lines, and a
  // script named only in a comment, which no step runs.
  const wf = [
    "jobs:",
    `  ${BUILD_JOB}:`,
    "    steps:",
    "      - run: |",
    '          echo "# not a comment" && ./scripts/one.sh install',
    "          echo \"Don't stop\"; bash \"$GITHUB_WORKSPACE/scripts/two.sh\"",
    "          echo 'first line",
    "          second line'",
    "          # scripts/comment.sh",
    "      - run: make app-build",
  ].join("\n") + "\n";
  const files = ["scripts/one.sh", "scripts/two.sh", "scripts/comment.sh"];
  const check = (regex) => nativeInputsCheck(regex, wf, (p) => files.includes(p));
  const all = "^(native/|Makefile$|scripts/one\\.sh$|scripts/two\\.sh$)\n";
  const good = check(all);
  expect(`fixture good: ${good.label}`, good.ok, good.detail);
  for (const [what, gone, missed] of [
    ["no Makefile", "|Makefile$", "Makefile"],
    ["no script that a step runs after a quoted #", "|scripts/one\\.sh$", "scripts/one.sh"],
    ["no script that a step runs after a lone apostrophe", "|scripts/two\\.sh$", "scripts/two.sh"],
  ]) {
    const r = check(mutate(all, gone, ""));
    expect(`fixture red: a regex with ${what} fails assertion 48`, !r.ok && r.detail === `a change to only ${missed} is not native`, r.detail);
  }
  const real = nativeInputsCheck(readRepo(".github/native-paths.regex"), WORKFLOW_TEXT, isRepoFile);
  expect(real.label, real.ok, real.detail);
}

// Assertion 49: the pins typed in both workflows are equal. A job env overrides the workflow env.
const APP_PINS = ["XCODE_APP", "XCODEGEN_VERSION", "XCODEGEN_SHA256"];
function appPinCheck(duoText, checksText) {
  const duo = duoText === null ? {} : parseWorkflow(duoText);
  const checks = checksText === null ? {} : parseWorkflow(checksText);
  const job = checks.jobs?.[BUILD_JOB];
  const problems = [];
  for (const k of APP_PINS) {
    const own = Object.values(duo.jobs ?? {}).map((j) => j.env?.[k]);
    const inDuo = [...new Set([duo.env?.[k], ...own].filter((v) => v != null))];
    const inApp = job?.env?.[k] ?? checks.env?.[k];
    if (!inDuo.length) problems.push(`duo-ui.yml sets no ${k}`);
    if (inApp == null) problems.push(`${BUILD_JOB} sets no ${k}`);
    if (inDuo.length && inApp != null && (inDuo.length > 1 || inDuo[0] !== inApp)) problems.push(`${k} differs`);
  }
  return { label: `49 duo-ui.yml and ${BUILD_JOB} pin the same Xcode and xcodegen`, ok: !problems.length, detail: problems.join("; ") };
}
{
  const block = (indent) => APP_PINS.map((k) => `${indent}${k}: "${k}-1"\n`).join("");
  const duo = `env:\n${block("  ")}jobs:\n  duo-ui:\n    runs-on: ${XCODE}\n`;
  const app = `jobs:\n  ${BUILD_JOB}:\n    env:\n${block("      ")}`;
  const good = appPinCheck(duo, app);
  expect(`fixture good: ${good.label}`, good.ok, good.detail);
  for (const k of APP_PINS) {
    const line = `${k}: "${k}-1"`;
    for (const [what, r, want] of [
      ["differs", appPinCheck(duo, mutate(app, line, `${k}: "${k}-2"`)), `${k} differs`],
      ["is gone from duo-ui.yml", appPinCheck(mutate(duo, `  ${line}\n`, ""), app), `duo-ui.yml sets no ${k}`],
      [`is gone from ${BUILD_JOB}`, appPinCheck(duo, mutate(app, `      ${line}\n`, "")), `${BUILD_JOB} sets no ${k}`],
    ]) expect(`fixture red: ${k} ${what} fails assertion 49`, r.detail === want, r.detail);
  }
  const real = appPinCheck(readRepo(".github/workflows/duo-ui.yml"), WORKFLOW_TEXT);
  expect(real.label, real.ok, real.detail);
}

// Assertion 50: the real scope script in a planted repo. Its env replaces the caller's, so no caller git
// variable reaches it. `regex` null plants no native regex file, and `brokenGrep` puts a grep that exits 2 on PATH.
function scopeOutputs(run, { regex, changed, base, brokenGrep = false }) {
  const root = join(runFolder(), `scope-${sandboxCount++}`);
  const repo = join(root, "repo");
  const bin = join(root, "bin");
  for (const d of [repo, bin]) mkdirSync(d, { recursive: true });
  const env = {
    PATH: brokenGrep ? `${bin}:${process.env.PATH ?? ""}` : (process.env.PATH ?? ""),
    HOME: root,
    GIT_CONFIG_NOSYSTEM: "1",
    GIT_CONFIG_GLOBAL: join(root, "no-gitconfig"),
  };
  if (brokenGrep) {
    writeFileSync(join(bin, "grep"), "#!/bin/sh\nexit 2\n");
    chmodSync(join(bin, "grep"), 0o755);
  }
  const git = (...args) => {
    const r = spawnSync("git", ["-c", "user.name=t", "-c", "user.email=t@example.invalid", ...args], { cwd: repo, env, encoding: "utf8" });
    if (r.status !== 0) throw new Error(`git ${args[0]} failed: ${r.stderr}`);
    return r.stdout.trim();
  };
  const plant = (rel, text) => {
    mkdirSync(dirname(join(repo, rel)), { recursive: true });
    writeFileSync(join(repo, rel), text);
  };
  git("init", "-q");
  if (regex !== null) plant(".github/native-paths.regex", regex);
  plant("seed", "seed\n");
  git("add", "-A");
  git("commit", "-qm", "base");
  const head = git("rev-parse", "HEAD");
  plant(changed, "change\n");
  git("add", "-A");
  git("commit", "-qm", "change");
  const file = join(root, "scope.sh");
  const output = join(root, "github-output");
  writeFileSync(file, `${run}\n`);
  writeFileSync(output, "");
  const r = spawnSync("bash", ["-e", file], {
    cwd: repo,
    env: { ...env, EVENT: "pull_request", BASE: base ?? head, GITHUB_OUTPUT: output },
    encoding: "utf8",
  });
  const got = Object.fromEntries(readFileSync(output, "utf8").split("\n").filter(Boolean).map((l) => l.split("=")));
  return { status: r.status, native: got.native, screens: got.screens };
}
{
  const run = WORKFLOW_TEXT === null ? undefined : steps(parseWorkflow(WORKFLOW_TEXT).jobs?.scope).find((s) => s.id === "d")?.run;
  const regex = readRepo(".github/native-paths.regex");
  if (!run || regex === null) expect("50 the scope job has a step d with a script, and the native regex file reads", false);
  else {
    const native = "native/ManifestKit/a.swift";
    for (const [what, plant, wantNative, wantScreens] of [
      ["a missing native regex file keeps both", { regex: null, changed: native }, "true", "true"],
      ["an invalid native regex keeps both", { regex: "(\n", changed: native }, "true", "true"],
      ["a grep that cannot run keeps both", { regex, changed: "README.md", brokenGrep: true }, "true", "true"],
      ["a native file is native work only", { regex, changed: native }, "true", "false"],
      ["a page file is screens work only", { regex, changed: "src/page.jsx" }, "false", "true"],
      ["a Markdown file is no work", { regex, changed: "README.md" }, "false", "false"],
      ["a base git cannot read keeps both", { regex, changed: "README.md", base: "0".repeat(40) }, "true", "true"],
    ]) {
      const r = scopeOutputs(run, plant);
      expect(
        `50 scope script: ${what}`,
        r.status === 0 && r.native === wantNative && r.screens === wantScreens,
        `exit ${r.status}, native=${r.native} screens=${r.screens}, want native=${wantNative} screens=${wantScreens}`
      );
    }
  }
}

// Assertion 51: a read of a scope output that is not != 'false' drops the work when the output is empty.
function scopeReadCheck(text) {
  const jobs = text === null ? {} : (parseWorkflow(text).jobs ?? {});
  const strings = (v) => (typeof v === "string" ? [v] : v && typeof v === "object" ? Object.values(v).flatMap(strings) : []);
  let reads = 0;
  const bad = [];
  for (const [id, job] of Object.entries(jobs)) {
    const places = [
      ["runs-on", job?.["runs-on"]],
      ["env", job?.env],
      ...steps(job).map((s, i) => [`step ${i + 1} if`, s.if]),
    ];
    for (const [where, value] of places) {
      for (const expr of strings(value)) {
        for (const m of expr.matchAll(/needs\.scope\.outputs\.\w+/g)) {
          reads++;
          if (!/^\s*!=\s*'false'/.test(expr.slice(m.index + m[0].length))) bad.push(`${id} ${where}`);
        }
      }
    }
  }
  const detail = reads === 0 ? "no job reads a scope output" : bad.length ? `not != 'false' in: ${bad.join(", ")}` : "";
  return { label: "51 each read of a scope output keeps the work when the output is empty", ok: detail === "", detail };
}
{
  const KEEP = "needs.scope.outputs.native != 'false'";
  const good = [
    "jobs:",
    "  later:",
    `    runs-on: \${{ ${KEEP} && 'macos-26' || 'ubuntu-latest' }}`,
    "    env:",
    `      WORK: \${{ ${KEEP} }}`,
    "    steps:",
    `      - if: "contains('a # b', 'x') || ${KEEP}"`,
    "        run: |",
    "          echo \"don't read needs.scope.outputs.native == 'true'\"",
  ].join("\n") + "\n";
  const green = scopeReadCheck(good);
  expect(`fixture good: ${green.label}`, green.ok, green.detail);
  for (const [what, from, to, where] of [
    ["a runs-on that needs 'true'", `\${{ ${KEEP} &&`, "${{ needs.scope.outputs.native == 'true' &&", "later runs-on"],
    ["a job env that needs 'true'", `WORK: \${{ ${KEEP}`, "WORK: ${{ needs.scope.outputs.screens == 'true'", "later env"],
    ["a step if after a quoted # that reads the bare output", `'x') || ${KEEP}`, "'x') || needs.scope.outputs.native", "later step 1 if"],
  ]) {
    const r = scopeReadCheck(mutate(good, from, to));
    expect(`fixture red: ${what} fails assertion 51`, r.detail === `not != 'false' in: ${where}`, r.detail);
  }
  const none = scopeReadCheck("jobs:\n  later:\n    runs-on: ubuntu-latest\n");
  expect("fixture red: a workflow with no scope read fails assertion 51", none.detail === "no job reads a scope output", none.detail);
  const real = scopeReadCheck(WORKFLOW_TEXT);
  expect(real.label, real.ok, real.detail);
}

// Assertion 57: the parts of the screen check. Every phase runs in exactly one part, and a value that names
// no part is refused, so a mistyped part cannot run nothing and report green.
{
  const { SCREENS_PARTS: count, screenPhases } = appParts;
  if (screenPhases === undefined) expect("57 test/app-parts.mjs splits the screen check into parts", false, "it exports no screenPhases");
  else {
    const all = Array.from({ length: 3 * count + 1 }, (_, i) => i);
    const parts = Array.from({ length: count }, (_, i) => screenPhases(all, { SCREENS_PART: String(i + 1) }));
    expect("57 each phase of the screen check runs in exactly one part, and no part is empty", parts.every((p) => p.length > 0) && JSON.stringify(parts.flat().sort((a, b) => a - b)) === JSON.stringify(all), JSON.stringify(parts));
    expect("57 with no SCREENS_PART the whole screen check runs", screenPhases(all, {}).length === all.length && screenPhases(all, { SCREENS_PART: "" }).length === all.length);
    const accepted = ["0", String(count + 1), "x", "1.5"].filter((v) => {
      try {
        screenPhases(all, { SCREENS_PART: v });
        return true;
      } catch (e) {
        return !e.message.startsWith("SCREENS_PART ");
      }
    });
    expect("57 a SCREENS_PART that names no part is refused by name", accepted.length === 0, `not refused: ${JSON.stringify(accepted)}`);
  }
}

// Assertion 52: a close or a return to draft cancels the pull request's runs. The script cancels, on a return to
// draft, only the runs of a workflow named checks, and on a close every unfinished run of the branch.
const CANCEL_SCRIPT = "_actions/swlshiv/claude-settings/stable/.github/scripts/cancel_closed_pr_runs.py";
const listed = (v) => (Array.isArray(v) ? v : typeof v === "string" ? [v] : []);
const usesStable = (job) => steps(job).some((s) => String(s.uses ?? "").startsWith(ACTIONS) && String(s.uses).endsWith("@" + ACTION_PIN));
function cancelChecks(files) {
  const out = [];
  const add = (what, ok, detail = "") => out.push({ id: "52", label: `52 ${what}`, ok: Boolean(ok), detail });
  const docs = Object.fromEntries(Object.entries(files).map(([name, text]) => [name, parsedDoc(text) ?? {}]));
  const doc = docs["cancel-on-close.yml"];
  const pr = doc?.on?.pull_request;
  add("cancel-on-close.yml starts on closed and converted_to_draft, and nothing else", isMap(doc?.on) && Object.keys(doc.on).join() === "pull_request" && JSON.stringify([...listed(pr?.types)].sort()) === '["closed","converted_to_draft"]', `on: ${JSON.stringify(doc?.on ?? null)}`);
  const all = Object.values(isMap(doc?.jobs) ? doc.jobs : {});
  const job = all.find((j) => steps(j).some((s) => String(s.run ?? "").includes(CANCEL_SCRIPT))) ?? all[0];
  const step = steps(job).find((s) => String(s.run ?? "").includes(CANCEL_SCRIPT));
  add("its job runs claude-settings' cancel script from the @stable download, with the pull request's number and repo", step !== undefined && usesStable(job) && step.run.includes('$(dirname "$RUNNER_WORKSPACE")/' + CANCEL_SCRIPT) && String(step.env?.PR_NUMBER).includes("github.event.pull_request.number") && String(step.env?.REPO).includes("github.repository") && String(step.env?.GH_TOKEN).includes("github.token"), `step: ${JSON.stringify(step ?? null)}`);
  add("only that job holds actions: write", job?.permissions?.actions === "write" && job?.permissions?.["pull-requests"] === "read" && doc?.permissions?.actions === undefined, `top: ${JSON.stringify(doc?.permissions ?? null)}; job: ${JSON.stringify(job?.permissions ?? null)}`);
  add("its own run is never cancelled", String(doc?.concurrency?.["cancel-in-progress"]) === "false", `concurrency: ${JSON.stringify(doc?.concurrency ?? null)}`);
  const onClosed = Object.entries(docs).filter(([name, d]) => name !== "cancel-on-close.yml" && listed(d.on?.pull_request?.types).includes("closed")).map(([name]) => name);
  add("no other workflow starts on closed, so a close cancels no run that must finish", onClosed.length === 0, onClosed.join(", "));
  add("checks.yml is named checks, the name the script cancels on a return to draft", docs["checks.yml"]?.name === "checks", `name: ${JSON.stringify(docs["checks.yml"]?.name ?? null)}`);
  return out;
}

// Assertion 53: ios-ship comes from the claude-settings download, so no fixed commit of it goes stale.
const SHIP_PATH = '$(dirname "$RUNNER_WORKSPACE")/_actions/swlshiv/claude-settings/stable/bin/ios-ship';
function shipSourceChecks(files) {
  const strings = (v) => (typeof v === "string" ? [v] : v && typeof v === "object" ? Object.values(v).flatMap(strings) : []);
  const pinned = Object.entries(files).filter(([, text]) => strings(parsedDoc(text)).some((s) => /claude-settings\/[0-9a-f]{40}\b/.test(s))).map(([name]) => name);
  const job = parsedDoc(files["testflight.yml"])?.jobs?.[TF_SHIP];
  const all = steps(job);
  const ship = all.find((s) => s.name === SIGN_SHIP);
  const direct = String(ship?.run ?? "").includes(SHIP_PATH);
  const viaEnv = ship !== undefined && ship.env?.IOS_SHIP === undefined && all.slice(0, all.indexOf(ship)).some((s) => String(s.run ?? "").includes(SHIP_PATH) && /IOS_SHIP=.*GITHUB_ENV/.test(String(s.run)));
  return [
    { id: "53", label: "53 no workflow names a claude-settings file at a fixed commit", ok: pinned.length === 0, detail: pinned.join(", ") },
    { id: "53", label: `53 the ${TF_SHIP} job runs ios-ship from the claude-settings@stable download`, ok: job !== undefined && usesStable(job) && (direct || viaEnv), detail: `${SIGN_SHIP} step: ${JSON.stringify(ship ?? null)}` },
  ];
}

// The workflows of the repo, by file name.
const workflowFiles = () =>
  Object.fromEntries(readdirSync(resolve(ROOT, ".github/workflows")).filter((f) => /\.ya?ml$/.test(f)).map((f) => [f, readOrNull(resolve(ROOT, ".github/workflows", f))]));
{
  const good = {
    "checks.yml": "name: checks\non:\n  pull_request:\n    types: [opened]\n",
    "cancel-on-close.yml": [
      "name: cancel-on-close",
      "on:",
      "  pull_request:",
      "    types: [closed, converted_to_draft]",
      "permissions:",
      "  contents: read",
      "concurrency:",
      "  group: x",
      "  cancel-in-progress: false",
      "jobs:",
      "  cancel:",
      "    permissions:",
      "      actions: write",
      "      contents: read",
      "      pull-requests: read",
      "    steps:",
      `      - uses: ${ACTIONS}push-skip@${ACTION_PIN}`,
      "      - env:",
      "          GH_TOKEN: ${{ github.token }}",
      "          PR_NUMBER: ${{ github.event.pull_request.number }}",
      "          REPO: ${{ github.repository }}",
      `        run: python3 "$(dirname "$RUNNER_WORKSPACE")/${CANCEL_SCRIPT}" "$PR_NUMBER" "$REPO"`,
    ].join("\n") + "\n",
  };
  const failing = (files) => cancelChecks(files).filter((r) => !r.ok).map((r) => r.label);
  expect("fixture good: the cancel workflow passes assertion 52", failing(good).length === 0, failing(good).join("; "));
  const red = (what, name, from, to, want) => {
    const got = failing({ ...good, [name]: mutate(good[name], from, to) });
    expect(`fixture red: ${what} fails assertion 52`, got.length === 1 && got[0].includes(want), got.join("; "));
  };
  red("no converted_to_draft type", "cancel-on-close.yml", ", converted_to_draft", "", "starts on closed");
  red("the script only in a comment", "cancel-on-close.yml", "        run: python3", "        run: echo # python3", "cancel script");
  red("no actions: write", "cancel-on-close.yml", "      actions: write\n", "", "actions: write");
  red("a second workflow on closed", "checks.yml", "[opened]", "[opened, closed]", "no other workflow");
  red("a main workflow with another name", "checks.yml", "name: checks", "name: test", "named checks");

  const real = workflowFiles();
  for (const r of [...cancelChecks(real), ...shipSourceChecks(real)]) expect(r.label, r.ok, r.detail);
  const shipFixture = (run, env = "") =>
    `jobs:\n  ship:\n    steps:\n      - uses: ${ACTIONS}push-skip@${ACTION_PIN}\n      - name: Ship\n${env}        run: |\n          ${run}\n`;
  const shipOk = (text) => shipSourceChecks({ "testflight.yml": text }).every((r) => r.ok);
  expect("fixture good: Ship runs the downloaded ios-ship", shipOk(shipFixture(`"${SHIP_PATH}" testflight`)));
  expect("fixture red: a fetched ios-ship fails assertion 53", !shipOk(shipFixture('"$IOS_SHIP" testflight', "        env:\n          IOS_SHIP: ${{ runner.temp }}/ios-ship\n")));
  expect("fixture red: a claude-settings file at a commit fails assertion 53", !shipOk(shipFixture(`"${SHIP_PATH}" testflight\n          curl https://raw.githubusercontent.com/swlshiv/claude-settings/${SHA_CALL}/bin/ios-ship`)));
}

// Assertion 54: the two path lists of the scope job, against the files their suites load, both ways.
// Comments are blanked and strings kept, read in one pass, so a // or a quote inside either opens nothing.
const JS_TOKEN = /\/\/[^\n]*|\/\*[\s\S]*?\*\/|`(?:\\[\s\S]|[^`\\])*`|"""[\s\S]*?"""|"(?:\\.|[^"\\\n])*"|'(?:\\.|[^'\\\n])*'/g;
const noComments = (src) => src.replace(JS_TOKEN, (t) => (t.startsWith("/") ? " " : t.startsWith("`") ? "``" : t));
const filesUnder = (rel) => (isRepoFile(rel) ? [rel] : existsSync(resolve(ROOT, rel)) ? readdirSync(resolve(ROOT, rel), { recursive: true }).map((n) => `${rel}/${n}`).filter(isRepoFile) : []);
// The repo files a Swift source names from the repo root. A \( ) name loads its whole folder.
function swiftLoads(src) {
  const literals = [...noComments(src).matchAll(/"((?:\\.|[^"\\\n])*)"/g)].map((m) => m[1]);
  return literals
    .filter((l) => /^[\w.-]+\/[^\s]*$/.test(l))
    .flatMap((l) => filesUnder(l.includes("\\(") ? l.slice(0, l.indexOf("\\(")).replace(/\/$/, "") : l));
}
// The repo files a JavaScript source imports by a relative path, or reads by a literal path from the root.
function jsLoads(rel, src) {
  const code = noComments(src);
  const imports = [...code.matchAll(/^\s*(?:import|export)\b[^;'"]*?["'](\.[^"'\n]+)["']/gm)].map((m) => join(dirname(rel), m[1]));
  const joined = [...code.matchAll(/\bjoin\(ROOT,\s*((?:"[^"\n]*"(?:,\s*)?)+)\)/g)].map((m) => [...m[1].matchAll(/"([^"]*)"/g)].map((x) => x[1]).join("/"));
  const read = [...code.matchAll(/\breadFileSync\("([^"\n]+)"/g)].map((m) => m[1]);
  return [...imports, ...joined, ...read];
}
// What the screen check loads: the walk from it, the build it follows and the page's entry. The page and the
// bundle that the build writes are its outputs.
function screenLoads() {
  const seen = new Set();
  const queue = ["test/screens.mjs", "build.mjs", "src/entry.jsx"];
  while (queue.length) {
    const rel = queue.pop().replace(/\\/g, "/");
    const file = [rel, `${rel}.mjs`, `${rel}.js`, `${rel}.jsx`, `${rel}.json`].find(isRepoFile);
    if (file === undefined || seen.has(file) || file.startsWith("node_modules/") || ["index.html", "dist-bundle.js"].includes(file)) continue;
    seen.add(file);
    if (/\.(m?js|jsx)$/.test(file)) queue.push(...jsLoads(file, readRepo(file)));
  }
  return [...seen].sort();
}
// The alternatives of a ^(a|b|c) pattern.
function alternatives(pattern) {
  const body = pattern.trim().replace(/^\^\(/, "").replace(/\)\$?$/, "");
  const out = [""];
  let depth = 0;
  for (let i = 0; i < body.length; i++) {
    if (body[i] === "\\") out[out.length - 1] += body[i] + body[++i];
    else if (body[i] === "|" && depth === 0) out.push("");
    else {
      depth += body[i] === "(" ? 1 : body[i] === ")" ? -1 : 0;
      out[out.length - 1] += body[i];
    }
  }
  return out;
}
// The pattern the scope script's grep uses for one output, written inline or in a file with -f.
function scopePattern(run, output) {
  const m = new RegExp(`grep -Eq (?:-f (\\S+)|'([^'\\n]*)') <<< "\\$files" \\|\\| ${output}_rc=`).exec(run ?? "");
  return m === null ? null : m[1] !== undefined ? readRepo(m[1]) : m[2];
}
function pathListCheck(name, pattern, loads, inputs) {
  const hit = (re, paths) => {
    const r = spawnSync("grep", ["-E", "-e", re], { input: paths.map((p) => `${p}\n`).join(""), encoding: "utf8" });
    return r.stdout.split("\n").filter(Boolean);
  };
  if (pattern === null) return [{ label: `54 the ${name} path list is read from the scope job`, ok: false, detail: "no grep for it in the scope script" }];
  const on = hit(pattern.trim(), loads);
  const missed = loads.filter((p) => !on.includes(p));
  const unused = alternatives(pattern).filter((a) => hit(`^(${a})`, [...loads, ...inputs]).length === 0);
  return [
    { label: `54 each file the ${name} suite loads turns ${name} on`, ok: loads.length > 0 && missed.length === 0, detail: loads.length === 0 ? "it loads no file" : `not on the list: ${missed.join(", ")}` },
    { label: `54 each alternative of the ${name} list names a file the suite loads or a build input`, ok: unused.length === 0, detail: `names none: ${unused.join(" ")}` },
  ];
}
{
  // Scanner cases: a comment opener in a string, a path in a multi-line template literal, and a lone quote in text.
  const js = 'const u = "/*";\nimport a from "./app-parts.mjs";\nconst v = "*/";\nconst t = `\nimport b from "./fail-line.mjs";\n`;\n<p>Don\'t</p>\nimport c from "./expect.mjs";\n// import d from "./harness.mjs";\n';
  expect("path reader: imports are read past a quoted comment opener and a lone quote, not from a template or a comment", JSON.stringify(jsLoads("test/x.mjs", js)) === '["test/app-parts.mjs","test/expect.mjs"]', JSON.stringify(jsLoads("test/x.mjs", js)));
  const swift = 'let u = "https://example.test/"; let a = root.appending(path: "shared/tokens.json") // "test/removes-cases.json"\n/* don\'t "shared/fixtures/ledger.json" */\n';
  expect("path reader: a Swift file name is read past a quoted comment opener, and not from a comment", JSON.stringify(swiftLoads(swift)) === '["shared/tokens.json"]', JSON.stringify(swiftLoads(swift)));
  expect("path reader: an alternative with a group stays whole", JSON.stringify(alternatives("^(a/|b(-x)?\\.json$|c\\|d)")) === JSON.stringify(["a/", "b(-x)?\\.json$", "c\\|d"]));
  const fake = (pattern) => pathListCheck("x", pattern, ["a/1", "b/2"], ["Makefile"]).map((r) => r.ok).join();
  expect("fixture good: a list that names each loaded file and input passes assertion 54", fake("^(a/|b/|Makefile$)") === "true,true");
  expect("fixture red: a loaded file off the list fails assertion 54", fake("^(a/|Makefile$)") === "false,true");
  expect("fixture red: an alternative that names nothing loaded fails assertion 54", fake("^(a/|b/|gone/)") === "true,false");

  const run = steps(parsedDoc(WORKFLOW_TEXT)?.jobs?.scope).find((s) => s.id === "d")?.run;
  const regexes = readdirSync(resolve(ROOT, ".github")).filter((f) => f.endsWith(".regex")).map((f) => `.github/${f}`);
  const inputs = [".github/workflows/checks.yml", ...regexes, "package.json", "package-lock.json", "Makefile", "build.mjs", ...scriptsRunBy(WORKFLOW_TEXT, isRepoFile)];
  const tests = filesUnder("native/ManifestKit/Tests").filter((f) => f.endsWith(".swift"));
  const nativeLoads = [...new Set([...tests, ...tests.flatMap((f) => swiftLoads(readRepo(f)))])].sort();
  // rules.js is built from the view rules (build.mjs), so a change there is native work too.
  for (const r of pathListCheck("native", scopePattern(run, "native"), nativeLoads, [...inputs, ...filesUnder("native"), "src/view-rules.mjs"])) expect(r.label, r.ok, r.detail);
  for (const r of pathListCheck("screens", scopePattern(run, "screens"), screenLoads(), inputs)) expect(r.label, r.ok, r.detail);
}

// Assertion 56: the screens job runs the check once per part, under one job id, so the rollup keeps one entry.
function screensSplitChecks(text) {
  const jobs = parsedJobs(text) ?? {};
  const runsCheck = (j) => steps(j).some((s) => String(s.run ?? "").trim() === "npm run check:screens");
  const ids = Object.keys(jobs).filter((id) => runsCheck(jobs[id]));
  const job = jobs.screens;
  const matrix = job?.strategy?.matrix;
  const key = isMap(matrix) && Object.keys(matrix).length === 1 ? Object.keys(matrix)[0] : null;
  const parts = key === null ? [] : listed(matrix[key]).map(String);
  const want = Array.from({ length: appParts.SCREENS_PARTS ?? 0 }, (_, i) => String(i + 1));
  const check = steps(job).find((s) => String(s.run ?? "").trim() === "npm run check:screens");
  const value = String(check?.env?.SCREENS_PART ?? job?.env?.SCREENS_PART ?? "").replace(/\s+/g, "");
  const upload = steps(job).find((s) => String(s.uses ?? "").startsWith("actions/upload-artifact@"));
  const add = (what, ok, detail) => ({ label: `56 ${what}`, ok: Boolean(ok), detail });
  return [
    add("one job, screens, runs the screen check", ids.join() === "screens", `jobs: ${ids.join(", ")}`),
    add(`its matrix is the ${want.length} parts, with fail-fast off`, want.length > 1 && JSON.stringify(parts) === JSON.stringify(want) && String(job?.strategy?.["fail-fast"]) === "false", `strategy: ${JSON.stringify(job?.strategy ?? null)}`),
    add("the check step reads its part as SCREENS_PART", value === `\${{matrix.${key}}}`, `SCREENS_PART: ${JSON.stringify(value)}`),
    add("its concurrency group holds the part, so one part cancels no other", String(job?.concurrency?.group ?? "").includes(`matrix.${key}`), `group: ${JSON.stringify(job?.concurrency?.group ?? null)}`),
    add("one part alone uploads the recorded boxes, since the artifact has one name", normIf(ifText(upload)).includes(`matrix.${key}==1`), `if: ${JSON.stringify(upload?.if ?? null)}`),
  ];
}
for (const r of screensSplitChecks(WORKFLOW_TEXT)) expect(r.label, r.ok, r.detail);

// Assertion 58: GitHub fails at once, with no step, a job whose concurrency group is its workflow's own group. Every
// expression but github.workflow is taken as equal: run_id and sha differ on main only, and a pull request clashes.
function groupClashes(files) {
  const group = (v) => String((isMap(v) ? v.group : v) ?? "");
  return Object.entries(files).flatMap(([file, text]) => {
    const doc = parsedDoc(text) ?? {};
    const name = doc.name ?? file;
    const filled = (g) => g.replace(/\$\{\{\s*github\.workflow\s*\}\}/g, () => name).replace(/\$\{\{[\s\S]*?\}\}/g, "<x>");
    const top = group(doc.concurrency);
    return Object.entries(doc.jobs ?? {})
      .filter(([, job]) => top !== "" && filled(group(job?.concurrency)) === filled(top))
      .map(([id]) => `${file} job ${id}`);
  });
}
{
  const workflow = (group) =>
    "name: checks\nconcurrency:\n  group: ${{ github.workflow }}-${{ github.ref == 'refs/heads/main' && github.run_id || github.ref }}\n" +
    `jobs:\n  checks:\n    concurrency:\n      group: ${group}-\${{ github.ref == 'refs/heads/main' && github.sha || github.ref }}\n    steps:\n      - run: "true"\n`;
  const fake = (group) => groupClashes({ "w.yml": workflow(group) }).join();
  expect("fixture good: a job group of its own passes assertion 58", fake("checks-job") === "", fake("checks-job"));
  expect("fixture red: a job group that the workflow name makes equal to the workflow's fails assertion 58", fake("checks") === "w.yml job checks", fake("checks"));

  const dir = resolve(ROOT, ".github/workflows");
  const files = Object.fromEntries(readdirSync(dir).filter((f) => /\.ya?ml$/.test(f)).map((f) => [f, readFileSync(resolve(dir, f), "utf8")]));
  files["checks.yml"] = WORKFLOW_TEXT;
  const clashes = groupClashes(files);
  expect("58 no job has its workflow's own concurrency group", clashes.length === 0, clashes.join(", "));
}

// Assertion 59: a uses: step has no hang shell, so only git's own stall limit ends a silent checkout. The value in
// force is the step's, else the job's, else the workflow's.
const STALL = { GIT_HTTP_LOW_SPEED_LIMIT: "1", GIT_HTTP_LOW_SPEED_TIME: "600" };
function stallLimits(files) {
  const bad = [];
  let checkouts = 0;
  for (const [file, text] of Object.entries(files)) {
    const doc = parsedDoc(text);
    if (doc === null) bad.push(`${file} does not parse`);
    for (const [id, job] of Object.entries(doc?.jobs ?? {})) {
      for (const step of steps(job).filter((s) => String(s.uses ?? "").startsWith(CHECKOUT_ACTION))) {
        checkouts++;
        for (const [name, want] of Object.entries(STALL)) {
          const got = step.env?.[name] ?? job.env?.[name] ?? doc.env?.[name];
          if (String(got) !== want) bad.push(`${file} job ${id}: ${name} is ${got}`);
        }
      }
    }
  }
  return { bad: [...new Set(bad)], checkouts };
}
{
  const workflow = (env) => `name: w\n${env}jobs:\n  a:\n    steps:\n      - uses: actions/checkout@v5\n`;
  const env = (limit, time) => `env:\n  GIT_HTTP_LOW_SPEED_LIMIT: "${limit}"\n  GIT_HTTP_LOW_SPEED_TIME: "${time}"\n`;
  const fake = (text) => stallLimits({ "w.yml": text }).bad.length;
  expect("fixture good: a checkout under the pair passes assertion 59", fake(workflow(env("1", "600"))) === 0);
  expect("fixture red: a checkout with a limit of 10 fails assertion 59", fake(workflow(env("10", "600"))) === 1);
  expect("fixture red: a checkout with no pair fails assertion 59", fake(workflow("")) === 2);

  const dir = resolve(ROOT, ".github/workflows");
  const files = Object.fromEntries(readdirSync(dir).filter((f) => /\.ya?ml$/.test(f)).map((f) => [f, readFileSync(resolve(dir, f), "utf8")]));
  files["checks.yml"] = WORKFLOW_TEXT;
  const { bad, checkouts } = stallLimits(files);
  expect("59 every checkout ends a silent transfer: limit 1 byte a second, for 600 s", checkouts > 0 && bad.length === 0,
    checkouts ? bad.join("; ") : "no checkout step was read");
}

// The real files: every Swift file of the UI test target.
{
  for (const r of auditCallChecks(auditSources())) show(r);
}

if (failures) {
  console.log(failLine(failures, checks));
  process.exit(1);
}
console.log("ci-wiring: all green");
