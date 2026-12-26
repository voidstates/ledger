"""Drive the real Android window using accessibility bounds; retain evidence."""
from pathlib import Path
import re
import subprocess
import sys
import time
import xml.etree.ElementTree as ET

APP = "com.voidstates.ledger.bento"
evidence = Path("build-android/android-smoke")
evidence.mkdir(parents=True, exist_ok=True)


def adb(*args):
    return subprocess.check_output(["adb", *args])


def snapshot(name):
    adb("shell", "uiautomator", "dump", "/sdcard/ledger-bento.xml")
    xml = adb("shell", "cat", "/sdcard/ledger-bento.xml")
    (evidence / (name + ".xml")).write_bytes(xml)
    (evidence / (name + ".png")).write_bytes(adb("exec-out", "screencap", "-p"))
    return ET.fromstring(xml)


def control(tree, label):
    for node in tree.iter("node"):
        description = node.get("content-desc", "")
        if label == node.get("text") or description == label or description.startswith(label + ", "):
            match = re.fullmatch(r"\[(\d+),(\d+)\]\[(\d+),(\d+)\]", node.get("bounds", ""))
            if match and node.get("enabled") == "true":
                left, top, right, bottom = map(int, match.groups())
                if right > left and bottom > top:
                    return ((left + right) // 2, (top + bottom) // 2)
    raise AssertionError("Missing accessible control: " + label)


def tap(tree, label):
    x, y = control(tree, label)
    adb("shell", "input", "tap", str(x), str(y))
    time.sleep(0.6)


def dismiss_keyboard():
    state = adb("shell", "dumpsys", "input_method").decode(errors="replace")
    if re.search(r"(?:mInputShown|mIsInputViewShown|isInputViewShown)=true", state):
        adb("shell", "input", "keyevent", "KEYCODE_BACK")
        time.sleep(0.6)


def reveal(tree, label, name):
    screen = re.search(r"(\d+)x(\d+)", adb("shell", "wm", "size").decode())
    assert screen, "Cannot read emulator screen size"
    width, height = map(int, screen.groups())
    for attempt in range(6):
        try:
            control(tree, label)
            return tree
        except AssertionError:
            if attempt == 5:
                raise
            adb("shell", "input", "swipe", str(width // 2), str(height * 7 // 10),
                str(width // 2), str(height * 4 // 10), "350")
            time.sleep(0.4)
            tree = snapshot(name)
    raise AssertionError("Cannot reveal " + label)


try:
    adb("install", sys.argv[1])
    adb("shell", "svc", "wifi", "disable")
    adb("shell", "svc", "data", "disable")
    adb("logcat", "-c")
    adb("shell", "am", "start", "-W", "-n", APP + "/org.qtproject.qt.android.bindings.QtActivity")
    for attempt in range(20):
        tree = snapshot("welcome")
        try:
            control(tree, "Start offline")
            break
        except AssertionError:
            time.sleep(1)
    tap(tree, "Start offline")
    tree = snapshot("home")
    control(tree, "Overview")
    tree = reveal(tree, "Total balance", "home-balances")
    for label in ("Plan", "Activity", "Budgets", "Home"):
        tap(tree, label)
        tree = snapshot(label.lower())
    tap(tree, "Activity")
    tree = snapshot("activity-search")
    tree = reveal(tree, "Search transactions and accounts", "activity-search-visible")
    tap(tree, "Add")
    tree = snapshot("add-transaction")
    dismiss_keyboard()
    tree = snapshot("entry-keyboard-dismissed")
    tree = reveal(tree, "Payee / description", "add-transaction-fields")
    control(tree, "Save")
    tree = reveal(tree, "Who was it for?", "entry-payee-field")
    tap(tree, "Who was it for?")
    tree = snapshot("entry-with-keyboard")
    control(tree, "Who was it for?")
    control(tree, "Save")
    dismiss_keyboard()
    tree = snapshot("entry-ready-for-calendar")
    tree = reveal(tree, "Calendar", "entry-calendar-control")
    tap(tree, "Calendar")
    tree = snapshot("date-calendar")
    control(tree, "Today")
    tap(tree, "Today")
    tree = snapshot("calendar-date-selected")
    tap(tree, "Cancel")
    snapshot("cancelled-transaction")
    adb("shell", "am", "force-stop", APP)
    adb("shell", "am", "start", "-W", "-n", APP + "/org.qtproject.qt.android.bindings.QtActivity")
    time.sleep(1)
    tree = snapshot("relaunch")
    control(tree, "Start offline")
    assert adb("shell", "pidof", APP).strip(), "Ledger did not survive relaunch"
finally:
    logs = adb("logcat", "-d").decode(errors="replace")
    (evidence / "logcat.txt").write_text(logs)
    if re.search(r"Failed to load component|QQmlApplicationEngine failed|FATAL EXCEPTION|qrc:/\S+:\d+:\d+:", logs):
        raise AssertionError("Android crash or QML warning; see logcat.txt")
