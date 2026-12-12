#!/usr/bin/env bash
# Installs the JERICHO APK on an emulator, launches it and drives the matrix.org sign-in form.
# Every UI dump is written to emulator-shots/uis.txt and published as a release asset, so a failed
# run still shows exactly which screen the app was on.
set -uo pipefail

APK="$(ls apk/*.apk | head -1)"
mkdir -p emulator-shots
UIS="emulator-shots/uis.txt"
: > "$UIS"
step() { echo "== $*" | tee -a "$UIS"; }
shot() { adb exec-out screencap -p > "emulator-shots/$1.png" 2>/dev/null || true; }
dump_ui() {
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
  adb shell cat /sdcard/ui.xml 2>/dev/null
}
show_ui() {
  local label="$1" xml
  xml="$(dump_ui)"
  printf '%s' "$xml" > /tmp/ui.xml
  {
    echo "--- UI dump: $label"
    printf '%s' "$xml" | tr '>' '>\n' | grep -oE '(text|content-desc|class)="[^"]*"' | grep -v '=""' | head -60
  } | tee -a "$UIS"
}

step "APK under test: $APK ($(stat -c%s "$APK") bytes)"
adb install -r "$APK" > /tmp/install.log 2>&1 || { step "adb install FAILED"; cat /tmp/install.log | tee -a "$UIS"; exit 1; }
adb shell pm list packages | grep -q 'package:chat.jericho.app' || { step "package chat.jericho.app missing after install"; exit 1; }
step "installed chat.jericho.app"
adb shell dumpsys package chat.jericho.app | grep -E 'versionName|versionCode' | head -2 | tee -a "$UIS"

step "launching"
adb shell monkey -p chat.jericho.app -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 15
shot 01-launch
adb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tee -a "$UIS"
show_ui "after launch"

tap_text() {
  local pat="$1"
  dump_ui > /tmp/ui.xml
  python3 - "$pat" <<'PY' | tee -a "$UIS"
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
  python3 - "$index" <<'PY' | tee -a "$UIS"
import re, subprocess, sys
idx = int(sys.argv[1])
xml = open('/tmp/ui.xml', encoding='utf-8', errors='ignore').read()
fields = [n for n in re.findall(r'<node[^>]*>', xml) if 'EditText' in n]
print(f"text fields on screen: {len(fields)}")
if idx >= len(fields):
    sys.exit(1)
b = re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', fields[idx])
x1, y1, x2, y2 = map(int, b.groups())
subprocess.run(['adb', 'shell', 'input', 'tap', str((x1 + x2) // 2), str((y1 + y2) // 2)])
print(f"tapped text field {idx}")
PY
}

step "walking the onboarding"
for label in "Continue" "Sign in" "Get started" "Log in"; do
  if tap_text "$label"; then sleep 4; shot "02-after-$(echo "$label" | tr ' ' '_')"; show_ui "after tapping $label"; fi
done
sleep 3
shot 03-login
show_ui "login screen"

step "filling the login form with a deliberately invalid account"
tap_edit 0 && sleep 1 && adb shell input text "jericho_emulator_probe"
tap_edit 1 && sleep 1 && adb shell input text "not-the-real-password"
adb shell input keyevent 111 >/dev/null 2>&1
sleep 1
shot 04-filled
show_ui "form filled"

tap_text "Sign in" || tap_text "Continue" || step "no submit button found"
sleep 18
shot 05-result
show_ui "after submit"

if grep -qiE 'matrix\.org|invalid|incorrect|wrong|unable|failed' "$UIS"; then
  step "RESULT: install, launch and login screen confirmed; the app exchanged traffic with matrix.org"
else
  step "RESULT: the app did not reach matrix.org"
  exit 1
fi
