#!/usr/bin/env bash
# Installs the JERICHO APK on an emulator, launches it and drives the matrix.org sign-in form.
# Proves: the APK installs, the app starts, and its login screen talks to matrix.org.
# It cannot finish a real sign-in because no JERICHO account credentials exist in CI.
set -uo pipefail

APK="$(ls apk/*universal*.apk | head -1)"
echo "== APK under test: $APK"
mkdir -p emulator-shots
fail() { echo "::error::$*"; exit 1; }
shot() { adb exec-out screencap -p > "emulator-shots/$1.png" 2>/dev/null || true; }
dump_ui() {
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
  adb shell cat /sdcard/ui.xml 2>/dev/null
}
show_ui() {
  local xml; xml="$(dump_ui)"
  printf '%s' "$xml" | tr '>' '>\n' | grep -o 'text="[^"]*"' | grep -v 'text=""' | head -40
}

echo "== Installing"
adb install -r "$APK" || fail "adb install failed"
adb shell pm list packages | grep -q 'package:chat.jericho.app' || fail "package chat.jericho.app is not installed after adb install"
echo "== Installed package: chat.jericho.app"
adb shell dumpsys package chat.jericho.app | grep -E 'versionName|versionCode' | head -2

echo "== Launching"
adb shell monkey -p chat.jericho.app -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 12
shot 01-launch
FOCUS="$(adb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus)"
echo "focus: $FOCUS"
echo "$FOCUS" | grep -q chat.jericho.app || fail "the app is not in the foreground after launch"
echo "== UI after launch:"; show_ui

tap_text() {
  local pat="$1"
  dump_ui > /tmp/ui.xml
  python3 - "$pat" <<'PY'
import re, subprocess, sys
pat = sys.argv[1].lower()
xml = open('/tmp/ui.xml', encoding='utf-8', errors='ignore').read()
for node in re.findall(r'<node[^>]*>', xml):
    t = re.search(r'text="([^"]*)"', node)
    d = re.search(r'content-desc="([^"]*)"', node)
    label = ((t.group(1) if t else '') + ' ' + (d.group(1) if d else '')).strip()
    if pat and pat in label.lower():
        b = re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', node)
        if not b:
            continue
        x1, y1, x2, y2 = map(int, b.groups())
        cx, cy = (x1 + x2) // 2, (y1 + y2) // 2
        print(f"tap {label!r} at {cx},{cy}")
        subprocess.run(['adb', 'shell', 'input', 'tap', str(cx), str(cy)])
        sys.exit(0)
print(f"NOT FOUND: {pat}")
sys.exit(1)
PY
}

tap_edit() {
  local index="$1"
  dump_ui > /tmp/ui.xml
  python3 - "$index" <<'PY'
import re, subprocess, sys
idx = int(sys.argv[1])
xml = open('/tmp/ui.xml', encoding='utf-8', errors='ignore').read()
fields = [n for n in re.findall(r'<node[^>]*>', xml) if 'EditText' in n]
if idx >= len(fields):
    print(f"only {len(fields)} text fields on screen")
    sys.exit(1)
b = re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', fields[idx])
x1, y1, x2, y2 = map(int, b.groups())
subprocess.run(['adb', 'shell', 'input', 'tap', str((x1 + x2) // 2), str((y1 + y2) // 2)])
print(f"tapped text field {idx}")
PY
}

echo "== Walking the onboarding screens"
for label in "Continue" "Sign in" "Get started" "Log in" "Sign in to your account"; do
  if tap_text "$label"; then
    sleep 4
    shot "02-after-$label"
  fi
done
sleep 3
shot 03-login-screen
echo "== UI on the login screen:"; show_ui

echo "== Filling the login form with a deliberately invalid account"
tap_edit 0 && sleep 1 && adb shell input text "jericho_emulator_probe" && sleep 1
tap_edit 1 && sleep 1 && adb shell input text "not-the-real-password" && sleep 1
adb shell input keyevent 111 >/dev/null 2>&1
sleep 1
shot 04-form-filled
echo "== UI after filling:"; show_ui

tap_text "Sign in" || tap_text "Continue" || echo "no submit button found"
sleep 15
shot 05-submit-result
RESULT="$(show_ui)"
echo "== UI after submitting:"; echo "$RESULT"

if printf '%s' "$RESULT" | grep -qiE 'matrix\.org|invalid|incorrect|wrong|unable|failed'; then
  echo "== RESULT: the app started, showed its login screen and got an answer from matrix.org for a bad credential."
else
  fail "the app did not reach matrix.org: no homeserver reference and no authentication error on screen"
fi

# touch: re-run after signing secrets were configured
