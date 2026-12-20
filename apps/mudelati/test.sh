#!/usr/bin/env bash
set -u
APK="$GITHUB_WORKSPACE/apps/mudelati/Mudelati-1.0.apk"
SHOTS="$GITHUB_WORKSPACE/apps/mudelati/shots"
LOGS="$GITHUB_WORKSPACE/apps/mudelati/logs"
mkdir -p "$SHOTS" "$LOGS"
rm -f "$SHOTS"/*.png

adb wait-for-device
adb shell wm dismiss-keyguard || true
adb shell wm size 1170x2532
adb shell wm density 480
sleep 3
adb shell wm size > "$LOGS/screen.txt" 2>&1 || true
adb shell wm density >> "$LOGS/screen.txt" 2>&1 || true

adb install -r "$APK" > "$LOGS/install.txt" 2>&1
cat "$LOGS/install.txt"

waitlog () {
  for _ in $(seq 1 $(( $2 * 2 ))); do
    if adb logcat -d -s MUDELATI:I 2>/dev/null | grep -q "$1"; then return 0; fi
    sleep 0.5
  done
  return 1
}

dump () {
  adb shell uiautomator dump "/sdcard/$1.xml" > /dev/null 2>&1
  adb pull "/sdcard/$1.xml" "$LOGS/$1.xml" > /dev/null 2>&1
}

pick () {
  python3 "$GITHUB_WORKSPACE/apps/mudelati/pickxy.py" "$1" "$LOGS/$2.xml"
}

adb shell am force-stop com.instinct.mudelati
adb logcat -c
adb shell am start -n com.instinct.mudelati/.MainActivity
sleep 6
adb exec-out screencap -p > "$SHOTS/01-first-open.png"

adb push "$GITHUB_WORKSPACE/apps/mudelati/duck.glb" /sdcard/Download/duck.glb > /dev/null 2>&1
adb shell am broadcast -a android.intent.action.MEDIA_SCANNER_SCAN_FILE -d file:///sdcard/Download/duck.glb > /dev/null 2>&1

SIZE=$(adb shell wm size | grep -o '[0-9]*x[0-9]*' | tail -1)
W=${SIZE%x*}
H=${SIZE#*x}
TX=$((W * 44 / 100))
TY=$((H * 67 / 100))
echo "screen: $W x $H  tap: $TX $TY" >> "$LOGS/taps.txt"
adb shell input tap "$TX" "$TY"
sleep 5
adb shell dumpsys activity activities | grep -iE 'mResumedActivity|topResumedActivity' | head -3 > "$LOGS/picker.txt" 2>&1
adb exec-out screencap -p > "$SHOTS/02-file-picker.png"

dump ui2
P=$(pick 'show roots' ui2)
echo "roots_tap: ${P:-none}" >> "$LOGS/taps.txt"
if [ -n "$P" ]; then adb shell input tap $P; sleep 2; fi

dump ui3
P=$(pick 'downloads' ui3)
echo "downloads_tap: ${P:-none}" >> "$LOGS/taps.txt"
if [ -n "$P" ]; then adb shell input tap $P; sleep 3; fi

dump ui4
SEL=$(pick 'duck' ui4)
echo "picker_select: ${SEL:-none}" >> "$LOGS/taps.txt"
if [ -n "$SEL" ]; then
  adb shell input tap $SEL
  sleep 8
  adb exec-out screencap -p > "$SHOTS/03-opened-file.png"
  dump ui5
fi

adb shell input keyevent 4
sleep 2

adb shell am force-stop com.instinct.mudelati
adb logcat -c
adb shell am start -n com.instinct.mudelati/.MainActivity --ez selftest true
if waitlog 'SELFTEST loaded' 25; then sleep 0.7; adb exec-out screencap -p > "$SHOTS/04-viewer.png"; fi
if waitlog 'SELFTEST sheet_open' 25; then sleep 1.2; adb exec-out screencap -p > "$SHOTS/05-info-sheet.png"; fi
if waitlog 'SELFTEST wire' 25; then sleep 1.2; adb exec-out screencap -p > "$SHOTS/06-wireframe.png"; fi
if waitlog 'SELFTEST done' 25; then sleep 1.2; adb exec-out screencap -p > "$SHOTS/07-light-preset.png"; fi

adb logcat -d -s MUDELATI:I > "$LOGS/selftest.txt" 2>&1 || true
adb logcat -d | grep -iE 'FATAL EXCEPTION|AndroidRuntime.*Error|chromium.*Uncaught' > "$LOGS/errors.txt" 2>&1 || true
adb shell pidof com.instinct.mudelati > "$LOGS/pid.txt" 2>&1 || true
adb shell dumpsys package com.instinct.mudelati | grep -E 'versionName|firstInstallTime' > "$LOGS/pkg.txt" 2>&1 || true
adb shell wm size > "$LOGS/screen.txt" 2>&1 || true
ls -la "$SHOTS" "$LOGS"
