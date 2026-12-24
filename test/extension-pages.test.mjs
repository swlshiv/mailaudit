// The extension's two entry files, each run against a fake chrome: the service worker and the options page.
// reads: extension/*.mjs extension/*.html extension/manifest.json
//
// Run: node test/extension-pages.test.mjs
import { existsSync, readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { JSDOM } from "jsdom";
import { check, done } from "./expect.mjs";
import { failLine } from "./fail-line.mjs";

const dir = fileURLToPath(new URL("../extension/", import.meta.url));
const settle = () => new Promise((resolve) => setImmediate(resolve));

await check("every file the manifest names exists", () => {
  const m = JSON.parse(readFileSync(`${dir}manifest.json`, "utf8"));
  const names = [m.background.service_worker, m.options_ui.page, ...Object.values(m.icons), ...Object.values(m.action.default_icon)];
  const missing = names.filter((n) => !existsSync(`${dir}${n}`));
  return missing.length && `missing: ${missing.join(", ")}`;
});

// The service worker. `ask` sends it one message and gives its reply, or undefined when it takes none.
const saved = {};
let listener;
const event = { addListener() {} };
globalThis.chrome = {
  storage: {
    local: {
      get: async () => ({ ...saved }),
      set: async (o) => void Object.assign(saved, o),
      remove: async (k) => void delete saved[k],
    },
  },
  action: { setBadgeText: async () => {}, setBadgeBackgroundColor: async () => {}, setBadgeTextColor: async () => {}, setTitle: async () => {}, onClicked: event },
  tabs: { onUpdated: event, query: async () => [], sendMessage: async () => {} },
  scripting: {},
  runtime: {
    id: "own",
    sendMessage: async () => {},
    onMessage: { addListener: (f) => (listener = f) },
    onInstalled: event,
    onStartup: event,
  },
};
const ask = (msg, id = "own") => new Promise((resolve) => {
  if (!listener(msg, { id }, resolve)) resolve(undefined);
});

await check("the service worker keeps a saved key to itself", async () => {
  await import("../extension/background.mjs");
  const before = await ask({ type: "state" });
  if (before.hasKey !== false) return `a key before any was saved: ${JSON.stringify(before)}`;
  const reply = await ask({ type: "saveKey", key: "  secret-key  " });
  const state = await ask({ type: "state" });
  if (saved.key !== "secret-key") return `stored key: ${JSON.stringify(saved.key)}`;
  if (!state.hasKey) return "the state does not show the saved key";
  return JSON.stringify([reply, state]).includes("secret-key") && "a reply holds the key";
});

await check("the service worker answers no other extension", async () => {
  const reply = await ask({ type: "clearKey" }, "other");
  if (reply !== undefined) return `replied ${JSON.stringify(reply)}`;
  return saved.key !== "secret-key" && "another extension cleared the key";
});

await check("Pull Now with no store tab starts nothing", async () => {
  const reply = await ask({ type: "pull" });
  return reply?.reason !== "no-tab" && `replied ${JSON.stringify(reply)}`;
});

// The options page, drawn from a state with no key.
await check("the options page with no key says so and keeps Pull Now off", async () => {
  const page = new JSDOM(readFileSync(`${dir}options.html`, "utf8"));
  globalThis.document = page.window.document;
  globalThis.chrome = {
    runtime: {
      sendMessage: async (m) => (m.type === "state" ? { hasKey: false, pulling: false, run: null, failure: null, lastSuccessAt: null } : null),
      onMessage: event,
    },
    tabs: { create() {} },
  };
  await import("../extension/options.mjs");
  await settle();
  const $ = (id) => document.getElementById(id);
  const got = [$("key-state").textContent, $("pull").disabled, $("pull-text").textContent];
  const want = ["No key saved.", true, "Save a device key first."];
  return JSON.stringify(got) !== JSON.stringify(want) && `drew ${JSON.stringify(got)}`;
});
done((failed, total) => failLine(failed, total));
