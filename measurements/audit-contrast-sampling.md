# How the audit judges contrast

**Status:** measured 2026-11-29, iPhone 18 Pro simulator, iOS 27.2 build 24B8117, locally and on CI.

Apple's `performAccessibilityAudit` judges contrast from pixels, not from colours in the code. This record holds the rule, read from `AccessibilityAudit.framework` in the iOS 27.2 simulator runtime (build 24B8117), and the figures measured against it on 2026-11-29. A new iOS runtime dates it.

Measured for the owner's ask `fb-2348-2`, written on waiting item 134 (2026-11-28 23:48 CST), word for word: "WE've been having contrast fail/flags on this repo for tons of the prs in the past month -- something thorough needs revisiting and corrected bc these one off exceptoins are tiresome"

## The rule

1. A call takes one screenshot when it starts.
2. The app names the text elements to check. Each element's box is cropped from that screenshot at the frame read later in the same call.
3. Five pixel rows around the middle of the crop are read, across the middle three quarters of its width.
4. The two most frequent exact colours give the ratio. At 4.5 or more it passes. From 3.1 it "nearly passes" for text under 18 pt. Below that it fails.
5. Nothing asks whether the element is on screen or covered. A covered box is judged on whatever covers it.

## Why one call misread

In one call with every check type, the text-size checks move the screen after the screenshot is taken. The multi-line text boxes (Tally search, Orphaned card name and note, stamp note) went from 36.7 pt to 52 pt tall, and the content around them moved by up to 8 pt. A call with `.textClipped` alone moved the screen; calls with contrast, element detection, hit region, element description or trait alone moved nothing.

An offline copy of the rule, on the iPhone 18 Pro simulator, one launch per screen:

| flagged box | old screenshot, new frame | later screenshot, same frame |
|---|---|---|
| "Most missing" sort label | 0.00 (one colour) | 4.64 |
| Tally meta lines | 0.00 | 5.24 |
| Tally "left" lines | 0.00 to 2.44 | 5.48 |
| bulk row "0/2" | 1.16 | 12.17 |
| done line detail | 1.16 | 4.51 |

Boxes under the glass tab bar read 1.01: two near shades of the glass.

## Two calls

`auditContrastFirst` (`native/ManifestUITests/AuditSkippingTabBarUITests.swift`) runs contrast and element detection first, in a call of their own, then every other type. No type is left out.

## On CI

The `pro-ui` jobs, with up to two tries for a failed test.

| run | code | result |
| --- | --- | --- |
| 46236083147 (CI run for measurement 63437d36 (Rebuild the records page)) | `63437d36` (records page rebuild, measurement page), one call | the truncated-meta Tally audit and the Tally bulk-row audit failed 2 of 2, on "Most missing" and "0/2" |
| 46242977295 (CI run, measurement-only audits, head 26390562) | `26390562` (measurement-only commit, audits on CI), two calls, the pull-request skip list switched off | the Tally masthead, shell, rows, truncated-meta and bulk-row audits and the stamp editor audit passed. The ready Orphaned composer audit failed 2 of 2. The armed stamp audit failed one try of two |
| 46247164626 (pro-ui-c CI run for measurement d8ffaffa (Revert "Measurement only, revert before merge: run the known-red audits on CI")) | `d8ffaffa` (revert of the measurement commit), two calls | the truncated-meta, open-row and bulk-row Tally audits passed |

The Orphaned failure is a different cause. A local screenshot of the failing screen shows Save, Cancel and "1 card" under the keyboard (debt `orphaned-composer-contrast`). The armed stamp audit has its own cause: its ask lapses while the audit runs (debt `native-armed-audit-misses-ask`). Its one failed try in run 46242977295 came earlier, when the ask did not come up.

## How to re-measure

On the iPhone 18 Pro simulator, audit the seeded Tally screen once with one call and once as the two calls, on a fresh launch each. Log each finding with its frame. Save a screenshot before and after each call. Compare the element frames of the two screenshots: the first call of the two-call form must move none.

## Reader

`testThePixelChecksRunFirstInACallOfTheirOwn` holds the two-call order. No test reads the figures above.
