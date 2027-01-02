#!/usr/bin/env bash
# Run the M0a engine probe in a fresh, throwaway OpenMW profile, with the
# generated Relay Valley (content/datum.omwaddon) loaded over the template.
#
#   tools/omw_probe.sh ENGINE_DIR SUITE_DIR [options]
#   tools/omw_probe.sh --package PACKAGE_DIR [options]
#
#   ENGINE_DIR  extracted openmw-0.51.0-Linux-64Bit release
#   SUITE_DIR   example-suite checkout at the pinned revision, LFS objects pulled
#   PACKAGE_DIR a package from tools/package.sh (M6.1): its engine, template,
#               slice and domain, nothing from this checkout but the probes
#
# Options:
#   --locale L        preferred locale: en (default) or pt_BR (pt_br as the
#                     engine stores it after a choice in Options)
#   --display MODE    offscreen (default, no capture), xvfb (screenshots, and
#                     the save and load checks, which need xdotool) or native
#                     (this machine's own display, graphics card and sound:
#                     for --perf on the reference desktop)
#   --seconds N       wall-clock limit for the engine (default 90)
#   --out DIR         keep the profile, log and screenshots here (default: mktemp)
#   --extra-data DIR  add one more data directory last (e.g. a font override)
#   --route LEVEL     run the route probe instead (M4a.3): the whole survey on
#                     LEVEL (easy, medium, hard or survival) from the spawn to the submission
#   --offline         run the engine with no network (a new network namespace),
#                     or fail when this machine cannot make one
#   --menu            run the title screen probe instead (M6.2): the main menu
#                     and the credits roll in --locale, captured (needs xvfb)
#   --load SAVE       with --route: start from SAVE (an .omwsave, or the newest
#                     under a directory, such as another run's data/openmw/saves)
#                     instead of a new game (M6.4): a route's own quick save
#                     after the delivery reopens the debrief and is checked again
#   --broken-content  run the content probe instead (M6.6, N07): the mission
#                     definition with an unknown point ID; no mission starts
#                     and the player is shown why
#   --bump-save-version with --load: the domain's save version raised by one,
#                     so SAVE is from another version (M6.6, N06): the load
#                     is refused, no mission runs and the player is told why
#   --perf            run the frame-time probe instead (M6.7, N03): a new game
#                     on Hard, a warm-up on the road, then one forest
#                     traversal recorded twice; writes perf-report.txt with
#                     this machine's OS, CPU, graphics and settings. Exits 3
#                     when the measurement completed but missed N03's target
#   --dodge FPS       run the dodge probe instead (C7.9, Q50): 36 dodges in
#                     every direction, from standing, out of a walk, a run and
#                     a crouched walk and through a stutter, with the engine
#                     held to FPS frames a second; fails unless each covers
#                     the dodge's distance
#   --leap FPS        run the leap probe instead (C7.10, Q50): a cricket and a
#                     mantis leap 38 times between them, near and far, turned
#                     away and through a stutter, with the engine held to FPS
#                     frames a second; fails unless each comes down where it
#                     meant to
#   --snares          run the snares' probe instead (C7.11, F14): one of each
#                     kind in Relay Valley, unseen until the hunch warns, then
#                     shot, disarmed by hand, walked into and shot from afar,
#                     and heard as it goes off (C7.15);
#                     pictures of each, set and sprung, with --display xvfb
#   --mission1        run the mission 1 probe instead (C1.3b): a new game,
#                     then mission 1 started and run on Easy from its spawn
#                     to its report, and saved; with --load SAVE, that save
#                     loaded and checked to still be mission 1
#   --level LEVEL     with any mission below: run it on LEVEL (easy, medium, hard
#                     or survival; the breach and the divide have no Easy run).
#                     C6.1: on Hard and Survival missions 3 to 8 have all four
#                     creatures lured and lost, on Survival each of the eight
#                     snare sites stood at and the four set snares walked
#                     into, and then the whole survey made and filed among
#                     them. With --mission1 (C1.6):
#                     on Medium the woodlot's ant gives chase and loses the
#                     surveyor in the meadow (TU05), and a knockout's restore
#                     shows no panel again (TU07); with --quarry, likewise
#   --quarry BASE     run the mission 3 probe instead (C2.5): a new game, then
#                     the old quarry started from BASE (B31 or B32). On Easy
#                     (the default) its survey: the setup in the refuge or the
#                     open, the four marks' grades, the three clues and the
#                     report with the mark not chosen (QU03 to QU05, QU08). On
#                     --level medium its creatures: R1's wing rattle on
#                     sighting and in a wind-up it dodges, F1, both kept out of
#                     the refuge (QU06, QU07)
#   --flats BASE      run the mission 4 probe instead (C2.7b), as --quarry: the
#                     reed flats started from BASE (B41, B42 or B43). On Easy
#                     its survey, with each reed bed on the causeway blocking
#                     the way until cut (RF03 to RF05, RF08); on --level
#                     medium W1's rattle and A1, both out of the refuge and
#                     the water (RF07)
#   --breach BASE     run the mission 9 probe instead (C5.4a): a new game, then
#                     the breach started from BASE (B91, its one mark), on
#                     Medium: the strip, the fall and its props, the gap's
#                     marks refused, the knockouts after BREACH and BEACON,
#                     no refuge, a box and a first-aid kit, the three minutes
#                     (C6.8), a load in the middle of them, the beacon, the
#                     soldiers, the quiet after, the post, the gap's marks
#                     and the report (BR02 to BR13); Medium unless --level
#                     says hard or survival. About 7 minutes
#   --divide BASE     run the mission 10 probe instead (C5.8b): a new game,
#                     then the divide started from BASE (B101, its one mark),
#                     on Medium: the crest, Kauê's coming and his way up, the
#                     jam on an occupation and the RTK panel, his lines and
#                     hold, the bash and a dodge, rounds blocked, the KAUE
#                     restore and his coming again, the shield broken by the
#                     facão, the fix back and the name, his backing away, the
#                     SHIELD restore, his fall and the kneel (DV02 to DV08);
#                     then (C5.8c) his account page by page, his death, the
#                     last frame, the credits and the title screen (DV09);
#                     C6.9: his charge taken and dodged, the jam's two
#                     bursts, no healing in the light, his two lines after
#                     the break and his breathing on the ground (DV15 to
#                     DV18); Medium unless --level says hard or survival
#   --surveyor WHO    with --divide: play it as masc (the default) or fem, by
#                     whom the name is Luan or Lua (DV18)
#   --watchpost BASE  run the mission 5 probe instead (C3.4): a new game, then
#                     the silent watchpost started from BASE (B51, its one
#                     mark). On Easy (the default) its
#                     fence, WEST_FENCE and its restore, the report refused
#                     before the video, the crew sighted and found, the drive
#                     and the DRIVE checkpoint, the video's clip and
#                     their subtitles, the lore in the journal, the restore
#                     after DRIVE and the report (WP02 to WP05). On --level
#                     medium (C3.4b, the quarry probe's): A51 and W51, each
#                     lured and lost in the refuge, neither ever within 25 m
#                     of the bodies (WP06)
#   --orchard BASE    run the mission 6 probe instead (C4.3b), as --quarry: the
#                     far orchard started from BASE (B61 or B62). On Easy its
#                     survey, the truth sites beyond the stream seen at the
#                     fence's corners, each once, on the HUD and in the
#                     journal, and the report (OR03 to OR06, OR08); on
#                     --level medium H61, a bee, and A61 (OR07)
#   --station BASE    run the mission 7 probe instead (C4.5b), as --orchard:
#                     the monitor station started from BASE (B71 or B72). On
#                     Easy its survey, the records on the crest seen at the
#                     fence's corners, and the report (MS03 to MS06, MS08);
#                     on --level medium A71's pack, U71 the termite and
#                     G71 the cockroach (MS07)
#   --boundary BASE   run the mission 8 probe instead (C4.7b), as --station:
#                     the old boundary started from BASE (B81 or B82). On Easy
#                     its survey, the contradictions past the wall seen at
#                     the fence's corners, and the report (BD03 to BD06,
#                     BD08); on --level medium W81's rattle and A81 (BD07)
#   --sawmill BASE    run the open job's probe instead (C7.7): a new game, then
#                     the side mission at the old sawmill from BASE (B111, its
#                     one mark), on Medium unless --level says otherwise: the
#                     Rhinoceros Bug asleep, the uncle's things and what his
#                     mark's reading wakes, its walk there and its round, no
#                     harm done to it, a dodge, its one blow and the restore,
#                     each kind of hiding place, the four marks measured with
#                     it about, the report (OJ02 to OJ08). About 10 minutes
#   --campaign        run the campaign probe instead (C1.5): a new game as the
#                     game starts it, in mission 1, run to its report; the
#                     hatch down to the basement, its lore and commission,
#                     and the stairs up to Relay Valley; with --load SAVE,
#                     the basement save loaded and checked. Every other mode
#                     starts a new game in the standalone Relay Valley slice
#                     (specs/probe/standalone)
#   --campaign-end    with --load SAVE (C5.9): the campaign carried on to its
#                     end. From the basement save of the --campaign --load
#                     run (the ninth visit), the stairs to the divide, on
#                     the campaign's level, Kauê brought down, his account,
#                     the last frame, the credits and the title screen, and
#                     the ENDED save; from that save, the title screen alone
#   --face DIR        run the facial feasibility probe instead (asset pipeline
#                     A02; needs xvfb): DIR from tools/gen_face_test.py holds a
#                     generic rigged head and a morph-target head, loaded with
#                     their test addon; each facial group is played, frozen
#                     and captured. Not part of the game or of CI
#   --studio DIR      the wiki's portraits instead (W1; needs xvfb): DIR from
#                     tools/gen_wiki_images.py --studio holds a plain lit room
#                     and the concept sculpts; every character and creature
#                     the wiki shows is captured in it (wiki-*.png). With
#                     --surveyor fem, only the second surveyor. Not part of
#                     the game or of CI
#   --sound           with the sound on (S2): what the game plays goes to
#                     <out>/sound.wav (OpenAL's file writer), no sound card.
#                     Without it a run is silent, but for the creatures of the
#                     quarry's to the boundary's probes on Easy (C7.5) and
#                     Medium (C7.3): their voices play to OpenAL's null device,
#                     so the probe can tell whether each is heard
#   --kaue DIR        capture Kauê's frame instead (C3.3b; needs xvfb): DIR
#                     from tools/gen_kaue.py holds his bust and its addon; it
#                     is captured straight on (kaue-frame.png) and from one
#                     side, to judge his figure's head by. Not part of the game or of CI
#
# Writes nothing outside the output directory. Exits 0 only when every
# DATUM_* marker the probe promises is present and the domain self-test passed.
set -euo pipefail

usage() { sed -n '2,/^set -euo pipefail/p' "$0" | sed '$d' | sed 's/^# \{0,1\}//'; exit 2; }
[ $# -ge 2 ] || usage
package=""
if [ "$1" = --package ]; then
  package=$(cd "$2" && pwd); engine="$package/engine"; suite=""
else
  engine=$(cd "$1" && pwd); suite=$(cd "$2" && pwd)
fi
shift 2
locale=en; display=offscreen; seconds=90; out=""; extra=""; route=""; offline=0; menu=0; load=""; broken=0; bump=0; perf=0; face=""; kaue=""; studio=""; mission1=0; m1level=""; campaign=0; cend=0; quarry=""; qmission=quarry-03; watchpost=0; breach=0; divide=0; sawmill=0; sound=0; dodge=""; leap=""; snares=0
while [ $# -gt 0 ]; do
  case "$1" in
    --locale) locale=$2; shift 2 ;;
    --display) display=$2; shift 2 ;;
    --seconds) seconds=$2; shift 2 ;;
    --out) out=$2; shift 2 ;;
    --extra-data) extra=$(cd "$2" && pwd); shift 2 ;;
    --route) route=$2; shift 2 ;;
    --offline) offline=1; shift ;;
    --menu) menu=1; shift ;;
    --broken-content) broken=1; shift ;;
    --bump-save-version) bump=1; shift ;;
    --perf) perf=1; shift ;;
    --dodge) dodge=$2; shift 2 ;;
    --leap) leap=$2; shift 2 ;;
    --snares) snares=1; shift ;;
    --mission1) mission1=1; shift ;;
    --level) m1level=$2; shift 2 ;;
    --surveyor) surveyor=$2; shift 2 ;;
    --campaign) campaign=1; shift ;;
    --campaign-end) campaign=1; cend=1; shift ;;
    --quarry) quarry=$2; qmission=quarry-03; shift 2 ;;
    --flats) quarry=$2; qmission=flats-04; shift 2 ;;
    --orchard) quarry=$2; qmission=orchard-06; shift 2 ;;
    --station) quarry=$2; qmission=station-07; shift 2 ;;
    --boundary) quarry=$2; qmission=boundary-08; shift 2 ;;
    --watchpost) watchpost=1; wbase=$2; shift 2 ;;
    --breach) breach=1; bbase=$2; shift 2 ;;
    --divide) divide=1; dbase=$2; shift 2 ;;
    --sawmill) sawmill=1; sbase=$2; shift 2 ;;
    --face) face=$(cd "$2" && pwd); shift 2 ;;
    --studio) studio=$(cd "$2" && pwd); shift 2 ;;
    --kaue) kaue=$(cd "$2" && pwd); shift 2 ;;
    --load) load=$2; shift 2 ;;
    --sound) sound=1; shift ;;
    *) usage ;;
  esac
done
repo=$(cd "$(dirname "$0")/.." && pwd)
if [ -n "$face" ]; then
  # The test head's models, textures and addon are the run's extra data.
  [ "$display" = xvfb ] && [ -z "$extra" ] && [ -z "$package" ] || { echo "--face needs --display xvfb, a source tree and no --extra-data"; exit 2; }
  [ -f "$face/face_test.omwaddon" ] || { echo "NO face_test.omwaddon IN $face (run tools/gen_face_test.py)"; exit 2; }
  extra=$face
fi
if [ -n "$studio" ]; then
  [ "$display" = xvfb ] && [ -z "$extra" ] && [ -z "$package" ] || { echo "--studio needs --display xvfb, a source tree and no --extra-data"; exit 2; }
  [ -f "$studio/studio.omwaddon" ] || { echo "NO studio.omwaddon IN $studio (run tools/gen_wiki_images.py --studio)"; exit 2; }
  extra=$studio
fi
if [ -n "$kaue" ]; then
  # Kauê's bust, its textures and addon are the run's extra data.
  [ "$display" = xvfb ] && [ -z "$extra" ] && [ -z "$package" ] || { echo "--kaue needs --display xvfb, a source tree and no --extra-data"; exit 2; }
  [ -f "$kaue/kaue.omwaddon" ] || { echo "NO kaue.omwaddon IN $kaue (run tools/gen_kaue.py)"; exit 2; }
  extra=$kaue
fi
[ -n "$out" ] || out=$(mktemp -d)
mkdir -p "$out/config/openmw" "$out/data" "$out/stage"
out=$(cd "$out" && pwd)

# The title screen's language, as play.sh picks it: the engine itself
# stores the language it lists in lower case (pt_br).
case "$locale" in [Pp][Tt]*) menulocale=pt_BR ;; *) menulocale=en ;; esac

# The pure domain is staged into its own data directory so the engine's
# require('domain.survey') resolves exactly the files the tests run.
rm -rf "$out/stage/domain"
if [ -n "$package" ]; then
  # The package's own domain, template and slice; the settings it ships.
  cp "$package/settings.cfg" "$out/config/openmw/settings.cfg"
  cp "$package/input_v3.xml" "$out/config/openmw/input_v3.xml"
  datadirs="data=\"$package/data/template\"
data=\"$package/data/datum\"
data=\"$package/data/core\"
data=\"$package/data/datum/menu/$menulocale\""
else
  cp -r "$repo/domain" "$out/stage/domain"
  cp "$suite/settings.cfg" "$out/config/openmw/settings.cfg"
  cp "$repo/tools/input_v3.xml" "$out/config/openmw/input_v3.xml"
  datadirs="data=\"$suite/game_template/data\"
data=\"$repo/content\"
data=\"$repo/content/menu/$menulocale\""
fi
# Last among the game's data: content/menu/<locale>, the title screen and
# credits in the probe's language (M6.2), as play.sh chooses them, then
# --extra-data.
[ -z "$extra" ] || datadirs="$datadirs
data=\"$extra\""
# The probe sets these itself: the engine refuses a setting given twice.
sed -i '/^resolution [xy] = /d; /^window mode = /d; /^preferred locales = /d; /^gmst overrides l10n = /d' "$out/config/openmw/settings.cfg"
cat >> "$out/config/openmw/settings.cfg" <<CFG

[General]
preferred locales = $locale
gmst overrides l10n = false

[Video]
resolution x = 1280
resolution y = 720
window mode = 2
CFG
cat > "$out/config/openmw/openmw.cfg" <<CFG
$datadirs
data="$out/stage"
data="$repo/specs/probe"
fallback=Fonts_Font_0,DatumSans
content=template.omwgame
content=datum.omwaddon
content=datum.omwscripts
content=probe.omwscripts
CFG
if [ -n "$route" ]; then
  case "$route" in easy|medium|hard|survival) ;; *) usage ;; esac
  sed -i 's/^content=probe.omwscripts$/content=route.omwscripts/' "$out/config/openmw/openmw.cfg"
  mkdir -p "$out/stage/scripts"
  echo "return '$route'" > "$out/stage/scripts/route_level.lua"
fi
if [ "$broken" = 1 ]; then
  # The definition the engine requires, with the obstructed patch on a point
  # that does not exist: content validation must refuse it (N07).
  src="$out/stage/domain/fixtures/relay_01.lua"
  [ -n "$package" ] && src="$package/data/core/domain/fixtures/relay_01.lua"
  mkdir -p "$out/stage/domain/fixtures"
  sed 's/\["pointId"\] = "P04",/["pointId"] = "P09",/' "$src" > "$out/stage/domain/fixtures/relay_01.lua.new"
  mv "$out/stage/domain/fixtures/relay_01.lua.new" "$out/stage/domain/fixtures/relay_01.lua"
  grep -q '"P09"' "$out/stage/domain/fixtures/relay_01.lua" || { echo "COULD NOT BREAK THE DEFINITION"; exit 1; }
  sed -i 's/^content=probe.omwscripts$/content=content.omwscripts/' "$out/config/openmw/openmw.cfg"
fi
if [ "$bump" = 1 ]; then
  [ -n "$load" ] || { echo "--bump-save-version needs --load"; exit 2; }
  src="$out/stage/domain/mission.lua"
  [ -n "$package" ] && src="$package/data/core/domain/mission.lua"
  v=$(sed -n 's/^M.SAVE_VERSION = \([0-9]*\)$/\1/p' "$src")
  [ -n "$v" ] || { echo "NO SAVE VERSION IN $src"; exit 1; }
  sed "s/^M.SAVE_VERSION = $v$/M.SAVE_VERSION = $((v + 1))/" "$src" > "$out/stage/mission.lua.new"
  mkdir -p "$out/stage/domain" && mv "$out/stage/mission.lua.new" "$out/stage/domain/mission.lua"
  # A route run's save lists the route's scripts: the engine stops to ask
  # about a save whose content is missing, so they are loaded too (its
  # route.lua resumes, finds no debrief and ends the run).
  sed -i 's/^content=probe.omwscripts$/content=content.omwscripts\ncontent=route.omwscripts/' "$out/config/openmw/openmw.cfg"
  mkdir -p "$out/stage/scripts" && echo "return 'easy'" > "$out/stage/scripts/route_level.lua"
fi
if [ "$perf" = 1 ]; then
  sed -i 's/^content=probe.omwscripts$/content=perf.omwscripts/' "$out/config/openmw/openmw.cfg"
fi
if [ -n "$dodge$leap" ]; then
  # The frame rate is the engine's own limit; a small, near picture lets
  # software rendering reach it.
  fps=$dodge$leap
  case "$fps" in *[!0-9]*) usage ;; esac
  sed -i "s/^content=probe.omwscripts$/content=$([ -n "$dodge" ] && echo dodge || echo leap).omwscripts/" "$out/config/openmw/openmw.cfg"
  sed -i 's/^resolution x = .*/resolution x = 320/; s/^resolution y = .*/resolution y = 180/' "$out/config/openmw/settings.cfg"
  sed -i '/^framerate limit = /d; /^viewing distance = /d' "$out/config/openmw/settings.cfg"
  printf 'framerate limit = %s\n\n[Camera]\nviewing distance = 2048\n' "$fps" >> "$out/config/openmw/settings.cfg"
  mkdir -p "$out/stage/scripts" && echo "return $fps" > "$out/stage/scripts/dodge_fps.lua"
fi
if [ "$snares" = 1 ]; then
  sed -i 's/^content=probe.omwscripts$/content=snares.omwscripts/' "$out/config/openmw/openmw.cfg"
fi
# C3.4b: the watchpost on Medium is the quarry probe's, for mission 5.
if [ "$watchpost" = 1 ] && [ "${m1level:-easy}" != easy ]; then quarry=$wbase; qmission=watchpost-05; watchpost=0; fi
[ -z "$m1level" ] || [ "$mission1" = 1 ] || [ -n "$quarry" ] || [ "$watchpost" = 1 ] || [ "$breach" = 1 ] || [ "$divide" = 1 ] || [ "$sawmill" = 1 ] || { echo "--level needs --mission1, --quarry, --flats, --watchpost, --orchard, --station, --boundary, --breach, --divide or --sawmill"; exit 2; }
if [ -n "$quarry" ]; then
  case "$qmission:$quarry:${m1level:-easy}" in quarry-03:B3[12]:*|flats-04:B4[123]:*|watchpost-05:B51:*|orchard-06:B6[12]:*|station-07:B7[12]:*|boundary-08:B8[12]:*) ;; *) usage ;; esac
  case "${m1level:-easy}" in easy|medium|hard|survival) ;; *) usage ;; esac
  sed -i 's/^content=probe.omwscripts$/content=quarry.omwscripts/' "$out/config/openmw/openmw.cfg"
  mkdir -p "$out/stage/scripts"
  echo "return { mission = '$qmission', base = '$quarry', level = '${m1level:-easy}' }" > "$out/stage/scripts/quarry_config.lua"
fi
if [ "$watchpost" = 1 ]; then
  [ "$wbase" = B51 ] && [ "${m1level:-easy}" = easy ] || usage
  sed -i 's/^content=probe.omwscripts$/content=watchpost.omwscripts/' "$out/config/openmw/openmw.cfg"
fi
# C7.7: the open job, its creature there on every level.
if [ "$sawmill" = 1 ]; then
  [ "$sbase" = B111 ] || usage
  case "${m1level:-medium}" in easy|medium|hard|survival) ;; *) usage ;; esac
  sed -i 's/^content=probe.omwscripts$/content=sawmill.omwscripts/' "$out/config/openmw/openmw.cfg"
  mkdir -p "$out/stage/scripts"
  echo "return '${m1level:-medium}'" > "$out/stage/scripts/mission1_level.lua"
fi
# C6.1: the breach and the divide on a level, Medium unless told.
fieldlevel() {
  case "${m1level:-medium}" in medium|hard|survival) ;; *) usage ;; esac
  mkdir -p "$out/stage/scripts"
  echo "return '${m1level:-medium}'" > "$out/stage/scripts/mission1_level.lua"
}
if [ "$breach" = 1 ]; then
  [ "$bbase" = B91 ] || usage
  fieldlevel
  sed -i 's/^content=probe.omwscripts$/content=breach.omwscripts/' "$out/config/openmw/openmw.cfg"
fi
if [ "$divide" = 1 ]; then
  [ "$dbase" = B101 ] || usage
  fieldlevel
  case "${surveyor:-masc}" in masc|fem) ;; *) usage ;; esac
  echo "return '${surveyor:-masc}'" > "$out/stage/scripts/probe_surveyor.lua"
  sed -i 's/^content=probe.omwscripts$/content=divide.omwscripts/' "$out/config/openmw/openmw.cfg"
fi
if [ "$mission1" = 1 ]; then
  sed -i 's/^content=probe.omwscripts$/content=mission1.omwscripts/' "$out/config/openmw/openmw.cfg"
  if [ -n "$m1level" ]; then
    case "$m1level" in easy|medium|hard|survival) ;; *) usage ;; esac
    mkdir -p "$out/stage/scripts"
    echo "return '$m1level'" > "$out/stage/scripts/mission1_level.lua"
  fi
fi
if [ "$cend" = 1 ]; then
  # The campaign's saves name campaign.omwscripts: it stays, and stands
  # aside for campaign_end.omwscripts (C5.9).
  [ -n "$load" ] || { echo "--campaign-end needs --load"; exit 2; }
  sed -i 's/^content=probe.omwscripts$/content=campaign.omwscripts\ncontent=campaign_end.omwscripts/' "$out/config/openmw/openmw.cfg"
elif [ "$campaign" = 1 ]; then
  sed -i 's/^content=probe.omwscripts$/content=campaign.omwscripts/' "$out/config/openmw/openmw.cfg"
else
  # C1.5: a new game starts the campaign in mission 1; every probe but the
  # campaign's starts the standalone Relay Valley slice, as before.
  mkdir -p "$out/stage/scripts/datum"
  cp "$repo/specs/probe/standalone/scripts/datum/start.lua" "$out/stage/scripts/datum/start.lua"
fi
if [ -n "$face" ]; then
  sed -i 's/^content=probe.omwscripts$/content=face.omwscripts/' "$out/config/openmw/openmw.cfg"
  sed -i 's/^content=datum.omwaddon$/content=datum.omwaddon\ncontent=face_test.omwaddon/' "$out/config/openmw/openmw.cfg"
fi
if [ -n "$studio" ]; then
  case "${surveyor:-masc}" in masc|fem) ;; *) usage ;; esac
  sed -i 's/^content=probe.omwscripts$/content=studio.omwscripts/' "$out/config/openmw/openmw.cfg"
  sed -i 's/^content=datum.omwaddon$/content=datum.omwaddon\ncontent=studio.omwaddon/' "$out/config/openmw/openmw.cfg"
  mkdir -p "$out/stage/scripts/datum"
  echo "return '${surveyor:-masc}'" > "$out/stage/scripts/probe_surveyor.lua"
  # As in a close-up all through: no HUD in the pictures.
  echo "return { interfaceName = 'DatumCloseUp', interface = { version = 1, active = function() return true end } }" > "$out/stage/scripts/datum/closeup.lua"
fi
if [ -n "$kaue" ]; then
  sed -i 's/^content=probe.omwscripts$/content=kaue.omwscripts/' "$out/config/openmw/openmw.cfg"
  sed -i 's/^content=datum.omwaddon$/content=datum.omwaddon\ncontent=kaue.omwaddon/' "$out/config/openmw/openmw.cfg"
fi
case "$display" in offscreen|xvfb|native) ;; *) usage ;; esac
if [ "$menu" = 1 ]; then
  [ "$display" = xvfb ] || { echo "--menu needs --display xvfb"; exit 2; }
  sed -i 's/^content=probe.omwscripts$/content=menu.omwscripts/' "$out/config/openmw/openmw.cfg"
fi

template="${suite:+$suite/game_template/data}"; template="${template:-$package/data/template}"
echo "template sha256: $(sha256sum "$template/template.omwgame" | cut -d' ' -f1)"
[ -z "$package" ] || echo "package:         $package"

# --offline: the engine in a network namespace of its own, with only the
# loopback; unprivileged where the kernel allows it, else through sudo.
netns=""
if [ "$offline" = 1 ]; then
  if unshare -rn true 2>/dev/null; then
    netns="unshare -rn"
  elif sudo -n unshare -n true 2>/dev/null; then
    netns="sudo -E unshare -n -- setpriv --reuid=$(id -u) --regid=$(id -g) --init-groups --"
  else
    echo "OFFLINE NOT POSSIBLE: no network namespace on this machine"; exit 1
  fi
  echo "offline:         $netns"
fi
echo "engine version:  $(tr '\n' ' ' < "$engine/resources/version")"

log="$out/boot.log"
skipmenu=--skip-menu; [ "$menu" = 1 ] && skipmenu=""
if [ -n "$load" ]; then
  [ -n "$route" ] || [ "$bump" = 1 ] || [ "$mission1" = 1 ] || [ "$campaign" = 1 ] || { echo "--load needs --route, --mission1, --campaign or --bump-save-version"; exit 2; }
  [ -d "$load" ] && load=$(find "$load" -name '*.omwsave' -printf '%T@ %p\n' | sort -n | tail -n 1 | cut -d' ' -f2-)
  [ -f "$load" ] || { echo "NO SAVE TO LOAD"; exit 1; }
  # The engine's own save folders have spaces in their names (" - 1"): the
  # save is loaded from a copy in the run's directory.
  echo "load:            $load"
  cp "$load" "$out/load.omwsave"
  skipmenu="--load-savegame $out/load.omwsave"
fi
# --sound: OpenAL's own file writer in place of a sound card.
if [ "$sound" = 1 ]; then
  export nosound= ALSOFT_DRIVERS=wave ALSOFT_CONF="$out/alsoft.conf"
  printf '[wave]\nfile = %s\n' "$out/sound.wav" > "$ALSOFT_CONF"
elif [ -n "$quarry" ] && [ "${m1level:-easy}" != hard ] && [ "${m1level:-easy}" != survival ]; then
  export nosound= ALSOFT_DRIVERS=null
elif [ "$sawmill" = 1 ]; then
  # The Rhinoceros Bug is heard before it is seen: its sounds are checked on every level.
  export nosound= ALSOFT_DRIVERS=null
elif [ "$snares" = 1 ]; then
  # Each snare goes off with a sound of its own (C7.15).
  export nosound= ALSOFT_DRIVERS=null
fi
run_engine() {
  XDG_CONFIG_HOME="$out/config" XDG_DATA_HOME="$out/data" LIBGL_ALWAYS_SOFTWARE=1 \
    timeout -k 5 "$seconds" $netns "$engine/openmw" $skipmenu ${nosound---no-sound} --no-grab > "$log" 2>&1 || true
}
# The reference desktop: its own graphics driver and its sound, as a player has them.
run_native() {
  XDG_CONFIG_HOME="$out/config" XDG_DATA_HOME="$out/data" \
    timeout -k 5 "$seconds" $netns "$engine/openmw" $skipmenu --no-grab > "$log" 2>&1 || true
}

if [ "$display" = xvfb ]; then
  # Capture the screen once the diacritics message is up, then at every
  # DATUM_SHOT <name> viewpoint the probe announces, into <out>/<name>.png.
  export SDL_VIDEODRIVER=x11
  xvfb-run -a -s "-screen 0 1280x720x24" bash -c '
    log=$1; out=$2; shift 2
    "$@" &
    pid=$!
    hud=0; shots=0; keys=0
    while kill -0 $pid 2>/dev/null; do
      if [ $hud = 0 ] && grep -q "DATUM_PROBE" "$log" 2>/dev/null; then
        hud=1; sleep 1; import -window root "$out/hud-message.png" || true
      fi
      n=$(grep -c "DATUM_SHOT " "$log" 2>/dev/null || true)
      while [ "${n:-0}" -gt "$shots" ]; do
        shots=$((shots + 1))
        name=$(grep "DATUM_SHOT " "$log" | sed -n "${shots}p" | sed "s/.*DATUM_SHOT //" | tr -cd "a-z0-9-")
        # Lightly packed: a busy machine takes seconds over a tight one, and
        # the next picture waits for it.
        sleep 0.5; import -window root -quality 11 "$out/$name.png" || true
      done
      # DATUM_KEY <keysym>: press a key in the game window (quick save F5,
      # quick load F9), as a player would.
      k=$(grep -c "DATUM_KEY " "$log" 2>/dev/null || true)
      while [ "${k:-0}" -gt "$keys" ]; do
        keys=$((keys + 1))
        key=$(grep "DATUM_KEY " "$log" | sed -n "${keys}p" | sed "s/.*DATUM_KEY //" | tr -cd "A-Za-z0-9_")
        # Held 0.2 s, as a player presses it: a script that watches a key
        # (the plan windows, M3.3) sees it down even at a low frame rate.
        # Button3 is the right mouse button, pressed the same way; Look moves
        # the mouse to the right, as a player turns; WheelUp and WheelDown
        # turn its wheel by one notch.
        if [ "$key" = Look ]; then
          for _ in 1 2 3 4 5 6 7 8; do xdotool mousemove_relative 30 0; sleep 0.03; done \
            || echo "DATUM_KEYFAIL $key" >> "$out/keys.log"
        elif [ "$key" = WheelUp ] || [ "$key" = WheelDown ]; then
          xdotool mousemove 640 360 click "$([ "$key" = WheelUp ] && echo 4 || echo 5)" \
            || echo "DATUM_KEYFAIL $key" >> "$out/keys.log"
        elif [ "$key" = Button3 ]; then
          { xdotool mousemove 640 360 mousedown 3 && sleep 0.2 && xdotool mouseup 3; } \
            || echo "DATUM_KEYFAIL $key" >> "$out/keys.log"
        else
          { xdotool mousemove 640 360 keydown "$key" && sleep 0.2 && xdotool keyup "$key"; } \
            || echo "DATUM_KEYFAIL $key" >> "$out/keys.log"
        fi
      done
      # DATUM_CLICK <x> <y> [<name>]: a left click there (the title screen
      # buttons), and a capture <name> 3 s later: scripts stand still while
      # the engine plays a video, so the probe cannot ask for it then.
      c=$(grep -c "DATUM_CLICK " "$log" 2>/dev/null || true)
      while [ "${c:-0}" -gt "${clicks:-0}" ]; do
        clicks=$((${clicks:-0} + 1))
        set -- $(grep "DATUM_CLICK " "$log" | sed -n "${clicks}p" | sed "s/.*DATUM_CLICK //" | tr -cd "a-z0-9 -")
        xdotool mousemove "$1" "$2" click 1 || echo "DATUM_CLICKFAIL $1 $2" >> "$out/keys.log"
        if [ -n "${3:-}" ]; then sleep 3; import -window root "$out/$3.png" || true; fi
      done
      grep -q "DATUM_VIEWS done" "$log" 2>/dev/null && break
      sleep 0.3
    done
    kill $pid 2>/dev/null || true; wait $pid 2>/dev/null || true
  ' _ "$log" "$out" bash -c "$(declare -f run_engine); out='$out' engine='$engine' seconds='$seconds' log='$log' netns='$netns' skipmenu='$skipmenu' run_engine"
elif [ "$display" = native ]; then
  [ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ] || { echo "--display native needs a desktop session (DISPLAY or WAYLAND_DISPLAY)"; exit 2; }
  run_native
else
  SDL_VIDEODRIVER=offscreen run_engine
fi

grep -E 'Loading content file|Loading cell|DATUM_|Failed to load|Failed to open image|Lua error|\[E\]' "$log" | sort -u > "$out/markers.txt" || true
cat "$out/markers.txt"
echo "profile and log: $out"

# M6.1 (N01): on a package, the engine loads exactly the slice's content
# list (and the probe's scripts), and every resource it cannot find is one
# of the template's own known gaps, none of the slice's.
if [ -n "$package" ]; then
  probe_scripts=probe.omwscripts; [ -n "$route" ] && probe_scripts=route.omwscripts
  [ "$menu" = 1 ] && probe_scripts=menu.omwscripts
  [ "$broken" = 1 ] && probe_scripts=content.omwscripts
  [ "$bump" = 1 ] && probe_scripts="content.omwscripts route.omwscripts"
  [ "$perf" = 1 ] && probe_scripts=perf.omwscripts
  [ -n "$dodge" ] && probe_scripts=dodge.omwscripts
  [ -n "$leap" ] && probe_scripts=leap.omwscripts
  [ "$snares" = 1 ] && probe_scripts=snares.omwscripts
  [ "$mission1" = 1 ] && probe_scripts=mission1.omwscripts
  [ "$campaign" = 1 ] && probe_scripts=campaign.omwscripts
  [ "$cend" = 1 ] && probe_scripts="campaign.omwscripts campaign_end.omwscripts"
  [ -n "$quarry" ] && probe_scripts=quarry.omwscripts
  [ "$watchpost" = 1 ] && probe_scripts=watchpost.omwscripts
  [ "$breach" = 1 ] && probe_scripts=breach.omwscripts
  [ "$divide" = 1 ] && probe_scripts=divide.omwscripts
  [ "$sawmill" = 1 ] && probe_scripts=sawmill.omwscripts
  loaded=$(sed -n 's/.*Loading content file \(.*\)$/\1/p' "$log" | tr '\n' ' ')
  want="builtin.omwscripts template.omwgame datum.omwaddon datum.omwscripts $probe_scripts "
  echo "content:         $loaded"
  [ "$loaded" = "$want" ] || { echo "PACKAGE CONTENT LIST: expected $want"; exit 1; }
  known=" textures/menu_small_energy_bar_top.dds textures/menu_small_energy_bar_bottom.dds textures/menu_small_energy_bar_vert.dds textures/hu_male.dds meshes/snow.nif meshes/blizzard.nif meshes/blightcloud.nif meshes/ashcloud.nif "
  missing=$(sed -n "s/.*Resource '\([^']*\)' not found.*/\1/p" "$log" | sort -u)
  unknown=""
  for res in $missing; do
    case "$known" in *" $res "*) ;; *) unknown="$unknown $res" ;; esac
  done
  echo "missing:         $(echo $missing | wc -w) resources, all known template gaps${unknown:+ except:$unknown}"
  [ -z "$unknown" ] || { echo "PACKAGE MISSING RESOURCES:$unknown"; exit 1; }
fi

if [ "$broken" = 1 ]; then
  # No mission from content that fails its check, and the reason on screen
  # in the probe's language.
  status=0
  grep -q 'DATUM_CONTENT ok=false errors=1 first=obstructedPatch.pointId: unknown point P09' "$log" \
    || { echo "BROKEN CONTENT NOT REFUSED: $(grep -o 'DATUM_CONTENT ok.*' "$log")"; status=1; }
  case "$menulocale" in
    pt_BR) want="O conteúdo desta missão não passou na verificação: obstructedPatch.pointId: unknown point P09. A missão não pode começar." ;;
    *) want="This mission's content failed its check: obstructedPatch.pointId: unknown point P09. The mission cannot start." ;;
  esac
  grep -qF "DATUM_CONTENT_HUD shown=true text=$want" "$log" || { echo "REASON NOT SHOWN: $(grep -o 'DATUM_CONTENT_HUD.*' "$log")"; status=1; }
  grep -q 'DATUM_CONTENT_HUD .*mission=none' "$log" || { echo "A MISSION STARTED FROM BROKEN CONTENT"; status=1; }
  [ "$display" != xvfb ] || [ -s "$out/content-invalid.png" ] || { echo "NO CAPTURE content-invalid"; status=1; }
  exit $status
fi

if [ "$menu" = 1 ]; then
  # The slice's own title, buttons and roll, all found, and both captured.
  status=0
  for marker in "DATUM_MENU title" "DATUM_MENU credits"; do
    grep -q "$marker" "$log" || { echo "MISSING $marker"; status=1; }
  done
  for f in menu-title menu-credits menu-options; do [ -s "$out/$f.png" ] || { echo "NO CAPTURE $f"; status=1; }; done
  # The engine's own strings in the probe's language (M6.3).
  case "$menulocale" in
    pt_BR) want="options=Opções refusal=Não é possível salvar o jogo agora." ;;
    *) want="options=Options refusal=The game cannot be saved right now." ;;
  esac
  grep -q "DATUM_MENU engine $want" "$log" || { echo "ENGINE STRINGS NOT IN $locale: $(grep -o 'DATUM_MENU engine.*' "$log")"; status=1; }
  # No script runs while a video plays: the probe's clock jumps by the roll.
  played=$(sed -n 's/.*DATUM_MENU credits played=\([0-9]*\).*/\1/p' "$log" | head -n 1)
  [ "${played:-0}" -ge 10 ] || { echo "CREDITS ROLL DID NOT PLAY (played=${played:-none})"; status=1; }
  if grep -E "Resource '(textures/menu_(morrowind|newgame|loadgame|options|credits|exitgame)[a-z_]*\.dds|video/mw_credits\.bik)' not found|Failed to open video" "$log"; then
    echo "TITLE SCREEN RESOURCES MISSING"; status=1
  fi
  exit $status
fi

if [ -n "$dodge" ]; then
  # Every dodge its distance, and the whole list of them.
  status=0
  sed -n 's/.*DATUM_DODGERATE \(.*\)$/\1/p' "$log"
  grep -q 'DATUM_DODGERATE done ok=true .*dodges=36 ' "$log" || { echo "DODGE RATE CHECK FAILED at $dodge: $(grep -o 'DATUM_DODGERATE done.*' "$log" || echo 'not done')"; status=1; }
  exit $status
fi

if [ -n "$leap" ]; then
  status=0
  sed -n 's/.*DATUM_LEAPRATE \(.*\)$/\1/p' "$log"
  grep -q 'DATUM_LEAPRATE done ok=true .*leaps=38 ' "$log" || { echo "LEAP RATE CHECK FAILED at $leap: $(grep -o 'DATUM_LEAPRATE done.*' "$log" || echo 'not done')"; status=1; }
  exit $status
fi

if [ "$snares" = 1 ]; then
  status=0
  sed -n 's/.*DATUM_SNARES \(.*\)$/\1/p' "$log"
  grep -q 'DATUM_SNARES done ok=true checks=27 ' "$log" || { echo "SNARES CHECK FAILED: $(grep -o 'DATUM_SNARES done.*' "$log" || echo 'not done')"; status=1; }
  exit $status
fi

if [ "$perf" = 1 ]; then
  # N03: the measurement, with what it was measured on (roadmap, nonfunctional
  # acceptance). Only a run on the reference desktop counts: offscreen and
  # Xvfb runs use software rendering and check the probe, not the game.
  report="$out/perf-report.txt"
  {
    echo "Datum Stranding frame-time measurement (N03)"
    echo "date:        $(date -u +%Y-%m-%dT%H:%M:%SZ)"
    echo "display:     $display$( [ "$display" = native ] || echo ' (software rendering: not an N03 measurement)')"
    echo "os:          $(. /etc/os-release 2>/dev/null && echo "${PRETTY_NAME:-unknown}"), kernel $(uname -r)"
    echo "cpu:         $(sed -n 's/^model name[[:space:]]*: //p' /proc/cpuinfo | head -n 1), $(nproc) threads"
    echo "memory:      $(awk '/^MemTotal/ {printf "%.1f GiB", $2 / 1048576}' /proc/meminfo)"
    for k in Vendor Renderer Version; do
      printf '%-13s%s\n' "gl ${k,,}:" "$(sed -n "s/.*OpenGL $k: //p" "$log" | head -n 1)"
    done
    echo "engine:      $(tr '\n' ' ' < "$engine/resources/version")"
    echo "settings:    $(grep -E '^(resolution [xy]|window mode|vsync mode|framerate limit|viewing distance|antialiasing) = ' "$out/config/openmw/settings.cfg" | tr '\n' ';' | sed 's/;$//; s/;/; /g')"
    echo "level:       $(sed -n 's/.*DATUM_PERF start level=\([a-z]*\).*/\1/p' "$log" | head -n 1)"
    echo "warm-up:     $(sed -n 's/.*DATUM_PERF warmup done seconds=\([0-9.]*\).*/\1 s/p' "$log" | head -n 1)"
    sed -n 's/.*DATUM_PERF \(traversal=[0-9] ok=.*\)$/\1/p' "$log"
    sed -n 's/.*DATUM_PERF \(done .*\)$/\1/p' "$log"
  } > "$report"
  cat "$report"
  status=0
  for n in 1 2; do
    grep -q "DATUM_PERF traversal=$n ok=" "$log" || { echo "TRAVERSAL $n NOT RECORDED"; status=1; }
  done
  grep -q 'DATUM_PERF done ok=\(true\|false\) target=' "$log" || { echo "MEASUREMENT DID NOT COMPLETE: $(grep -o 'DATUM_PERF done.*' "$log")"; status=1; }
  if grep -q 'DATUM_PERF done .*worse_stalls=true' "$log"; then echo "STALLS WORSE ON THE SECOND TRAVERSAL"; fi
  [ "$status" = 0 ] || exit $status
  if grep -q 'DATUM_PERF done ok=true' "$log"; then echo "N03 TARGET MET ($display)"; exit 0; fi
  echo "N03 TARGET MISSED ($display)"; exit 3
fi

if [ -n "$face" ]; then
  # Every facial group was found on the test head and played; the captures
  # are judged by eye (asset pipeline: visual checks recorded separately).
  status=0
  for g in blink turn talk smile; do
    grep -q "DATUM_FACE play $g has=true" "$log" || { echo "FACE GROUP NOT PLAYED: $g"; status=1; }
  done
  grep -q 'DATUM_FACE time group=talk t=[0-9.]* playing=true' "$log" || { echo "FACE TALK DID NOT RUN"; status=1; }
  for shot in face-open face-blink face-turn face-turn-b face-talk face-smile face-morph-a face-morph-b face-morph-c face-morph-d; do
    [ -s "$out/$shot.png" ] || { echo "NO CAPTURE: $shot"; status=1; }
  done
  [ "$status" = 0 ] && echo "FACE PROBE DONE: compare $out/face-*.png"
  exit $status
fi

if [ -n "$studio" ]; then
  # The pictures are judged by eye; tools/gen_wiki_images.py --pick crops them.
  grep -q 'DATUM_STUDIO done ok=true' "$log" || { echo "STUDIO DID NOT FINISH"; exit 1; }
  echo "STUDIO DONE: $(ls "$out"/wiki-*.png | wc -l) pictures in $out"
  exit 0
fi

if [ -n "$kaue" ]; then
  # The bust was spawned and both views captured; the frame is judged by eye.
  status=0
  grep -q 'DATUM_KAUE spawned' "$log" || { echo "KAUE BUST NOT SPAWNED"; status=1; }
  for shot in kaue-frame kaue-side; do
    [ -s "$out/$shot.png" ] || { echo "NO CAPTURE: $shot"; status=1; }
  done
  [ "$status" = 0 ] && echo "KAUE CAPTURE DONE: $out/kaue-frame.png"
  exit $status
fi

if [ "$bump" = 1 ]; then
  # A save from another version: refused, no mission, the reason on screen.
  status=0
  grep -q 'DATUM_MISSION load refused reason=UNSUPPORTED_SAVE' "$log" || { echo "SAVE OF ANOTHER VERSION NOT REFUSED"; status=1; }
  case "$menulocale" in
    pt_BR) want="Este jogo salvo é de outra versão do jogo e não pode ser continuado. Comece um novo jogo." ;;
    *) want="This save is from another version of the game and cannot be continued. Start a new game." ;;
  esac
  grep -qF "DATUM_CONTENT_HUD shown=true text=$want mission=none" "$log" || { echo "REASON NOT SHOWN: $(grep -o 'DATUM_CONTENT_HUD.*' "$log")"; status=1; }
  [ "$display" != xvfb ] || [ -s "$out/content-invalid.png" ] || { echo "NO CAPTURE content-invalid"; status=1; }
  exit $status
fi

# A game run: the definition passed its check before play (N07).
grep -q 'DATUM_CONTENT ok=true errors=0' "$log" || { echo "CONTENT CHECK DID NOT PASS: $(grep -o 'DATUM_CONTENT ok.*' "$log")"; exit 1; }

if [ "$mission1" = 1 ]; then
  # C1.3b: mission 1 in every script, from its spawn to its report and save;
  # after --load, the save is still mission 1.
  grep "DATUM_M1 " "$log" || true
  if [ -n "$load" ]; then
    grep -q "DATUM_M1 done ok=true load=true " "$log" || { echo "MISSION 1 NOT RESTORED FROM THE SAVE"; exit 1; }
  else
    grep -q "DATUM_M1 done ok=true load=false " "$log" || { echo "MISSION 1 NOT COMPLETED"; exit 1; }
    grep -q "DATUM_CHECKPOINT autosave checkpoint=M1 ok=true" "$log" || { echo "MISSION 1 NOT SAVED"; exit 1; }
  fi
  exit 0
fi

if [ -n "$quarry" ]; then
  # C2.5: mission 3 from BASE, its survey on Easy or its creatures on Medium;
  # C2.7b: mission 4 likewise (DATUM_Q4), C4.3b mission 6 (DATUM_Q6), C4.5b
  # mission 7 (DATUM_Q7), C4.7b mission 8 (DATUM_Q8).
  q=DATUM_Q3; [ "$qmission" = flats-04 ] && q=DATUM_Q4; [ "$qmission" = watchpost-05 ] && q=DATUM_Q5; [ "$qmission" = orchard-06 ] && q=DATUM_Q6; [ "$qmission" = station-07 ] && q=DATUM_Q7; [ "$qmission" = boundary-08 ] && q=DATUM_Q8
  grep "$q \|DATUM_CUE \|DATUM_OUTSIDER \|DATUM_TALK \|DATUM_PUZZLE \|DATUM_RECORDS " "$log" || true
  grep -q "$q done ok=true base=$quarry level=${m1level:-easy} " "$log" || { echo "MISSION PROBE FAILED: $qmission $quarry ${m1level:-easy}"; exit 1; }
  exit 0
fi

if [ "$breach" = 1 ]; then
  # C5.4a, C6.8: mission 9 on Medium, its strip, the fall, the attack and the gap (BR02 to BR13).
  grep "DATUM_BR \|DATUM_BREACH " "$log" || true
  grep -q "DATUM_BR done ok=true level=${m1level:-medium} " "$log" || { echo "MISSION PROBE FAILED: breach-09"; exit 1; }
  exit 0
fi

if [ "$divide" = 1 ]; then
  # C5.8b: mission 10 on Medium, the crest and the duel up to his fall (DV02 to DV08);
  # C5.8c: his account, the last frame, the credits and the title screen (DV09);
  # C6.9: his charge, the jam's bursts, his pleas and the name (DV15 to DV18).
  grep "DATUM_DV \|DATUM_DIVIDE \|DATUM_BURST \|DATUM_KNOCK \|DATUM_TALK \|DATUM_ENDING " "$log" || true
  grep -q "DATUM_DV done ok=true level=${m1level:-medium} " "$log" || { echo "MISSION PROBE FAILED: divide-10"; exit 1; }
  exit 0
fi

if [ "$sawmill" = 1 ]; then
  # C7.7: the open job (OJ02 to OJ08).
  grep "DATUM_OJ \|DATUM_LASTJOB \|DATUM_ENC wake" "$log" || true
  grep -q "DATUM_OJ done ok=true level=${m1level:-medium} " "$log" || { echo "MISSION PROBE FAILED: sawmill-11"; exit 1; }
  exit 0
fi

if [ "$watchpost" = 1 ]; then
  # C3.4: mission 5 on Easy, its fence and its story (WP01 to WP05).
  grep "DATUM_WP \|DATUM_VIDEO \|DATUM_STORY " "$log" || true
  grep -q "DATUM_WP done ok=true level=easy " "$log" || { echo "MISSION PROBE FAILED: watchpost-05"; exit 1; }
  exit 0
fi

if [ "$cend" = 1 ]; then
  # C5.9: from the ninth visit, the divide to the title screen and the ENDED
  # save; from that save, the title screen alone.
  grep "DATUM_CE \|DATUM_CAMPAIGN \(finish\|loaded\)\|DATUM_ENDING " "$log" || true
  if grep -q "DATUM_CE done ok=true part=divide " "$log"; then
    grep -q "DATUM_CAMPAIGN finish ok=true" "$log" || { echo "CAMPAIGN NOT ENDED"; exit 1; }
    grep -q "DATUM_CHECKPOINT request checkpoint=ENDED" "$log" || { echo "END NOT SAVED"; exit 1; }
  elif grep -q "DATUM_CE done ok=true part=title " "$log"; then
    grep -q "DATUM_CAMPAIGN loaded stage=ENDED" "$log" || { echo "NOT THE END'S SAVE"; exit 1; }
  else
    echo "CAMPAIGN END NOT COMPLETED"; exit 1
  fi
  exit 0
fi

if [ "$campaign" = 1 ]; then
  # C1.5: mission 1 from a new game, the basement and the way up to Relay
  # Valley; after --load, the basement save restored.
  grep "DATUM_CP " "$log" || true
  if [ -n "$load" ]; then
    grep -q "DATUM_CP done ok=true load=true " "$log" || { echo "BASEMENT NOT RESTORED FROM THE SAVE"; exit 1; }
  else
    grep -q "DATUM_CP done ok=true load=false " "$log" || { echo "CAMPAIGN NOT COMPLETED"; exit 1; }
    grep -q "DATUM_CHECKPOINT autosave checkpoint=BASEMENT ok=true" "$log" || { echo "BASEMENT NOT SAVED"; exit 1; }
    # A click on the words picks, as a click beside them does (M6.10).
    if grep -q "DATUM_CP protagonist-forced" "$log"; then echo "A CLICK ON THE SURVEYOR'S NAME DID NOTHING"; exit 1; fi
  fi
  exit 0
fi

if [ -n "$route" ]; then
  grep "DATUM_ROUTE done" "$log" || true
  grep -q "DATUM_ROUTE done ok=true level=$route " "$log" || { echo "ROUTE NOT COMPLETED: $route"; exit 1; }
  # M6.4: the debrief in the run's language; after --load, reopened from the
  # save and checked again (a save from the other language's run included).
  case "$locale" in [Pp][Tt]*) title="Relatório do levantamento" ;; *) title="Survey report" ;; esac
  grep -q "DATUM_ROUTE delivery title $title" "$log" || { echo "DEBRIEF NOT IN $locale"; exit 1; }
  if [ -n "$load" ]; then
    grep -q "DATUM_ROUTE delivery load ok=true reloaded=true" "$log" || { echo "SAVE NOT LOADED: $load"; exit 1; }
    grep -q "DATUM_ROUTE delivery reload ok=true" "$log" || { echo "DEBRIEF NOT THE SAME AFTER THE LOAD"; exit 1; }
    if grep -q "DATUM_ROUTE delivery open " "$log"; then echo "A NEW GAME RAN INSTEAD OF THE LOAD"; exit 1; fi
  else
    # A03: the chosen surveyor wears their own body (after a load: the reload check).
    grep -q "DATUM_ROUTE body ok=true" "$log" || { echo "SURVEYOR BODY NOT WORN"; exit 1; }
  fi
  exit 0
fi

status=0
for marker in DATUM_PROBE DATUM_L10N DATUM_CALIB DATUM_DONE; do
  grep -q "$marker" "$log" || { echo "MISSING $marker"; status=1; }
done
grep -q 'DATUM_DOMAIN ok=true' "$log" || { echo "DOMAIN SELF-TEST FAILED"; status=1; }
grep -q 'DATUM_TERRAIN ok=true' "$log" || { echo "TERRAIN CHECK FAILED"; status=1; }
grep -q 'DATUM_TERRAIN_HOME ok=true' "$log" || { echo "HOME FIELD TERRAIN CHECK FAILED"; status=1; }
grep -q 'DATUM_TERRAIN_QUARRY ok=true' "$log" || { echo "QUARRY TERRAIN CHECK FAILED"; status=1; }
grep -q 'DATUM_TERRAIN_FLATS ok=true' "$log" || { echo "FLATS TERRAIN CHECK FAILED"; status=1; }
grep -q 'DATUM_TERRAIN_WATCHPOST ok=true' "$log" || { echo "WATCHPOST TERRAIN CHECK FAILED"; status=1; }
grep -q 'DATUM_TERRAIN_ORCHARD ok=true' "$log" || { echo "ORCHARD TERRAIN CHECK FAILED"; status=1; }
grep -q 'DATUM_TERRAIN_STATION ok=true' "$log" || { echo "STATION TERRAIN CHECK FAILED"; status=1; }
grep -q 'DATUM_TERRAIN_BOUNDARY ok=true' "$log" || { echo "BOUNDARY TERRAIN CHECK FAILED"; status=1; }
grep -q 'DATUM_TERRAIN_BREACH ok=true' "$log" || { echo "LOWER QUARTER TERRAIN CHECK FAILED"; status=1; }
grep -q 'DATUM_TERRAIN_DIVIDE ok=true' "$log" || { echo "DIVIDE TERRAIN CHECK FAILED"; status=1; }
grep -q 'DATUM_TERRAIN_SAWMILL ok=true' "$log" || { echo "SAWMILL TERRAIN CHECK FAILED"; status=1; }
grep -q 'DATUM_SPAWN ok=true' "$log" || { echo "NEW GAME DID NOT START AT THE ENTRY SPAWN"; status=1; }
grep -q 'DATUM_PROBE .*weather=foggy hour=17\.5' "$log" || { echo "NOT A FOGGY LATE AFTERNOON"; status=1; }
grep -q 'DATUM_PROBE .*thirdPerson=true shoulder=true ' "$log" || { echo "THE GAME DID NOT START IN THIRD PERSON OVER THE SHOULDER"; status=1; }
grep -q 'DATUM_LOCOMOTION .*ok=true' "$log" || { echo "WALK OR RUN SPEED OFF TARGET"; status=1; }
grep -q 'DATUM_JUMP .*ok=true' "$log" || { echo "JUMP NOT DISABLED"; status=1; }
for phase in ready mode=idle mode=walk mode=attack mode=die; do
  grep -q "DATUM_ANT $phase ok=true" "$log" || { echo "CREATURE CHECK FAILED: $phase"; status=1; }
done
# C2.4: the crooked-winged mutant's groups, and its rattle on the wings over a walk.
for phase in ready mode=rattle; do
  grep -q "DATUM_WINGED $phase ok=true" "$log" || { echo "WINGED MUTANT CHECK FAILED: $phase"; status=1; }
done
# C5.8a: Kauê's figure, with his shield and without it, and the shield's halves.
for phase in "ready ok=true record=ds_kaue " "ready ok=true record=ds_kaue_bare" "mode=walk ok=true" \
    "mode=back ok=true" "mode=talk ok=true record=ds_kaue " "mode=bash ok=true" "mode=hit ok=true" \
    "mode=talk ok=true record=ds_kaue_bare" "mode=die ok=true" "prop ok=true"; do
  grep -q "DATUM_KAUE_FIG $phase" "$log" || { echo "KAUE FIGURE CHECK FAILED: $phase"; status=1; }
done
grep -q 'DATUM_KIT base ok=true' "$log" || { echo "BASE STATION NOT ON B01"; status=1; }
n=$(grep -c 'DATUM_ENC population .*ok=true' "$log" || true)
[ "$n" -ge 7 ] || { echo "RUNTIME POPULATION CHECK FAILED ($n/7)"; status=1; }
for check in pursue strike retreat edge veto seen ring boundary-hard squeezed-between-two; do
  grep -q "DATUM_ENC $check ok=true" "$log" || { echo "ENCOUNTER CHECK FAILED: $check"; status=1; }
done
# M4b.1: Medium's and Hard's runs of a check both pass.
if grep 'DATUM_ENC .*ok=false' "$log"; then echo "ENCOUNTER CHECK FAILED"; status=1; fi
# C7.6: crouching, and through a shelter (domain/hide.lua).
for check in pace far-low far-upright near-low wall-low wall-upright shelter-through; do
  grep -q "DATUM_CROUCH $check ok=true" "$log" || { echo "CROUCH CHECK FAILED: $check"; status=1; }
done
for check in kit facao pistol noise empty brush brush-walk; do
  grep -q "DATUM_TOOLS $check ok=true" "$log" || { echo "FIELD TOOL CHECK FAILED: $check"; status=1; }
done
for check in forward back left right slope-up slope-down slope-path cooldown invulnerable wall setup-radius; do
  grep -q "DATUM_DODGE $check ok=true" "$log" || { echo "DODGE CHECK FAILED: $check"; status=1; }
done
grep -q "DATUM_LOAD live ok=true" "$log" || { echo "STATS CHANGE DURING A PURSUIT FAILED"; status=1; }
grep -q "DATUM_TIMER reset ok=true" "$log" || { echo "SETUP TIMER DID NOT RESET"; status=1; }
for check in carried placed; do
  grep -q "DATUM_BASE $check ok=true" "$log" || { echo "BASE CHECK FAILED: $check"; status=1; }
done
grep -q "DATUM_CHECKPOINT autosave checkpoint=ENTRY ok=true" "$log" || { echo "NO ENTRY CHECKPOINT AUTOSAVE"; status=1; }
grep -q "DATUM_CHECKPOINT autosave checkpoint=ACTIVE_BASE ok=true" "$log" || { echo "NO ACTIVE-BASE CHECKPOINT AUTOSAVE"; status=1; }
grep -q "DATUM_CHECKPOINT saved ok=true" "$log" || { echo "ACTIVATION DID NOT WRITE ONE SAVE"; status=1; }
for check in observe-approach wrong-phase setup reset missing rtk-nobase rtk-fix rtk-range weapon-facao weapon-pistol; do
  grep -q "DATUM_HUD $check ok=true" "$log" || { echo "HUD CHECK FAILED: $check"; status=1; }
done
# M3.1: the five marks observed in the engine, against the golden cases.
for id in P01 P02 P03 P04 P05; do
  grep -q "DATUM_OBS $id ok=true" "$log" || { echo "OBSERVATION CHECK FAILED: $id"; status=1; }
done
# Each accepted point but the last (the order varies) is named on the HUD and leaves the pending list.
n=$(grep -o 'DATUM_HUD accepted-P0[1-5] ok=true' "$log" | sort -u | wc -l)
[ "$n" -ge 4 ] || { echo "SURVEY HUD CHECK FAILED: accepted ($n of 4 points)"; status=1; }
if grep 'DATUM_HUD accepted-.* ok=false' "$log"; then echo "SURVEY HUD CHECK FAILED: accepted"; status=1; fi
grep -q "DATUM_SURVEY .*ok=true" "$log" || { echo "SURVEY DID NOT REACH THE RETURN"; status=1; }
for check in hands-busy outside-tolerance observing cancelled interrupted obstructed return already-recorded; do
  grep -q "DATUM_HUD $check ok=true" "$log" || { echo "SURVEY HUD CHECK FAILED: $check"; status=1; }
done
# M3.2: both paths and the route to the repeater walked, the clues read once each, the journal.
for path in sheltered weed-cut final-leg repeater; do
  grep -q "DATUM_PATH $path ok=true" "$log" || { echo "PATH NOT WALKED: $path"; status=1; }
done
for check in K01 K01-again K02 K03 K04; do
  grep -q "DATUM_CLUE $check ok=true" "$log" || { echo "CLUE CHECK FAILED: $check"; status=1; }
  grep -q "DATUM_JOURNAL $check ok=true" "$log" || { echo "JOURNAL CHECK FAILED: $check"; status=1; }
done
grep -q "DATUM_JOURNAL briefing ok=true" "$log" || { echo "NO BRIEFING AT THE SPAWN"; status=1; }
# M5.2: the protagonist choice before the briefing.
grep -q "DATUM_PROTAGONIST offered ok=true" "$log" || { echo "NO PROTAGONIST CHOICE AT THE START"; status=1; }
grep -q "DATUM_PROTAGONIST chosen ok=true" "$log" || { echo "PROTAGONIST NOT CHOSEN"; status=1; }
# A03: the second surveyor wears her own body (after the load: Xvfb, below).
grep -q "DATUM_PROTAGONIST body ok=true" "$log" || { echo "PROTAGONIST BODY CHECK FAILED: body"; status=1; }
grep -q "DATUM_HUD clue-found ok=true" "$log" || { echo "HUD CHECK FAILED: clue-found"; status=1; }
# The encounter in the field, with levels from the settings page (M4a.2).
for check in settings-easy spawn-medium detect cover dodge easy-pursuit easy-harmless easy-gone spawn-hard hard-gone dwell-levels; do
  grep -q "DATUM_FIELD $check ok=true" "$log" || { echo "FIELD CHECK FAILED: $check"; status=1; }
done
# Survival traps (M4b.2): set only out of sight, the snare, a spent trap, a
# fresh selection after a restore, and none left after Survival.
for check in waits-in-view crossed-in-view crossed set-out-of-sight snared spent released spent-twice second-set reselected left reentered left-again; do
  grep -q "DATUM_TRAP $check ok=true" "$log" || { echo "TRAP CHECK FAILED: $check"; status=1; }
done
grep -q "DATUM_HUD trap-snared ok=true" "$log" || { echo "HUD CHECK FAILED: trap-snared"; status=1; }
# The hunch (M4b.3), muted: it lights at 1.6 m walking and 5.0 m running,
# pointing ahead, stopping 0.5 s later avoids the snare, turned right it
# points left, and backing off re-arms it.
for check in hunch-set hunch-avoided; do
  grep -q "DATUM_TRAP $check ok=true" "$log" || { echo "TRAP CHECK FAILED: $check"; status=1; }
done
for check in dark walk left rearmed run; do
  grep -q "DATUM_HUNCH $check ok=true" "$log" || { echo "HUNCH CHECK FAILED: $check"; status=1; }
done
if grep 'DATUM_HUNCH .*ok=false' "$log"; then echo "HUNCH CHECK FAILED"; status=1; fi
if grep 'DATUM_TRAP .*ok=false' "$log"; then echo "TRAP CHECK FAILED"; status=1; fi
# Incapacitation restores the latest checkpoint (M4a.1): before the base is
# installed, and after two points.
for check in entry after-two; do
  grep -q "DATUM_RECOVERY $check ok=true" "$log" || { echo "RECOVERY CHECK FAILED: $check"; status=1; }
  grep -q "DATUM_HUD recovery-$check ok=true" "$log" || { echo "RECOVERY HUD CHECK FAILED: $check"; status=1; }
done
# The save checks press F5 and F9 in the game window: Xvfb only.
if [ "$display" = xvfb ]; then
  for check in "SAVE refused" "SAVE refuge" "LOAD restored" "TIMER activated" "HUD refused" "HUD toggle-off" "HUD toggle-on" \
      "SAVE after-survey" "LOAD after-survey" "JOURNAL restored" "PROTAGONIST body-after-load"; do
    grep -q "DATUM_$check ok=true" "$log" || { echo "PERSISTENCE CHECK FAILED: $check"; status=1; }
  done
  # The pack status, the map and the pause menu open and close with their keys (M3.3).
  for check in pack-survey map-survey map-rclick pause pack-range map-return pause-exposed pause-refuge; do
    grep -q "DATUM_MENU $check ok=true" "$log" || { echo "MENU CHECK FAILED: $check"; status=1; }
    grep -q "DATUM_MENU $check-closed ok=true" "$log" || { echo "MENU CHECK FAILED: $check-closed"; status=1; }
  done
  # The rest window closes at once, outside the refuge and in it (M4a.4).
  for check in exposed refuge; do
    grep -q "DATUM_REST $check ok=true" "$log" || { echo "REST CHECK FAILED: $check"; status=1; }
  done
  # The second surveyor picked with the 2 key (M5.2).
  grep -q "DATUM_PROTAGONIST chosen ok=true gender=fem key=true" "$log" || { echo "PROTAGONIST KEY CHECK FAILED"; status=1; }
  # A boundary attack repeated after the load (M4a.2).
  grep -q "DATUM_ENC veto-after-load ok=true" "$log" || { echo "ENCOUNTER CHECK FAILED: veto-after-load"; status=1; }
  # After the five points and the load (M4a.1).
  grep -q "DATUM_RECOVERY after-five ok=true" "$log" || { echo "RECOVERY CHECK FAILED: after-five"; status=1; }
  grep -q "DATUM_HUD recovery-after-five ok=true" "$log" || { echo "RECOVERY HUD CHECK FAILED: after-five"; status=1; }
fi
for wall in rock pump-house-wall pump-house-door brush through-stake through-shrub; do
  grep -q "DATUM_COLLIDE $wall ok=true" "$log" || { echo "COLLISION CHECK FAILED: $wall"; status=1; }
done
exit $status
