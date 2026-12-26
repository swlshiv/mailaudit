# Records hold current text only

A record states what is true now, in the fewest words. When a ruling changes, the record is rewritten in place, and git keeps the old text. Records used to carry their original CLAUDE.md wording in a fence. The lint skipped that text, so it was never checked, and a reader had to tell old wording from current. The owner ruled the fences out on 2026-10-10. A retired record carries an undated `**Status:** retired.` line after its H1, and its first sentence says what is true now (owner, 2026-11-04, Cockpit item 191 b: retire the GitHub-token records).

Five index bullets are bare slugs, because each one's record already holds the fact its gloss stated. check-records claim 5 needs an index bullet for every record, so each slug stays in the index.

Source: owner ruling `120 b` (process-only), PR 403 (the secret-rule prune).

Kind: process

Home: docs/decisions/records-hold-current-text-only.md

**Holds while:** `check-records.mjs` parses the fences in every record, and no record under `docs/decisions/` keeps a fenced CLAUDE.md quote.

**No check:** Whether a record holds only current text is judged on review. A check would have to compare each record with its history.

## Kind lines

The owner ruled on 2026-10-14 that each ruling declares its kind, on a line of its own. A mailaudit decision record is its own plan. A build record carries "Kind: build" and one "Plan:" line for each platform: web, native or worker. The Plan line points at a heading in that same record. That section says what to build. A process record carries "Kind: process" and a "Home:" line. The Home line names a rule id or a path where the ruling lives. This record is the home of its own ruling, so its Home line names this file. Each record gains these lines on its next touch. The lint checks decision records only.

## See also

- `main-moves-only-by-pr` — the other ruling from the same review.
