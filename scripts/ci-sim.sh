#!/usr/bin/env bash
# The simulator steps of the duo-ui workflow, one home for its five jobs (duo-ui, pro-ui-a, pro-ui-b, pro-ui-c, pro-ui-d).
# The app-build job of checks.yml uses install-xcodegen too, and boots no simulator.
# Each subcommand prints what it reads, so a red run says why. Only a workflow runs this script.
# Every repo-specific value comes from the env: block of the workflow or job. This script holds none, and a
# subcommand fails when a value it needs is unset or empty.
#
#   run <command words>                 run a command from the env block (BUILD_CMD, DUO_FLAT_CMD ...); fails when it is empty
#   install-xcodegen                    env XCODEGEN_VERSION, XCODEGEN_SHA256
#   create-sim <device name>            pick the newest iOS runtime that supports the device type, create, boot, wait until it answers;
#                                       sets SIM_UDID and SIM_RUNTIME in GITHUB_ENV
#   fetch-hinge                         hinge clone pinned at env HINGE_SHA; sets HINGE in GITHUB_ENV
#   pose flat|closed|laptop|tall        fold and turn the simulator with hinge
#   duo-counts                          the expected test counts of this job's Duo passes; sets DUO_FLAT_EXPECTED, DUO_CLOSED_EXPECTED,
#                                       DUO_STACKED_EXPECTED. env UI_TEST_DIR, DUO_CLASSES_FILE, DUO_CLASSES_VAR, DUO_CLOSED_LIST_CMD,
#                                       DUO_PART_LIST_CMD, DUO_PART, DUO_PARTS
#   check-results <bundle> <label> exact:<n>|nonzero
#                                       read the executed count and the retried tests from an xcresult; fail on a wrong count
#   export <bundle> <dir>               export the bundle's attachments (screenshots)
#   summary-head <title>                the run's facts for the step summary
set -euo pipefail

if [[ "${GITHUB_ACTIONS:-}" != true ]]; then
  echo "ci-sim: refusing to run outside GitHub Actions. The Mac's simulators go through sim-test and the gatekeeper." >&2
  exit 2
fi

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK="${RUNNER_TEMP:?RUNNER_TEMP is not set}/ci-sim"
# hinge (MIT) folds the iPhone Duo simulator. The pin is HINGE_SHA in the workflow's env block.
HINGE_REPO="https://github.com/artemnovichkov/hinge"
mkdir -p "$WORK"

die() { echo "ci-sim: $*" >&2; exit 1; }
summary() { echo "$*" >> "${GITHUB_STEP_SUMMARY:-/dev/null}"; }

# run_cmd <command words>: the command an env value names. An unset value reaches here as no words, and that fails.
run_cmd() {
  (( $# > 0 )) || die "run: no command given (is the env value unset or empty?)"
  "$@"
}

install_xcodegen() {
  : "${XCODEGEN_VERSION:?XCODEGEN_VERSION is not set}" "${XCODEGEN_SHA256:?XCODEGEN_SHA256 is not set}"
  local dl="$WORK/xcodegen-download" got
  mkdir -p "$dl"
  curl -fsSL -o "$dl/xcodegen.zip" "https://github.com/yonaskolb/XcodeGen/releases/download/${XCODEGEN_VERSION}/xcodegen.zip"
  got=$(shasum -a 256 "$dl/xcodegen.zip" | cut -d ' ' -f 1)
  if [[ "$got" != "$XCODEGEN_SHA256" ]]; then
    die "xcodegen ${XCODEGEN_VERSION} zip digest is $got, expected $XCODEGEN_SHA256"
  fi
  unzip -q "$dl/xcodegen.zip" -d "$dl/unpacked"
  # The binary reads ../share/xcodegen, so the unpacked tree stays whole.
  echo "$dl/unpacked/xcodegen/bin" >> "$GITHUB_PATH"
}

# device_type <name>: the identifier of the device type with exactly this name, or nothing.
device_type() {
  python3 -I - "$WORK/devicetypes.json" "$1" <<'PY'
import json, sys
for t in json.load(open(sys.argv[1]))["devicetypes"]:
    if t["name"] == sys.argv[2]:
        print(t["identifier"])
        break
PY
}

# runtime_for <device type id>: the newest available iOS runtime that lists this device type, or nothing.
# A runtime tied to one other device lists only that device, so it never matches (home's PR 586 fixed a mispick).
runtime_for() {
  python3 -I - "$WORK/runtimes.json" "$1" <<'PY'
import json, sys
def version(r):
    return tuple(int(p) for p in r["version"].split(".") if p.isdigit())
runtimes = [
    r for r in json.load(open(sys.argv[1]))["runtimes"]
    if ".SimRuntime.iOS-" in r["identifier"]
    and r.get("isAvailable", True)
    and any(t.get("identifier") == sys.argv[2] for t in r.get("supportedDeviceTypes", []))
]
runtimes.sort(key=version, reverse=True)
if runtimes:
    print(runtimes[0]["identifier"])
PY
}

create_sim() {
  local name="${1:?create-sim: no device name given (is the env value unset or empty?)}" type_id runtime udid
  echo "uname -m: $(uname -m)"
  xcrun simctl list devicetypes -j > "$WORK/devicetypes.json"
  xcrun simctl list runtimes available -j > "$WORK/runtimes.json"
  echo "== device types matching $name"
  xcrun simctl list devicetypes | grep -F -e "$name" || true
  echo "== available runtimes"
  xcrun simctl list runtimes available
  type_id="$(device_type "$name")"
  [[ -n "$type_id" ]] || die "no device type named '$name' on this image"
  runtime="$(runtime_for "$type_id")"
  [[ -n "$runtime" ]] || die "no available iOS runtime supports $type_id"
  echo "device type: $type_id"
  echo "runtime: $runtime"
  udid="$(xcrun simctl create "ci-sim $name" "$type_id" "$runtime")"
  [[ -n "$udid" ]] || die "simctl create printed no UDID"
  echo "simulator: $udid"
  xcrun simctl boot "$udid"
  xcrun simctl bootstatus "$udid" -b
  {
    echo "SIM_UDID=$udid"
    echo "SIM_RUNTIME=$runtime"
  } >> "$GITHUB_ENV"
}

fetch_hinge() {
  : "${HINGE_SHA:?HINGE_SHA is not set}"
  local dir="$WORK/hinge"
  [[ -d "$dir/.git" ]] || git clone --quiet "$HINGE_REPO" "$dir"
  git -C "$dir" checkout --quiet "$HINGE_SHA"
  local bin="$dir/skills/hinge/scripts/hinge"
  [[ -f "$bin" ]] || die "no hinge script at $bin"
  chmod +x "$bin"
  echo "hinge at $(git -C "$dir" rev-parse HEAD): $bin"
  echo "HINGE=$bin" >> "$GITHUB_ENV"
}

# hinge_do <args>: one hinge call. A failure is a warning: its confirm can time out after the move landed, so await_pose decides.
hinge_do() {
  echo "hinge $*"
  "$HINGE" -d "$SIM_UDID" "$@" || echo "ci-sim: warning: hinge $* failed or timed out; reading the pose"
}

# The most reads of one await_pose, a second apart.
POSE_TRIES=60
LAST_READ=""
# A stuck second close in `pose closed` gets this many more rounds before the simulator restarts. A pose that is
# reached at all has been reached at read 1, so a round needs few reads.
CLOSE_ROUNDS=2
ROUND_TRIES=10

# await_pose <angle> <tolerance> <orientation|-> <display> [mode] [reads]: reads hinge's posture until all of them read as
# asked. `-` leaves the orientation unread. LCD is the outer display and LCD-1 the inner. A miss fails the job, but for:
#   soft        a middle step of a pose. A display that never switches is a warning, because the outer screen may not
#               update after the first close.
#   retry       a display that never switches returns 1 and prints nothing, so the caller can try again.
#   round       each miss returns 1, a posture call that fails and an angle never reached included.
#   round-soft  as round, but a display that never switches is a warning, as in soft.
# LAST_READ keeps the last posture hinge answered, for a failure outside this function.
# It reads in a loop because no event covers a pose: simctl gives none, and hinge's `--wait` covers only the display
# switch of a fold, never the orientation, and polls too.
await_pose() {
  local want="$1" tol="$2" turn="$3" screen="$4" mode="${5:-}" tries="${6:-$POSE_TRIES}" i out="" angle orientation display posed
  for ((i = 1; i <= tries; i++)); do
    posed=0
    if out="$("$HINGE" -d "$SIM_UDID" posture --json)"; then
      LAST_READ="$out"
      angle="$(sed -n 's/.*"angle": \([^,}]*\).*/\1/p' <<<"$out")"
      orientation="$(sed -n 's/.*"orientation": "\([^"]*\)".*/\1/p' <<<"$out")"
      display="$(sed -n 's/.*"activeDisplay": "\([^"]*\)".*/\1/p' <<<"$out")"
      if [[ "$angle" =~ $DUO_FOLD_ANGLE_RE ]] && [[ "$turn" == - || "$orientation" == "$turn" ]] &&
        awk -v a="$angle" -v t="$want" -v tol="$tol" 'BEGIN { d = a - t; if (d < 0) d = -d; exit (d <= tol) ? 0 : 1 }'; then
        posed=1
        if [[ "$display" == "$screen" ]]; then
          echo "pose reads angle $angle, orientation $orientation, display $display (read $i)"
          return 0
        fi
      fi
    fi
    sleep 1
  done
  if [[ "${posed:-0}" == 1 && "$mode" == *soft ]]; then
    echo "ci-sim: warning: the display did not switch to $screen after $tries reads"
    return 0
  fi
  if [[ "$mode" == round* || ( "$mode" == retry && "${posed:-0}" == 1 ) ]]; then return 1; fi
  die "pose not reached after $tries reads: asked angle $want, orientation $turn, display $screen; last read: ${out:-none}"
}

# reopen_close <tolerance> <open mode> <close mode> [reads]: opens, then closes. The modes are await_pose's.
reopen_close() {
  local tries="${4:-$POSE_TRIES}"
  hinge_do open; await_pose 180 "$1" - LCD-1 "$2" "$tries" || return 1
  hinge_do close; await_pose 0 "$1" - LCD "$3" "$tries"
}

# restart_sim: shuts the job's simulator down and boots it again. A step that fails ends the job with the last read.
restart_sim() {
  xcrun simctl shutdown "$SIM_UDID" && xcrun simctl boot "$SIM_UDID" && xcrun simctl bootstatus "$SIM_UDID" -b ||
    die "simulator $SIM_UDID did not restart; last read: ${LAST_READ:-none}"
}

# pose_closed <tolerance>: the outer screen may not update after the first close, so close, open and close again.
# The second close can stick too. Then open and close a few more times, then restart the simulator once. After the
# first stuck close, only the last close after the restart can fail the job on a pose. Each retry prints one warning
# line, so a reader can count them in the logs.
pose_closed() {
  local tol="$1" round
  hinge_do close; await_pose 0 "$tol" - LCD soft
  reopen_close "$tol" soft retry && return 0
  for ((round = 1; round <= CLOSE_ROUNDS; round++)); do
    echo "ci-sim: warning: the display stayed off LCD; retry $round of $CLOSE_ROUNDS: open and close again"
    reopen_close "$tol" round-soft round "$ROUND_TRIES" && return 0
  done
  echo "ci-sim: warning: the display stayed off LCD; restarting simulator $SIM_UDID"
  restart_sim
  hinge_do close; await_pose 0 "$tol" - LCD round-soft || true
  hinge_do open; await_pose 180 "$tol" - LCD-1 round-soft || true
  hinge_do close; await_pose 0 "$tol" - LCD
}

pose() {
  : "${HINGE:?}" "${SIM_UDID:?}" "${RUNNER_WORKSPACE:?}"
  # The angle's tolerances and pattern have their home in claude-settings bin/duo-fold, which the runner holds with its actions.
  local fold="${RUNNER_WORKSPACE%/*}/_actions/swlshiv/claude-settings/stable/bin/duo-fold"
  [[ -f "$fold" ]] || die "no duo-fold at $fold"
  # shellcheck source=/dev/null
  source "$fold"
  local tol="$DUO_FOLD_TOLERANCE" half="$DUO_FOLD_HALF_TOLERANCE"
  case "$1" in
    flat) hinge_do open; await_pose 180 "$tol" - LCD-1 ;;
    closed) pose_closed "$tol" ;;
    # Both stacked poses need a tall window (669 x 951) with the fold across it, which `orient landscape-left` gives.
    laptop) hinge_do half; await_pose 90 "$half" - LCD-1 soft; hinge_do orient landscape-left; await_pose 90 "$half" landscape-left LCD-1 ;;
    tall) hinge_do open; await_pose 180 "$tol" - LCD-1 soft; hinge_do orient landscape-left; await_pose 180 "$tol" landscape-left LCD-1 ;;
    *) die "unknown pose: $1" ;;
  esac
  hinge_do posture || true
  hinge_do get || true
  # Both displays, for the reader who wants to see the pose. The tests do not use these files.
  mkdir -p "$ROOT/out/pose"
  xcrun simctl io "$SIM_UDID" screenshot --display=LCD "$ROOT/out/pose/$1-outer.png" || true
  xcrun simctl io "$SIM_UDID" screenshot --display=LCD-1 "$ROOT/out/pose/$1-inner.png" || true
}

# duo_counts: the expected executed counts of this job's passes, from the ids make selects for it. Prints each id.
duo_counts() {
  : "${UI_TEST_DIR:?UI_TEST_DIR is not set}" "${DUO_CLASSES_FILE:?DUO_CLASSES_FILE is not set}"
  : "${DUO_CLASSES_VAR:?DUO_CLASSES_VAR is not set}" "${DUO_CLOSED_LIST_CMD:?DUO_CLOSED_LIST_CMD is not set}"
  : "${DUO_PART_LIST_CMD:?DUO_PART_LIST_CMD is not set}" "${DUO_PART:?DUO_PART is not set}" "${DUO_PARTS:?DUO_PARTS is not set}"
  local classes closed f id cls method pose ids UI_DIR="$ROOT/$UI_TEST_DIR"
  local nflat=0 nclosed=0 nstacked=0
  classes="$(grep -E "^${DUO_CLASSES_VAR}[[:space:]]*:=" "$ROOT/$DUO_CLASSES_FILE" | sed 's/^[^=]*=//' || true)"
  [[ -n "$classes" ]] || die "no $DUO_CLASSES_VAR line in $DUO_CLASSES_FILE"
  for f in $classes; do
    [[ -f "$UI_DIR/$f.swift" ]] || die "no $UI_DIR/$f.swift"
  done
  # Each command word-splits on purpose: it is a command line from the env block.
  # shellcheck disable=SC2086
  closed="$(cd "$ROOT" && $DUO_CLOSED_LIST_CMD)"
  for id in $closed; do
    cls="${id%%/*}"; method="${id#*/}"
    grep -qE "func ${method}\(" "$UI_DIR/$cls.swift" || die "closed id $id names no method in $cls.swift"
  done
  echo "Duo classes: $classes"
  echo "part $DUO_PART of $DUO_PARTS"
  for pose in flat closed stacked; do
    # shellcheck disable=SC2086
    ids="$(cd "$ROOT" && $DUO_PART_LIST_CMD POSE="$pose")"
    echo "$pose ids: $ids"
    for id in $ids; do
      case "$pose" in
        flat) nflat=$((nflat + 1)) ;;
        closed) nclosed=$((nclosed + 1)) ;;
        stacked) nstacked=$((nstacked + 1)) ;;
      esac
    done
  done
  (( nflat > 0 )) || die "part $DUO_PART of $DUO_PARTS selects no flat test"
  echo "expected: flat $nflat, closed $nclosed, stacked $nstacked in each stacked pose"
  {
    echo "DUO_FLAT_EXPECTED=$nflat"
    echo "DUO_CLOSED_EXPECTED=$nclosed"
    echo "DUO_STACKED_EXPECTED=$nstacked"
  } >> "$GITHUB_ENV"
}

# check_results <bundle> <label> <expect>: reads the summary and the test tree of an xcresult (Xcode 16+ xcresulttool).
# Any field it cannot read fails the check with the raw JSON head in the log, never a pass.
check_results() {
  local bundle="$1" label="$2" expect="$3"
  [[ -d "$bundle" ]] || die "$label: no result bundle at $bundle (the test run wrote none)"
  xcrun xcresulttool get test-results summary --path "$bundle" --format json > "$WORK/$label-summary.json"
  xcrun xcresulttool get test-results tests --path "$bundle" --format json > "$WORK/$label-tests.json"
  echo "== $label summary (head)"
  head -c 1500 "$WORK/$label-summary.json"; echo
  python3 -I - "$WORK/$label-summary.json" "$WORK/$label-tests.json" "$label" "$expect" "${GITHUB_STEP_SUMMARY:-/dev/null}" <<'PY'
import json, sys
summary_path, tests_path, label, expect, step_summary = sys.argv[1:6]

def head(path):
    with open(path) as f:
        return f.read(3000)

def fail(msg, path):
    print("ci-sim: %s: %s" % (label, msg), file=sys.stderr)
    print("raw JSON head of %s:" % path, file=sys.stderr)
    print(head(path), file=sys.stderr)
    sys.exit(1)

summary = json.load(open(summary_path))
total = summary.get("totalTestCount")
if not isinstance(total, int):
    fail("summary has no integer totalTestCount", summary_path)
skipped = summary.get("skippedTests", 0)
failed = summary.get("failedTests", 0)
passed = summary.get("passedTests", 0)
result = summary.get("result", "unknown")

# The test tree: a Test Case node has one Repetition child per attempt when the test ran more than once.
tests = json.load(open(tests_path))
cases = []
def walk(node, suite):
    kind = node.get("nodeType")
    name = node.get("name", "?")
    children = node.get("children", [])
    if kind == "Test Case":
        attempts = [c for c in children if c.get("nodeType") == "Repetition"]
        cases.append((suite, name, node.get("result", "?"), len(attempts)))
        return
    nxt = name if kind == "Test Suite" else suite
    for c in children:
        walk(c, nxt)
for n in tests.get("testNodes", []):
    walk(n, "")
print("%s: totalTestCount %s, passed %s, failed %s, skipped %s, result %s, test-case nodes %d" % (label, total, passed, failed, skipped, result, len(cases)))

problems = []
if expect == "nonzero":
    if total <= 0:
        problems.append("executed 0 tests")
elif expect.startswith("exact:"):
    want = int(expect.split(":", 1)[1])
    if total != want:
        problems.append("executed %d tests, expected %d" % (total, want))
    if skipped:
        problems.append("%d tests were skipped; a Duo test never skips" % skipped)
else:
    problems.append("unknown expectation %s" % expect)
if cases and len(cases) != total:
    print("::warning::%s: the test tree holds %d test cases but the summary counts %d" % (label, len(cases), total))
if not cases:
    print("::warning::%s: the test tree holds no Test Case node, so retries cannot be read" % label)
    print(head(tests_path))

retried = [c for c in cases if c[3] > 1]
lines = ["#### %s" % label,
         "- executed %d (expected %s), passed %d, failed %d, skipped %d, result %s" % (total, expect, passed, failed, skipped, result)]
if retried:
    lines.append("- passed or failed only after a retry (%d):" % len(retried))
    for suite, name, res, n in retried:
        lines.append("  - %s/%s: %d attempts, last result %s" % (suite, name, n, res))
else:
    lines.append("- no test needed a retry" if cases else "- retries unread (no Test Case nodes)")
for p in problems:
    lines.append("- FAIL: " + p)
with open(step_summary, "a") as f:
    f.write("\n".join(lines) + "\n")
print("\n".join(lines))
if problems:
    fail("; ".join(problems), summary_path)
PY
}

export_attachments() {
  local bundle="$1" dir="$2"
  mkdir -p "$dir"
  if [[ ! -d "$bundle" ]]; then echo "ci-sim: warning: no bundle at $bundle to export"; return 0; fi
  xcrun xcresulttool export attachments --path "$bundle" --output-path "$dir" || echo "ci-sim: warning: attachment export failed for $bundle"
  echo "exported to $dir:"; ls "$dir" | head -50
}

summary_head() {
  {
    echo "### $1"
    echo "- head sha: ${HEAD_SHA:-unknown} (merge sha ${GITHUB_SHA:-unknown})"
    echo "- Xcode: $(xcodebuild -version | tr '\n' ' ')"
    echo "- runtime: ${SIM_RUNTIME:-none}"
    [[ -z "${HINGE:-}" ]] || echo "- hinge sha: ${HINGE_SHA:?HINGE_SHA is not set}"
    [[ -z "${DUO_FLAT_EXPECTED:-}" ]] || echo "- expected counts: flat ${DUO_FLAT_EXPECTED}, closed ${DUO_CLOSED_EXPECTED}, stacked ${DUO_STACKED_EXPECTED} in each stacked pose"
  } >> "${GITHUB_STEP_SUMMARY:-/dev/null}"
}

cmd="${1:-}"; shift || true
case "$cmd" in
  run) run_cmd "$@" ;;
  install-xcodegen) install_xcodegen ;;
  create-sim) create_sim "$@" ;;
  fetch-hinge) fetch_hinge ;;
  pose) pose "$@" ;;
  duo-counts) duo_counts ;;
  check-results) check_results "$@" ;;
  export) export_attachments "$@" ;;
  summary-head) summary_head "$@" ;;
  *) die "unknown subcommand '$cmd'" ;;
esac
