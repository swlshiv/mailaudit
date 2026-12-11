/* Contract tests for src/view-rules.mjs, the pure view rules that lane S2 moves
   out of src/app.jsx. Run: npm run test:view-rules. Exits 1 on any failure.

   No DOM and no harness: every case is a direct call, so JavaScriptCore can
   run the same module later (rules-run-in-javascriptcore). Each case is taken
   from behaviour test/app.test.mjs already proves. The case notes name the
   group. Ids are V<group>.<case>.

   The module is loaded dynamically. A missing or broken module fails every
   case on an assertion, never on an import error that stops the file.

   Lane S3 (groups V7 to V12) pins these exports. Each takes its state and
   clock as arguments, and none reads React, the DOM or Date.now:
     tallyGroups(items) -> [{name, items, sets, qty, basis, avg, sellerCount, orderCount}]
     sortTally(groups, key, received) -> sorted copy; keys missing|basis|ordered|value|rate|name,
                                         any other key falls back to missing
     sortPackages(pkgs, key, received) -> sorted copy; keys newest|oldest|value|rate|seller,
                                          any other key falls back to newest
     filterPackages(pkgs, opts) / filterTally(groups, opts) -> filtered copy, input order.
       opts {query, hideDone, received, sticky: Set, revealed: Set, stampText(gk) -> string}.
       Packages: a package in full drops under hideDone even when a line is sticky.
       Tally: a row in full stays while a copy is sticky.
     dateRange(filter, now) -> {from, to} | null
     inRange(items, range) / dropCanceled(items) / dropGks(items, gks: Set)
     canceledPackagesOf(items) -> newest first; stampedPackagesOf(items, gks: Set)
     totalsOf(items, received) -> {total, got, missingVal, val}
     outstandingOf(items, received) -> {left, value}
     outstandingNames(items, received) -> [{nk, name, qty, sellerCount}]
     packagesDone(pkgs, received) -> count of packages with every line in

   Lane N5 pins two more (the native Packages rows call them through RulesEngine,
   so JavaScriptCore and the web app share one home):
     toggleCount(got, qty) -> the count a check-in writes: 0 when the line is
                              already in (got >= qty), else qty
     countLabel(got, qty) -> "N of M" with N clamped to M, so "3 of 2" never shows
     isDone(got, qty) -> true when got >= qty, the done state a row shows

   Lane N6 pins one more (the native Tally row writes its dollar figures through
   RulesEngine, and the web's money() in src/app.jsx calls the same rule, so the
   two clients cannot round differently):
     money(n) -> "$" + n with exactly two decimals, the thousands grouped, rounded
                 half up on the decimal value the way toLocaleString does it:
                 0.125 -> "$0.13", 1.005 -> "$1.01"

   Lane N8 pins one more (the native masthead calls it through RulesEngine; it moves
   here from src/app.jsx so the web and native tallies share one home):
     compact(n) -> the masthead's value figure: whole dollars under 1k, then k or M
                   with at most two decimals and trailing zeros trimmed

   Lane N15 pins three more (the native package card calls them through RulesEngine;
   they move here from src/app.jsx, and the web card calls them too, so the two
   cards cannot print different text):
     packagePill(items, received) -> "N left · $X" for a package's lines, or null
                   when no copy is owed (the web shows RECEIVED then). N counts copies.
                   X is whole dollars with grouping from $100 up, else cents.
     itemDetail(item) -> the item row's detail line: "×qty" when qty > 1, then set,
                   finish and condition (empty ones left out), joined by " · ";
                   "—" when that is empty
     tcgplayerOrderUrl(orderId) -> TCGplayer's order-history search for that id,
                   the id passed through encodeURIComponent

   The got/qty read-out pins one more (the native package card calls it through
   RulesEngine, and the web stepper prints the same text):
     gotQty(got, qty) -> "got/qty" for a line with more than one copy, else null

   Step 5 pins one more (the masthead is on every tab, and the native masthead calls this
   through RulesEngine, so the web and native cannot word the count line differently). It moves
   here from the inline JSX at the foot of the masthead in src/app.jsx, and the web calls it too:
     countLine(view, counts, range) -> the masthead's count line, in the web's own view ids:
                   view   "packages" | "ledger" | "items" (Tally) | "mystery" (Orphaned)
                   counts {packages, uniqueItems, envelopes}, each the figure its view counts
                   range  the date range (dateRange's {from, to}) or null; a truthy range adds
                          " in range" on every view except Orphaned
                   packages and ledger: "N packages", always plural ("1 packages")
                   items:               "N unique item(s)"
                   mystery:             "N envelope(s) waiting"
                   then " \u00B7 autosaves" (U+00B7, a space each side)

   Step 6 pins the order-stamp rules (one-stamp-per-package, a-refund-leaves-every-count,
   stamp-band-opens-the-editor). They move here from src/app.jsx, where STAMP_KINDS, hasStamp,
   isRefundStamp and the re-date rule inside setStamp live today. The web calls them from here,
   and the native Packages card, LiveItems and PastTransitModel read them through RulesEngine, so
   no Swift file keeps a copy. Swift calls each by its exported name (Rules.isRefundStamp, not a
   wrapper that calls it inside the bundle), so a test can replace one export and see the effect.
     STAMP_KINDS -> [[kind, label], ...] in this order: claim "Claim Filed", refunded "Refunded",
                   contacted "Seller Contacted", reshipped "Reshipped", partial "Partial Refund",
                   other "Other". A constant, not a function. Other comes last.
     hasStamp(stamp) -> true when stamp.kind is non-empty. A tombstone (kind "") has none.
     isRefundStamp(stamp) -> true for kind refunded and partial, and for no other kind.
     nextStamp(cur, patch, today, now) -> the record a stamp write stores, from the stored stamp
                   (or null), the patch ({kind, note} or null to remove), the LOCAL day
                   "YYYY-MM-DD" the caller read, and the clock in ms. Nothing here reads a clock.
                   patch: {kind, note: trimmed, at, updatedAt: now}. at is cur.at when cur holds
                   the same kind and a non-empty at, else today (a note-only edit keeps the date,
                   another kind re-dates it). patch null: the tombstone
                   {kind: "", note: "", at: "", updatedAt: now}, or null when cur holds no
                   stamp (nothing to remove, so nothing is written).
     stampBandText(stamp) -> "KIND \u00B7 MM-DD": the kind's label upper-cased, " \u00B7 " (U+00B7), then
                   stamp.at without its year.
     refundedPill(items, received) -> "N left \u00B7 refunded" (U+00B7), N the copies a package still
                   owes (outstandingOf, an over-count clamps per line), or null when none is owed,
                   as packagePill does. It takes the same two arguments as packagePill.
     stampKindFor(kind, note) -> the kind a Save stores (owner ruling 2026-12-03 23:27 CST): the picked
                   chip when there is one; else "other" when the note has text once trimmed; else "" (nothing
                   to save). The web Save and the native save both take it from here. Nothing here reads a clock.

   Step 7 pins the bulk rules of Mark all received and Clear check-ins (undo-removes-only-its-delta,
   recent-checks-can-be-undone). They move here from the inline setReceived calls in src/app.jsx bulkSet and
   undoAssign, so the web and the native Packages card and Tally row share one home. `items` is a package's lines,
   or a Tally row's every copy (item.items, filtered ones too). `received` maps item key to count. None of the
   three mutates its input, and none reads a clock:
     bulkApply(items, on, received) -> a new received map. on: each line's key is its qty (an over-count is
                   lowered to qty, as bulkSet does). off: each line's key is deleted, never stored as 0.
                   Keys that are no line of `items` are kept as they are.
     bulkTakes(items, received) -> [{itemKey, take, qty}], one per line a Mark all adds copies to:
                   take = qty minus the line's count now, the count clamped to qty. A line with nothing to add
                   may be left out or listed with take 0, and the cases ignore it. The caller keeps the list
                   for the Undo, so the undo removes this press's delta and no more.
     undoBulk(takes, received) -> a new received map. Each take's key is clamp(now - take, 0, qty), and a key
                   that reaches 0 is deleted, never stored as 0. Keys with no take are kept as they are, so a
                   hand edit made after the press survives. A snapshot restore would erase it.
   The Clear ask's "N" is not a new export. It is totalsOf(items, received).got: the copies in now, each line
   clamped to its qty, a stray key ignored. It is neither the lines in nor totalQty. V39.8 pins it. */

const DAY = 86400000;
import { failLine } from "./fail-line.mjs";
const loaded = await import("../src/view-rules.mjs").then(
  (m) => m,
  (e) => {
    console.log(`module did not load: ${e.message.split("\n")[0]}`);
    return {};
  }
);
const fn = (name) => (typeof loaded[name] === "function" ? loaded[name] : () => undefined);
const parseItems = fn("parseItems");
const lostMail = fn("lostMail");
const normName = fn("normName");
const groupPackages = fn("groupPackages");
const matchEnvelope = fn("matchEnvelope");
const rankCandidates = fn("rankCandidates");
const isUntracked = fn("isUntracked");
const dateRange = fn("dateRange");
const inRange = fn("inRange");
const dropCanceled = fn("dropCanceled");
const dropGks = fn("dropGks");
const canceledPackagesOf = fn("canceledPackagesOf");
const stampedPackagesOf = fn("stampedPackagesOf");
const tallyGroups = fn("tallyGroups");
const sortTally = fn("sortTally");
const sortPackages = fn("sortPackages");
const filterPackages = fn("filterPackages");
const filterTally = fn("filterTally");
const totalsOf = fn("totalsOf");
const outstandingOf = fn("outstandingOf");
const outstandingNames = fn("outstandingNames");
const packagesDone = fn("packagesDone");
const toggleCount = fn("toggleCount");
const countLabel = fn("countLabel");
const isDone = fn("isDone");
const money = fn("money");
const compact = fn("compact");
const packagePill = fn("packagePill");
const itemDetail = fn("itemDetail");
const gotQty = fn("gotQty");
const countLine = fn("countLine");
const tcgplayerOrderUrl = fn("tcgplayerOrderUrl");
const hasStamp = fn("hasStamp");
const isRefundStamp = fn("isRefundStamp");
const nextStamp = fn("nextStamp");
const stampBandText = fn("stampBandText");
const stampKindFor = fn("stampKindFor");
const refundedPill = fn("refundedPill");
const bulkApply = fn("bulkApply");
const bulkTakes = fn("bulkTakes");
const undoBulk = fn("undoBulk");
const bumpDays = fn("bumpDays");
const monthKeysOf = fn("monthKeysOf");
const spansOneYear = fn("spansOneYear");
const monthLabel = fn("monthLabel");
const monthRange = fn("monthRange");
const monthChoices = fn("monthChoices");
const monthKeyOf = fn("monthKeyOf");
/* the two tables are arrays, not functions, so fn() would hand back a stub; a missing table reads as undefined instead */
const RANGES = Array.isArray(loaded.RANGES) ? loaded.RANGES : undefined;
const PKG_SORTS = Array.isArray(loaded.PKG_SORTS) ? loaded.PKG_SORTS : undefined;

/* ---------- assertion helpers ---------- */

let pass = 0;
const fails = [];

/* key order does not matter; Sets are compared as sorted arrays */
function norm(v) {
  if (v instanceof Set) return [...v].sort();
  if (Array.isArray(v)) return v.map(norm);
  if (v && typeof v === "object")
    return Object.fromEntries(Object.keys(v).sort().map((k) => [k, norm(v[k])]));
  return v;
}
const show = (v) => JSON.stringify(norm(v)) ?? "undefined";

function eq(actual, expected, id) {
  if (show(actual) === show(expected)) pass++;
  else fails.push(`${id}\n     expected ${show(expected)}\n     actual   ${show(actual)}`);
}
function ok(cond, id) {
  if (cond) pass++;
  else fails.push(`${id}\n     expected true\n     actual   false`);
}

/* ---------- fixtures, shaped as parseItems returns them ---------- */

const item = (orderId, seller, name, qty, date, tracking, n) => ({
  key: `${orderId}|${n}|p${name}`,
  orderId,
  seller,
  name,
  set: "Test Set",
  condition: "Near Mint",
  finish: "",
  qty,
  price: 1,
  date,
  tracking,
  line: "Magic",
});
/* the same shape as test/harness.mjs ITEMS: item keys are orderId|index|p<name> */
const group = (orderId, seller, date, tracking, rows) =>
  rows.map(([name, qty], n) => item(orderId, seller, name, qty, date, tracking, n));
const FIX = [
  ...group("A1", "Alpha Cards", "2026-07-01", "without tracking", [
    ["Lightning Bolt", 1],
    ["Counterspell", 1],
    ["Brainstorm", 2],
  ]),
  ...group("B1", "Beta Games", "2026-07-02", "without tracking", [
    ["Lightning Bolt", 1],
    ["Counterspell", 1],
    ["Brainstorm", 2],
  ]),
  ...group("C1", "Gamma Cards", "2026-06-01", "with tracking", [
    ["Lightning Bolt", 1],
    ["Path to Exile", 1],
    ["Swords to Plowshares", 1],
    ["Ponder", 1],
    ["Preordain", 1],
  ]),
  ...group("D1", "Delta Cards", "2026-05-01", "without tracking", [["Urza's Saga", 1]]),
];

/* a package literal, built here so the match tests do not depend on groupPackages */
const pkgOf = (orderId) => {
  const items = FIX.filter((i) => i.orderId === orderId);
  const h = items[0];
  return {
    gk: `${h.orderId}::${h.seller}`,
    orderId: h.orderId,
    seller: h.seller,
    date: h.date,
    tracking: h.tracking,
    items,
  };
};
const ALPHA = pkgOf("A1");
const BETA = pkgOf("B1");
const GAMMA = pkgOf("C1");
const DELTA = pkgOf("D1");
const ALL = [ALPHA, BETA, GAMMA, DELTA];

const env = (...pairs) => pairs.map(([name, qty]) => ({ name, qty }));
const gksOf = (r) => (Array.isArray(r?.list) ? r.list.map((c) => c.pkg.gk).sort() : r);
const planOf = (m) =>
  Array.isArray(m?.plan) ? m.plan.map((p) => `${p.itemKey}=${p.take}`).sort() : m?.plan;
const ago = (days) => new Date(Date.now() - days * DAY).toISOString();

/* ── V1. the CSV parser keeps only TCG purchases (invariant parser-filters) ─ */
/* source: test/app.test.mjs groups 46 and 29 */

const TCG = {
  "Order Id": "P1",
  Type: "purchase",
  Vendor: "TCGplayer",
  "Product Name": "Kept TCG Card",
  Party: "Alpha Cards",
  "Item Number": "7",
  "Vendor Product Id": "pK",
  "Set Name": "Test Set",
  Condition: "Near Mint",
  Finish: "Foil",
  Quantity: "2",
  Price: "2.00",
  "Ordered At": "2026-07-01",
  "Shipping Status": "without tracking",
  "Product Line": "Magic",
};
const BLANK = { "Order Id": "P2", Vendor: "", "Product Name": "Kept Blank Vendor Card", Price: "2.50" };
/* no Type column, so only the vendor filter can reject it */
const EBAY = { "Order Id": "P3", Vendor: "eBay", "Product Name": "Rejected eBay Card", Price: "3.00" };
const OTHER = { "Order Id": "P5", Vendor: "CardMarket", "Product Name": "Rejected Other Vendor Card", Price: "5.00" };
/* a TCG row, so only the type filter can reject it */
const SALE = { "Order Id": "P4", Type: "sale", Vendor: "TCGplayer", "Product Name": "Rejected Sale Card", Price: "4.00" };
const ENTITY = { "Order Id": "E1", Party: "LT's Hobbies&amp;Games2", "Product Name": "Mox Diamond", Price: "5.00" };

const names = (rows) => (Array.isArray(rows) ? rows.map((r) => r.name) : rows);

eq(
  names(parseItems([TCG, BLANK, EBAY, SALE, OTHER, ENTITY])),
  ["Kept TCG Card", "Kept Blank Vendor Card", "Mox Diamond"],
  "V1.1 of five rows only the TCG, blank-vendor and entity rows are kept"
);
eq(names(parseItems([EBAY])), [], "V1.2 an eBay row is rejected by the vendor filter alone");
eq(names(parseItems([OTHER])), [], "V1.3 a non-TCG vendor is rejected");
eq(names(parseItems([SALE])), [], "V1.4 a sale row is rejected by the type filter alone");
eq(names(parseItems([BLANK])), ["Kept Blank Vendor Card"], "V1.5 a blank Vendor is kept, per the owner's ruling");
eq(
  parseItems([TCG])?.[0],
  {
    key: "P1|7|pK",
    orderId: "P1",
    seller: "Alpha Cards",
    name: "Kept TCG Card",
    set: "Test Set",
    condition: "Near Mint",
    finish: "Foil",
    qty: 2,
    price: 2,
    date: "2026-07-01",
    tracking: "without tracking",
    line: "Magic",
  },
  "V1.6 a TCG purchase keeps every field, with qty read as a number"
);
eq(
  parseItems([ENTITY])?.[0]?.seller,
  "LT's Hobbies&Games2",
  "V1.7 an entity in the seller name is decoded before it is kept"
);
/* blank-name rule: a row with no product name is dropped, whatever its vendor */
eq(
  names(parseItems([{ ...TCG, "Product Name": "   " }, { ...TCG, "Product Name": undefined }])),
  [],
  "V1.8 a row whose product name is blank or missing is dropped"
);
/* TCGplayer Direct quirk: "Sold by X" in Set Name is blanked. Only that prefix. */
eq(parseItems([{ ...TCG, "Set Name": "Sold by Alpha Cards" }])?.[0]?.set, "", "V1.9 a Sold by set name is blanked");
eq(parseItems([{ ...TCG, "Set Name": "SOLD BY beta" }])?.[0]?.set, "", "V1.10 the Sold by match ignores case");
eq(parseItems([{ ...TCG, "Set Name": "Sold Out Edition" }])?.[0]?.set, "Sold Out Edition", "V1.11 a set name that only starts with sold is kept");

/* ── V1.12 to V1.16, the decode. A double-escaped value decodes both levels, as the old chain did: &amp;lt; reads <.
   The stored name, seller and set name of such a value must not change, so the new decode equals the old chain.
   V1.13 holds that over every short string. Each value is its own eq, so a failure names one value. The
   single-escaped values are green controls and must not change. */
const DOUBLE_ESCAPED = [
  ["&amp;lt;", "<"],
  ["&amp;gt;", ">"],
  ["&amp;quot;", '"'],
  ["&amp;#39;", "'"],
  ["&amp;#039;", "'"],
  ["&amp;apos;", "'"],
];
const SINGLE_ESCAPED = [
  ["&amp;", "&"],
  ["&quot;", '"'],
  ["&#39;", "'"],
  ["&#039;", "'"],
  ["&apos;", "'"],
  ["&lt;", "<"],
  ["&gt;", ">"],
];
const sellers = (rows) => (Array.isArray(rows) ? rows.map((r) => r.seller) : rows);
DOUBLE_ESCAPED.forEach(([raw, out], k) => {
  const [found] = parseItems([{ ...TCG, "Product Name": `Card ${raw} x`, Party: `Alpha ${raw} x`, "Set Name": `Set ${raw} x` }]);
  eq(
    [found?.name, found?.seller, found?.set],
    [`Card ${out} x`, `Alpha ${out} x`, `Set ${out} x`],
    `V1.12.${k + 1} a double-escaped ${raw} decodes both levels, to ${out}, in a name, a seller and a set name`
  );
});

/* V1.13, the decode equals the old chain on every string of up to five tokens. Each string is a name, a seller and a
   set name of one row, so the product decodes it through parseItems. A leading A keeps every name non-empty. Amp; is
   mixed-case: the chain leaves &Amp; alone, so a case-insensitive product regex differs from it. */
// Frozen copy of the old decoder, kept to prove the outputs match. It never sees user input.
function oldDecodeEntities(s) {
  return s
    .split("&amp;").join("&")
    .split("&quot;").join('"')
    .split("&#39;").join("'")
    .split("&#039;").join("'")
    .split("&apos;").join("'")
    .split("&lt;").join("<")
    .split("&gt;").join(">");
}
const TOKENS = ["&", "amp;", "Amp;", "quot;", "#39;", "#039;", "apos;", "lt;", "gt;", "x", ";", "#"];
const MAX_TOKENS = 5;
const probes = ["A"];
let frontier = ["A"];
for (let depth = 0; depth < MAX_TOKENS; depth++) {
  const next = [];
  for (const s of frontier) for (const t of TOKENS) next.push(s + t);
  for (const s of next) probes.push(s);
  frontier = next;
}
const probeItems = parseItems(probes.map((v) => ({ ...TCG, "Product Name": v, Party: v, "Set Name": v })));
ok(probeItems.length === probes.length, `V1.13 scope: ${probes.length} probe strings went in, ${probeItems.length} items came out`);
const probeDiffs = [];
probeItems.forEach((it, k) => {
  const want = oldDecodeEntities(probes[k]);
  for (const field of ["name", "seller", "set"]) {
    if (it?.[field] !== want) probeDiffs.push(`${JSON.stringify(probes[k])} ${field}: old ${JSON.stringify(want)}, new ${JSON.stringify(it?.[field])}`);
  }
});
ok(probeDiffs.length === 0, `V1.13 the decode equals the old chain on all ${probes.length} strings; ${probeDiffs.length} fields differ, e.g. ${probeDiffs.slice(0, 4).join("; ")}`);
SINGLE_ESCAPED.forEach(([raw, out], k) => {
  eq(names(parseItems([{ ...TCG, "Product Name": `Card ${raw} x` }])), [`Card ${out} x`], `V1.14.${k + 1} a single-escaped product name ${raw} decodes to ${out}`);
  eq(sellers(parseItems([{ ...TCG, Party: `Alpha ${raw} x` }])), [`Alpha ${out} x`], `V1.15.${k + 1} a single-escaped seller ${raw} decodes to ${out}`);
});
eq(names(parseItems([{ ...TCG, "Product Name": "Card &amp;amp; x" }])), ["Card &amp; x"], "V1.16 an escaped ampersand, &amp;amp;, decodes to &amp;, since the &amp; step runs once");

/* ── V2. lost-mail flags count from the order date (lost-mail-flags-use-order-date) ─ */
/* source: test/app.test.mjs group 37 (37.11, 37.12) and the untracked-only rule */

eq(lostMail(ago(30.5), "without tracking", false), { tier: "deadline", days: 30 }, "V2.1 thirty days untracked and unreceived is the deadline tier");
eq(lostMail(ago(20.5), "without tracking", false), { tier: "maybe", days: 20 }, "V2.2 twenty days is the maybe tier");
eq(lostMail(ago(13.5), "without tracking", false), null, "V2.3 under fourteen days raises nothing");
eq(lostMail(ago(35), "without tracking", true), null, "V2.4 a received or stamped order raises nothing");
eq(lostMail(ago(35), "with tracking", false), null, "V2.5 a tracked package raises nothing");
eq(lostMail("not a date", "without tracking", false), null, "V2.6 an unreadable order date raises nothing");

/* fixed clock: lostMail reads Date.now, so the boundary is set, not raced.
   CSV dates are date-only, which Date.parse reads as UTC midnight. */
const withClock = (iso, run) => {
  const real = Date.now;
  Date.now = () => Date.parse(iso);
  try {
    return run();
  } finally {
    Date.now = real;
  }
};
const at = (iso, date, tracking = "without tracking", done = false) =>
  withClock(iso, () => lostMail(date, tracking, done));
const NOON_CLOCK = "2026-07-15T00:00:00Z";
eq(at(NOON_CLOCK, "2026-07-02"), null, "V2.7 thirteen days raises nothing");
eq(at(NOON_CLOCK, "2026-07-01"), { tier: "maybe", days: 14 }, "V2.8 exactly fourteen days is the maybe tier");
eq(at(NOON_CLOCK, "2026-06-16"), { tier: "maybe", days: 29 }, "V2.9 twenty-nine days is still the maybe tier");
eq(at(NOON_CLOCK, "2026-06-15"), { tier: "deadline", days: 30 }, "V2.10 exactly thirty days is the deadline tier");
eq(
  at("2026-07-15T12:00:00Z", "2026-07-01"),
  { tier: "maybe", days: 14 },
  "V2.11 a partial day counts down, so 14.5 days reads as 14"
);
/* isUntracked is the same rule lostMail reads: untracked means exactly "without tracking" */
eq(isUntracked({ tracking: "without tracking" }), true, "V2.12 without tracking is untracked");
eq(isUntracked({ tracking: "Without Tracking" }), true, "V2.13 the untracked match ignores case");
eq(isUntracked({ tracking: "with tracking" }), false, "V2.14 with tracking is not untracked");
eq(isUntracked({ tracking: "unknown" }), false, "V2.15 an unknown status is not untracked");
eq(isUntracked({ tracking: "canceled" }), false, "V2.16 a canceled status is not untracked");

/* explicit clock: lostMail takes "now" as its fourth argument, in ms since the
   epoch (the shape dateRange takes), and reads Date.now only when it is absent.
   The fixed instant is 14 days after 2026-07-01, so the answer is "maybe".
   With the wall clock (2026-10-11 or later) the same order is the deadline tier,
   so the two answers differ for any run made after 2026-08-01. */
const FIXED_NOW = Date.parse("2026-07-15T00:00:00Z");
eq(
  lostMail("2026-07-01", "without tracking", false, FIXED_NOW),
  { tier: "maybe", days: 14 },
  "V2.17 an explicit clock sets the day count, not Date.now"
);
ok(
  JSON.stringify(lostMail("2026-07-01", "without tracking", false, FIXED_NOW)) !==
    JSON.stringify(lostMail("2026-07-01", "without tracking", false)),
  "V2.18 the explicit clock gives a different result from the Date.now default"
);
eq(isUntracked({}), false, "V2.19 a package with no tracking field is not untracked");

/* ── V3. names match loosely (envelope-names-match-normname) ───────────── */
/* source: test/app.test.mjs group 8 (smart apostrophe) and group 25 (Æther, Séance) */

eq(normName("Urza’s Saga"), "urza s saga", "V3.1 a curly apostrophe folds to a space");
eq(normName("Urza's Saga"), "urza s saga", "V3.2 the straight apostrophe folds to the same name");
eq(normName("Séance"), "seance", "V3.3 an accent is removed");
eq(normName("Jötun"), "jotun", "V3.4 a diaeresis is removed");
eq(normName("Fire // Ice"), "fire ice", "V3.5 a split card name collapses");
eq(normName(null), "", "V3.6 a missing name is an empty string");

/* ── V4. packages group by order and seller (packages-group-by-order-seller) ─ */
/* source: test/app.test.mjs groups 3, 37 and the Packages view order */

const pk = groupPackages(FIX);
eq(
  Array.isArray(pk) ? pk.map((p) => p.gk) : pk,
  ["B1::Beta Games", "A1::Alpha Cards", "C1::Gamma Cards", "D1::Delta Cards"],
  "V4.1 packages sort by date, newest first"
);
eq(
  pk?.[1]?.items?.map((i) => i.name),
  ["Brainstorm", "Counterspell", "Lightning Bolt"],
  "V4.2 the items in a package sort by name"
);
eq(
  pk?.[2],
  {
    gk: "C1::Gamma Cards",
    orderId: "C1",
    seller: "Gamma Cards",
    date: "2026-06-01",
    tracking: "with tracking",
    items: [...GAMMA.items].sort((a, b) => a.name.localeCompare(b.name)),
  },
  "V4.3 a package carries its order, seller, date and tracking"
);
eq(
  groupPackages([
    item("X1", "Seller One", "Ponder", 1, "2026-07-01", "without tracking", 0),
    item("X1", "Seller Two", "Ponder", 1, "2026-07-01", "without tracking", 0),
  ])?.map((p) => p.gk),
  ["X1::Seller One", "X1::Seller Two"],
  "V4.4 one order from two sellers is two packages"
);
/* same order date: the seller name breaks the tie, whatever the input order */
eq(
  groupPackages([
    item("S2", "Seller Two", "Ponder", 1, "2026-07-01", "without tracking", 0),
    item("S1", "Seller One", "Ponder", 1, "2026-07-01", "without tracking", 0),
  ])?.map((p) => p.gk),
  ["S1::Seller One", "S2::Seller Two"],
  "V4.5 packages on one order date sort by seller name"
);

/* ── V5. what an envelope explains about one package (matchEnvelope) ───── */
/* source: test/app.test.mjs groups 3, 4, 6, 7 and 33 (counts take the max) */

const gammaFour = matchEnvelope(
  env(["Path to Exile", 1], ["Swords to Plowshares", 1], ["Ponder", 1], ["Lightning Bolt", 1]),
  GAMMA,
  {}
);
eq(gammaFour?.matchedQty, 4, "V5.1 four envelope cards explain four of Gamma's cards");
eq(gammaFour?.entriesTotal, 4, "V5.2 the envelope holds four cards");
eq(gammaFour?.poolTotal, 5, "V5.3 Gamma still owes five cards before the match");
eq(
  gammaFour?.perEntry,
  { "path to exile": 1, "swords to plowshares": 1, ponder: 1, "lightning bolt": 1 },
  "V5.4 perEntry is keyed by normName"
);
eq(
  planOf(gammaFour),
  [
    "C1|0|pLightning Bolt=1",
    "C1|1|pPath to Exile=1",
    "C1|2|pSwords to Plowshares=1",
    "C1|3|pPonder=1",
  ],
  "V5.5 the plan names the exact item keys and takes"
);

const alphaPartial = matchEnvelope(env(["Lightning Bolt", 1], ["Counterspell", 1], ["Sol Ring", 1]), ALPHA, {});
eq(alphaPartial?.matchedQty, 2, "V5.6 a partial envelope matches only what Alpha holds");
eq(alphaPartial?.entriesTotal, 3, "V5.7 the entries total still counts the unmatched card");
eq(alphaPartial?.perEntry, { "lightning bolt": 1, counterspell: 1 }, "V5.8 an unmatched name is not in perEntry");

eq(
  matchEnvelope(env(["Lightning Bolt", 1]), ALPHA, { "A1|0|pLightning Bolt": 1 })?.matchedQty,
  0,
  "V5.9 a copy already checked in is not outstanding"
);
eq(
  matchEnvelope(env(["Brainstorm", 2]), ALPHA, {})?.matchedQty,
  2,
  "V5.10 two lines of one name pool into one match of two"
);
eq(
  matchEnvelope(env(["Brainstorm", 2]), ALPHA, { "A1|2|pBrainstorm": 1 })?.matchedQty,
  1,
  "V5.11 a partly received line keeps its rest outstanding"
);

/* ── V6. candidates rank and never decide (rankCandidates) ─────────────── */
/* source: test/app.test.mjs groups 3, 6, 7, 11, 15 and 37.70 */

const E1 = env(["Path to Exile", 1], ["Swords to Plowshares", 1], ["Ponder", 1], ["Lightning Bolt", 1]);
const r1 = rankCandidates(E1, ALL, {});
eq(
  gksOf(r1),
  ["A1::Alpha Cards", "B1::Beta Games", "C1::Gamma Cards"],
  "V6.1 the four-card envelope offers Gamma, Alpha and Beta, and never Delta"
);
eq(r1?.list?.[0]?.pkg?.gk, "C1::Gamma Cards", "V6.2 the package explaining the most ranks first");
eq(
  r1?.list?.[0] && {
    matchedQty: r1.list[0].matchedQty,
    pkgLeft: r1.list[0].pkgLeft,
    envLeft: r1.list[0].envLeft,
    exact: r1.list[0].exact,
  },
  { matchedQty: 4, pkgLeft: 1, envLeft: 0, exact: false },
  "V6.3 Gamma explains 4 of 4, owes 1 more, and is not an exact fit"
);
eq(r1?.tied, 1, "V6.4 a unique top candidate is not a tie");
eq(
  r1?.explainable,
  new Set(["path to exile", "swords to plowshares", "ponder", "lightning bolt"]),
  "V6.5 every envelope name some candidate can explain"
);

const E2 = env(["Lightning Bolt", 1], ["Sol Ring", 1]);
const r2 = rankCandidates(E2, ALL, {});
eq(r2?.tied, 2, "V6.6 Alpha and Beta fit equally well, so the tie is reported");
eq(r2?.explainable, new Set(["lightning bolt"]), "V6.7 Sol Ring has no outstanding copy and is not explainable");

const E3 = env(["Brainstorm", 2]);
const r3 = rankCandidates(E3, ALL, {});
eq(gksOf(r3), ["A1::Alpha Cards", "B1::Beta Games"], "V6.8 two identical packages are both offered");
eq(r3?.tied, 2, "V6.9 the two identical packages are one tie");
eq(
  r3?.list?.[0] && { matchedQty: r3.list[0].matchedQty, pkgLeft: r3.list[0].pkgLeft },
  { matchedQty: 2, pkgLeft: 2 },
  "V6.10 each tied package explains the whole envelope and reports its leftover"
);

const E4 = env(["Lightning Bolt", 1]);
eq(
  gksOf(rankCandidates(E4, ALL, { "C1|0|pLightning Bolt": 1 })),
  ["A1::Alpha Cards", "B1::Beta Games"],
  "V6.11 a copy Gamma already checked in removes Gamma from the candidates"
);

const E5 = env(["Brainstorm", 2], ["Counterspell", 1], ["Lightning Bolt", 1]);
const r5 = rankCandidates(E5, ALL, {});
ok(r5?.list?.[0]?.exact === true, "V6.12 an envelope that fills a package exactly is marked exact");

/* tie count: a tie needs the same matchedQty AND the same pkgLeft. envLeft is
   not a separate key: entriesTotal is fixed per envelope, so envLeft is a
   function of matchedQty and can never split a tie on its own. */
const mkPkg = (orderId, seller, rows, date = "2026-07-01", tracking = "without tracking") => ({
  gk: `${orderId}::${seller}`,
  orderId,
  seller,
  date,
  tracking,
  items: rows.map(([name, qty], n) => item(orderId, seller, name, qty, date, tracking, n)),
});
const rawGks = (r) => (Array.isArray(r?.list) ? r.list.map((c) => c.pkg.gk) : r);

const TIE_X = mkPkg("T1", "Xray", [["Lightning Bolt", 1], ["Ponder", 1]]);
const TIE_Z = mkPkg("T2", "Zulu", [["Lightning Bolt", 1]]);
const r13 = rankCandidates(env(["Lightning Bolt", 1], ["Ponder", 1]), [TIE_Z, TIE_X], {});
eq(r13?.tied, 1, "V6.13 a candidate that matches fewer cards is not a tie, though its pkgLeft is equal");
eq(rawGks(r13), ["T1::Xray", "T2::Zulu"], "V6.13b the candidate matching more cards ranks first");

const TIE_P = mkPkg("T3", "Papa", [["Lightning Bolt", 1]]);
const TIE_Q = mkPkg("T4", "Quebec", [["Lightning Bolt", 1], ["Ponder", 1]]);
const r14 = rankCandidates(env(["Lightning Bolt", 1]), [TIE_Q, TIE_P], {});
eq(r14?.tied, 1, "V6.14 two candidates that match equally but owe different leftovers are not a tie");
eq(rawGks(r14), ["T3::Papa", "T4::Quebec"], "V6.14b the candidate that owes less ranks first");

/* render order below the tie: the sort puts untracked first (src/view-rules.mjs:184),
   then date, older first (:185), then gk. Read raw, not gksOf, because gksOf
   sorts and would hide the order. V6.15 gives the older order the later gk, so
   only the date key can put it first. */
const OLD_Z = mkPkg("Z7", "Zulu", [["Brainstorm", 2]], "2026-07-01", "without tracking");
const NEW_A = mkPkg("A2", "Alpha", [["Brainstorm", 2]], "2026-07-02", "without tracking");
eq(
  rawGks(rankCandidates(env(["Brainstorm", 2]), [NEW_A, OLD_Z], {})),
  ["Z7::Zulu", "A2::Alpha"],
  "V6.15 equal candidates list the older order first"
);
/* untracked outranks date: the newer untracked order lists before the older tracked one */
const OLD_T = mkPkg("T8", "Tango", [["Brainstorm", 2]], "2026-06-01", "with tracking");
const NEW_U = mkPkg("U7", "Uniform", [["Brainstorm", 2]], "2026-07-01", "without tracking");
eq(
  rawGks(rankCandidates(env(["Brainstorm", 2]), [OLD_T, NEW_U], {})),
  ["U7::Uniform", "T8::Tango"],
  "V6.18 an untracked order lists before an older tracked one, so untracked outranks date"
);
const T_TRACKED = mkPkg("T5", "Tango", [["Lightning Bolt", 1]], "2026-07-01", "with tracking");
const T_UNTRACKED = mkPkg("U6", "Uniform", [["Lightning Bolt", 1]], "2026-07-01", "without tracking");
eq(
  rawGks(rankCandidates(env(["Lightning Bolt", 1]), [T_TRACKED, T_UNTRACKED], {})),
  ["U6::Uniform", "T5::Tango"],
  "V6.16 on a full tie an untracked package lists before a tracked one"
);
const T_WOLF = mkPkg("W9", "Wolf", [["Lightning Bolt", 1]], "2026-07-01", "without tracking");
const T_ANT = mkPkg("W8", "Ant", [["Lightning Bolt", 1]], "2026-07-01", "without tracking");
eq(
  rawGks(rankCandidates(env(["Lightning Bolt", 1]), [T_WOLF, T_ANT], {})),
  ["W8::Ant", "W9::Wolf"],
  "V6.17 on a full tie the package key orders the list, not the input"
);

/* ── fixtures for V7 to V12: priced lines in the harness ITEMS shape ────── */
/* the prices and copies match test/harness.mjs ITEMS, so the app suite's
   figures (basis 2.00 for Brainstorm, 0.75 for Ponder) hold here too */

const priced = (orderId, seller, name, qty, price, date, tracking, n, set = "Test Set") => ({
  key: `${orderId}|${n}|p${name}`,
  orderId,
  seller,
  name,
  set,
  condition: "Near Mint",
  finish: "",
  qty,
  price,
  date,
  tracking,
  line: "Magic",
});
const PITEMS = [
  priced("A1", "Alpha Cards", "Lightning Bolt", 1, 1.0, "2026-07-01", "without tracking", 0),
  priced("A1", "Alpha Cards", "Counterspell", 1, 2.0, "2026-07-01", "without tracking", 1),
  priced("A1", "Alpha Cards", "Brainstorm", 2, 0.5, "2026-07-01", "without tracking", 2),
  priced("B1", "Beta Games", "Lightning Bolt", 1, 1.0, "2026-07-02", "without tracking", 0),
  priced("B1", "Beta Games", "Counterspell", 1, 2.0, "2026-07-02", "without tracking", 1),
  priced("B1", "Beta Games", "Brainstorm", 2, 0.5, "2026-07-02", "without tracking", 2),
  priced("C1", "Gamma Cards", "Lightning Bolt", 1, 1.0, "2026-06-01", "with tracking", 0),
  priced("C1", "Gamma Cards", "Path to Exile", 1, 3.0, "2026-06-01", "with tracking", 1),
  priced("C1", "Gamma Cards", "Swords to Plowshares", 1, 4.0, "2026-06-01", "with tracking", 2),
  priced("C1", "Gamma Cards", "Ponder", 1, 0.75, "2026-06-01", "with tracking", 3),
  priced("C1", "Gamma Cards", "Preordain", 1, 0.75, "2026-06-01", "with tracking", 4),
  priced("D1", "Delta Cards", "Urza's Saga", 1, 50.0, "2026-05-01", "without tracking", 0),
];
const TALLY_IN = [
  "Lightning Bolt",
  "Counterspell",
  "Brainstorm",
  "Path to Exile",
  "Swords to Plowshares",
  "Ponder",
  "Preordain",
  "Urza's Saga",
];
/* a Tally group literal, built here so the sort and filter cases do not
   depend on tallyGroups. Its arithmetic is plain sums, not the rule under test. */
const grpOf = (name) => {
  const items = PITEMS.filter((i) => i.name === name);
  const qty = items.reduce((s, i) => s + i.qty, 0);
  const basis = items.reduce((s, i) => s + i.price * i.qty, 0);
  return { name, items, sets: ["Test Set"], qty, basis, avg: qty ? basis / qty : 0 };
};
const TALLY = TALLY_IN.map(grpOf);
/* a package literal, one per order, in the order the orders appear */
const pkgLit = (orderId) => {
  const items = PITEMS.filter((i) => i.orderId === orderId);
  const h = items[0];
  return {
    gk: `${h.orderId}::${h.seller}`,
    orderId: h.orderId,
    seller: h.seller,
    date: h.date,
    tracking: h.tracking,
    items,
  };
};
const PKGS = ["A1", "B1", "C1", "D1"].map(pkgLit);
const A1_FULL = { "A1|0|pLightning Bolt": 1, "A1|1|pCounterspell": 1, "A1|2|pBrainstorm": 2 };
const B1_LB = { "B1|0|pLightning Bolt": 1 };
const NOW = Date.parse("2026-07-15T00:00:00Z");

const vopts = (o = {}) => ({
  query: "",
  hideDone: false,
  received: {},
  sticky: new Set(),
  revealed: new Set(),
  stampText: () => "",
  ...o,
});
const gkList = (r) => (Array.isArray(r) ? r.map((p) => p?.gk) : r);
const nameList = (r) => (Array.isArray(r) ? r.map((g) => g?.name) : r);
const oids = (r) => (Array.isArray(r) ? [...new Set(r.map((i) => i?.orderId))] : r);
const pickNames = (p) => (Array.isArray(p?.items) ? p.items.map((i) => i.name) : undefined);
const fPkg = (o, gk) => {
  const r = filterPackages(PKGS, vopts(o));
  return Array.isArray(r) ? r.find((p) => p?.gk === gk) : undefined;
};
const tRow = (o, name) => {
  const r = filterTally(TALLY, vopts(o));
  return Array.isArray(r) ? r.find((g) => g?.name === name) : undefined;
};
const tView = (o, name) => {
  const g = tRow(o, name);
  if (!g) return undefined;
  return {
    shown: Array.isArray(g.shown) ? g.shown.map((i) => i?.orderId) : g.shown,
    qty: g.qty,
    basis: g.basis,
  };
};
/* the clock must be an argument: a rule that reads Date.now throws here */
const clockFree = (run) => {
  const real = Date.now;
  Date.now = () => {
    throw new Error("clock read");
  };
  try {
    return run();
  } catch (e) {
    return `threw: ${e.message}`;
  } finally {
    Date.now = real;
  }
};

/* ── V7. Tally pools copies on the exact name (tallyGroups) ────────────── */
/* source: test/app.test.mjs group 22 (the Brainstorm and Ponder pair);
   decisions tally-pools-on-the-exact-name, tally-row-lists-its-copies,
   cost-basis-excludes-ship-and-tax */

const tg = tallyGroups(PITEMS);
const byName = (r, n) => (Array.isArray(r) ? r.find((g) => g?.name === n) : undefined);
const LB = byName(tg, "Lightning Bolt");
const BS = byName(tg, "Brainstorm");
eq(nameList(tg)?.length, 8, "V7.1 eight distinct names make eight Tally rows");
eq(
  nameList(tallyGroups([...PITEMS, priced("E1", "Echo Cards", "Urza’s Saga", 1, 50.0, "2026-07-03", "without tracking", 0)]))?.length,
  9,
  "V7.2 a curly-apostrophe name is its own row: names pool on the exact Product Name"
);
eq(
  LB && { qty: LB.qty, basis: LB.basis, avg: LB.avg, sellerCount: LB.sellerCount, orderCount: LB.orderCount },
  { qty: 3, basis: 3, avg: 1, sellerCount: 3, orderCount: 3 },
  "V7.3 Lightning Bolt pools three copies from three orders: qty 3, basis 3, avg 1"
);
eq(
  BS && { qty: BS.qty, basis: BS.basis, avg: BS.avg, sellerCount: BS.sellerCount, orderCount: BS.orderCount, sets: BS.sets },
  { qty: 4, basis: 2, avg: 0.5, sellerCount: 2, orderCount: 2, sets: ["Test Set"] },
  "V7.4 Brainstorm pools four copies: basis is price times qty, avg is basis over copies"
);
eq(
  byName(tallyGroups([...PITEMS, priced("Y9", "Abel Cards", "Brainstorm", 1, 0.5, "2026-07-02", "without tracking", 0)]), "Brainstorm")?.items?.map((i) => i.orderId),
  ["Y9", "B1", "A1"],
  "V7.5 every copy is listed, newest first, and a date tie lists the seller A to Z"
);
eq(
  byName(tallyGroups([...PITEMS, priced("Q1", "Quartz Cards", "Lightning Bolt", 1, 1.0, "2026-07-04", "without tracking", 0, "")]), "Lightning Bolt")?.sets,
  ["Test Set"],
  "V7.6 a blank set name is not listed as a set"
);
eq(
  byName(tallyGroups([priced("Z1", "Zed Cards", "Ponder", 0, 1.0, "2026-07-01", "without tracking", 0)]), "Ponder")?.avg,
  0,
  "V7.7 a row with no copies reads an average of 0, not NaN"
);
eq(
  byName(tallyGroups([{ ...PITEMS[0], shipping: 9, tax: 9 }]), "Lightning Bolt")?.basis,
  1,
  "V7.8 basis is price times qty only; shipping and tax are not in it"
);

/* ── V8. Tally sorts on six keys, as a pure function (sortTally) ───────── */
/* source: test/app.test.mjs group 22 (22.1 biggest position, 22.2 unit rate);
   decision tally-sort-keys-are-six. Keys: missing, basis, ordered, value, rate, name. */

const MISSING_ORDER = [
  "Brainstorm",
  "Lightning Bolt",
  "Counterspell",
  "Urza's Saga",
  "Swords to Plowshares",
  "Path to Exile",
  "Ponder",
  "Preordain",
];
const tNames = (k, rec = {}) => nameList(sortTally(TALLY, k, rec));
eq(tNames("missing"), MISSING_ORDER, "V8.1 Most missing: copies still owed, then dollars owed, then name");
eq(
  tNames("missing", { "A1|2|pBrainstorm": 2, "B1|2|pBrainstorm": 2 }),
  ["Lightning Bolt", "Counterspell", "Urza's Saga", "Swords to Plowshares", "Path to Exile", "Ponder", "Preordain", "Brainstorm"],
  "V8.2 a fully received row sinks to the bottom of Most missing"
);
eq(
  tNames("basis"),
  ["Urza's Saga", "Counterspell", "Swords to Plowshares", "Lightning Bolt", "Path to Exile", "Brainstorm", "Ponder", "Preordain"],
  "V8.3 Biggest position by basis, so Brainstorm (2.00) outranks Ponder (0.75), as app 22.1"
);
eq(
  tNames("ordered"),
  ["Brainstorm", "Lightning Bolt", "Counterspell", "Path to Exile", "Ponder", "Preordain", "Swords to Plowshares", "Urza's Saga"],
  "V8.4 Most ordered: copies, then name"
);
eq(
  tNames("value"),
  ["Urza's Saga", "Counterspell", "Swords to Plowshares", "Lightning Bolt", "Path to Exile", "Brainstorm", "Ponder", "Preordain"],
  "V8.5 $ remaining with nothing received follows the owed dollars"
);
eq(
  tNames("value", { "D1|0|pUrza's Saga": 1 }),
  ["Counterspell", "Swords to Plowshares", "Lightning Bolt", "Path to Exile", "Brainstorm", "Ponder", "Preordain", "Urza's Saga"],
  "V8.6 $ remaining reads the received map passed in, and a paid row sinks"
);
eq(
  tNames("rate"),
  ["Urza's Saga", "Swords to Plowshares", "Path to Exile", "Counterspell", "Lightning Bolt", "Ponder", "Preordain", "Brainstorm"],
  "V8.7 Unit rate by avg, so Ponder (0.75) outranks Brainstorm (0.50), as app 22.2"
);
eq(
  tNames("name"),
  ["Brainstorm", "Counterspell", "Lightning Bolt", "Path to Exile", "Ponder", "Preordain", "Swords to Plowshares", "Urza's Saga"],
  "V8.8 Name A to Z"
);
eq(tNames("nonsense"), MISSING_ORDER, "V8.9 an unknown key falls back to Most missing");
const sortedOut = sortTally(TALLY, "name", {});
ok(
  Array.isArray(sortedOut) && sortedOut !== TALLY && JSON.stringify(nameList(TALLY)) === JSON.stringify(TALLY_IN),
  "V8.10 the sort returns a new array and does not reorder its input"
);

/* ── V9. Packages sort on five keys (sortPackages) ─────────────────────── */
/* source: test/app.test.mjs group 24 (24.1 the $50 single leads on unit rate);
   decision package-sort-swaps-with-view. Keys: newest, oldest, value, rate, seller. */

const pOrder = (k, rec = {}) => gkList(sortPackages(PKGS, k, rec));
const NEWEST = ["B1::Beta Games", "A1::Alpha Cards", "C1::Gamma Cards", "D1::Delta Cards"];
eq(pOrder("newest"), NEWEST, "V9.1 Newest: order date, newest first");
eq(
  pOrder("oldest"),
  ["D1::Delta Cards", "C1::Gamma Cards", "A1::Alpha Cards", "B1::Beta Games"],
  "V9.2 Oldest: order date, oldest first"
);
eq(
  pOrder("value"),
  ["D1::Delta Cards", "C1::Gamma Cards", "B1::Beta Games", "A1::Alpha Cards"],
  "V9.3 $ remaining: the $50 single first, then a tie with the newer order first"
);
eq(
  pOrder("value", { "D1|0|pUrza's Saga": 1 }),
  ["C1::Gamma Cards", "B1::Beta Games", "A1::Alpha Cards", "D1::Delta Cards"],
  "V9.4 a package in full owes nothing and sinks under $ remaining"
);
eq(
  pOrder("rate"),
  ["D1::Delta Cards", "C1::Gamma Cards", "B1::Beta Games", "A1::Alpha Cards"],
  "V9.5 Unit rate: the $50 single leads, as app 24.1"
);
eq(
  pOrder("rate", { "D1|0|pUrza's Saga": 1 }),
  ["D1::Delta Cards", "C1::Gamma Cards", "B1::Beta Games", "A1::Alpha Cards"],
  "V9.6 Unit rate ignores what is received"
);
eq(pOrder("seller"), ["A1::Alpha Cards", "B1::Beta Games", "D1::Delta Cards", "C1::Gamma Cards"], "V9.7 Seller A to Z");
eq(pOrder("basis"), NEWEST, "V9.8 a Tally key is no package key, so the order falls back to newest");
eq(pOrder("missing"), NEWEST, "V9.9 the Tally key Most missing falls back to newest too");
/* the sort menu: its keys and labels, in the order both clients draw them */
eq(
  PKG_SORTS,
  [["newest", "Newest"], ["oldest", "Oldest"], ["value", "$ Remaining"], ["rate", "Unit Rate"], ["seller", "Seller A–Z"]],
  "V9.10 the Packages sort menu: five keys with their labels, in menu order"
);

/* ── V10. Search and Hide received narrow lines, never the counts ──────── */
/* source: test/app.test.mjs group 32 (32.3 header while filtered, 32.15
   reveal bypasses hideDone), group 37.30 (Find narrows the stamped list);
   decisions search-hide-keep-tally-counts, a-reveal-ignores-hidedone-too,
   stamped-filter-on-the-pipeline. The package filter reads a stamp only
   through opts.stampText, so the label constant stays in src/app.jsx. */

eq(
  gkList(filterPackages(PKGS, vopts({}))),
  ["A1::Alpha Cards", "B1::Beta Games", "C1::Gamma Cards", "D1::Delta Cards"],
  "V10.1 with no filter every package stays, in input order"
);
eq(gkList(filterPackages(PKGS, vopts({ query: "gamma" }))), ["C1::Gamma Cards"], "V10.2 a search for a seller keeps that package");
eq(pickNames(fPkg({ query: "lightning" }, "A1::Alpha Cards")), ["Lightning Bolt"], "V10.3 a search narrows the lines to the match");
eq(fPkg({ query: "lightning" }, "A1::Alpha Cards")?.hiddenByFilters, 2, "V10.4 and counts the lines it hid");
eq(gkList(filterPackages(PKGS, vopts({ query: "zzz" }))), [], "V10.5 a search that matches nothing removes every package");
eq(
  gkList(filterPackages(PKGS, vopts({ hideDone: true, received: A1_FULL }))),
  ["B1::Beta Games", "C1::Gamma Cards", "D1::Delta Cards"],
  "V10.6 Hide received drops a package whose every line is in"
);
eq(pickNames(fPkg({ hideDone: true, received: B1_LB }, "B1::Beta Games")), ["Counterspell", "Brainstorm"], "V10.7 and drops only the checked lines of a part-received package");
eq(fPkg({ hideDone: true, received: B1_LB }, "B1::Beta Games")?.hiddenByFilters, 1, "V10.8 and counts that line as hidden");
eq(
  gkList(filterPackages(PKGS, vopts({ hideDone: true, received: A1_FULL, sticky: new Set(["A1|2|pBrainstorm"]) }))),
  ["B1::Beta Games", "C1::Gamma Cards", "D1::Delta Cards"],
  "V10.9 a package in full drops at once, even with a sticky line"
);
eq(
  gkList(filterPackages(PKGS, vopts({ query: "zzz", hideDone: true, received: A1_FULL, revealed: new Set(["A1::Alpha Cards"]) }))),
  ["A1::Alpha Cards"],
  "V10.10 a revealed package ignores the search and Hide received"
);
eq(
  pickNames(fPkg({ query: "zzz", hideDone: true, received: A1_FULL, revealed: new Set(["A1::Alpha Cards"]) }, "A1::Alpha Cards")),
  ["Lightning Bolt", "Counterspell", "Brainstorm"],
  "V10.11 and shows every line of it"
);
const RUSH = (gk) => (gk === "A1::Alpha Cards" ? "Claim filed rush" : "");
eq(gkList(filterPackages(PKGS, vopts({ query: "rush", stampText: RUSH }))), ["A1::Alpha Cards"], "V10.12 a search that hits a stamp label keeps the package");
eq(
  pickNames(fPkg({ query: "rush", stampText: RUSH }, "A1::Alpha Cards")),
  ["Lightning Bolt", "Counterspell", "Brainstorm"],
  "V10.13 and keeps every line, since the stamp belongs to the package"
);
eq(
  tView({ query: "gamma" }, "Lightning Bolt"),
  { shown: ["C1"], qty: 3, basis: 3 },
  "V10.14 a search narrows the copies under a Tally row, and the row keeps its counts"
);
eq(nameList(filterTally(TALLY, vopts({ query: "zzz" }))), [], "V10.15 a search that matches no copy removes the Tally row");
eq(
  tView({ hideDone: true, received: { "A1|0|pLightning Bolt": 1 } }, "Lightning Bolt"),
  { shown: ["B1", "C1"], qty: 3, basis: 3 },
  "V10.16 Hide received hides one copy, and the row still counts all three"
);
eq(
  nameList(filterTally(TALLY, vopts({ hideDone: true, received: { "D1|0|pUrza's Saga": 1 } }))),
  TALLY_IN.filter((n) => n !== "Urza's Saga"),
  "V10.17 a Tally row with every copy in is hidden under Hide received"
);
eq(
  nameList(filterTally(TALLY, vopts({ hideDone: true, received: { "D1|0|pUrza's Saga": 1 }, sticky: new Set(["D1|0|pUrza's Saga"]) }))),
  TALLY_IN,
  "V10.18 but a just-checked copy keeps its row, so the row does not jump under the finger"
);

/* ── V11. Totals and what is outstanding per level ─────────────────────── */
/* source: test/app.test.mjs group 3 and group 37 (the masthead, "still
   missing"); decisions outstanding-value-per-level, cost-basis-excludes-ship-and-tax */

eq(
  totalsOf(PITEMS, {}),
  { total: 14, got: 0, missingVal: 67.5, val: 67.5 },
  "V11.1 the ledger holds 14 copies and $67.50 before any check-in; basis is price times qty"
);
eq(
  totalsOf(PITEMS, { "A1|0|pLightning Bolt": 1, "D1|0|pUrza's Saga": 1 }),
  { total: 14, got: 2, missingVal: 16.5, val: 67.5 },
  "V11.2 a check-in lowers what is missing, never the cost"
);
eq(
  totalsOf(PITEMS, { "D1|0|pUrza's Saga": 5 }),
  { total: 14, got: 1, missingVal: 17.5, val: 67.5 },
  "V11.3 a count over the copies ordered is clamped to the copies ordered"
);
eq(outstandingOf(PKGS[0].items, {}), { left: 4, value: 4 }, "V11.4 Alpha owes 4 copies, $4.00");
eq(
  outstandingOf(PKGS[0].items, { "A1|0|pLightning Bolt": 1 }),
  { left: 3, value: 3 },
  "V11.5 a received copy leaves the left count and its price"
);
eq(
  outstandingOf(PKGS[0].items, { "A1|2|pBrainstorm": 9 }),
  { left: 2, value: 3 },
  "V11.6 a received count over the copies ordered owes nothing more"
);
eq(outstandingOf([], {}), { left: 0, value: 0 }, "V11.7 an empty level owes nothing");

const onames = (rec) => {
  const r = outstandingNames(PITEMS, rec);
  return Array.isArray(r) ? [...r].sort((a, b) => (a.nk < b.nk ? -1 : a.nk > b.nk ? 1 : 0)) : r;
};
const oneN = (r, nk) => (Array.isArray(r) ? r.find((x) => x?.nk === nk) : undefined);
const EXPECTED_NAMES = [
  { nk: "brainstorm", name: "Brainstorm", qty: 4, sellerCount: 2 },
  { nk: "counterspell", name: "Counterspell", qty: 2, sellerCount: 2 },
  { nk: "lightning bolt", name: "Lightning Bolt", qty: 3, sellerCount: 3 },
  { nk: "path to exile", name: "Path to Exile", qty: 1, sellerCount: 1 },
  { nk: "ponder", name: "Ponder", qty: 1, sellerCount: 1 },
  { nk: "preordain", name: "Preordain", qty: 1, sellerCount: 1 },
  { nk: "swords to plowshares", name: "Swords to Plowshares", qty: 1, sellerCount: 1 },
  { nk: "urza s saga", name: "Urza's Saga", qty: 1, sellerCount: 1 },
];
eq(onames({}), EXPECTED_NAMES, "V11.8 outstanding names pool the copies still owed, with the sellers that owe them");
eq(
  onames({ "A1|0|pLightning Bolt": 1, "B1|0|pLightning Bolt": 1, "C1|0|pLightning Bolt": 1 }),
  EXPECTED_NAMES.filter((x) => x.nk !== "lightning bolt"),
  "V11.9 a name with no copy owed leaves the list"
);
eq(
  oneN(outstandingNames([...PITEMS, priced("E1", "Echo Cards", "Urza’s Saga", 2, 50.0, "2026-07-03", "without tracking", 0)], {}), "urza s saga"),
  { nk: "urza s saga", name: "Urza's Saga", qty: 3, sellerCount: 2 },
  "V11.10 a curly and a straight apostrophe fold into one name; the first name seen is kept"
);
eq(packagesDone(PKGS, {}), 0, "V11.11 with nothing received no package is done");
eq(packagesDone(PKGS, A1_FULL), 1, "V11.12 a package with every line in counts as done");

/* ── V12. The date range, canceled and refund exclusions, the stamped source */
/* source: test/app.test.mjs group 37 (37.16 a refund leaves the list, 37.18
   canceled count, 37.70 a refund is not a candidate); decisions
   date-filter-spans-ledger-views, canceled-orders-leave-the-list,
   a-refund-leaves-every-count, stamped-filter-on-the-pipeline */

eq(dateRange({ preset: "all" }, NOW), null, "V12.1 All time is no range");
eq(
  dateRange({ preset: "custom", from: "2026-07-01", to: "2026-07-02" }, NOW),
  { from: Date.parse("2026-07-01"), to: Date.parse("2026-07-02") + 86399999 },
  "V12.2 a picked custom range runs from the start of its first day to the end of its last"
);
eq(dateRange({ preset: "custom", from: "", to: "" }, NOW), null, "V12.3 a custom range with no dates is no range");
eq(
  dateRange({ preset: "custom", from: "2026-07-01", to: "" }, NOW),
  { from: Date.parse("2026-07-01"), to: null },
  "V12.4 an open-ended custom range has no end"
);
eq(dateRange({ preset: "days", days: "10" }, NOW), { from: NOW - 10 * DAY, to: null }, "V12.5 Last N days counts back from now");
eq(dateRange({ preset: "days", days: "" }, NOW), null, "V12.6 Last with no day count is no range");
eq(dateRange({ preset: 30 }, NOW), { from: NOW - 30 * DAY, to: null }, "V12.7 a fixed preset counts back from now");
eq(dateRange({ preset: "30" }, NOW), { from: NOW - 30 * DAY, to: null }, "V12.8 a preset read as a string counts the same");
eq(
  clockFree(() => dateRange({ preset: 30 }, NOW)),
  { from: NOW - 30 * DAY, to: null },
  "V12.9 the range reads the clock only through its now argument"
);

eq(oids(inRange(PITEMS, { from: Date.parse("2026-06-15"), to: null })), ["A1", "B1"], "V12.10 a range from a start date drops the older orders");
eq(
  oids(inRange(PITEMS, { from: null, to: Date.parse("2026-07-01") + 86399999 })),
  ["A1", "C1", "D1"],
  "V12.11 a range to a date keeps that whole day and drops the later orders"
);
eq(
  oids(inRange([...PITEMS, priced("U1", "Undated Co", "Ponder", 1, 0.75, "not a date", "without tracking", 0)], { from: Date.parse("2026-06-15"), to: null })),
  ["A1", "B1", "U1"],
  "V12.12 an undated row stays visible in a range"
);
eq(inRange(PITEMS, null)?.length, 12, "V12.13 no range keeps every line");

const X_CANCEL = [
  priced("X1", "Xray", "Ponder", 3, 2.0, "2026-07-01", "Canceled", 0),
  priced("X2", "Xray", "Ponder", 1, 1.0, "2026-07-01", "Cancelled by seller", 0),
  priced("X3", "Xray", "Ponder", 1, 1.0, "2026-07-01", "CANCEL", 0),
];
eq(oids(dropCanceled([...PITEMS, ...X_CANCEL])), ["A1", "B1", "C1", "D1"], "V12.14 a canceled order leaves the list, whatever the case of its status");
eq(
  totalsOf(dropCanceled([...PITEMS, ...X_CANCEL]), {}),
  { total: 14, got: 0, missingVal: 67.5, val: 67.5 },
  "V12.15 and leaves every count: a canceled order adds nothing to the totals"
);
const CANCEL_PAIR = [
  priced("E1", "Echo", "Ponder", 1, 0.75, "2026-07-03", "Canceled", 0),
  priced("F1", "Foxtrot", "Ponder", 1, 0.75, "2026-07-05", "Canceled", 0),
];
eq(gkList(canceledPackagesOf([...PITEMS, ...CANCEL_PAIR])), ["F1::Foxtrot", "E1::Echo"], "V12.16 canceled packages are listed newest first");
eq(
  Object.keys(canceledPackagesOf([...PITEMS, ...CANCEL_PAIR])?.[0] || {}).sort(),
  ["date", "gk", "items", "orderId", "seller"],
  "V12.17 a canceled package carries its order, seller, date and lines"
);

eq(oids(dropGks(PITEMS, new Set(["A1::Alpha Cards"]))), ["B1", "C1", "D1"], "V12.18 a refunded package leaves the live list");
eq(totalsOf(dropGks(PITEMS, new Set(["A1::Alpha Cards"])), {})?.total, 10, "V12.19 and leaves every count: 14 copies less Alpha's 4");
eq(dropGks(PITEMS, new Set())?.length, 12, "V12.20 an empty refund set removes nothing");
eq(
  gkList(stampedPackagesOf(PITEMS, new Set(["A1::Alpha Cards"]))),
  ["A1::Alpha Cards"],
  "V12.21 the stamped list holds only the stamped package"
);

/* ── V13. Gaps the S3 builder found. Green on main; each names its mutant. ─ */
/* V13.1 mutant: drop the `q ? ... : 0` guard in the rate key, so a package with no copies rates NaN */
const ZERO = {
  gk: "Z1::Zed Cards",
  orderId: "Z1",
  seller: "Zed Cards",
  date: "2026-07-03",
  tracking: "without tracking",
  items: [priced("Z1", "Zed Cards", "Nothing Card", 0, 9.0, "2026-07-03", "without tracking", 0)],
};
eq(
  gkList(sortPackages([ZERO, ...PKGS], "rate", {})),
  ["D1::Delta Cards", "C1::Gamma Cards", "B1::Beta Games", "A1::Alpha Cards", "Z1::Zed Cards"],
  "V13.1 Unit rate: a package with no copies rates 0 and sinks to the bottom, never NaN"
);

/* V13.2 mutant: drop `|| sticky.has(it.key)` from the line filter, so a sticky line in a part-received package is hidden */
eq(
  pickNames(fPkg({ hideDone: true, received: B1_LB, sticky: new Set(["B1|0|pLightning Bolt"]) }, "B1::Beta Games")),
  ["Lightning Bolt", "Counterspell", "Brainstorm"],
  "V13.2 Hide received keeps a sticky line in a part-received package"
);
eq(
  fPkg({ hideDone: true, received: B1_LB, sticky: new Set(["B1|0|pLightning Bolt"]) }, "B1::Beta Games")?.hiddenByFilters,
  0,
  "V13.3 and hides nothing, since the sticky line keeps every line of it"
);

/* V13.4 mutant: drop `hideDone &&` from the whole-row gate in filterTally, so a fully received row vanishes with Hide received off */
const URZA_IN = { "D1|0|pUrza's Saga": 1 };
eq(
  nameList(filterTally(TALLY, vopts({ received: URZA_IN }))),
  TALLY_IN,
  "V13.4 with Hide received off, a Tally row with every copy in still shows"
);
eq(
  tView({ received: URZA_IN }, "Urza's Saga"),
  { shown: ["D1"], qty: 1, basis: 50 },
  "V13.5 and shows its copy, with its counts"
);

/* V13.6 mutant: drop `n <= 0` from the days branch, so a negative count reads as a range starting in the future */
eq(dateRange({ preset: "days", days: "-5" }, NOW), null, "V13.6 Last with a negative day count is no range");

/* V13.7 mutant: `t >= range.to` in inRange, so the exact upper bound drops its own day */
const EDGE = [
  priced("G0", "Golf Cards", "Ponder", 1, 0.75, "2026-06-30", "without tracking", 0),
  priced("G1", "Golf Cards", "Ponder", 1, 0.75, "2026-07-01", "without tracking", 0),
  priced("G2", "Golf Cards", "Ponder", 1, 0.75, "2026-07-02", "without tracking", 0),
];
eq(
  oids(inRange(EDGE, { from: null, to: Date.parse("2026-07-01") })),
  ["G0", "G1"],
  "V13.7 a row dated exactly on the upper bound stays; the day after drops"
);

/* V13.8 mutant: count orderIds, not sellers, in sellerCount */
const TWO_ORDERS = [
  priced("H1", "Hotel Cards", "Ponder", 1, 0.75, "2026-07-01", "without tracking", 0),
  priced("H2", "Hotel Cards", "Ponder", 1, 0.75, "2026-07-02", "without tracking", 0),
  priced("I1", "India Cards", "Ponder", 1, 0.75, "2026-07-03", "without tracking", 0),
];
eq(
  oneN(outstandingNames(TWO_ORDERS, {}), "ponder"),
  { nk: "ponder", name: "Ponder", qty: 3, sellerCount: 2 },
  "V13.8 three orders from two sellers: sellerCount is 2, not the order count of 3"
);

/* V13.9 mutant: `some` for `every` in packagesDone, so a part-received package counts */
eq(packagesDone(PKGS, B1_LB), 0, "V13.9 a part-received package is not done");
eq(
  packagesDone(PKGS, { ...A1_FULL, ...B1_LB }),
  1,
  "V13.10 one done package and one part-received package count as one"
);

/* ---------- N5: check-in toggle and "N of M" clamp ---------- */

/* V14.1 a line with nothing in toggles to its full quantity */
eq(toggleCount(0, 1), 1, "V14.1a nothing in, one copy: check in the one copy");
eq(toggleCount(0, 3), 3, "V14.1b nothing in, three copies: check in all three");

/* V14.2 a full line toggles back to zero */
eq(toggleCount(1, 1), 0, "V14.2a full line: un-check to zero");
eq(toggleCount(2, 2), 0, "V14.2b full multi-copy line: un-check to zero");

/* V14.3 a partial line is not done, so a tap checks the whole line in */
eq(toggleCount(1, 3), 3, "V14.3 partial line: a tap checks in the full quantity");

/* V14.4 an over-count is still done, so it toggles to zero, not to qty */
eq(toggleCount(3, 2), 0, "V14.4 over-count (3 of 2) is done: toggle to zero");

/* V14.5 the label reads "N of M" for in-range counts */
eq(countLabel(0, 1), "0 of 1", "V14.5a none in");
eq(countLabel(1, 3), "1 of 3", "V14.5b partial");
eq(countLabel(3, 3), "3 of 3", "V14.5c full");

/* V14.6 mutant: the label prints the raw count, so an over-count reads "3 of 2" */
eq(countLabel(3, 2), "2 of 2", "V14.6 an over-count clamps to the quantity, never 3 of 2");

/* V14.7 isDone is true exactly when the count is in: the done state the rows show */
eq(isDone(0, 1), false, "V14.7a nothing in is not done");
eq(isDone(1, 1), true, "V14.7b a full line is done");
eq(isDone(1, 3), false, "V14.7c a partial line is not done");
eq(isDone(3, 2), true, "V14.7d an over-count is done");
/* V14.8 mutant: done as `got > qty` would leave a full line not done */
eq(isDone(2, 2), true, "V14.8 a full multi-copy line is done, not only an over-count");

/* ---------- N6: one money format for both clients ---------- */

/* V15.1 a half-cent tie rounds up. 0.125 is exact in binary, so half-even
   rounding (Swift's formatted(), Intl with roundingMode halfEven) gives "$0.12" */
eq(money(0.125), "$0.13", "V15.1 a half-cent tie rounds up: 0.125 is $0.13, not $0.12");

/* V15.2 the decimal value decides, not the binary one. 1.005 is stored a hair
   under 1.005, so toFixed(2) and a Math.round(n * 100) port both give "$1.00" */
eq(money(1.005), "$1.01", "V15.2 1.005 is $1.01: round on the decimal value, not the binary one");

/* V15.3 mutant: no padding, so a whole figure loses its cents */
eq(money(2.5), "$2.50", "V15.3a one decimal pads to two");
eq(money(50), "$50.00", "V15.3b a whole figure shows .00");
eq(money(0), "$0.00", "V15.3c zero shows $0.00");

/* V15.4 mutant: toFixed(2), which drops the thousands grouping */
eq(money(1234567.891), "$1,234,567.89", "V15.4 thousands are grouped, cents kept");

/* V15.5 the Tally row's own figure: two copies at $0.10 and $0.15 average
   $0.125, the tie the native row got wrong. The rule must round what tallyGroups hands it. */
const tieGroup = tallyGroups([
  priced("T1", "Tie Cards", "Tie Card", 1, 0.1, "2026-07-01", "without tracking", 0),
  priced("T2", "Tie Games", "Tie Card", 1, 0.15, "2026-07-02", "without tracking", 0),
])?.[0];
eq(tieGroup?.avg, 0.125, "V15.5a control: the pooled average is exactly 0.125");
eq(money(tieGroup?.avg), "$0.13", "V15.5b the Tally unit rate for $0.10 and $0.15 reads $0.13");

/* ---------- N8: the masthead's compact value figure ---------- */

/* V16.1 under 1k: whole dollars, rounded, never cents */
eq(compact(0), "0", "V16.1a zero");
eq(compact(27), "27", "V16.1b a whole figure");
eq(compact(101.4), "101", "V16.1c cents round away");
eq(compact(67.5), "68", "V16.1d a half rounds up");
eq(compact(999), "999", "V16.1e the top of the whole-dollar range");

/* V16.2 thousands: k, at most two decimals, trailing zeros trimmed */
eq(compact(1000), "1k", "V16.2a exactly 1k");
eq(compact(4000), "4k", "V16.2b a round thousand loses its zeros");
eq(compact(63450), "63.45k", "V16.2c two decimals stay");
eq(compact(118600), "118.6k", "V16.2d one trailing zero is trimmed");
eq(compact(100240), "100.24k", "V16.2e the six-figure case that has to fit");
eq(compact(12345.678), "12.35k", "V16.2f a third decimal rounds");

/* V16.3 millions */
eq(compact(1200000), "1.2M", "V16.3a millions use M");
eq(compact(2000000), "2M", "V16.3b a round million loses its zeros");
eq(compact(1234567), "1.23M", "V16.3c two decimals");

/* V16.4 a negative figure picks its unit by size, not by sign */
eq(compact(-4000), "-4k", "V16.4a negative thousands");
eq(compact(-27), "-27", "V16.4b negative whole dollars");

/* ---------- N15: the package card's text forms ---------- */

/* Every expected string below was produced by running the web card's own
   expression (src/app.jsx PackageCard and ItemRow) on the same input, not worked
   out by hand. U+00D7 is the times sign, U+00B7 the middle dot, U+2014 the em dash. */
const ORDERS = "https://store.tcgplayer.com/myaccount/orderhistory?SearchString=";

/* V17.1 the owner's own example id, unchanged */
eq(
  tcgplayerOrderUrl("025F898A-605522-F2EDE"),
  `${ORDERS}025F898A-605522-F2EDE`,
  "V17.1 the owner's example id goes through as written"
);

/* V17.2 every character a query string reads as syntax is escaped. Mutants:
   no encoding; a query-allowed set (leaves & = + / ? raw); encodeURI (leaves
   & = + / ? # raw). A raw + reads as a space on the server. */
eq(tcgplayerOrderUrl("A&B=C"), `${ORDERS}A%26B%3DC`, "V17.2a & and = are escaped");
eq(tcgplayerOrderUrl("a+b"), `${ORDERS}a%2Bb`, "V17.2b + is escaped, or the server reads a space");
eq(tcgplayerOrderUrl("a b"), `${ORDERS}a%20b`, "V17.2c a space is %20, not +");
eq(tcgplayerOrderUrl("a/b?c#d"), `${ORDERS}a%2Fb%3Fc%23d`, "V17.2d / ? # are escaped");
eq(tcgplayerOrderUrl("50%"), `${ORDERS}50%25`, "V17.2e % is escaped");

/* V17.3 the marks encodeURIComponent leaves alone stay literal. Mutant: an
   alphanumerics-only escape, which prints a URL the web does not */
eq(
  tcgplayerOrderUrl("it's (x)!~*_.-"),
  `${ORDERS}it's%20(x)!~*_.-`,
  "V17.3 ' ( ) ! ~ * _ . - stay literal"
);

/* V17.4 non-ASCII is escaped as UTF-8 bytes */
eq(tcgplayerOrderUrl("é"), `${ORDERS}%C3%A9`, "V17.4a e-acute is %C3%A9");
eq(tcgplayerOrderUrl("日本"), `${ORDERS}%E6%97%A5%E6%9C%AC`, "V17.4b two CJK characters are six bytes");

/* V17.5 no id still gives the search page, with an empty term */
eq(tcgplayerOrderUrl(""), ORDERS, "V17.5 an empty id is an empty SearchString");

/* the pill reads only key, qty and price from a line */
const cardLine = (key, qty, price) => ({ key, qty, price });
const CARD = [cardLine("a", 1, 1), cardLine("b", 1, 2), cardLine("c", 2, 0.5)];

/* V18.1 nothing in: every copy is owed, at cents */
eq(packagePill(CARD, {}), "4 left · $4.00", "V18.1 nothing in: 4 copies left, $4.00");

/* V18.2 a whole line in leaves its copies and its price out */
eq(packagePill(CARD, { b: 1 }), "3 left · $2.00", "V18.2 the $2 line is in: 3 left, $2.00");

/* V18.3 N counts copies, not lines: one of two copies in leaves one owed */
eq(packagePill(CARD, { c: 1 }), "3 left · $3.50", "V18.3 one of two copies in: 3 left, $3.50");

/* V18.4 an over-count clamps per line, so it cannot hide copies owed on another line */
eq(packagePill(CARD, { c: 5 }), "2 left · $3.00", "V18.4 5 of 2 counts as 2: the other lines still owe 2");

/* V18.5 nothing owed: no pill, never "0 left". Mutants: the string with 0; "" */
eq(packagePill(CARD, { a: 1, b: 1, c: 2 }), null, "V18.5a every copy in: null");
eq(packagePill(CARD, { a: 9, b: 9, c: 9 }), null, "V18.5b every line over-counted: null");
eq(packagePill([], {}), null, "V18.5c a package with no lines: null");

/* V18.6 a count for a key the package does not hold changes nothing */
eq(packagePill(CARD, { zzz: 4 }), "4 left · $4.00", "V18.6 a stray received key is ignored");

/* V18.7 under $100 the figure keeps its cents */
const one = (price, qty = 1) => [cardLine("x", qty, price)];
eq(packagePill(one(99.99), {}), "1 left · $99.99", "V18.7a $99.99 keeps cents");
eq(packagePill(one(99.5), {}), "1 left · $99.50", "V18.7b $99.50 keeps the trailing zero");
eq(packagePill(one(0), {}), "1 left · $0.00", "V18.7c a free card is $0.00");

/* V18.8 from $100 the cents go. Mutants: `> 100`; cents kept at $100 and up. 100.5
   rounds up as Math.round does, where a half-even port prints $100 */
eq(packagePill(one(100), {}), "1 left · $100", "V18.8a exactly $100 is whole dollars");
eq(packagePill(one(100.4), {}), "1 left · $100", "V18.8b $100.40 rounds down");
eq(packagePill(one(100.5), {}), "1 left · $101", "V18.8c $100.50 rounds up, not to even");
eq(packagePill(one(60, 2), {}), "2 left · $120", "V18.8d two copies at $60 add to $120");

/* V18.9 thousands are grouped, in en-US whatever the device locale. Mutant: no grouping */
eq(packagePill(one(1234.56), {}), "1 left · $1,235", "V18.9a $1,234.56 is $1,235");
eq(packagePill(one(12345), {}), "1 left · $12,345", "V18.9b $12,345 groups once");

/* V18.10 the value counts copies still owed, not the whole line */
eq(
  packagePill([cardLine("x", 3, 10)], { x: 1 }),
  "2 left · $20.00",
  "V18.10 3 copies at $10 with 1 in: 2 left, $20.00"
);

/* the detail line reads only qty, set, finish and condition */
const detailOf = (qty, set, finish, condition) => ({ qty, set, finish, condition });

/* V19.1 one copy has no times sign; the order is set, finish, condition */
eq(
  itemDetail(detailOf(1, "Alpha", "Foil", "Near Mint")),
  "Alpha · Foil · Near Mint",
  "V19.1 one copy: set, finish, condition"
);

/* V19.2 more than one copy leads with the times sign and the count */
eq(
  itemDetail(detailOf(2, "Alpha", "Foil", "Near Mint")),
  "×2 · Alpha · Foil · Near Mint",
  "V19.2 two copies: x2 first"
);

/* V19.3 an empty part is left out with its separator. Mutant: join without filter, which prints " ·  · " */
eq(
  itemDetail(detailOf(3, "Alpha", "", "Near Mint")),
  "×3 · Alpha · Near Mint",
  "V19.3a no finish: no double separator"
);
eq(itemDetail(detailOf(1, "", "", "Near Mint")), "Near Mint", "V19.3b only a condition: no separator at all");
eq(itemDetail(detailOf(1, "", "Foil", "")), "Foil", "V19.3c only a finish");

/* V19.4 nothing to say: a dash for one copy, the count alone for several */
eq(itemDetail(detailOf(1, "", "", "")), "—", "V19.4a nothing: an em dash");
eq(itemDetail(detailOf(2, "", "", "")), "×2", "V19.4b two copies and nothing else: x2, no dash");

/* V20.1 a line with more than one copy reads got/qty, the way the web stepper prints it */
eq(gotQty(1, 3), "1/3", "V20.1a one of three in: 1/3");
eq(gotQty(0, 2), "0/2", "V20.1b none of two in: 0/2");
eq(gotQty(2, 2), "2/2", "V20.1c both in: 2/2");

/* V20.2 a one-copy line has no read-out. Mutant: "0/1" or "1/1" for qty 1 */
eq(gotQty(0, 1), null, "V20.2a one copy, none in: null");
eq(gotQty(1, 1), null, "V20.2b one copy, in: null");

/* V21 the masthead's count line, one wording for the web and native (Step 5). Every expected
   string is a literal with \u00B7 spelled out, so a lookalike dot cannot pass. The counts hold a
   different number in each field, so a view that reads another view's count fails. */
const DOT = "\u00B7";
const counts = (packages, uniqueItems, envelopes) => ({ packages, uniqueItems, envelopes });
const RANGE = { from: Date.parse("2026-06-10"), to: Date.parse("2026-08-31") + 86399999 };

/* V21.1 Packages: "N packages", plural at every N. Mutant: "1 package" */
eq(countLine("packages", counts(4, 8, 2), null), `4 packages ${DOT} autosaves`, "V21.1a four packages");
eq(countLine("packages", counts(1, 8, 2), null), `1 packages ${DOT} autosaves`, "V21.1b one package still reads packages");
eq(countLine("packages", counts(0, 8, 2), null), `0 packages ${DOT} autosaves`, "V21.1c none reads 0 packages");

/* V21.2 Ledger takes the Packages form. Mutant: the Tally or Orphaned form, or an empty line */
eq(countLine("ledger", counts(4, 8, 2), null), `4 packages ${DOT} autosaves`, "V21.2a ledger, four packages");
eq(countLine("ledger", counts(1, 8, 2), null), `1 packages ${DOT} autosaves`, "V21.2b ledger, one package, still plural");

/* V21.3 Tally: "N unique item(s)", singular at 1 only. Mutants: always plural, plural at 1 */
eq(countLine("items", counts(4, 8, 2), null), `8 unique items ${DOT} autosaves`, "V21.3a eight unique items");
eq(countLine("items", counts(4, 1, 2), null), `1 unique item ${DOT} autosaves`, "V21.3b one unique item is singular");
eq(countLine("items", counts(4, 2, 2), null), `2 unique items ${DOT} autosaves`, "V21.3c two unique items");
eq(countLine("items", counts(4, 0, 2), null), `0 unique items ${DOT} autosaves`, "V21.3d none is plural");

/* V21.4 Orphaned: "N envelope(s) waiting", singular at 1 only */
eq(countLine("mystery", counts(4, 8, 2), null), `2 envelopes waiting ${DOT} autosaves`, "V21.4a two envelopes waiting");
eq(countLine("mystery", counts(4, 8, 1), null), `1 envelope waiting ${DOT} autosaves`, "V21.4b one envelope is singular");
eq(countLine("mystery", counts(4, 8, 0), null), `0 envelopes waiting ${DOT} autosaves`, "V21.4c none is plural");

/* V21.5 a range adds " in range" before " · autosaves" on Packages, Ledger and Tally. Mutant: after autosaves */
eq(countLine("packages", counts(2, 3, 1), RANGE), `2 packages in range ${DOT} autosaves`, "V21.5a packages in range");
eq(countLine("ledger", counts(2, 3, 1), RANGE), `2 packages in range ${DOT} autosaves`, "V21.5b ledger in range");
eq(countLine("items", counts(2, 3, 1), RANGE), `3 unique items in range ${DOT} autosaves`, "V21.5c tally in range");
eq(countLine("items", counts(2, 1, 1), RANGE), `1 unique item in range ${DOT} autosaves`, "V21.5d one unique item in range");

/* V21.6 Orphaned never says "in range": envelopes are not cut by the date filter */
eq(countLine("mystery", counts(2, 3, 2), RANGE), `2 envelopes waiting ${DOT} autosaves`, "V21.6 orphaned ignores the range");

/* V21.7 the range is read as present or not. null and undefined add nothing, so native, which
   has no date filter yet, passes null and never prints "in range". Mutant: any object test that
   lets an undefined range through */
eq(countLine("packages", counts(4, 8, 2)), `4 packages ${DOT} autosaves`, "V21.7a no range argument adds nothing");
eq(countLine("items", counts(4, 8, 2), undefined), `8 unique items ${DOT} autosaves`, "V21.7b an undefined range adds nothing");
eq(countLine("packages", counts(4, 8, 2), { from: 1, to: null }), `4 packages in range ${DOT} autosaves`, "V21.7c an open-ended range counts as a range");

/* V21.8 the line is one string, since Swift reads it as JSON. Mutant: an object or an array */
ok(typeof countLine("packages", counts(4, 8, 2), null) === "string", "V21.8 the line is a string");

/* ── V30 to V34. Card in Hand rules (duo-card-in-hand, new-envelope-ends-an-envelope,
   lost-mail-flags-use-order-date). Red until the duo-hand-rules builder adds these exports.

   CONTRACT. The exports go at the end of src/view-rules.mjs. Each takes its state as
   arguments, and none reads the clock except through its `now`.
     handHits(items, query, received, refundedGks) -> [gk, ...]
       items: the parseItems shape. received: {itemKey: copies in}. refundedGks: a Set of gk.
       A package hits when one of its items has copies outstanding (qty > received), is not
       canceled (tracking starts "cancel"), is not in refundedGks, and lineHit(item, q) holds,
       where q is the query trimmed and lowercased. lineHit is the web's search, in
       src/view-rules.mjs: a substring, case-insensitive, of the name, set, seller or order id.
       Reuse it. An empty query is not pinned.
       Result: gk strings in groupPackages order (order date newest first, then seller name).
     handStep(items, received, refundedGks, held, typed) -> {action, gk, plan, held, card, heldCopies}
       held: a list of {name, qty}, names normalized, qty the copies held; null is read as [].
       typed: a name. Names match by normName equality.
       Open envelopes: the packages of items that are not canceled, not in refundedGks, and
       hold copies still outstanding under the name.
       card: normName(typed) when typed names one or more open envelopes, else null.
       "none": typed is blank and held is empty. gk, plan, card and heldCopies null; held [].
       "hold": typed is blank and held is not empty, or typed names no open envelope. held is
               unchanged; gk, plan, card and heldCopies null.
       "hold": typed names two or more open envelopes. held is the list with typed added: +1 on
               its name, else appended as {name, qty: 1}. gk, plan and heldCopies null.
       "post": typed names exactly one open envelope P.
               entries = the held list with typed added the same way, held entries first.
               plan = matchEnvelope(entries, the whole of P, received).plan.
               held: each name loses the copies the plan takes for it, and a name at 0 drops out.
               The typed name loses max(0, taken - 1), since the typed card takes first. A name P
               owes no copy of keeps its count. heldCopies = the plan's copies minus 1.
               gk = P's gk. card = normName(typed). This is an offer: a tap posts it.
     pastTransit(items, received, stampedGks, now) -> [{gk, tier, days, claimBy}, ...]
       A package is listed when it is untracked, not fully received (some item short of qty),
       not in stampedGks, and lostMail(date, tracking, false, now) is not null (14 days or more).
       Canceled lines drop before grouping, as the web does, so a package takes its tracking
       from its other lines.
       Order: groupPackages order, so the oldest is last. tier and days come from lostMail.
       claimBy is the order's calendar date plus 30 days, as "YYYY-MM-DD", with no time zone
       shift. Rows may hold other fields.
   Sets cross the Swift bridge as {"$set": [...]}. The Swift case is in HandRulesBundleTests.swift. */

const handHits = fn("handHits");
const handStep = fn("handStep");
const pastTransit = fn("pastTransit");


/* ── V30 handHits: a typed name finds the packages that hold it, and skips received,
   canceled and refunded mail. Mutants: no received check (H2 listed), no cancel check (H3),
   no refund check (H4), a word-start match (the mid-word "ghtn" misses), a case-sensitive match. */
const v30 = [
  ...group("H1", "Alpha Cards", "2026-07-01", "with tracking", [["Lightning Bolt", 1]]),
  ...group("H2", "Beta Games", "2026-07-02", "with tracking", [["Lightning Bolt", 1]]),
  ...group("H3", "Gamma Cards", "2026-07-03", "canceled", [["Lightning Bolt", 1]]),
  ...group("H4", "Delta Cards", "2026-07-04", "with tracking", [["Lightning Bolt", 1]]),
  ...group("H5", "Epsilon Cards", "2026-07-05", "with tracking", [["Path to Exile", 1]]),
  ...group("H6", "Zeta Cards", "2026-07-10", "without tracking", [["Lightning Bolt", 1]]),
];
const v30Received = { [v30[1].key]: 1 };
const v30Refunded = new Set(["H4::Delta Cards"]);
const hitsFor = (query) => handHits(v30, query, v30Received, v30Refunded);
const HIT_GKS = ["H6::Zeta Cards", "H1::Alpha Cards"];
eq(hitsFor("light"), HIT_GKS, "V30.1 a name hits; received, canceled and refunded mail is skipped");
eq(hitsFor("bolt"), HIT_GKS, "V30.2 a word after the first hits");
eq(hitsFor("LIGHT"), HIT_GKS, "V30.3 the match ignores case");
eq(hitsFor("ghtn"), HIT_GKS, "V30.4 a fragment inside a word hits, as the web search does");
eq(hitsFor("path to ex"), ["H5::Epsilon Cards"], "V30.5 a multi-word query matches a name in order");

/* ── V31 handStep: a name two open envelopes share is held, with no plan.
   Mutant: a post, or a plan, on a shared name. */
const v31 = [
  ...group("S1", "Alpha Cards", "2026-07-01", "with tracking", [["Lightning Bolt", 1], ["Path to Exile", 1]]),
  ...group("S2", "Beta Games", "2026-07-02", "with tracking", [["Lightning Bolt", 1], ["Counterspell", 1]]),
];
const v31Shared = handStep(v31, {}, new Set(), null, "Lightning Bolt");
eq(v31Shared?.action, "hold", "V31.1 a name two open envelopes share is held");
eq(v31Shared?.plan, null, "V31.2 a held shared name has no plan");
eq(v31Shared?.gk, null, "V31.3 a held shared name names no envelope");
eq(v31Shared?.held, [{ name: "lightning bolt", qty: 1 }], "V31.4 the held list is the normalized card name, one copy");
eq(v31Shared?.card, "lightning bolt", "V31.5 the hold names its card, the normalized typed name");

/* V31.6 and V31.7: a second shared name joins the list after the first; the same shared name
   typed again goes to two copies. Mutants: the new name replaces the list, or the copy is dropped. */
const v31Two = [
  ...group("S1", "Alpha Cards", "2026-07-01", "with tracking", [["Lightning Bolt", 1], ["Path to Exile", 1], ["Mind Stone", 1]]),
  ...group("S2", "Beta Games", "2026-07-02", "with tracking", [["Lightning Bolt", 1], ["Mind Stone", 1], ["Counterspell", 1]]),
];
const v31Second = handStep(v31Two, {}, new Set(), [{ name: "lightning bolt", qty: 1 }], "Mind Stone");
eq(v31Second?.action, "hold", "V31.6a a second shared name is held");
eq(v31Second?.held, [{ name: "lightning bolt", qty: 1 }, { name: "mind stone", qty: 1 }], "V31.6b the second name joins the list, after the first");
eq(v31Second?.card, "mind stone", "V31.6c the second hold names its card");
const v31Again = handStep(v31Two, {}, new Set(), [{ name: "lightning bolt", qty: 1 }], "Lightning Bolt");
eq(v31Again?.action, "hold", "V31.7a a shared name held and typed again is held");
eq(v31Again?.held, [{ name: "lightning bolt", qty: 2 }], "V31.7b the same shared name typed again goes to two copies");

/* ── V32 handStep: the next card that names one envelope decides the held name. The plan
   takes copies from that envelope only. Mutants: a plan pooled over S1 and S2, no post. */
const v32Decide = handStep(v31, {}, new Set(), [{ name: "lightning bolt", qty: 1 }], "Path to Exile");
eq(v32Decide?.action, "post", "V32.1 the next card names one envelope, so the card posts");
eq(v32Decide?.gk, "S1::Alpha Cards", "V32.2 the post names the envelope that holds both cards");
eq(planOf(v32Decide), ["S1|0|pLightning Bolt=1", "S1|1|pPath to Exile=1"], "V32.3 the plan takes the held copy from S1, not S2");
eq(v32Decide?.held, [], "V32.4 no name is held after a post that takes its only copy");
eq(planOf(handStep(v31, {}, new Set(), null, "Path to Exile")), ["S1|1|pPath to Exile=1"], "V32.5 a card that names one envelope alone posts its own copy");

/* V32.13 to V32.20: the post against a list. One envelope takes each held name it owes; a held
   name it does not owe stays; a held name with more copies keeps the rest; the copy for a single
   envelope is taken once (the P5 guard). Mutants: the post clears the list, a held name the
   envelope does not owe is dropped, the copies beyond P's are lost, heldCopies counts the typed
   card, the held and typed entries go to matchEnvelope apart so one copy is taken twice. */
const v32Multi = [
  ...group("M1", "Alpha Cards", "2026-07-01", "with tracking", [["Lightning Bolt", 1], ["Path to Exile", 1], ["Mind Stone", 1]]),
  ...group("M2", "Beta Games", "2026-07-02", "with tracking", [["Lightning Bolt", 1], ["Mind Stone", 1]]),
  ...group("M3", "Gamma Cards", "2026-07-03", "with tracking", [["Sol Ring", 1]]),
];
const v32Owes = handStep(v32Multi, {}, new Set(), [{ name: "lightning bolt", qty: 1 }, { name: "sol ring", qty: 1 }], "Path to Exile");
eq(v32Owes?.action, "post", "V32.13a a typed card naming one envelope posts with a list held");
eq(v32Owes?.gk, "M1::Alpha Cards", "V32.13b the post names the one envelope that holds the typed card");
eq(planOf(v32Owes), ["M1|0|pLightning Bolt=1", "M1|1|pPath to Exile=1"], "V32.14 the post takes the held name M1 owes, and not the one M1 does not");
eq(v32Owes?.held, [{ name: "sol ring", qty: 1 }], "V32.15 a held name the envelope does not owe stays held");
eq(v32Owes?.heldCopies, 1, "V32.16 heldCopies is the plan's two copies less the typed card's own");
eq(v32Owes?.card, "path to exile", "V32.17 the post names the typed card");
const v32Extra = handStep(v32Multi, {}, new Set(), [{ name: "lightning bolt", qty: 2 }], "Path to Exile");
eq(planOf(v32Extra), ["M1|0|pLightning Bolt=1", "M1|1|pPath to Exile=1"], "V32.18a the plan takes one held copy, the envelope's only one");
eq(v32Extra?.held, [{ name: "lightning bolt", qty: 1 }], "V32.18b a held name with more copies than P owes keeps the rest");
const v32One = group("P1", "Alpha Cards", "2026-07-01", "with tracking", [["Lightning Bolt", 1]]);
const v32Guard = handStep(v32One, {}, new Set(), [{ name: "lightning bolt", qty: 1 }], "Lightning Bolt");
eq(v32Guard?.action, "post", "V32.19a a held name typed again, with one copy out, posts");
eq(planOf(v32Guard), ["P1|0|pLightning Bolt=1"], "V32.19b the plan takes the one copy out, not two (the P5 guard)");
eq(v32Guard?.heldCopies, 0, "V32.20 no held copy is posted when the one copy out is the typed card's");

/* V32.6 to V32.12, next-card cases. Mutants: one copy taken where two are out; the held name
   dropped on a post; an offer that holds the card instead of posting it. */
const takesOf = (plan) => {
  if (!Array.isArray(plan)) return plan;
  const sums = {};
  for (const p of plan) sums[p?.itemKey] = (sums[p?.itemKey] || 0) + p?.take;
  return Object.keys(sums).sort().map((k) => `${k}=${sums[k]}`);
};
const fieldOf = (rows, field) => (Array.isArray(rows) ? rows.map((r) => r?.[field]) : rows);
const v32Two = group("Q1", "Alpha Cards", "2026-07-01", "with tracking", [["Lightning Bolt", 2]]);
const v32Twin = handStep(v32Two, {}, new Set(), [{ name: "lightning bolt", qty: 1 }], "Lightning Bolt");
eq(v32Twin?.action, "post", "V32.6 a name held and typed again, with one envelope, posts");
eq(v32Twin?.gk, "Q1::Alpha Cards", "V32.7 the post names that envelope");
eq(takesOf(v32Twin?.plan), ["Q1|0|pLightning Bolt=2"], "V32.8 the plan takes both copies out");
const v32Other = [
  ...group("O1", "Alpha Cards", "2026-07-01", "with tracking", [["Lightning Bolt", 1]]),
  ...group("O2", "Beta Games", "2026-07-02", "with tracking", [["Lightning Bolt", 1]]),
  ...group("O3", "Gamma Cards", "2026-07-03", "with tracking", [["Sol Ring", 1]]),
];
const v32Offer = handStep(v32Other, {}, new Set(), [{ name: "lightning bolt", qty: 1 }], "Sol Ring");
eq(v32Offer?.action, "post", "V32.9 a card unique to another envelope offers post");
eq(v32Offer?.gk, "O3::Gamma Cards", "V32.10 the offer names that card's envelope");
eq(planOf(v32Offer), ["O3|0|pSol Ring=1"], "V32.11 the offer plans that card alone");
eq(v32Offer?.held, [{ name: "lightning bolt", qty: 1 }], "V32.12 the held name stays held");
eq(v32Offer?.heldCopies, 0, "V32.12b the offer carries no held copy");

/* ── V33 handStep: an unmatched card gives hold, and the held name stays held. A blank card
   with nothing held is none. Mutants: the unmatched card posts alone, or replaces the held name. */
const v33Unmatched = handStep(v31, {}, new Set(), [{ name: "lightning bolt", qty: 1 }], "Sol Ring");
eq(v33Unmatched?.action, "hold", "V33.1 an unmatched card gives hold, never post");
eq(v33Unmatched?.held, [{ name: "lightning bolt", qty: 1 }], "V33.2 the earlier held list is still the held list");
eq(v33Unmatched?.plan, null, "V33.3 an unmatched card gets no plan");
eq(handStep(v31, {}, new Set(), null, "")?.action, "none", "V33.4 a blank card with nothing held is none");
eq(handStep(v31, {}, new Set(), null, "")?.held, [], "V33.4b a none reply holds an empty list");
eq(v33Unmatched?.card, null, "V33.7a an unmatched card names no card");
eq(v33Unmatched?.heldCopies, null, "V33.7b a hold has no held copies to count");

/* V33.8: a blank card with a held list is a hold, and the list passes on unchanged (copies and order). The blank
   card names no card. Mutants: a blank card gives none, or the blank card empties the held list. */
const v33Blank = [{ name: "lightning bolt", qty: 2 }, { name: "counterspell", qty: 1 }];
const v33BlankRes = handStep(v31, {}, new Set(), v33Blank, "");
eq(v33BlankRes?.action, "hold", "V33.8a a blank card with a held list is a hold");
eq(v33BlankRes?.held, v33Blank, "V33.8b the held list is unchanged, copies and order");
eq(v33BlankRes?.card, null, "V33.8c a blank card names no card");

/* V33.5 and V33.6, a held name typed again with no open envelope. Mutant: none, or the held list dropped. */
const v33Again = group("R1", "Delta Cards", "2026-07-04", "with tracking", [["Lightning Bolt", 1]]);
const v33AgainRes = handStep(v33Again, {}, new Set(["R1::Delta Cards"]), [{ name: "lightning bolt", qty: 1 }], "Lightning Bolt");
eq(v33AgainRes?.action, "hold", "V33.5 a held name typed again with no open envelope is held");
eq(v33AgainRes?.held, [{ name: "lightning bolt", qty: 1 }], "V33.6 the held list is kept");

/* ── V34 pastTransit: untracked, unreceived, unstamped packages at 14 days or more, oldest
   last. Mutants: 13 days listed, 29 days as deadline, claimBy off by a day, received or
   stamped mail listed, oldest first. now = 2026-07-31T12:00:00Z. */
const v34 = [
  ...group("T1", "Alpha Cards", "2026-07-17", "without tracking", [["Lightning Bolt", 1]]), // 14 days
  ...group("T2", "Beta Games", "2026-07-02", "without tracking", [["Counterspell", 1]]), // 29 days
  ...group("T3", "Gamma Cards", "2026-07-01", "without tracking", [["Path to Exile", 1]]), // 30 days
  ...group("T4", "Delta Cards", "2026-06-20", "without tracking", [["Ponder", 1]]), // 41 days
  ...group("T5", "Epsilon Cards", "2026-07-18", "without tracking", [["Preordain", 1]]), // 13 days
  ...group("T6", "Zeta Cards", "2026-06-10", "with tracking", [["Brainstorm", 1]]), // tracked
  ...group("T7", "Eta Cards", "2026-06-15", "without tracking", [["Swords to Plowshares", 1]]), // received
  ...group("T8", "Theta Cards", "2026-06-12", "without tracking", [["Ravenous Chupacabra", 1]]), // stamped
];
const v34Received = { [v34[6].key]: 1 };
const v34Stamped = new Set(["T8::Theta Cards"]);
const v34Rows = pastTransit(v34, v34Received, v34Stamped, Date.parse("2026-07-31T12:00:00Z"));
const v34Field = (field) => (Array.isArray(v34Rows) ? v34Rows.map((r) => r?.[field]) : v34Rows);
eq(v34Field("gk"), ["T1::Alpha Cards", "T2::Beta Games", "T3::Gamma Cards", "T4::Delta Cards"], "V34.1 the 13-day, tracked, received and stamped orders are absent, oldest last");
eq(Array.isArray(v34Rows) ? v34Rows.map((r) => [r?.tier, r?.days]) : v34Rows, [["maybe", 14], ["maybe", 29], ["deadline", 30], ["deadline", 41]], "V34.2 14 and 29 days are maybe, 30 and 41 are deadline");
eq(v34Field("claimBy"), ["2026-08-16", "2026-08-01", "2026-07-31", "2026-07-20"], "V34.3 claimBy is the order date plus 30 days");

/* V34.4 to V34.6, canceled lines and the calendar claim date. Run with TZ=America/Chicago.
   Mutants: a canceled line first hides the untracked package; claimBy shifted by the zone. */
const v34Now = Date.parse("2026-07-31T12:00:00Z");
const v34CancelLine = group("U1", "Alpha Cards", "2026-07-05", "canceled", [["Lightning Bolt", 1]]);
const v34OpenLine = group("U1", "Alpha Cards", "2026-07-05", "without tracking", [["Path to Exile", 1]]);
eq(fieldOf(pastTransit([...v34CancelLine, ...v34OpenLine], {}, new Set(), v34Now), "gk"), ["U1::Alpha Cards"], "V34.4 a canceled line first does not hide an untracked package");
eq(fieldOf(pastTransit([...v34OpenLine, ...v34CancelLine], {}, new Set(), v34Now), "gk"), ["U1::Alpha Cards"], "V34.5 an untracked line first lists the same package");
const v34LateOrder = group("K1", "Kappa Cards", "2026-07-01 20:00:00", "without tracking", [["Ponder", 1]]);
eq(fieldOf(pastTransit(v34LateOrder, {}, new Set(), v34Now), "claimBy"), ["2026-07-31"], "V34.6 claimBy is the calendar date plus 30 days, with no time zone shift");

/* V34.7 and V34.8, an M/D/YY order date: the form old OrderWand exports use (orderwand-csv).
   The call must not throw, so it runs inside a try and the throw becomes a failed assertion.
   Mutant: the local-getter fallback for a date that is not YYYY-MM-DD removed, so the
   destructuring of a null match throws. */
const v34Slash = group("M1", "Iota Cards", "7/1/26", "without tracking", [["Ponder", 1]]);
const v34SlashRun = (() => {
  try {
    return { rows: pastTransit(v34Slash, {}, new Set(), v34Now) };
  } catch (e) {
    return { threw: `${e.name}: ${e.message}` };
  }
})();
eq(v34SlashRun.threw ?? "no throw", "no throw", "V34.7 an M/D/YY order date does not throw");
eq(fieldOf(v34SlashRun.rows, "claimBy"), ["2026-07-31"], "V34.8 claimBy for 7/1/26 is 2026-07-31");

/* ── V35 the stamp vocabulary (one-stamp-per-package). Mutants: a kind dropped, renamed or
   reordered; Other not last; hasStamp true for a tombstone or for key presence alone;
   isRefundStamp true for reshipped, or false for partial. */
eq(
  loaded.STAMP_KINDS,
  [
    ["claim", "Claim Filed"],
    ["refunded", "Refunded"],
    ["contacted", "Seller Contacted"],
    ["reshipped", "Reshipped"],
    ["partial", "Partial Refund"],
    ["other", "Other"],
  ],
  "V35.1 STAMP_KINDS is the six kinds, in order, Other last"
);
eq(hasStamp({ kind: "claim", note: "", at: "2026-07-04", updatedAt: 1 }), true, "V35.2a a live stamp has a stamp");
eq(hasStamp({ kind: "", note: "kept", at: "2026-07-04", updatedAt: 1 }), false, "V35.2b a tombstone has none, whatever else it holds");
eq(hasStamp({}), false, "V35.2c a record with no kind has none");
eq(hasStamp(null), false, "V35.2d null has none");
eq(hasStamp(undefined), false, "V35.2e undefined has none");
for (const kind of ["claim", "refunded", "contacted", "reshipped", "partial", "other"]) {
  eq(isRefundStamp({ kind }), kind === "refunded" || kind === "partial", `V35.3 isRefundStamp for ${kind} is true only for refunded and partial`);
}
eq(isRefundStamp({ kind: "" }), false, "V35.4a a tombstone is not a refund");
eq(isRefundStamp(null), false, "V35.4b null is not a refund");
eq(isRefundStamp(undefined), false, "V35.4c undefined is not a refund");
eq(isRefundStamp({ kind: "Refunded" }), false, "V35.4d the kind is matched exactly");

/* ── V36 nextStamp: the one writer's record (the setStamp rule in src/app.jsx). today and now are
   arguments, so the case needs no clock. Mutants: a note-only edit re-dates; a new kind keeps the
   old date; an empty stored date kept; the note not trimmed; updatedAt not the clock; the date read
   from a clock instead of today; the tombstone keeps the note or the date; a removal with no stamp
   writes a tombstone. */
const v36Cur = { kind: "claim", note: "called twice", at: "2026-07-01", updatedAt: 5 };
eq(
  nextStamp(undefined, { kind: "claim", note: "  filed online  " }, "2026-07-04", 111),
  { kind: "claim", note: "filed online", at: "2026-07-04", updatedAt: 111 },
  "V36.1 a first stamp is dated today, its note trimmed, and carries the clock"
);
eq(
  nextStamp(null, { kind: "other" }, "2026-07-04", 111),
  { kind: "other", note: "", at: "2026-07-04", updatedAt: 111 },
  "V36.2 a missing note is empty, and null cur is no stamp"
);
eq(
  nextStamp(v36Cur, { kind: "claim", note: "called three times" }, "2026-07-04", 222),
  { kind: "claim", note: "called three times", at: "2026-07-01", updatedAt: 222 },
  "V36.3 the same kind keeps its date (a note-only edit)"
);
eq(
  nextStamp(v36Cur, { kind: "refunded", note: "called twice" }, "2026-07-04", 222),
  { kind: "refunded", note: "called twice", at: "2026-07-04", updatedAt: 222 },
  "V36.4 another kind re-dates the stamp"
);
eq(
  nextStamp({ kind: "claim", note: "", at: "", updatedAt: 5 }, { kind: "claim", note: "" }, "2026-07-04", 222)?.at,
  "2026-07-04",
  "V36.5a the same kind with an empty stored date is dated today"
);
eq(
  nextStamp({ kind: "claim", note: "", updatedAt: 5 }, { kind: "claim", note: "" }, "2026-07-04", 222)?.at,
  "2026-07-04",
  "V36.5b the same kind with no stored date is dated today"
);
eq(
  nextStamp({ kind: "", note: "", at: "2026-07-01", updatedAt: 5 }, { kind: "claim", note: "" }, "2026-07-04", 222)?.at,
  "2026-07-04",
  "V36.6 a tombstone's old date is not kept: the stamp after a removal is dated today"
);
eq(
  nextStamp(v36Cur, null, "2026-07-04", 333),
  { kind: "", note: "", at: "", updatedAt: 333 },
  "V36.7 a removal is a tombstone: kind, note and date cleared, a fresh updatedAt"
);
eq(nextStamp(undefined, null, "2026-07-04", 333), null, "V36.8a removing from no stamp writes nothing");
eq(
  nextStamp({ kind: "", note: "", at: "", updatedAt: 5 }, null, "2026-07-04", 333),
  null,
  "V36.8b removing from a tombstone writes nothing"
);

/* ── V37 stampBandText: the chip's text on the card (src/app.jsx PackageCard band). Mutants: the
   label not upper-cased; the separator a hyphen or no spaces; the year kept; the kind slug shown. */
eq(stampBandText({ kind: "claim", note: "x", at: "2026-07-04" }), "CLAIM FILED · 07-04", "V37.1 Claim filed, month and day");
eq(stampBandText({ kind: "partial", note: "", at: "2026-12-31" }), "PARTIAL REFUND · 12-31", "V37.2 Partial refund");
eq(stampBandText({ kind: "contacted", note: "", at: "2026-01-09" }), "SELLER CONTACTED · 01-09", "V37.3 the longest label, a leading zero kept");
eq(
  (loaded.STAMP_KINDS ?? []).map(([kind]) => stampBandText({ kind, note: "", at: "2026-03-05" })),
  ["CLAIM FILED", "REFUNDED", "SELLER CONTACTED", "RESHIPPED", "PARTIAL REFUND", "OTHER"].map((l) => `${l} · 03-05`),
  "V37.4 every kind reads its own label"
);

/* ── V38 refundedPill: "N left · refunded" replaces the red figure once a package is refunded
   (stamped-filter-on-the-pipeline). N follows packagePill's count. Mutants: the dollar figure kept;
   N counts lines, not copies; an over-count hides copies owed on another line; "0 left" printed. */
eq(refundedPill(CARD, {}), "4 left · refunded", "V38.1 nothing in: 4 copies left");
eq(refundedPill(CARD, { b: 1 }), "3 left · refunded", "V38.2 one line in: 3 left");
eq(refundedPill(CARD, { c: 1 }), "3 left · refunded", "V38.3 one of two copies in: 3 left, copies not lines");
eq(refundedPill(CARD, { c: 5 }), "2 left · refunded", "V38.4 5 of 2 counts as 2: the other lines still owe 2");
eq(refundedPill(CARD, { zzz: 4 }), "4 left · refunded", "V38.5 a stray received key is ignored");
eq(refundedPill(one(1, 1), {}), "1 left · refunded", "V38.6 one copy: 1 left, no plural form");
eq(refundedPill(CARD, { a: 1, b: 1, c: 2 }), null, "V38.7a every copy in: no pill, never 0 left");
eq(refundedPill([], {}), null, "V38.7b a package with no lines: no pill");

/* ── V39 the bulk rules: Mark all received, Clear check-ins and the Undo of a Mark all. bulkApply is the web's
   bulkSet (src/app.jsx) as a pure rule. A missing key is `lacksKey`, because eq cannot tell a deleted key from one
   set to undefined, and JSON drops both. Mutants: a stored 0 for a cleared key; qty - got added to the count
   instead of qty written; a key outside the package touched; the input mutated. */
const hasKey = (m, k) => !!m && typeof m === "object" && Object.hasOwn(m, k);
/* absence needs a map to be absent from, so a missing export cannot pass an absence case */
const lacksKey = (m, k) => !!m && typeof m === "object" && !Object.hasOwn(m, k);
/* every line a Mark all adds to; a take of 0 is ignored, as the contract says. No list at all is no empty list. */
const bulkTakesOf = (items, rec) => {
  const t = bulkTakes(items, rec);
  return Array.isArray(t) ? t.filter((x) => x.take > 0) : "bulkTakes returned no list";
};

eq(bulkApply(CARD, true, {}), { a: 1, b: 1, c: 2 }, "V39.1 Mark all writes every line's qty");
eq(bulkApply(CARD, true, { a: 1, c: 1 }), { a: 1, b: 1, c: 2 }, "V39.1b a line part in goes to its qty, not qty added to it");
eq(bulkApply(CARD, true, { zzz: 3 }), { a: 1, b: 1, c: 2, zzz: 3 }, "V39.2 a key that is no line of the package is kept");
eq(bulkApply(CARD, true, { c: 5 }), { a: 1, b: 1, c: 2 }, "V39.3 an over-count is lowered to qty, as bulkSet does");
{
  const out = bulkApply(CARD, false, { a: 1, b: 1, c: 1, zzz: 3 });
  eq(out, { zzz: 3 }, "V39.4a Clear deletes every line's key and keeps the stray one");
  ok(lacksKey(out, "a") && lacksKey(out, "b") && lacksKey(out, "c") && hasKey(out, "zzz"), "V39.4b Clear deletes the keys, it does not store 0");
}
eq(bulkApply(CARD, false, {}), {}, "V39.5 Clear on a package with nothing in writes no key");
eq(bulkApply([], true, { a: 1 }), { a: 1 }, "V39.6 a package with no lines changes nothing");
{
  const rec = { a: 1, zzz: 3 };
  const on = bulkApply(CARD, true, rec), off = bulkApply(CARD, false, rec);
  ok(!!on && !!off && on !== rec && off !== rec && show(rec) === show({ a: 1, zzz: 3 }), "V39.7 the input map is not mutated, and a new map comes back");
}

/* V39.8 the Clear ask's N: totalsOf's got, which exists today. Lines in a: 1, c: 2 are 2, the card's totalQty is 4,
   and N is 3. Mutants: N counts lines; N is totalQty; an over-count or a stray key adds to N. */
eq(totalsOf(CARD, { a: 1, c: 2 }).got, 3, "V39.8a N counts copies: 3, not the 2 lines in and not totalQty 4");
eq(totalsOf(CARD, { c: 5 }).got, 2, "V39.8b an over-count clamps to the line's qty");
eq(totalsOf(CARD, { zzz: 4 }).got, 0, "V39.8c a stray key is no check-in");
eq(totalsOf(CARD, {}).got, 0, "V39.8d nothing in: N is 0, and Clear is hidden");

/* V39.9 bulkTakes: what a Mark all adds, per line. Mutants: take = qty; the clamp dropped, so an over-count gives a negative take. */
eq(bulkTakesOf(CARD, {}), [{ itemKey: "a", take: 1, qty: 1 }, { itemKey: "b", take: 1, qty: 1 }, { itemKey: "c", take: 2, qty: 2 }], "V39.9a nothing in: every line's qty is taken");
eq(bulkTakesOf(CARD, { a: 1, c: 1 }), [{ itemKey: "b", take: 1, qty: 1 }, { itemKey: "c", take: 1, qty: 2 }], "V39.9b a line already in takes nothing, a part-in line takes the rest");
eq(bulkTakesOf(CARD, { a: 1, b: 1, c: 5 }), [], "V39.9c every line in or over: nothing taken, and no negative take");
eq(bulkTakesOf(CARD, { c: 5 }), [{ itemKey: "a", take: 1, qty: 1 }, { itemKey: "b", take: 1, qty: 1 }], "V39.9d an over-count takes nothing: the clamped figure, not 5");
eq(bulkTakesOf([], {}), [], "V39.9e a package with no lines takes nothing");

/* V39.10 undoBulk subtracts the delta. Mutants: the key stored as 0; undo restores a snapshot; the upper clamp dropped. */
{
  const out = undoBulk(bulkTakesOf(CARD, {}), { a: 1, b: 1, c: 2 });
  eq(out, {}, "V39.10a undoing a press that took everything leaves nothing in");
  ok(lacksKey(out, "a") && lacksKey(out, "b") && lacksKey(out, "c"), "V39.10b a key that falls to 0 is deleted, not stored as 0");
}
eq(undoBulk([{ itemKey: "c", take: 1, qty: 2 }], { c: 2 }), { c: 1 }, "V39.11 2 minus the 1 the press took is 1");
eq(undoBulk([{ itemKey: "c", take: 2, qty: 2 }], { c: 1 }), {}, "V39.12a a count already below the take falls to 0, never negative");
ok(lacksKey(undoBulk([{ itemKey: "c", take: 2, qty: 2 }], { c: 1 }), "c"), "V39.12b and its key is deleted");
eq(undoBulk([{ itemKey: "c", take: 1, qty: 2 }], { c: 5 }), { c: 2 }, "V39.13 a count over qty is clamped to qty, never left above it");
eq(undoBulk(bulkTakesOf(CARD, {}), { zzz: 3 }), { zzz: 3 }, "V39.14 a key with no take is kept");
{
  const rec = { a: 1, b: 1, c: 2 };
  const out = undoBulk(bulkTakesOf(CARD, {}), rec);
  ok(!!out && out !== rec && show(rec) === show({ a: 1, b: 1, c: 2 }), "V39.15 the input map is not mutated, and a new map comes back");
}
eq(undoBulk([], { a: 1 }), { a: 1 }, "V39.16 no takes: the map is as it was");

/* V39.17 a hand edit made after the press survives (undo-removes-only-its-delta, web test 14.5). The ledger held a and
   half of c. The press took b and the other half of c. Then the owner un-checked a and checked zzz. Undo takes back b
   and that half of c, and leaves the later edits. A snapshot restore gives { a: 1, c: 1 }, bringing a back and losing zzz.
   It is the only case here a fixture of all-zero lines could not tell apart. */
{
  const before = { a: 1, c: 1 };
  const takes = bulkTakesOf(CARD, before);
  const afterPress = bulkApply(CARD, true, before);
  eq(afterPress, { a: 1, b: 1, c: 2 }, "V39.17a anchor: the press filled every line");
  const edited = { b: 1, c: 2, zzz: 1 }; // a un-checked, zzz checked, after the press
  eq(undoBulk(takes, edited), { c: 1, zzz: 1 }, "V39.17b undo removes only the press's delta: a stays un-checked, zzz stays in");
}

/* V39.18 a Mark all and its undo round trip, from any start where no line is over qty. */
for (const start of [{}, { a: 1 }, { c: 1 }, { a: 1, b: 1, c: 1 }, { b: 1, zzz: 2 }]) {
  eq(undoBulk(bulkTakesOf(CARD, start), bulkApply(CARD, true, start)), start, `V39.18 undo of Mark all from ${JSON.stringify(start)} gives the start back`);
}

/* ── V40 stampKindFor: the kind a Save stores (owner ruling 2026-12-03 23:27 CST; one home in src/view-rules.mjs).
   A picked chip wins. With no chip, a note with text stamps as Other, and a blank note stores nothing. The note's
   words are never the kind. Mutants: the default kept as "" (no Other); a blank or whitespace note stamped Other;
   a note that spells a kind returned as that kind; a picked chip overridden by Other when a note is typed. */
eq(stampKindFor("claim", "case 123"), "claim", "V40.1a a picked chip wins over a note");
eq(stampKindFor("refunded", ""), "refunded", "V40.1b a picked chip with no note is that chip");
eq(stampKindFor("partial", "   "), "partial", "V40.1c a picked chip with a blank note is that chip");
eq(stampKindFor("other", "case 123"), "other", "V40.1d a picked Other is Other, note or not");
eq(stampKindFor("", "case 123"), "other", "V40.2a no chip and a note stamps Other");
eq(stampKindFor("", "  case 123  "), "other", "V40.2b a padded note with text still stamps Other");
eq(stampKindFor("", "claim"), "other", "V40.2c a note that spells a kind is still Other: the note is not the kind");
eq(stampKindFor("", "   "), "", "V40.3a no chip and a whitespace note stores nothing");
eq(stampKindFor("", ""), "", "V40.3b no chip and an empty note stores nothing");
eq(stampKindFor("", "\n\t "), "", "V40.3c no chip and a note of only tabs and line breaks stores nothing");
eq(stampKindFor("", undefined), "", "V40.3d no chip and no note at all stores nothing");

/* ── V41. The By month picker: the months the ledger holds, their labels, and the range a pick stands for
   (monthKeysOf, spansOneYear, monthLabel, monthRange, monthChoices, monthKeyOf). Both clients list and label
   months through these, so the two pickers cannot differ. A month is "YYYY-MM". No case reads the zone: an ISO
   date is read off its text, and the M/D/YY local path reads back the month it was written with. */
const dated = (...dates) => dates.map((date, i) => ({ key: `k${i}`, date }));
const labelsOf = (cells) => (Array.isArray(cells) ? cells.map((c) => c?.label) : cells);

eq(
  monthKeysOf(dated("2026-05-01", "2026-05-31", "2026-07-03")),
  ["2026-07", "2026-05"],
  "V41.1 one key per month the orders hold, newest first; an ISO date on the 1st stays in its own month"
);
eq(monthKeysOf(dated("5/3/26", "2026-05-20")), ["2026-05"], "V41.2 an M/D/YY date and an ISO date in the same month are one month");
eq(monthKeysOf([...dated("", "not a date"), {}]), [], "V41.3 an undated or unreadable order adds no month");
eq(spansOneYear(["2026-07", "2026-05"]), true, "V41.4 months in one year: the labels need no year");
eq(spansOneYear(["2026-07", "2025-12"]), false, "V41.5 months in two years: the labels carry their year");
eq(spansOneYear([]), true, "V41.6 an empty ledger spans no year");
eq(monthLabel("2026-05", true), "May", "V41.7 in a one-year ledger a month is its name alone");
eq(monthLabel("2025-12", false), "Dec ’" + "25", "V41.8 in a two-year ledger it carries a two-digit year");
eq(monthRange("2026-05"), { from: "2026-05-01", to: "2026-05-31" }, "V41.9 a month runs from its 1st to its last day");
eq(monthRange("2026-02"), { from: "2026-02-01", to: "2026-02-28" }, "V41.10 February of a common year ends on the 28th");
eq(monthRange("2028-02"), { from: "2028-02-01", to: "2028-02-29" }, "V41.11 February of a leap year ends on the 29th");
eq(monthRange("2026-12"), { from: "2026-12-01", to: "2026-12-31" }, "V41.12 December ends on the 31st");
eq(
  monthChoices(dated("2026-05-03", "2026-03-09")),
  [
    { key: "2026-05", label: "May", from: "2026-05-01", to: "2026-05-31" },
    { key: "2026-03", label: "Mar", from: "2026-03-01", to: "2026-03-31" },
  ],
  "V41.13 the picker's cells, newest first, each with the range it picks"
);
eq(
  labelsOf(monthChoices(dated("2025-12-30", "2026-05-03"))),
  ["May ’" + "26", "Dec ’" + "25"],
  "V41.14 a ledger over two years labels every cell with its year"
);
for (const k of ["2026-02", "2028-02", "2026-12"]) {
  eq(monthKeyOf({ preset: "custom", ...monthRange(k) }), k, `V41.15 a picked month reads back as itself (${k})`);
}
eq(monthKeyOf({ preset: "custom", from: "2026-05-01", to: "2026-05-31" }), "2026-05", "V41.16 a whole-month range reads as that month");
eq(monthKeyOf({ preset: "custom", from: "2026-05-02", to: "2026-05-31" }), null, "V41.17 a range that starts after the 1st is no month");
eq(monthKeyOf({ preset: "custom", from: "2026-05-01", to: "2026-06-30" }), null, "V41.18 a range across two months is no month");
eq(monthKeyOf({ preset: "custom", from: "2026-05-01", to: "" }), null, "V41.19 an open-ended range is no month");
eq(monthKeyOf({ preset: 30 }), null, "V41.20 a fixed preset is no month");

/* ── V42. The Orders from presets and the Last stepper (RANGES, bumpDays). The preset values are mixed on purpose:
   the numbers are used arithmetically when a range is applied, so 30 stays a number and never becomes "30". */
eq(
  RANGES,
  [["all", "All Time"], [30, "30 Days"], [45, "45 Days"], [60, "60 Days"], [90, "90 Days"], ["days", "Last…"], ["custom", "By Month"]],
  "V42.1 the Orders from presets, in menu order, with 30 to 90 as numbers"
);
const lastDays = (days) => ({ preset: "days", days });
eq(bumpDays({ preset: "days", days: "10" }, 1), lastDays("11"), "V42.2 a step up adds one day, kept as a string");
eq(bumpDays({ preset: "days", days: "10" }, -1), lastDays("9"), "V42.3 a step down takes one day off");
eq(bumpDays({ preset: "custom", days: "10" }, 1), lastDays("11"), "V42.4 a step from any range turns it into Last");
eq(bumpDays({ preset: "days", days: "" }, 1), lastDays("22"), "V42.5 a blank Last field starts from 21");
eq(bumpDays({ preset: "days", days: "abc" }, -1), lastDays("20"), "V42.6 a non-numeric Last field starts from 21");
eq(bumpDays({ preset: "days", days: "0" }, 1), lastDays("22"), "V42.7 a zero Last field starts from 21");
eq(bumpDays({ preset: "days", days: "5" }, -10), lastDays("1"), "V42.8 Last never goes below one day");
const held = { preset: "days", days: "10" };
bumpDays(held, 1);
eq(held, lastDays("10"), "V42.9 a step returns a new filter and leaves the one it was given");

/* ---------- report ---------- */

console.log(`\n${pass} passed, ${fails.length} failed`);
for (const f of fails) console.log(`  ✗ ${f}`);
if (fails.length) {
  console.log(failLine(fails.length, pass + fails.length));
  process.exit(1);
}
console.log("all green");
