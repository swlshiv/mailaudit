#!/bin/bash
# Throwaway: pose the booted iPhone Duo, drive the probe app, keep a screenshot and a state dump per step.
# Env: SIM_UDID, HINGE, APP (the built .app), OUT (artifact folder). The pauses let the hinge and the keys settle.
set -u
U=$SIM_UDID
H=$HINGE
D=$RUNNER_TEMP/probe-io; O=$OUT
mkdir -p "$D" "$O"
BID=dev.shivinate.manifest
log() { echo "$(date +%H:%M:%S) $*" | tee -a "$O/drive.log"; }
seq_n=0

xcrun simctl spawn $U defaults write com.apple.keyboard.preferences AutomaticMinimizationEnabled -bool false
xcrun simctl spawn $U defaults write com.apple.keyboard.preferences DidShowContinuousPathIntroduction -bool true
xcrun simctl install $U "$APP" || exit 1

st() { python3 -I -c 'import json,sys;print(json.load(open(sys.argv[1])).get(sys.argv[2],""))' "$D/state.json" "$1" 2>/dev/null; }
cmd() {
  seq_n=$((seq_n+1)); printf '%s %s %s\n' $seq_n "$1" "$2" > "$D/cmd"
  for _ in $(seq 40); do [ "$(st ack)" = "$seq_n" ] && break; sleep 0.25; done
  [ "$(st ack)" = "$seq_n" ] || log "NO ACK $1 $2"
  sleep 1.5
}
pose() { # angle-verb orientation
  "$H" -d $U -t 8 $1 >/dev/null 2>&1; sleep 3
  "$H" -d $U orient $2 >/dev/null 2>&1; sleep 5
  log "pose $1 $2 -> angle=$("$H" -d $U get) orient=$("$H" -d $U orientation) | window=$(st window.bounds) hinge=$(st hinge)"
}
snap() {
  sleep 3
  cp "$D/state.json" "$O/$1.json"
  xcrun simctl io $U screenshot --display=LCD-1 "$O/$1.inner.png" >/dev/null 2>&1
  xcrun simctl io $U screenshot --display=LCD "$O/$1.outer.png" >/dev/null 2>&1
  log "snap $1 win=$(st window.bounds) focused=$(st focused) q=$(st query) held=$(st held) hand=$(st handScreen)"
}
launch() {
  xcrun simctl terminate $U $BID >/dev/null 2>&1
  rm -f "$D/cmd" "$D/state.json"; seq_n=0
  xcrun simctl launch $U $BID -ManifestUITestSeed -ManifestUITestTab packages -ProbeDir "$D" >/dev/null || exit 1
  for _ in $(seq 120); do [ -n "$(st window.bounds)" ] && break; sleep 0.5; done
  sleep 5
}
card() { cmd query "Lightning Bolt"; sleep 1; cmd query ""; sleep 1; cmd query "Path to Exile"; sleep 1; }

# Find the orientation that gives a 669 x 951 window with the hinge flat.
pose open portrait
launch
TALL=
for o in landscape-left portrait landscape-right; do
  pose open $o
  case "$(st window.bounds)" in *"w=669.0 h=951.0"*) TALL=$o; break;; esac
done
log "TALL orientation=${TALL:-not found}"
[ -n "$TALL" ] || TALL=landscape-left

run_pose() {
  pose $2 $3
  launch
  log "$1 window=$(st window.bounds) hinge=$(st hinge) spread=$(st spread)"
  snap $1-0-packages
  cmd open ""; snap $1-1-empty-keysdown
  cmd focus ""; snap $1-2-empty-keysup
  card; snap $1-3-card-keysup
  cmd blur ""; snap $1-4-card-keysdown
  cmd focus ""; snap $1-5-card-keysup-again
}
run_pose tall open $TALL
run_pose laptop half landscape-left

change() { pose $2 $3; snap chg-$1; }
log "== pose changes, keys up"
pose open $TALL; launch; cmd open ""; cmd focus ""; card; snap chg-00-tall
change 01-laptop half landscape-left
change 02-tall open $TALL
change 03-flat-wide open portrait
change 04-tall open $TALL
change 05-closed close $TALL
change 06-reopen-tall open $TALL
log "== pose changes, keys down"
pose open $TALL; launch; cmd open ""; card; cmd blur ""; snap chg-10-tall-down
change 11-laptop-down half landscape-left
change 12-flat-wide-down open portrait
change 13-laptop-down half landscape-left
change 14-closed-down close landscape-left
change 15-reopen-laptop-down half landscape-left
log DONE
