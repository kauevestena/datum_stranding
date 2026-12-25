#!/usr/bin/env bash
# Build the distributable slice (M6.1, specs/roadmap.md N01): one directory
# that runs the game with nothing else installed, no Morrowind, no OpenMW
# profile and no network.
#
#   tools/package.sh ENGINE_DIR SUITE_DIR [--out DIR] [--tar] [--playtest]
#
#   ENGINE_DIR  extracted openmw-0.51.0-Linux-64Bit release (GPL-3.0)
#   SUITE_DIR   example-suite checkout at the pinned revision, LFS objects pulled
#               (its game template: CC0 assets)
#
# Writes DIR/datum-stranding (default DIR: dist):
#   play.sh        starts the game in its own profile (DATUM_PROFILE, default
#                  ~/.local/share/datum-stranding): an openmw.cfg written for
#                  this directory on every start, the settings once, the saves
#                  there. It never reads or writes ~/.config/openmw.
#   engine/        the OpenMW release, without its editor, launcher, wizard
#                  and importers
#   data/template  the example-suite game template the slice runs on
#   data/datum     the slice: content/ as the repository has it
#   data/core      the pure domain (domain/*.lua) the scripts require
#   settings.cfg   the template's model settings and the slice's defaults
#   input_v3.xml   the default key bindings, copied into a fresh profile
#   README.txt, CREDITS.txt, LICENSES/, MANIFEST.sha256
# --tar also writes DIR/datum-stranding-linux-x86_64.tar.gz.
# --playtest adds, for the people who try it out:
#   playtest.sh    play.sh with a new game that begins at mission N and
#                  carries the campaign on from there
#   PLAYTEST.txt   what to judge, and what to keep when something breaks
set -euo pipefail

usage() { sed -n '2,29p' "$0" | sed 's/^# \{0,1\}//'; exit 2; }
[ $# -ge 2 ] || usage
engine=$(cd "$1" && pwd); suite=$(cd "$2" && pwd); shift 2
out=dist; tar=0; playtest=0
while [ $# -gt 0 ]; do
  case "$1" in
    --out) out=$2; shift 2 ;;
    --tar) tar=1; shift ;;
    --playtest) playtest=1; shift ;;
    *) usage ;;
  esac
done
repo=$(cd "$(dirname "$0")/.." && pwd)
mkdir -p "$out"
out=$(cd "$out" && pwd)
pkg="$out/datum-stranding"
rm -rf "$pkg"
mkdir -p "$pkg/engine" "$pkg/data/template" "$pkg/data/datum" "$pkg/data/core" "$pkg/LICENSES"

# The engine, without the tools a player does not run, and without the
# languages the slice does not have: the settings list every language the
# engine finds (L01: English and Portuguese only).
(cd "$engine" && tar cf - --exclude='openmw-cs*' --exclude='openmw-launcher*' --exclude='openmw-wizard*' \
  --exclude='openmw-essimporter*' --exclude='openmw-iniimporter*' --exclude='openmw-navmeshtool*' \
  --exclude='openmw-bulletobjecttool*' --exclude='bsatool*' --exclude='esmtool*' --exclude='niftest*' \
  --exclude='defaults-cs.bin' --exclude='desktop files' \
  --exclude='resources/vfs*/l10n/*/de.yaml' --exclude='resources/vfs*/l10n/*/fr.yaml' --exclude='resources/vfs*/l10n/*/pl.yaml' \
  --exclude='resources/vfs*/l10n/*/ru.yaml' --exclude='resources/vfs*/l10n/*/sv.yaml' .) | (cd "$pkg/engine" && tar xf - --no-same-owner)
cp -r "$suite/game_template/data/." "$pkg/data/template/"
cp -r "$repo/content/." "$pkg/data/datum/"
mkdir -p "$pkg/data/core/domain"
cp -r "$repo/domain/." "$pkg/data/core/domain/"

# The template's model settings, the slice's window, and the engine's own
# strings from the slice's string tables rather than the template's game
# settings, which are English only (M6.3).
cp "$suite/settings.cfg" "$pkg/settings.cfg"
cat >> "$pkg/settings.cfg" <<'CFG'

[General]
gmst overrides l10n = false

[Video]
resolution x = 1280
resolution y = 720
CFG

# The engine's default bindings with E and Space the game's way round: the
# engine activates with Space and jumps with E, and the game surveys with E
# and dodges with Space (specs/controls-and-hud.md).
cp "$repo/tools/input_v3.xml" "$pkg/input_v3.xml"

cat > "$pkg/play.sh" <<'SH'
#!/usr/bin/env bash
# DS: Twilight of Surveying. Starts the game in its own profile; any
# arguments go to the engine.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
profile=${DATUM_PROFILE:-${XDG_DATA_HOME:-$HOME/.local/share}/datum-stranding}
mkdir -p "$profile/config/openmw" "$profile/data"
settings="$profile/config/openmw/settings.cfg"
# A fresh profile starts in English (L01).
[ -f "$settings" ] || cp "$here/settings.cfg" "$settings"
# And with the game's own key bindings, which the player can then change.
[ -f "$profile/config/openmw/input_v3.xml" ] || cp "$here/input_v3.xml" "$profile/config/openmw/input_v3.xml"
# The title screen and credits in the language the settings name (the
# engine reads the language at start-up, so a change in Options needs a
# restart anyway).
# The engine stores the language it lists in lower case (pt_br).
lang=$(sed -n 's/^preferred locales *= *\([A-Za-z_]*\).*/\1/p' "$settings" | tail -n 1)
case "$lang" in
  [Pp][Tt]*) lang=pt_BR ;;
  *) lang=en ;;
esac
# playtest.sh, where the package has it, adds a data directory.
extra=""
[ -z "${DATUM_EXTRA_DATA:-}" ] || extra="data=\"$DATUM_EXTRA_DATA\""
cat > "$profile/config/openmw/openmw.cfg" <<CFG
data="$here/data/template"
data="$here/data/datum"
data="$here/data/core"
data="$here/data/datum/menu/$lang"
$extra
fallback=Fonts_Font_0,DatumSans
content=template.omwgame
content=datum.omwaddon
content=datum.omwscripts
CFG
XDG_CONFIG_HOME="$profile/config" XDG_DATA_HOME="$profile/data" exec "$here/engine/openmw" "$@"
SH
chmod +x "$pkg/play.sh"

# The playtest's own start: one small data directory per mission, loaded
# after the game's, that replaces scripts/datum/start.lua and resume.lua.
if [ "$playtest" = 1 ]; then
  sed -n 's/^  { id = "\([a-z0-9-]*\)", number = \([0-9]*\),.*/\2 \1/p' "$repo/domain/campaign.lua" |
  while read -r n id; do
    d="$pkg/data/playtest/$n/scripts/datum"
    mkdir -p "$d"
    echo "return '$id'" > "$d/start.lua"
    echo "return true" > "$d/resume.lua"
  done
  build=$(git -C "$repo" show -s --format='%cs, %h' HEAD 2>/dev/null || date +%F)
  sed "s/@BUILD@/($build)/" "$repo/tools/PLAYTEST.txt" > "$pkg/PLAYTEST.txt"
  cat > "$pkg/playtest.sh" <<'SH'
#!/usr/bin/env bash
# play.sh, with a new game that begins at mission N (1 to 10) and carries the
# campaign on from there. Any further arguments go to the engine.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
n=${1:-}
if [ -z "$n" ] || [ ! -d "$here/data/playtest/$n" ]; then
  echo "usage: ./playtest.sh N    (the mission a new game begins at, 1 to 10; see PLAYTEST.txt)"
  exit 2
fi
shift
DATUM_EXTRA_DATA="$here/data/playtest/$n" exec "$here/play.sh" "$@"
SH
  chmod +x "$pkg/playtest.sh"
fi

cp "$repo/LICENSE" "$pkg/LICENSES/MIT-code.txt"
cp "$repo/LICENSES/CC-BY-4.0.txt" "$pkg/LICENSES/CC-BY-4.0.txt"
cp "$repo/content/fonts/AtkinsonHyperlegible-OFL.txt" "$pkg/LICENSES/OFL-1.1-AtkinsonHyperlegible.txt"
cp "$engine/LICENSE.txt" "$pkg/LICENSES/GPL-3.0-OpenMW.txt"
cp "$suite/LICENSE" "$pkg/LICENSES/example-suite.txt"
cp "$repo/assets/ledger.csv" "$pkg/LICENSES/asset-ledger.csv"
python3 "$repo/tools/package_texts.py" --engine "$engine" --suite "$suite" --out "$pkg"

# Readable by everyone, and executable where the release made it so for
# its owner: the release's own modes (rwxr--r--) would not run for another
# user.
chmod -R u+rwX,go+rX,go-w "$pkg"
(cd "$pkg" && find . -type f ! -name MANIFEST.sha256 -print0 | sort -z | xargs -0 sha256sum > MANIFEST.sha256)
echo "package: $pkg ($(du -sh "$pkg" | cut -f1), $(wc -l < "$pkg/MANIFEST.sha256") files)"
if [ "$tar" = 1 ]; then
  tar czf "$out/datum-stranding-linux-x86_64.tar.gz" --owner=0 --group=0 --numeric-owner -C "$out" datum-stranding
  echo "archive: $out/datum-stranding-linux-x86_64.tar.gz ($(du -sh "$out/datum-stranding-linux-x86_64.tar.gz" | cut -f1))"
fi
