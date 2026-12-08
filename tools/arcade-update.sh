#!/usr/bin/env bash
# Keep the Pi's checkout in sync with the upstream repo. Run at boot by
# pi/arcade-update.service and on demand from the kiosk's System tab.
#   - clones the repo if it is missing
#   - fetches, and only if upstream changed, hard-resets to it
#   - never fails the boot: offline just means "keep what we have"
# Untracked local files are left alone; tracked files are overwritten by upstream.
# Last line printed: CHANGED | UNCHANGED | OFFLINE | ERROR
set -u
REPO_URL="${ARCADE_REPO_URL:-https://github.com/USAFA-ECE/ece383-arcade.git}"
DIR="${ARCADE_DIR:-$HOME/arcade}"
BRANCH="${ARCADE_BRANCH:-main}"
STATUS="$(dirname "$DIR")/.arcade-update.status"
WAIT="${ARCADE_NET_WAIT:-45}"

say() { echo "[arcade-update] $*"; }
# After every check, make sure the rest of the Pi's software is installed
# (tools/arcade-setup.sh: emulator, FPGA loader, ROM folders). It runs as a
# low-priority transient systemd unit so a slow first install can't hold up boot
# or this script. Needs passwordless sudo, as on the cabinet; skipped otherwise.
run_setup() {
  [ -x "$DIR/tools/arcade-setup.sh" ] && sudo -n true 2>/dev/null || return 0
  sudo -n systemctl reset-failed arcade-setup 2>/dev/null
  sudo -n systemd-run --quiet --no-block --unit=arcade-setup \
    --property=Nice=19 --property=IOSchedulingClass=idle \
    "$DIR/tools/arcade-setup.sh" >/dev/null 2>&1 || true
}
finish() {  # finish RESULT [MESSAGE]
  local commit=""; [ -d "$DIR/.git" ] && commit="$(git -C "$DIR" rev-parse --short HEAD 2>/dev/null)"
  printf '{"time":%s,"result":"%s","commit":"%s"}\n' "$(date +%s)" "$1" "$commit" > "$STATUS"
  run_setup
  echo "$1"; exit 0
}

# wait (bounded) for the network / GitHub
online=0
for _ in $(seq 1 "$WAIT"); do
  if timeout 8 git ls-remote --exit-code "$REPO_URL" "$BRANCH" >/dev/null 2>&1; then online=1; break; fi
  sleep 1
done
if [ "$online" = 0 ]; then say "cannot reach $REPO_URL; keeping current version"; finish OFFLINE; fi

if [ ! -d "$DIR/.git" ]; then
  say "no checkout at $DIR; cloning"
  mkdir -p "$DIR"
  # clone beside, then move .git in, so pre-existing untracked files in $DIR survive
  tmp="$(mktemp -d "$(dirname "$DIR")/.clone.XXXXXX")"
  if timeout 300 git clone --quiet --branch "$BRANCH" "$REPO_URL" "$tmp/repo"; then
    mv "$tmp/repo/.git" "$DIR/.git"; rm -rf "$tmp"
    git -C "$DIR" reset --hard --quiet "origin/$BRANCH"
    say "cloned $(git -C "$DIR" rev-parse --short HEAD)"; finish CHANGED
  fi
  rm -rf "$tmp"; say "clone failed"; finish ERROR
fi

cd "$DIR" || finish ERROR
before="$(git rev-parse HEAD 2>/dev/null)"
if ! timeout 120 git fetch --quiet origin "$BRANCH"; then say "fetch failed"; finish ERROR; fi
after="$(git rev-parse "origin/$BRANCH")"
if [ "$before" = "$after" ]; then say "up to date ($(git rev-parse --short HEAD))"; finish UNCHANGED; fi
git reset --hard --quiet "origin/$BRANCH" || finish ERROR
say "updated ${before:0:7} -> ${after:0:7}"
# php -S caches the scripts it has loaded, so restart it to serve new API code
# (delayed, so a menu-triggered update can finish answering first).
( sleep 5; sudo -n systemctl restart arcade-php ) >/dev/null 2>&1 &
finish CHANGED
