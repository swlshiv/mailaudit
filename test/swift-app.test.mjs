// The app's Swift and its UI tests, read against native/project.yml. These cases run everywhere. The app and its
// UI tests compile only on a Mac with MANIFEST_APP_BUILD=1: xcodegen writes into native/, and the build is long.
// reads: native/project.yml native/Manifest/**/*.swift native/ManifestUITests/**/*.swift
//
// Run: node test/swift-app.test.mjs
import { spawnSync } from "node:child_process";
import { readdirSync, readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { check, done, skip } from "./expect.mjs";
import { failLine } from "./fail-line.mjs";
import { tempDir } from "./run-folder.mjs";
import { swiftCode } from "./swift-code.mjs";

const root = fileURLToPath(new URL("..", import.meta.url));
const read = (path) => readFileSync(`${root}native/${path}`, "utf8");
const code = (path) => swiftCode(read(path));
const swift = (dir) => readdirSync(`${root}native/${dir}`, { recursive: true }).filter((f) => f.endsWith(".swift")).map((f) => `${dir}/${f}`);

// The paths in one target's `sources:`, in the list form or the [a, b] form.
function sources(target) {
  const project = read("project.yml").replace(/(^|\s)#.*$/gm, "");
  const block = project.split(/^ {2}(?=\w+:$)/m).find((b) => b.startsWith(`${target}:`));
  const list = block?.match(/^ {4}sources:(.*(?:\n {6}.*)*)/m)?.[1] ?? "";
  return [...list.matchAll(/^ {6}- (?:path: )?([\w./-]+)\s*$|[[,]\s*([\w./-]+)/gm)].map((m) => m[1] ?? m[2]);
}
const outside = (files, target) => {
  const paths = sources(target);
  return files.filter((f) => !paths.some((p) => f === p || f.startsWith(`${p}/`)));
};

for (const [dir, target] of [["Manifest", "Manifest"], ["ManifestUITests", "ManifestUITests"]]) {
  await check(`each file of native/${dir} is in the sources of target ${target}`, () => {
    const files = swift(dir);
    if (!files.length) return "no Swift file found";
    const left = outside(files, target);
    return left.length && `not in the target: ${left.join(", ")}`;
  });
}

await check("the app has exactly one @main", () => {
  const mains = swift("Manifest").filter((f) => /^\s*@main\b/m.test(code(f)));
  return mains.length !== 1 && `@main files: ${mains.join(", ") || "none"}`;
});

await check("each *UITests.swift file holds a test", () => {
  const files = swift("ManifestUITests").filter((f) => f.endsWith("UITests.swift"));
  if (!files.length) return "no UI test file found";
  const empty = files.filter((f) => !/\bfunc\s+test\w*\s*\(/.test(code(f)));
  return empty.length && `holds no test: ${empty.join(", ")}`;
});

const label = "the app and its UI tests build for the iOS simulator";
if (process.platform !== "darwin" || process.env.MANIFEST_APP_BUILD !== "1") skip(label, "needs a Mac and MANIFEST_APP_BUILD=1");
else {
  await check(label, () => {
    const opts = { cwd: `${root}native`, encoding: "utf8", timeout: 1800000, maxBuffer: 1 << 28 };
    const gen = spawnSync("xcodegen", ["generate"], opts);
    if (gen.status !== 0) return `xcodegen failed: ${gen.error ?? gen.stderr}`;
    const run = spawnSync("xcodebuild", ["build-for-testing", "-project", "Manifest.xcodeproj", "-scheme", "Manifest",
      "-destination", "generic/platform=iOS Simulator", "-derivedDataPath", tempDir("derived"), "CODE_SIGNING_ALLOWED=NO"], opts);
    return run.status !== 0 && `xcodebuild failed:\n${run.error?.message ?? `${run.stdout}${run.stderr}`.slice(-4000)}`;
  });
}
done((failed, total) => failLine(failed, total));
