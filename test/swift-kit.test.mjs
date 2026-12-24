// The ManifestKit package. The first cases read the sources and run everywhere. `swift test` runs on a Mac.
// reads: native/ManifestKit/Package.swift native/ManifestKit/Sources/**/*.swift native/ManifestKit/Tests/**/*.swift
//
// Run: node test/swift-kit.test.mjs
import { spawnSync } from "node:child_process";
import { readdirSync, readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { check, done, skip } from "./expect.mjs";
import { swiftCode } from "./swift-code.mjs";

const root = fileURLToPath(new URL("..", import.meta.url));
const kit = "native/ManifestKit";
const swift = (dir) => readdirSync(`${root}${kit}/${dir}`, { recursive: true }).filter((f) => f.endsWith(".swift"));
const code = (path) => swiftCode(readFileSync(`${root}${kit}/${path}`, "utf8"));

await check("each *Tests.swift file holds a test", () => {
  const files = swift("Tests").filter((f) => f.endsWith("Tests.swift"));
  if (!files.length) return "no test file found";
  const empty = files.filter((f) => !/\bfunc\s+test\w*\s*\(|@Test\b/.test(code(`Tests/${f}`)));
  return empty.length && `holds no test: ${empty.join(", ")}`;
});

const label = "swift test runs more than zero tests and none fails";
const why = process.platform !== "darwin" ? "needs a Mac"
  : spawnSync("swift", ["--version"], { timeout: 60000 }).status !== 0 ? "no swift on this Mac" : null;
if (why) skip(label, why);
else {
  await check(label, () => {
    const run = spawnSync("swift", ["test", "--package-path", kit], { cwd: root, encoding: "utf8", timeout: 1800000, maxBuffer: 1 << 26 });
    const out = `${run.stdout}${run.stderr}`;
    if (run.status !== 0) return `swift test failed:\n${out.slice(-4000)}`;
    // XCTest prints "Executed N tests"; Swift Testing prints "Test run with N tests".
    const ran = [...out.matchAll(/(?:Executed|Test run with) (\d+) tests?/g)].map((m) => Number(m[1]));
    return !(Math.max(0, ...ran) > 0) && `swift test ran no test:\n${out.slice(-2000)}`;
  });
}
done();
