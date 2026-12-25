// The design pages under docs/design. A file a page links exists, and a page that says its colours come from
// shared/tokens.json holds those values.
// reads: docs/design/**/*.html docs/design/shots/** shared/tokens.json
//
// Run: node test/design-pages.test.mjs
import { existsSync, readdirSync, readFileSync } from "node:fs";
import { dirname, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { JSDOM } from "jsdom";
import { check, done } from "./expect.mjs";
import { failLine } from "./fail-line.mjs";

const root = fileURLToPath(new URL("..", import.meta.url));
const pages = readdirSync(`${root}docs/design`, { recursive: true }).filter((f) => f.endsWith(".html")).map((f) => `docs/design/${f}`);
const read = (path) => readFileSync(`${root}${path}`, "utf8");

// The local files a page's elements and styles name, read from the parsed page, so a comment names none. Script
// text builds its links at run time, so it is left out. A template's content is a fragment of its own.
function links(html) {
  const found = [];
  const walk = (node) => {
    for (const el of node.querySelectorAll("*")) {
      for (const { localName, value } of el.attributes) {
        if (localName === "src" || localName === "href") found.push(value);
      }
      const css = el.localName === "style" ? el.textContent : el.getAttribute("style") ?? "";
      for (const m of css.matchAll(/url\(\s*["']?([^"')\s]+)/g)) found.push(m[1]);
      if (el.localName === "template") walk(el.content);
    }
  };
  walk(new JSDOM(html).window.document);
  return found.map((l) => l.split(/[#?]/)[0]).filter((l) => l && !/^[a-z][\w+.-]*:|^\/\/|[${}+]/i.test(l));
}

// Every `--name: value` of a style sheet, with `dark` set when a selector or media query around it says dark.
// Comments and strings are matched in one pass, so a brace or comment opener inside either reads as text.
function declarations(css) {
  const out = [];
  const stack = [];
  let chunk = "";
  const flush = () => {
    const m = /^\s*--([\w-]+)\s*:\s*([\s\S]+?)\s*$/.exec(chunk);
    if (m) out.push({ name: m[1], value: m[2], dark: stack.some((s) => /dark/i.test(s.replace(/:not\([^)]*\)/g, ""))) });
    chunk = "";
  };
  for (const [t] of css.matchAll(/\/\*[\s\S]*?\*\/|"(?:[^"\\\n]|\\.)*"|'(?:[^'\\\n]|\\.)*'|[{};]|[^{};"'/]+|[\s\S]/g)) {
    if (t.startsWith("/*")) continue;
    if (t === "{") {
      stack.push(chunk);
      chunk = "";
    } else if (t === "}") {
      flush();
      stack.pop();
    } else if (t === ";") flush();
    else chunk += t;
  }
  return out;
}

const styles = (html) => [...html.matchAll(/<style[^>]*>([\s\S]*?)<\/style>/g)].map((m) => m[1]).join("\n");
const claims = (html) => /\/\*\s*(?:Tokens|Colours): shared\/tokens\.json/.test(styles(html));
const plain = (v) => v.toLowerCase().replace(/\s+/g, "");
// The pages drawn when green was #2E7A5E keep it. A newer page holds today's green.
const OLD_GREEN_MOCKUPS = [
  "cost-basis-directed-1", "cost-basis-directed-2", "cost-basis-informed-1", "date-and-stamp-editing-directed-1",
  "date-and-stamp-editing-directed-2", "date-and-stamp-editing-informed-1", "duo-poses-directed-1",
  "duo-poses-directed-2", "duo-poses-informed-1", "envelope-photos-directed-1", "envelope-photos-directed-2",
  "envelope-photos-informed-1", "failed-checkin-directed-1", "failed-checkin-directed-2",
  "failed-checkin-informed-1", "find-package-directed-1", "find-package-directed-2", "find-package-informed-1",
  "first-run-directed-1", "first-run-directed-2", "first-run-informed-1", "import-and-backup-directed-1",
  "import-and-backup-directed-2", "import-and-backup-informed-1", "large-text-directed-1",
  "large-text-directed-2", "large-text-informed-1", "lost-mail-warning-directed-1",
  "lost-mail-warning-directed-2", "lost-mail-warning-informed-1", "mail-day-flow-directed-1",
  "mail-day-flow-directed-2", "mail-day-flow-informed-1", "order-ids-directed-1", "order-ids-informed-1",
  "orders-job-directed-1", "orders-job-directed-2", "orders-job-informed-1", "panels-overlay-directed-1",
  "panels-overlay-directed-2", "panels-overlay-informed-1", "record-envelope-directed-1",
  "record-envelope-directed-2", "record-envelope-informed-1", "sync-trust-directed-1", "sync-trust-directed-2",
  "sync-trust-informed-1", "tracking-checker-directed-1", "tracking-checker-directed-2",
  "tracking-checker-informed-1", "undo-recent-directed-1", "undo-recent-directed-2",
].map((n) => `docs/design/design-churn/mockups/${n}.html`);
const OLD_GREEN_PAGES = new Set([...OLD_GREEN_MOCKUPS, ...[
  "duo-hand-gaps", "duo-hand-held-box", "duo-hand-notice-match", "duo-hand-post-sender", "duo-hand-tap-shift",
  "find-pill-packages-duo", "orphaned-composer-contrast", "orphaned-meta-line-wraps", "orphaned-photos",
  "panel-paper-fill", "showing-and-refocus",
].map((n) => `docs/design/${n}.html`)]);
const earlier = (page, name) => (name === "green" && OLD_GREEN_PAGES.has(page) ? ["#2e7a5e"] : []);

// The declarations that differ from the palette. A dark scope may hold the dark value or the light one (a device
// frame inside a dark page). A name with no dark token is not judged there.
function drift(css, tokens, page) {
  return declarations(css).filter(({ name, value, dark }) => {
    if (!(name in tokens) || !/^(#|rgb)/.test(value)) return false;
    const darkName = `dark${name[0].toUpperCase()}${name.slice(1)}`;
    if (dark && !(darkName in tokens)) return false;
    const want = [tokens[name], ...earlier(page, name), ...(dark ? [tokens[darkName]] : [])];
    return !want.some((w) => plain(w) === plain(value));
  });
}

for (const [page, want] of [["docs/design/orphaned-photos.html", 0], ["docs/design/a-new-page.html", 1]]) {
  await check(`colour reader: the old green ${want ? "fails on a page not named" : "holds on a named page"}`, () => {
    const got = drift(":root { --green: #2E7A5E; }", { green: "#2B7358" }, page).length;
    return got !== want && `expected ${want} differing, got ${got}`;
  });
}

const fixture = { card: "#111111", darkCard: "#222222" };
for (const [label, css, want] of [
  ["a comment opener in a string hides no later declaration", 'a::after { content: "/*"; } :root { --card: #999; }', 1],
  ["a lone quote in a comment hides no later declaration", "/* Don't */ :root { --card: #999; }", 1],
  ["a declaration in a comment is not read", "/* :root { --card: #999; } */", 0],
  ["a brace in a string opens no scope", 'a::after { content: "{"; } :root { --card: #222222; }', 1],
  ["a multi-line comment is not read", ":root {\n/*\n  --card: #999;\n*/\n --card: #111111; }", 0],
  ["the dark value holds in a dark media query", "@media (prefers-color-scheme: dark) { :root { --card: #222222; } }", 0],
  ["the dark value fails outside a dark scope", ':root:not([data-theme="dark"]) { --card: #222222 }', 1],
]) {
  await check(`colour reader: ${label}`, () => {
    const got = drift(css, fixture).length;
    return got !== want && `expected ${want} differing, got ${got}`;
  });
}

for (const [label, html, want] of [
  ["an upper-case script names its src and nothing in its text", '<SCRIPT SRC="a.js">const s = \'<img src="b.png">\';</SCRIPT ><img src="c.png">', ["a.js", "c.png"]],
  ["a comment names no link and hides none after it", '<!-- <img src="a.png"> <script> --!><img src="b.png">', ["b.png"]],
  ["a comment opener in a script hides no later link", '<script>const s = "<!--";</script><a href="a.html#top">a</a>', ["a.html"]],
  ["a style element, a style attribute and a template name files", '<meta content="x"><style>a { background: url("a.png") }</style><i style="background: url(b.png)"></i><template><img src="c.png"></template>', ["a.png", "b.png", "c.png"]],
]) {
  await check(`link reader: ${label}`, () => {
    const got = links(html).join(" ");
    return got !== want.join(" ") && `expected ${want.join(" ")}, got ${got}`;
  });
}

await check("every file a design page links exists", () => {
  let seen = 0;
  const missing = [];
  for (const page of pages) {
    for (const link of links(read(page))) {
      seen++;
      if (!existsSync(resolve(root, dirname(page), decodeURIComponent(link)))) missing.push(`${page} -> ${link}`);
    }
  }
  if (!seen) return "no link read from any page";
  return missing.length && `missing:\n     ${missing.join("\n     ")}`;
});

await check("a page that takes its colours from shared/tokens.json holds those values", () => {
  const tokens = JSON.parse(read("shared/tokens.json"));
  const claiming = pages.filter((p) => claims(read(p)));
  if (!claiming.length) return "no page claims the tokens";
  const bad = claiming.flatMap((p) => drift(styles(read(p)), tokens, p).map((d) => `${p}: --${d.name}: ${d.value}${d.dark ? " (dark)" : ""}`));
  return bad.length && `differs from shared/tokens.json:\n     ${bad.join("\n     ")}`;
});
done((failed, total) => failLine(failed, total));
