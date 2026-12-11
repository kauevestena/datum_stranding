#!/usr/bin/env bash
# Re-stage the play profile's domain/ code from the repository, then launch the game.
#
#   tools/renew_and_launch.sh            visible window, moved to the workspace of the VS Code window
#   tools/renew_and_launch.sh --hidden   no window (offscreen rendering, no sound), for automatic tests
#
# Environment:
#   DATUM_PROFILE   play profile (default ~/.cache/datum_stranding/play)
#   DATUM_ENGINE    OpenMW 0.51.0 Linux release directory
#                   (default ~/.cache/datum_stranding/engine/openmw-0.51.0-Linux-64Bit)
#   DATUM_WS=N      workspace override (0 = first)
#
# The engine reads domain/ from PROFILE/stage/domain, so every launch copies it again
# and aborts if the copy fails. content/ is read from the repository directly.
# NVIDIA 535 crashes in libnvidia-tls at startup without __GL_WRITE_TEXT_SECTION=0.
set -uo pipefail

repo=$(cd "$(dirname "$0")/.." && pwd)
profile=${DATUM_PROFILE:-$HOME/.cache/datum_stranding/play}
engine=${DATUM_ENGINE:-$HOME/.cache/datum_stranding/engine/openmw-0.51.0-Linux-64Bit}
stage="$profile/stage"

# Renew: stage the current domain/ code.
[ -d "$repo/domain" ] || { echo "missing $repo/domain" >&2; exit 1; }
mkdir -p "$stage" && rm -rf "$stage/domain" || { echo "renew: cannot prepare $stage; not launching" >&2; exit 1; }
cp -r "$repo/domain" "$stage/domain" || { echo "renew: copy to $stage failed; not launching" >&2; exit 1; }
diff -r "$repo/domain" "$stage/domain" >/dev/null || { echo "renew: staged copy differs from the repository; not launching" >&2; exit 1; }
echo "staged $(find "$stage/domain" -name '*.lua' | wc -l) Lua files into $stage/domain"

# Launch.
cls() { xprop -id "$1" WM_CLASS 2>/dev/null; }
wins() { xprop -root _NET_CLIENT_LIST | grep -o '0x[0-9a-f]*'; }
desk() { xprop -id "$1" _NET_WM_DESKTOP 2>/dev/null | grep -oE '[0-9]+$'; }
base=(env -i HOME="$HOME" USER="$USER" PATH=/usr/local/bin:/usr/bin:/bin LANG="${LANG:-C}" XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-}" XDG_CONFIG_HOME="$profile/config" XDG_DATA_HOME="$profile/data")
game=("$engine/openmw" --skip-menu --no-grab)
if [ "${1:-}" = --hidden ]; then
  exec "${base[@]}" SDL_VIDEODRIVER=offscreen "${game[@]}" --no-sound
fi
ws=${DATUM_WS:-}
if [ -z "$ws" ]; then
  for w in $(wins); do
    cls "$w" | grep -q '"code' || continue
    [ -n "$ws" ] || ws=$(desk "$w")
    xprop -id "$w" _NET_WM_NAME | grep -q datum_stranding && ws=$(desk "$w")
  done
fi
before=" $(wins | tr '\n' ' ') "
if [ -n "$ws" ]; then
  ( for i in $(seq 600); do
      for w in $(wins); do
        [[ "$before" == *" $w "* ]] && continue
        cls "$w" | grep -q openmw || continue
        wmctrl -i -r "$w" -t "$ws"; sleep 0.3; [ "$(desk "$w")" = "$ws" ] && exit
      done; sleep 0.05
    done ) >/dev/null 2>&1 &
fi
exec "${base[@]}" DISPLAY="$DISPLAY" XAUTHORITY="${XAUTHORITY:-}" SDL_VIDEODRIVER=x11 __NV_PRIME_RENDER_OFFLOAD=1 __GLX_VENDOR_LIBRARY_NAME=nvidia __GL_WRITE_TEXT_SECTION=0 "${game[@]}"
