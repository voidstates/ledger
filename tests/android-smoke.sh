#!/usr/bin/env bash
set -euo pipefail

apk=$1
app=com.voidstates.ledger
evidence=build/android-smoke
mkdir -p "$evidence"

adb install "$apk"
adb logcat -c
adb shell am start -W -n "$app/org.qtproject.qt.android.bindings.QtActivity"

for attempt in {1..20}; do
    adb shell uiautomator dump /sdcard/ledger-window.xml > /dev/null || true
    adb pull /sdcard/ledger-window.xml "$evidence/window.xml" > /dev/null || true
    if test -s "$evidence/window.xml" && grep -Eq 'Add transaction|Load sample data' "$evidence/window.xml"; then
        break
    fi
    sleep 1
done

adb exec-out screencap -p > "$evidence/window.png"
adb logcat -d > "$evidence/logcat.txt"
grep -Eq 'Add transaction|Load sample data' "$evidence/window.xml"
if grep -E 'Failed to load component|qrc:/[^ ]+:[0-9]+:[0-9]+:' "$evidence/logcat.txt"; then
    exit 1
fi
