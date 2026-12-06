import React, { useState, useEffect, useLayoutEffect, useRef, useMemo, useCallback, useId } from "react";
import Papa from "papaparse";
import tokens from "../shared/tokens.json";
import {
  parseItems, lostMail, normName, isUntracked, gkOf, groupPackages, rankCandidates,
  dateRange, inRange, dropCanceled, dropGks, canceledPackagesOf, stampedPackagesOf,
  tallyGroups, sortTally, sortPackages, filterPackages, stampTextOf, filterTally,
  totalsOf, bulkApply, outstandingOf, packagePill, refundedPill, STAMP_KINDS, hasStamp, stampKindFor, isRefundStamp, nextStamp, stampBandText, itemDetail, tcgplayerOrderUrl, gotQty as gotQtyText, countLine, outstandingNames as outstandingNamesOf, packagesDone, salvageLedger, money, compact,
} from "./view-rules.mjs";
import { photoPlan } from "./photo-rules.mjs";
import { shouldSnapshot } from "./version-rules.mjs";
import { KEY_RE, SYNC_POST_MS, SYNC_COLD_POST_MS, SYNC_TIMEOUT_MS, pressHeld, backoffMs } from "./sync-rules.mjs";
import {
  mergeItems,
  mergeLedger,
  isLiveEnvelope,
  tombstoneOf,
  restampRestore,
  isCheckIn,
  mergeSummary,
  canon,
} from "./merge-rules.mjs";
import {
  sanitizeRecent, newEntryId, addEntry, capLog, mergeRecent, rowState, isLive, undoEntry,
  rowLabel, rowView, rowListed, groupByDay,
} from "./recent-rules.mjs";

/* ============================================================
   MAIL DAY LEDGER — OrderWand CSV check-in tracker
   Palette: warm parchment, violet ink and accent, gold secondary
   ============================================================ */

/* Palette D▸ — warm parchment, violet ink and accent, gold secondary.
   Every value here is contrast-checked against `card` (#FCF6EA), the surface
   most text actually sits on; the ones that carry information clear 4.5:1.
   Don't swap a value without re-checking the pair it's used against — the
   awkward ones are manilaInk (must clear 4.5 on `manila`, not on card) and
   inkSoft, which was darkened from the original #7A6E86 for exactly that
   reason. `paper` is the page, `card` is any raised surface — there is no
   pure white in this theme, so never reach for C.card. */
/* The palette lives in shared/tokens.json, see design-parchment-ledger. */
const C = tokens;

const mono = "ui-monospace, SFMono-Regular, Menlo, Consolas, monospace";
/* Cochin — an 18th-century French copperplate face, present on iOS and macOS.
   Picked to match the old-style letterforms the C.H Postal Company register
   lives in; the fallbacks walk down the same family (old-style → transitional →
   generic), never to a Didone, which is the wrong register entirely.
   Note Cochin has a small x-height, so content set in it runs visually smaller
   than the same nominal px in a sans — sizes here are already paid up for that
   and shouldn't be trimmed back. */
const cochin = "Cochin, 'Hoefler Text', Palatino, Georgia, serif";

/* Line icons for the bottom bar's tabs, drawn on a 24px grid. */
const BAR_ICONS = {
  ledger: (
    <>
      <circle cx="12" cy="12" r="3" />
      <path d="M10.7 5.1L10.8 2.6L13.2 2.6L13.3 5.1L15.9 6.2L17.8 4.5L19.5 6.2L17.8 8.1L18.9 10.7L21.4 10.8L21.4 13.2L18.9 13.3L17.8 15.9L19.5 17.8L17.8 19.5L15.9 17.8L13.3 18.9L13.2 21.4L10.8 21.4L10.7 18.9L8.1 17.8L6.2 19.5L4.5 17.8L6.2 15.9L5.1 13.3L2.6 13.2L2.6 10.8L5.1 10.7L6.2 8.1L4.5 6.2L6.2 4.5L8.1 6.2Z" />
    </>
  ),
  mystery: (
    <>
      <rect x="3" y="5" width="18" height="14" rx="1.5" />
      <path d="M3 7l9 6 9-6M10.2 11.2a1.9 1.9 0 1 1 2.6 1.7c-.5.3-.8.6-.8 1.2" />
    </>
  ),
  items: <path d="M5 5v14M9.5 5v14M14 5v14M18.5 5v14M3 17L21 7" />,
  packages: (
    <>
      <rect x="3" y="5" width="18" height="14" rx="1.5" />
      <path d="M3 7l9 6 9-6" />
    </>
  ),
};


/* How long a ledger may go unpushed before the app says so. A day, because the
   push is automatic and idle-debounced: anything shorter fires on an ordinary
   evening with the phone face down, and anything longer stops being a warning
   and starts being an obituary. */
const SYNC_STALE_MS = 24 * 60 * 60 * 1000;

/* Today gets a clock, anything older gets a date too. The list is read for
   "which of these is from before lunch" far more often than for the year, and
   the row has exactly one elastic column — the label — so the timestamp has to
   stay short enough not to compete with it. */
function versionWhen(at) {
  const d = new Date(at);
  const n = new Date();
  const p = (x) => String(x).padStart(2, "0");
  const clock = `${p(d.getHours())}:${p(d.getMinutes())}`;
  const sameDay =
    d.getFullYear() === n.getFullYear() &&
    d.getMonth() === n.getMonth() &&
    d.getDate() === n.getDate();
  return sameDay ? clock : `${p(d.getMonth() + 1)}-${p(d.getDate())} ${clock}`;
}

const STORAGE_KEY = "mailday:v1";

let envSeq = 0;
const newEnvelopeId = () =>
  `env-${Date.now().toString(36)}-${(envSeq++).toString(36)}`;
/* The random tail is not decoration. envSeq resets to 0 on every page load, so
   before photos were shared these ids were unique only if two of them were
   never generated in the same millisecond — fine for a store one device owns
   alone. On a remote store keyed by id and never overwritten it stops being
   fine: a collision means the second device's push lands on an existing path,
   which we correctly read as "already there, nothing to do", and that device
   then downloads the OTHER device's photo under its own id. A silently wrong
   picture, which is the exact failure class this codebase carves modules out to
   prevent. Old ids keep working; nothing persisted changes shape. */
const rand8 = () => {
  try {
    return crypto.randomUUID().replace(/-/g, "").slice(0, 8);
  } catch {
    return Math.random().toString(36).slice(2, 10).padEnd(8, "0");
  }
};
const newPhotoId = () =>
  `pho-${Date.now().toString(36)}-${(envSeq++).toString(36)}${rand8()}`;

const bytes = (n) =>
  n >= 1e9
    ? `${(n / 1e9).toFixed(1)} GB`
    : n >= 1e6
    ? `${Math.round(n / 1e6)} MB`
    : `${Math.round(n / 1e3)} KB`;

/* A photo here is a mailing label you need to READ later, so it keeps enough
   resolution for a tracking number — 2000px is plenty and still lands a few
   hundred KB, which IndexedDB doesn't care about. Falls back to the original
   file if anything about the canvas path fails. */
const MAX_EDGE = 2000;
function shrinkImage(file) {
  return new Promise((resolve) => {
    const url = URL.createObjectURL(file);
    const img = new Image();
    img.onload = () => {
      URL.revokeObjectURL(url);
      const scale = Math.min(1, MAX_EDGE / Math.max(img.width, img.height));
      if (scale === 1 && file.size < 800000) return resolve(file);
      const canvas = document.createElement("canvas");
      canvas.width = Math.round(img.width * scale);
      canvas.height = Math.round(img.height * scale);
      const ctx = canvas.getContext("2d");
      if (!ctx) return resolve(file);
      ctx.drawImage(img, 0, 0, canvas.width, canvas.height);
      canvas.toBlob((blob) => resolve(blob || file), "image/jpeg", 0.8);
    };
    img.onerror = () => {
      URL.revokeObjectURL(url);
      resolve(file);
    };
    img.src = url;
  });
}

const blobToDataUrl = (blob) =>
  new Promise((resolve) => {
    const r = new FileReader();
    r.onload = () => resolve(r.result);
    r.onerror = () => resolve(null);
    r.readAsDataURL(blob);
  });

async function dataUrlToBlob(url) {
  try {
    const res = await fetch(url);
    return await res.blob();
  } catch {
    return null;
  }
}

/* ---------- order stamps ----------
   One stamp per package — a status the user sets by hand ("claim filed",
   "refunded"), dated the day it was set, with an optional free line. The
   vocabulary is fixed (STAMP_KINDS in view-rules.mjs, so the native
   client reads it too) for the same reason RANGES and PKG_SORTS are: the
   chips in the editor and the band on the card read one table, so they
   cannot drift.
   A removed stamp is a TOMBSTONE — `kind: ""` with a fresh `updatedAt` —
   rather than a deleted key, so the removal itself survives the two-device
   merge (see mergeStamps in merge-rules.mjs). Every reader goes through
   hasStamp, never key presence. */
/* the LOCAL calendar day, deliberately not toISOString(): at 8pm Central a
   claim filed today would be dated tomorrow. Same trap the month picker
   documents (test 23.16), same side of it. */
const todayLocal = () => {
  const d = new Date();
  const p = (n) => String(n).padStart(2, "0");
  return `${d.getFullYear()}-${p(d.getMonth() + 1)}-${p(d.getDate())}`;
};
/* parseLedger validates only `mailday` and `items`, so everything that reads
   `data.stamps` off a payload goes through this — Object.keys(null) inside a
   memo would take the whole app down on a hand-edited backup */
const sanitizeStamps = (v) =>
  v && typeof v === "object" && !Array.isArray(v) ? v : {};

/* ---------- Small UI atoms ---------- */

/* True for one animation's worth of time after `on` flips false -> true while
   this component stays mounted, and NEVER on a fresh mount. Everything that
   celebrates in this app — the RECEIVED stamp, the order-stamp band, the
   progress bar reaching 100% — is a state a package can already be in, so a
   bare CSS class would replay the animation every time React rebuilt the tree:
   switching Packages -> Tally would restamp four hundred finished orders at
   once, and a sort change would do it again. This ties the motion to the ACT
   rather than to the state, which is also the honest reading — the moment
   worth marking is the check-in, not the fact of having been checked in.
   The window is generous (700ms against a 380ms animation) because it only has
   to outlast the animation, and a class removed a frame early would cut it. */
function useJustBecame(on, ms = 700) {
  const was = useRef(on);
  const [fresh, setFresh] = useState(false);
  useEffect(() => {
    const rose = on && !was.current;
    was.current = on;
    if (!rose) return;
    setFresh(true);
    const t = setTimeout(() => setFresh(false), ms);
    return () => clearTimeout(t);
  }, [on, ms]);
  return fresh;
}


/* The C.H Postal Company seal — the masthead's centre ornament, and the only
   SVG in this file. Drawn as a chevron-over-bar device rather than anything
   finer: at the 36px end of its clamp there is room for roughly one bold shape,
   and every more detailed attempt turned to mud. The relief is two copies of
   the same path — a cut copy low, a raised copy 3.5 units above it — which is
   what makes it read as pressed wax rather than a printed disc.
   `id` must be unique per instance or the gradients collide when two are on the
   page at once (the masthead and the sticky bar both render one). */
function Seal({ size, id, className }) {
  const g = `wax-${id}`;
  return (
    <svg
      width={size}
      height={size}
      viewBox="0 0 100 100"
      aria-hidden="true"
      className={className}
      style={{ display: "block", flex: "none" }}
    >
      <defs>
        <radialGradient id={g} cx="37%" cy="30%" r="78%">
          <stop offset="0" stopColor={C.waxLit} />
          <stop offset="0.5" stopColor={C.wax} />
          <stop offset="1" stopColor={C.waxDeep} />
        </radialGradient>
      </defs>
      {/* irregular edge — real wax is never a circle */}
      <path
        d="M50 2 C69 2 80 9 88 20 C96 31 99 45 96 59 C92 75 81 90 65 95
           C50 100 34 98 22 89 C9 78 2 62 3 47 C5 30 15 15 31 7 C37 4 43 2 50 2 Z"
        fill={`url(#${g})`}
      />
      <circle
        cx="50"
        cy="50"
        r="39"
        fill="none"
        stroke={C.waxDeep}
        strokeWidth="3.5"
        opacity="0.6"
      />
      <g
        fill="none"
        stroke={C.waxCut}
        strokeWidth="8"
        strokeLinecap="round"
        strokeLinejoin="round"
        opacity="0.78"
      >
        <path d="M29 58 L50 38 L71 58" />
        <path d="M31 72 L69 72" />
      </g>
      <g
        fill="none"
        stroke={C.waxRaised}
        strokeWidth="3.4"
        strokeLinecap="round"
        strokeLinejoin="round"
        opacity="0.5"
      >
        <path d="M29 54.5 L50 34.5 L71 54.5" />
        <path d="M31 68.5 L69 68.5" />
      </g>
      {/* the specular catch. Classed so the masthead's copy can bring it up
          after the wax has landed; the running head's copy is never selected
          and keeps the attribute value throughout. A presentation attribute,
          so with the animation off it simply reads 0.22. */}
      <ellipse
        className="mdl-shine"
        cx="34"
        cy="28"
        rx="15"
        ry="9"
        fill={C.card}
        opacity="0.22"
        transform="rotate(-35 34 28)"
      />
    </svg>
  );
}

function ProgressBar({ pct, height = 8, radius = height }) {
  /* The colour now arrives a beat after the width lands, so the two read as
     cause and effect rather than as one event, and a single pass of light
     travels a bar that has just filled.
     Note WHICH bar that can be. The two per-package bars are mounted only
     while `gotQty > 0 && !done`, so they are unmounted the instant they would
     reach 100% and never render full — a package's completion is marked on the
     card instead (see .mdl-gild). The bar this reaches is the masthead's, and
     100% there means every card in the ledger has arrived, which is the largest
     thing this app has to say and is worth the light it costs. Gated on the
     crossing rather than the state: see useJustBecame.
     `radius` is separate from `height` for the two card bars only: they sit on
     their card's own top edge, where the card's 10px corner is already doing
     the rounding and a pill would read as a second, smaller shape floating
     inside it. Everywhere else the default (a full pill) is what you want. */
  const justDone = useJustBecame(pct >= 100);
  return (
    <div
      style={{
        height,
        background: C.silver,
        borderRadius: radius,
        overflow: "hidden",
        /* the stage for .mdl-sheen, which is clipped to the bar by the
           overflow above and so can never paint over the row */
        position: "relative",
      }}
    >
      <div
        style={{
          width: `${pct}%`,
          height: "100%",
          /* accent while in progress, green once complete. The old theme used
             ink here, which worked because it was a near-black *green*; the new
             ink is a near-black violet and read as flat black on parchment. */
          background: pct >= 100 ? C.green : C.accent,
          borderRadius: radius,
          transition: "width 240ms ease, background 340ms 280ms ease",
        }}
      />
      {justDone && <i className="mdl-sheen" aria-hidden="true" />}
    </div>
  );
}

/* ---------- Item row ---------- */

function ItemRow({
  item,
  got,
  onSet,
  variant = "package",
  onOpenOrder,
  stamped = false,
  /* set only while a card is being opened by hand, so the rows can be laid
     down in order rather than switched on at once. Absent everywhere else,
     which is what keeps a re-sort or a view switch silent. */
  className,
  revealIndex = 0,
}) {
  const done = got >= item.qty;
  const partial = got > 0 && !done;
  /* the tick draws only when this row is checked in under the finger, never
     when a done row simply renders (a view switch, a re-sort, a filter change) */
  const inked = useJustBecame(done, 400);
  const toggle = () => onSet(item.key, done ? 0 : item.qty);
  /* in the Tally view the name is the group heading, so the row leads with
     where this copy came from instead */
  const source = variant === "source";
  const title = source ? item.seller : item.name;
  const meta = source
    ? (item.qty > 1 ? [`×${item.qty}`] : [])
        .concat([item.date, item.set, item.finish, item.condition].filter(Boolean))
        .join(" · ")
    : itemDetail(item);
  /* `stamped`: the copy's order carries a stamp, so it is being handled and
     the warning would nag about a claim already filed — same rule as the
     package header, plumbed down because a row knows only its own item */
  const lost = source ? lostMail(item.date, item.tracking, done || stamped) : null;
  return (
    <div
      data-anchor={`r:${item.key}`}
      onClick={toggle}
      className={className}
      style={{
        /* its place in the stagger; read by .mdl-reveal, inert without it */
        "--i": revealIndex,
        display: "flex",
        alignItems: "flex-start",
        gap: 12,
        padding: "12px 12px",
        borderTop: `1px solid ${C.line}`,
        background: done ? C.greenSoft : "transparent",
        transition: "background 160ms ease",
        cursor: "pointer",
      }}
    >
      {/* check indicator (whole row is tappable) */}
      <button
        onClick={(e) => {
          e.stopPropagation();
          toggle();
        }}
        aria-label={done ? "Mark as not received" : "Mark as received"}
        style={{
          width: 30,
          height: 30,
          marginTop: 0,
          flexShrink: 0,
          borderRadius: 8,
          border: `2px solid ${done ? C.green : partial ? C.manilaInk : C.inkSoft}`,
          background: done ? C.green : partial ? C.manila : C.card,
          color: done ? C.card : C.manilaInk,
          cursor: "pointer",
          display: "flex",
          alignItems: "center",
          justifyContent: "center",
          fontSize: 16,
          lineHeight: 1,
          padding: 0,
          /* the wash and its rule soak in rather than switching; colour only,
             so the 30px box never moves under the next tap */
          transition:
            "background 200ms ease, border-color 200ms ease, color 200ms ease",
        }}
      >
        {/* the tick is drawn, not typed: one stroke left to right, which is
            what the glyph was always standing in for. An SVG rather than the
            "✓" character purely so it can be written — the aria-label above
            carries the meaning either way, and the partial state stays a
            typographic dash because a half-drawn stroke would read as a tick
            still arriving. */}
        {done ? (
          <svg width="17" height="17" viewBox="0 0 24 24" aria-hidden="true">
            <path
              className={inked ? "mdl-nib" : undefined}
              d="M4 12.5 L9.5 18 L20 6"
              fill="none"
              stroke={C.card}
              strokeWidth="3.2"
              strokeLinecap="round"
              strokeLinejoin="round"
            />
          </svg>
        ) : partial ? (
          "–"
        ) : (
          ""
        )}
      </button>

      <div style={{ flex: 1, minWidth: 0 }}>
        <div style={{ display: "flex", gap: 8, alignItems: "baseline" }}>
          <div
            style={{
              flex: 1,
              minWidth: 0,
              fontWeight: 600,
              fontSize: 14,
              lineHeight: 1.35,
              color: done ? C.inkSoft : C.ink,
              display: "-webkit-box",
              WebkitLineClamp: 2,
              WebkitBoxOrient: "vertical",
              overflow: "hidden",
            }}
          >
            {title}
          </div>
          <span
            style={{
              fontFamily: mono,
              fontSize: 12,
              color: C.inkSoft,
              flexShrink: 0,
            }}
          >
            ${item.price.toFixed(2)}
          </span>
        </div>
        <div
          style={{
            /* 4, not 0: a tap 1px outside a capsule corner stays off the control beneath */
            marginTop: 4,
            fontSize: 11.5,
            /* fixed: with `normal` the ⚠ glyph falls back to a taller font and the
               line grows 4px while the warning shows, then shrinks when the row is
               checked in and the warning goes (no-layout-shift-under-pointer) */
            lineHeight: "13px",
            color: C.inkSoft,
            overflow: "hidden",
            textOverflow: "ellipsis",
            whiteSpace: "nowrap",
          }}
        >
          {lost && (
            <span
              style={{
                color: lost.tier === "deadline" ? C.red : C.amber,
                fontWeight: 700,
              }}
            >
              ⚠ {lost.days}d ·{" "}
            </span>
          )}
          {meta || "—"}
        </div>
        {/* order ids are long; on its own line it never loses the tail to
            ellipsis, and it's the key for chasing a refund. In the Tally view
            it is also the way out: this copy is one line of a real order, and
            the question it raises — "what else was in that envelope?" — has no
            other answer here. Tapping opens that whole order in Packages.
            stopPropagation is load-bearing: the whole row toggles a check-in,
            so without it a navigation tap would silently mark the card
            received. That's a data write from a gesture that meant to look,
            and exactly the mis-tap invariant no-layout-shift-under-pointer exists to prevent. */}
        {source &&
          (onOpenOrder ? (
            <button
              onClick={(e) => {
                e.stopPropagation();
                onOpenOrder(gkOf(item));
              }}
              aria-label={`Show the whole order ${item.orderId}`}
              title={item.orderId}
              style={{
                marginTop: 0,
                minHeight: 30,
                width: "100%",
                display: "flex",
                alignItems: "center",
                gap: 4,
                padding: "4px 0",
                border: 0,
                background: "transparent",
                fontFamily: mono,
                fontSize: 10.5,
                color: C.inkSoft,
                textAlign: "left",
                cursor: "pointer",
              }}
            >
              {/* ellipsis has to sit on the text child of a flex row, and the
                  child needs min-width 0 or it refuses to shrink */}
              <span
                style={{
                  minWidth: 0,
                  overflow: "hidden",
                  textOverflow: "ellipsis",
                  whiteSpace: "nowrap",
                  textDecoration: "underline",
                  textUnderlineOffset: 2,
                }}
              >
                {item.orderId}
              </span>
              <span style={{ flexShrink: 0 }}>{"\u203a"}</span>
            </button>
          ) : (
            <div
              style={{
                marginTop: 0,
                fontFamily: mono,
                fontSize: 10.5,
                color: C.inkSoft,
                overflow: "hidden",
                textOverflow: "ellipsis",
                whiteSpace: "nowrap",
              }}
              title={item.orderId}
            >
              {item.orderId}
            </div>
          ))}
        {item.qty > 1 && (
          <div
            onClick={(e) => e.stopPropagation()}
            style={{
              marginTop: 8,
              display: "flex",
              alignItems: "center",
              gap: 4,
              fontFamily: mono,
              fontSize: 13,
              cursor: "default",
            }}
          >
            <button
              onClick={() => onSet(item.key, Math.max(0, got - 1))}
              style={stepBtn}
              aria-label="One fewer received"
            >
              –
            </button>
            <span
              style={{
                minWidth: 44,
                textAlign: "center",
                color: partial ? C.manilaInk : C.ink,
                fontWeight: partial ? 700 : 400,
              }}
            >
              {gotQtyText(got, item.qty)}
            </span>
            <button
              onClick={() => onSet(item.key, Math.min(item.qty, got + 1))}
              style={stepBtn}
              aria-label="One more received"
            >
              +
            </button>
          </div>
        )}
      </div>
    </div>
  );
}

const stepBtn = {
  width: 34,
  height: 34,
  borderRadius: 8,
  border: `1px solid ${C.line}`,
  background: C.card,
  color: C.ink,
  cursor: "pointer",
  fontSize: 16,
  lineHeight: 1,
  padding: 0,
};

/* the order-stamp chip: the RECEIVED stamp's construction in the advisory
   colour — manilaInk on card, rotated a touch less — since it is a status the
   user set rather than the ledger's own verdict */
/* the editor's five kinds, in the month picker's treatment: an option cell
   carrying its own rule. Referenced lazily, so it may sit above optCell. */
const stampKindCell = (on) => ({
  ...optCell(on),
  padding: "0 8px",
  border: `1px solid ${on ? C.accent : C.line}`,
});
const stampChip = {
  fontFamily: mono,
  fontSize: 10.5,
  fontWeight: 700,
  letterSpacing: "0.1em",
  color: C.manilaInk,
  border: `2px solid ${C.manilaInk}`,
  borderRadius: 4,
  padding: "4px 8px",
  transform: "rotate(-3deg)",
  /* read by the shared landing keyframes, so this chip and the RECEIVED stamp
     share one animation and each returns to its own angle */
  "--rest": "-3deg",
  flexShrink: 0,
  background: C.card,
  whiteSpace: "nowrap",
  display: "inline-block",
};

/* ---------- Package (order + seller) group ---------- */

function PackageCard({
  pkg,
  received,
  onSet,
  onBulk,
  hiddenByFilters = 0,
  revealed = false,
  onToggleReveal,
  innerRef,
  stamp,
  onStamp,
}) {
  const totalQty = pkg.items.reduce((s, it) => s + it.qty, 0);
  const gotQty = pkg.items.reduce(
    (s, it) => s + Math.min(it.qty, received[it.key] || 0),
    0
  );
  const done = gotQty >= totalQty;
  const [open, setOpen] = useState(!done);
  const tracked = /^with tracking$/i.test(pkg.tracking || "")
    ? "tracked"
    : /^without tracking$/i.test(pkg.tracking || "")
    ? "untracked"
    : null;
  const pill = packagePill(pkg.items, received);
  /* true only when this card is opened by hand, never when it renders already
     open — an unreceived package starts expanded (`useState(!done)`), so a
     bare class would set every open card on the page animating at once on
     load, competing with the letterhead's own sequence. Same gate, same
     reason, as the stamp landing below. */
  const justOpened = useJustBecame(open, 500);
  const justStamped = useJustBecame(done);
  const stamped = hasStamp(stamp);
  /* the order stamp the user sets by hand lands the same way the ledger's own
     verdict does — same keyframes, its own resting angle */
  const justBanded = useJustBecame(stamped);
  const refunded = isRefundStamp(stamp);
  /* a stamped order is being handled — the warning would nag about a claim
     that is already filed, and for a reshipment the original order date means
     nothing at all. `done` already means "no warning"; so does this. */
  const lost = lostMail(pkg.date, pkg.tracking, done || stamped);

  /* the stamp editor, local to the card. Two-tap on Remove, the same pair
     EnvelopeCard carries: one timer, one armed control, cleared on unmount. */
  const whyId = useId();
  const [editing, setEditing] = useState(false);
  const [kind, setKind] = useState("");
  const [note, setNote] = useState("");
  /* the kind Save stores: the picked chip, else Other when the note has text. The chips still show only the picked one. */
  const effKind = stampKindFor(kind, note);
  const [confirmRemove, setConfirmRemove] = useState(false);
  const timer = useRef(null);
  const cancelRef = useRef(null);
  useEffect(() => () => clearTimeout(timer.current), []);
  /* an ask puts first focus on its way out (ux-ask-or-undo) */
  useEffect(() => {
    if (confirmRemove) cancelRef.current?.focus();
  }, [confirmRemove]);
  const disarm = () => setConfirmRemove(false);
  const arm = (set, val) => {
    disarm();
    set(val);
    clearTimeout(timer.current);
    timer.current = setTimeout(disarm, 4000);
  };
  /* seeded at open time, not at mount: a merge can change the stamp under a
     mounted card, and the editor should open on what is there now */
  const openEditor = () => {
    setKind(stamped ? stamp.kind : "");
    setNote(stamped ? stamp.note || "" : "");
    setEditing(true);
  };
  const closeEditor = () => {
    clearTimeout(timer.current);
    disarm();
    setEditing(false);
  };

  return (
    <div
      data-anchor={`p:${pkg.gk}`}
      ref={innerRef}
      style={{
        position: "relative",
        background: C.card,
        border: `1px solid ${done ? C.green : C.line}`,
        borderRadius: 8,
        overflow: "clip",
        boxShadow: `0 1px 2px ${C.shadow}`,
        /* clears the 46px running head when the Tally view scrolls us here */
        scrollMarginTop: 58,
      }}
    >
      {/* One pass of gold across the card on the tap that completes it, on the
          same beat as the stamp landing. This is where the completion moment
          actually lives: the per-package progress bar is mounted only while
          `gotQty > 0 && !done`, so it is gone before it can ever render at
          100% — the bar cannot mark its own completion because it does not
          survive it. The card does. Absolutely positioned and pointer-events
          none inside the card's existing relative/overflow-hidden box, so it
          is clipped to the card, catches no taps and moves nothing. */}
      {justStamped && <i className="mdl-gild" aria-hidden="true" />}
      {/* The header is plain text, not a button, so it selects: a drag on a Mac,
          a long-press on a phone (owner ruling 2026-10-20). A click that ends
          with text selected inside the header is the end of a selection, so it
          does not toggle; a plain click still does. The order id is a link to
          TCGplayer and stops its click here (order-id-button-stops-propagate).
          The chevron is the keyboard's way to toggle. It toggles on its own,
          selection or none, and stops its click so the header does not toggle
          it twice. */}
      <div
        onClick={(e) => {
          const sel = window.getSelection?.();
          const hdr = e.currentTarget;
          if (
            sel &&
            !sel.isCollapsed &&
            (hdr.contains(sel.anchorNode) || hdr.contains(sel.focusNode))
          )
            return;
          setOpen((o) => !o);
        }}
        style={{ display: "flex", alignItems: "stretch", cursor: "pointer" }}
      >
        <button
          aria-expanded={open}
          aria-label={`${open ? "Collapse" : "Expand"} ${pkg.seller}, order ${pkg.orderId}`}
          onClick={(e) => {
            e.stopPropagation();
            setOpen((o) => !o);
          }}
          style={{
            width: 44,
            flexShrink: 0,
            display: "flex",
            justifyContent: "center",
            alignItems: "flex-start",
            padding: "16px 0 0",
            border: "none",
            background: "transparent",
            cursor: "pointer",
          }}
        >
          <span
            style={{
              fontFamily: mono,
              fontSize: 10,
              color: C.inkSoft,
              transform: open ? "rotate(90deg)" : "none",
              /* the sheet's easing, and long enough to read: on the way closed
                 this is the only thing that moves, because the rows are gone in
                 the same commit as the tap */
              transition: "transform 200ms cubic-bezier(.16,1,.3,1)",
              display: "inline-block",
            }}
          >
            ▶
          </span>
        </button>
        {/* 16px left padding: the id link's touch area starts 16px right of the
            chevron's box. A real tap on the chevron's edge then lies outside the
            reach of Chromium's touch adjustment (order-id-button-stops-propagate). */}
        <div style={{ flex: 1, minWidth: 0, padding: "12px 12px 28px 16px" }}>
          <div style={{ display: "flex", alignItems: "center", gap: 8 }}>
            <div style={{ flex: 1, minWidth: 0 }}>
              <div
                style={{
                  fontWeight: 700,
                  fontSize: 15,
                  color: C.ink,
                  overflow: "hidden",
                  textOverflow: "ellipsis",
                  whiteSpace: "nowrap",
                }}
              >
                {pkg.seller}
              </div>
              <div
                style={{
                  fontFamily: mono,
                  fontSize: 11,
                  color: C.inkSoft,
                  overflow: "hidden",
                  textOverflow: "ellipsis",
                  whiteSpace: "nowrap",
                }}
              >
                {lost?.tier === "deadline" && (
                  <span style={{ color: C.red, fontWeight: 700 }}>
                    ⚠ {lost.days}d — refund window closing, contact seller ·{" "}
                  </span>
                )}
                {lost?.tier === "maybe" && (
                  <span style={{ color: C.amber, fontWeight: 700 }}>
                    ⚠ {lost.days}d — may be lost ·{" "}
                  </span>
                )}
                {pkg.date && `${pkg.date} · `}
                {tracked === "tracked" && (
                  <>
                    <span style={{ color: C.green }}>●</span> tracked
                  </>
                )}
                {tracked === "untracked" && (
                  <>
                    <span style={{ color: C.manilaInk }}>○</span> untracked
                  </>
                )}
              </div>
            </div>
            {done ? (
              <span
                /* it is a stamp, so it lands like one — but only on the tap that
                   actually completed the package. `justStamped` is false on a fresh
                   mount, which is what keeps a view switch from restamping every
                   finished order on the page at once. */
                className={justStamped ? "mdl-land" : undefined}
                style={{
                  fontFamily: mono,
                  fontSize: 10.5,
                  fontWeight: 700,
                  letterSpacing: "0.1em",
                  color: C.green,
                  border: `2px solid ${C.green}`,
                  borderRadius: 4,
                  padding: "4px 8px",
                  transform: "rotate(-4deg)",
                  /* the angle the landing returns to, read by the shared keyframes */
                  "--rest": "-4deg",
                  flexShrink: 0,
                  background: C.card,
                }}
              >
                RECEIVED
              </span>
            ) : (
              <span
                style={{
                  /* deliberately Cochin, not mono: the user wanted the outstanding
                     pill to read as part of the letterhead voice rather than as
                     tabular data. The exception to "mono for numbers". */
                  fontFamily: cochin,
                  fontSize: 12.5,
                  fontWeight: 700,
                  /* manila once refunded: the cards are still out, but no money
                     is — the red figure would be claiming a loss that isn't one */
                  color: refunded ? C.manilaInk : C.red,
                  background: refunded ? C.manila : C.redSoft,
                  borderRadius: 999,
                  padding: "4px 8px",
                  flexShrink: 0,
                }}
              >
                {refunded ? refundedPill(pkg.items, received) : pill}
              </span>
            )}
          </div>
          {/* The order id on its own line, so a long id keeps its tail. It is a
              link to that order's search on TCGplayer. Its 45px touch area
              reaches 14.5px past the 16px line, so the 16px above the line keep
              it off the date line and the 16px under it off the row below. */}
          <div
            style={{
              display: "flex",
              alignItems: "center",
              marginTop: 28,
              fontFamily: mono,
              fontSize: 11,
              lineHeight: "16px",
              color: C.inkSoft,
            }}
          >
            <a
              className="mdl-tcg"
              href={tcgplayerOrderUrl(pkg.orderId)}
              target="_blank"
              rel="noopener"
              onClick={(e) => e.stopPropagation()}
              aria-label={`Order ${pkg.orderId} on TCGplayer, opens in a new tab`}
              title={pkg.orderId}
              style={{
                /* 45px wide at the least, so the touch area (centred on the
                   box) never reaches left over the chevron's */
                minWidth: 45,
                color: "inherit",
                textDecoration: "underline",
                textUnderlineOffset: 2,
              }}
            >
              {/* the ellipsis sits on the text, not the link: a link that
                  clips would cut off its touch area */}
              <span
                style={{
                  display: "block",
                  overflow: "hidden",
                  textOverflow: "ellipsis",
                  whiteSpace: "nowrap",
                }}
              >
                {pkg.orderId}
              </span>
            </a>
          </div>
        </div>
      </div>

      {/* The stamp band: the order's status, visible collapsed too, and — once
          a stamp exists — the control that edits it. A sibling of the header, above the rows, so nothing moves under a thumb mid-check-in
          (invariant no-layout-shift-under-pointer); opening the editor is a deliberate tap on the band,
          the same class of move as expanding the package. */}
      {stamped && !editing && (
        <button
          onClick={openEditor}
          aria-label={`Edit stamp on ${pkg.seller}: ${stampBandText(stamp)} ${stamp.note || ""}`.trim()}
          style={{
            width: "100%",
            display: "flex",
            alignItems: "center",
            gap: 8,
            /* 4px of the bottom padding lie over the next row (margin -4),
               which moves this band's centre 44px clear of the header's */
            padding: "0 12px 12px",
            marginBottom: -4,
            border: 0,
            background: "transparent",
            textAlign: "left",
            cursor: "pointer",
          }}
        >
          <span
            className={justBanded ? "mdl-land" : undefined}
            style={stampChip}
          >
            {stampBandText(stamp)}
          </span>
          {/* ellipsis has to sit on the text child, which needs min-width 0 */}
          <span
            style={{
              flex: 1,
              minWidth: 0,
              fontFamily: cochin,
              fontStyle: "italic",
              fontSize: 13.5,
              lineHeight: 1.3,
              color: C.ink,
              overflow: "hidden",
              textOverflow: "ellipsis",
              whiteSpace: "nowrap",
            }}
          >
            {stamp.note || ""}
          </span>
          <span
            style={{
              fontFamily: mono,
              fontSize: 12,
              color: C.inkSoft,
              flexShrink: 0,
            }}
          >
            {"\u203a"}
          </span>
        </button>
      )}
      {editing && (
        <div style={{ padding: "0 12px 12px" }}>
          <div style={{ ...subHead, margin: "0 0 8px" }}>
            <span style={cellLab}>Stamp</span>
            <span style={{ flex: 1, height: 1, background: C.line }} />
          </div>
          {/* six cells will not fit one row at 375px; wrapping is the plan */}
          {/* rowGap 12, not the grid's 8: a 34px chip needs 10px of gap to keep a 44px target */}
          <div style={{ display: "flex", flexWrap: "wrap", rowGap: 12, columnGap: 4 }}>
            {STAMP_KINDS.map(([k, label]) => (
              <button
                key={k}
                onClick={() => setKind(k)}
                aria-pressed={kind === k}
                className="mdl-chip"
                style={stampKindCell(kind === k)}
              >
                {label}
              </button>
            ))}
          </div>
          {/* margin 12, not 8: keeps the chips' 44px target clear of the field */}
          <Fld style={{ marginTop: 12 }}>
          <input
            value={note}
            onChange={(e) => setNote(e.target.value)}
            placeholder="Anything else — what they said, when…"
            aria-label="Stamp note"
            style={{
              width: "100%",
              boxSizing: "border-box",
              fontFamily: cochin,
              /* 16px or focusing it zooms the page on iOS */
              fontSize: 16,
              padding: "8px 12px",
              borderRadius: 8,
              border: `1px solid ${C.line}`,
              background: C.card,
              color: C.ink,
              outline: "none",
            }}
          />
          </Fld>
          <div
            className="mdl-edact"
            style={{
              display: "flex",
              alignItems: "center",
              gap: 8,
              marginTop: 8,
            }}
          >
            {stamped && (
              <button
                onClick={() => {
                  if (confirmRemove) {
                    onStamp(pkg.gk, null);
                    closeEditor();
                  } else arm(setConfirmRemove, true);
                }}
                style={{
                  ...miniBtn,
                  fontSize: 11,
                  padding: "4px 8px",
                  color: confirmRemove ? C.card : C.red,
                  background: confirmRemove ? C.red : C.card,
                  borderColor: confirmRemove ? C.red : C.redSoft,
                  fontWeight: confirmRemove ? 700 : 400,
                }}
              >
                {confirmRemove ? `Tap again to remove stamp from ${cardsOf(totalQty)}` : "Remove stamp"}
              </button>
            )}
            <span style={{ flex: 1 }} />
            <button ref={cancelRef} onClick={closeEditor} style={miniBtn}>
              Cancel
            </button>
            <button
              onClick={() => {
                onStamp(pkg.gk, { kind: effKind, note });
                closeEditor();
              }}
              disabled={!effKind}
              aria-describedby={effKind ? undefined : `${whyId}-kind`}
              style={{
                ...miniBtn,
                background: effKind ? C.ink : C.card,
                color: effKind ? C.card : C.inkSoft,
                borderColor: effKind ? C.ink : C.line,
                fontWeight: effKind ? 700 : 400,
                cursor: effKind ? "pointer" : "default",
              }}
            >
              Save
            </button>
            {!effKind && <Why id={`${whyId}-kind`}>Pick a stamp or type a note first.</Why>}
          </div>
        </div>
      )}

      {/* Out of flow, on the card's own top edge — see edgeBar. In flow this
          was a 15px child appearing between the header and the item rows on
          the FIRST check-in, so it pushed every remaining row in the package
          down by 15px, under the thumb that had just tapped one of them
          (invariant no-layout-shift-under-pointer). Mounting an absolutely positioned element reflows
          nothing, so the gate can stay exactly as it was — which is what keeps
          .mdl-gild the sole marker of completion. */}
      {gotQty > 0 && !done && (
        <div style={edgeBar}>
          <ProgressBar
            pct={(gotQty / totalQty) * 100}
            height={EDGE_BAR_H}
            radius={0}
          />
        </div>
      )}

      {open && (
        <>
          <div
            className={justOpened ? "mdl-reveal" : undefined}
            style={{
              "--i": 0,
              display: "flex",
              gap: 8,
              padding: "0 12px 8px",
              justifyContent: "flex-end",
              /* held at its tallest state so the row never changes height when
                 a button joins or leaves it — see BULK_ROW_H */
              minHeight: BULK_ROW_H,
              boxSizing: "content-box",
            }}
          >
            {/* the first stamp's only entrance; once one exists the band is
                the control. marginRight auto keeps the bulk buttons right. */}
            {!stamped && !editing && (
              <button
                onClick={openEditor}
                style={{ ...miniBtn, marginRight: "auto" }}
              >
                Stamp
              </button>
            )}
            {!done && (
              <button onClick={() => onBulk(pkg.items, true)} style={miniBtn}>
                Mark all received
              </button>
            )}
            {gotQty > 0 && (
              <button onClick={() => onBulk(pkg.items, false)} style={miniBtn}>
                Clear check-ins
              </button>
            )}
          </div>
          {pkg.items.map((it, i) => (
            <ItemRow
              key={it.key}
              className={justOpened ? "mdl-reveal" : undefined}
              revealIndex={i + 1}
              item={it}
              got={Math.min(it.qty, received[it.key] || 0)}
              onSet={onSet}
            />
          ))}
          {/* The way out of a search. A filtered card looks exactly like a
              one-line order, which is the wrong thing to believe when you are
              holding the envelope — so say how many lines the filters took and
              offer the whole order. Deliberately below the rows and outside
              the tap area of any of them. */}
          {(hiddenByFilters > 0 || revealed) && onToggleReveal && (
            <button
              onClick={() => onToggleReveal(pkg.gk)}
              aria-expanded={revealed}
              style={{
                width: "100%",
                minHeight: CTL_H,
                padding: "8px 12px",
                textAlign: "left",
                border: 0,
                borderTop: `1px solid ${C.line}`,
                background: "transparent",
                fontFamily: mono,
                fontSize: 11,
                color: C.inkSoft,
                cursor: "pointer",
              }}
            >
              {revealed ? (
                <>
                  Showing the whole order{" "}
                  <u style={{ textUnderlineOffset: 2 }}>back to matches</u>
                </>
              ) : (
                <>
                  +{hiddenByFilters} more line{hiddenByFilters === 1 ? "" : "s"}{" "}
                  in this order{" "}
                  <u style={{ textUnderlineOffset: 2 }}>show all</u>
                </>
              )}
            </button>
          )}
        </>
      )}
    </div>
  );
}

/* ---------- Item total (same product name across every seller) ---------- */

function ItemTotalRow({ item, received, onSet, onBulk, onOpenOrder, stampedGks }) {
  const totalQty = item.qty;
  const gotQty = item.items.reduce(
    (s, it) => s + Math.min(it.qty, received[it.key] || 0),
    0
  );
  const done = gotQty >= totalQty;
  const [open, setOpen] = useState(false);
  /* same gate as PackageCard's: the act of opening, never a re-render */
  const justOpened = useJustBecame(open, 500);
  const missingVal = outstandingOf(item.items, received).value;
  /* counts always cover every copy of the item; only the breakdown is filtered */
  const hiddenCopies = item.items.length - item.shown.length;
  const setLabel =
    item.sets.length === 0
      ? ""
      : item.sets.length === 1
      ? item.sets[0]
      : `${item.sets[0]} +${item.sets.length - 1} more`;
  const plural = (n, w) => `${n} ${w}${n === 1 ? "" : "s"}`;
  const copies = (n) => `${n} cop${n === 1 ? "y" : "ies"}`;
  /* counts first: they're short and always survive, while a long set list
     degrades to an ellipsis — and each copy's set is in the breakdown anyway */
  const meta = [plural(item.sellerCount, "seller"), plural(item.orderCount, "order"), setLabel]
    .filter(Boolean)
    .join(" · ");

  return (
    <div
      data-anchor={`t:${item.name}`}
      style={{
        /* the containing block for the top-edge progress bar below; PackageCard
           already had one for .mdl-gild */
        position: "relative",
        background: C.card,
        border: `1px solid ${done ? C.green : C.line}`,
        borderRadius: 8,
        overflow: "clip",
        boxShadow: `0 1px 2px ${C.shadow}`,
      }}
    >
      <button
        onClick={() => setOpen((o) => !o)}
        style={{
          width: "100%",
          textAlign: "left",
          background: "transparent",
          border: "none",
          cursor: "pointer",
          padding: "12px 12px",
          display: "flex",
          alignItems: "center",
          gap: 8,
        }}
      >
        <span
          style={{
            fontFamily: mono,
            fontSize: 10,
            color: C.inkSoft,
            transform: open ? "rotate(90deg)" : "none",
            /* the sheet's easing, and long enough to read: on the way closed
               this is the only thing that moves, because the rows are gone in
               the same commit as the tap */
            transition: "transform 200ms cubic-bezier(.16,1,.3,1)",
            display: "inline-block",
            flexShrink: 0,
          }}
        >
          ▶
        </span>
        <div style={{ flex: 1, minWidth: 0 }}>
          <div
            style={{
              fontWeight: 700,
              fontSize: 15,
              lineHeight: 1.3,
              color: C.ink,
              display: "-webkit-box",
              WebkitLineClamp: 2,
              WebkitBoxOrient: "vertical",
              overflow: "hidden",
            }}
          >
            {item.name}
          </div>
          <div
            style={{
              fontFamily: mono,
              fontSize: 11,
              color: C.inkSoft,
              overflow: "hidden",
              textOverflow: "ellipsis",
              whiteSpace: "nowrap",
            }}
          >
            {meta}
          </div>
        </div>
        <div style={{ flexShrink: 0, textAlign: "right" }}>
          <div
            style={{
              fontFamily: mono,
              fontSize: 15,
              fontWeight: 700,
              color: done ? C.green : C.ink,
              whiteSpace: "nowrap",
            }}
          >
            {gotQty}/{totalQty}
            {done ? " ✓" : ""}
          </div>
          {/* the unit rate, not the whole position — what one copy averaged.
              Labelled, so it never reads as the red outstanding figure below.
              The full position is still one tap away: expanding shows
              "$X across N copies · $Y avg". */}
          <div
            style={{
              fontFamily: mono,
              fontSize: 11.5,
              color: C.inkSoft,
              whiteSpace: "nowrap",
            }}
          >
            {money(item.avg)} / copy
          </div>
          {/* kept mounted but hidden once done: unmounting it took 13.5px off the
              header on the tap that completes the copy, and with it every row
              below (invariant no-layout-shift-under-pointer) */}
          <div
            aria-hidden={done || undefined}
            style={{
              fontFamily: cochin,
              fontSize: 12,
              fontWeight: 700,
              color: C.red,
              whiteSpace: "nowrap",
              visibility: done ? "hidden" : undefined,
            }}
          >
            {totalQty - gotQty} left · {money(missingVal)}
          </div>
        </div>
      </button>

      {/* the same top-edge bar as PackageCard's, for the same reason — see
          edgeBar. The wrapper above carries `position: relative` only to be
          this bar's containing block. */}
      {gotQty > 0 && !done && (
        <div style={edgeBar}>
          <ProgressBar
            pct={(gotQty / totalQty) * 100}
            height={EDGE_BAR_H}
            radius={0}
          />
        </div>
      )}

      {open && (
        <>
          <div
            className={justOpened ? "mdl-reveal" : undefined}
            style={{
              "--i": 0,
              padding: "0 12px 4px",
              fontFamily: mono,
              fontSize: 10.5,
              color: C.inkSoft,
            }}
          >
            {money(item.basis)} across {copies(totalQty)} · {money(item.avg)} avg
            {hiddenCopies > 0 &&
              ` · ${copies(hiddenCopies)} hidden by filters`}
          </div>
          {/* deliberately NOT reserved the way PackageCard's row is: there is no
              Stamp button here, so the two bulk buttons are 282px of the 313px
              a card gives them at 375px, neither wraps, and the row is one line
              in every state it passes through. Add a third control here and it
              will start wrapping like that one — reserve it then, and measure
              at 375px rather than assuming BULK_ROW_H still fits. */}
          <div
            className={justOpened ? "mdl-reveal" : undefined}
            style={{
              "--i": 1,
              display: "flex",
              gap: 8,
              padding: "0 12px 8px",
              justifyContent: "flex-end",
            }}
          >
            {!done && (
              <button onClick={() => onBulk(item.items, true)} style={miniBtn}>
                Mark all received
              </button>
            )}
            {gotQty > 0 && (
              <button onClick={() => onBulk(item.items, false)} style={miniBtn}>
                Clear check-ins
              </button>
            )}
          </div>
          {item.shown.map((it, i) => (
            <ItemRow
              key={it.key}
              className={justOpened ? "mdl-reveal" : undefined}
              revealIndex={i + 2}
              item={it}
              got={Math.min(it.qty, received[it.key] || 0)}
              onSet={onSet}
              variant="source"
              onOpenOrder={onOpenOrder}
              stamped={!!stampedGks?.has(gkOf(it))}
            />
          ))}
        </>
      )}
    </div>
  );
}

const dateInput = {
  fontFamily: mono,
  fontSize: 12,
  padding: "4px 8px",
  borderRadius: 6,
  border: `1px solid ${C.line}`,
  background: C.card,
  color: C.ink,
};

/* "14 cards" */
const cardsOf = (n) => `${n} card${n === 1 ? "" : "s"}`;

/* Why a control is disabled, read by aria-describedby. Clipped, not
   display:none, so it stays in the accessibility tree and takes no room. */
function Why({ id, children }) {
  return (
    <span
      id={id}
      style={{ position: "absolute", width: 1, height: 1, overflow: "hidden", clip: "rect(0 0 0 0)", whiteSpace: "nowrap" }}
    >
      {children}
    </span>
  );
}

const miniBtn = {
  fontFamily: mono,
  fontSize: 11.5,
  padding: "8px 12px",
  borderRadius: 5,
  border: `1px solid ${C.line}`,
  background: C.card,
  color: C.ink,
  cursor: "pointer",
};

/* ---------- the card's reserved geometry ----------
   Both of these exist for one reason: a card must not change height on the tap
   that checks a card in, because the rows below it are under the thumb that
   just tapped (invariant no-layout-shift-under-pointer). This is the same defect the save indicator's
   reserved slot fixed in the masthead, one level down and larger — measured at
   375px it was 28px, against that one's 12–14px.

   The progress bar is taken OUT OF FLOW rather than reserved: it lives on the
   card's top edge, absolutely positioned inside the card's existing
   `overflow: hidden` rounded box, so it is clipped to the card, catches no
   taps, and can be mounted and unmounted without moving anything. That is why
   it keeps its `gotQty > 0 && !done` gate — and so why it still cannot render
   at 100%, leaving .mdl-gild the only marker of a package completing. A
   reserved in-flow slot would have cost that. 3px because it is now a rule on
   an edge rather than a bar in a row, and it reads at a glance against the
   card's border either way. */
const EDGE_BAR_H = 3;
const edgeBar = {
  position: "absolute",
  top: 0,
  left: 0,
  right: 0,
  /* it now lies across the top of the header button, so it must be invisible
     to the pointer — a bar that swallowed that tap would stop the card from
     collapsing, and the rounding it does not need is the card's corner's job
     (hence radius={0} at the call sites) */
  pointerEvents: "none",
};

/* The package card's contextual action row, reserved at its TALLEST state.
   Its membership changes on the same tap — "Clear check-ins" joins "Stamp" and
   "Mark all received" — and at 375px those three want 60.6 + 143.7 + 129.9 px
   plus two 8px gaps = 350px in the 313px the card gives them, so both bulk
   labels wrap to a second line and the row grows 31px -> 46px. It shrinks by
   the same 15px on the tap that COMPLETES a package, where "Mark all received"
   leaves: reserving the tallest state pins both transitions at once.

   This is a counted constant, exactly like the save slot's 13ch, and it goes
   stale the same way: it is two lines of 11.5px mono plus miniBtn's 8px
   padding. Change either of those labels, miniBtn's font size or padding, or
   the card's width, and RE-MEASURE — jsdom has no layout, so the suite pins
   that the reservation is there and never varies, and can never say whether it
   is big enough.

   Measured, content height needed against the 46 reserved: 57 at 320px, 46 at
   360 / 375 / 390, 31 at 430 and 760 (where all three fit one line and the
   reservation is 15px of slack). So this covers 360px up, and **at 320px the
   row still steps 11px** — three buttons wrap to a THIRD line there. Left
   deliberately: 320 is below this app's stated 380px floor and is not a
   viewport current iOS runs, and reserving 57 would buy it by spending 26px of
   dead space in every expanded card at the widths that are real. The bar half
   of the fix is width-independent, so 320 still improves from 28px to 11px.
   If that last 11px is ever wanted, the way to get it without the dead space
   is to keep all three buttons mounted and hide the inapplicable one
   (`visibility: hidden`), which makes the row self-measuring at every width —
   at the cost of the visible label wrapping at rest, which is a look. */
const BULK_ROW_H = 46;

/* How long the app has to be in the background before coming back counts as
   "reopening it" rather than "glancing away". iOS keeps a home-screen web app's
   page alive when you switch away, so without this the only thing that resets
   Showing is the system evicting the page — which can be days. A short hop out
   to read a tracking number and straight back is not a new session, and
   flipping the list under someone mid-check-in is the mis-tap invariant no-layout-shift-under-pointer
   exists to prevent. A minute is comfortably longer than that hop and far
   shorter than any real "I'll come back to this later". */
const RESUME_RESET_MS = 60_000;

/* ---------- the toolbar vocabulary ----------
   One height for every control inside the disclosure panels. Before this,
   chips were `5px 11px`, selects `9px 8px` and buttons `9px 12px`, so nothing
   shared a baseline and the rows wrapped raggedly — that mismatch, not the
   colours, is what read as unfinished. Change CTL_H and every option cell,
   the day stepper and the key field follow. (The boxed `ctl`/`chip` controls
   this constant was written for are gone: the last of them — the file
   actions and the Sync panel's buttons — became a ruled action row and an
   option grid, see `.mdl-lrow` and the Ledger tab.) */
const CTL_H = 34;

/* the letterhead's animated parts: the selectors that rest them */
const LETTERHEAD_PARTS =
  ".mdl-head .mdl-seal, .mdl-head .mdl-seal .mdl-shine, .mdl-rule i, .mdl-title, .mdl-house, .mdl-tallies";

/* preset → label, module-level so the collapsed control and the expanded chips
   cannot drift apart. The values are deliberately heterogeneous — "all", raw
   numbers, "days", "custom" — because the numeric ones are used arithmetically
   when the range is applied. Do not stringify them. */
const RANGES = [
  ["all", "All time"],
  [30, "30 days"],
  [45, "45 days"],
  [60, "60 days"],
  [90, "90 days"],
  ["days", "Last…"],
  ["custom", "By month"],
];

/* ---------- the ruled head ----------
   The masthead already establishes a vocabulary the control region used to
   ignore: hairline rules, ruled thirds, uppercase mono micro-labels over
   values. This is that vocabulary continued — no boxes, no radii, no fills
   except the one accent that means "active" everywhere else in the app.
   Rules are `line`, NOT `gold`: gold is masthead ornament and fails for
   anything carrying information (2.09:1). */
const RULE = { height: 1, background: C.line };

const cellLab = {
  fontSize: 10,
  letterSpacing: "0.16em",
  textTransform: "uppercase",
  color: C.inkSoft,
};
/* minWidth 0 and the ellipsis on the TEXT CHILD, not here: text-overflow does
   nothing on a flex container, and a flex item defaults to minWidth:auto so it
   refuses to shrink. Measured before this was fixed — a long sort label took
   its cell from 114px to 182px, squeezed the other two, and pushed the document
   to 377px in a 375px viewport. */
const cellVal = {
  fontFamily: cochin,
  fontSize: 15,
  lineHeight: 1.15,
  color: C.ink,
  display: "flex",
  alignItems: "baseline",
  gap: 4,
  minWidth: 0,
};
const cellValText = {
  minWidth: 0,
  whiteSpace: "nowrap",
  overflow: "hidden",
  textOverflow: "ellipsis",
};
const cellFig = {
  fontSize: 10,
  color: C.inkSoft,
  whiteSpace: "nowrap",
  overflow: "hidden",
  textOverflow: "ellipsis",
};
/* `last` drops the divider on the right-hand cell */
const headCell = (last) => ({
  minHeight: 46,
  padding: "8px 8px 8px",
  display: "flex",
  flexDirection: "column",
  gap: 4,
  border: 0,
  borderRight: last ? "none" : `1px solid ${C.line}`,
  background: "transparent",
  textAlign: "left",
  cursor: "pointer",
  minWidth: 0,
});
/* the affordance. A cell built out of the same parts as the masthead's
   READ-ONLY tallies reads as a statistic, so the two cells that open something
   underline their value — a form's write-on rule, not a button box. */
const valUnder = (open) => ({
  borderBottom: `1px solid ${open ? C.accent : C.line}`,
  /* the rule takes the ink rather than switching to it — the same beat as the
     caret turning beside it, so the cell reads as one gesture */
  transition: "border-color 200ms ease",
});
const headCaret = (open) => ({
  fontSize: 10,
  color: C.inkSoft,
  flexShrink: 0,
  transform: open ? "rotate(180deg)" : "none",
  transition: "transform 140ms ease",
});
/* one option in the date or sort panel. The 1px gap over a `line` background
   is what draws the grid, so a missing cell would show the rule colour through
   — hence the last option spans the row. */
const optCell = (on) => ({
  height: CTL_H,
  border: 0,
  background: on ? C.accent : C.card,
  color: on ? C.card : C.ink,
  fontFamily: mono,
  fontSize: 11.5,
  display: "flex",
  alignItems: "center",
  justifyContent: "center",
  whiteSpace: "nowrap",
  cursor: "pointer",
});

const MON = ["Jan","Feb","Mar","Apr","May","Jun","Jul","Aug","Sep","Oct","Nov","Dec"];

/* sort vocabularies, one per view. Module-level so the panel and the collapsed
   value in the head cannot drift apart — the same mistake the date range's
   label made before RANGES was hoisted. */
const PKG_SORTS = [
  ["newest", "Newest"],
  ["oldest", "Oldest"],
  ["value", "$ remaining"],
  ["rate", "Unit rate"],
  ["seller", "Seller A–Z"],
];
const ITEM_SORTS = [
  ["missing", "Most missing"],
  ["basis", "Cost basis"],
  ["ordered", "Most ordered"],
  ["value", "$ remaining"],
  ["rate", "Unit rate"],
  ["name", "Name A–Z"],
];

/* Paper fill: a panel is to overlay the list (motion-disclosure-panels-arrive,
   debt panels-overlay-unbuilt), and an unfilled overlay shows the rows through
   it. `paper` is opaque. It is not `card`, which painted a beige rectangle with
   square, full-bleed edges. The option grid still reads: optGrid paints C.line
   and each optCell paints C.card over it, so the cells sit slightly raised
   against the panel. */
const panelWrap = {
  padding: "4px 8px 12px",
  borderTop: `1px solid ${C.line}`,
  background: C.paper,
};
/* the 1px gap over a `line` background IS the grid — cells paint `card` over it */
const optGrid = (cols) => ({
  display: "grid",
  gridTemplateColumns: `repeat(${cols}, minmax(0, 1fr))`,
  gap: 1,
  background: C.line,
  border: `1px solid ${C.line}`,
  marginTop: 8,
});
const subRow = { display: "flex", alignItems: "center", gap: 8, marginTop: 8 };
const subHead = { display: "flex", alignItems: "center", gap: 8, margin: "12px 0 8px" };
/* the rule is an inset shadow, not a border: a 1px border eats the content box
   and leaves the − and + at 32px, under the app's own touch floor */
const well = {
  display: "inline-flex",
  alignItems: "stretch",
  height: CTL_H,
  borderRadius: 999,
  background: C.card,
  overflow: "hidden",
  boxShadow: `inset 0 0 0 1px ${C.line}`,
};
const dayStep = {
  width: CTL_H,
  border: 0,
  background: "transparent",
  color: C.ink,
  fontFamily: mono,
  fontSize: 15,
  cursor: "pointer",
};
const numBox = {
  width: 46,
  border: 0,
  background: "transparent",
  textAlign: "center",
  fontFamily: mono,
  fontSize: 13,
  color: C.ink,
  outline: "none",
  boxShadow: `inset 1px 0 0 ${C.line}, inset -1px 0 0 ${C.line}`,
};
const exactToggle = {
  height: CTL_H,
  display: "flex",
  alignItems: "center",
  gap: 8,
  marginTop: 12,
  border: 0,
  background: "transparent",
  fontFamily: mono,
  fontSize: 11,
  color: C.inkSoft,
  cursor: "pointer",
  padding: 0,
};
/* An underlined text button, for secondary actions that shouldn't carry a
   control's weight. */
const linkBtn = {
  fontFamily: mono,
  fontSize: 11,
  color: C.inkSoft,
  background: "transparent",
  border: "none",
  cursor: "pointer",
  textDecoration: "underline",
  textUnderlineOffset: 2,
  padding: 0,
};

/* ---------- the Sync panel's particulars ----------
   Micro-label beside a mono value: the head cells' own two parts, laid on
   their side so three of them stack under the option grid. `minmax(0, 1fr)`
   on the value track for the reason headCell needs minWidth 0 — the photo
   target is 44 characters, wider than a 375px column minus the label, and it
   has to wrap inside its track rather than push the panel past the page. */
/* One row of a ruled card, on the Ledger tab and in the Filters popover: label
   and sub line left, mono value right. The chevron is CSS, shown on a row that
   opens something (aria-expanded) or a `big` one, so it never enters the row's
   text. `head` is a plain heading over an option grid that is always open, so it
   is no button. `big` sets the value as a large count on a row that opens a page. */
const LedgerRow = ({ label, sub, value, accent, expanded, pressed, onClick, disabled, head, big }) => {
  const Row = head ? "div" : "button";
  return (
    <Row
      className={`mdl-lrow${head ? " mdl-static" : ""}${big ? " mdl-big" : ""}`}
      onClick={onClick}
      disabled={disabled}
      aria-expanded={expanded}
      aria-pressed={pressed}
    >
      <span className="l">
        <span className="t">{label}</span>
        {sub && <span className="s">{sub}</span>}
      </span>
      {value && (
        <span className="v" style={accent ? { color: accent } : null}>
          {value}
        </span>
      )}
    </Row>
  );
};

/* The Recent panel's rows, in a scroll of at most 360px. Every row has one fixed height. Only
   the 72px cell at its right edge is a control, and only on a live row; an end state is plain
   text in the same cell, so a row keeps its size. The subject is never a control. Day headings
   stick to the top of the scroll. The cell carries a scroll margin as tall as the bottom bar, so
   a keyboard focus or a scripted scroll lands it above the bar. A finger gets no such help: at
   375px the first row's cell can open half under the bar (debt recent-undo-under-bar). */
const hhmm = (ms) => {
  const d = new Date(ms);
  return `${String(d.getHours()).padStart(2, "0")}:${String(d.getMinutes()).padStart(2, "0")}`;
};
/* the words a row's Undo control is named by: "Undo checked Counterspell, Alpha Cards" */
const undoName = (e, v) =>
  `Undo ${rowLabel(e).toLowerCase().replace(" · ", " ").replace(" → ", " to ")} ${v.subject}${v.seller ? `, ${v.seller}` : ""}`;
const RecentPanel = ({ rows, log, ledger, onUndo }) => {
  const undone = new Map(log.filter((e) => e.kind === "undo").map((e) => [e.of, e]));
  const groups = groupByDay(rows, Date.now());
  if (!groups.length)
    return (
      <div className="mdl-panel" style={panelWrap}>
        <div style={partVal}>Nothing logged yet.</div>
      </div>
    );
  return (
    <div className="mdl-panel" style={panelWrap}>
      <div className="rp-list" tabIndex={0} aria-label="Recent actions">
        {groups.map((g) => (
          <React.Fragment key={g.label}>
            <div className="rp-dh" role="heading" aria-level={3}>
              {g.label}
            </div>
            {g.rows.map((e) => {
              const st = rowState(e, log, ledger);
              const u = undone.get(e.id);
              const v = rowView(e, ledger);
              const lost = st === "undone" && u?.photoLost;
              return (
                <div key={e.id} className={`rp-rr${st === "undone" ? " undone" : ""}`}>
                  <span className="l">
                    <span className="k">
                      <span className="a">{rowLabel(e)}</span>
                      <span className="tm">{hhmm(e.at)}</span>
                    </span>
                    <span className="n">
                      <span className="nm">{v.subject}</span>
                      {v.figure && <span className="fg">{v.figure}</span>}
                    </span>
                    <span className={`s${lost ? " lost" : ""}`}>{lost ? "Photo not restored" : v.seller}</span>
                  </span>
                  {st === "live" ? (
                    <button className="r" aria-label={undoName(e, v)} onClick={() => onUndo(e)}>
                      <span className="undo">UNDO</span>
                    </button>
                  ) : (
                    <span className="r">
                     <span className="end">
                      {st === "undone" ? (
                        <>
                          <span>UNDONE</span>
                          <span>{u ? hhmm(u.at) : ""}</span>
                        </>
                      ) : st === "changed" ? (
                        <>
                          <span>CHANGED</span>
                          <span>SINCE</span>
                        </>
                      ) : (
                        <>
                          <span>NOTHING</span>
                          <span>TO UNDO</span>
                        </>
                      )}
                     </span>
                    </span>
                  )}
                </div>
              );
            })}
          </React.Fragment>
        ))}
      </div>
    </div>
  );
};

const partGrid = {
  display: "grid",
  gridTemplateColumns: "auto minmax(0, 1fr)",
  columnGap: 12,
  rowGap: 4,
  alignItems: "baseline",
  marginTop: 0,
};
const partLab = { ...cellLab, whiteSpace: "nowrap" };

/* ---------- the saved-versions list ----------
   A hairline per row and the head cells' own two parts laid on their side, so
   the list reads as more of the ruled region rather than as a tray dropped
   into it. No fills and no radii: `restoreCell` is the one exception, and only
   when armed, because a primed destructive control has to be unmistakable. */
const verRow = { borderTop: `1px solid ${C.line}`, paddingTop: 8 };
const verHead = {
  display: "flex",
  alignItems: "baseline",
  gap: 8,
  width: "100%",
  padding: 0,
  border: 0,
  background: "transparent",
  textAlign: "left",
  cursor: "pointer",
};
const verWhen = { fontFamily: mono, fontSize: 11, color: C.ink, flexShrink: 0 };
const verFig = {
  fontFamily: mono,
  fontSize: 10.5,
  color: C.inkSoft,
  marginLeft: "auto",
  flexShrink: 0,
};
/* the force's treatment, in red rather than manila: a restore replaces the
   ledger, which is the one thing "Push anyway" does not do */
const restoreCell = (armed) => ({
  ...optCell(false),
  padding: "0 12px",
  border: `1px solid ${armed ? C.red : C.line}`,
  background: armed ? C.red : C.redSoft,
  color: armed ? C.card : C.red,
  fontWeight: armed ? 700 : 400,
});
const partVal = {
  fontFamily: mono,
  fontSize: 11,
  lineHeight: 1.5,
  color: C.inkSoft,
  minWidth: 0,
  overflowWrap: "anywhere",
};
/* A text field's touch hit area (ux-a11y-floor). An input takes no pseudo-element,
   so the label around it grows instead, and a tap on a label focuses its field.
   The label is a flex box with no styling of its own, so it adds no line-box
   strut and the field's drawn box does not move. The margin belongs on the
   label, not the field. `reach` is [up, down], the label's hit area in px above
   and below the field's centre, for two fields stacked 8px apart. Equal 45px
   areas overlap, the later label takes the overlap, and a point hit-test
   reaches about 1px past an area, so the first field read 43px at some page
   offsets (envelope composer, 402 and 466). Each side is sized by measuring
   the walk the screen check makes, not by the geometry alone. */
const Fld = ({ style, reach, children }) => (
  <label
    className={reach ? "mdl-fld mdl-fld-reach" : "mdl-fld"}
    style={{
      display: "flex",
      ...(reach && { "--hit-up": `${reach[0]}px`, "--hit-down": `${reach[1]}px` }),
      ...style,
    }}
  >
    {children}
  </label>
);
/* The token field is a write-on rule like FIND, not a box. 16px is not a
   choice: iOS zooms the page on focusing any input smaller than that, and the
   viewport meta deliberately leaves the user able to zoom. */
const keyField = {
  flex: "1 1 0",
  minWidth: 0,
  height: CTL_H,
  boxSizing: "border-box",
  border: 0,
  borderBottom: `1px solid ${C.line}`,
  borderRadius: 0,
  background: "transparent",
  fontFamily: mono,
  fontSize: 16,
  color: C.ink,
  outline: "none",
  padding: "0",
};
/* the month chips' treatment: an option cell carrying its own rule */
const keySave = {
  ...optCell(false),
  padding: "0 12px",
  border: `1px solid ${C.line}`,
  flexShrink: 0,
};

/* Every way the remote backup can fail, phrased for someone holding a phone.
   Keyed by the `.code` window.remote puts on its errors — see entry.jsx.
   The offline wording is deliberately reassuring: nothing was lost, this is a
   backup rather than a sync, and the ledger on the device is still the real
   one. */
const REMOTE_SAYS = {
  "no-key": "Older versions can’t be loaded on this device.",
  "no-access": "Older versions can’t be loaded on this device.",
  "bad-key": "Older versions can’t be loaded on this device.",
  auth: "Older versions can’t be loaded on this device.",
  forbidden: "Older versions can’t be loaded on this device.",
  "rate-limit": "Too many requests. Try again shortly.",
  conflict: "The backup changed in the meantime.",
  missing: "There are no older versions yet.",
  "no-branch": "There are no older versions yet.",
  offline: "No connection. The ledger is safe on this device.",
  server: "The backup service is having trouble. Try again.",
  "bad-response":
    "That isn’t a CH Post ledger. Nothing on this device was changed.",
};

/* A SEPARATE table, and photo failures get a separate piece of state, because
   the ledger's codes drive `pushState` and `pushState === "conflict"` is the
   only thing gating "Push anyway" — which force-overwrites the LEDGER. GitHub
   answers 409 to rapid successive writes on one repo, so routing a throttled
   photo upload through the ledger's error path would offer the user a button
   that silently discards another device's check-ins. Photos must never be able
   to arm that. */
/* A timer that only schedules background work (a push, a retry, a sweep) must
   not keep a Node host alive after the page is gone. In a browser the handle
   is a number and unref does not exist, so this is a plain setTimeout there. */
function bgTimeout(fn, ms) {
  const t = setTimeout(fn, ms);
  t?.unref?.();
  return t;
}
/* The row a reply must not move: the one under a resting mouse, else the first in view, then the
   cards around it, each with where it sits now (see useLayoutEffect on anchorRef). */
function pickAnchor(mouse) {
  const rows = [...document.querySelectorAll("[data-anchor]")];
  let el = mouse && document.elementFromPoint?.(mouse.x, mouse.y)?.closest("[data-anchor]");
  el = el || rows.find((r) => r.getBoundingClientRect().top >= 0) || rows[0];
  const chain = [];
  for (; el; el = el.parentElement?.closest("[data-anchor]"))
    chain.push({ key: el.dataset.anchor, top: el.getBoundingClientRect().top });
  return chain;
}
const NO_PHOTO_BACKUP =
  "Some photos are not backed up yet. They stay on this device and sync again on their own.";
const PHOTO_SAYS = {
  "no-access":
    "Photos need more setup on this device, so they could not sync from it.",
  "no-key": "Photos need a key to sync. The ledger above is safe either way.",
  auth: NO_PHOTO_BACKUP,
  forbidden: NO_PHOTO_BACKUP,
  "rate-limit": NO_PHOTO_BACKUP,
  "no-branch": NO_PHOTO_BACKUP,
  missing: NO_PHOTO_BACKUP,
  offline: "No connection, so photos didn’t sync. Nothing was lost.",
  unreadable: "This device’s photos could not be read, so no new photos were backed up.",
  conflict: NO_PHOTO_BACKUP,
  server: NO_PHOTO_BACKUP,
};

/* The ONE place a payload is turned into a ledger, and the only thing standing
   between a corrupt file and a wiped one. Two callers now — the restore path
   and the merge path — which is exactly why it stopped being two inline lines
   inside applyBackup. `{"hello":"world"}` parses as JSON perfectly well; the
   `mailday` marker and an items ARRAY are what make it ours.
   Throws bare, like it always did: callers report `bad-response`. */
function parseLedger(text) {
  const data = JSON.parse(text);
  if (!data.mailday || !Array.isArray(data.items)) throw new Error();
  return data;
}

/* ---------- Upload zone ---------- */

function UploadZone({ onFile, error, replacing }) {
  const inputRef = useRef(null);
  const [drag, setDrag] = useState(false);
  return (
    <div
      onDragOver={(e) => {
        e.preventDefault();
        setDrag(true);
      }}
      onDragLeave={() => setDrag(false)}
      onDrop={(e) => {
        e.preventDefault();
        setDrag(false);
        const f = e.dataTransfer.files?.[0];
        if (f) onFile(f);
      }}
      style={{
        border: `2px dashed ${drag ? C.green : C.inkSoft}`,
        borderRadius: 12,
        background: drag ? C.greenSoft : C.card,
        padding: "40px 24px",
        textAlign: "center",
        transition: "all 140ms ease",
      }}
    >
      <div style={{ fontSize: 34, marginBottom: 8 }}>📬</div>
      <div style={{ fontWeight: 700, fontSize: 16, color: C.ink }}>
        Drop your OrderWand CSV here
      </div>
      <div style={{ fontSize: 13, color: C.inkSoft, margin: "4px 0 16px" }}>
        {replacing
          ? "CSV imports merge with what\u2019s here; a .json backup restores everything."
          : "In OrderWand: pick \u201COrderWand CSV\u201D from the drop list, click File, then bring it here."}
      </div>
      <button
        onClick={() => inputRef.current?.click()}
        style={{
          fontFamily: cochin,
          fontWeight: 700,
          fontSize: 14,
          background: C.ink,
          color: C.card,
          border: "none",
          borderRadius: 8,
          padding: "8px 20px",
          cursor: "pointer",
        }}
      >
        Choose file
      </button>
      <input
        ref={inputRef}
        type="file"
        accept=".csv,.json,text/csv,application/json"
        style={{ display: "none" }}
        onChange={(e) => {
          const f = e.target.files?.[0];
          if (f) onFile(f);
          e.target.value = "";
        }}
      />
      {error && (
        <div
          style={{
            marginTop: 12,
            color: C.red,
            background: C.redSoft,
            borderRadius: 8,
            padding: "8px 12px",
            fontSize: 13,
            display: "inline-block",
          }}
        >
          {error}
        </div>
      )}
    </div>
  );
}

/* ---------- Notice banner ---------- */

function Notice({ children, actionLabel, onAction, onDismiss }) {
  return (
    <div
      style={{
        display: "flex",
        alignItems: "center",
        gap: 8,
        background: C.greenSoft,
        border: `1px solid ${C.green}`,
        color: C.ink,
        borderRadius: 8,
        padding: "8px 12px",
        fontSize: 13,
        marginBottom: 12,
      }}
    >
      <span style={{ flex: 1 }}>{children}</span>
      {actionLabel && (
        <button
          onClick={onAction}
          style={{ ...miniBtn, fontSize: 11.5, padding: "4px 8px", flexShrink: 0 }}
        >
          {actionLabel}
        </button>
      )}
      {onDismiss && (
        <button
          onClick={onDismiss}
          aria-label="Dismiss"
          style={{
            border: "none",
            background: "transparent",
            cursor: "pointer",
            color: C.inkSoft,
            fontSize: 14,
            padding: 0,
          }}
        >
          ✕
        </button>
      )}
    </div>
  );
}

/* ---------- Envelope photos ---------- */

/* Resolves photo ids to object URLs and revokes them on the way out — leaking
   these keeps whole images alive in memory for the life of the page. */
/* `epoch` exists because the key below is the id list and nothing else, and a
   pull can write blobs WITHOUT changing that list — same ids, new array,
   identical join, so the effect never re-runs and the photos you just
   downloaded stay blank squares until a reload. Anything that writes to the
   photo store bumps the epoch; that is what puts them on screen. */
/* The set of package keys whose stamp satisfies `pred`, with an identity that
   changes only when the MEMBERSHIP does. `stamps` is a fresh object on every
   note edit, and if that rebuilt liveItems → packages, packageOrder would
   re-freeze the sort mid-check-in — the leapfrog invariant no-layout-shift-under-pointer exists to
   prevent. Keying the memo on the sorted membership string keeps a typo fix
   from reshuffling the list. `pred` must be a module-level constant. */
function useGkSet(stamps, pred) {
  const key = useMemo(
    () =>
      Object.keys(stamps)
        .filter((gk) => pred(stamps[gk]))
        .sort()
        .join("\u0000"),
    [stamps, pred]
  );
  return useMemo(() => new Set(key ? key.split("\u0000") : []), [key]);
}

function usePhotoUrls(ids, epoch = 0) {
  const key = `${epoch}|${(ids || []).join(",")}`;
  const [urls, setUrls] = useState({});
  useEffect(() => {
    let dead = false;
    const made = [];
    (async () => {
      const next = {};
      for (const id of ids || []) {
        const blob = await window.photos?.get(id).catch(() => null);
        if (!blob) continue;
        const url = URL.createObjectURL(blob);
        made.push(url);
        next[id] = url;
      }
      if (dead) made.forEach((u) => URL.revokeObjectURL(u));
      else setUrls(next);
    })();
    return () => {
      dead = true;
      made.forEach((u) => URL.revokeObjectURL(u));
    };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [key]);
  return urls;
}

/* The photo viewer is a modal dialog: focus moves in on open, Escape or a tap
   on the scrim closes it, and the strip returns focus to the thumbnail. The
   picture is the only thing to reach, so Tab stays on the dialog. */
function PhotoViewer({ src, onClose }) {
  const ref = useRef(null);
  useEffect(() => ref.current?.focus(), []);
  return (
    <div
      ref={ref}
      role="dialog"
      aria-modal="true"
      aria-label="Envelope photo viewer"
      tabIndex={-1}
      onClick={onClose}
      onKeyDown={(e) => {
        if (e.key === "Escape") onClose();
        else if (e.key === "Tab") e.preventDefault();
      }}
      style={{
        position: "fixed",
        inset: 0,
        background: C.scrim,
        zIndex: 50,
        display: "flex",
        alignItems: "center",
        justifyContent: "center",
        padding: 16,
        cursor: "zoom-out",
        outline: "none",
      }}
    >
      <img
        src={src}
        alt="Envelope photo"
        style={{ maxWidth: "100%", maxHeight: "100%", borderRadius: 8 }}
      />
    </div>
  );
}

/* A photo neither this device nor the Worker holds, on an envelope past the grace
   period (pull-warns-on-what-it-drops). The tile stays 56px: it reads "Lost" and is
   not a button, so it takes no tap; its accessible name is the full sentence. */
const LOST_PHOTO_SAYS = "Photo lost: neither this device nor the backup has it.";
const LOST_GRACE_MS = 7 * 86400000;

function PhotoStrip({ ids, onRemove, epoch = 0, lost }) {
  const urls = usePhotoUrls(ids, epoch);
  const [zoom, setZoom] = useState("");
  const opener = useRef(null);
  const closeViewer = () => {
    setZoom("");
    opener.current?.focus();
  };
  if (!ids?.length) return null;
  return (
    <>
      <div style={{ display: "flex", gap: 4, flexWrap: "wrap" }}>
        {ids.map((id) => (
          <div key={id} style={{ position: "relative" }}>
            {lost?.has(id) && !urls[id] ? (
              <div
                role="img"
                aria-label={LOST_PHOTO_SAYS}
                title={LOST_PHOTO_SAYS}
                style={{
                  boxSizing: "border-box",
                  width: 56,
                  height: 56,
                  borderRadius: 8,
                  border: `1px solid ${C.line}`,
                  background: C.manila,
                  display: "flex",
                  alignItems: "center",
                  justifyContent: "center",
                  fontSize: 11,
                  color: C.manilaInk,
                }}
              >
                Lost
              </div>
            ) : (
              <button
                onClick={(e) => {
                  opener.current = e.currentTarget;
                  setZoom(id);
                }}
                aria-label="View photo"
                style={{
                  width: 56,
                  height: 56,
                  padding: 0,
                  borderRadius: 8,
                  border: `1px solid ${C.line}`,
                  background: urls[id] ? `url(${urls[id]}) center/cover` : C.manila,
                  cursor: "pointer",
                  display: "block",
                }}
              />
            )}
            {onRemove && (
              <button
                onClick={() => onRemove(id)}
                aria-label="Remove photo"
                style={{
                  position: "absolute",
                  top: -6,
                  right: -6,
                  width: 22,
                  height: 22,
                  lineHeight: "20px",
                  borderRadius: 999,
                  border: `1px solid ${C.line}`,
                  background: C.card,
                  color: C.red,
                  fontSize: 12,
                  padding: 0,
                  cursor: "pointer",
                }}
              >
                ✕
              </button>
            )}
          </div>
        ))}
      </div>
      {zoom && urls[zoom] && (
        <PhotoViewer src={urls[zoom]} onClose={closeViewer} />
      )}
    </>
  );
}

/* ---------- Envelope composer ---------- */

/* Draft state lives here, not in the app: re-rendering the whole ledger on
   every keystroke drops characters with the iOS keyboard up. */
function EnvelopeComposer({ initial, suggestions, onSave, onCancel, target, draftRef }) {
  /* reopen on the draft the app kept for this target, if there is one */
  const kept = draftRef.current.get(target) ?? null;
  const [draft, setDraft] = useState(kept?.draft ?? "");
  const [entries, setEntries] = useState(
    () => kept?.entries ?? (initial?.entries || []).map((e) => ({ ...e }))
  );
  const [note, setNote] = useState(kept?.note ?? (initial?.note || ""));
  const [photos, setPhotos] = useState(
    () => kept?.photos ?? [...(initial?.photos || [])]
  );
  /* hand the draft up only when it differs from where it started */
  useEffect(() => {
    const dirty =
      draft !== "" ||
      note !== (initial?.note || "") ||
      JSON.stringify(entries) !== JSON.stringify(initial?.entries || []) ||
      photos.join() !== (initial?.photos || []).join();
    /* delete then set, so the last key is the most recently touched composer */
    draftRef.current.delete(target);
    if (dirty) draftRef.current.set(target, { target, draft, entries, note, photos });
  }, [draft, entries, note, photos, initial, target, draftRef]);
  const whyId = useId();
  const [busy, setBusy] = useState(false);
  const camera = useRef(null);

  /* photos land in IndexedDB immediately; the envelope only ever carries ids.
     An orphan (added, then Cancel) is cleaned up by the sweep in the app. */
  const addPhoto = async (file) => {
    if (!file || !window.photos) return;
    setBusy(true);
    try {
      const blob = await shrinkImage(file);
      const id = newPhotoId();
      await window.photos.put(id, blob);
      setPhotos((p) => [...p, id]);
    } catch {
      /* out of space or an unreadable image — the envelope still saves */
    } finally {
      setBusy(false);
    }
  };

  const addName = (name) => {
    const nk = normName(name);
    if (!nk) return;
    setEntries((prev) => {
      const i = prev.findIndex((e) => normName(e.name) === nk);
      if (i === -1) return [{ name: name.trim(), qty: 1 }, ...prev];
      /* a re-tapped card bumps its count and jumps to the top, so the number
         you just changed is where you're already looking */
      const bumped = { ...prev[i], qty: prev[i].qty + 1 };
      return [bumped, ...prev.slice(0, i), ...prev.slice(i + 1)];
    });
    setDraft("");
  };

  const setQty = (nk, n) =>
    setEntries((prev) =>
      n <= 0
        ? prev.filter((e) => normName(e.name) !== nk)
        : prev.map((e) => (normName(e.name) === nk ? { ...e, qty: n } : e))
    );

  const q = normName(draft);
  const tokens = q ? q.split(" ") : [];
  const matches = q
    ? suggestions
        .filter((s) => tokens.every((t) => s.nk.includes(t)))
        .map((s) => ({
          s,
          rank: s.nk.startsWith(q) ? 0 : s.nk.includes(` ${q}`) ? 1 : 2,
        }))
        .sort(
          (a, b) =>
            a.rank - b.rank ||
            b.s.qty - a.s.qty ||
            a.s.name.localeCompare(b.s.name)
        )
        .slice(0, 6)
        .map((m) => m.s)
    : [];
  const exactHit = matches.some((s) => s.nk === q);
  const total = entries.reduce((s, e) => s + e.qty, 0);

  return (
    <div
      style={{
        background: C.card,
        border: `1px solid ${C.ink}`,
        borderRadius: 8,
        overflow: "clip",
        boxShadow: `0 1px 2px ${C.shadow}`,
      }}
    >
      <div
        style={{
          fontFamily: mono,
          fontSize: 11,
          letterSpacing: "0.14em",
          textTransform: "uppercase",
          color: C.inkSoft,
          padding: "12px 12px 8px",
        }}
      >
        {initial ? "Edit envelope" : "New envelope"}
      </div>

      <form
        onSubmit={(e) => {
          e.preventDefault();
          addName(draft);
        }}
        style={{ padding: "0 12px" }}
      >
        <Fld reach={[25, 22]}>
        <input
          value={draft}
          onChange={(e) => setDraft(e.target.value)}
          placeholder="Type a card name…"
          autoFocus
          autoComplete="off"
          autoCorrect="off"
          autoCapitalize="words"
          spellCheck={false}
          enterKeyHint="done"
          aria-label="Card name"
          style={{
            width: "100%",
            boxSizing: "border-box",
            fontFamily: cochin,
            /* 16px or iOS Safari zooms the page on focus and never zooms back */
            fontSize: 16,
            padding: "8px 12px",
            borderRadius: 8,
            border: `1px solid ${C.line}`,
            background: C.card,
            color: C.ink,
            outline: "none",
          }}
        />
        </Fld>
      </form>

      {draft.trim() && (
        <div
          style={{
            margin: "8px 12px 0",
            border: `1px solid ${C.line}`,
            borderRadius: 8,
            maxHeight: "40vh",
            overflowY: "auto",
          }}
        >
          {matches.map((s) => (
            <button
              key={s.nk}
              /* keeps focus in the input so the keyboard never dips */
              onPointerDown={(e) => e.preventDefault()}
              onClick={() => addName(s.name)}
              style={{
                display: "flex",
                width: "100%",
                textAlign: "left",
                alignItems: "center",
                gap: 8,
                minHeight: 44,
                padding: "8px 12px",
                border: "none",
                borderBottom: `1px solid ${C.line}`,
                background: "transparent",
                cursor: "pointer",
              }}
            >
              <span
                style={{
                  flex: 1,
                  minWidth: 0,
                  fontFamily: cochin,
                  fontSize: 14,
                  color: C.ink,
                  display: "-webkit-box",
                  WebkitLineClamp: 2,
                  WebkitBoxOrient: "vertical",
                  overflow: "hidden",
                }}
              >
                {s.name}
              </span>
              <span
                style={{
                  fontFamily: mono,
                  fontSize: 10.5,
                  color: C.inkSoft,
                  flexShrink: 0,
                  whiteSpace: "nowrap",
                }}
              >
                {s.qty} out · {s.sellerCount} seller
                {s.sellerCount === 1 ? "" : "s"}
              </span>
            </button>
          ))}
          {!exactHit && (
            <button
              onPointerDown={(e) => e.preventDefault()}
              onClick={() => addName(draft)}
              style={{
                display: "block",
                width: "100%",
                textAlign: "left",
                minHeight: 44,
                padding: "8px 12px",
                border: "none",
                background: C.manila,
                color: C.manilaInk,
                fontFamily: cochin,
                fontSize: 13,
                cursor: "pointer",
              }}
            >
              Add “{draft.trim()}” as typed
            </button>
          )}
        </div>
      )}

      {entries.length > 0 && (
        <div style={{ marginTop: 8, borderTop: `1px solid ${C.line}` }}>
          {entries.map((e) => {
            const nk = normName(e.name);
            return (
              <div
                key={nk}
                style={{
                  display: "flex",
                  alignItems: "center",
                  gap: 8,
                  padding: "8px 12px",
                  borderBottom: `1px solid ${C.line}`,
                }}
              >
                <span
                  style={{
                    flex: 1,
                    minWidth: 0,
                    fontSize: 14,
                    color: C.ink,
                    display: "-webkit-box",
                    WebkitLineClamp: 2,
                    WebkitBoxOrient: "vertical",
                    overflow: "hidden",
                  }}
                >
                  {e.name}
                </span>
                <div
                  style={{
                    display: "flex",
                    alignItems: "center",
                    gap: 4,
                    flexShrink: 0,
                  }}
                >
                  <button
                    onClick={() => setQty(nk, e.qty - 1)}
                    style={dayStep}
                    aria-label={`One fewer ${e.name}`}
                  >
                    –
                  </button>
                  <span
                    style={{
                      fontFamily: mono,
                      fontSize: 13,
                      minWidth: 18,
                      textAlign: "center",
                    }}
                  >
                    {e.qty}
                  </span>
                  <button
                    onClick={() => setQty(nk, e.qty + 1)}
                    style={dayStep}
                    aria-label={`One more ${e.name}`}
                  >
                    +
                  </button>
                </div>
              </div>
            );
          })}
        </div>
      )}

      <div style={{ padding: "8px 12px 0" }}>
        <Fld reach={[21.5, 23]}>
        <input
          value={note}
          onChange={(e) => setNote(e.target.value)}
          placeholder="Note (optional) — tracking #, sender, mailer type…"
          aria-label="Envelope note"
          style={{
            width: "100%",
            boxSizing: "border-box",
            fontFamily: cochin,
            fontSize: 16,
            padding: "8px 12px",
            borderRadius: 8,
            border: `1px solid ${C.line}`,
            background: C.card,
            color: C.ink,
            outline: "none",
          }}
        />
        </Fld>
      </div>

      {window.photos && (
        <div
          style={{
            /* top 12, not 8: keeps the 44px target of the controls above */
            padding: "12px 12px 0",
            display: "flex",
            alignItems: "center",
            gap: 8,
            flexWrap: "wrap",
          }}
        >
          {/* `capture` opens the camera straight away on iOS rather than the
              photo picker — one tap from envelope in hand to label captured */}
          <input
            ref={camera}
            type="file"
            accept="image/*"
            capture="environment"
            style={{ display: "none" }}
            onChange={(e) => {
              const f = e.target.files?.[0];
              if (f) addPhoto(f);
              e.target.value = "";
            }}
          />
          <button
            onClick={() => camera.current?.click()}
            disabled={busy}
            style={{ ...miniBtn, opacity: busy ? 0.6 : 1 }}
          >
            {busy ? "Adding…" : "Photo of the label"}
          </button>
          <PhotoStrip
            ids={photos}
            onRemove={(id) => setPhotos((p) => p.filter((x) => x !== id))}
          />
        </div>
      )}

      <div
        style={{
          display: "flex",
          alignItems: "center",
          gap: 8,
          /* 12 top and bottom, not 8: keeps a 44px target for the controls here */
          padding: "12px 12px 12px",
        }}
      >
        <span style={{ fontFamily: mono, fontSize: 11, color: C.inkSoft }}>
          {total} card{total === 1 ? "" : "s"}
        </span>
        <span style={{ flex: 1 }} />
        <button onClick={onCancel} style={miniBtn}>
          Cancel
        </button>
        <button
          onClick={() =>
            onSave({ id: initial?.id, entries, note: note.trim(), photos })
          }
          disabled={entries.length === 0}
          aria-describedby={entries.length ? undefined : `${whyId}-cards`}
          style={{
            ...miniBtn,
            background: entries.length ? C.ink : C.card,
            color: entries.length ? C.card : C.inkSoft,
            borderColor: entries.length ? C.ink : C.line,
            fontWeight: entries.length ? 700 : 400,
            cursor: entries.length ? "pointer" : "default",
          }}
        >
          {initial ? "Save changes" : "Save envelope"}
        </button>
        {entries.length === 0 && <Why id={`${whyId}-cards`}>Add a card first.</Why>}
      </div>
    </div>
  );
}

/* ---------- A recorded envelope, waiting to be tied to a package ---------- */

function EnvelopeCard({ env, ranked, onAssign, onDiscard, onEdit, photoEpoch, lostPhotos }) {
  const [confirmDiscard, setConfirmDiscard] = useState(false);
  const [showAll, setShowAll] = useState(false);
  const timer = useRef(null);
  useEffect(() => () => clearTimeout(timer.current), []);

  /* two-tap, same as the Reset button. Arming anything disarms everything
     else: one timer, one armed control. */
  const disarm = () => {
    setConfirmDiscard(false);
  };
  const arm = (set, val) => {
    disarm();
    set(val);
    clearTimeout(timer.current);
    timer.current = setTimeout(disarm, 4000);
  };

  const total = env.entries.reduce((s, e) => s + e.qty, 0);
  const { list, tied, explainable } = ranked;
  const shown = showAll ? list : list.slice(0, 3);
  const when = new Date(env.createdAt).toISOString().slice(0, 10);

  return (
    <div
      data-anchor={`e:${env.id}`}
      style={{
        background: C.card,
        border: `1px solid ${C.line}`,
        borderRadius: 8,
        overflow: "clip",
        boxShadow: `0 1px 2px ${C.shadow}`,
      }}
    >
      <div
        style={{
          display: "flex",
          alignItems: "center",
          gap: 8,
          padding: "12px 12px 8px",
        }}
      >
        <span
          style={{
            flex: 1,
            minWidth: 0,
            fontFamily: mono,
            fontSize: 11,
            letterSpacing: "0.12em",
            textTransform: "uppercase",
            color: C.inkSoft,
          }}
        >
          Envelope · {when} · {total} card{total === 1 ? "" : "s"}
        </span>
        <button
          onClick={() => onEdit(env.id)}
          style={{ ...miniBtn, fontSize: 11, padding: "4px 8px" }}
        >
          Edit
        </button>
        {/* The arm must not shrink or move the label or Edit
            (ux-press-moves-nothing). So the long ask cannot sit in this row:
            Discard keeps its width, and the ask and its Cancel open as a
            panel that hangs below the row without taking space. */}
        <span style={{ position: "relative", display: "flex" }}>
          <button
            onClick={() => arm(setConfirmDiscard, true)}
            style={{
              ...miniBtn,
              fontSize: 11,
              padding: "4px 8px",
              color: confirmDiscard ? C.card : C.red,
              background: confirmDiscard ? C.red : C.card,
              borderColor: confirmDiscard ? C.red : C.redSoft,
            }}
          >
            Discard
          </button>
          {confirmDiscard && (
            <span
              style={{
                position: "absolute",
                top: "calc(100% + 4px)",
                right: 0,
                zIndex: 5,
                display: "flex",
                gap: 4,
                padding: 4,
                background: C.card,
                border: `1px solid ${C.redSoft}`,
                borderRadius: 8,
                boxShadow: `0 2px 6px ${C.shadow}`,
              }}
            >
              <button
                autoFocus
                onClick={disarm}
                style={{ ...miniBtn, fontSize: 11, padding: "4px 8px" }}
              >
                Cancel
              </button>
              <button
                onClick={() => onDiscard(env.id)}
                style={{
                  ...miniBtn,
                  fontSize: 11,
                  padding: "4px 8px",
                  whiteSpace: "nowrap",
                  color: C.card,
                  background: C.red,
                  borderColor: C.red,
                  fontWeight: 700,
                }}
              >
                {`Tap again to discard ${cardsOf(total)}`}
              </button>
            </span>
          )}
        </span>
      </div>

      <div style={{ padding: "0 12px 8px" }}>
        {env.entries.map((e) => {
          const nk = normName(e.name);
          return (
            <div
              key={nk}
              style={{
                display: "flex",
                alignItems: "baseline",
                gap: 8,
                fontSize: 13.5,
                color: C.ink,
                padding: "0 0",
              }}
            >
              <span style={{ flex: 1, minWidth: 0 }}>
                {e.qty > 1 ? `×${e.qty} ` : ""}
                {e.name}
              </span>
              {!explainable.has(nk) && (
                <span
                  style={{
                    fontFamily: mono,
                    fontSize: 10,
                    color: C.manilaInk,
                    background: C.manila,
                    borderRadius: 999,
                    padding: "0 8px",
                    flexShrink: 0,
                  }}
                >
                  no outstanding copy
                </span>
              )}
            </div>
          );
        })}
        {env.note && (
          <div
            style={{
              marginTop: 4,
              fontFamily: mono,
              fontSize: 11,
              color: C.inkSoft,
              wordBreak: "break-word",
            }}
          >
            {env.note}
          </div>
        )}
        {env.photos?.length > 0 && (
          <div style={{ marginTop: 8 }}>
            <PhotoStrip
              ids={env.photos}
              epoch={photoEpoch}
              lost={Date.now() - env.createdAt > LOST_GRACE_MS ? lostPhotos : undefined}
            />
          </div>
        )}
      </div>

      <div style={{ borderTop: `1px solid ${C.line}`, padding: "8px 12px 12px" }}>
        {list.length === 0 ? (
          <div style={{ fontSize: 13, color: C.inkSoft }}>
            No outstanding package accounts for any of these. It'll start
            matching if a later import brings in the order.
          </div>
        ) : (
          <>
            <div
              style={{
                fontFamily: mono,
                fontSize: 10.5,
                letterSpacing: "0.12em",
                textTransform: "uppercase",
                color: C.inkSoft,
                marginBottom: 8,
              }}
            >
              Could have come from
            </div>
            {tied > 1 && (
              <div
                style={{
                  fontSize: 12.5,
                  color: C.manilaInk,
                  background: C.manila,
                  borderRadius: 6,
                  padding: "4px 8px",
                  marginBottom: 8,
                }}
              >
                {tied} packages fit these cards equally well — pick the right
                one yourself.
              </div>
            )}
            <div style={{ display: "flex", flexDirection: "column", gap: 8 }}>
              {shown.map((c) => {
                return (
                  <div
                    key={c.pkg.gk}
                    style={{
                      display: "flex",
                      alignItems: "center",
                      gap: 8,
                      border: `1px solid ${C.line}`,
                      borderRadius: 8,
                      padding: "8px 8px",
                    }}
                  >
                    <div style={{ flex: 1, minWidth: 0 }}>
                      <div
                        style={{
                          fontWeight: 700,
                          fontSize: 14,
                          color: C.ink,
                          overflow: "hidden",
                          textOverflow: "ellipsis",
                          whiteSpace: "nowrap",
                        }}
                      >
                        {c.pkg.seller}
                      </div>
                      <div
                        style={{
                          fontFamily: mono,
                          fontSize: 10.5,
                          color: C.inkSoft,
                          overflow: "hidden",
                          textOverflow: "ellipsis",
                          whiteSpace: "nowrap",
                        }}
                        title={c.pkg.orderId}
                      >
                        {c.pkg.date && `${c.pkg.date} · `}
                        {isUntracked(c.pkg) ? "○ untracked · " : ""}
                        {c.pkg.orderId}
                      </div>
                      <div
                        style={{
                          fontFamily: mono,
                          fontSize: 11,
                          color: c.exact ? C.green : C.inkSoft,
                          fontWeight: c.exact ? 700 : 400,
                        }}
                      >
                        {c.exact
                          ? `explains all ${c.matchedQty} · nothing left over`
                          : `${c.matchedQty} of ${c.entriesTotal} cards` +
                            (c.pkgLeft
                              ? ` · ${c.pkgLeft} more still owed`
                              : " · whole package")}
                      </div>
                    </div>
                    <button
                      onClick={() => onAssign(env, c)}
                      style={{
                        ...miniBtn,
                        flexShrink: 0,
                        fontSize: 11.5,
                        padding: "8px 8px",
                      }}
                    >
                      This one
                    </button>
                  </div>
                );
              })}
            </div>
            {list.length > 3 && (
              <button
                onClick={() => setShowAll((s) => !s)}
                style={{
                  /* the 8px above is padding now, so the hit centre sits higher and
                     the card edge does not cut the hit area short */
                  fontFamily: mono,
                  fontSize: 11,
                  color: C.inkSoft,
                  background: "transparent",
                  border: "none",
                  cursor: "pointer",
                  textDecoration: "underline",
                  textUnderlineOffset: 2,
                  padding: "8px 0 0",
                }}
              >
                {showAll
                  ? "show fewer"
                  : `show ${list.length - 3} more candidate${
                      list.length - 3 === 1 ? "" : "s"
                    }`}
              </button>
            )}
          </>
        )}
      </div>
    </div>
  );
}

/* ---------- Main app ---------- */

export default function MailDayLedger() {
  const [items, setItems] = useState([]);
  const [received, setReceived] = useState({});
  /* item key -> ms of its last check or un-check; what lets the two-device merge
     carry an un-check. Persisted: invariant saved-state-shape. */
  const [receivedAt, setReceivedAt] = useState({});
  /* item key -> ms of its last real check-in (a count that rose). A check-in writes it; an un-check,
     a "One fewer" and a restore never do. The end-of-day pile reads it.
     Persisted: invariant saved-state-shape, plan check-in-time-field. */
  const [checkedInAt, setCheckedInAt] = useState({});
  const [opened, setLoaded] = useState(false);
  /* the raw saved text when a list field is present but the wrong shape; the
     load stopped, so `loaded` stays false and nothing writes or syncs. */
  const [damaged, setDamaged] = useState(null);
  const loaded = opened && !damaged;
  const damagedRef = useRef(null);
  damagedRef.current = damaged;
  /* Lane B1: the one line a mend leaves, and the originals already kept this page */
  const [mended, setMended] = useState("");
  const keptRef = useRef(new Set());
  /* save the ledger as it came in to History, and wait for it. Throws when it
     cannot be written: the caller then refuses and changes nothing.
     milestones-taken-before-risk */
  const keep = async (text) => {
    if (keptRef.current.has(text)) return;
    if (!window.versions) throw new Error("unsaved");
    let lines = 0;
    let checked = 0;
    try {
      const d = JSON.parse(text);
      lines = Array.isArray(d.items) ? d.items.length : 0;
      checked = Object.values(d.received && typeof d.received === "object" ? d.received : {}).reduce(
        (n, v) => n + (typeof v === "number" ? v : 0),
        0
      );
    } catch {}
    try {
      await window.versions.put({ text, label: "damaged, as it came in", kind: "milestone", lines, checked });
    } catch {
      throw new Error("unsaved"); /* callers tell "no copy" from "not a ledger" by this message */
    }
    keptRef.current.add(text);
  };
  const mendNotice = (n) =>
    `${n} entr${n === 1 ? "y" : "ies"} could not be read; the original is in History.`;
  const [saving, setSaving] = useState("idle"); // idle | saving | saved | error
  const [query, setQuery] = useState("");
  /* The Filters popover by the Find pill. Not persisted: every load starts shut. */
  const [filtersOpen, setFiltersOpen] = useState(false);
  const [exactOpen, setExactOpen] = useState(false);
  const findRef = useRef(null);
  const barRef = useRef(null);
  /* Defaults to on: the app is opened with mail in hand, and the question is
     always "what is still outstanding". Not persisted (it isn't in the saved
     shape) — this is the state every load starts from, and one tap on the
     Showing row brings the received rows back for the session. */
  const [hideDone, setHideDone] = useState(true);
  /* the stamped filter — a filter on top of the normal list, like Showing,
     and ephemeral like it: not in the saved shape, starts off on every load */
  const [showStamped, setShowStamped] = useState(false);
  const [sticky, setSticky] = useState(() => new Set()); // just-checked rows stay visible under hideDone
  /* Packages that ignore the filters and render their whole order. Search
     filters *inside* a package, so one matching line draws a card that looks
     like a one-line order; this is the way back to the rest of it. Ephemeral
     UI state — never persisted, so invariant saved-state-shape's five-site rule doesn't apply
     and `resetAll` has nothing to do here. */
  const [revealed, setRevealed] = useState(() => new Set());
  const [jumpGk, setJumpGk] = useState(null);
  const jumpRef = useRef(null);
  const [uploadErr, setUploadErr] = useState("");
  const [showUpload, setShowUpload] = useState(false);
  const [confirmReset, setConfirmReset] = useState(false);
  const [confirmForce, setConfirmForce] = useState(false);
  /* ---- saved versions ----
     A rollback list, so the operations that can lose data in bulk each have
     something standing in front of them. All ephemeral UI state plus a cache of
     what the store holds — nothing here is persisted into the ledger, so
     invariant saved-state-shape's five sites (and merge-rules' sixth) do not apply. The
     versions themselves are built from snapshot(), which is what keeps it that
     way: a third READER of the one payload builder, never a fourth builder, so
     a new persisted key reaches them for free. `stamps` proved that — it
     shipped after this and needed no change here. */
  const [versionList, setVersionList] = useState([]);
  const [historyOpen, setHistoryOpen] = useState(false);
  const [openVersion, setOpenVersion] = useState(null);
  /* holds the id being confirmed rather than a boolean — see `arm` below */
  const [confirmRestore, setConfirmRestore] = useState(null);
  const [versionMsg, setVersionMsg] = useState(null);
  /* which row the message belongs to (a version id, sha, or "older"): an error
     shows where the finger was, not at the top of the panel (ux-answer-at-press) */
  const [versionMsgAt, setVersionMsgAt] = useState(null);
  /* null = the store is answering. A string = it is not, and every promise
     this feature makes is currently void — see the write path below. */
  const [versionsDown, setVersionsDown] = useState(null);
  /* null = never asked, [] = asked and the branch had none */
  const [olderVersions, setOlderVersions] = useState(null);
  const [olderBusy, setOlderBusy] = useState(false);
  const lastVersionAt = useRef(null);
  const skipFirstVersion = useRef(true);
  const [importMsg, setImportMsg] = useState("");
  const resetTimer = useRef(null);
  /* The remote backup collapses behind one control, exactly like the date
     range above — a disclosure, not a preference, so it isn't persisted and
     starts shut on every load. Push and Pull are manual: this is a backup, not
     a sync, and nothing here ever fires on its own. */
  const [syncOpen, setSyncOpen] = useState(false);
  const [remoteTarget, setRemoteTarget] = useState(null);
  const [remoteInfo, setRemoteInfo] = useState(null); // { hasKey, sha, pushedAt, pulledAt }
  const [workerKeySet, setWorkerKeySet] = useState(null); // null until asked, then true | false
  const [syncKeyMsg, setSyncKeyMsg] = useState("");
  const syncKeyInput = useRef(null);
  const [workerSyncedAt, setWorkerSyncedAt] = useState(null); // when a Worker call last succeeded
  const [serverDown, setServerDown] = useState(false); // false | "unknown" | "too-big" | "no-access": the last Worker call failed
  const [photoTarget, setPhotoTarget] = useState(null);
  /* Photos get their own message and their own progress. See PHOTO_SAYS: a
     photo failure that reached `pushState` could arm "Push anyway" and
     overwrite the ledger. */
  const [photoMsg, setPhotoMsg] = useState(null); // { tone, text }
  /* "I could not look" at the photo store rides the one advisory line
     (syncBroken) and clears when a later look succeeds. */
  const [photoUnreadable, setPhotoUnreadable] = useState(false);
  const [photoSync, setPhotoSync] = useState(null); // { dir, done, total }
  /* Bumped by every write to the photo store, so thumbnails re-resolve after a
     pull that kept the same ids — see usePhotoUrls. */
  const [photoEpoch, setPhotoEpoch] = useState(0);
  /* Ids the last push survey found on neither this device nor the Worker. Set only
     there: a pull names no photo as lost (pull-warns-on-what-it-drops). */
  const [lostPhotos, setLostPhotos] = useState(() => new Set());
  /* One flag for the whole operation, ledger phase and photo phase together.
     Without it the "Pushed ✓" flash flips Push back to enabled 2.5s in while
     uploads are still queued, and a second tap starts a CONCURRENT second loop:
     duplicate PUTs, double the rate budget, and genuinely simultaneous writes
     to one repo — which is what produces the 409 in the first place. */
  const [syncBusy, setSyncBusy] = useState(false);
  /* The sweep reads this synchronously. setState commits on React's schedule,
     and a timer armed two seconds ago does not wait for that. */
  const syncingRef = useRef(false);
  /* A sync now runs for minutes rather than milliseconds, so Reset and a
     restore can land in the middle of one. Every await-resume checks that its
     generation is still current and bails if the world moved on. */
  const syncGen = useRef(0);
  const [keyOpen, setKeyOpen] = useState(false);
  /* uncontrolled on purpose: the token is read once on submit and never enters
     React state, so it can't turn up in a state snapshot or a DevTools dump */
  const keyInput = useRef(null);
  const [dateFilter, setDateFilter] = useState({ preset: "all", from: "", to: "" });
  const [sortBy, setSortBy] = useState("newest");
  const [view, setView] = useState("packages"); // packages | items | mystery | ledger
  const listView = view === "packages" || view === "items";
  /* The Canceled page, a page of the Ledger tab. Not persisted. */
  const [canceledOpen, setCanceledOpen] = useState(false);
  const onCanceled = view === "ledger" && canceledOpen;
  /* The page takes the masthead off the screen. A masthead that mounts again
     afterwards starts drawn: it composes once per load. */
  const mastheadLeft = useRef(false);
  if (onCanceled) mastheadLeft.current = true;
  /* the page, and the tab it returns to, each start at their top */
  useLayoutEffect(() => {
    document.documentElement.scrollTop = 0;
  }, [canceledOpen]);

  /* Masthead collapse. The tall block is ordinary content that scrolls away;
     the slim bar below it is `position: sticky` with a FIXED height, so it is
     always in flow and pinning changes paint, never layout. The observer only
     toggles opacity/transform — both compositor-only. This is deliberate:
     invariant no-layout-shift-under-pointer forbids anything moving under the pointer mid-check-in, and a
     header that resized on scroll would be exactly that bug. Do not "improve"
     this into a height animation. */
  const [stuck, setStuck] = useState(false);
  const sentinel = useRef(null);
  useEffect(() => {
    const el = sentinel.current;
    if (!el || typeof IntersectionObserver === "undefined") return;
    const io = new IntersectionObserver(
      ([e]) => setStuck(!e.isIntersecting && e.boundingClientRect.top < 0),
      { threshold: 0 }
    );
    io.observe(el);
    return () => io.disconnect();
    /* `loaded` matters: the first commit renders the "Opening the ledger…"
       shell, so the sentinel isn't in the DOM yet and this would attach to
       nothing and never retry. Depending on it re-runs the effect once the
       real masthead mounts. `onCanceled` for the same reason: the Canceled
       page unmounts the sentinel. */
  }, [opened, onCanceled]);
  const [itemSort, setItemSort] = useState("missing");
  /* orphaned mail: cards recorded off an unidentifiable envelope, parked until
     the user ties them to a package by hand */
  const [envelopes, setEnvelopes] = useState([]); // newest first; holds tombstones
  /* the ONE reader for everything the user sees or counts: a discarded envelope
     stays in `envelopes` as a tombstone so the discard can travel */
  const liveEnvelopes = useMemo(
    () => envelopes.filter(isLiveEnvelope),
    [envelopes]
  );
  /* order stamps, keyed by package gk — persisted, see invariant saved-state-shape */
  const [stamps, setStamps] = useState({});
  /* The Recent log (decision recent-checks-can-be-undone): persisted in the ledger as `recent`,
     see invariant saved-state-shape. recentRef is the list a writer reads, so two taps in one
     tick see each other; lastEntryId is the entry this session wrote last, which lets a count
     merge into it (addEntry). Both change only through commitRecent and logAction. */
  const [recent, setRecent] = useState([]);
  const recentRef = useRef([]);
  const lastEntryId = useRef(null);
  const commitRecent = useCallback((list) => {
    recentRef.current = list;
    setRecent(list);
  }, []);
  /* Each logged action calls this once. A missing id is made here. */
  const logAction = useCallback(
    (entry) => {
      const now = entry.at ?? Date.now();
      const { log, lastId } = addEntry(
        recentRef.current,
        { id: newEntryId(), ...entry, at: now },
        lastEntryId.current
      );
      lastEntryId.current = lastId;
      commitRecent(capLog(log, now));
    },
    [commitRecent]
  );
  const [composing, setComposing] = useState(null); // null | "new" | envelopeId
  /* The composer's unsaved draft. A ref, not state: the composer writes it on
     every keystroke, and re-rendering the whole ledger per key drops characters
     under the iOS keyboard. It lives here so a change of view does not destroy
     it (ux-keep-what-was-made). It is never saved: no storage key, no ledger
     field. */
  const composerDraft = useRef(new Map()); // composer target -> its draft
  const resumeTarget = useRef(null); // the composer open when the person left Orphaned
  const [undo, setUndo] = useState(null); // last assignment, reversible
  const [backupBusy, setBackupBusy] = useState(false);
  const [photoUsage, setPhotoUsage] = useState(null);
  const receivedRef = useRef({});
  useEffect(() => {
    receivedRef.current = received;
  });
  /* the newest ledger fields an undo or a logged action reads, set on render like payloadRef */
  const ledgerRef = useRef(null);
  ledgerRef.current = { items, received, receivedAt, checkedInAt, stamps, envelopes };
  /* the one writer for receivedAt: every check or un-check calls it, with each key's count before
     and after. A key whose count rose is a check-in and also takes checkedInAt (isCheckIn). */
  const touchReceived = useCallback((changes, now = Date.now()) => {
    setReceivedAt((prev) => {
      const next = { ...prev };
      for (const { key } of changes) next[key] = now;
      return next;
    });
    const rose = changes.filter((c) => isCheckIn(c.before, c.after));
    if (rose.length)
      setCheckedInAt((prev) => {
        const next = { ...prev };
        for (const { key } of rose) next[key] = now;
        return next;
      });
  }, []);
  const saveTimer = useRef(null);
  const skipFirstSave = useRef(true);
  /* When the ledger was last saved by a hand edit. It rides snapshot(), so the
     merge can pick the later side of an unknown key. A ref, not state: it changes
     only alongside the ledger, and a re-render for it would be churn. After an
     apply (restore, pull, merge) the next save keeps the time the applied ledger
     carries, because an apply is not an edit. null: never saved. */
  const savedAtRef = useRef(null);
  const keepSavedAt = useRef(false);
  /* load persisted state */
  useEffect(() => {
    (async () => {
      try {
        let value = null;
        try {
          value = (await window.storage.get(STORAGE_KEY))?.value || null;
        } catch {
          /* nothing saved yet */
        }
        /* Not JSON at all: refuse, keep the text untouched (fallback 2). */
        let parsed = null;
        let refused = false;
        if (value) {
          try {
            parsed = JSON.parse(value);
          } catch {
            refused = true;
          }
        }
        /* A field of the wrong shape (null counts): keep a copy of the original
           in History, then go on with every entry that can be read. If the copy
           cannot be written, refuse as before (fallback 1).
           native-ledger-is-raw-json */
        /* valid JSON that is not an object (null, 5, a list) is not usable either */
        if (!refused && value && !(parsed && typeof parsed === "object" && !Array.isArray(parsed)))
          refused = true;
        const { data, dropped } = salvageLedger(parsed);
        if (!refused && dropped) {
          try {
            await keep(value);
            setMended(mendNotice(dropped));
            skipFirstSave.current = false; /* the mended ledger replaces the damaged text */
          } catch {
            refused = true;
          }
        }
        if (refused) {
          setDamaged(value);
        } else if (data) {
          setItems(data.items || []);
          setReceived(data.received || {});
          // absent on anything saved before receivedAt shipped
          setReceivedAt(data.receivedAt || {});
          // absent on anything saved before checkedInAt shipped
          setCheckedInAt(data.checkedInAt || {});
          // absent on anything saved before orphaned mail shipped;
          // photos absent on anything saved before photos shipped
          setEnvelopes(
            (data.envelopes || []).map((e) => ({ ...e, photos: e.photos || [] }))
          );
          // absent on anything saved before stamps shipped
          setStamps(sanitizeStamps(data.stamps));
          // absent on anything saved before the Recent log shipped
          commitRecent(capLog(sanitizeRecent(data.recent), Date.now()));
          if (typeof data.savedAt === "number") savedAtRef.current = data.savedAt;
          // device-local, never in snapshot(): when the Worker last agreed
          if (data.workerSyncedAt)
            setWorkerSyncedAt((p) => Math.max(p || 0, data.workerSyncedAt));
          if (data.dateFilter) setDateFilter(data.dateFilter);
          if (data.sortBy) setSortBy(data.sortBy);
          // cardSort: the key this setting shipped under before the rename
          if (data.itemSort || data.cardSort)
            setItemSort(data.itemSort || data.cardSort);
        }
      } catch {
        /* nothing saved yet — fresh start */
      } finally {
        setLoaded(true);
      }
    })();
  }, []);

  /* debounced save */
  useEffect(() => {
    if (!loaded) return;
    if (skipFirstSave.current) {
      skipFirstSave.current = false;
      return;
    }
    setSaving("saving");
    clearTimeout(saveTimer.current);
    saveTimer.current = setTimeout(async () => {
      try {
        const at = keepSavedAt.current && savedAtRef.current != null ? savedAtRef.current : Date.now();
        keepSavedAt.current = false;
        savedAtRef.current = at;
        await window.storage.set(
          STORAGE_KEY,
          JSON.stringify({
            items,
            received,
            receivedAt,
            checkedInAt,
            envelopes,
            stamps,
            ...(recent.length && { recent }),
            dateFilter,
            sortBy,
            itemSort,
            workerSyncedAt,
            savedAt: at,
          })
        );
        setSaving("saved");
      } catch {
        setSaving("error");
      }
    }, 500);
    return () => clearTimeout(saveTimer.current);
  }, [items, received, receivedAt, checkedInAt, envelopes, stamps, recent, dateFilter, sortBy, itemSort, loaded]);

  /* The last Worker agreement is device-local and survives a reload, but a
     successful sync must not flash the save indicator (decision
     remote-sync-is-off-the-save-path). So it has its own silent write, which
     reads the newest ledger fields from a ref. */
  const payloadRef = useRef(null);
  payloadRef.current = { items, received, receivedAt, checkedInAt, envelopes, stamps, ...(recent.length && { recent }), dateFilter, sortBy, itemSort };
  useEffect(() => {
    if (!loaded || !workerSyncedAt) return;
    const t = bgTimeout(() => {
      window.storage
        .set(
          STORAGE_KEY,
          JSON.stringify({ ...payloadRef.current, workerSyncedAt, savedAt: savedAtRef.current ?? undefined })
        )
        .catch((e) => console.warn("workerSyncedAt save failed", e));
    }, 500);
    return () => clearTimeout(t);
  }, [workerSyncedAt, loaded]);

  /* ONE payload builder, shared by the file download and the GitHub push.
     Keeping it single is a documentation requirement as much as a DRY one:
     invariant saved-state-shape says adding a persisted key means touching five sites, and a
     second builder would quietly make it six — with the next person to add a
     key missing one. savedAt rides in here (owner ruling 2026-10-14); the push
     also puts a time in the commit message. */
  /* One list, three readers: the backup packer, the sweep, and photo sync. They
     were three separate flatMaps over the same field, which is three chances
     for them to disagree about what "in use" means. */
  const referencedPhotoIds = useMemo(
    () => [...new Set(liveEnvelopes.flatMap((e) => e.photos || []))],
    [liveEnvelopes]
  );

  /* The same figure takeVersion stores, and deliberately NOT totals.got —
     that one is filtered by the active date range, so a version would appear to
     differ from now every time the range changed. */
  const checkedTotal = useMemo(
    () => Object.values(received).reduce((n, v) => n + v, 0),
    [received]
  );

  /* ---- the one thing sync is allowed to say ----
     Everything else about the remote is silent now: no toggle, no Merge cell in
     the action row, no "the other device is ahead" notice. Sync happens or it
     doesn't, and the only case worth a pixel is the one where it has stopped —
     because a ledger that quietly stopped reaching GitHub is exactly the
     failure the remote exists to prevent, and it is invisible by nature.

     Deliberately NOT gated on there being local data. A device with an empty
     ledger and no key is the fresh phone, and this line is its only way to the
     Pull that recovers it — the "a control that recovers state must not be
     gated on that state existing" rule that widened Backup once and Sync twice
     already. */
  /* The last time this device and the Worker agreed. One definition, read by
     the decision below, by the line's own copy and by the Last sync row. It
     reads the Worker only (owner ruling 2026-10-12, default 5). */
  const syncedAt = workerSyncedAt;

  const syncBroken = useMemo(() => {
    if (!window.sync && !window.remote) return null;
    if (serverDown)
      return serverDown === "unknown" ? "server" : serverDown === "no-access" ? "key-refused" : serverDown;
    if (photoUnreadable) return "photos-unreadable";
    /* null until the key lookup has run: "I could not look" is not "no key" */
    if (workerKeySet === null) return null;
    /* no sync key on this device: the line is the one entrance for pasting it */
    if (workerKeySet === false) return syncOpen ? null : "sync-key";
    /* **The clock is the last time this device AGREED with the Worker**
       (decision ruled-head-stale-clock-agreement). No agreement yet is a call
       in flight, or a failure that serverDown already raised above. */
    if (syncedAt && Date.now() - syncedAt > SYNC_STALE_MS) return "stale";
    return null;
  }, [syncedAt, photoUnreadable, serverDown, workerKeySet, syncOpen]);

  /* One sentence per sync state: the advisory line on a working screen says it
     whole, and the Sync row on the Ledger tab says it without the "tap to". */
  const syncSays = (
    syncBroken === "server"
                    ? "The sync server could not be reached — tap to fix"
                    : syncBroken === "sync-key"
                    ? "This device has no sync key — tap to paste it"
                    : syncBroken === "key-refused"
                    ? "This device’s sync key was refused — tap to fix"
                    : syncBroken === "too-big"
                    ? "The ledger is too big for the sync server — tap to fix"
                    : syncBroken === "bad-shape"
                    ? "The sync server refused this ledger’s shape, so it is not backed up."
                    : syncBroken === "photos-unreadable"
                    ? "This device’s photos could not be read, so no new photos were backed up — tap to fix"
                    : !syncBroken
                    ? syncedAt
                      ? `Backed up ${new Date(syncedAt).toISOString().slice(0, 10)} — tap to close`
                      : "Not synced yet — tap to close"
                    : syncBroken === "stale"
                    ? `Not backed up since ${new Date(syncedAt)
                        .toISOString()
                        .slice(0, 10)} — tap to fix`
                    : "The sync server needs attention — tap to fix"
  );
  /* Sync group particulars: the Cloudflare server's state, from the last
     Worker call, and when that call last succeeded. */
  const serverStatus =
    workerKeySet === false
      ? "No sync key on this device"
      : serverDown === "no-access"
      ? "Sync key refused"
      : serverDown === "bad-shape"
      ? "Ledger shape refused"
      : serverDown === "too-big"
      ? "Ledger too big for the server"
      : serverDown
      ? "Could not be reached"
      : workerKeySet
      ? "Connected"
      : "Not checked";
  const lastSyncText = syncedAt
    ? new Date(syncedAt).toLocaleString([], {
        month: "short",
        day: "numeric",
        hour: "numeric",
        minute: "2-digit",
      })
    : "Not yet";

  const snapshot = useCallback(
    () => ({
      mailday: 1,
      items,
      received,
      receivedAt,
      checkedInAt,
      envelopes,
      stamps,
      ...(recent.length && { recent }),
      dateFilter,
      sortBy,
      itemSort,
      ...(savedAtRef.current != null && { savedAt: savedAtRef.current }),
    }),
    [items, received, receivedAt, checkedInAt, envelopes, stamps, recent, dateFilter, sortBy, itemSort]
  );

  /* Two backups on purpose. The plain one is small and quick and holds the
     irreplaceable part — the ledger and every check-in. Photos are memory
     aids that would multiply the file size, so they're opt-in. */
  const backup = useCallback(
    async (withPhotos) => {
      /* a refused load holds nothing in state: export the saved text as it is */
      const payload = damaged ? null : snapshot();
      if (payload && withPhotos && window.photos) {
        setBackupBusy(true);
        const out = {};
        for (const id of referencedPhotoIds) {
          const b = await window.photos.get(id).catch(() => null);
          if (b) {
            const url = await blobToDataUrl(b);
            if (url) out[id] = url;
          }
        }
        payload.photos = out;
        setBackupBusy(false);
      }
      const blob = new Blob([payload ? JSON.stringify(payload) : damaged], {
        type: "application/json",
      });
      const a = document.createElement("a");
      a.href = URL.createObjectURL(blob);
      const stamp = new Date().toISOString().slice(0, 10);
      a.download = `mailday-backup-${stamp}${withPhotos ? "-photos" : ""}.json`;
      a.click();
      URL.revokeObjectURL(a.href);
    },
    [snapshot, referencedPhotoIds, damaged]
  );

  /* The one restore path, shared by a dropped file and a GitHub pull.
     Funnelled rather than duplicated for two reasons: the validation below is
     the ONLY thing standing between a corrupt payload and a wiped ledger, so
     it should exist once; and the "pending envelopes were replaced" warning
     now covers the pull too, where it matters more, because a pull is one tap
     rather than a deliberate file drop.
     Throws on anything unusable — and throws BEFORE the first setState, so a
     failed restore leaves this device completely untouched. */
  const refreshVersions = useCallback(async () => {
    if (!window.versions) return;
    try {
      setVersionList(await window.versions.list());
      setVersionsDown(null);
    } catch {
      /* NOT `.catch(() => [])`. An empty array renders "No versions saved on
         this device yet", which is indistinguishable from an intact list that
         failed to read once — and there is no retry, so one transient failure
         told the user for the rest of the session that the escape hatch did
         not exist. Leave the list alone and say what actually happened. */
      setVersionsDown("Saved versions can't be read on this device right now.");
    }
  }, []);

  /* The chokepoint for ledger text coming in (a restore, a pull, a merge):
     parse, keep a copy of the original when something is unreadable, mend.
     Throws, with nothing changed, when it is not a ledger or the copy cannot be
     written. */
  const readLedger = async (text) => {
    const { data, dropped } = salvageLedger(parseLedger(text));
    if (dropped) {
      await keep(text);
      refreshVersions();
      setMended(mendNotice(dropped));
    }
    return data;
  };

  /* Save a version of where the ledger stands right now.

     Built from snapshot() and nothing else — the same payload the download and
     the GitHub push send. That is why adding a version tier costs nothing at
     invariant saved-state-shape's five sites: give this its own builder and the next person to
     add a persisted key silently ships a rollback list that drops it. `stamps`
     is the proof — it landed after this and needed no change here.

     Two kinds, and the difference is WHEN, not what. A milestone is taken
     BEFORE a bulk operation, so it holds the world as it was in front of the
     thing that might have ruined it. A recent is taken after an ordinary
     change, so it holds where you got to.

     Fire-and-forget: snapshot() is read synchronously before the first await,
     so a caller can take a milestone and mutate state on the very next line.
     Nothing the user is doing should block on a backup of it. */
  const takeVersion = useCallback(
    (label, kind = "recent") => {
      if (!window.versions || damaged) return;
      if (!shouldSnapshot(kind, lastVersionAt.current)) return;
      lastVersionAt.current = Date.now();
      const payload = snapshot();
      const text = JSON.stringify(payload);
      const checked = Object.values(payload.received || {}).reduce(
        (n, v) => n + v,
        0
      );
      window.versions
        .put({ text, label, kind, lines: payload.items.length, checked })
        .then(() => {
          setVersionsDown(null);
          refreshVersions();
        })
        .catch(() => {
          /* This used to be `.catch(() => {})`, and that silence was the worst
             thing in the feature. With IndexedDB unavailable — private
             browsing, quota exhausted by the photo store, iOS storage pressure
             — every version fails, including the `before reset` milestone. The
             ledger is then destroyed by a Reset the app has told the user is
             recoverable, and History says "No versions saved on this device
             yet", which is affirmatively wrong rather than merely unhelpful.
             A promise this feature cannot keep has to be withdrawn out loud. */
          setVersionsDown(
            "Versions can't be saved on this device right now — a Reset or a restore would not be undoable."
          );
          /* and don't let a failed attempt also swallow the next 30 seconds */
          lastVersionAt.current = null;
        });
    },
    [snapshot, refreshVersions, damaged]
  );

  const applyBackup = useCallback(
    async (text, source /* "file" | "remote" | "merge" | "server" */, notice = null) => {
      const data = await readLedger(text);
      const remote = source === "remote";
      /* a restore ends a refused load and its first save must not be skipped; the
         refused text goes to History first, and if it cannot be copied the restore
         changes nothing (as Reset does) */
      if (damagedRef.current) await keep(damagedRef.current);
      skipFirstSave.current = false;
      setDamaged(null);
      /* AFTER the parse and before the first setState: a payload that isn't a
         ledger throws above this line, so a rejected restore doesn't spend a
         version slot, and a restore about to land always has the world it is
         replacing saved in front of it. This is what makes every restore —
         file, pull, merge and the History list itself — undoable. */
      if (source !== "server")
        takeVersion(
          source === "file" ? "before restore" : "before sync",
          "milestone"
        );
      /* A merge keeps the later change per key, and names every removal in its
         notice, so the two warnings below are not merely unnecessary there —
         they are false. Nothing is replaced wholesale, and saying so would
         teach the user to fear the one safe button in the panel. */
      const replacing = source !== "merge" && source !== "server";
      /* a restore replaces everything, so anything still in flight against the
         old world must not land on the new one */
      syncGen.current++;
      /* A restore (backup file, saved version) drops a photo id this device does not
         hold, and keeps one whose blob is here or inlined in the payload (owner ruling
         2026-10-15). Accepted cost: a device that still holds the blob may delete it once
         this restore wins the merge. A merge and a server apply keep every id, and so does
         a store that will not answer: unreadable is not empty (photo-ids-unreadable-local). */
      const inlined =
        data.photos && typeof data.photos === "object" ? data.photos : null;
      const inlinedIds = Object.keys(inlined || {});
      let present = null; /* null keeps every id */
      if (replacing) {
        let localIds = null; /* no photo global reads as unreadable: keep every id */
        if (window.photos) {
          try {
            localIds = await window.photos.keys();
          } catch {
            localIds = null;
          }
        }
        if (localIds) present = new Set([...localIds, ...inlinedIds]);
      }
      /* a merge or server apply carries the applied ledger's time; its own save keeps it.
         A restore (backup file, saved version) is a fresh save of that ledger: it stamps
         now, so it wins unknown-key conflicts afterwards (owner ruling 2026-10-14) */
      savedAtRef.current = replacing ? Date.now() : typeof data.savedAt === "number" ? data.savedAt : null;
      keepSavedAt.current = true;
      /* a restore stamps the change times of what it moves (a-restore-is-not-local),
         so a later Worker reply cannot undo it */
      const stamped = replacing ? restampRestore(snapshot(), { ...data, stamps: sanitizeStamps(data.stamps) }, Date.now()) : data;
      setItems(data.items);
      setReceived(data.received || {});
      setReceivedAt(stamped.receivedAt || {});
      setCheckedInAt(stamped.checkedInAt || {});
      setEnvelopes(
        (stamped.envelopes || []).map((e) => ({
          ...e,
          photos: (e.photos || []).filter((id) => !present || typeof id !== "string" || present.has(id)),
        }))
      );
      setStamps(sanitizeStamps(stamped.stamps));
      /* No apply clears the log: its rows guard themselves, and a merge by union could not clear
         it anyway. The applied ledger's rows join this device's, and the next count starts a row. */
      commitRecent(mergeRecent(recentRef.current, data.recent, Date.now()));
      lastEntryId.current = null;
      if (inlinedIds.length && window.photos)
        (async () => {
          for (const [id, url] of Object.entries(inlined)) {
            const b = await dataUrlToBlob(url);
            if (b) await window.photos.put(id, b).catch(() => {});
          }
        })();
      composerDraft.current.clear();
      setComposing(null);
      /* a server apply keeps the Undo bar: Undo subtracts its own plan, so it stays right after a
         merge (undo-removes-only-its-delta) */
      if (source !== "server") setUndo(null);
      if (data.dateFilter) setDateFilter(data.dateFilter);
      if (data.sortBy) setSortBy(data.sortBy);
      if (data.itemSort || data.cardSort)
        setItemSort(data.itemSort || data.cardSort);
      setImportMsg(
        /* Three-valued, and `!= null` rather than `||` is the point: an empty
           string has to be able to mean "say nothing", which only the
           unattended merge uses and only when it added nothing. Under `||` it
           falls through to the default sentence, which would be a lie about an
           operation nobody asked for. */
        notice != null
          ? notice
          :
        `Backup restored — ${
          data.items.length
        } lines and your check-ins are back.` +
          (inlinedIds.length
            ? ` ${inlinedIds.length} photo${
                inlinedIds.length === 1 ? "" : "s"
              } too.`
            : "") +
          /* a restore is a full replace, and envelopes are hand-typed —
             losing them silently would be the worst kind of quiet */
          (replacing && liveEnvelopes.length > 0
            ? ` ${liveEnvelopes.length} pending envelope${
                liveEnvelopes.length === 1 ? " was" : "s were"
              } replaced by the ${remote ? "remote copy" : "backup"}'s.`
            : "")
      );
      setShowUpload(false);
    },
    [liveEnvelopes, takeVersion, snapshot]
  );

  const handleFile = useCallback(
    (file) => {
      setUploadErr("");
      if (/\.json$/i.test(file.name)) {
        // restore from a CH Post backup
        const reader = new FileReader();
        reader.onload = () => {
          applyBackup(reader.result, "file").catch((e) =>
            setUploadErr(
              e?.message === "unsaved"
                ? "A copy of that file could not be saved to History, so nothing was changed."
                : "That file isn\u2019t a CH Post backup. Use a backup downloaded from the Backup button, or an OrderWand CSV."
            )
          );
        };
        reader.onerror = () =>
          setUploadErr("Couldn\u2019t read that file. Try again.");
        reader.readAsText(file);
        return;
      }
      if (damagedRef.current) {
        setUploadErr("Your saved ledger is damaged and was not loaded. Restore a saved version first.");
        return;
      }
      Papa.parse(file, {
        header: true,
        skipEmptyLines: true,
        complete: (results) => {
          const parsed = parseItems(results.data || []);
          if (!parsed.length) {
            setUploadErr(
              "No card rows found. This doesn\u2019t look like an OrderWand CSV — expected columns like \u201CProduct Name\u201D and \u201COrder Id\u201D."
            );
            return;
          }
          /* MERGE, invariant imports-merge-never-replace: keep everything already tracked, add what's
             new, and refresh only `tracking` and `name` on a stored line. Shared with the
             two-device merge rather than kept as a second Map-union here — one
             definition of "union line items by key", so the two cannot drift. */
          takeVersion("before import", "milestone");
          const { items: mergedItems, added, refreshed, renamed } = mergeItems(items, parsed, {
            refreshTracking: true,
            refreshName: true,
            now: Date.now(),
          });
          const plural = (n) => `${n} line${n === 1 ? "" : "s"}`;
          const refreshNote =
            (refreshed > 0 ? ` Updated the shipping status on ${plural(refreshed)}.` : "") +
            (renamed > 0 ? ` Renamed ${plural(renamed)} to the new name.` : "");
          const changed = refreshed + renamed > 0;
          setItems(mergedItems);
          setUndo(null); // its plan referenced the pre-merge line-up
          setImportMsg(
            items.length === 0
              ? `Imported ${parsed.length} lines across your orders.`
              : added > 0
              ? changed
                ? `Added ${plural(added)}.${refreshNote} Check-ins untouched.`
                : `Added ${added} new line${added === 1 ? "" : "s"} from the file — existing cards and check-ins untouched.`
              : changed
              ? `No new lines.${refreshNote} Check-ins untouched.`
              : "No new lines — everything in that file was already being tracked."
          );
          setShowUpload(false);
        },
        error: () => setUploadErr("Couldn\u2019t read that file. Try re-exporting from OrderWand."),
      });
    },
    [items, envelopes, takeVersion]
  );

  const setCount = useCallback((key, n) => {
    const now = Date.now();
    const before = Number(ledgerRef.current.received[key]) || 0;
    const after = n > 0 ? n : 0;
    const checkedBefore = ledgerRef.current.checkedInAt?.[key] ?? null;
    touchReceived([{ key, before, after }], now);
    if (before !== after) logAction({ kind: "count", key, before, after, checkedBefore, at: now });
    setReceived((prev) => {
      const next = { ...prev };
      if (n <= 0) delete next[key];
      else next[key] = n;
      return next;
    });
    if (n > 0)
      setSticky((prev) => (prev.has(key) ? prev : new Set(prev).add(key)));
  }, []);

  /* reset sticky rows whenever the view context changes */
  useEffect(() => {
    setSticky(new Set());
  }, [hideDone, query, dateFilter, view, showStamped]);

  /* Showing is the state a session starts from, and on iOS "closing" a
     home-screen app usually just backgrounds it — the page survives, so a
     mount is not what reopening looks like. Coming back after a real absence
     is the same event as a fresh load, so treat it as one. Only Showing
     resets: the query, the range and the reveals are things you were in the
     middle of, and dropping those would read as the app forgetting rather
     than as a fresh start. */
  const hiddenAt = useRef(null);
  useEffect(() => {
    const onVisibility = () => {
      if (document.visibilityState === "hidden") {
        hiddenAt.current = Date.now();
        return;
      }
      const away = hiddenAt.current == null ? 0 : Date.now() - hiddenAt.current;
      hiddenAt.current = null;
      const fresh = away >= RESUME_RESET_MS;
      /* Two consequences of one finding, landing seconds apart — this one
         synchronously, the merge after a network round trip. Two reshapes of
         the same list on one resume is fine precisely BECAUSE it is a resume:
         nothing is under the pointer. */
      if (fresh) setHideDone(true);
    };
    document.addEventListener("visibilitychange", onVisibility);
    return () => document.removeEventListener("visibilitychange", onVisibility);
  }, []);

  /* A reveal is scoped to the search that made it necessary — a new query is a
     new question, and a stale gk would keep one card unfiltered for no visible
     reason. Deliberately NOT keyed on `view`: the Tally jump sets `revealed`
     and `view` in the same handler, so a `view` dep would wipe the reveal on
     the very next commit and land you on a still-filtered card. */
  useEffect(() => {
    setRevealed(new Set());
  }, [query, dateFilter]);

  const toggleReveal = useCallback((gk) => {
    setRevealed((prev) => {
      const next = new Set(prev);
      if (next.has(gk)) next.delete(gk);
      else next.add(gk);
      return next;
    });
  }, []);

  /* Tally → Packages, on the order this copy came from. The reveal is what
     makes the landing reliable rather than lucky: under a search the package
     is filtered down to the matching line, and under "Unreceived" a package
     whose copies are all checked in isn't in the list at all — so the jump
     would arrive at nothing. Revealing bypasses both. */
  const openOrder = useCallback((gk) => {
    setRevealed((prev) => (prev.has(gk) ? prev : new Set(prev).add(gk)));
    /* the stamped filter would otherwise swallow an unstamped target — the
       same "jump lands on nothing" failure group 32 fixed for hideDone */
    setShowStamped(false);
    setView("packages");
    setJumpGk(gk);
  }, []);

  useEffect(() => {
    if (!jumpGk || view !== "packages") return;
    // a frame, so the packages list exists before we scroll to it
    requestAnimationFrame(() => {
      jumpRef.current?.scrollIntoView({ behavior: "smooth", block: "start" });
      setJumpGk(null);
    });
  }, [jumpGk, view]);

  const bulkSet = useCallback((pkgItems, on) => {
    const now = Date.now();
    touchReceived(
      pkgItems.map((it) => ({
        key: it.key,
        before: Number(ledgerRef.current.received[it.key]) || 0,
        after: on ? it.qty : 0,
      })),
      now
    );
    const counts = pkgItems
      .map((it) => ({
        key: it.key,
        before: Number(ledgerRef.current.received[it.key]) || 0,
        after: on ? it.qty : 0,
        checkedBefore: ledgerRef.current.checkedInAt?.[it.key] ?? null,
      }))
      .filter((c) => c.before !== c.after);
    if (counts.length) logAction({ kind: "bulk", gk: gkOf(pkgItems[0]), counts, at: now });
    setReceived((prev) => bulkApply(pkgItems, on, prev));
  }, []);

  /* The one writer for stamps, so `updatedAt` — what the two-device merge
     ranks copies by — is set in exactly one place. `patch` null removes: a
     tombstone rather than a delete, so the removal itself travels. The date
     survives a note-only edit; picking a different kind re-dates it, since
     "refunded on the 4th" is a different fact from "claim filed on the 1st". */
  const setStamp = useCallback((gk, patch) => {
    const now = Date.now();
    const cur = ledgerRef.current.stamps[gk];
    const next = nextStamp(cur, patch, todayLocal(), now);
    if (!next) return; // nothing to remove
    setStamps((prev) => ({ ...prev, [gk]: next }));
    logAction({
      kind: "stamp",
      gk,
      before: hasStamp(cur) ? cur : null,
      after: hasStamp(next) ? next : null,
      updatedAt: now,
      at: now,
    });
  }, []);

  /* Two-tap confirms, invariant no-native-dialogs — no native dialogs. There are three armable
     controls in this component now (Reset, Pull, Push anyway), so arming one
     has to disarm the others: two primed destructive buttons sitting side by
     side is precisely the mis-tap the pattern exists to prevent. */
  const disarm = useCallback(() => {
    setConfirmReset(false);
    setConfirmForce(false);
    setConfirmRestore(null);
  }, []);
  /* `arm` takes a VALUE rather than always setting true, because Restore has
     one button per version on screen at once, so "which one is primed" has to
     be an id. Disarming is still a single call. */
  const arm = useCallback(
    (set, value = true) => {
      disarm();
      set(value);
      clearTimeout(resetTimer.current);
      resetTimer.current = bgTimeout(disarm, 4000);
    },
    [disarm]
  );

  const resetAll = useCallback(async () => {
    if (!confirmReset) {
      arm(setConfirmReset);
      return;
    }
    clearTimeout(resetTimer.current);
    disarm();
    /* a refused load holds nothing in state: keep its raw text first, or do not reset */
    if (damagedRef.current) {
      try {
        await keep(damagedRef.current);
        refreshVersions();
      } catch {
        setVersionsDown("Versions can't be saved on this device right now — a Reset would not be undoable.");
        return;
      }
      setDamaged(null);
    }
    /* The most valuable version this app takes. Reset is the one control that
       destroys everything, and versions deliberately survive it — so a Reset
       tapped twice by accident is recoverable rather than final. */
    takeVersion("before reset", "milestone");
    /* A sync now runs for minutes, not milliseconds, so it can easily still be
       in flight here. Bumping the generation makes every await-resume inside it
       bail: otherwise a mid-flight pull would finish and cheerfully restore the
       ledger that was just cleared. */
    syncGen.current++;
    savedAtRef.current = null;
    keepSavedAt.current = false;
    setItems([]);
    setReceived({});
    setReceivedAt({});
    setCheckedInAt({});
    /* envelopes have to go too — left in state they'd be written straight back
       by the next debounced save and reappear pointing at a ledger that's gone */
    setEnvelopes([]);
    setStamps({});
    /* the log stays (its rows guard themselves), but the merge chain ends: a check made after a
       Reset is its own entry, not a merge into the un-check before it */
    lastEntryId.current = null;
    setShowStamped(false);
    composerDraft.current.clear();
    setComposing(null);
    setUndo(null);
    setSticky(new Set());
    setImportMsg("");
    try {
      await window.storage.delete(STORAGE_KEY);
      await window.photos?.clear();
      /* The GitHub token and the remote sha deliberately survive a Reset. The
         token is a device credential rather than ledger data, and dropping the
         sha would make the very next push 422 for no reason. */
    } catch {
      /* fine */
    }
  }, [confirmReset, arm, disarm, takeVersion]);

  /* Two-tap, because restoring is a full replace — invariant no-native-dialogs. It is also the
     one destructive control in the app that is genuinely undoable, because
     applyBackup takes a "before restore" milestone on the way in: tap the wrong
     row and the row above it is the world you just left. */
  const restoreVersion = useCallback(
    async (id) => {
      if (confirmRestore !== id) {
        arm(setConfirmRestore, id);
        return;
      }
      clearTimeout(resetTimer.current);
      disarm();
      setVersionMsg(null);
      setVersionMsgAt(null);
      const text = await window.versions?.get(id).catch(() => null);
      if (!text) {
        setVersionMsgAt(id);
        setVersionMsg("That version could not be read from this device.");
        return;
      }
      try {
        /* "file" and not a fourth source: this IS a local full replace, and it
           should carry exactly the warnings one does. */
        await applyBackup(text, "file", null);
        setOpenVersion(null);
      } catch (e) {
        setVersionMsgAt(id);
        setVersionMsg(
          e?.message === "unsaved"
            ? "A copy of that file could not be saved to History, so nothing was changed."
            : "That version could not be restored — it looks corrupt."
        );
      }
    },
    [confirmRestore, arm, disarm, applyBackup]
  );

  /* The branch's own history, behind an explicit tap. Every push has always
     been a commit, so this archive already existed — it was only unreachable
     from the phone. Both calls are reads, so nothing here touches the
     content-write budget. Both need the key, like every call here does now.
     Not fetched on open: two round trips for something wanted rarely, and the
     local list already answers "undo what I just did". */
  const loadOlder = useCallback(async () => {
    if (!window.remote || typeof window.remote.listVersions !== "function")
      return;
    setOlderBusy(true);
    setVersionMsg(null);
    setVersionMsgAt(null);
    try {
      setOlderVersions(await window.remote.listVersions());
    } catch (e) {
      setOlderVersions(null);
      setVersionMsgAt("older");
      setVersionMsg(
        REMOTE_SAYS[e?.code || "bad-response"] || REMOTE_SAYS["bad-response"]
      );
    } finally {
      setOlderBusy(false);
    }
  }, []);

  /* Same two taps and the same funnel as a local restore — only the source of
     the bytes differs. It deliberately does NOT touch the stored sha, and that
     is right: rolling the sha BACK would 409 the next push against a remote
     this device is not behind, forcing the user through Merge — which unions line
     items (see merge-rules.mjs), and would therefore silently re-add the very
     lines the rollback removed. The repair path would undo the repair.

     What is NOT true, and used to be claimed here, is that a restore is purely
     local. It rewrites items/received/envelopes, which are three of the
     auto-push debounce's deps — so ninety seconds later the rolled-back ledger
     is published, unattended, and accepted (the stored sha is still current, so
     there is no conflict to raise). Every push is a commit and the other device
     recovers by merging, but "this only affects this device" was wrong and the
     two-tap copy said nothing about it. The same is true of restoreVersion. */
  const restoreOlder = useCallback(
    async (sha) => {
      if (confirmRestore !== sha) {
        arm(setConfirmRestore, sha);
        return;
      }
      clearTimeout(resetTimer.current);
      disarm();
      setVersionMsg(null);
      setVersionMsgAt(null);
      let text = null;
      try {
        text = await window.remote.getVersion(sha);
      } catch (e) {
        setVersionMsgAt(sha);
        setVersionMsg(
          REMOTE_SAYS[e?.code || "bad-response"] || REMOTE_SAYS["bad-response"]
        );
        return;
      }
      try {
        await applyBackup(text, "file", null);
        setOpenVersion(null);
      } catch (e) {
        setVersionMsgAt(sha);
        setVersionMsg(
          e?.message === "unsaved"
            ? "A copy of that file could not be saved to History, so nothing was changed."
            : "That version could not be restored — it looks corrupt."
        );
      }
    },
    [confirmRestore, arm, disarm, applyBackup]
  );

  /* Through a ref, for the reason autoPushRef exists: takeVersion depends on
     snapshot(), so its identity changes whenever ANY persisted field does —
     including dateFilter and sortBy. Listed as a dep it would re-arm the effect
     below on every commit, and re-sorting the screen would save a version. */
  const takeVersionRef = useRef(takeVersion);
  useEffect(() => {
    takeVersionRef.current = takeVersion;
  });

  useEffect(() => {
    if (opened) refreshVersions();
  }, [opened, refreshVersions]);

  /* The rolling half of the list. Deliberately only the fields that are REAL
     data — the same ones the auto-push debounce watches, and for the same
     reason: re-sorting the screen is not a change worth a version.

     Taken AFTER the change, the opposite of a milestone and correct for both. A
     milestone answers "what was it like before that import"; this answers
     "where had I got to". The 30s gate in shouldSnapshot keeps a mail day's
     hundreds of taps from spending the whole ring on one package. */
  useEffect(() => {
    if (!loaded) return;
    /* the load effect's first commit is not a change the user made */
    if (skipFirstVersion.current) {
      skipFirstVersion.current = false;
      return;
    }
    takeVersionRef.current("check-ins");
  }, [items, received, envelopes, stamps, loaded]);

  /* ---- remote backup: manual push / pull ----
     Transport only. localStorage stays the source of truth, nothing here runs
     on a timer, and every failure path leaves both ends exactly as they were. */

  useEffect(() => {
    if (!loaded || !window.remote) return;
    (async () => {
      setRemoteTarget(await window.remote.target().catch(() => null));
      const st = await window.remote.status().catch(() => null);
      setRemoteInfo(st);
      if (typeof window.remote.photoTarget === "function")
        setPhotoTarget(await window.remote.photoTarget().catch(() => null));
    })();
  }, [loaded, syncOpen]);

  /* ---- the photo phase ----
     Shared by push and pull. Photos are immutable and addressed by id, so the
     whole algorithm is a set difference — nothing to merge, no sha, and no
     conflict possible: every remote path is written once by whoever holds it.

     Feature-detected, because the harness (and any cached older bundle) exposes
     a window.remote without these methods, and an undefined call here would be
     swallowed by the caller's catch and surfaced as a generic ledger error. */
  const photoSyncAvailable =
    !!window.sync && typeof window.sync.photoList === "function";
  /* A photo call answers {status, code}. status null is "could not reach the
     Worker"; 401 is a refused key. PHOTO_SAYS speaks for each. */
  const NO_REPLY = { status: null, code: "unknown" };
  const photoReason = (r) =>
    r.status === null ? "offline" : r.code === "no-access" ? "no-access" : "server";

  /* Per sync, so a first-ever backfill can't sit uploading for minutes. The set
     difference makes the next sync resume rather than repeat. */
  const PHOTO_BATCH = 25;
  /* the photo phase starts this long after a ledger POST lands */
  const PHOTO_AFTER_POST_MS = 1000;

  const surveyPhotos = useCallback(
    async (referenced) => {
      if (!photoSyncAvailable || !window.photos || !referenced.length)
        return null;
      /* Same three-valued rule as the remote read beside it: an unreadable
         LOCAL store is not an empty one. Read as empty, every referenced id
         looks missing-from-this-device, so the plan wants to pull all of them
         and treats anything the remote lacks as lost. Bail instead — a sync we
         cannot survey honestly is one we should not run. */
      let local;
      try {
        local = await window.photos.keys();
      } catch {
        return { unreadable: true };
      }
      const r = await window.sync.photoList().catch(() => NO_REPLY);
      let remote;
      if (r.code === "ok" && Array.isArray(r.body?.ids)) remote = { known: true, ids: r.body.ids };
      else remote = { known: false, reason: photoReason(r) };
      return { plan: photoPlan({ referenced, local, remote }), remote };
    },
    [photoSyncAvailable]
  );

  /* Leaving Orphaned has to drop both mid-thought flags, because both stop
     being true the moment the view unmounts — and both silently block every
     a held Worker reply while they are set (mergeBlocked refuses on them,
     correctly, since applyBackup nulls them).

     `composing` is the clear-cut one: EnvelopeComposer holds its entries in
     local state inside the mystery block, so a view switch has already
     destroyed the draft. Keeping the flag set afterwards protects nothing and
     costs all backup for the rest of the session.

     `undo` is deliberately NOT dropped here. It survives a trip to Packages on
     purpose — "assign, hand-edit elsewhere, come back and undo only your own
     delta" is a real workflow and group 14 pins it. A server apply keeps it too. */
  const leaveFor = useCallback(
    (v) => {
      /* Leaving drops the flag, so sync is not held off while the draft waits
         in the ref; coming back reopens the composer on it. */
      if (view === "mystery" && v !== "mystery") {
        resumeTarget.current = composing;
        setComposing(null);
      }
      /* only a composer that was open when the person left comes back; one
         closed with Cancel keeps its draft but stays closed */
      const t = resumeTarget.current;
      if (v === "mystery" && t) {
        resumeTarget.current = null;
        if (
          composerDraft.current.has(t) &&
          (t === "new" || liveEnvelopes.some((e) => e.id === t))
        )
          setComposing(t);
      }
      /* a change of tab shuts the popover, and any tab leaves the Canceled page */
      setFiltersOpen(false);
      setCanceledOpen(false);
      setView(v);
    },
    [view, liveEnvelopes, composing]
  );

  /* `refs` overrides what counts as referenced. The merge needs it: it applies
     a union of both devices' envelopes, and React has not committed that state
     by the time this runs — reading referencedPhotoIds here would survey the
     PRE-merge list and quietly skip every photo the merge just adopted. */
  const pushPhotos = useCallback(
    async (gen, refs) => {
      const survey = await surveyPhotos(refs || referencedPhotoIds);
      if (syncGen.current !== gen) return;
      /* an unknown or unreadable survey reports nothing lost */
      setLostPhotos(new Set());
      setPhotoUnreadable(!!survey?.unreadable);
      if (survey?.unreadable) {
        setPhotoMsg({ tone: "advice", text: PHOTO_SAYS.unreadable });
        return;
      }
      if (!survey) return;
      setPhotoMsg(null);
      const { plan, remote } = survey;
      if (!plan.known) {
        setPhotoMsg({ tone: "advice", text: PHOTO_SAYS[remote.reason] || PHOTO_SAYS.server });
        return;
      }
      setLostPhotos(new Set(plan.lost));
      const batch = plan.toPush.slice(0, PHOTO_BATCH);
      if (!batch.length) return;
      setPhotoSync({ dir: "push", done: 0, total: batch.length });
      let done = 0;
      let tooBig = false;
      for (const id of batch) {
        if (syncGen.current !== gen) return;
        let blob;
        try {
          blob = await window.photos.get(id);
        } catch {
          setPhotoUnreadable(true);
          setPhotoMsg({ tone: "advice", text: PHOTO_SAYS.unreadable });
          return;
        }
        if (!blob) continue; /* swept or reset out from under us */
        const r = await window.sync.photoPut(id, blob).catch(() => NO_REPLY);
        if (r.code === "too-big") {
          /* one photo over the Worker's cap must not block the ones behind it */
          tooBig = true;
          continue;
        }
        if (r.code !== "ok") {
          const say = PHOTO_SAYS[photoReason(r)];
          setPhotoMsg({
            tone: "advice",
            text:
              done > 0
                ? `${done} of ${batch.length} photos synced. ${say}`
                : say,
          });
          /* stop, don't grind: the next sync resumes from the set difference */
          return;
        }
        done++;
        setPhotoSync({ dir: "push", done, total: batch.length });
      }
      if (tooBig) setPhotoMsg({ tone: "advice", text: PHOTO_SAYS.server });
      const left = plan.toPush.length - batch.length;
      if (left > 0)
        setPhotoMsg({
          tone: "advice",
          text: `${done} photos sent · ${left} still to go — they send on the next sync.`,
        });
    },
    [surveyPhotos, referencedPhotoIds]
  );

  /* Downloads the photos the reply names that the Worker holds, before the apply.
     Never throws: a photo problem must not abort the ledger pull, which is the
     part that matters. */
  const pullPhotos = useCallback(
    async (text, gen) => {
      /* A SECOND parse site, deliberately non-authoritative. applyBackup owns
         the "is this even a ledger" question — the check there is the only
         thing between a corrupt payload and a wiped ledger, so it stays in one
         place. Here we only want the photo ids, and anything unexpected simply
         means we learn nothing. Note {"hello":"world"} parses fine, so the
         envelopes field has to be treated as optional. */
      let incoming = [];
      try {
        const data = JSON.parse(text);
        incoming = [
          ...new Set(
            (Array.isArray(data?.envelopes) ? data.envelopes : [])
              .filter(isLiveEnvelope)
              .flatMap((e) => e?.photos || [])
              .filter((id) => typeof id === "string")
          ),
        ];
      } catch {
        return;
      }
      if (!incoming.length) return;

      const survey = await surveyPhotos(incoming);
      if (!survey || syncGen.current !== gen) return;
      if (survey.unreadable) {
        setPhotoUnreadable(true);
        return;
      }
      setPhotoUnreadable(false);
      setPhotoMsg((m) => (m?.text === PHOTO_SAYS.unreadable ? null : m));
      const { plan, remote } = survey;

      if (!plan.known) {
        /* We could not see the store, so we know nothing, and "I can't see it"
           must never be reported as "it's gone". The ids stay (a server apply
           strips none); a blank tile until the next sync is the cost. */
        setPhotoMsg({
          tone: "advice",
          text: PHOTO_SAYS[remote.reason] || PHOTO_SAYS.server,
        });
        return;
      }

      const batch = plan.toPull.slice(0, PHOTO_BATCH);
      if (batch.length) setPhotoSync({ dir: "pull", done: 0, total: batch.length });
      let done = 0;
      const got = [];
      for (const id of batch) {
        if (syncGen.current !== gen) return;
        try {
          const r = await window.sync.photoGet(id);
          if (r.code !== "ok" || !r.body?.blob) throw new Error("photo-read");
          await window.photos.put(id, r.body.blob);
          got.push(id);
          done++;
          setPhotoSync({ dir: "pull", done, total: batch.length });
        } catch {
          /* keep going: one bad fetch shouldn't cost the other eleven */
        }
      }
      if (got.length) setPhotoEpoch((n) => n + 1);

      /* plan.lost is not reported: the Worker lacking a blob does not say that no
         device holds it, since the one that took the photo may still be uploading */
      const left = plan.toPull.length - batch.length;
      if (left > 0) setPhotoMsg({ tone: "advice", text: `${left} more will arrive on the next sync.` });
    },
    [surveyPhotos]
  );

  /* ---- merge: the Worker's reply, applied ----

     The later change wins per key, see merge-rules.mjs, and the notice names
     any removal, so it needs no two-tap confirm and is safe to re-run. `reply`
     is the ledger the Worker answered with. The photos it names are read from the
     Worker first. There is no pull and no sha: the Worker is the only sync path
     (sync-revamp-cloudflare). */
  const doMerge = useCallback(
    async (reply, firstOfKey = false) => {
      if (damagedRef.current) return { ok: false, code: "server" };
      disarm();
      setPhotoMsg(null);
      const gen = ++syncGen.current;
      syncingRef.current = true;
      setSyncBusy(true);
      /* the last press before the photo reads: a tap after it holds the reply again */
      const touched = press.current.seq;
      try {
        const replyText = JSON.stringify(reply);
        const incoming = await readLedger(replyText);
        /* savedAt is a save time, not ledger content: two ledgers equal but for it are equal */
        const noTime = ({ savedAt, ...rest }) => rest;
        const { merged, stats } = mergeLedger(snapshot(), incoming);
        /* nothing to merge: no photo read, no apply, no milestone. Canonical
           compare, so a note, a photo id or a receivedAt that differs alone still
           counts. */
        if (canon(noTime(merged)) === canon(noTime(snapshot()))) {
          return { ok: true };
        }
        /* photos BEFORE applying: a merge keeps every id, so the order does not
           decide which ids survive (photo-ids-restore-keep-if-known). It serves the
           photo: a merged envelope whose blob is already here shows it when the
           ledger lands, not a blank tile. A download that fails keeps its id, so a
           later try can fetch the blob. */
        await pullPhotos(replyText, gen);
        if (syncGen.current !== gen) return { ok: false, code: "server" };
        /* a tap during the downloads: applying now would shift the list under the
           pointer (no-layout-shift-under-pointer), and the merge above no longer
           matches the device. Hold the reply for the press gate; the blobs are here
           by then, so the next try is quick. */
        if (press.current.seq !== touched || (!firstOfKey && pressNow())) {
          growServer(reply);
          tryApplyRef.current();
          return { ok: false, code: "held" };
        }
        const before = syncGen.current;
        /* A merge that added and removed nothing has nothing to report, and
           reporting it anyway is worse than silence. When it DID add or remove
           something the summary stays: the list just changed shape, and that
           sentence is the only thing explaining why. */
        const changed =
          stats.itemsAdded +
            stats.checkInsAdded +
            stats.envelopesAdded +
            stats.checkInsRemoved +
            stats.envelopesRemoved +
            (stats.stampsRemoved || 0) +
            (stats.stampsAdded || 0) >
          0;
        /* a milestone only in front of a removal, and before the apply */
        if (stats.checkInsRemoved + stats.envelopesRemoved + (stats.stampsRemoved || 0) > 0)
          takeVersion("before sync", "milestone");
        /* an import notice still open keeps its sentence: this apply must not
           erase what the owner has not read */
        const cur = importRef.current;
        const prev = serverNotice.current;
        const kept = cur === prev ? "" : prev && cur.endsWith(` ${prev}`) ? cur.slice(0, -prev.length - 1) : cur;
        const merge = changed ? mergeSummary(stats) : "";
        const notice = kept && merge ? `${kept} ${merge}` : kept || merge;
        /* only this apply's own sentence is remembered, so the next apply can cut it off and keep
           the import sentence in front of it until Dismiss */
        serverNotice.current = merge;
        /* keeps the row in view still across the apply (anchorRef) */
        anchorRef.current = pickAnchor(mouse.current);
        await applyBackup(JSON.stringify(merged), "server", notice);
        /* applyBackup bumps syncGen, and exactly one bump is ours. Any other
           number means something really did move on. */
        if (syncGen.current !== before + 1) return { ok: false, code: "server" };
        return { ok: true };
      } catch (e) {
        /* parseLedger throws bare on a payload that isn't a ledger. Either way
           the merge landed nothing, because applyBackup throws before its first
           setState. */
        anchorRef.current = null;
        return { ok: false, code: e?.code || "bad-response" };
      } finally {
        syncingRef.current = false;
        setSyncBusy(false);
        setPhotoSync(null);
      }
    },
    [disarm, applyBackup, pullPhotos, snapshot, takeVersion]
  );

  /* Whether a held reply may apply now: not while a half-built envelope or an armed
     destructive button is open. The apply calls setComposing(null), so a reply landing
     mid-composer would DISCARD hand-typed entries that are in no CSV and on no remote.
     An open Undo bar does not hold a reply (owner ruling 2026-10-21): the apply keeps it. */
  const mergeBlocked = !!(
    composing ||
    confirmReset ||
    confirmForce ||
    confirmRestore
  );

  /* ---- Worker sync (stage 4b) ----
     With a key, a POST of snapshot() goes out SYNC_POST_MS after a change and on
     foreground, pageshow and online. The reply is held only while a press is in
     progress (and PRESS_TAIL_MS after it) or an armed guard is open, then applied.
     A press is the one moment the list must not move; hover and scroll are not
     (no-layout-shift-under-pointer). What is under the pointer stays put across
     the apply because the page corrects its scroll (anchorRef). */
  const press = useRef({ down: null, last: 0, seq: 0 });
  const pressNow = () => pressHeld(press.current.down, press.current.last, Date.now());
  const mouse = useRef(null);
  const anchorRef = useRef(null);
  const importRef = useRef("");
  importRef.current = importMsg;
  const pendingReply = useRef(null);
  const applyTimer = useRef(null);
  const postTimer = useRef(null);
  const skipFirstPost = useRef(true);
  const tryApplyRef = useRef(null);
  tryApplyRef.current = () => {
    clearTimeout(applyTimer.current);
    if (!pendingReply.current || damagedRef.current) return;
    /* a pasted key is a tap the user just made: its first reply applies at once */
    const pressed = !applyNow.current && pressNow();
    if (pressed || mergeBlocked || syncingRef.current) {
      /* re-check soon: a press ends in a tail that is short, an armed guard each second */
      applyTimer.current = bgTimeout(() => tryApplyRef.current(), pressed ? 250 : 1000);
      return;
    }
    const reply = pendingReply.current;
    pendingReply.current = null;
    const firstOfKey = applyNow.current;
    applyNow.current = false;
    doMerge(reply, firstOfKey);
  };
  const serverNotice = useRef("");
  const applyNow = useRef(false);
  const lastServer = useRef(null); // the newest ledger the Worker answered with
  const lastRev = useRef(0); // the newest rev whose reply landed
  const inflightRev = useRef(0);
  const cycleRef = useRef(null); // the Worker call in flight, for the peek to wait on
  const failN = useRef(0);
  const nextTry = useRef(0);
  const retryTimer = useRef(null);
  const coldPostTimer = useRef(null);
  const coldGone = useRef(false);
  const postsInFlight = useRef(0);
  const heldRev = useRef(0); // the highest rev heard while a POST was in flight
  const refusedRef = useRef(false); // a 401: no more calls until the page reloads
  const closeRef = useRef(null);
  const tooBigRef = useRef(false);
  /* a Worker call that never answers counts as unreachable */
  const withTimeout = (p) => {
    let t;
    return Promise.race([
      p,
      new Promise((res) => {
        t = setTimeout(() => res({ status: null, body: null, code: "unknown" }), SYNC_TIMEOUT_MS);
      }),
    ]).finally(() => clearTimeout(t));
  };
  /* does the server lack anything this device holds? Merging the snapshot into
     the server ledger changes it only then. View prefs are not data. */
  const dataOf = (l) => ({
    items: l.items || [],
    received: l.received || {},
    receivedAt: l.receivedAt || {},
    checkedInAt: l.checkedInAt || {},
    envelopes: l.envelopes || [],
    stamps: l.stamps || {},
  });
  /* user-made data: check-ins, envelopes, stamps. Lines alone come back from a CSV. */
  const holdsUserDataRef = useRef(null);
  holdsUserDataRef.current = () => {
    const d = dataOf(snapshot());
    return Object.keys(d.received).length > 0 || d.envelopes.length > 0 || Object.keys(d.stamps).length > 0;
  };
  const lacksRef = useRef(null);
  lacksRef.current = (srv) =>
    canon(dataOf(mergeLedger(srv, snapshot()).merged)) !== canon(dataOf(srv));
  /* one home for a held reply, from a POST or from a rev-gated GET. A reply
     with a rev below the newest landed one is stale and is dropped. */
  /* The ONLY writer of lastServer and pendingReply. The server copy only grows:
     each is the merge of what it held and what arrived, never the arrival alone,
     so a late older reply cannot shrink a bigger merge that is still held. */
  const growServer = (ledger) => {
    lastServer.current = lastServer.current
      ? mergeLedger(lastServer.current, ledger).merged
      : ledger;
    pendingReply.current = pendingReply.current
      ? mergeLedger(pendingReply.current, ledger).merged
      : lastServer.current;
  };
  const holdReply = (r) => {
    const rev = r.body?.rev;
    if (typeof rev === "number") {
      if (rev < lastRev.current) return;
      lastRev.current = rev;
    }
    if (!r.body?.ledger) return;
    growServer(r.body.ledger);
    tryApplyRef.current();
  };
  /* One verdict for every Worker reply. empty (404) is a healthy server with
     nothing stored yet. Anything else but ok is a failure: the
     advisory state set, and the retry follows backoffMs, not every save. */
  const settleReply = async (r, fromPost = false) => {
    /* Lane B1: a reply with unreadable entries is kept in History as it came, then
       mended before it is held. No copy, no reply: it counts as a failed call, and local work and sends go on. */
    if (r.code === "ok" && r.body?.ledger) {
      const { data, dropped } = salvageLedger(r.body.ledger);
      if (dropped) {
        try {
          await keep(JSON.stringify(r.body.ledger));
          refreshVersions();
          setMended(mendNotice(dropped));
          r = { ...r, body: { ...r.body, ledger: data } };
        } catch {
          /* the copy failed: the reply is not applied. Sends go on; the Worker keeps its own copy. */
          r = { ...r, code: "unknown" };
        }
      }
    }
    if (r.code === "ok" || r.code === "empty") {
      /* only a successful POST clears a too-big state; a GET still holds its reply */
      if (tooBigRef.current && !(fromPost && r.code === "ok")) {
        if (r.code === "ok") holdReply(r);
        return r;
      }
      tooBigRef.current = false;
      failN.current = 0;
      nextTry.current = 0;
      clearTimeout(retryTimer.current);
      setServerDown(false);
      setWorkerSyncedAt((p) => Math.max(p || 0, Date.now())); // never moves back
      if (r.code === "ok") holdReply(r);
      return r;
    }
    tooBigRef.current = r.code === "too-big";
    setServerDown(["too-big", "no-access", "bad-shape"].includes(r.code) ? r.code : "unknown");
    if (r.code === "bad-shape") {
      /* a refused shape stays refused: no backoff retry. The next change POSTs again. */
      clearTimeout(retryTimer.current);
      return r;
    }
    if (r.code === "no-access") {
      /* a refused key stays refused: stop POSTs, retries and the socket */
      refusedRef.current = true;
      clearTimeout(retryTimer.current);
      if (closeRef.current) closeRef.current();
      closeRef.current = null;
      return r;
    }
    const wait = backoffMs(failN.current++);
    nextTry.current = Date.now() + wait;
    clearTimeout(retryTimer.current);
    retryTimer.current = bgTimeout(() => postRef.current(), wait);
    return r;
  };
  const postRef = useRef(null);
  const photosBusy = useRef(false); // one photo push at a time
  const photosAgain = useRef(false); // a POST landed during a push: one more pass
  const photoTimer = useRef(null);
  const pushPhotosRef = useRef(null);
  pushPhotosRef.current = pushPhotos;
  const sendPost = (ledger) => window.sync.post(ledger);
  postRef.current = () => {
    const p = (async () => {
      if (!window.sync || !(await window.sync.hasKey())) return;
      /* 50 ms of slack: a timer that fires a hair early still retries */
      if (damagedRef.current || refusedRef.current || Date.now() < nextTry.current - 50) return;
      postsInFlight.current++;
      let r;
      try {
        r = await withTimeout(sendPost(snapshot()));
      } finally {
        postsInFlight.current--;
      }
      await settleReply(r, true);
      /* a rev heard while the POST was out is this device's own write if the
         reply carries it; only a higher one is another device's */
      if (postsInFlight.current === 0) {
        const held = heldRev.current;
        heldRev.current = 0;
        if (held > lastRev.current) revRef.current(held);
      }
      /* the ledger is on the Worker: now the photos it names. POSTs close together
         share one phase, and the Worker takes each name once, so a repeat sends
         nothing. */
      if (r.code === "ok" && !photoTimer.current)
        photoTimer.current = bgTimeout(async () => {
          photoTimer.current = null;
          if (photosBusy.current) {
            photosAgain.current = true;
            return;
          }
          photosBusy.current = true;
          try {
            /* a POST made during a push may name photos that push never surveyed */
            do {
              photosAgain.current = false;
              await pushPhotosRef.current(syncGen.current);
            } while (photosAgain.current);
          } finally {
            photosBusy.current = false;
            setPhotoSync(null);
          }
        }, PHOTO_AFTER_POST_MS);
    })();
    cycleRef.current = p;
    return p;
  };
  /* a cold open with a key reads the server at once; the reply is held like any */
  const coldRef = useRef(null);
  coldRef.current = () => {
    cycleRef.current = (async () => {
      try {
        await coldCycle();
      } finally {
        /* every cold path ends here: no reply is held for the apply, so the
           apply-at-once exception of a saved key ends with it */
        if (!pendingReply.current) applyNow.current = false;
      }
    })();
  };
  const coldCycle = async () => {
    {
      if (!window.sync || !(await window.sync.hasKey()) || damagedRef.current) return;
      const r = await settleReply(await withTimeout(window.sync.get()));
      /* a cold open where this device holds something the server lacks (on an
         empty store, any check-ins, envelopes or stamps) sends it within a beat of the first reply */
      const send =
        r.code === "ok"
          ? r.body?.ledger && lacksRef.current(r.body.ledger)
          : r.code === "empty" && holdsUserDataRef.current();
      if (send && !coldGone.current) {
        /* an overlapping cycle re-arms: drop the earlier handle, or the unmount clears only the last */
        clearTimeout(coldPostTimer.current);
        coldPostTimer.current = bgTimeout(() => postRef.current(), SYNC_COLD_POST_MS);
      }
    }
  };
  /* Paste a Worker key. The field is validated by the same rule as a #k= link,
     stored through window.sync.setKey, cleared, then the cold-open path runs:
     a GET, and a POST when this device holds something the server lacks. */
  const saveSyncKey = async () => {
    const v = (syncKeyInput.current?.value || "").trim();
    /* the field is cleared on every path, the refusals included */
    if (syncKeyInput.current) syncKeyInput.current.value = "";
    if (!KEY_RE.test(v)) {
      setSyncKeyMsg("That is not a valid sync key. Paste it again.");
      return;
    }
    try {
      await window.sync.setKey(v);
    } catch (e) {
      setSyncKeyMsg(
        e?.code === "storage"
          ? "This device could not save the sync key. Try again."
          : "That is not a valid sync key. Paste it again."
      );
      return;
    }
    setSyncKeyMsg("Sync key saved.");
    setWorkerKeySet(true);
    /* a new key lifts a 401 stop and every backoff, and opens the socket if none is open */
    refusedRef.current = false;
    failN.current = 0;
    nextTry.current = 0;
    tooBigRef.current = false;
    setServerDown(false);
    /* the old socket carries the old key: close it, then connect with the new one */
    if (closeRef.current) closeRef.current();
    closeRef.current = window.sync.connect((rev) => revRef.current(rev));
    applyNow.current = true;
    coldRef.current();
  };
  /* the save message is stale once the panel closes or the Worker refuses the key */
  useEffect(() => {
    if (!syncOpen || serverDown === "no-access") setSyncKeyMsg("");
  }, [syncOpen, serverDown]);
  useEffect(() => {
    if (window.sync) window.sync.hasKey().then(setWorkerKeySet, () => setWorkerKeySet(null));
  }, []);
  /* a rev above the last one seen (or already being fetched) is one GET */
  const revRef = useRef(null);
  revRef.current = async (rev) => {
    if (postsInFlight.current > 0) {
      heldRev.current = Math.max(heldRev.current, rev);
      return;
    }
    if (refusedRef.current || damagedRef.current) return;
    if (rev <= Math.max(lastRev.current, inflightRev.current)) return;
    inflightRev.current = rev;
    const r = await withTimeout(window.sync.get());
    if (r.code !== "ok") inflightRev.current = lastRev.current;
    await settleReply(r);
  };
  /* a guard clearing is a reason to look again now, not at the next poll */
  useEffect(() => {
    tryApplyRef.current();
  }, [mergeBlocked]);
  useEffect(() => {
    let dead = false;
    (async () => {
      if (!window.sync || !(await window.sync.hasKey()) || dead || refusedRef.current) return;
      closeRef.current = window.sync.connect((rev) => revRef.current(rev));
    })();
    return () => {
      dead = true;
      if (closeRef.current) closeRef.current();
      closeRef.current = null;
    };
  }, []);
  useEffect(() => {
    const p = press.current;
    const on = {
      pointerdown: () => {
        p.down = p.last = Date.now();
        p.seq++;
      },
      pointerup: () => {
        p.down = null;
        p.last = Date.now();
      },
      /* a touch drag ends in pointercancel, not pointerup */
      pointercancel: () => {
        p.down = null;
        p.last = Date.now();
      },
      /* Enter and Space press a focused button */
      keydown: () => {
        p.last = Date.now();
        p.seq++;
      },
      keyup: () => {
        p.last = Date.now();
      },
      /* where a mouse rests, for the anchor only: moving it never holds a reply */
      pointermove: (e) => {
        mouse.current = e.pointerType === "mouse" ? { x: e.clientX, y: e.clientY } : null;
      },
    };
    for (const [e, f] of Object.entries(on)) window.addEventListener(e, f, { passive: true, capture: true });
    return () => {
      for (const [e, f] of Object.entries(on)) window.removeEventListener(e, f, { capture: true });
    };
  }, []);
  /* After a reply lands, scroll so the row the owner was on sits where it did
     (what a mouse rests on, else the first in view). Measured after layout, so the
     notice and the new rows above are already in. Whether WebKit anchors on its own is unmeasured. */
  useLayoutEffect(() => {
    const chain = anchorRef.current;
    if (!chain) return;
    anchorRef.current = null;
    const rows = [...document.querySelectorAll("[data-anchor]")];
    for (const { key, top } of chain) {
      const el = rows.find((r) => r.dataset.anchor === key);
      if (!el) continue;
      const d = el.getBoundingClientRect().top - top;
      if (d) window.scrollBy(0, d);
      return;
    }
  }, [items, received, envelopes, stamps, importMsg]);
  useEffect(() => {
    if (!loaded) return;
    /* a resume, a pageshow or coming online is a reason to try now: the
       backoff paces the retry timer, not the person returning to the app */
    const go = () => {
      nextTry.current = 0;
      postRef.current();
    };
    coldGone.current = false;
    coldRef.current();
    const vis = () => document.visibilityState === "visible" && go();
    document.addEventListener("visibilitychange", vis);
    window.addEventListener("pageshow", go);
    window.addEventListener("online", go);
    return () => {
      document.removeEventListener("visibilitychange", vis);
      window.removeEventListener("pageshow", go);
      window.removeEventListener("online", go);
      clearTimeout(applyTimer.current);
      clearTimeout(retryTimer.current);
      coldGone.current = true;
      clearTimeout(coldPostTimer.current);
    };
  }, [loaded]);
  useEffect(() => {
    if (!loaded) return;
    if (skipFirstPost.current) {
      skipFirstPost.current = false;
      return;
    }
    /* armed once per burst: a change while it waits does not move it, so a run of
       taps POSTs every SYNC_POST_MS and the POST carries the latest snapshot */
    if (postTimer.current) return;
    postTimer.current = bgTimeout(() => {
      postTimer.current = null;
      /* a save that left the snapshot equal to the server's ledger needs no POST */
      if (lastServer.current && !lacksRef.current(lastServer.current)) return;
      postRef.current();
    }, SYNC_POST_MS);
  }, [items, received, receivedAt, checkedInAt, envelopes, stamps, loaded]);

  /* unmount stops every pending background timer, so none fires into a dead app */
  useEffect(
    () => () => {
      for (const r of [resetTimer, saveTimer, applyTimer, postTimer, retryTimer, photoTimer])
        clearTimeout(r.current);
    },
    []
  );

  const clearKey = useCallback(async () => {
    if (!window.remote) return;
    await window.remote.clearKey().catch(() => {});
    setKeyOpen(true);
    setRemoteInfo(await window.remote.status().catch(() => null));
  }, []);

  /* date range */
  const range = useMemo(() => dateRange(dateFilter, Date.now()), [dateFilter]);

  /* ---- orphaned mail ---- */

  const saveEnvelope = useCallback((draft) => {
    const now = Date.now();
    const old = draft.id ? ledgerRef.current.envelopes.find((e) => e.id === draft.id) : null;
    /* an edit of a missing envelope changes nothing and logs nothing, as the map below did */
    const made = draft.id
      ? old && {
          ...old,
          entries: draft.entries,
          note: draft.note,
          photos: draft.photos || [],
          /* what lets the two-device merge tell an edit from a stale
             copy of the same envelope. Optional and defaulted (absent
             reads as 0), so envelopes written before this shipped keep
             loading untouched — invariant saved-state-shape. */
          updatedAt: now,
        }
      : {
          id: newEnvelopeId(),
          createdAt: now,
          updatedAt: now,
          note: draft.note,
          entries: draft.entries,
          photos: draft.photos || [],
        };
    if (made) {
      setEnvelopes((prev) =>
        draft.id ? prev.map((e) => (e.id === draft.id ? made : e)) : [made, ...prev]
      );
      logAction({ kind: "envelope", op: old ? "edit" : "record", before: old || null, after: made, updatedAt: now, at: now });
    }
    composerDraft.current.delete(draft.id ?? "new");
    setComposing(null);
  }, []);

  /* Photos live outside the ledger, so nothing deletes them implicitly —
     discarding an envelope, assigning it away, restoring a backup and
     cancelling a half-built envelope all leave blobs behind. One sweep covers
     every case. Held off while an undo is live, since that can bring an
     envelope (and its photo ids) back. A draft in composerDraft (an open
     composer, or a closed one that kept its draft) holds its own photos: the
     timer reads them when it fires and adds them to the keep set, so the
     draft's photos survive while every other unused blob is still swept. */
  useEffect(() => {
    if (!loaded || undo || composing || syncBusy || !window.photos) return;
    const t = bgTimeout(() => {
      /* checked again HERE, not just in the guard above: a pull writes blobs
         while `envelopes` still holds the old list, so nothing re-runs this
         effect and a timer armed two seconds earlier would delete the very
         photos we just downloaded. The ref is set synchronously; the state
         behind syncBusy is not. */
      if (syncingRef.current) return;
      const keep = new Set(referencedPhotoIds);
      for (const d of composerDraft.current.values())
        for (const id of d.photos || []) keep.add(id);
      window.photos.sweep(keep).catch(() => {});
    }, 2000);
    return () => clearTimeout(t);
  }, [referencedPhotoIds, undo, composing, syncBusy, loaded]);

  const discardEnvelope = useCallback((id) => {
    const now = Date.now();
    const old = ledgerRef.current.envelopes.find((e) => e.id === id && isLiveEnvelope(e));
    setEnvelopes((prev) => prev.map((e) => (e.id === id ? tombstoneOf(e, now) : e)));
    if (old)
      logAction({ kind: "envelope", op: "discard", before: old, after: tombstoneOf(old, now), updatedAt: now, at: now });
    setUndo((u) => (u && u.envelope.id === id ? null : u));
  }, []);

  /* Applies exactly the cards the user recorded — never the rest of the
     package. Counts only ever grow here, so a key is never written as 0. */
  const assignEnvelope = useCallback(
    (env, cand) => {
      const index = liveEnvelopes.findIndex((e) => e.id === env.id);
      const qtyOf = {};
      for (const it of cand.pkg.items) qtyOf[it.key] = it.qty;

      const now = Date.now();
      touchReceived(
        cand.plan.map((p) => {
          const before = Number(ledgerRef.current.received[p.itemKey]) || 0;
          return { key: p.itemKey, before, after: before + p.take };
        }),
        now
      );
      setReceived((prev) => {
        const next = { ...prev };
        for (const { itemKey, take } of cand.plan) {
          const cur = Math.min(qtyOf[itemKey] ?? Infinity, next[itemKey] || 0);
          next[itemKey] = cur + take;
        }
        return next;
      });

      const leftovers = env.entries
        .map((e) => ({
          ...e,
          qty: e.qty - (cand.perEntry[normName(e.name)] || 0),
        }))
        .filter((e) => e.qty > 0);
      /* keep id/createdAt/note so it holds its place in the pile.
         updatedAt moves, though: assignment SHRINKS an envelope, and
         without a fresh stamp the other device's larger stale copy would
         win the merge and resurrect the entries just checked in. */
      const shrunk = leftovers.length ? { ...env, entries: leftovers, updatedAt: now } : tombstoneOf(env, now);
      setEnvelopes((prev) =>
        prev.map((e) =>
          e.id === env.id ? (leftovers.length ? { ...e, entries: leftovers, updatedAt: now } : tombstoneOf(e, now)) : e
        )
      );
      const entryId = newEntryId();
      logAction({
        id: entryId,
        kind: "assign",
        plan: cand.plan.map(({ itemKey, take }) => ({
          itemKey,
          take,
          checkedBefore: ledgerRef.current.checkedInAt?.[itemKey] ?? null,
        })),
        before: env,
        after: shrunk,
        updatedAt: now,
        at: now,
      });

      const t = Date.parse(cand.pkg.date);
      const outOfRange =
        !!range &&
        !Number.isNaN(t) &&
        ((range.from != null && t < range.from) ||
          (range.to != null && t > range.to));
      setUndo({
        entryId,
        envelope: env,
        index: index < 0 ? 0 : index,
        plan: cand.plan,
        pkgLabel: cand.pkg.seller,
        matchedQty: cand.matchedQty,
        leftoverQty: leftovers.reduce((s, e) => s + e.qty, 0),
        outOfRange,
      });
    },
    [liveEnvelopes, range, touchReceived]
  );

  /* The one undo, for a row of the Recent panel and for the Undo notice. It writes a new, later
     change and logs an undo entry; it never restores a snapshot (undo-removes-only-its-delta).
     Counts subtract the row's own delta, so a hand edit made after it survives. Returns whether
     it ran: a row that is not live (undone, changed since, nothing to undo) does nothing. */
  const undoRecent = useCallback(
    async (entry) => {
      if (!entry || rowState(entry, recentRef.current, ledgerRef.current) !== "live") return false;
      /* a restored envelope keeps a photo id only while this device still holds the blob
         (photo-ids-restore-keep-if-known); an unreadable store keeps every id */
      let held = null;
      const restores = entry.kind === "assign" || (entry.kind === "envelope" && entry.op !== "record");
      if (restores && entry.before?.photos?.length && window.photos) {
        try {
          held = new Set(await window.photos.keys());
        } catch {
          held = null;
        }
      }
      /* read again: the ledger can move during the await */
      if (rowState(entry, recentRef.current, ledgerRef.current) !== "live") return false;
      const res = undoEntry(entry, ledgerRef.current, Date.now(), {
        log: recentRef.current,
        ...(held ? { hasPhoto: (id) => held.has(id) } : {}),
      });
      if (res.refused) return false;
      if (entry.kind !== "stamp" && entry.kind !== "envelope") {
        setReceived(res.ledger.received);
        setReceivedAt(res.ledger.receivedAt);
        setCheckedInAt(res.ledger.checkedInAt);
      }
      if (entry.kind === "stamp") setStamps(res.ledger.stamps);
      if (entry.kind === "envelope" || entry.kind === "assign")
        setEnvelopes(res.ledger.envelopes.map((e) => ({ ...e, photos: e.photos || [] })));
      logAction(res.undo);
      return true;
    },
    [logAction]
  );

  /* The notice goes only when its undo ran. A refusal (the row changed since) leaves it up and
     writes nothing. */
  const undoAssign = useCallback(async () => {
    if (!undo) return;
    const entry = recentRef.current.find((e) => e.id === undo.entryId);
    if (entry && (await undoRecent(entry))) setUndo(null);
  }, [undo, undoRecent]);

  /* The Recent cell on the Ledger tab. It re-reads whether anything can be undone only when the
     tab is entered: while the tab is on screen it neither shows nor hides, so no row moves under
     the pointer that just pressed it (no-layout-shift-under-pointer). The panel closes on entry. */
  const [recentShown, setRecentShown] = useState(false);
  const [recentOpen, setRecentOpen] = useState(false);
  /* the rows the open panel lists, frozen when it opened: an action made meanwhile shows on the
     next open, and an undo changes only its own row's right edge */
  const [recentFrozen, setRecentFrozen] = useState([]);
  /* what the cell's value read when the panel opened: it stays while the panel is open, as the
     rows do, and re-reads on close */
  const [recentOpenLive, setRecentOpenLive] = useState(false);
  const onLedgerTab = view === "ledger";
  useLayoutEffect(() => {
    if (!onLedgerTab || !loaded) return;
    setRecentShown(isLive(recentRef.current, ledgerRef.current));
    setRecentOpen(false);
  }, [onLedgerTab, loaded]);
  const recentLive = useMemo(
    () =>
      recentShown &&
      isLive(recent, { items, received, receivedAt, stamps, envelopes }),
    [recentShown, recent, items, received, receivedAt, stamps, envelopes]
  );
  const toggleRecent = () => {
    if (!recentOpen) {
      setSyncOpen(false);
      setHistoryOpen(false);
      setRecentFrozen(
        recentRef.current.filter((e) => e.kind !== "undo" && rowListed(e, ledgerRef.current))
      );
      setRecentOpenLive(isLive(recentRef.current, ledgerRef.current));
    }
    setRecentOpen((o) => !o);
  };

  /* items ─► activeItems (not canceled) ─► rangedActive (in range) ─► rangedItems (not refunded) ─► packages
                          └─► liveItems (not refunded)                    └─► stampedPackages
     Two exclusions, one chokepoint each. Canceled is the CSV's word; refunded
     is the user's stamp, and it leaves the counts the same way — the money is
     back, so nothing is outstanding. Everything downstream (totals, Tally,
     envelope candidates) inherits both without knowing about either. */
  const activeItems = useMemo(
    () => dropCanceled(items),
    [items]
  );
  const canceledCount = items.length - activeItems.length;
  const refundedGks = useGkSet(stamps, isRefundStamp);
  const stampedGks = useGkSet(stamps, hasStamp);
  const liveItems = useMemo(
    () => dropGks(activeItems, refundedGks),
    [activeItems, refundedGks]
  );

  const canceledPackages = useMemo(() => canceledPackagesOf(items), [items]);

  /* the range applied BEFORE the refund exclusion, so the stamped filter can
     source refunded packages back in — they are otherwise out of the list, and
     that list is the only place a refund can be found and un-stamped */
  const rangedActive = useMemo(() => inRange(activeItems, range), [activeItems, range]);
  const rangedItems = useMemo(
    () => dropGks(rangedActive, refundedGks),
    [rangedActive, refundedGks]
  );

  const hiddenCount = liveItems.length - rangedItems.length;

  /* ---- the ruled head's derived values ----
     Months are read off the orders that actually exist, newest first. That is
     what lets the custom range be picked rather than typed: iOS's numeric
     keypad has no hyphen key, so a masked date field is uncompletable on the
     only device this ships to, and a month can never be 2026-02-31. */
  const months = useMemo(() => {
    const seen = new Set();
    for (const it of items) {
      /* Read the month off an ISO string directly. Going through Date and
         local getters shifts it: Date.parse("2026-05-01") is UTC midnight, and
         getMonth() in any behind-UTC zone rolls it back to April. Older
         exports use M/D/YY, which parses as LOCAL midnight — so those want the
         local getters, and only those. */
      const iso = /^(\d{4})-(\d{2})/.exec(it.date || "");
      if (iso) {
        seen.add(`${iso[1]}-${iso[2]}`);
        continue;
      }
      const t = Date.parse(it.date);
      if (!t) continue;
      const d = new Date(t);
      seen.add(`${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, "0")}`);
    }
    return [...seen].sort().reverse();
  }, [items]);

  /* the year is only worth printing when the ledger spans more than one */
  const oneYear = useMemo(
    () => new Set(months.map((k) => k.slice(0, 4))).size <= 1,
    [months]
  );
  const monthLabel = useCallback(
    (k) => MON[+k.slice(5, 7) - 1] + (oneYear ? "" : ` ’${k.slice(2, 4)}`),
    [oneYear]
  );

  /* a custom range that happens to be exactly one whole month is shown as that
     month, so picking "Aug" reads back as "Aug" rather than as "Custom" */
  const monthKey =
    dateFilter.preset === "custom" &&
    dateFilter.from &&
    dateFilter.to &&
    dateFilter.from.slice(0, 7) === dateFilter.to.slice(0, 7) &&
    dateFilter.from.endsWith("-01")
      ? dateFilter.from.slice(0, 7)
      : null;

  const pickMonth = useCallback((k) => {
    const [y, m] = k.split("-").map(Number);
    const last = new Date(y, m, 0).getDate(); // day 0 of next month
    setDateFilter((d) => ({
      ...d,
      preset: "custom",
      from: `${k}-01`,
      to: `${k}-${String(last).padStart(2, "0")}`,
    }));
  }, []);

  const bumpDays = useCallback((by) => {
    setDateFilter((d) => {
      const n = Math.max(1, (parseInt(d.days, 10) || 21) + by);
      return { ...d, preset: "days", days: String(n) };
    });
  }, []);

  /* grouping + filtering */
  const packages = useMemo(() => groupPackages(rangedItems), [rangedItems]);

  /* The stamped filter's source. Built from rangedActive, not rangedItems, so
     refunded packages are in it; filtered to stamped gks; and it obeys the
     range because the count and the list derive from one array — the cell can
     never promise a package the list then hides. Showing and Find still apply
     downstream in `visible`, so the count CAN read higher than the list,
     exactly as "N lines" can. */
  const stampedPackages = useMemo(
    () => stampedPackagesOf(rangedActive, stampedGks),
    [rangedActive, stampedGks]
  );
  const stampedCount = stampedPackages.length;
  /* derived rather than trusted: the effect clears a stale toggle, but without
     this guard the commit before it runs would render an empty list */
  const stampedMode = showStamped && stampedCount > 0;
  useEffect(() => {
    if (stampedCount === 0) setShowStamped(false);
  }, [stampedCount]);
  const orderSource = stampedMode ? stampedPackages : packages;

  /* The filters off their load default, for the button's label and dot. Showing
     and the sort never count. The stamped filter acts on Packages only. */
  const filtersOn =
    (dateFilter.preset !== "all" ? 1 : 0) + (view === "packages" && stampedMode ? 1 : 0);
  const filtersUp = filtersOpen && listView && items.length > 0;
  /* with no items the find row goes, so the popover does not come back open */
  useEffect(() => {
    if (items.length === 0) setFiltersOpen(false);
  }, [items.length]);
  /* While the popover is up, a tap outside the find row and the bar shuts it and
     goes no further, so it never checks a row in. Capture on the document runs
     before React's own listeners, and the whole press is held back, not only its
     click. The popover shuts on the click, so the listeners outlive the press. */
  useEffect(() => {
    if (!filtersUp) return;
    const held = ["pointerdown", "mousedown", "pointerup", "mouseup", "click"];
    const swallow = (e) => {
      if (findRef.current?.contains(e.target) || barRef.current?.contains(e.target)) return;
      e.stopPropagation();
      if (e.type !== "click") return;
      e.preventDefault();
      setFiltersOpen(false);
    };
    const onKey = (e) => {
      if (e.key !== "Escape") return;
      const dialog = findRef.current?.querySelector('[role="dialog"]');
      if (dialog?.contains(document.activeElement))
        findRef.current.querySelector(".mdl-fbtn")?.focus();
      setFiltersOpen(false);
    };
    for (const type of held) document.addEventListener(type, swallow, true);
    document.addEventListener("keydown", onKey);
    return () => {
      for (const type of held) document.removeEventListener(type, swallow, true);
      document.removeEventListener("keydown", onKey);
    };
  }, [filtersUp]);

  /* Envelope candidates deliberately ignore the date filter — a mystery
     envelope is just as likely to be an old order as a recent one. */
  const allPackages = useMemo(() => groupPackages(liveItems), [liveItems]);

  const outstandingNames = useMemo(
    () => outstandingNamesOf(liveItems, received),
    [liveItems, received]
  );

  /* Derived, never stored — so a package received by other means simply stops
     being offered, with no stale-suggestion bookkeeping to get wrong. */
  const envelopeCandidates = useMemo(() => {
    const map = new Map();
    if (view !== "mystery") return map; // only ever read in that view
    for (const env of liveEnvelopes)
      map.set(env.id, rankCandidates(env.entries, allPackages, received));
    return map;
  }, [liveEnvelopes, allPackages, received, view]);

  const photoCount = referencedPhotoIds.length;
  /* Ids, not blobs. After a pull that kept ids whose bytes are still on GitHub,
     the two genuinely differ, and reporting only the first would claim photos
     are "stored" on a device holding none of them — and offer a
     "Backup + photos" whose photos map comes out empty. */
  const [photosHere, setPhotosHere] = useState(null);

  useEffect(() => {
    if (view !== "mystery" || !window.photos) return;
    window.photos.usage().then(setPhotoUsage).catch(() => {});
    window.photos
      .keys()
      .then((keys) => {
        const here = new Set(keys || []);
        setPhotosHere(referencedPhotoIds.filter((id) => here.has(id)).length);
      })
      .catch(() => setPhotosHere(null));
  }, [view, photoCount, photoEpoch, referencedPhotoIds]);

  /* package ordering — computed when sort/filters change, frozen while checking
     so packages don't leapfrog mid-session on value-based sorts */
  const packageOrder = useMemo(() => {
    /* orderSource, not packages: a refunded package is only ever in the
       stamped list, and ranking off `packages` would leave every one of them
       at ?? 1e9 — last under every sort */
    const order = new Map();
    sortPackages(orderSource, sortBy, receivedRef.current).forEach((p, i) =>
      order.set(p.gk, i)
    );
    return order;
  }, [orderSource, sortBy]);

  const visible = useMemo(() => {
    /* a stamp is the package's, not a line's: filterPackages reads its label
       and note through this */
    const stampText = stampTextOf(stamps);
    return filterPackages(orderSource, {
      query,
      hideDone,
      received,
      sticky,
      revealed,
      stampText,
    }).sort(
      (a, b) => (packageOrder.get(a.gk) ?? 1e9) - (packageOrder.get(b.gk) ?? 1e9)
    );
  }, [orderSource, stamps, query, hideDone, received, sticky, packageOrder, revealed]);

  /* Tally totals: exact product-name match, pooled across every seller/order.
     TCGplayer names are a scrape, so identical items carry byte-identical names.
     basis = what the copies cost (price × qty); shipping and tax are per-order
     in the CSV, not per-line, so they're not in it. */
  const itemGroups = useMemo(() => tallyGroups(rangedItems), [rangedItems]);

  /* frozen while checking, same as packageOrder */
  const itemOrder = useMemo(() => {
    const order = new Map();
    sortTally(itemGroups, itemSort, receivedRef.current).forEach((g, i) =>
      order.set(g.name, i)
    );
    return order;
  }, [itemGroups, itemSort]);

  const visibleItems = useMemo(
    () =>
      filterTally(itemGroups, { query, hideDone, received, sticky }).sort(
        (a, b) => (itemOrder.get(a.name) ?? 1e9) - (itemOrder.get(b.name) ?? 1e9)
      ),
    [itemGroups, query, hideDone, received, sticky, itemOrder]
  );

  /* `val` is what the range cost, `missingVal` what hasn't landed; the
     masthead shows val - missingVal as the figure already in hand. Both
     exclude canceled orders, since rangedItems already does. */
  const totals = useMemo(() => totalsOf(rangedItems, received), [rangedItems, received]);
  const ledgerCards = useMemo(() => items.reduce((n, it) => n + it.qty, 0), [items]);
  /* Reset also clears the envelopes, so its count must include their cards */
  const envelopeCards = useMemo(
    () => liveEnvelopes.reduce((n, e) => n + e.entries.reduce((m, x) => m + x.qty, 0), 0),
    [liveEnvelopes]
  );

  /* Packages fully checked in, for the masthead tally. */
  const pkgsDone = useMemo(() => packagesDone(packages, received), [packages, received]);

  const remaining = totals.total - totals.got;

  if (!opened)
    return (
      <div
        style={{
          fontFamily: cochin,
          background: C.paper,
          minHeight: "100vh",
          display: "flex",
          alignItems: "center",
          justifyContent: "center",
          color: C.inkSoft,
        }}
      >
        Opening the ledger…
      </div>
    );

  /* The two exports, as data, for the History panel's grid — one entry per
     export. */
  const backupActions = [
    { key: "backup", onClick: () => backup(false), label: "Backup" },
  ];
  if (photoCount > 0)
    backupActions.push({
      key: "photos",
      onClick: () => backup(true),
      disabled: backupBusy,
      label: backupBusy ? "Packing…" : "Backup + photos",
    });

  /* Backup and Backup + photos moved OUT of here and into the History panel.
     They are version actions — "save one off this device" — not sync actions,
     and this panel is now a repair kit reached only when something has broken.
     Leaving them here would put the two controls a healthy device might
     actually want behind a door that only opens on failure. */
  /* The ○/● Auto-push toggle lived here. It is gone on purpose, and not
     because the feature was dropped — sync is unconditional now. A per-device
     switch for "does this work" made the thing the app is supposed to do
     quietly into a thing you had to opt into, and an off toggle on the other
     device is a silent way to be unbacked-up for months. The `auto` field
     survives in entry.jsx's record, unread; removing a stored field is its own
     migration question. */

  const versionMsgBox = (
    <div
      style={{
        fontFamily: cochin,
        fontSize: 13.5,
        lineHeight: 1.4,
        padding: "8px 8px",
        background: C.redSoft,
        color: C.red,
      }}
    >
      {versionMsg}
    </div>
  );

  return (
    <div
      style={{
        fontFamily: cochin,
        background: C.paper,
        minHeight: "100vh",
        color: C.ink,
      }}
    >
      <style>{`
        button:focus-visible { outline: 2px solid ${C.green}; outline-offset: 2px; }
        input:focus-visible { outline: 2px solid ${C.ink}; outline-offset: 1px; }
        button, input { -webkit-tap-highlight-color: transparent; }

        /* Form controls do NOT inherit font-family — browsers force their own
           UI font. Without this, every button that didn't set one explicitly
           rendered in the UA default (Arial in Chrome) rather than the theme
           theme face, which is what made seller names look like a different face.
           font-family only: the many controls that set their own size/weight
           inline must keep them, and inline styles already win over this. */
        button, input, select, textarea { font-family: inherit; }

        /* ── Masthead ────────────────────────────────────────────────────
           Sizing is by clamp() rather than breakpoints: this file has no
           media queries anywhere and responds intrinsically, so clamp keeps
           that property — it is only a value, not a new layout mode. Each
           curve is tuned to hit its two design sizes at 375px and at 760px,
           which is where the content column stops growing. */
        .mdl-head { text-align: center; padding: 12px 8px 0; }
        .mdl-rule { display: flex; align-items: center; justify-content: center;
                    gap: 12px; max-width: 270px; margin: 0 auto 12px; }
        .mdl-rule i { flex: 1; height: 1px; background: ${C.gold}; opacity: .75; }
        .mdl-seal { width: clamp(36px, calc(20px + 4.2vw), 52px); height: auto; }
        .mdl-title { margin: 0; font-weight: 400; text-transform: uppercase;
                     font-size: 31px; font-size: clamp(31px, calc(24px + 1.9vw), 38px);
                     letter-spacing: .22em; text-indent: .22em; line-height: 1.06; }
        .mdl-house { font-family: ${mono}; letter-spacing: .26em;
                     font-size: 10px;
                     text-transform: uppercase; color: ${C.inkSoft}; margin-top: 8px; }

        .mdl-tallies { border-top: 1px solid ${C.line}; margin-top: 12px;
                       padding-top: 12px; text-align: left; }
        .mdl-thirds { display: flex; text-align: center; margin-bottom: 8px; }
        /* NOT equal thirds. Measured at 375px: the content column is 343px, the
           two counts are 7 characters ("559/905") and the value is 15
           ("$38.32k/$47.94k") — about 55px against 117px at mono 13px. Equal
           tracks starve the only cell that needs room and leave ~59px unused in
           each of the other two, so the value ran into the divider on its left.
           1/1/1.5 gives 98/98/147 and every figure clears its cell. It gets
           worse as the ledger grows, so the track is sized past today: at 1.5
           the six-figure "$100.24k/$118.60k" (133.1px) still overran a 123.9px
           cell. At 1.7, measured at 375px, all three land on the SAME headroom
           — 23.3 / 23.3 / 23.2px — and the six-figure case fits exactly rather
           than clipping. Re-measure if the type size or padding changes. */
        .mdl-thirds > div { flex: 1; min-width: 0; padding: 0 4px; }
        .mdl-thirds .mdl-wide { flex: 1.7; }
        .mdl-thirds .mdl-mid { border-left: 1px solid ${C.line};
                               border-right: 1px solid ${C.line}; }
        .mdl-k { font-family: ${mono}; font-size: 10px; letter-spacing: .16em;
                 text-transform: uppercase; color: ${C.inkSoft}; }
        .mdl-fig { font-family: ${mono}; font-size: 13px; margin-top: 4px;
                   white-space: nowrap; }
        .mdl-fig b { color: ${C.accent}; font-weight: 700; }
        .mdl-fig span { color: ${C.inkSoft}; }
        .mdl-foot { display: flex; justify-content: space-between; flex-wrap: wrap;
                    gap: 0 12px; margin-top: 8px; font-family: ${mono};
                    font-size: 10.5px; color: ${C.inkSoft}; }

        /* Fixed height, always in flow, bled to the column edges so content
           passes under it rather than beside it. Only opacity/transform
           change when it pins — never height.
           This height is load-bearing TWICE. It is the running head, and while
           unpinned it is also the masthead's bottom margin — the 46px of air
           above the view switch is this element, not a margin anywhere. That
           spacing is wanted: it drops the filters into one-handed thumb reach.
           So don't "reclaim" it by shrinking this to fit the text; if the bar
           ever goes away, give the masthead an explicit marginBottom instead. */
        .mdl-sticky { position: sticky; top: 0; z-index: 30; height: 46px;
                      margin: 0 -16px; padding: 0 16px;
                      display: flex; align-items: center; gap: 8px;
                      background: ${C.paper};
                      border-bottom: 1px solid ${C.line};
                      opacity: 0; pointer-events: none;
                      transform: translateY(-3px);
                      transition: opacity 160ms ease, transform 160ms ease; }
        .mdl-sticky[data-stuck="yes"] { opacity: 1; transform: none;
                                        pointer-events: auto; }
        .mdl-sticky-t { font-size: 16px; letter-spacing: .18em;
                        text-transform: uppercase; }
        .mdl-sticky-f { margin-left: auto; font-family: ${mono}; font-size: 11px;
                        color: ${C.inkSoft}; white-space: nowrap; }

        /* The bottom bar: a floating glass capsule, 24px in from each side,
           12px above the home indicator, capped at 480px and centred. Each
           tab is a 44px-plus target. The active tab is a card-colour pill. */
        .mdl-bar { position: fixed; z-index: 50; left: 24px; right: 24px;
                   max-width: 480px; margin: 0 auto; height: 64px;
                   bottom: calc(12px + env(safe-area-inset-bottom));
                   display: flex; gap: 0; padding: 4px;
                   box-sizing: border-box; border: 1px solid ${C.line};
                   border-radius: 999px;
                   background: color-mix(in srgb, ${C.paper} 62%, transparent);
                   -webkit-backdrop-filter: blur(18px) saturate(1.8);
                   backdrop-filter: blur(18px) saturate(1.8);
                   box-shadow: 0 8px 24px ${C.shadow}, 0 1px 3px ${C.shadow}; }
        .mdl-bar button { position: relative; flex: 1; min-width: 44px;
                   min-height: 44px; display: flex; flex-direction: column;
                   align-items: center; justify-content: center; gap: 4px;
                   padding: 0; border: 0; border-radius: 999px;
                   background: transparent; color: ${C.ink}; cursor: pointer;
                   font-family: ${mono}; font-size: 10px; letter-spacing: .09em;
                   text-transform: uppercase; }
        .mdl-bar button svg { width: 22px; height: 22px; fill: none;
                   stroke: currentColor; stroke-width: 1.8;
                   stroke-linecap: round; stroke-linejoin: round; }
        .mdl-bar button.on { background: color-mix(in srgb, ${C.card} 90%, transparent);
                   color: ${C.accent}; box-shadow: inset 0 0 0 1px ${C.line}; }
        .mdl-bar button b { position: absolute; top: 4px; left: 50%;
                   margin-left: 12px; font-size: 10px; font-weight: 700;
                   color: ${C.red}; }
        /* The find row: the Filters button and the Find pill, together as wide as
           the bar and 8px above it. Both wear the bar's glass. */
        .mdl-find { position: fixed; z-index: 50; left: 24px; right: 24px;
                   max-width: 480px; margin: 0 auto; height: 48px;
                   bottom: calc(12px + 64px + 8px + env(safe-area-inset-bottom));
                   display: flex; gap: 8px; }
        .mdl-pill, .mdl-fbtn { box-sizing: border-box; height: 48px;
                   border: 1px solid ${C.line}; border-radius: 999px;
                   background: color-mix(in srgb, ${C.paper} 62%, transparent);
                   -webkit-backdrop-filter: blur(18px) saturate(1.8);
                   backdrop-filter: blur(18px) saturate(1.8);
                   box-shadow: 0 8px 24px ${C.shadow}, 0 1px 3px ${C.shadow}; }
        .mdl-pill { flex: 1; min-width: 0; display: flex; align-items: center;
                   gap: 8px; padding: 0 16px; }
        .mdl-fbtn { position: relative; flex: none; width: 48px; padding: 0;
                   display: grid; place-items: center; color: ${C.inkSoft};
                   cursor: pointer; }
        .mdl-fbtn svg { width: 20px; height: 20px; fill: none; stroke: currentColor;
                   stroke-width: 1.8; stroke-linecap: round; }
        .mdl-fbtn[aria-expanded="true"] { border-color: ${C.accent}; color: ${C.accent};
                   background: color-mix(in srgb, ${C.card} 90%, transparent); }
        /* drawn by its border: forced colors repaints a background away */
        .mdl-dot { position: absolute; top: 6px; right: 6px; width: 10px; height: 10px;
                   box-sizing: border-box; border: 5px solid ${C.accent};
                   border-radius: 50%; box-shadow: 0 0 0 2px ${C.paper}; }
        /* The Filters popover: 8px above the find row, its tail on the button, no
           scrim. The catch layer sits under the find row and the bar and takes a
           tap outside. Paper on paper needs the darker edge hairline. Taller than
           its space, the card scrolls its body under a heading that stays put. */
        .mdl-catch { position: fixed; inset: 0; z-index: 45; }
        .mdl-pop, .mdl-tail { position: fixed; z-index: 60;
                   background: ${C.paper}; }
        .mdl-pop { left: max(24px, calc((100% - 480px) / 2));
                   width: min(400px, calc(100% - 48px)); box-sizing: border-box;
                   bottom: calc(140px + env(safe-area-inset-bottom));
                   max-height: calc(100% - 164px - env(safe-area-inset-bottom) - env(safe-area-inset-top));
                   display: flex; flex-direction: column; overflow: hidden;
                   border: 1px solid ${C.edge}; border-radius: 16px;
                   box-shadow: 0 12px 32px ${C.shadow}, 0 2px 6px ${C.shadow};
                   animation: mdl-panel 220ms cubic-bezier(.16,1,.3,1) both; }
        .mdl-pop h2 { flex: none; margin: 0; height: 44px; display: flex;
                   align-items: center; padding: 0 16px; font-size: 20px;
                   font-weight: 400; }
        .mdl-pop-body { min-height: 0; overflow-y: auto; overscroll-behavior: contain;
                   padding: 0 8px 8px; }
        .mdl-pop .mdl-panel { animation: none; }
        .mdl-tail { z-index: 61; width: 14px; height: 14px;
                   left: calc(max(24px, (100% - 480px) / 2) + 17px);
                   bottom: calc(133px + env(safe-area-inset-bottom));
                   border-right: 1px solid ${C.edge}; border-bottom: 1px solid ${C.edge};
                   box-shadow: 3px 3px 6px ${C.shadow};
                   transform: rotate(45deg); }
        .mdl-pill:focus-within { border-color: ${C.accent}; }
        .mdl-pill svg { flex: none; width: 20px; height: 20px; fill: none;
                   stroke: ${C.inkSoft}; stroke-width: 1.8;
                   stroke-linecap: round; }
        .mdl-pill input { flex: 1; min-width: 0; height: 100%; border: 0;
                   background: transparent; outline: none;
                   font-family: ${cochin}; color: ${C.ink}; padding: 0; }

        /* ── The Ledger tab ─────────────────────────────────────────────
           Grouped cards of full-width rows: label (and a sub line) left, a
           mono value right, a chevron drawn by CSS so it never enters the
           row's text. Each row is a 52px target. Reset sits in its own card;
           armed, it fills in place beside Cancel and nothing around it moves. */
        .mdl-lh { margin: 16px 0 0; text-align: center; font-weight: 400;
                  font-family: ${mono}; font-size: 12px; letter-spacing: .3em;
                  text-indent: .3em; text-transform: uppercase; color: ${C.inkSoft}; }
        .mdl-lg { margin: 16px 4px 8px; font-family: ${mono}; font-size: 11px;
                  letter-spacing: .2em; text-transform: uppercase; color: ${C.inkSoft}; }
        .mdl-lcard { background: ${C.card}; border: 1px solid ${C.line};
                     border-radius: 8px; overflow: hidden; }
        .mdl-lrow { display: flex; align-items: center; gap: 12px; width: 100%;
                    min-height: 52px; padding: 8px 16px; border: 0;
                    border-top: 1px solid ${C.line}; background: transparent;
                    text-align: left; color: ${C.ink}; cursor: pointer; }
        .mdl-lcard > :first-child { border-top: 0; }
        /* gap 4, not 0: a tap 1px outside a capsule corner stays off the control beneath */
        .mdl-lrow > .l { flex: 1; min-width: 0; display: flex; flex-direction: column; gap: 4px; }
        .mdl-lrow .t { font-size: 20px; line-height: 1.15; }
        .mdl-lrow .s { font-size: 13.5px; line-height: 1.3; color: ${C.inkSoft}; }
        .mdl-lrow .v { font-family: ${mono}; font-size: 14px; color: ${C.accent};
                       text-align: right; }
        .mdl-lrow::after { content: "›"; font-size: 22px; line-height: 1;
                           color: ${C.inkSoft}; flex-shrink: 0;
                           transition: transform 140ms ease; }
        .mdl-lrow:not([aria-expanded])::after { content: none; }
        .mdl-lrow[aria-expanded="true"]::after { transform: rotate(90deg); }
        .mdl-lrow:disabled { opacity: .6; cursor: default; }
        /* a div head: border-box, as a button row already is */
        .mdl-lrow.mdl-static { box-sizing: border-box; cursor: default; }
        /* the Canceled card: a taller row, its count large, with the chevron */
        .mdl-lrow.mdl-big { min-height: 88px; padding: 12px 16px; }
        .mdl-lrow.mdl-big .v { font-family: ${cochin}; font-size: 44px; line-height: 1;
                       color: ${C.ink}; font-variant-numeric: lining-nums tabular-nums; }
        .mdl-lrow.mdl-big::after { content: "›"; }
        /* The Canceled page: its bar stays at the top while the cards scroll. */
        .mdl-cx-top { position: sticky; top: 0; z-index: 30; height: 52px;
                       margin: 0 -16px 16px; padding: 0 8px; display: grid;
                       grid-template-columns: 1fr auto 1fr; align-items: center;
                       background: ${C.paper}; border-bottom: 1px solid ${C.line}; }
        .mdl-back { justify-self: start; min-height: 44px; min-width: 44px; padding: 0 8px;
                       display: inline-flex; align-items: center; gap: 4px; border: 0;
                       background: transparent; font-size: 17px; color: ${C.accent};
                       cursor: pointer; }
        .mdl-back b { font-weight: 400; font-size: 24px; line-height: 1; margin-top: -2px; }
        .mdl-cx-top h2 { margin: 0; display: flex; align-items: baseline; gap: 8px;
                       font-size: 20px; font-weight: 400; }
        .mdl-cx-top h2 span { font-family: ${mono}; font-size: 13px; color: ${C.inkSoft}; }
        /* The Recent panel: fixed 72px rows, 28px day headings, the list at most 360px
           and scrolling inside (mockup docs/design/recent-log). */
        .rp-list { max-height: 360px; overflow-y: auto; }
        .rp-dh { position: sticky; top: 0; z-index: 2; box-sizing: border-box; height: 28px; display: flex;
                 align-items: flex-end; padding: 0 0 6px; background: ${C.paper};
                 border-bottom: 1px solid ${C.line}; font-family: ${mono}; font-size: 10px;
                 letter-spacing: .16em; text-transform: uppercase; color: ${C.inkSoft}; }
        .rp-rr { display: flex; align-items: stretch; gap: 12px; width: 100%; height: 72px;
                 box-sizing: border-box; padding: 0; border: 0; border-top: 1px solid ${C.line};
                 background: transparent; text-align: left; font-family: ${cochin}; color: ${C.ink}; }
        .rp-dh + .rp-rr { border-top: 0; }
        .rp-rr > .l { flex: 1; min-width: 0; display: grid; grid-template-rows: 14px 22px 18px;
                      align-content: center; }
        .rp-rr .k { display: flex; gap: 8px; min-width: 0; font-family: ${mono}; font-size: 10px;
                    line-height: 14px; letter-spacing: .16em; text-transform: uppercase;
                    color: ${C.inkSoft}; }
        .rp-rr .k .a { min-width: 0; overflow: hidden; white-space: nowrap; text-overflow: ellipsis; }
        .rp-rr .k .tm { margin-left: auto; flex-shrink: 0; color: ${C.ink}; letter-spacing: .04em; }
        .rp-rr .n { display: flex; align-items: baseline; gap: 8px; min-width: 0; font-size: 16px;
                    line-height: 22px; }
        .rp-rr .n .nm { min-width: 0; overflow: hidden; white-space: nowrap; text-overflow: ellipsis; }
        .rp-rr .n .fg { flex-shrink: 0; margin-left: auto; font-family: ${mono}; font-size: 11px;
                        color: ${C.inkSoft}; }
        .rp-rr .s { min-width: 0; overflow: hidden; white-space: nowrap; text-overflow: ellipsis;
                    font-size: 13.5px; line-height: 18px; color: ${C.inkSoft}; }
        .rp-rr .s.lost { font-family: ${mono}; font-size: 10px; letter-spacing: .16em;
                         text-transform: uppercase; color: ${C.manilaInk}; }
        .rp-rr.undone .nm { text-decoration: line-through; text-decoration-thickness: 1px;
                            text-decoration-color: ${C.inkSoft}; }
        /* one fixed right cell, so UNDO and every end state take the same box */
        .rp-rr > .r { flex: 0 0 72px; box-sizing: border-box; display: flex; align-items: center;
                      justify-content: flex-end; text-align: right; }
        .rp-rr > button.r { padding: 0; border: 0; background: transparent; font: inherit; cursor: pointer;
                            scroll-margin-bottom: calc(76px + env(safe-area-inset-bottom)); }
        .rp-rr .undo { font-family: ${mono}; font-size: 11px; letter-spacing: .16em; color: ${C.accent};
                       border-bottom: 1px solid ${C.line}; line-height: 16px; }
        .rp-rr .end { font-family: ${mono}; font-size: 10px; line-height: 14px; letter-spacing: .16em;
                      color: ${C.inkSoft}; }
        .rp-rr .end > span { display: block; }
        .mdl-reset { display: flex; }
        .mdl-act { flex: 1; min-width: 0; min-height: 52px; padding: 8px 16px;
                   border: 0; background: transparent; text-align: left;
                   font-size: 20px; color: ${C.ink}; cursor: pointer; }
        .mdl-act > span { display: block; min-width: 0; overflow: hidden;
                          text-overflow: ellipsis; white-space: nowrap; }
        .mdl-act.cancel { flex: 0 0 auto; border-left: 1px solid ${C.line}; }
        .mdl-act.danger { color: ${C.red}; }
        .mdl-act.armed { background: ${C.red}; color: ${C.card}; font-weight: 700; font-size: 15px; }

        /* ── Motion ──────────────────────────────────────────────────────
           A joy pass, under one rule: NOTHING HERE MAY REFLOW. Every keyframe
           below touches opacity, transform, colour or box-shadow and nothing
           else — no width, height, margin or padding on anything a finger is
           about to land on. That is invariant no-layout-shift-under-pointer restated as a stylesheet
           constraint, and it is why the sliding switch thumb is an absolutely
           positioned element rather than a background that moves between three
           buttons, and why the check tick is drawn with stroke-dashoffset
           inside a box whose 30px never changes.

           The register is stationery, not software: a stamp rocked onto paper,
           a seal pressed, rules drawn like a pen stroke, gold catching light
           once. Nothing springs, nothing bounces past its rest and hangs there.
           The one overshoot in here — the stamp's +1deg — is the wrist roll
           that inks a rubber stamp's edges, and it returns THROUGH rest rather
           than oscillating around it.

           Every rule is switched off in the reduced-motion block at the foot of
           this sheet, where the app is exactly what it was before this pass:
           each animated thing has a resting state that is its own final frame,
           so a plain animation:none leaves it drawn, not hidden. (No
           backticks anywhere in this sheet's comments — it is one template
           literal, and a stray one would end the string.) */

        /* The letterhead composes itself once per load: the seal is pressed,
           then the rules are drawn outward from it, then the type settles.
           These are both-filled animations on elements that mount once, so
           they run on first paint and never again — a re-render does not
           rebuild them, and nothing here is on a timer. */
        .mdl-head .mdl-seal { animation: mdl-press 600ms cubic-bezier(.22,.85,.3,1) both; }
        @keyframes mdl-press {
          0%   { opacity: 0; transform: scale(.68) rotate(-10deg); }
          58%  { opacity: 1; transform: scale(1.06) rotate(2.5deg); }
          100% { opacity: 1; transform: scale(1) rotate(0); }
        }
        /* the catch of light, once the wax is down and still. Only the
           masthead's seal; the running head's is left alone. */
        .mdl-head .mdl-seal .mdl-shine {
          animation: mdl-shine 520ms 420ms ease-out both; }
        @keyframes mdl-shine { from { opacity: 0; } to { opacity: .22; } }
        /* drawn outward from the seal, and AFTER it — the order a page is
           actually made in: press the wax, then rule the paper */
        .mdl-rule i { animation: mdl-draw 680ms 240ms cubic-bezier(.16,1,.3,1) both; }
        .mdl-rule i:first-child { transform-origin: right center; }
        .mdl-rule i:last-child  { transform-origin: left center; }
        @keyframes mdl-draw { from { transform: scaleX(0); } to { transform: scaleX(1); } }

        /* The sequence is staged rather than crowded: five overlapping beats
           landing in the order a letterhead is actually made — wax, rules,
           name, house, figures — and finished by ~1060ms. An earlier cut ran
           the whole thing inside 700ms and it read as one blur rather than as
           a sequence; the ceremony is the point, and it is bought at the price
           the owner chose knowingly, which is that the tallies arrive last.
           That price is the thing to re-examine if this is ever revisited: the
           figures are what the app is opened to read. Keep the last beat under
           ~1.1s, and never let the tallies start after the house line. */
        .mdl-title   { animation: mdl-settle 540ms 360ms cubic-bezier(.16,1,.3,1) both; }
        .mdl-house   { animation: mdl-settle 500ms 470ms cubic-bezier(.16,1,.3,1) both; }
        .mdl-tallies { animation: mdl-settle 500ms 560ms cubic-bezier(.16,1,.3,1) both; }
        @keyframes mdl-settle {
          from { opacity: 0; transform: translateY(7px); }
          to   { opacity: 1; transform: none; }
        }

        /* A stamp lands: down at an angle, rocked flat, settled back. It plays
           only when a package actually completes under the user's finger —
           useJustBecame gates it — because a class alone would restamp every
           finished order on the page each time React rebuilt the tree.
           The --rest property carries the element's own resting angle, so the
           RECEIVED
           stamp (-4deg) and the order-stamp band (-3deg) share one keyframe
           set and each returns to its own place. */
        .mdl-land { animation: mdl-stamp 380ms cubic-bezier(.32,.7,.3,1) both; }
        @keyframes mdl-stamp {
          0%   { opacity: 0; transform: rotate(-13deg) scale(1.3); }
          45%  { opacity: 1; transform: rotate(1deg) scale(.97); }
          72%  { transform: rotate(-6deg) scale(1.01); }
          100% { opacity: 1; transform: rotate(var(--rest, -4deg)) scale(1); }
        }

        /* Gold catching light, once, along a bar that has just filled. It is a
           sibling inside the bar's own overflow:hidden box, so it is clipped to
           the bar and can never paint over the row. */
        .mdl-sheen { position: absolute; inset: 0; pointer-events: none;
                     background: linear-gradient(100deg, transparent 32%,
                       ${C.card} 50%, transparent 68%);
                     animation: mdl-sheen 620ms 140ms cubic-bezier(.3,0,.2,1) both; }
        @keyframes mdl-sheen {
          from { opacity: .9; transform: translateX(-105%); }
          to   { opacity: 0;  transform: translateX(105%); }
        }

        /* Gold catching light across a package that has just been completed.
           Faint and quick: the band is the ornamental gold, which is never
           allowed to carry information, and here it carries none — it says
           only that something finished. Opacity is animated on the element
           rather than baked into the gradient stops so the palette stays whole
           values from C, with no alpha literal in the gradient. */
        .mdl-gild { position: absolute; inset: 0; pointer-events: none;
                    background: linear-gradient(100deg, transparent 34%,
                      ${C.gold} 50%, transparent 66%);
                    animation: mdl-gild 620ms 60ms cubic-bezier(.32,0,.24,1) both; }
        @keyframes mdl-gild {
          0%   { opacity: 0;   transform: translateX(-60%); }
          35%  { opacity: .30; }
          100% { opacity: 0;   transform: translateX(60%); }
        }

        /* The tick is written rather than switched on: one stroke, left to
           right, in the time it takes to notice it happened. 300ms is the
           ceiling here and not a preference — this fires hundreds of times on
           a mail day, and anything slower would start to feel like latency. */
        .mdl-nib { stroke-dasharray: 26; animation: mdl-nib 300ms cubic-bezier(.4,.1,.3,1) both; }
        @keyframes mdl-nib { from { stroke-dashoffset: 26; } to { stroke-dashoffset: 0; } }

        /* A card opening. Its contents are laid down in order rather than
           switched on at once — the same gesture as a letter being unfolded,
           and the same rule as the panels below: the SPACE the card takes
           appears in one commit and is never animated. Animating the height
           would reflow every card beneath it for the length of the animation,
           which is the one thing this sheet may not do.

           Collapsing is deliberately NOT animated, and that is the same rule
           read the other way. An exit animation means keeping the rows mounted
           after the tap and shrinking the card a fifth of a second later — a
           delayed layout change, under a thumb that has already moved on, which
           is worse than an immediate one. The caret carries both directions
           instead: it is the one thing that moves on the way closed.

           The stagger is capped so a twenty-line order finishes as promptly as
           a three-line one — past the sixth row every remaining row shares the
           last beat. It is gated on useJustBecame, so a card that renders
           already open (an unreceived package starts expanded) stays still. */
        .mdl-reveal { animation: mdl-reveal 240ms cubic-bezier(.16,1,.3,1) both;
                      animation-delay: min(calc(var(--i, 0) * 22ms), 132ms); }
        @keyframes mdl-reveal {
          from { opacity: 0; transform: translateY(4px); }
          to   { opacity: 1; transform: none; }
        }

        /* Disclosures. The panel's arrival is animated; the space it takes is
           not, and must not be — the layout it pushes down is the same layout
           it has always pushed down, one commit after the tap. */
        .mdl-panel { animation: mdl-panel 220ms cubic-bezier(.16,1,.3,1) both; }
        @keyframes mdl-panel {
          from { opacity: 0; transform: translateY(-4px); }
          to   { opacity: 1; transform: none; }
        }

        /* Touch hit areas (ux-a11y-floor): every button is hit at least 44 by 44
           px around its drawn centre (45 clears the half-open edge). The pseudo-element is transparent and out
           of flow, so the drawn box and the layout never change. */
        @media (pointer: coarse) {
          button:not(.mdl-lrow), a.mdl-tcg { position: relative; }
          button:not(.mdl-lrow)::after, a.mdl-tcg::after { content: ""; position: absolute; left: 50%; top: 50%;
                          width: max(100%, 45px); height: max(100%, 45px);
                          transform: translate(-50%, -50%); z-index: 1; }
          /* the line sits right under the running head, whose hidden slot
             takes touches for a frame after a scroll; its 3px reach above
             the line must win that slot */
          button.mdl-adv::after { z-index: 31; }
          /* A text field takes no pseudo-element, so its label carries the hit
             area (see Fld). */
          label.mdl-fld { position: relative; }
          label.mdl-fld::after { content: ""; position: absolute; left: 0; right: 0;
                          top: 50%; height: max(100%, 45px);
                          transform: translateY(-50%); z-index: 1; }
          /* Card name above the note field in the envelope composer: the reach
             goes to the free sides (above the first, below the second), and the
             two areas barely meet in the 8px gap (see Fld). */
          label.mdl-fld-reach::after { top: calc(50% - var(--hit-up));
                          height: calc(var(--hit-up) + var(--hit-down)); transform: none; }
          /* The note field sits 8px above the editor's buttons, and a tap 1px
             below the field must stay on the field. So these areas are 44px
             tall (not 45), centred 0.5px low: a point hit-test reaches 1px up. */
          .mdl-edact > button::after { height: max(100%, 44px);
                          transform: translate(-50%, calc(-50% + .5px)); }
          /* The stamp kinds wrap 12px apart (12, not the 8 that the 4px grid
             would pick: a 34px chip needs 10px of gap to reach 44px). In
             headless Chromium (measured at one chip offset), a point hit-test
             reads about 0.75px past an area's top edge and 0.25px short of its
             bottom edge. So the area runs 5.25px above the drawn box and
             6.25px below it (top is measured from the 32px padding box, inside
             a 1px border). It reads 6px up and 6px down at most. The area ends at the gap midpoint. At
             fractional row offsets, hit-test rounding can move that by up to
             0.25px, and a finger cannot aim that fine. */
          button.mdl-chip::after { top: -6.25px; height: calc(100% + 13.5px);
                                   transform: translateX(-50%); }
        }

        /* a masthead that comes back from the Canceled page starts drawn */
        .mdl-settled :is(${LETTERHEAD_PARTS}) { animation: none; }

        @media (prefers-reduced-motion: reduce) {
          .mdl-sticky { transition: none; transform: none; }
            /* Each of these rests at its own final frame, so switching the
             animation off leaves the thing drawn and in place rather than
             stranded at opacity 0 — the seal is visible, the rules are full
             width, the tick is complete, the stamp sits at its inline angle. */
          ${LETTERHEAD_PARTS},
          .mdl-land, .mdl-nib, .mdl-panel, .mdl-reveal, .mdl-pop { animation: none; }
          .mdl-sheen, .mdl-gild { display: none; }
        }
      `}</style>
      <div style={{ maxWidth: 760, margin: "0 auto", padding: `${onCanceled ? 0 : 24}px 16px calc(148px + env(safe-area-inset-bottom))` }}>
        {/* ── Masthead ───────────────────────────────────────────────────
            A letterhead: seal, title, house line, then the tallies folded in
            under a rule. One composed block, not three stacked boxes — the
            stats used to be their own bordered card and the two edges fought
            each other 20px apart. */}
        {!onCanceled && (
          <>
        <div className={mastheadLeft.current ? "mdl-head mdl-settled" : "mdl-head"}>
          <div className="mdl-rule">
            <i />
            <Seal id="head" size={52} className="mdl-seal" />
            <i />
          </div>
          <h1 className="mdl-title">Manifest</h1>
          <div className="mdl-house">C.H Postal Company</div>

          {items.length > 0 && (
            <div className="mdl-tallies">
              {/* done / total for each of the three things being tracked.
                  Cards and packages are counts; value is compacted, because
                  three figures share one row at 375px and cents are noise
                  there — `money()` is still used everywhere a figure has to be
                  read exactly. */}
              <div className="mdl-thirds">
                <div>
                  <div className="mdl-k">cards</div>
                  <div className="mdl-fig">
                    <b>{totals.got}</b>
                    <span>/{totals.total}</span>
                  </div>
                </div>
                <div className="mdl-mid">
                  <div className="mdl-k">packages</div>
                  <div className="mdl-fig">
                    <b>{pkgsDone}</b>
                    <span>/{packages.length}</span>
                  </div>
                </div>
                <div className="mdl-wide">
                  <div className="mdl-k">value</div>
                  <div className="mdl-fig">
                    <b>${compact(totals.val - totals.missingVal)}</b>
                    <span>/${compact(totals.val)}</span>
                  </div>
                </div>
              </div>
              <ProgressBar
                pct={totals.total ? (totals.got / totals.total) * 100 : 0}
              />
              <div className="mdl-foot">
                <span style={{ whiteSpace: "nowrap" }}>
                  {countLine(
                    view,
                    {
                      packages: packages.length,
                      uniqueItems: itemGroups.length,
                      envelopes: liveEnvelopes.length,
                    },
                    range
                  )}
                </span>
                {/* the exact outstanding figure — the compacted third above
                    rounds, and this is the number the whole app exists for */}
                <span
                  style={{
                    fontWeight: 700,
                    color: remaining === 0 ? C.green : C.red,
                  }}
                >
                  {remaining === 0
                    ? "ALL ACCOUNTED FOR ✓"
                    : `${remaining} still missing · ${money(totals.missingVal)}`}
                </span>
                {/* The indicator's slot is RESERVED, never sized by what is
                    in it. `.mdl-foot` wraps, so a slot that exists only while
                    a save is in flight can add a whole LINE to the row — and
                    every package card below it then steps down ~14px on the
                    tap and back up when the save clears. By then the masthead
                    has scrolled away and the thumb is on a card, so what
                    actually moves is the list: the layout shift under the
                    pointer invariant no-layout-shift-under-pointer exists to prevent, twice per check-in.
                    Measured at 375px against a real ledger, 4 of 10
                    realistic figure pairs moved by 12–14px; which ones depends
                    only on where the two figures happen to fall relative to
                    the wrap point, which is why the fix is to take the
                    indicator out of that arithmetic rather than to widen
                    anything. The width is the LONGEST of the three states —
                    "couldn’t save", 13 monospace characters — so the content
                    swaps inside a box that never changes size. Change that
                    copy and re-measure at 375px: jsdom has no layout, so no
                    test can catch the shift itself. Group 42 pins what is
                    left — that the reservation exists, that the slot is never
                    empty, and that the longest message still fits the `ch`
                    reserved here. Whether that many `ch` is enough in the
                    font the page actually renders is a viewport's answer. */}
                <span
                  style={{
                    minWidth: "13ch",
                    textAlign: "right",
                    whiteSpace: "nowrap",
                    color: saving === "error" ? C.red : undefined,
                  }}
                >
                  {saving === "saving"
                    ? "saving…"
                    : saving === "saved"
                    ? "saved ✓"
                    : saving === "error"
                    ? "couldn’t save"
                    : /* idle. A non-breaking space, not nothing: the reserved
                         width alone is not enough, because an EMPTY flex item
                         is zero pixels TALL, and when the slot wraps onto a
                         line of its own that line collapses — which put the
                         shift straight back (measured: 14px idle against 26px
                         saving). One space gives the box the row's own line
                         box without hard-coding a height. */
                      "\u00a0"}
                </span>
              </div>
            </div>
          )}
        </div>

        {/* Sentinel + running head. The bar is always in flow at a fixed
            height, so pinning it never moves anything; only its opacity
            changes. See the note on `stuck` above — this is load-bearing for
            invariant no-layout-shift-under-pointer. */}
        <div ref={sentinel} style={{ height: 1 }} aria-hidden="true" />
        <div className="mdl-sticky" data-stuck={stuck ? "yes" : "no"}>
          <Seal id="bar" size={22} />
          <span className="mdl-sticky-t">Manifest</span>
          {items.length > 0 && (
            <span className="mdl-sticky-f">
              {totals.got}/{totals.total}
              {remaining > 0 && ` · ${money(totals.missingVal)}`}
            </span>
          )}
        </div>
          </>
        )}

        {/* envelopes can outlive the ledger, so the switch has to survive an
            empty item list or they'd be stranded with no way back to them.
            Equal thirds at full width: the pill can no longer overflow the
            column, so the constraint moved inside — the longest label plus its
            badge has to fit one third (~114px at 375px) and the lever is the
            clamped font-size, not the padding. */}
        {/* The bottom bar (phone-nav-is-bottom-bar). It shows on every
            ledger, empty included, so Re-import and Reset stay reachable and
            envelopes are never stranded. Four tabs, Ledger first. */}
        <nav className="mdl-bar" aria-label="Views" ref={barRef}>
          {[
            ["ledger", "Ledger", BAR_ICONS.ledger],
            ["mystery", "Orphaned", BAR_ICONS.mystery],
            ["items", "Tally", BAR_ICONS.items],
            ["packages", "Packages", BAR_ICONS.packages],
          ].map(([v, label, d]) => (
            <button
              key={v}
              onClick={() => leaveFor(v)}
              aria-current={view === v ? "page" : undefined}
              className={view === v ? "on" : undefined}
            >
              <svg viewBox="0 0 24 24" aria-hidden="true">{d}</svg>
              {label}
              {v === "mystery" && liveEnvelopes.length > 0 && (
                <>
                  {" "}
                  <b>{liveEnvelopes.length}</b>
                </>
              )}
            </button>
          ))}
        </nav>

        {/* The find row (phone-nav-is-bottom-bar): the Filters button and the Find
            pill. The popover holds the options of the list under it; its two grids
            stay open under plain headings. */}
        {listView && items.length > 0 && (
          <>
            {filtersUp && <div className="mdl-catch" aria-hidden="true" />}
            <div className="mdl-find" ref={findRef}>
              <button
                type="button"
                className="mdl-fbtn"
                aria-label={filtersOn ? `Filters, ${filtersOn} on` : "Filters"}
                aria-expanded={filtersUp}
                onClick={() => setFiltersOpen((o) => !o)}
              >
                <svg viewBox="0 0 24 24" aria-hidden="true">
                  <path d="M4 7h16M7 12h10M10 17h4" />
                </svg>
                {filtersOn > 0 && <span className="mdl-dot" aria-hidden="true" />}
              </button>
              {filtersUp && (
                <>
                  <div className="mdl-pop" role="dialog" aria-label="Filters">
                    <h2>Filters</h2>
                    <div className="mdl-pop-body">
                      <div className="mdl-lcard">
                        <LedgerRow
                          label="Showing"
                          value={`${hideDone ? "●" : "○"} ${hideDone ? "Unreceived" : "Everything"}`}
                          onClick={() => setHideDone((h) => !h)}
                          pressed={hideDone}
                        />
                        <LedgerRow head label="Sorted by" />
                        <div className="mdl-panel" style={panelWrap}>
                          {/* two columns, not three: these labels are words, and
                              the Tally set runs to "Biggest position" */}
                          <div style={optGrid(2)}>
                            {(view === "items" ? ITEM_SORTS : PKG_SORTS).map(
                              ([val, label], i, arr) => {
                                const cur = view === "items" ? itemSort : sortBy;
                                return (
                                  <button
                                    key={val}
                                    onClick={() => {
                                      if (view === "items") setItemSort(val);
                                      else setSortBy(val);
                                    }}
                                    aria-pressed={cur === val}
                                    style={{
                                      ...optCell(cur === val),
                                      ...(arr.length % 2 === 1 &&
                                      i === arr.length - 1
                                        ? { gridColumn: "1 / -1" }
                                        : null),
                                    }}
                                  >
                                    {label}
                                  </button>
                                );
                              }
                            )}
                          </div>
                        </div>
                        <LedgerRow
                          head
                          label="Orders from"
                          sub={`${rangedItems.length} line${rangedItems.length === 1 ? "" : "s"}${
                            hiddenCount > 0 ? ` · ${hiddenCount} outside` : ""
                          }`}
                        />
                        <div className="mdl-panel" style={panelWrap}>
                          <div style={optGrid(4)}>
                            {RANGES.map(([val, label], i) => (
                              <button
                                key={String(val)}
                                onClick={() =>
                                  setDateFilter((d) => ({ ...d, preset: val }))
                                }
                                aria-pressed={dateFilter.preset === val}
                                style={{
                                  ...optCell(dateFilter.preset === val),
                                  ...(i === RANGES.length - 1
                                    ? { gridColumn: "span 2" }
                                    : null),
                                }}
                              >
                                {label}
                              </button>
                            ))}
                          </div>

                          {dateFilter.preset === "days" && (
                            <div style={subRow}>
                              <span style={cellLab}>Last</span>
                              <span style={well}>
                                <button
                                  onClick={() => bumpDays(-1)}
                                  aria-label="Fewer days"
                                  style={dayStep}
                                >
                                  −
                                </button>
                                <input
                                  type="number"
                                  min="1"
                                  inputMode="numeric"
                                  value={dateFilter.days ?? ""}
                                  onChange={(e) =>
                                    setDateFilter((d) => ({
                                      ...d,
                                      days: e.target.value,
                                    }))
                                  }
                                  placeholder="21"
                                  aria-label="Number of days"
                                  style={numBox}
                                />
                                <button
                                  onClick={() => bumpDays(1)}
                                  aria-label="More days"
                                  style={dayStep}
                                >
                                  +
                                </button>
                              </span>
                              <span style={cellLab}>days</span>
                            </div>
                          )}

                          {dateFilter.preset === "custom" && (
                            <>
                              {/* Picked from the orders that exist rather than
                                  typed. iOS's numeric keypad has no hyphen key, so
                                  a masked YYYY-MM-DD field is uncompletable on the
                                  one device this ships to; months need no keyboard
                                  at all and cannot produce 2026-02-31. */}
                              <div style={subHead}>
                                <span style={cellLab}>Month</span>
                                <span style={{ flex: 1, height: 1, background: C.line }} />
                              </div>
                              <div
                                style={{ display: "flex", flexWrap: "wrap", gap: 4 }}
                              >
                                {months.map((k) => (
                                  <button
                                    key={k}
                                    onClick={() => pickMonth(k)}
                                    aria-pressed={monthKey === k}
                                    style={{
                                      ...optCell(monthKey === k),
                                      padding: "0 8px",
                                      border: `1px solid ${
                                        monthKey === k ? C.accent : C.line
                                      }`,
                                    }}
                                  >
                                    {monthLabel(k)}
                                  </button>
                                ))}
                              </div>
                              <button
                                onClick={() => setExactOpen((o) => !o)}
                                aria-expanded={exactOpen}
                                style={exactToggle}
                              >
                                <span style={{ color: C.accent, width: 10 }}>
                                  {exactOpen ? "–" : "+"}
                                </span>
                                Exact dates
                              </button>
                              {exactOpen && (
                                <div
                                  style={{
                                    display: "flex",
                                    alignItems: "center",
                                    gap: 8,
                                    flexWrap: "wrap",
                                  }}
                                >
                                  <input
                                    type="date"
                                    value={dateFilter.from}
                                    onChange={(e) =>
                                      setDateFilter((d) => ({
                                        ...d,
                                        from: e.target.value,
                                      }))
                                    }
                                    style={dateInput}
                                    aria-label="From date"
                                  />
                                  <span style={{ color: C.inkSoft }}>–</span>
                                  <input
                                    type="date"
                                    value={dateFilter.to}
                                    onChange={(e) =>
                                      setDateFilter((d) => ({
                                        ...d,
                                        to: e.target.value,
                                      }))
                                    }
                                    style={dateInput}
                                    aria-label="To date"
                                  />
                                </div>
                              )}
                            </>
                          )}
                        </div>
                        {/* a stamp belongs to a package, so Tally has no such row,
                            and with none stamped there is nothing to filter */}
                        {view === "packages" && stampedCount > 0 && (
                          <LedgerRow
                            label="Stamped"
                            sub="Only stamped packages"
                            value={`${showStamped ? "●" : "○"} ${stampedCount}`}
                            accent={showStamped ? undefined : C.inkSoft}
                            onClick={() => setShowStamped((s) => !s)}
                            pressed={showStamped}
                          />
                        )}
                      </div>
                    </div>
                  </div>
                  <span className="mdl-tail" aria-hidden="true" />
                </>
              )}
              <div className="mdl-pill" role="search">
                <svg viewBox="0 0 24 24" aria-hidden="true">
                  <circle cx="11" cy="11" r="6.5" />
                  <path d="M16 16l4.5 4.5" />
                </svg>
                <input
                  value={query}
                  onChange={(e) => setQuery(e.target.value)}
                  placeholder="Find card, set, seller, order"
                  aria-label="Search cards, sets, sellers and order ids"
                  /* 16px or focusing it zooms the page on iOS */
                  style={{ fontSize: 16 }}
                />
              </div>
            </div>
          </>
        )}

        {/* The one thing sync says on a working screen, and the way into the Sync
            group on the Ledger tab. Advisory manila, never red: being unbacked-up
            is a state to fix, not a loss that has happened. It shows only when
            something is wrong (ledger-tab-holds-options). */}
        {view !== "ledger" && !!syncBroken && (
          <section style={{ marginBottom: 16 }}>
            <div style={RULE} />
            <button
              className="mdl-adv"
              aria-expanded={syncOpen}
              onClick={() => {
                setHistoryOpen(false);
                setSyncOpen(true);
                leaveFor("ledger");
              }}
              style={{
                display: "block",
                width: "100%",
                textAlign: "left",
                fontFamily: cochin,
                fontSize: 13.5,
                lineHeight: 1.4,
                padding: "8px 8px 8px",
                border: 0,
                borderTop: `1px solid ${C.line}`,
                background: C.manila,
                color: C.manilaInk,
                cursor: "pointer",
              }}
            >
              {syncSays}
            </button>
            <div style={RULE} />
          </section>
        )}

        {/* The Canceled page (canceled-orders-leave-the-list): a page of the
            Ledger tab, with its own sticky bar in place of the masthead. */}
        {onCanceled && (
          <section aria-label="Canceled orders">
            <div className="mdl-cx-top">
              <button type="button" className="mdl-back" onClick={() => setCanceledOpen(false)}>
                <b aria-hidden="true">‹</b>Ledger
              </button>
              <h2>
                Canceled<span>{canceledCount}</span>
              </h2>
            </div>
            {canceledCount === 0 ? (
              <p
                style={{
                  margin: "24px auto 0",
                  maxWidth: "34ch",
                  textAlign: "center",
                  fontSize: 17,
                  color: C.inkSoft,
                }}
              >
                No canceled orders. An order shows here when its import marks it canceled.
              </p>
            ) : (
              <>
                <div
                  style={{
                    fontFamily: mono,
                    fontSize: 11,
                    letterSpacing: "0.14em",
                    textTransform: "uppercase",
                    color: C.inkSoft,
                    marginBottom: 12,
                  }}
                >
                  {`${canceledCount} line${canceledCount === 1 ? "" : "s"} in ${canceledPackages.length} order${
                    canceledPackages.length === 1 ? "" : "s"
                  }, for cross-checking refunds`}
                </div>
                <div style={{ display: "flex", flexDirection: "column", gap: 8 }}>
                  {canceledPackages.map((p) => (
                    <div
                      key={p.gk}
                      style={{
                        border: `1px dashed ${C.inkSoft}`,
                        borderRadius: 8,
                        padding: "8px 12px",
                        opacity: 0.85,
                      }}
                    >
                      <div
                        style={{
                          display: "flex",
                          alignItems: "center",
                          gap: 8,
                          marginBottom: 4,
                        }}
                      >
                        <div style={{ flex: 1, minWidth: 0 }}>
                          <div
                            style={{
                              fontWeight: 700,
                              fontSize: 14,
                              color: C.inkSoft,
                              overflow: "hidden",
                              textOverflow: "ellipsis",
                              whiteSpace: "nowrap",
                            }}
                          >
                            {p.seller}
                          </div>
                          <div
                            style={{
                              fontFamily: mono,
                              fontSize: 10.5,
                              color: C.inkSoft,
                              overflow: "hidden",
                              textOverflow: "ellipsis",
                              whiteSpace: "nowrap",
                            }}
                            title={p.orderId}
                          >
                            {p.date && `${p.date} · `}
                            {p.orderId}
                          </div>
                        </div>
                        <span
                          style={{
                            fontFamily: mono,
                            fontSize: 10,
                            fontWeight: 700,
                            letterSpacing: "0.1em",
                            color: C.red,
                            border: `1.5px solid ${C.red}`,
                            borderRadius: 4,
                            padding: "0 8px",
                            flexShrink: 0,
                          }}
                        >
                          CANCELED
                        </span>
                      </div>
                      {p.items.map((it) => (
                        <div
                          key={it.key}
                          style={{
                            display: "flex",
                            gap: 8,
                            alignItems: "baseline",
                            fontSize: 12.5,
                            color: C.inkSoft,
                            padding: "4px 0",
                          }}
                        >
                          <span style={{ flex: 1, minWidth: 0 }}>
                            {it.qty > 1 ? `×${it.qty} ` : ""}
                            {it.name}
                          </span>
                          <span
                            style={{ fontFamily: mono, fontSize: 11.5, flexShrink: 0 }}
                          >
                            ${(it.price * it.qty).toFixed(2)}
                          </span>
                        </div>
                      ))}
                    </div>
                  ))}
                </div>
              </>
            )}
          </section>
        )}

        {view === "ledger" && !canceledOpen && (
          <section style={{ marginBottom: 16 }} aria-label="Ledger options">
            <h2 className="mdl-lh">Ledger</h2>
            {items.length > 0 && (
              <div className="mdl-lcard" style={{ marginTop: 16 }}>
                <LedgerRow
                  label="Canceled"
                  sub="Kept for cross-checking refunds"
                  value={String(canceledCount)}
                  big
                  onClick={() => setCanceledOpen(true)}
                />
              </div>
            )}

            <div className="mdl-lg">Data</div>
            <div className="mdl-lcard">
              {(window.remote || window.sync) && (
                <LedgerRow
                  label="Sync"
                  sub={syncOpen && !syncBroken ? syncSays : syncSays.replace(/ — tap.*$/, "")}
                  value={
                    workerKeySet === false
                      ? "Set up"
                      : !syncBroken
                      ? "On"
                      : syncBroken === "sync-key"
                      ? "Set up"
                      : "Check"
                  }
                  accent={syncBroken ? C.manilaInk : undefined}
                  expanded={syncOpen}
                  onClick={() => {
                    setHistoryOpen(false);
                    setRecentOpen(false);
                    setSyncOpen((o) => !o);
                  }}
                />
              )}
              {syncOpen && (window.remote || window.sync) && (
                /* The Sync group holds the server status, the device key paste
                   box and the last sync time, and no GitHub control (owner
                   ruling 2026-10-12). */
                <div
                  className="mdl-panel"
                  style={{ ...panelWrap, display: "flex", flexDirection: "column", gap: 8 }}
                >
                  {photoSync && (
                    <div
                      style={{
                        fontFamily: mono,
                        fontSize: 10.5,
                        letterSpacing: ".08em",
                        textTransform: "uppercase",
                        color: C.inkSoft,
                      }}
                    >
                      {photoSync.dir === "push" ? "Sending" : "Fetching"} photos{" "}
                      {photoSync.done}/{photoSync.total}
                    </div>
                  )}
                  {photoMsg && (
                    <div
                      style={{
                        padding: "8px 8px",
                        borderRadius: 8,
                        background: C.manila,
                        color: C.manilaInk,
                        fontFamily: cochin,
                        fontSize: 13.5,
                        lineHeight: 1.35,
                      }}
                    >
                      {photoMsg.text}
                    </div>
                  )}
                  <div style={partGrid}>
                    <span style={partLab}>Server</span>
                    <span style={partVal}>{serverStatus}</span>
                    <span style={partLab}>Last sync</span>
                    <span style={partVal}>{lastSyncText}</span>
                    {window.sync && workerKeySet !== null && (
                      <>
                        <span style={partLab}>Sync key</span>
                        <span
                          style={{
                            display: "flex",
                            gap: 8,
                            alignItems: "center",
                            flexWrap: "wrap",
                            minWidth: 0,
                          }}
                        >
                          <Fld style={{ flex: "1 1 140px", minWidth: 0 }}>
                          <input
                            ref={syncKeyInput}
                            type="password"
                            placeholder="paste the sync key"
                            aria-label="Sync key"
                            autoComplete="off"
                            spellCheck={false}
                            autoCapitalize="off"
                            style={keyField}
                          />
                          </Fld>
                          <button onClick={saveSyncKey} style={keySave}>
                            Save sync key
                          </button>
                          {/* always rendered, on its own line, one line tall: the Save
                              button never moves when text arrives */}
                          <span style={{ ...partVal, flexBasis: "100%", minHeight: 17 }}>
                            {syncKeyMsg}
                          </span>
                        </span>
                      </>
                    )}
                  </div>
                </div>
              )}
              {recentShown && (
                <LedgerRow
                  label="Recent"
                  value={(recentOpen ? recentOpenLive : recentLive) ? "Undo a tap" : "Nothing to undo"}
                  expanded={recentOpen}
                  onClick={toggleRecent}
                />
              )}
              {recentShown && recentOpen && (
                <RecentPanel
                  rows={recentFrozen}
                  log={recent}
                  ledger={{ items, received, receivedAt, stamps, envelopes }}
                  onUndo={undoRecent}
                />
              )}
              {(!!window.versions || !!window.remote) && (
                <LedgerRow
                  label="History"
                  value="Saved versions"
                  expanded={historyOpen}
                  onClick={() => {
                    /* closes Sync: both panels are tall, and stacked they push
                       the options off the screen */
                    setSyncOpen(false);
                    setRecentOpen(false);
                    setVersionMsg(null);
                    setVersionMsgAt(null);
                    setHistoryOpen((o) => !o);
                  }}
                />
              )}
              {historyOpen && (
                /* The same surface and the same parts as the sort and Sync
                   disclosures: an option grid of actions over a list built from
                   the head cells' label-and-value pair. Nothing here is a
                   rounded box. */
                <div
                  className="mdl-panel"
                  style={{
                    ...panelWrap,
                    display: "flex",
                    flexDirection: "column",
                    gap: 8,
                  }}
                >
                  {versionsDown && (
                    <div
                      style={{
                        fontFamily: cochin,
                        fontSize: 13.5,
                        lineHeight: 1.4,
                        padding: "8px 8px",
                        background: C.manila,
                        color: C.manilaInk,
                      }}
                    >
                      {versionsDown}
                    </div>
                  )}
                  {versionList.length === 0 && !versionsDown && (
                    <div style={{ ...partVal, marginTop: 0 }}>
                      No versions saved on this device yet.
                    </div>
                  )}
                  {versionList.map((v) => {
                    const open = openVersion === v.id;
                    const dLines = v.lines - items.length;
                    const dChecked = v.checked - checkedTotal;
                    const delta = (n, word) =>
                      n === 0
                        ? null
                        : `${n > 0 ? "+" : "\u2212"}${Math.abs(n)} ${word}`;
                    const diff = [
                      delta(dLines, "lines"),
                      delta(dChecked, "checked"),
                    ]
                      .filter(Boolean)
                      .join(" \u00b7 ");
                    return (
                      <div key={v.id} style={verRow}>
                        <button
                          onClick={() => setOpenVersion(open ? null : v.id)}
                          aria-expanded={open}
                          style={verHead}
                        >
                          <span style={verWhen}>{versionWhen(v.at)}</span>
                          <span
                            style={{
                              ...cellValText,
                              fontFamily: cochin,
                              fontSize: 14,
                              color: v.kind === "milestone" ? C.ink : C.inkSoft,
                            }}
                          >
                            {v.label}
                          </span>
                          <span style={verFig}>
                            {v.lines}/{v.checked}
                          </span>
                        </button>
                        {open && (
                          <div style={{ marginTop: 8 }}>
                            <div
                              style={{ ...partVal, marginBottom: 8 }}
                            >
                              {v.lines} lines, {v.checked} checked in
                              {diff
                                ? ` \u2014 ${diff} against now`
                                : " \u2014 same as now"}
                              .
                            </div>
                            <div style={{ display: "flex", gap: 8 }}>
                              {confirmRestore === v.id && (
                                <button
                                  autoFocus
                                  onClick={disarm}
                                  style={{ ...restoreCell(false), color: C.ink, background: C.card, border: `1px solid ${C.line}` }}
                                >
                                  Cancel
                                </button>
                              )}
                              <button
                                onClick={() => restoreVersion(v.id)}
                                style={{ ...restoreCell(confirmRestore === v.id), flex: 1 }}
                              >
                                {confirmRestore === v.id
                                  ? `Tap again to replace ${cardsOf(ledgerCards)}`
                                  : "Restore this version"}
                              </button>
                            </div>
                            {versionMsg && versionMsgAt === v.id && versionMsgBox}
                          </div>
                        )}
                      </div>
                    );
                  })}
                  {(olderVersions || []).map((v) => {
                    const open = openVersion === v.sha;
                    return (
                      <div key={v.sha} style={verRow}>
                        <button
                          onClick={() => setOpenVersion(open ? null : v.sha)}
                          aria-expanded={open}
                          style={verHead}
                        >
                          <span style={verWhen}>{versionWhen(v.at)}</span>
                          <span
                            style={{
                              ...cellValText,
                              fontFamily: cochin,
                              fontSize: 14,
                              color: C.inkSoft,
                            }}
                          >
                            {v.message.split("\n")[0]}
                          </span>
                        </button>
                        {open && (
                          <div style={{ marginTop: 8 }}>
                            <div style={{ display: "flex", gap: 8 }}>
                              {confirmRestore === v.sha && (
                                <button
                                  autoFocus
                                  onClick={disarm}
                                  style={{ ...restoreCell(false), color: C.ink, background: C.card, border: `1px solid ${C.line}` }}
                                >
                                  Cancel
                                </button>
                              )}
                              <button
                                onClick={() => restoreOlder(v.sha)}
                                style={{ ...restoreCell(confirmRestore === v.sha), flex: 1 }}
                              >
                                {confirmRestore === v.sha
                                  ? `Tap again to replace ${cardsOf(ledgerCards)}`
                                  : "Restore this version"}
                              </button>
                            </div>
                            {versionMsg && versionMsgAt === v.sha && versionMsgBox}
                          </div>
                        )}
                      </div>
                    );
                  })}
                  {window.remote &&
                    typeof window.remote.listVersions === "function" &&
                    olderVersions === null && (
                      <div style={{ display: "flex", flexDirection: "column", gap: 8, alignItems: "flex-start" }}>
                        <button
                          onClick={loadOlder}
                          disabled={olderBusy}
                          style={linkBtn}
                        >
                          {olderBusy ? "Looking…" : "Load older versions"}
                        </button>
                        {versionMsg && versionMsgAt === "older" && versionMsgBox}
                      </div>
                    )}
                  {olderVersions?.length === 0 && (
                    <div style={partVal}>
                      Nothing older has been backed up yet.
                    </div>
                  )}
                  <div style={partGrid}>
                    <span style={partLab}>Stored</span>
                    <span style={partVal}>
                      {versionList.length} version
                      {versionList.length === 1 ? "" : "s"} ·{" "}
                      {(() => {
                        const kb =
                          versionList.reduce((n, v) => n + (v.bytes || 0), 0) /
                          1024;
                        return kb >= 1024
                          ? `${Math.round(kb / 102.4) / 10} MB`
                          : `${Math.round(kb)} kB`;
                      })()}{" "}
                      on this device
                    </span>
                  </div>
                </div>
              )}
              <LedgerRow
                label="Re-import CSV"
                value="Merges"
                expanded={showUpload || (items.length === 0 && liveEnvelopes.length === 0)}
                onClick={() => setShowUpload((s) => !s)}
              />
              {backupActions.map((a) => (
                <LedgerRow key={a.key} label={a.label} onClick={a.onClick} disabled={a.disabled} />
              ))}
              {versionMsg && !versionMsgAt && (
                <div style={{ padding: "0 16px 12px" }}>{versionMsgBox}</div>
              )}
            </div>

            {(showUpload || (items.length === 0 && liveEnvelopes.length === 0)) && (
              <div style={{ marginTop: 12 }}>
                <UploadZone
                  onFile={handleFile}
                  error={uploadErr}
                  replacing={items.length > 0}
                />
              </div>
            )}

            {/* Reset arms in place, in its own box, last
                (armed-reset-takes-the-row). Cancel sits after it, so the label
                never moves. Cancel takes first focus. It
                shows on an empty ledger too (recovery-control-not-state-gated). */}
            <div className="mdl-lcard mdl-reset" style={{ marginTop: 20 }}>
              <button
                onClick={resetAll}
                className={confirmReset ? "mdl-act armed" : "mdl-act danger"}
              >
                <span>
                  {confirmReset
                    ? `Tap again to clear ${cardsOf(ledgerCards + envelopeCards)}`
                    : "Reset"}
                </span>
              </button>
              {confirmReset && (
                <button autoFocus onClick={disarm} className="mdl-act cancel">
                  <span>Cancel</span>
                </button>
              )}
            </div>
          </section>
        )}

        {/* On the working screens the zone is up unprompted only on a
            genuinely empty ledger (no items and no pending envelope). The
            Ledger tab holds its own copy under Re-import CSV. */}
        {view !== "ledger" &&
          items.length === 0 &&
          liveEnvelopes.length === 0 && (
          <div style={{ marginBottom: 20 }}>
            <UploadZone
              onFile={handleFile}
              error={uploadErr}
              replacing={items.length > 0}
            />
          </div>
        )}

        {damaged && (
          <Notice>
            Your saved ledger is damaged and was not loaded. Nothing has been
            changed or sent. Open History to restore a saved version, or use
            Backup to keep a copy of what is saved.
          </Notice>
        )}

        {mended && <Notice onDismiss={() => setMended("")}>{mended}</Notice>}

        {importMsg && (
          <Notice onDismiss={() => setImportMsg("")}>{importMsg}</Notice>
        )}

        {view === "mystery" && (
          <div style={{ display: "flex", flexDirection: "column", gap: 12 }}>
            {composing === "new" ? (
              <EnvelopeComposer
                suggestions={outstandingNames}
                target="new"
                draftRef={composerDraft}
                onSave={saveEnvelope}
                onCancel={() => setComposing(null)}
              />
            ) : (
              <button
                onClick={() => setComposing("new")}
                style={{
                  fontFamily: cochin,
                  fontWeight: 700,
                  fontSize: 15,
                  background: C.ink,
                  color: C.card,
                  border: "none",
                  borderRadius: 8,
                  padding: "12px 20px",
                  cursor: "pointer",
                }}
              >
                + Record an envelope
              </button>
            )}

            {liveEnvelopes.map((env, i) => (
              <React.Fragment key={env.id}>
                {undo && undo.index === i && (
                  <Notice
                    actionLabel="Undo"
                    onAction={undoAssign}
                    onDismiss={() => setUndo(null)}
                  >
                    {`Checked in ${undo.matchedQty} card${
                      undo.matchedQty === 1 ? "" : "s"
                    } against ${undo.pkgLabel}.`}
                    {undo.leftoverQty > 0 &&
                      ` ${undo.leftoverQty} card${
                        undo.leftoverQty === 1 ? "" : "s"
                      } still in the envelope.`}
                    {undo.outOfRange &&
                      " That order is outside your date filter, so it won't show in the other views."}
                  </Notice>
                )}
                {composing === env.id ? (
                  <EnvelopeComposer
                    initial={env}
                    suggestions={outstandingNames}
                    target={env.id}
                    draftRef={composerDraft}
                    onSave={saveEnvelope}
                    onCancel={() => setComposing(null)}
                  />
                ) : (
                  <EnvelopeCard
                    env={env}
                    ranked={
                      envelopeCandidates.get(env.id) || {
                        list: [],
                        tied: 0,
                        explainable: new Set(),
                      }
                    }
                    onAssign={assignEnvelope}
                    onDiscard={discardEnvelope}
                    onEdit={setComposing}
                    photoEpoch={photoEpoch}
                    lostPhotos={lostPhotos}
                  />
                )}
              </React.Fragment>
            ))}

            {/* the pile emptied out from under it — still needs somewhere to go */}
            {undo && undo.index >= liveEnvelopes.length && (
              <Notice
                actionLabel="Undo"
                onAction={undoAssign}
                onDismiss={() => setUndo(null)}
              >
                {`Checked in ${undo.matchedQty} card${
                  undo.matchedQty === 1 ? "" : "s"
                } against ${undo.pkgLabel}.`}
                {undo.outOfRange &&
                  " That order is outside your date filter, so it won't show in the other views."}
              </Notice>
            )}

            {liveEnvelopes.length === 0 && composing !== "new" && (
              <div
                style={{
                  textAlign: "center",
                  color: C.inkSoft,
                  fontSize: 14,
                  padding: "28px 8px",
                  lineHeight: 1.5,
                }}
              >
                Nothing waiting: record a package here when you can’t tell who
                sent it.
              </div>
            )}

            {photoCount > 0 && (
              <div
                style={{
                  fontFamily: mono,
                  fontSize: 10.5,
                  color: C.inkSoft,
                  textAlign: "center",
                  paddingTop: 4,
                }}
              >
                {photoCount} photo{photoCount === 1 ? "" : "s"}
                {/* ids and blobs are the same number right up until a pull
                    keeps an id whose bytes are still on GitHub, and then
                    "7 photos stored" would be a claim about a device holding
                    none of them */}
                {photosHere != null && photosHere !== photoCount
                  ? ` · ${photosHere} on this device`
                  : " stored"}
                {photoUsage?.quota
                  ? ` · ${bytes(photoUsage.used)} of ${bytes(
                      photoUsage.quota
                    )} used on this device`
                  : ""}
              </div>
            )}
          </div>
        )}

        {/* Packages / items */}
        {listView && (
        <div style={{ display: "flex", flexDirection: "column", gap: 12 }}>
          {view === "items"
            ? visibleItems.map((g) => (
                <ItemTotalRow
                  key={g.name}
                  item={g}
                  received={received}
                  onSet={setCount}
                  onBulk={bulkSet}
                  onOpenOrder={openOrder}
                  stampedGks={stampedGks}
                />
              ))
            : visible.map((pkg) => (
                <PackageCard
                  key={pkg.gk}
                  pkg={pkg}
                  received={received}
                  onSet={setCount}
                  onBulk={bulkSet}
                  hiddenByFilters={pkg.hiddenByFilters}
                  revealed={revealed.has(pkg.gk)}
                  onToggleReveal={toggleReveal}
                  innerRef={pkg.gk === jumpGk ? jumpRef : null}
                  stamp={stamps[pkg.gk]}
                  onStamp={setStamp}
                />
              ))}
          {items.length > 0 &&
            (view === "items" ? visibleItems.length : visible.length) === 0 && (
            <div
              style={{
                textAlign: "center",
                color: C.inkSoft,
                fontSize: 14,
                padding: "32px 0",
              }}
            >
              {hideDone && !query
                ? "Everything here has been checked in."
                : view === "items"
                ? "No items match that search."
                : "No cards match that search."}
              {query && (
                <div style={{ marginTop: 8 }}>
                  <button onClick={() => setQuery("")} style={linkBtn}>
                    Clear search
                  </button>
                </div>
              )}
            </div>
          )}
        </div>
        )}
      </div>
    </div>
  );
}
