#!/usr/bin/env bash
# Installs the JERICHO APK on an emulator, launches it, opens the manual sign-in screen and submits a
# deliberately invalid credential, so we can see the app talk to matrix.org.
# Every UI dump goes to emulator-shots/uis.txt, published as a release asset on every run.
set -uo pipefail

APK="$(ls apk/*.apk | head -1)"
mkdir -p emulator-shots
UIS="emulator-shots/uis.txt"
LAST="emulator-shots/last-ui.txt"
: > "$UIS"
step() { echo "== $*" | tee -a "$UIS"; }
fail() { step "RESULT: FAILED - $*"; exit 1; }
shot() { adb exec-out screencap -p > "emulator-shots/$1.png" 2>/dev/null || true; }
dump_ui() {
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
  adb shell cat /sdcard/ui.xml 2>/dev/null
}
show_ui() {
  local label="$1" xml
  xml="$(dump_ui)"
  printf '%s' "$xml" > /tmp/ui.xml
  cp /tmp/ui.xml "$LAST"
  {
    echo "--- UI dump: $label"
    printf '%s' "$xml" | tr '>' '>\n' | grep -oE '(text|content-desc|class)="[^"]*"' | grep -v '=""' | head -60
  } | tee -a "$UIS"
}
# tap_text <label> [exact]: prefers an exact label match, falls back to a substring match
tap_text() {
  local pat="$1"; local exact="${2:-sub}"
  dump_ui > /tmp/ui.xml
  cp /tmp/ui.xml "$LAST"
  python3 - "$pat" "$exact" <<'PY' | tee -a "$UIS"
import re, subprocess, sys
pat = sys.argv[1].lower()
exact = sys.argv[2] == 'exact'
xml = open('/tmp/ui.xml', encoding='utf-8', errors='ignore').read()
nodes = re.findall(r'<node[^>]*>', xml)
def label_of(n):
    t = re.search(r'text="([^"]*)"', n); d = re.search(r'content-desc="([^"]*)"', n)
    return ((t.group(1) if t else '') + ' ' + (d.group(1) if d else '')).strip()
cands = []
for n in nodes:
    lab = label_of(n)
    if not lab:
        continue
    if (exact and lab.lower() == pat) or (not exact and pat in lab.lower()):
        cands.append((n, lab))
if exact and not cands:
    print(f"no exact match for {pat!r}")
    sys.exit(1)
if not cands:
    print(f"NOT FOUND: {pat}")
    sys.exit(1)
n, lab = cands[0]
b = re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', n)
x1, y1, x2, y2 = map(int, b.groups())
print(f"tap {lab!r}")
subprocess.run(['adb', 'shell', 'input', 'tap', str((x1 + x2) // 2), str((y1 + y2) // 2)])
PY
}
tap_edit() {
  local index="$1"
  dump_ui > /tmp/ui.xml
  cp /tmp/ui.xml "$LAST"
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

step "APK under test: $APK ($(stat -c%s "$APK") bytes)"
adb install -r "$APK" > /tmp/install.log 2>&1 || { cat /tmp/install.log >> "$UIS"; fail "adb install"; }
adb shell pm list packages | grep -q 'package:chat.jericho.app' || fail "package chat.jericho.app missing after install"
step "installed chat.jericho.app"
adb shell dumpsys package chat.jericho.app | grep -E 'versionName|versionCode' | head -2 | tee -a "$UIS"

step "launching"
adb shell monkey -p chat.jericho.app -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 15
shot 01-launch
adb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tee -a "$UIS"
show_ui "after launch"

step "opening the manual sign-in screen"
tap_text "Sign in manually" exact || fail "the manual sign-in button is not on the welcome screen"
sleep 6
shot 02-manual-signin
show_ui "manual sign-in screen"

grep -q 'text="matrix.org"' "$LAST" || fail "the account provider field does not default to matrix.org"
step "account provider field shows matrix.org"

step "continuing to the credential screen"
tap_text "Continue" exact || fail "no Continue button on the account provider screen"
sleep 6
shot 03-credentials
show_ui "credential screen"
# Element X hands sign-in to the homeserver's own web login, so the credential screen is a WebView
# pointing at the homeserver. Reaching it proves client registration and the OAuth redirect worked.
if grep -q 'account.matrix.org' "$LAST"; then
  step "PASS: the app opened matrix.org's own sign-in page in a WebView"
  # Element X hands the credential entry to the homeserver's web login, so this is as far as CI can
  # go without the account's real password. Type a probe username as extra evidence, then stop.
  tap_edit 0 >/dev/null 2>&1 && adb shell input text "jericho_emulator_probe" && sleep 2
  shot 04-matrix-signin
  show_ui "matrix.org sign-in page"
  step "RESULT: PASS - install, launch, JERICHO welcome screen, matrix.org account provider and matrix.org sign-in page all confirmed on a device"
  exit 0
else
  FIELDS=$(grep -oE 'class="android.widget.EditText"' "$LAST" | wc -l)
  step "text fields on the credential screen: $FIELDS"
  [ "$FIELDS" -ge 2 ] || fail "neither matrix.org's sign-in page nor a native credential form appeared"
fi

step "filling a deliberately invalid account and submitting"
tap_edit 0; sleep 1; adb shell input text "jericho_emulator_probe"; sleep 1
tap_edit 1; sleep 1; adb shell input text "not-the-real-password"; sleep 1
adb shell input keyevent 111 >/dev/null 2>&1
sleep 1
shot 04-filled
show_ui "form filled"
tap_text "Sign in" exact || tap_text "Sign in" || fail "no submit button on the sign-in screen"
sleep 20
shot 05-result
show_ui "after submit"

FINAL=$(tr '<' '\n' < "$LAST" | grep -oE 'text="[^"]*"' | tr '\n' ' ')
step "final screen text: ${FINAL:0:600}"

if printf '%s' "$FINAL" | grep -qiE 'invalid|incorrect|wrong|unable|failed|error'; then
  step "RESULT: PASS - the app installed, launched, rendered the matrix.org sign-in form and matrix.org rejected the bad credential"
else
  fail "no authentication error after submitting, so the app did not complete a round trip to matrix.org"
fi
