// Decision armed-reset-takes-the-row: Cancel takes VoiceOver focus when a native ask arms. XCUITest
// cannot read that focus, so this reads the app's source. Run: npm run test:ask-focus.
import { readFileSync } from "node:fs";
import { swiftCode } from "./swift-code.mjs";
import { failLine } from "./fail-line.mjs";

const read = (f) => swiftCode(readFileSync(new URL(`../native/Manifest/${f}`, import.meta.url), "utf8"));
// Each Cancel of an ask, by the code that draws its button, and the call that must follow it.
const ASKS = [
  ["StampViews.swift", /accessibilityIdentifier\(cancelID\)\s*\.takesFirstFocus\(armed: true\)/g, 1],
  ["OrphanedView.swift", /armed = false \}[^\n]*\.takesFirstFocus\(armed: true\)/g, 1],
  ["LedgerTab.swift", /accessibilityIdentifier\(cancelID\)\s*\.takesFirstFocus\(armed: (true|armed)\)/g, 2],
];
let failed = 0;
for (const [file, call, want] of ASKS) {
  const got = (read(file).match(call) || []).length;
  if (got !== want) failed++;
  console.log(`${got === want ? "ok  " : "FAIL"} ${file}: ${got} of ${want} ask Cancels take first focus`);
}
if (failed) {
  console.log(failLine(failed, ASKS.length));
  process.exitCode = 1;
} else console.log("native-ask-focus: all green");
