// The tools run by hand, each run for real on a copy or against a stubbed network: the photo copy into the
// Worker, the preview server, and the two icon exports.
// reads: scripts/copy-photos-to-worker.mjs dev-server.mjs extension/build-icons.mjs icon/gen-icon.py icon/apple-touch-icon.svg favicon.svg
//
// Run: node test/hand-tools.test.mjs
import { spawn, spawnSync } from "node:child_process";
import { copyFileSync, mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { request } from "node:http";
import { createServer } from "node:net";
import { join } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import { check, done } from "./expect.mjs";
import { failLine } from "./fail-line.mjs";
import { tempDir } from "./run-folder.mjs";

const root = fileURLToPath(new URL("..", import.meta.url));
const ended = (run) => run.error ? `did not run: ${run.error.message}` : `exit ${run.status}: ${run.stdout}${run.stderr}`;
const copyInto = (dir, ...paths) => {
  for (const p of paths) {
    mkdirSync(join(dir, p, ".."), { recursive: true });
    copyFileSync(join(root, p), join(dir, p));
  }
};

/* ---------- scripts/copy-photos-to-worker.mjs ---------- */

const TOKEN = "ghp_fakeTokenForTests";
const KEY = "fake-device-key";
const WORKER = "http://worker.invalid";
// Replaces fetch before the script loads, so no call leaves the process. It logs each call to STUB_LOG.
const FETCH_STUB = `
import { appendFileSync } from "node:fs";
const s = JSON.parse(process.env.STUB_SCENARIO);
globalThis.fetch = async (url, init = {}) => {
  const method = init.method || "GET";
  const body = init.body ? Buffer.from(init.body).toString("utf8") : null;
  appendFileSync(process.env.STUB_LOG, JSON.stringify({ url, method, headers: init.headers, body }) + "\\n");
  const res = (status, value, bytes) => ({ ok: status < 300, status, json: async () => value,
    arrayBuffer: async () => new TextEncoder().encode(bytes).buffer });
  if (url.includes("/git/trees/")) return res(s.listing ?? 200, { truncated: !!s.truncated, tree: s.tree });
  if (url === "${WORKER}/photos") return res(s.held ?? 200, { ids: s.ids });
  if (url.startsWith("https://api.github.com/")) return res(200, null, "bytes of " + url.split("/").pop().split("?")[0]);
  if (url.startsWith("${WORKER}/photos/") && method === "POST") return res(s.put ?? 201, {});
  throw new Error("unexpected call " + method + " " + url);
};
`;
const blob = (path, size = 10) => ({ type: "blob", path, size });
const TREE = [blob("pho-held.jpg"), blob("pho-new.jpg"), blob("pho-shot.png"), blob("README.md"),
  { type: "tree", path: "pho-dir.jpg" }];

function copyRun(args, scenario = {}) {
  const dir = tempDir("copy");
  const stub = join(dir, "stub.mjs");
  const log = join(dir, "calls");
  writeFileSync(stub, FETCH_STUB);
  writeFileSync(log, "");
  const run = spawnSync(process.execPath, ["--import", pathToFileURL(stub).href, join(root, "scripts/copy-photos-to-worker.mjs"), ...args], {
    encoding: "utf8", timeout: 120000,
    env: { PATH: process.env.PATH, GITHUB_TOKEN: TOKEN, WORKER_KEY: KEY, WORKER_URL: `${WORKER}/`, STUB_LOG: log,
      STUB_SCENARIO: JSON.stringify({ tree: TREE, ids: ["pho-held.jpg"], ...scenario }) },
  });
  const calls = readFileSync(log, "utf8").split("\n").filter(Boolean).map((l) => JSON.parse(l));
  return { run, calls, writes: calls.filter((c) => c.method !== "GET") };
}

await check("the photo copy writes nothing without --apply, and names what it would copy", () => {
  const { run, writes } = copyRun([]);
  if (run.status !== 0) return ended(run);
  if (writes.length) return `a dry run wrote: ${writes.map((c) => c.url).join(", ")}`;
  const would = run.stdout.split("\n").filter((l) => l.startsWith("would copy ")).map((l) => l.split(" ")[2]);
  return would.join() !== "pho-new.jpg,pho-shot.png" && `would copy ${would.join()}`;
});

await check("the photo copy with --apply posts each missing photo, with its own bytes and type", () => {
  const { run, writes } = copyRun(["--apply"]);
  if (run.status !== 0) return ended(run);
  const got = writes.map((c) => `${c.method} ${c.url} ${c.headers["Content-Type"]} ${c.body}`);
  const want = [`POST ${WORKER}/photos/pho-new.jpg image/jpeg bytes of pho-new.jpg`, `POST ${WORKER}/photos/pho-shot.png image/png bytes of pho-shot.png`];
  return got.join("\n") !== want.join("\n") && `writes:\n${got.join("\n")}`;
});

await check("the photo copy sends the token to GitHub only and the key to the Worker only, and prints neither", () => {
  const { run, calls } = copyRun(["--apply"]);
  const wrong = calls.filter((c) => c.headers.Authorization !== `Bearer ${c.url.startsWith(`${WORKER}/`) ? KEY : TOKEN}`);
  if (wrong.length) return `the wrong credential on: ${wrong.map((c) => c.url).join(", ")}`;
  const out = run.stdout + run.stderr;
  return (out.includes(TOKEN) || out.includes(KEY)) && "a credential is printed";
});

await check("the photo copy exits 1 when a photo fails: too large for the Worker, or the Worker refuses it", () => {
  const big = copyRun(["--apply"], { tree: [blob("pho-big.jpg", 1_900_001)] });
  if (big.writes.length) return "an oversize photo was posted";
  if (big.run.status !== 1) return `oversize: ${ended(big.run)}`;
  const refused = copyRun(["--apply"], { put: 500 });
  if (refused.run.status !== 1) return `refused write: ${ended(refused.run)}`;
  return !/failed 2/.test(refused.run.stdout) && `the refused writes are not counted:\n${refused.run.stdout}`;
});

await check("the photo copy writes nothing on a mistyped flag, a failed listing or a truncated one", () => {
  const cases = [["--aply", {}], ["--apply", { listing: 404 }], ["--apply", { held: 401 }], ["--apply", { truncated: true }]];
  const bad = cases.filter(([arg, scenario]) => {
    const { run, writes } = copyRun([arg], scenario);
    return run.status !== 1 || writes.length;
  });
  return bad.length && `wrote or did not exit 1: ${JSON.stringify(bad)}`;
});

/* ---------- dev-server.mjs ---------- */

const freePort = () => new Promise((resolve) => {
  const s = createServer().listen(0, () => {
    const { port } = s.address();
    s.close(() => resolve(port));
  });
});
// The path goes on the wire as written; fetch() would normalize parts of it.
const get = (port, path) => new Promise((resolve, reject) => {
  const req = request({ host: "localhost", port, path, timeout: 30000 }, (res) => {
    let body = "";
    res.on("data", (c) => (body += c));
    res.on("end", () => resolve({ status: res.statusCode, headers: res.headers, body }));
  });
  req.on("timeout", () => req.destroy(new Error("no reply")));
  req.on("error", reject);
  req.end();
});

// Loaded into the server's process: it writes the address the server is bound to, which holds on a host with any
// set of network interfaces.
const ADDRESS_HOOK = `
import { writeFileSync } from "node:fs";
import { Server } from "node:net";
const listen = Server.prototype.listen;
Server.prototype.listen = function (...args) {
  this.once("listening", () => writeFileSync(process.env.ADDRESS_FILE, this.address().address));
  return listen.apply(this, args);
};
`;

// A served folder `site` beside a file outside it and a sibling folder whose name starts with `site`.
async function withServer(use) {
  const dir = tempDir("serve");
  const site = join(dir, "site");
  mkdirSync(join(dir, "site-private"), { recursive: true });
  copyInto(site, "dev-server.mjs");
  writeFileSync(join(site, "index.html"), "the page");
  writeFileSync(join(site, "a.js"), "code");
  writeFileSync(join(dir, "outside.txt"), "outside");
  writeFileSync(join(dir, "site-private", "secret.txt"), "sibling secret");
  const port = await freePort();
  const hook = join(dir, "hook.mjs");
  const addressFile = join(dir, "address");
  writeFileSync(hook, ADDRESS_HOOK);
  const child = spawn(process.execPath, ["--import", pathToFileURL(hook).href, join(site, "dev-server.mjs"), String(port)],
    { stdio: ["ignore", "pipe", "ignore"], env: { ...process.env, ADDRESS_FILE: addressFile } });
  try {
    await new Promise((resolve, reject) => {
      child.stdout.once("data", resolve);
      child.once("exit", (code) => reject(new Error(`the server exited ${code}`)));
    });
    return await use(port, () => readFileSync(addressFile, "utf8"));
  } finally {
    child.kill();
  }
}

await check("the preview server serves the built page and its files uncached, and 404s a missing one", () =>
  withServer(async (port) => {
    const page = await get(port, "/?v=1");
    if (page.status !== 200 || page.body !== "the page") return `/: ${page.status} ${page.body}`;
    if (page.headers["cache-control"] !== "no-store") return "the page may be cached, so a rebuild would not show";
    const js = await get(port, "/a.js");
    if (!js.headers["content-type"].startsWith("text/javascript")) return `a.js is ${js.headers["content-type"]}`;
    const missing = await get(port, "/none");
    return missing.status !== 404 && `missing file: ${missing.status}`;
  }));

await check("the preview server listens on loopback only, so no other device reads the checkout", () =>
  withServer(async (port, address) => address() !== "127.0.0.1" && `it listens on ${address()}`));

await check("the preview server refuses a path that climbs above its folder", () =>
  withServer(async (port) => {
    const res = await get(port, "/..%2foutside.txt");
    return (res.status !== 403 || res.body.includes("outside")) && `${res.status} ${res.body}`;
  }));

await check("the preview server refuses a sibling folder whose name starts with its folder's name", () =>
  withServer(async (port) => {
    const res = await get(port, "/..%2fsite-private%2fsecret.txt");
    return res.body.includes("sibling secret") && `served a file outside its folder: ${res.status}`;
  }));

await check("the preview server lives through a malformed percent escape", () =>
  withServer(async (port) => {
    await get(port, "/%").catch(() => {});
    const after = await get(port, "/").catch((e) => ({ status: e.message }));
    return after.status !== 200 && `the next request got: ${after.status}`;
  }));

/* ---------- icon/gen-icon.py and extension/build-icons.mjs ---------- */

await check("gen-icon.py writes the committed icon master and favicon, so a rerun changes no drawing", () => {
  const dir = tempDir("icon");
  copyInto(dir, "icon/gen-icon.py");
  const run = spawnSync("python3", ["-I", join(dir, "icon", "gen-icon.py")], { encoding: "utf8", timeout: 120000 });
  if (run.status !== 0) return ended(run);
  const differ = ["icon/apple-touch-icon.svg", "favicon.svg"].filter((p) => !readFileSync(join(dir, p)).equals(readFileSync(join(root, p))));
  return differ.length && `the script no longer draws: ${differ.join(", ")}`;
});

// A stand-in for playwright that logs what build-icons asks the browser to do. PNG bytes differ between
// Chromium builds, and the suite job has no browser.
const PLAYWRIGHT_STUB = `
import { appendFileSync } from "node:fs";
const log = (o) => appendFileSync(process.env.STUB_LOG, JSON.stringify(o) + "\\n");
export const chromium = { launch: async () => ({
  newPage: async ({ viewport }) => {
    let html;
    return { setContent: async (h) => { html = h; }, close: async () => {},
      screenshot: async (o) => log({ ...o, viewport, html }) };
  },
  close: async () => log({ closed: true }),
}) };
`;

await check("build-icons.mjs shoots the favicon drawing on a clear ground into the four icon files", () => {
  const dir = tempDir("icons");
  copyInto(dir, "extension/build-icons.mjs", "icon/gen-icon.py");
  const pkg = join(dir, "node_modules", "playwright");
  mkdirSync(pkg, { recursive: true });
  writeFileSync(join(pkg, "package.json"), '{"type":"module","exports":"./index.js"}');
  writeFileSync(join(pkg, "index.js"), PLAYWRIGHT_STUB);
  const log = join(dir, "calls");
  const run = spawnSync(process.execPath, [join(dir, "extension", "build-icons.mjs")], {
    encoding: "utf8", timeout: 120000, env: { PATH: process.env.PATH, STUB_LOG: log },
  });
  if (run.status !== 0) return ended(run);
  const calls = readFileSync(log, "utf8").split("\n").filter(Boolean).map((l) => JSON.parse(l));
  const shots = calls.filter((c) => c.path);
  const manifest = JSON.parse(readFileSync(join(root, "extension/manifest.json"), "utf8"));
  const named = Object.values(manifest.icons).sort();
  const written = shots.map((s) => s.path.replaceAll("\\", "/").split("/extension/")[1]).sort();
  if (written.join() !== named.join()) return `wrote ${written.join()}; the manifest names ${named.join()}`;
  const wrong = shots.filter((s) => {
    const size = Number(/icon-(\d+)\.png$/.exec(s.path)[1]);
    return s.viewport.width !== size || s.viewport.height !== size || !s.html.includes(`svg{display:block;width:${size}px;height:${size}px}`);
  });
  if (wrong.length) return `drawn at the wrong size: ${wrong.map((s) => s.path).join(", ")}`;
  if (shots.some((s) => s.omitBackground !== true || !s.html.includes("background:transparent"))) return "an icon has an opaque ground";
  if (shots.some((s) => !s.html.includes('viewBox="0 0 100 100"'))) return "an icon is not the favicon drawing";
  return !calls.some((c) => c.closed) && "the browser is left open";
});

done((failed, total) => failLine(failed, total));
