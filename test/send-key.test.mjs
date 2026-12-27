// Contract tests for scripts/send-key.mjs, the key-delivery script.
// Run: npm run test:send-key. Exits 1 on any failure.
//
// The script's three outside commands are fakes placed first on PATH:
//   security   reads the Keychain. It logs its argv and prints a known key.
//   open       shows a URL or a PNG. It logs its argv. For each .png argv it
//              records whether the file existed and the mode of its directory.
//   osascript  draws the QR. It logs its argv and writes stub bytes to every
//              argv that ends in .png.
// Each fake logs one line per call, with argv joined by spaces.
//
// The contract the script must meet:
//   - It calls the bare names security, open and osascript, so the fakes win.
//   - The key never reaches stdout or stderr. Neither do its first or last 8
//     characters, or the full URL.
//   - The QR output path is a plain argv ending in .png, given to osascript.
//   - The PNG sits in a fresh directory, mode 0700 while it exists. Both the
//     PNG and its directory are removed before the script exits.
//   - A failure prints plain text and opens nothing.
//   - With --native (given after the device name) the URL is
//     manifestledger://sync#k=<key> in place of the Pages URL. Nothing else
//     changes: the same Keychain read, the same open or QR path, the same cleanup.
//   - --native with a Keychain key outside KEY_RE is refused before any open or
//     QR. KEY_RE is imported from src/sync-rules.mjs, never copied.
//   - An unknown flag exits non-zero before any Keychain read.
//   - --native before the device name (reversed order) is refused before any
//     Keychain read.
//   - --native accepts a key with each printable ASCII character exactly when
//     KEY_RE accepts it (a sweep over all 95 characters, not a substring check).
//
// Every case is gated on the script file existing, so a missing script fails
// each case, not just the ones that need it.

import {
  mkdtempSync,
  mkdirSync,
  writeFileSync,
  chmodSync,
  readFileSync,
  existsSync,
  rmSync,
} from "node:fs";
import { tmpdir } from "node:os";
import { join, dirname, resolve } from "node:path";
import { spawn, spawnSync } from "node:child_process";
import { fileURLToPath } from "node:url";
import { buildSync } from "esbuild";
import { KEY_RE } from "../src/sync-rules.mjs";
import { failLine } from "./fail-line.mjs";

const REPO = resolve(dirname(fileURLToPath(import.meta.url)), "..");
const SCRIPT = join(REPO, "scripts", "send-key.mjs");
const SCRIPT_PRESENT = existsSync(SCRIPT);

const FAKE_KEY = "f4k3K3y0a1b2c3d4e5f60718293a4b5c6d";
const URL_WITH_KEY = `https://swlshiv.github.io/mailaudit/#k=${FAKE_KEY}`;
const NATIVE_URL = `manifestledger://sync#k=${FAKE_KEY}`;
const LEAK_TOKENS = [FAKE_KEY, FAKE_KEY.slice(0, 8), FAKE_KEY.slice(-8), URL_WITH_KEY, NATIVE_URL];
const BAD_KEY = "bad key/x"; // fails KEY_RE: a space and a slash
const ACCOUNTS = { mac: "macbook", iphone: "iphone" };

let failures = 0;
let checks = 0;
function expect(label, cond) {
  checks++;
  if (SCRIPT_PRESENT && cond) {
    console.log(`ok   ${label}`);
  } else {
    failures++;
    const why = SCRIPT_PRESENT ? "" : " (scripts/send-key.mjs is missing)";
    console.log(`FAIL ${label}${why}`);
  }
}

const FAKE_SECURITY = String.raw`#!/bin/sh
printf '%s\n' "$*" >> "$FAKE_LOG_DIR/security.log"
if [ -n "$FAKE_SECURITY_FAIL" ]; then
  echo "security: The specified item could not be found in the keychain." >&2
  exit 44
fi
printf '%s\n' "${FAKE_KEY}"
`;

const FAKE_OPEN = String.raw`#!/bin/sh
printf '%s\n' "$*" >> "$FAKE_LOG_DIR/open.log"
for a in "$@"; do
  case "$a" in
    *.png)
      if [ -f "$a" ]; then e=yes; else e=no; fi
      d=$(dirname "$a")
      m=$(stat -c %a "$d" 2>/dev/null || stat -f %Lp "$d")
      printf '%s\t%s\t%s\n' "$a" "$e" "$m" >> "$FAKE_LOG_DIR/open-png.log"
      ;;
  esac
done
`;

const FAKE_OSASCRIPT = String.raw`#!/bin/sh
printf '%s\n' "$*" >> "$FAKE_LOG_DIR/osascript.log"
for a in "$@"; do
  case "$a" in
    *.png) printf 'PNGSTUB' > "$a" ;;
  esac
done
`;

// The sweep's security fake prints whatever key the case sets in FAKE_PRINTED_KEY,
// so a key can hold any printable character, quotes included.
const FAKE_SECURITY_ENV = String.raw`#!/bin/sh
printf '%s\n' "$*" >> "$FAKE_LOG_DIR/security.log"
printf '%s\n' "$FAKE_PRINTED_KEY"
`;

function writeFake(dir, name, body) {
  const p = join(dir, name);
  writeFileSync(p, body);
  chmodSync(p, 0o755);
}

function sandbox() {
  const root = mkdtempSync(join(tmpdir(), "send-key-test-"));
  const sb = {
    root,
    bin: join(root, "bin"),
    tmp: join(root, "tmp"),
    logs: join(root, "logs"),
  };
  for (const d of [sb.bin, sb.tmp, sb.logs]) mkdirSync(d);
  writeFake(sb.bin, "security", FAKE_SECURITY);
  writeFake(sb.bin, "open", FAKE_OPEN);
  writeFake(sb.bin, "osascript", FAKE_OSASCRIPT);
  return sb;
}

function cleanup(sb) {
  rmSync(sb.root, { recursive: true, force: true });
}

function readLog(sb, name) {
  const p = join(sb.logs, name);
  return existsSync(p) ? readFileSync(p, "utf8") : null;
}

function run(sb, args, { stdin = "\n", securityFails = false, extraEnv = {} } = {}) {
  const r = spawnSync(process.execPath, [SCRIPT, ...args], {
    cwd: REPO,
    input: stdin,
    encoding: "utf8",
    timeout: 20000,
    env: {
      ...process.env,
      PATH: `${sb.bin}:${process.env.PATH}`,
      TMPDIR: sb.tmp,
      FAKE_LOG_DIR: sb.logs,
      FAKE_SECURITY_FAIL: securityFails ? "1" : "",
      ...extraEnv,
    },
  });
  return {
    status: r.status,
    timedOut: r.signal !== null,
    out: r.stdout ?? "",
    err: r.stderr ?? "",
  };
}

const securityLine = (account) =>
  `find-generic-password -s mailaudit-sync -a ${account} -w\n`;
const leaks = (text) => LEAK_TOKENS.some((t) => text.includes(t));
const plainMessage = (err) =>
  err.trim().length > 0 && !/^\s+at /m.test(err) && !/ERR_/.test(err);

// mac: one Keychain read, one open of the URL with its fragment, no QR.
{
  const sb = sandbox();
  try {
    const r = run(sb, ["mac"]);
    expect("mac: exits 0", r.status === 0 && !r.timedOut);
    expect(
      "mac: security read is exact argv (-s mailaudit-sync -a macbook -w)",
      readLog(sb, "security.log") === securityLine(ACCOUNTS.mac)
    );
    expect(
      "mac: open got exactly the URL with the fragment",
      readLog(sb, "open.log") === `${URL_WITH_KEY}\n`
    );
    expect("mac: no QR drawn", readLog(sb, "osascript.log") === null);
    expect("mac: no key bytes in stdout or stderr", !leaks(r.out + r.err));
  } finally {
    cleanup(sb);
  }
}

// iphone: one QR PNG, drawn by osascript, shown by open, then removed with its
// directory after exit.
{
  const sb = sandbox();
  try {
    const r = run(sb, ["iphone"]);
    expect("iphone: exits 0", r.status === 0 && !r.timedOut);
    expect(
      "iphone: security read is exact argv (-a iphone)",
      readLog(sb, "security.log") === securityLine(ACCOUNTS.iphone)
    );
    expect(
      "iphone: osascript drew the QR of the URL with the fragment",
      (readLog(sb, "osascript.log") ?? "").includes(URL_WITH_KEY)
    );
    const rows = (readLog(sb, "open-png.log") ?? "").split("\n").filter((l) => l !== "");
    expect("iphone: open got exactly one PNG argv", rows.length === 1);
    const [png, existed, mode] = (rows[0] ?? "").split("\t");
    expect("iphone: the PNG existed when open ran", existed === "yes");
    expect("iphone: its directory was mode 700 while the PNG existed", mode === "700");
    expect(
      "iphone: the PNG sits in a fresh directory, not the TMPDIR root",
      Boolean(png) && dirname(png) !== sb.tmp
    );
    expect("iphone: open was given the PNG path alone", readLog(sb, "open.log") === `${png}\n`);
    expect("iphone: PNG gone after exit", Boolean(png) && !existsSync(png));
    expect(
      "iphone: PNG directory gone after exit",
      Boolean(png) && !existsSync(dirname(png))
    );
    expect("iphone: no key bytes in stdout or stderr", !leaks(r.out + r.err));
  } finally {
    cleanup(sb);
  }
}

// An unknown device name exits non-zero before any Keychain read.
{
  const sb = sandbox();
  try {
    const r = run(sb, ["laptop"]);
    expect("unknown device: exits non-zero", r.status !== 0 && !r.timedOut);
    expect("unknown device: security never called", readLog(sb, "security.log") === null);
    expect(
      "unknown device: nothing opened or drawn",
      readLog(sb, "open.log") === null && readLog(sb, "osascript.log") === null
    );
    expect("unknown device: plain message on stderr", plainMessage(r.err));
  } finally {
    cleanup(sb);
  }
}

// A failing Keychain read exits non-zero with a plain message, and nothing is
// opened or drawn. Each device gets its own sandbox.
for (const dev of ["mac", "iphone"]) {
  const sb = sandbox();
  try {
    const r = run(sb, [dev], { securityFails: true });
    expect(
      `${dev}, security fails: security was called with the device's account`,
      readLog(sb, "security.log") === securityLine(ACCOUNTS[dev])
    );
    expect(`${dev}, security fails: exits non-zero`, r.status !== 0 && !r.timedOut);
    expect(`${dev}, security fails: plain message on stderr`, plainMessage(r.err));
    expect(`${dev}, security fails: nothing opened`, readLog(sb, "open.log") === null);
    expect(`${dev}, security fails: no QR drawn`, readLog(sb, "osascript.log") === null);
    expect(`${dev}, security fails: no key bytes in stdout or stderr`, !leaks(r.out + r.err));
  } finally {
    cleanup(sb);
  }
}

// Runs the script with a pipe for stdin, and sends SIGINT once the script has
// printed its "press Enter" line, which comes after the fake open has run. The
// script is then waiting on stdin, so the signal lands in the Enter wait.
function runThenInterrupt(sb, args) {
  return new Promise((resolve) => {
    const child = spawn(process.execPath, [SCRIPT, ...args], {
      cwd: REPO,
      env: {
        ...process.env,
        PATH: `${sb.bin}:${process.env.PATH}`,
        TMPDIR: sb.tmp,
        FAKE_LOG_DIR: sb.logs,
        FAKE_SECURITY_FAIL: "",
      },
    });
    let out = "";
    let err = "";
    let sent = false;
    child.stdout.on("data", (d) => {
      out += d;
      if (!sent && /press Enter/.test(out)) {
        sent = true;
        child.kill("SIGINT");
      }
    });
    child.stderr.on("data", (d) => {
      err += d;
    });
    const guard = setTimeout(() => child.kill("SIGKILL"), 20000); // time-pinned-ok: a hang guard, cleared when the child closes
    child.on("close", (status, signal) => {
      clearTimeout(guard);
      resolve({ status, signal, out, err });
    });
  });
}

// iphone, SIGINT during the Enter wait: the PNG and its directory must still go.
{
  const sb = sandbox();
  try {
    const r = await runThenInterrupt(sb, ["iphone"]);
    const rows = (readLog(sb, "open-png.log") ?? "").split("\n").filter((l) => l !== "");
    const [png] = (rows[0] ?? "").split("\t");
    expect("iphone, SIGINT: open ran, so the PNG was shown", rows.length === 1 && Boolean(png));
    expect("iphone, SIGINT: PNG gone after the signal", Boolean(png) && !existsSync(png));
    expect(
      "iphone, SIGINT: PNG directory gone after the signal",
      Boolean(png) && !existsSync(dirname(png))
    );
    expect("iphone, SIGINT: no key bytes in stdout or stderr", !leaks(r.out + r.err));
  } finally {
    cleanup(sb);
  }
}

// --native, mac: the same Keychain read as without the flag. Only the URL changes.
{
  const sb = sandbox();
  try {
    const r = run(sb, ["mac", "--native"]);
    expect("mac --native: exits 0", r.status === 0 && !r.timedOut);
    expect(
      "mac --native: security read is the same argv (-a macbook)",
      readLog(sb, "security.log") === securityLine(ACCOUNTS.mac)
    );
    expect(
      "mac --native: open got exactly the native URL",
      readLog(sb, "open.log") === `${NATIVE_URL}\n`
    );
    expect("mac --native: no QR drawn", readLog(sb, "osascript.log") === null);
    expect("mac --native: no key bytes in stdout or stderr", !leaks(r.out + r.err));
  } finally {
    cleanup(sb);
  }
}

// --native, iphone: the QR holds the native URL. The PNG cleanup is unchanged.
{
  const sb = sandbox();
  try {
    const r = run(sb, ["iphone", "--native"]);
    expect("iphone --native: exits 0", r.status === 0 && !r.timedOut);
    expect(
      "iphone --native: security read is the same argv (-a iphone)",
      readLog(sb, "security.log") === securityLine(ACCOUNTS.iphone)
    );
    const drawn = readLog(sb, "osascript.log") ?? "";
    expect("iphone --native: osascript drew the native URL", drawn.includes(NATIVE_URL));
    expect("iphone --native: no Pages URL was drawn", !drawn.includes(URL_WITH_KEY));
    const rows = (readLog(sb, "open-png.log") ?? "").split("\n").filter((l) => l !== "");
    const [png, existed] = (rows[0] ?? "").split("\t");
    expect(
      "iphone --native: open got exactly one PNG, and it existed",
      rows.length === 1 && existed === "yes"
    );
    expect(
      "iphone --native: PNG and its directory gone after exit",
      Boolean(png) && !existsSync(png) && !existsSync(dirname(png))
    );
    expect("iphone --native: no key bytes in stdout or stderr", !leaks(r.out + r.err));
  } finally {
    cleanup(sb);
  }
}

// An unknown flag exits non-zero before any Keychain read.
{
  const sb = sandbox();
  try {
    const r = run(sb, ["mac", "--nativ"]);
    expect("unknown flag: exits non-zero", r.status !== 0 && !r.timedOut);
    expect("unknown flag: security never called", readLog(sb, "security.log") === null);
    expect(
      "unknown flag: nothing opened or drawn",
      readLog(sb, "open.log") === null && readLog(sb, "osascript.log") === null
    );
    expect("unknown flag: plain message on stderr", plainMessage(r.err));
  } finally {
    cleanup(sb);
  }
}

// --native with a Keychain key outside KEY_RE: refused before any open or QR.
// This security fake prints BAD_KEY and logs its argv like the usual fake.
function runWithKeychainKey(sb, args, printed) {
  writeFake(
    sb.bin,
    "security",
    `#!/bin/sh\nprintf '%s\\n' "$*" >> "$FAKE_LOG_DIR/security.log"\nprintf '%s\\n' '${printed}'\n`
  );
  return run(sb, args);
}
for (const dev of ["mac", "iphone"]) {
  const sb = sandbox();
  try {
    const r = runWithKeychainKey(sb, [dev, "--native"], BAD_KEY);
    expect(`${dev} --native, bad Keychain key: exits non-zero`, r.status !== 0 && !r.timedOut);
    expect(`${dev} --native, bad Keychain key: plain message on stderr`, plainMessage(r.err));
    expect(`${dev} --native, bad Keychain key: nothing opened`, readLog(sb, "open.log") === null);
    expect(`${dev} --native, bad Keychain key: no QR drawn`, readLog(sb, "osascript.log") === null);
    expect(
      `${dev} --native, bad Keychain key: the bad key is not echoed`,
      !(r.out + r.err).includes(BAD_KEY)
    );
  } finally {
    cleanup(sb);
  }
}

// Reversed order, --native before the device: refused before any Keychain read.
for (const args of [["--native", "mac"], ["--native", "iphone"]]) {
  const sb = sandbox();
  const label = args.join(" ");
  try {
    const r = run(sb, args);
    expect(`${label}: exits non-zero`, r.status !== 0 && !r.timedOut);
    expect(`${label}: security never called`, readLog(sb, "security.log") === null);
    expect(
      `${label}: nothing opened or drawn`,
      readLog(sb, "open.log") === null && readLog(sb, "osascript.log") === null
    );
    expect(`${label}: plain message on stderr`, plainMessage(r.err));
  } finally {
    cleanup(sb);
  }
}

// Behaviour sweep. For every printable ASCII character c, a key "a<c>b" must be
// accepted by --native exactly when KEY_RE accepts it. The sweep takes an accepts
// function, so the same comparison runs on the real script and on a self-case.
const PRINTABLE = Array.from({ length: 0x7e - 0x20 + 1 }, (_, i) => String.fromCharCode(0x20 + i));

function alphabetMismatches(accepts) {
  return PRINTABLE.filter((c) => {
    const key = `a${c}b`;
    return accepts(key) !== KEY_RE.test(key);
  });
}

// Runs the real script with --native and a Keychain key of the given value. The
// key is accepted when the script opens the native URL with that key and exits 0.
function scriptAccepts(key) {
  const sb = sandbox();
  try {
    writeFake(sb.bin, "security", FAKE_SECURITY_ENV);
    const r = run(sb, ["mac", "--native"], { extraEnv: { FAKE_PRINTED_KEY: key } });
    return r.status === 0 && readLog(sb, "open.log") === `manifestledger://sync#k=${key}\n`;
  } finally {
    cleanup(sb);
  }
}

// Self-case: a reordered copy of the alphabet agrees with KEY_RE, and the same
// copy with one character changed is caught by the sweep.
const REORDERED = /^[0-9A-Za-z_-]+$/;
const REORDERED_ONE_CHANGED = /^[0-9A-Za-z_+]+$/;
selfCheck(
  "sweep: a reordered copy of the alphabet agrees with KEY_RE",
  alphabetMismatches((k) => REORDERED.test(k)).length === 0
);
selfCheck(
  "sweep: a reordered copy with one character changed fails (+ and - differ)",
  alphabetMismatches((k) => REORDERED_ONE_CHANGED.test(k)).join("") === "+-"
);

{
  const mismatches = alphabetMismatches(scriptAccepts);
  if (mismatches.length > 0) {
    console.log(`     mismatched characters: ${JSON.stringify(mismatches)}`);
  }
  expect(
    "send-key --native accepts a key with each printable ASCII character exactly when KEY_RE does",
    mismatches.length === 0
  );
}

// The import check parses the source with esbuild's JS parser. It bundles with every
// import external, so the parser counts real import statements only. Comments,
// string literals and template literals never count. The printed import clauses
// are then matched by line, and their count must equal the parser's count, so a
// line that only looks like an import cannot satisfy the check.
const SYNC_RULES = "../src/sync-rules.mjs";
const SYNC_RULES_CLAUSE =
  /^import\s*\{([^}]*)\}\s*from\s*"\.\.\/src\/sync-rules\.mjs";$/gm;

function probe(source) {
  const r = buildSync({
    stdin: { contents: source, loader: "js", sourcefile: "probe.mjs" },
    bundle: true,
    external: ["*"],
    format: "esm",
    write: false,
    metafile: true,
    logLevel: "silent",
  });
  const parsed = Object.values(r.metafile.inputs)
    .flatMap((input) => input.imports)
    .filter((imp) => imp.kind === "import-statement" && imp.path === SYNC_RULES).length;
  const clauses = [...r.outputFiles[0].text.matchAll(SYNC_RULES_CLAUSE)];
  const namesKeyRe = clauses.some((m) =>
    m[1].split(",").map((s) => s.trim()).includes("KEY_RE")
  );
  return {
    text: r.outputFiles[0].text,
    importsKeyRe: parsed === clauses.length && parsed > 0 && namesKeyRe,
  };
}

function selfCheck(label, cond) {
  checks++;
  if (cond) {
    console.log(`ok   ${label}`);
  } else {
    failures++;
    console.log(`FAIL ${label}`);
  }
}

// The checker's own cases. The fixtures hold a comment opener inside a string,
// a multi-line template literal that holds an import line, and a lone quote in
// a comment or a string.
const REAL_IMPORT = `import { KEY_RE } from "../src/sync-rules.mjs";\n`;
selfCheck("checker: a real import passes", probe(REAL_IMPORT).importsKeyRe);
selfCheck(
  "checker: a line-commented import fails",
  !probe(`// ${REAL_IMPORT}const x = 1;\n`).importsKeyRe
);
selfCheck(
  "checker: a block-commented import fails",
  !probe(`/* ${REAL_IMPORT} */\nconst x = 1;\n`).importsKeyRe
);
selfCheck(
  "checker: a comment opener inside a string does not hide a real import",
  probe(`const s = "// not a comment";\n${REAL_IMPORT}`).importsKeyRe
);
selfCheck(
  "checker: a block opener inside a string does not hide a real import",
  probe(`const s = "/* not a comment";\n${REAL_IMPORT}`).importsKeyRe
);
selfCheck(
  "checker: an import line inside a multi-line template literal fails",
  !probe("const t = `\n" + REAL_IMPORT + "`;\n").importsKeyRe
);
selfCheck(
  "checker: a lone quote in a comment does not break a real import",
  probe(`// Don't stop here\n${REAL_IMPORT}`).importsKeyRe
);
selfCheck(
  "checker: a lone quote in a string does not break a real import",
  probe(`const d = "Don't";\n${REAL_IMPORT}`).importsKeyRe
);
selfCheck(
  "checker: a copied KEY_RE with no import fails",
  !probe("const KEY_RE = /^[A-Za-z0-9_-]+$/;\n").importsKeyRe
);

// The real script, then the real script with its KEY_RE import commented out. The
// commented copy must fail, so the check is not reading the text of the import.
{
  const src = SCRIPT_PRESENT ? readFileSync(SCRIPT, "utf8") : "";
  const commented = src.replace(
    /^(import \{ KEY_RE \} from "\.\.\/src\/sync-rules\.mjs";)$/m,
    "// $1"
  );
  expect("script imports KEY_RE from src/sync-rules.mjs", probe(src).importsKeyRe);
  expect(
    "script with its KEY_RE import commented out fails the import check",
    commented !== src && !probe(commented).importsKeyRe
  );
}

if (failures > 0) {
  console.log(failLine(failures, checks));
  process.exit(1);
}
console.log("\nall send-key checks pass");
