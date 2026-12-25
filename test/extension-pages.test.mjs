// The extension's entry files, each run against a fake chrome: the service worker, the tab script it injects
// and the options page.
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

// The tab script, injected by the worker's own Pull Now, in a fake tab. The worker and the script share the
// message channel: the script's progress goes to the worker, and the worker's stop goes to the script.
const STORE = "https://store.tcgplayer.com";
const TAB = 7;
const FORM = '<form><input name="__RequestVerificationToken" value="t"><select name="DateRange"><option>Last 30 Days</option></select></form>';
const tabListeners = new Set();
const toWorker = listener;
let held, posted, stored, injected;

async function until(what, met) {
  for (let i = 0; i < 500; i++) {
    if (await met()) return;
    await settle();
  }
  throw new Error(`never happened: ${what}`);
}
const idle = () => until("the pull ends", async () => !(await ask({ type: "state" })).pulling);

/* Starts a pull whose order page 2 waits for held.release(), and returns once the script is on it. */
async function pullToPageTwo() {
  const { run } = await import("../extension/pull.entry.mjs");
  posted = 0;
  tabListeners.clear();
  held = null;
  stored = JSON.stringify(saved);
  globalThis.location = { origin: STORE };
  globalThis.DOMParser = new JSDOM("").window.DOMParser;
  globalThis.fetch = async (url, init) => {
    const reply = (text) => ({ ok: true, status: 200, url, text: async () => text, json: async () => JSON.parse(text) });
    if (new URL(url).origin !== STORE) {
      posted++;
      return reply('{"added":1,"orders":1,"items":1}');
    }
    const page = new URL(url).searchParams.get("PageNumber");
    if (page === "1") return reply(`${FORM}<div class="orderWrap">one</div>`);
    if (page !== "2") return reply(FORM);
    return new Promise((resolve, reject) => {
      held = { aborted: false, release: () => resolve(reply(`${FORM}<div class="orderWrap">two</div>`)) };
      init.signal.addEventListener("abort", () => {
        held.aborted = true;
        reject(new Error("aborted"));
      });
    });
  };
  chrome.tabs.query = async () => [{ id: TAB, status: "complete" }];
  chrome.tabs.sendMessage = async (_id, msg) => tabListeners.forEach((f) => f(msg));
  chrome.scripting.executeScript = async () => {
    injected = run();
    return [{ result: await injected }];
  };
  chrome.runtime.onMessage = { addListener: (f) => tabListeners.add(f), removeListener: (f) => tabListeners.delete(f) };
  chrome.runtime.getPlatformInfo = () => {};
  chrome.runtime.sendMessage = async (msg) => {
    if (msg.type === "progress") toWorker(msg, { id: "own", tab: { id: TAB } }, () => {});
  };
  const reply = await ask({ type: "pull" });
  if (!reply?.started) throw new Error(`the pull did not start: ${JSON.stringify(reply)}`);
  await until("the script asks for order page 2", () => held);
}

await check("a pull under way shows the order page the tab script is on", async () => {
  await pullToPageTwo();
  const during = await ask({ type: "state" });
  held.release();
  await idle();
  return (during.page !== 2 || !during.pulling) && `state during page 2: ${JSON.stringify(during)}`;
});

await check("the tab script stops listening once its read ends", async () => {
  await pullToPageTwo();
  const during = tabListeners.size;
  held.release();
  await injected;
  const after = tabListeners.size;
  await idle();
  return (during !== 1 || after !== 0) && `${during} listener(s) during the read, ${after} after it`;
});

await check("Stop ends the tab script's read, and nothing is sent or stored", async () => {
  await pullToPageTwo();
  const reply = await ask({ type: "stop" });
  const aborted = held.aborted;
  if (!aborted) held.release();
  const result = await injected;
  await idle();
  for (let i = 0; i < 20; i++) await settle();
  if (!reply?.stopped) return `stop replied ${JSON.stringify(reply)}`;
  if (!aborted || result.stopped !== true) return `the script went on reading, and returned ${JSON.stringify(result)}`;
  if (posted) return "the pages were sent to the server";
  return JSON.stringify(saved) !== stored && `the stored record changed: ${JSON.stringify(saved)}`;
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
