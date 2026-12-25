#!/usr/bin/env bash
# Setup script for the mailaudit cloud environment. Paste it in the environment's Setup script row.
# Runs as root on Ubuntu before Claude Code starts, and again only when the snapshot is rebuilt.
# Every step logs its own failure, and the script always exits 0. It holds no secret.
set -u
say() { printf 'mailaudit setup: %s\n' "$*"; }
BIN="${SETUP_BIN_DIR:-/usr/local/bin}"

# 1. claude-settings: the README paste block without its final exit (stable first, then main, then a local checkout).
f=$(mktemp)
if ! curl -fsS --max-time 20 https://raw.githubusercontent.com/swlshiv/claude-settings/stable/cloud-setup.sh -o "$f" \
   && ! curl -fsS --max-time 20 https://raw.githubusercontent.com/swlshiv/claude-settings/main/cloud-setup.sh -o "$f"; then
  : > "$f"
  for d in ${CLAUDE_SETTINGS_SEARCH_ROOTS:-/home/user /root}; do
    for c in "$d"/*/cloud-setup.sh; do
      case "$(git -C "${c%/*}" config --get remote.origin.url 2>/dev/null)" in
        *github.com[/:]swlshiv/claude-settings|*github.com[/:]swlshiv/claude-settings.git) cp "$c" "$f" && break 2 ;;
      esac
    done
  done
fi
if [ -s "$f" ]; then bash "$f" || true; else echo "claude-settings setup: no source: GitHub down, or the repo is private and not under the environment's Repositories"; fi
rm -f "$f"

# 2. The shared commands on PATH, as a backup to the PATH line the install writes to ~/.bashrc. Never link ~/.claude/bin/rm.
for t in verdict merge ste-changed ci-job wait-pid; do
  if [ -x "$HOME/.claude/bin/$t" ]; then ln -sf "$HOME/.claude/bin/$t" "$BIN/$t"; else say "$t missing"; fi
done

# 3. Chromium for the screen checks. The image ships browsers in /opt/pw-browsers. Download only when
#    a part that the repo's pinned Playwright needs is missing.
PW=$(sed -n 's/.*"playwright": *"\([0-9.]*\)".*/\1/p' /home/user/mailaudit/package.json 2>/dev/null | head -n 1)
PW="${PW:-1.63.0}"
export PLAYWRIGHT_BROWSERS_PATH=/opt/pw-browsers
locs=$(timeout 120 npx --yes "playwright@$PW" install --dry-run chromium 2>/dev/null | sed -n 's/.*Install location: *//p')
need=0
[ -n "$locs" ] || need=1
for loc in $locs; do [ -f "$loc/INSTALLATION_COMPLETE" ] || need=1; done
if [ "$need" = 0 ]; then
  say "Chromium for Playwright $PW already in the image"
elif PLAYWRIGHT_SKIP_BROWSER_DOWNLOAD='' timeout 180 npx --yes "playwright@$PW" install chromium >/tmp/mailaudit-playwright.log 2>&1; then
  say "Chromium for Playwright $PW installed"
else
  say "Chromium install failed (log /tmp/mailaudit-playwright.log); is cdn.playwright.dev on the network list?"
fi

exit 0
