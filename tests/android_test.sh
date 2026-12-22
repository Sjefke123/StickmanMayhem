#!/usr/bin/env bash
# Installs an APK on the connected device/emulator and plays it with real touch events.
# Usage: tests/android_test.sh <apk> <output dir>
set -u
APK=$1; OUT=$2; P=com.stickmanmayhem.game; mkdir -p "$OUT"; R="$OUT/result.txt"; : > "$R"; FAIL=0
ok() { if [ "$1" = 0 ]; then echo "ok    $2" | tee -a "$R"; else echo "FAIL  $2" | tee -a "$R"; FAIL=1; fi; }
shot() { adb exec-out screencap -p > "$OUT/$1.png"; }
size() { read -r W H < <(python3 -c "import struct,sys;d=open('$OUT/$1.png','rb').read(24);print(*struct.unpack('>II',d[16:24]))"); }
t() { adb shell input tap $(( $1 * W / 2000 )) $(( $2 * H / 900 )); sleep "${3:-2}"; }           # coordinates on a 2000x900 screen
hold() { adb shell input swipe $(( $1 * W / 2000 )) $(( $2 * H / 900 )) $(( $3 * W / 2000 )) $(( $4 * H / 900 )) "$5"; }
alive() { [ -n "$(adb shell pidof $P | tr -d '\r')" ]; }
differ() { python3 - "$OUT/$1.png" "$OUT/$2.png" <<'PY'
import sys,hashlib
a,b=[open(f,'rb').read() for f in sys.argv[1:]]; sys.exit(0 if hashlib.md5(a).digest()!=hashlib.md5(b).digest() and min(len(a),len(b))>30000 else 1)
PY
}
lit() { python3 -c "
import sys
from PIL import Image; i=Image.open('$OUT/$1.png').convert('L'); h=i.histogram(); sys.exit(0 if sum(h[40:])>i.width*i.height*.02 else 1)"; }     # not a black screen
shown() { for _ in $(seq 20); do shot "$1"; lit "$1" && return 0; sleep 3; done; return 1; }
# The slow emulator shows "Pixel Launcher is not responding" on top of the game. Hide such windows; our own freezes are checked in the log below.
adb shell settings put global hide_error_dialogs 1; adb logcat -G 8M
adb shell settings put global window_animation_scale 0; adb shell settings put secure immersive_mode_confirmations confirmed
adb shell wm size 720x1600; adb shell wm density 280; sleep 10; adb shell input keyevent KEYCODE_HOME; sleep 5; adb logcat -c
echo "device: $(adb shell getprop ro.product.model | tr -d '\r'), Android $(adb shell getprop ro.build.version.release | tr -d '\r'), $(adb shell getprop ro.product.cpu.abilist | tr -d '\r')" | tee -a "$R"
I=$(adb install -r "$APK" 2>&1); echo "$I" | grep -q Success; ok $? "install"; echo "$I" | grep -i fail | tee -a "$R"
adb shell am start -W -n $P/com.godot.game.GodotApp | grep -E 'TotalTime|Status' | tee -a "$R"
for i in $(seq 90); do adb logcat -d | grep -q "sm: menu ready" && break; sleep 2; done
adb logcat -d | grep -q "sm: menu ready"; ok $? "launch reaches the menu"
[ $FAIL = 0 ] || { adb logcat -d -b all | grep -E "am_proc|am_kill|has died|Zygote.*exited|lmkd|killinfo|sm: |Displayed" | grep -vE "gms|adservices" | tail -40 | cut -c1-220; adb shell su 0 dmesg 2>/dev/null | grep -iE "oom|out of memory|killed process|sig(nal)? ?9" | tail -8 | cut -c1-220; adb shell cat /proc/meminfo | head -3; D=$(adb logcat -d -b events | grep am_proc_died | grep -m1 "$P" | sed -E 's/.*\[0,([0-9]+),.*/\1/'); echo "log of the process that died: $D"; adb logcat -d -b all | grep -E "[( ]$D[) ]|[ ,]$D[ ,]" | tail -45 | cut -c1-200; } | tee -a "$R"
front() { adb shell dumpsys window | grep -E "mCurrentFocus|mFocusedApp" | grep -q "$P"; }
for i in 1 2 3; do sleep 4; front && break; echo "note: another window was in front, starting again" | tee -a "$R"; adb shell am start -n $P/com.godot.game.GodotApp >/dev/null; done
for i in 1 2 3 4 5 6; do sleep 3; shot 1-first-start; size 1-first-start; [ "$W" -gt "$H" ] && break; done; [ "$W" -gt "$H" ]; ok $? "landscape ${W}x${H}"
t 1000 816 3; shot 2-menu; differ 1-first-start 2-menu; ok $? "touch closes the tutorial"
t 250 335 3; shot 3-modes; differ 2-menu 3-modes; ok $? "menu opens the mode list"
t 340 260 3; shot 4-setup; t 1010 834 7; shot 5-battle; adb logcat -d | grep -q "sm: battle"; ok $? "battle starts from the setup screen"
for i in $(seq 40); do adb logcat -d | grep -q "sm: fight" && break; sleep 2; done
hold 210 700 330 700 1500; shot 6-moved; for i in 1 2 3 4; do t 1670 770 0; done; t 1870 710 0; t 1700 600 0; t 1874 545 1; shot 7-fight
adb logcat -d | grep -q "sm: touch input"; ok $? "joystick and buttons reach the fighter"
adb shell dumpsys audio | grep -A3 -i "players:" | head -4 >> "$R"; adb shell dumpsys audio | grep -iE "state:started" | grep -q "u/pid"; ok $? "audio track is playing"
adb shell input keyevent KEYCODE_HOME; sleep 3; alive; ok $? "stays alive in the background"
adb shell am start -n $P/com.godot.game.GodotApp >/dev/null; sleep 3; shown 8-resumed && alive; ok $? "resumes and draws the game again"
adb logcat -d | grep -q "sm: paused"; ok $? "battle pauses in the background"
adb shell settings put system accelerometer_rotation 0; adb shell settings put system user_rotation 3; sleep 3; shown 9-rotated; ok $? "draws after rotating"; size 9-rotated; [ "$W" -gt "$H" ]; ok $? "stays landscape after rotating 180 degrees"; adb shell settings put system user_rotation 1
adb shell input keyevent KEYCODE_BACK; sleep 1; alive; ok $? "back button does not kill the game"
adb logcat -d > "$OUT/logcat1.txt"; adb shell am force-stop $P; sleep 1; adb logcat -c; adb shell am start -W -n $P/com.godot.game.GodotApp >/dev/null
for i in $(seq 90); do adb logcat -d | grep -q "sm: menu ready" && break; sleep 2; done; sleep 3; shot 10-restarted
adb logcat -d | grep -q "sm: save loaded runs=[2-9]"; ok $? "progress is still there after a restart"
for s in 1080x2400 1440x3120 1200x1920; do adb shell wm size $s; sleep 5; shot "size-$s"; alive; ok $? "screen size $s"; done; adb shell wm size reset
adb shell dumpsys meminfo $P | grep -E "TOTAL PSS|TOTAL:" | head -1 | tee -a "$R"
adb logcat -d > "$OUT/logcat.txt"; ! grep -E "FATAL EXCEPTION|SCRIPT ERROR|Fatal signal" "$OUT/logcat.txt" "$OUT/logcat1.txt"; ok $? "no crashes or script errors in the log"
! grep -E "ANR in $P" "$OUT/logcat.txt" "$OUT/logcat1.txt"; ok $? "the game never froze"
grep -hE "ANR in|lowmemorykiller|lmkd|Fatal signal|>>> .* <<<|backtrace|  #[0-9]+ pc|has died|Killing [0-9]+:|Force finishing|WIN DEATH|sm: " "$OUT/logcat1.txt" | grep -vE "adservices|gms" | tail -70 > "$OUT/why.txt"; adb shell dumpsys activity exit-info $P 2>/dev/null | grep -E "reason=|description=|timestamp=" | head -20 >> "$OUT/why.txt"
for f in "$OUT"/*.png; do python3 -c "
import sys
try:
  from PIL import Image; i=Image.open('$f').convert('RGB'); i.thumbnail((640,640)); i.save('$f'[:-4]+'.jpg',quality=45)
except ImportError: pass"; done
exit $FAIL
