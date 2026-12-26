# A CSV import shows a summary

A CSV import works by drag and drop, or by the file picker. The import merges into the ledger. Then the app shows a summary notice.

**Holds while:** `src/app.jsx` writes "Imported N lines across your orders." after a CSV import.

**Pinned in part by:** test/app.test.mjs 29.1 and 57.1 ("Imported N lines") and 57.25 (the rename count). No case reads the status update count.

The merge rules sit in `imports-merge-never-replace`. The summary states how many lines the import read. A re-import that refreshed `tracking` or renamed stored lines adds how many of each.

## See also

- `imports-merge-never-replace` — the merge rule that every import follows.
- `parser-filters` — which rows the import keeps.
- `orderwand-csv` — the CSV schema and quirks the import reads.
