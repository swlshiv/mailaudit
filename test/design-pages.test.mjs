// The design pages under docs/design. A file a page links exists, and a page that says its colours come from
// shared/tokens.json holds those values.
// reads: docs/design/**/*.html docs/design/shots/** shared/tokens.json
//
// Run: node test/design-pages.test.mjs
import { existsSync, readdirSync, readFileSync } from "node:fs";
import { dirname, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { check, done } from "./expect.mjs";

const root = fileURLToPath(new URL("..", import.meta.url));
const pages = readdirSync(`${root}docs/design`, { recursive: true }).filter((f) => f.endsWith(".html")).map((f) => `docs/design/${f}`);
const read = (path) => readFileSync(`${root}${path}`, "utf8");

// The local files a page's markup and styles name. Script text builds its links at run time, so it is left out.
function links(html) {
  const markup = html.replace(/<!--[\s\S]*?-->|<script\b[^>]*>[\s\S]*?<\/script>/g, (m) =>
    m.startsWith("<!--") ? "" : m.slice(0, m.indexOf(">") + 1));
  const found = [...markup.matchAll(/<[a-zA-Z][^>]*?\s(?:src|href)\s*=\s*(?:"([^"]*)"|'([^']*)')|url\(\s*["']?([^"')\s]+)/g)];
  return found.map((m) => (m[1] ?? m[2] ?? m[3]).split(/[#?]/)[0]).filter((l) => l && !/^[a-z][\w+.-]*:|^\/\/|[${}+]/i.test(l));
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
// A value the palette held before. A page drawn then keeps it.
const EARLIER = { green: ["#2e7a5e"] };

// The declarations that differ from the palette. A dark scope may hold the dark value or the light one (a device
// frame inside a dark page). A name with no dark token is not judged there.
function drift(css, tokens) {
  return declarations(css).filter(({ name, value, dark }) => {
    if (!(name in tokens) || !/^(#|rgb)/.test(value)) return false;
    const darkName = `dark${name[0].toUpperCase()}${name.slice(1)}`;
    if (dark && !(darkName in tokens)) return false;
    const want = [tokens[name], ...(EARLIER[name] ?? []), ...(dark ? [tokens[darkName]] : [])];
    return !want.some((w) => plain(w) === plain(value));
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
  const bad = claiming.flatMap((p) => drift(styles(read(p)), tokens).map((d) => `${p}: --${d.name}: ${d.value}${d.dark ? " (dark)" : ""}`));
  return bad.length && `differs from shared/tokens.json:\n     ${bad.join("\n     ")}`;
});
done();
