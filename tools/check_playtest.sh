#!/usr/bin/env bash
# The playtest package's own start (tools/package.sh --playtest): for each
# mission, playtest.sh N in a fresh profile begins a new game there with the
# campaign taken up, and the entry checkpoint is saved.
#   tools/check_playtest.sh PACKAGE_DIR OUT_DIR [MISSION...]
# Needs xvfb and ImageMagick. OUT_DIR gets N.log and N.png for each mission.
set -euo pipefail
[ $# -ge 2 ] || { sed -n '2,7p' "$0"; exit 2; }
pkg=$(cd "$1" && pwd); mkdir -p "$2"; out=$(cd "$2" && pwd); shift 2
[ $# -gt 0 ] || set -- 1 2 3 4 5 6 7 8 9 10
repo=$(cd "$(dirname "$0")/.." && pwd)
export pkg out LIBGL_ALWAYS_SOFTWARE=1

one() {
  export n=$1 DATUM_PROFILE="$out/profile-$1"
  if [ -e "$DATUM_PROFILE" ]; then echo "$DATUM_PROFILE exists: a fresh profile is needed"; return 1; fi
  xvfb-run -a -s "-screen 0 1280x720x24" bash -c '
    "$pkg/playtest.sh" "$n" --skip-menu --new-game --no-sound --no-grab > "$out/$n.log" 2>&1 & e=$!
    for _ in $(seq 90); do
      grep -q "DATUM_CAMPAIGN new" "$out/$n.log" && ls "$DATUM_PROFILE"/data/openmw/saves/*/*.omwsave > /dev/null 2>&1 && break
      kill -0 $e 2>/dev/null || break
      sleep 1
    done
    sleep 2; import -window root "$out/$n.png" || true
    kill $e 2>/dev/null; wait $e 2>/dev/null; true'
}
export -f one
printf '%s\n' "$@" | xargs -P 3 -I{} bash -c 'one {}'

status=0
for n in "$@"; do
  id=$(sed -n "s/^  { id = \"\([a-z0-9-]*\)\", number = $n,.*/\1/p" "$repo/domain/campaign.lua")
  if grep -q "DATUM_CAMPAIGN new start=$id resumed" "$out/$n.log" \
    && ls "$out/profile-$n"/data/openmw/saves/*/*.omwsave > /dev/null 2>&1 \
    && ! grep -q "Lua error\|lua error" "$out/$n.log"; then
    echo "mission $n ($id): begins, checkpoint saved"
  else
    echo "MISSION $n ($id) DID NOT BEGIN"; status=1
  fi
done
exit $status
