#!/usr/bin/env bash
# The app in the Android emulator: does it start, play, turn and open its menu, with pictures of every page. Needs a ticket (~6 min),
# 4 GB of free memory and the APK of ABI=x86_64 scripts/build_android.sh. After test_android.sh of ActRaiser 2 Enhanced.
#   EMU=<emulator.sh of that project> bash scripts/test_android.sh test-x86_64.apk ROM.sfc NEW_FOLDER       LOOK at the pictures.
# Not a phone: no Bluetooth controller, no real touch, and its speed says nothing.
set -euo pipefail
APK="$1"; ROM="$2"; N="$3"; I=recomp.cybernator; F=/data/data/$I/files; bad=0
[ ! -e "$N" ] || { echo "$N exists" >&2; exit 1; }
! pgrep qemu-system > /dev/null || { echo "an emulator is running already: not touched" >&2; exit 1; }
mkdir -p "$N"; . "$HOME/android/env.sh"
trap 'bash "$EMU" stop > /dev/null 2>&1 || true' EXIT
bash "$EMU" start
a () { adb -s emulator-5580 "$@"; }
shot () { bash "$EMU" shot "$N/$1.png"; }
alive () { if [ -n "$(a shell pidof $I | tr -d '\r' || true)" ]; then echo "ok   $1"; else echo "FAIL $1: the app has closed"; a logcat -d -b crash | tail -25; a logcat -d -s Cybernator:* | tail -40; exit 1; fi; }
turn () { a shell settings put system accelerometer_rotation 0; a shell settings put system user_rotation "$1"; sleep 5; }
tap () { a shell input swipe "$1" "$2" "$(($1 + 2))" "$2" "${3:-130}"; sleep 1; }          # a finger stays a moment
differ () { if cmp -s "$N/$1.png" "$N/$2.png"; then echo "FAIL $3"; bad=1; else echo "ok   $3"; fi; }
sleep 8; a wait-for-device
a shell setprop debug.hwui.drawing_enabled 1        # this Android image does not draw an app's own views otherwise
a uninstall $I > /dev/null 2>&1 || true; a install "$APK" | tail -1; a logcat -c -b all || true
turn 1
a shell am start -W -n $I/recomp.host.GameActivity | grep -i "status\|TotalTime"; sleep 20; alive "start window without a ROM"; shot apk_start_no_rom
a shell am force-stop $I
U="$(a shell stat -c %u $F | tr -d '\r')"; a shell mkdir -p $F/roms
a push "$ROM" "$F/roms/Cybernator (USA).sfc" | tail -1; T="$(mktemp)"; printf '%s' "$F/roms/Cybernator (USA).sfc" > "$T"; a push "$T" $F/rom.cfg | tail -1; rm -f "$T"
a shell chown -R "$U:$U" $F/roms $F/rom.cfg; a shell restorecon -R $F/roms $F/rom.cfg       # as the file chooser leaves it
a shell am start -W -n $I/recomp.host.GameActivity > /dev/null; sleep 15; alive "start window with the ROM"; shot apk_start
for how in "swipe 2107 970 2109 971 250" "swipe 2107 900 2109 901 250" "keyevent KEYCODE_ENTER" "keyevent KEYCODE_BUTTON_START"; do
  a shell input $how; sleep 3; shot apk_hint; ! cmp -s "$N/apk_hint.png" "$N/apk_start.png" && { echo "ok   PLAY by: $how"; break; }
done
differ apk_start apk_hint "PLAY starts the game"; for t in 1 2 3 4 5 6 7; do sleep 2; shot hint_$t; done; alive "the game runs"
# The places are PadLayout's for 2340 x 1080 and 1080 x 2340.
menu () { tap 225 108 500; }; down () { tap 225 801; }; ok () { tap 2115 540; }; back () { tap 2115 770; }     # with the menu open
shot apk_sideways; tap 108 65 600; shot apk_settings; differ apk_sideways apk_settings "MENU opens the menu"
ok; shot apk_picture; back
down; ok; shot apk_widescreen; back
down; ok; shot apk_accessibility; back
down; down; ok; shot apk_controls; down; ok; shot apk_controller; back; back
down; ok; shot apk_gameoptions; back
down; ok; ok; sleep 2; shot apk_savestates; back
tap 1170 304; shot tapped; differ apk_settings tapped "a line can be tapped"; back; menu; sleep 1; shot closed; differ apk_settings closed "MENU closes the menu"; alive "every page"
turn 0; sleep 3; shot apk_upright; tap 540 1237 600; shot apk_upright_settings; differ apk_upright apk_upright_settings "MENU opens the menu upright"; tap 540 1237 500; alive "upright"
turn 1; sleep 3; for t in 1 2 3; do tap 2167 388 200; done; sleep 4; shot after_start; alive "START by touch"
a shell input keyevent KEYCODE_HOME; sleep 5; a shell am start -n $I/recomp.host.GameActivity > /dev/null; sleep 5; shot back_again; alive "left and come back"
a logcat -d -s Cybernator:* SDL:* AndroidRuntime:E DEBUG:F > "$N/log.txt" || true
[ "$bad" = 0 ] || exit 1
echo "look at the pictures in $N"
