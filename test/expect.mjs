// The case helper of the node suites that need no jsdom: one line per case, and the FAIL summary that the
// mutation report counts (fail-line.mjs). A case that throws is a failed case, so one break never hides the rest.
import { failLine } from "./fail-line.mjs";

let failures = 0;
let checks = 0;

export function expect(label, cond, detail = "") {
  checks++;
  if (!cond) failures++;
  console.log(cond ? `ok   ${label}` : `FAIL ${label}${detail ? `\n     ${detail}` : ""}`);
}

export async function check(label, run) {
  try {
    const bad = await run();
    expect(label, !bad, bad);
  } catch (e) {
    expect(label, false, String(e?.stack ?? e));
  }
}

export const skip = (label, why) => console.log(`skip ${label}: ${why}`);

// A suite the mutation report reads passes its own failLine call (fail-line.test.mjs, B1).
export function done(line = failLine) {
  if (failures) {
    console.log(line(failures, checks));
    process.exit(1);
  }
  console.log("all green");
}
