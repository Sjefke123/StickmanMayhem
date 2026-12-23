#!/usr/bin/env bash
# Leaves the game and comes back many times, in the menu and in a battle, and checks that it draws again every time.
# Usage: tests/android_resume.sh <apk> <output dir> [times]
set -u
APK=$1; OUT=$2; N=${3:-10}; P=com.stickmanmayhem.game; A=$P/com.godot.game.GodotApp; mkdir -p "$OUT"; R="$OUT/result.txt"; : > "$R"; BAD=0
say() { echo "$*" | tee -a "$R"; }
lit() { adb exec-out screencap -p > "$OUT/s.png"; python3 -c "
import sys
from PIL import Image; i=Image.open('$OUT/s.png').convert('L'); h=i.histogram(); sys.exit(0 if i.width>i.height and sum(h[40:])>i.width*i.height*.02 else 1)"; }
shown() { for _ in $(seq "$1"); do lit && return 0; sleep 1.5; done; return 1; }
adb root >/dev/null 2>&1; adb wait-for-device; adb shell settings put global hide_error_dialogs 1; adb shell settings put secure immersive_mode_confirmations confirmed; adb logcat -G 8M
adb shell wm size 720x1600; adb shell wm density 280; sleep 8
say "device: Android $(adb shell getprop ro.build.version.release | tr -d '\r') (API $(adb shell getprop ro.build.version.sdk | tr -d '\r'))"
adb install -r "$APK" 2>&1 | tail -1 | tee -a "$R"; adb logcat -c; adb shell am start -W -n $A >/dev/null
for _ in $(seq 90); do adb logcat -d | grep -q "sm: menu ready" && break; sleep 2; done
shown 30 || { say "FAIL  first start"; BAD=1; adb logcat -d -b all > "$OUT/first.txt"; grep -E "am_proc|am_kill|has died|Zygote.*exited|lmkd|killinfo|sm: |Displayed" "$OUT/first.txt" | grep -vE "gms|adservices" | tail -40 | cut -c1-220 | tee -a "$R"; adb shell su 0 dmesg 2>/dev/null | grep -iE "oom|out of memory|killed process|sig(nal)? ?9" | tail -8 | cut -c1-220 | tee -a "$R"; adb shell cat /proc/meminfo | head -3 | tee -a "$R"; }
# a setting that changes while the game starts, or while it runs, must not close it
adb shell am force-stop $P; adb logcat -c; adb shell am start -n $A >/dev/null; p0=; for _ in $(seq 60); do p0=$(adb shell pidof $P | tr -d '\r'); [ -n "$p0" ] && break; sleep .3; done; sleep .5
O=com.android.internal.display.cutout.emulation.corner
adb shell settings put system font_scale 1.15; sleep 1; adb shell cmd overlay enable $O; sleep 1; adb shell cmd uimode night yes >/dev/null
for _ in $(seq 40); do adb logcat -d | grep -q "sm: menu ready" && break; sleep 2; done; shown 20; L=$?
adb shell settings put system font_scale 1.0; adb shell cmd overlay disable $O; adb shell cmd uimode night no >/dev/null; sleep 6; shown 20 || L=1
p1=$(adb shell pidof $P | tr -d '\r'); API=$(adb shell getprop ro.build.version.sdk | tr -d '\r')
if [ -n "$p1" ] && [ $L = 0 ] && [ "$p0" = "$p1" ]; then say "ok    changing settings does not close the game"
elif [ -n "$p1" ] && [ $L = 0 ] && [ "$API" -le 30 ] && adb logcat -d | grep -q "Starting again after a relaunch"; then say "ok    changing settings: the game starts again by itself"   # this Android gives no other way
else BAD=1; say "FAIL  changing settings closes the game ($p0 -> $p1, dark $L)"; adb logcat -d -b all | grep -iE "relaunch|Force quit|config changes" | tail -12 | cut -c1-300 | tee -a "$R"; fi
for i in $(seq "$N"); do
  p0=$(adb shell pidof $P | tr -d '\r')
  if [ $((i % 3)) = 0 ]; then adb shell input keyevent KEYCODE_SLEEP; sleep 2; adb shell input keyevent KEYCODE_WAKEUP; adb shell wm dismiss-keyguard; else adb shell input keyevent KEYCODE_HOME; sleep $((i % 4 + 1)); fi
  adb shell am start -n $A >/dev/null 2>&1; T0=$SECONDS
  if shown 25; then p1=$(adb shell pidof $P | tr -d '\r'); say "ok    return $i draws after $((SECONDS-T0)) s$([ "$p0" != "$p1" ] && echo ' (app was restarted)')"
  else BAD=1; say "FAIL  return $i stays black"; cp "$OUT/s.png" "$OUT/black-$i.png"
    adb shell debuggerd -j "$(adb shell pidof $P | tr -d '\r')" 2>/dev/null | grep -A22 -E '"GLThread|"main"' > "$OUT/stack-$i.txt"
    adb shell dumpsys SurfaceFlinger --list 2>/dev/null | grep -i stickman > "$OUT/layers-$i.txt"; adb shell dumpsys window windows | grep -E "mCurrentFocus|mFocusedApp" >> "$OUT/layers-$i.txt"
    say "  rotating: $(adb shell settings put system accelerometer_rotation 0; adb shell settings put system user_rotation $((i % 2 * 2 + 1)); sleep 4; lit && echo helps || echo 'does not help')"
  fi
done
adb logcat -d > "$OUT/log.txt"; ! grep -E "AndroidRuntime: Process: $P|SCRIPT ERROR|Fatal signal.*(stickman|godot|GLThread)|ANR in $P" "$OUT/log.txt" | tee -a "$R" | grep -q . || BAD=1
[ $BAD = 0 ] && say "all good" || say "FAIL"; exit $BAD
