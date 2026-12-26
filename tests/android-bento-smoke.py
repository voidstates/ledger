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
        if label in (node.get("text"), node.get("content-desc")):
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
    screen = re.search(r"(\d+)x(\d+)", adb("shell", "wm", "size").decode())
    assert screen, "Cannot read emulator screen size"
    width, height = map(int, screen.groups())
    for attempt in range(5):
        try:
            control(tree, "Total balance")
            break
        except AssertionError:
            adb("shell", "input", "swipe", str(width // 2), str(height * 7 // 10),
                str(width // 2), str(height * 4 // 10), "350")
            time.sleep(0.4)
            tree = snapshot("home-balances")
    control(tree, "Total balance")
    for label in ("Plan", "Activity", "Budgets", "Home"):
        tap(tree, label)
        tree = snapshot(label.lower())
    tap(tree, "Activity")
    tree = snapshot("activity-search")
    control(tree, "Search transactions and accounts")
    tap(tree, "Add")
    tree = snapshot("add-transaction")
    control(tree, "Payee / description")
    control(tree, "Save")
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
