#!/usr/bin/env bash
set -euo pipefail

apk=$1
app=com.voidstates.ledger
evidence=build/android-smoke
mkdir -p "$evidence"

adb install "$apk"
adb logcat -c
trap 'adb logcat -d > "$evidence/logcat.txt"' EXIT
adb shell am start -W -n "$app/$app.LedgerActivity"

for attempt in {1..20}; do
    adb shell uiautomator dump /sdcard/ledger-window.xml > /dev/null || true
    adb pull /sdcard/ledger-window.xml "$evidence/window.xml" > /dev/null || true
    if test -s "$evidence/window.xml" && grep -Fq 'Available balance' "$evidence/window.xml"; then
        break
    fi
    sleep 1
done

adb exec-out screencap -p > "$evidence/window.png"
grep -Fq 'Available balance' "$evidence/window.xml"

tap_control() {
    local file=$1 label=$2
    local center x y
    center=$(python - "$file" "$label" <<'PYTHON'
import re
import sys
import xml.etree.ElementTree as ET

file, label = sys.argv[1:]
for node in ET.parse(file).iter("node"):
    if label not in (node.get("text"), node.get("content-desc")):
        continue
    bounds = re.fullmatch(r"\[(\d+),(\d+)\]\[(\d+),(\d+)\]", node.get("bounds", ""))
    if bounds:
        left, top, right, bottom = map(int, bounds.groups())
        if right > left and bottom > top:
            print((left + right) // 2, (top + bottom) // 2)
            sys.exit(0)
sys.exit(1)
PYTHON
)
    read -r x y <<< "$center"
    adb shell input tap "$x" "$y"
}

dump_screen() {
    adb shell uiautomator dump /sdcard/ledger-window.xml > /dev/null
    adb pull /sdcard/ledger-window.xml "$1" > /dev/null
}

read -r screen_width screen_height < <(adb shell wm size | tail -1 | tr -d '\r' | sed -E 's/.*: ([0-9]+)x([0-9]+)/\1 \2/')
adb shell input swipe "$((screen_width / 2))" "$((screen_height * 3 / 4))" "$((screen_width / 2))" "$((screen_height / 2))" 350
dump_screen "$evidence/home-scrolled.xml"
grep -Fq 'Cash flow' "$evidence/home-scrolled.xml"
tap_control "$evidence/home-scrolled.xml" 'Open navigation'
sleep 1
adb shell input swipe "$((screen_width / 2))" "$((screen_height * 4 / 5))" "$((screen_width / 2))" "$((screen_height / 3))" 350
dump_screen "$evidence/drawer.xml"
tap_control "$evidence/drawer.xml" Settings
dump_screen "$evidence/settings.xml"
grep -Fq 'Update Ledger' "$evidence/settings.xml"
installed_version=$(adb shell dumpsys package "$app" |
    tr -d '\r' | awk -F= '$1 ~ /^ *versionName$/ && !seen++ {print $2}')
test -n "$installed_version"
grep -Fq "Installed version $installed_version" "$evidence/settings.xml"
grep -Fq "Connect Google Drive" "$evidence/settings.xml"
adb exec-out screencap -p > "$evidence/settings.png"
adb logcat -d > "$evidence/logcat.txt"
grep -Fq 'Available balance' "$evidence/window.xml"
if grep -E 'Failed to load component|qrc:/[^ ]+:[0-9]+:[0-9]+:' "$evidence/logcat.txt"; then
    exit 1
fi
