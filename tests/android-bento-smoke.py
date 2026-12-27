"""Drive the real Android window using accessibility bounds; retain evidence."""
from pathlib import Path
import re
import os
import json
import tempfile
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


def viewport(tree, name):
    for node in tree.iter("node"):
        if name + ".ScrollBar" not in node.get("resource-id", ""):
            continue
        match = re.fullmatch(r"\[(\d+),(\d+)\]\[(\d+),(\d+)\]", node.get("bounds", ""))
        if match:
            left, top, right, bottom = map(int, match.groups())
            if bottom - top >= 44 and bottom - top > right - left:
                return top, bottom
    return None


def form_viewport(tree):
    return viewport(tree, "entryForm")


def control(tree, label):
    for node in tree.iter("node"):
        description = node.get("content-desc", "")
        if label == node.get("text") or description == label or description.startswith(label + ", "):
            match = re.fullmatch(r"\[(\d+),(\d+)\]\[(\d+),(\d+)\]", node.get("bounds", ""))
            if match and node.get("enabled") == "true":
                left, top, right, bottom = map(int, match.groups())
                if right > left and bottom > top:
                    # Qt can expose nested controls beyond a clipped Flickable.
                    resource = node.get("resource-id", "")
                    clip = (form_viewport(tree) if "entryForm." in resource else
                            viewport(tree, "mainScroll") if "mainScroll." in resource else None)
                    if clip and "mainScroll." in resource:
                        # The floating dock overlays the feed. Reveal fields above it
                        # before tapping, rather than activating a navigation icon.
                        dock_tops = []
                        for tab in tree.iter("node"):
                            if "mobileNav" not in tab.get("resource-id", ""):
                                continue
                            bounds = re.fullmatch(r"\[(\d+),(\d+)\]\[(\d+),(\d+)\]", tab.get("bounds", ""))
                            if bounds:
                                _, tab_top, _, tab_bottom = map(int, bounds.groups())
                                if tab_bottom > tab_top:
                                    dock_tops.append(tab_top - 6)
                        if dock_tops:
                            clip = (clip[0], min(clip[1], min(dock_tops)))
                    if clip and min(bottom, clip[1]) - max(top, clip[0]) < min(44, bottom - top):
                        continue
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
    for attempt in range(12):
        try:
            control(tree, label)
            return tree
        except AssertionError:
            if attempt == 11:
                raise
            clip = form_viewport(tree) or viewport(tree, "mainScroll") or viewport(tree, "welcomeScroll")
            top, bottom = clip if clip else (height * 2 // 10, height * 8 // 10)
            start = top + (bottom - top) * 8 // 10
            end = top + (bottom - top) * 2 // 10
            adb("shell", "input", "swipe", str(width // 2), str(start),
                str(width // 2), str(end), "350")
            time.sleep(0.4)
            tree = snapshot(name)
    raise AssertionError("Cannot reveal " + label)


peer = None
peer_log = None
peer_temp = tempfile.TemporaryDirectory(prefix="ledger-android-lan-")
paired = False
try:
    adb("install", sys.argv[1])
    adb("shell", "svc", "wifi", "disable")
    adb("shell", "svc", "data", "disable")
    adb("logcat", "-c")
    adb("shell", "am", "start", "-W", "-n", APP + "/com.voidstates.ledger.bento.LedgerActivity")
    for attempt in range(20):
        tree = snapshot("welcome")
        try:
            control(tree, "Start offline")
            break
        except AssertionError:
            time.sleep(1)
    tree = reveal(tree, "Start offline", "welcome-action-visible")
    tap(tree, "Start offline")
    tree = snapshot("home")
    control(tree, "Total balance")
    tree = reveal(tree, "Total balance", "home-balances")
    for label in ("Monthly plan", "Activity", "Goals", "Home"):
        tap(tree, label)
        tree = snapshot(label.lower())
    tap(tree, "Activity")
    tree = snapshot("activity-search")
    tree = reveal(tree, "Search transactions and accounts", "activity-search-visible")
    tap(tree, "Add transaction")
    tree = snapshot("add-transaction")
    dismiss_keyboard()
    tree = snapshot("entry-keyboard-dismissed")
    tree = reveal(tree, "Title", "add-transaction-fields")
    control(tree, "Save transaction")
    tree = reveal(tree, "Who was it for?", "entry-payee-field")
    tap(tree, "Who was it for?")
    tree = snapshot("entry-with-keyboard")
    control(tree, "Who was it for?")
    control(tree, "Save transaction")
    dismiss_keyboard()
    tree = snapshot("entry-ready-for-calendar")
    tree = reveal(tree, "Calendar", "entry-calendar-control")
    tap(tree, "Calendar")
    tree = snapshot("date-calendar")
    control(tree, "Today")
    tap(tree, "Today")
    tree = snapshot("calendar-date-selected")
    tap(tree, "Cancel")
    tree = snapshot("cancelled-transaction")
    tap(tree, "Home")
    tree = snapshot("home-for-sync")
    tree = reveal(tree, "Backup & categories", "home-backup-link")
    tap(tree, "Backup & categories")
    tree = snapshot("backup")
    tree = reveal(tree, "Scan desktop QR", "local-sync")
    # The emulator has no physical pairing QR. Exercise scanner startup and
    # cancellation without granting any financial data access.
    adb("shell", "pm", "grant", APP, "android.permission.CAMERA")
    tap(tree, "Scan desktop QR")
    time.sleep(1)
    scanner = snapshot("qr-camera-scanner")
    resumed = adb("shell", "dumpsys", "activity", "activities").decode(errors="replace")
    assert "CaptureActivity" in resumed, "Local QR camera activity did not open"
    adb("shell", "input", "keyevent", "KEYCODE_BACK")
    time.sleep(0.7)
    tree = snapshot("scanner-cancelled")
    if os.environ.get("LEDGER_SYNC_PEER"):
        root = Path(peer_temp.name)
        data = root / "desktop"
        data.mkdir()
        code_file = root / "pairing-code.txt"
        peer_log = (evidence / "local-sync-peer.txt").open("w")
        peer_env = os.environ.copy()
        qt_root = os.environ.get("LEDGER_SYNC_QT_ROOT")
        if qt_root:
            peer_env["LD_LIBRARY_PATH"] = qt_root + "/lib"
            peer_env["QT_PLUGIN_PATH"] = qt_root + "/plugins"
        peer = subprocess.Popen([os.environ["LEDGER_SYNC_PEER"], str(data), str(code_file)],
                                env=peer_env, stdout=peer_log, stderr=peer_log)
        for attempt in range(40):
            if code_file.exists():
                break
            assert peer.poll() is None, "Desktop sync fixture stopped; see local-sync-peer.txt"
            time.sleep(0.25)
        assert code_file.exists(), "Desktop did not produce a pairing offer"
        adb("shell", "svc", "wifi", "enable")
        time.sleep(2)
        tree = reveal(tree, "Ledger pairing code", "pairing-code-field")
        tap(tree, "Ledger pairing code")
        adb("shell", "input", "text", code_file.read_text())
        dismiss_keyboard()
        tree = snapshot("pairing-code-entered")
        tree = reveal(tree, "Pair with desktop", "pairing-action")
        tap(tree, "Pair with desktop")
        for attempt in range(20):
            tree = snapshot("paired-local-sync")
            if any("All saved workspaces are synced" in (n.get("text", "") + n.get("content-desc", "")) for n in tree.iter("node")):
                paired = True
                break
            time.sleep(0.5)
        assert paired, "Native Android did not complete local TLS sync"
        tap(tree, "Home")
        tree = snapshot("synced-home")
        tree = reveal(tree, "LAN sync wallet", "synced-account")
        control(tree, "LAN sync wallet")
        tap(tree, "Settings")
        tree = snapshot("synced-backup")
        tree = reveal(tree, "Categories", "settings-categories-row")
        tap(tree, "Categories")
        tree = snapshot("phone-categories")
        tap(tree, "Add category")
        tree = snapshot("phone-category-entry")
        tree = reveal(tree, "Give it a name", "phone-category-name")
        tap(tree, "Give it a name")
        adb("shell", "input", "text", "Phone_sync_category")
        dismiss_keyboard()
        tree = snapshot("phone-category-ready")
        tap(tree, "Save category")
        for attempt in range(40):
            document = json.loads((data / "Personal.json").read_text())
            if any(r["name"] == "Phone_sync_category" for r in document["categories"]):
                break
            time.sleep(0.25)
        else:
            raise AssertionError("Native Android changes did not reach the desktop")
        snapshot("phone-change-synced-to-desktop")
    assert adb("shell", "pidof", APP).strip(), "Ledger did not survive scanner cancellation"
    adb("shell", "am", "force-stop", APP)
    adb("shell", "am", "start", "-W", "-n", APP + "/com.voidstates.ledger.bento.LedgerActivity")
    time.sleep(1)
    tree = snapshot("relaunch")
    control(tree, "Total balance" if paired else "Start offline")
    assert adb("shell", "pidof", APP).strip(), "Ledger did not survive relaunch"
finally:
    if peer:
        peer.terminate()
        try:
            peer.wait(timeout=5)
        except subprocess.TimeoutExpired:
            peer.kill()
            peer.wait()
    if peer_log:
        peer_log.close()
    peer_temp.cleanup()
    logs = adb("logcat", "-d").decode(errors="replace")
    (evidence / "logcat.txt").write_text(logs)
    if re.search(r"Failed to load component|QQmlApplicationEngine failed|FATAL EXCEPTION|qrc:/\S+:\d+:\d+:", logs):
        raise AssertionError("Android crash or QML warning; see logcat.txt")
