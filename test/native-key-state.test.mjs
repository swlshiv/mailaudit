// Invariant the-token-is-a-credential: no SwiftUI view state holds the device key. A Mirror scan cannot read live @State, so this reads the app's source. A
// view can get a key only from the Keychain or from the key link, so those two doors are checked.
// Run: npm run test:key-state. Exits 1 on any failure.
import { readFileSync, readdirSync } from "node:fs";
import { matchBrace, swiftCode } from "./swift-code.mjs";
import { failLine } from "./fail-line.mjs";

const read = (p) => readFileSync(new URL(`../${p}`, import.meta.url), "utf8");
const APP = "native/Manifest";
const KEY_STORE = "native/ManifestKit/Sources/ManifestKit/KeyStore.swift";

// The failures for one app file's source.
function appFile(name, src) {
  const code = swiftCode(src);
  const out = [];
  if (/@testable\s+import\s+ManifestKit/.test(code)) out.push(`${name}: @testable import opens KeyStore.key() to a view`);
  if (/\bSecItem\w+/.test(code)) out.push(`${name}: reads the Keychain itself`);
  for (const m of code.matchAll(/\.onOpenURL\b/g)) {
    const head = /^\s*\{\s*(\w+)\s+in\b/.exec(code.slice(m.index + m[0].length));
    if (!head) {
      out.push(`${name}: .onOpenURL must be a closure that names its URL`);
      continue;
    }
    const open = code.indexOf("{", m.index);
    const from = m.index + m[0].length + head[0].length;
    const to = matchBrace(code, open);
    // A string could carry the URL out by interpolation, which the blanked code hides.
    if (src.slice(from, to).replace(/\/\/.*$/gm, "").includes('"')) out.push(`${name}: .onOpenURL holds a string`);
    const rest = code.slice(from, to).replaceAll(new RegExp(`\\blinks\\.receive\\(\\s*${head[1]}\\s*\\)`, "g"), "");
    if (new RegExp(`\\b${head[1]}\\b`).test(rest)) out.push(`${name}: .onOpenURL uses the link beyond links.receive`);
  }
  return out;
}

// KeyStore.key() stays internal, so the compiler keeps every view away from the stored key.
function keyStore(src) {
  const m = /([^\n{};]*)\bfunc\s+key\s*\(\s*\)/.exec(swiftCode(src));
  if (!m) return ["KeyStore.swift: func key() not found"];
  return /\b(public|open|package)\b/.test(m[1]) ? ["KeyStore.key() is visible outside ManifestKit"] : [];
}

let failed = 0;
let total = 0;
const check = (name, got, want) => {
  const ok = got.length > 0 === want;
  total++;
  if (!ok) failed++;
  console.log(`${ok ? "ok  " : "FAIL"} ${name}${ok ? "" : `: ${got.join("; ") || "no failure raised"}`}`);
};

const link = (body) => `view.onOpenURL { url in\n  ${body}\n}`;
check("a link handed to the queue passes", appFile("t", link("// the key's link\n  Task { await links.receive(url) }")), false);
check("comment openers in a string pass", appFile("t", 'let a = "// /* # .onOpenURL"\nlet b = """\n  SecItemCopy /*\n  """\nText("Don\'t")'), false);
check("a link kept in @State fails", appFile("t", link("saved = url; Task { await links.receive(url) }")), true);
check("a link interpolated into a string fails", appFile("t", link('note = "\\(url)"')), true);
check("a function reference fails", appFile("t", "view.onOpenURL(perform: keep)"), true);
check("a Keychain read fails", appFile("t", "SecItemCopyMatching(q, &r)"), true);
check("a testable import fails", appFile("t", "@testable import ManifestKit"), true);
check("a public key() fails", keyStore("public func key() throws -> String? { nil }"), true);
check("an internal key() passes", keyStore("    func key() throws -> String? { nil }"), false);

const files = readdirSync(new URL(`../${APP}`, import.meta.url), { recursive: true }).filter((n) => n.endsWith(".swift"));
check(`the app's ${files.length} Swift files keep the key out of view state`, files.flatMap((n) => appFile(n, read(`${APP}/${n}`))), false);
check("KeyStore.key() is internal", keyStore(read(KEY_STORE)), false);
if (!files.some((n) => /\.onOpenURL\b/.test(swiftCode(read(`${APP}/${n}`))))) check("the app has a .onOpenURL to read", [], true);

if (failed) {
  console.log(failLine(failed, total));
  process.exitCode = 1;
} else console.log("native-key-state: all green");
