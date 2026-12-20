#!/usr/bin/env bash
set -u
APK="$GITHUB_WORKSPACE/apps/mudelati/Mudelati-1.0.apk"
SHOTS="$GITHUB_WORKSPACE/apps/mudelati/shots"
LOGS="$GITHUB_WORKSPACE/apps/mudelati/logs"
mkdir -p "$SHOTS" "$LOGS"

adb wait-for-device
adb shell wm dismiss-keyguard || true
adb install -r "$APK" > "$LOGS/install.txt" 2>&1
cat "$LOGS/install.txt"
adb shell pm list packages | grep mudelati || echo "package missing"

adb logcat -c
adb shell am start -n com.instinct.mudelati/.MainActivity
sleep 6
adb exec-out screencap -p > "$SHOTS/01-first-open.png"
adb shell uiautomator dump /sdcard/ui1.xml > /dev/null 2>&1 || true
adb pull /sdcard/ui1.xml "$LOGS/ui1.xml" > /dev/null 2>&1 || true

# open button tap (fallback coordinates for 1080x2340 @440dpi)
TAP="540 473"
if [ -f "$LOGS/ui1.xml" ]; then
  FOUND=$(python3 - "$LOGS/ui1.xml" <<'PY'
import re,sys
s=open(sys.argv[1],encoding='utf-8',errors='ignore').read()
for t in ['افتح موديل']:
    for m in re.finditer(r'text="%s"[^>]*bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"' % re.escape(t), s):
        x=(int(m.group(1))+int(m.group(3)))//2; y=(int(m.group(2))+int(m.group(4)))//2
        print(x,y); sys.exit(0)
PY
)
  if [ -n "$FOUND" ]; then TAP="$FOUND"; fi
fi
echo "tap: $TAP" >> "$LOGS/taps.txt"
adb shell input tap $TAP
sleep 3
adb exec-out screencap -p > "$SHOTS/02-file-picker.png"
adb shell dumpsys activity activities | grep -iE 'ResolverActivity|DocumentsUI|ChooserActivity' | head -5 > "$LOGS/picker.txt" 2>&1
adb shell input keyevent 4
sleep 2

# self test run
adb shell am force-stop com.instinct.mudelati
adb logcat -c
adb shell am start -n com.instinct.mudelati/.MainActivity --ez selftest true
sleep 3
adb exec-out screencap -p > "$SHOTS/03-viewer.png"
sleep 3
adb exec-out screencap -p > "$SHOTS/04-info-sheet.png"
sleep 3
adb exec-out screencap -p > "$SHOTS/05-wireframe.png"
sleep 4
adb exec-out screencap -p > "$SHOTS/06-light-preset.png"

adb logcat -d -s MUDELATI:I > "$LOGS/selftest.txt" 2>&1 || true
adb logcat -d | grep -iE 'FATAL EXCEPTION|AndroidRuntime.*Error|chromium.*Uncaught' > "$LOGS/errors.txt" 2>&1 || true
adb shell pidof com.instinct.mudelati > "$LOGS/pid.txt" 2>&1 || true
adb shell dumpsys package com.instinct.mudelati | grep -E 'versionName|firstInstallTime' > "$LOGS/pkg.txt" 2>&1 || true
ls -la "$SHOTS" "$LOGS"
