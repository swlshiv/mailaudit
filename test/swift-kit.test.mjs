// The ManifestKit package. The first cases read the sources and run everywhere. `swift test` runs on a Mac.
// reads: native/ManifestKit/Package.swift native/ManifestKit/Sources/**/*.swift native/ManifestKit/Tests/**/*.swift
//
// Run: node test/swift-kit.test.mjs
import { spawnSync } from "node:child_process";
import { readdirSync, readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { check, done, skip } from "./expect.mjs";
import { failLine } from "./fail-line.mjs";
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

// SwiftPM builds a target from the folder of its name, and passes over a Swift file outside each one.
await check("each target of Package.swift has Swift files, and each Swift file is in a target", () => {
  const manifest = readFileSync(`${root}${kit}/Package.swift`, "utf8");
  const folders = [...swiftCode(manifest).matchAll(/\.(target|testTarget)\(\s*name:/g)].map((m) => {
    const name = /^\s*"(\w+)"/.exec(manifest.slice(m.index + m[0].length))?.[1];
    return `${m[1] === "testTarget" ? "Tests" : "Sources"}/${name}/`;
  });
  if (!folders.length) return "Package.swift names no target";
  const files = ["Sources", "Tests"].flatMap((dir) => swift(dir).map((f) => `${dir}/${f.replaceAll("\\", "/")}`));
  const empty = folders.filter((d) => !files.some((f) => f.startsWith(d)));
  if (empty.length) return `a target with no Swift file: ${empty.join(", ")}`;
  const outside = files.filter((f) => !folders.some((d) => f.startsWith(d)));
  return outside.length && `in no target: ${outside.join(", ")}`;
});

const label = "swift test runs more than zero tests and none fails";
const why = process.platform !== "darwin" ? "needs a Mac"
  : spawnSync("swift", ["--version"], { timeout: 60000 }).error?.code === "ENOENT" ? "no swift on this Mac" : null;
if (why) skip(label, why);
else {
  await check(label, () => {
    const run = spawnSync("swift", ["test", "--package-path", kit], { cwd: root, encoding: "utf8", timeout: 1800000, maxBuffer: 1 << 26 });
    const out = `${run.error?.message ?? ""}${run.stdout}${run.stderr}`;
    if (run.status !== 0) return `swift test failed:\n${out.slice(-4000)}`;
    // XCTest prints "Executed N tests"; Swift Testing prints "Test run with N tests".
    const ran = [...out.matchAll(/(?:Executed|Test run with) (\d+) tests?/g)].map((m) => Number(m[1]));
    return !(Math.max(0, ...ran) > 0) && `swift test ran no test:\n${out.slice(-2000)}`;
  });
}
done((failed, total) => failLine(failed, total));
