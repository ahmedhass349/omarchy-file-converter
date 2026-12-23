#!/bin/bash
# Tests for bin/folio-plugin, which puts the Files (Folio) plugin where Folio
# reads plugins when File Converter starts, and takes it out once File
# Converter is disabled.
set -uo pipefail

here=$(cd "$(dirname "$0")" && pwd)
root="$here/.."
tool="$root/bin/folio-plugin"
id="io.github.ahmedhass349.file-converter"

work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT

pass=0 fail=0
ok()  { pass=$((pass + 1)); printf '  ok   %s\n' "$1"; }
bad() { fail=$((fail + 1)); printf '  FAIL %s\n' "$1"; [[ -n "${2:-}" ]] && printf '       %s\n' "$2"; }

case_dir() { # fresh data and config folders for one case
  c=$(mktemp -d "$work/case.XXXX")
  export XDG_DATA_HOME="$c/data" XDG_CONFIG_HOME="$c/config"
  mkdir -p "$XDG_CONFIG_HOME/omarchy"
  dest="$XDG_DATA_HOME/folio/plugins/file-converter"
  shell_json="$XDG_CONFIG_HOME/omarchy/shell.json"
}
enabled()  { printf '{"version":1,"plugins":[{"id":"%s"}]}\n' "$id" > "$shell_json"; }
disabled() { printf '{"version":1,"plugins":[{"id":"someone.else"}]}\n' > "$shell_json"; }

export FILE_CONVERTER_WAIT=2  # seconds remove waits for the shell to save shell.json

echo "install"
case_dir
"$tool" install "$root/folio/file-converter" 2>"$work/err"; rc=$?
[[ $rc -eq 0 ]] && ok "installs" || bad "installs" "$(cat "$work/err")"
[[ -f "$dest/manifest.json" && -x "$dest/convert" && -f "$dest/i18n/en.json" ]] \
  && ok "copies the Files plugin" || bad "copies the Files plugin"
[[ -z "$(find "$dest" -perm /022)" ]] && ok "nothing writable by group or others (Folio requires it)" \
  || bad "nothing writable by group or others" "$(find "$dest" -perm /022)"
[[ -z "$(find "$XDG_DATA_HOME" -maxdepth 3 -name '*.tmp*')" ]] && ok "leaves no staging folder" || bad "leaves no staging folder"

src2="$work/src with space"; cp -r "$root/folio/file-converter" "$src2"; echo "changed" > "$src2/marker-test"
"$tool" install "$src2" 2>"$work/err"
[[ -f "$dest/marker-test" ]] && ok "reinstalling replaces its own copy (updates)" || bad "reinstalling replaces its own copy" "$(cat "$work/err")"

echo "foreign folder"
case_dir
mkdir -p "$dest"; echo "theirs" > "$dest/manifest.json"
"$tool" install "$root/folio/file-converter" 2>"$work/err"; rc=$?
[[ $rc -ne 0 ]] && ok "refuses to replace a folder it didn't make" || bad "refuses to replace a folder it didn't make"
[[ "$(cat "$dest/manifest.json")" == "theirs" ]] && ok "leaves that folder untouched" || bad "leaves that folder untouched"
grep -q "file-converter" "$work/err" && ok "says why" || bad "says why" "$(cat "$work/err")"
disabled; "$tool" remove 2>/dev/null
[[ "$(cat "$dest/manifest.json" 2>/dev/null)" == "theirs" ]] && ok "remove never deletes a folder it didn't make" || bad "remove never deletes a folder it didn't make"

echo "remove"
case_dir; "$tool" install "$root/folio/file-converter"
enabled; "$tool" remove
[[ -d "$dest" ]] && ok "keeps it while File Converter is still enabled (shell reload or logout)" || bad "keeps it while still enabled"

case_dir; "$tool" install "$root/folio/file-converter"
disabled; "$tool" remove
[[ ! -e "$dest" ]] && ok "removes it once File Converter is disabled" || bad "removes it once disabled"

case_dir; "$tool" install "$root/folio/file-converter"
enabled; ( sleep 0.3; disabled ) & "$tool" remove; wait
[[ ! -e "$dest" ]] && ok "notices a disable saved a moment after the service stopped" || bad "notices a late disable"

case_dir; "$tool" install "$root/folio/file-converter"
rm -f "$shell_json"; "$tool" remove
[[ ! -e "$dest" ]] && ok "removes it when there is no shell.json (nothing enabled)" || bad "removes it when there is no shell.json"

case_dir; "$tool" install "$root/folio/file-converter"
echo "{ not json" > "$shell_json"; "$tool" remove 2>/dev/null
[[ -d "$dest" ]] && ok "keeps it when shell.json can't be read (can't tell)" || bad "keeps it when shell.json can't be read"

case_dir; disabled; "$tool" remove; rc=$?
[[ $rc -eq 0 ]] && ok "remove with nothing installed is fine" || bad "remove with nothing installed is fine"

echo "omarchy manifest"
if out=$(omarchy plugin validate "$root" 2>&1); then ok "omarchy plugin validate passes"; else bad "omarchy plugin validate passes" "$out"; fi
[[ "$(jq -r .id "$root/manifest.json")" == "$id" ]] && ok "manifest id matches" || bad "manifest id matches"
grep -q "$id" "$tool" && ok "tool checks the same id" || bad "tool checks the same id"
for f in README.md LICENSE; do [[ -f "$root/$f" ]] && ok "has $f" || bad "has $f"; done
ls "$root"/preview.{png,gif} >/dev/null 2>&1 && ok "has a preview" || bad "has a preview"

echo
echo "$pass passed, $fail failed"
(( fail == 0 ))
