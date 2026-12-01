#!/bin/bash
# Tests scripts/unregister-other-copies.sh, which `make run` and `make upload`
# run; `make check` runs this. LaunchServices is a fake lsregister, written in
# a scratch folder, that lists the copies each case registers and fails to
# unregister a copy as many times as the case says, as the real one did with
# -10814 on the archive's copy in build 217's first upload (#608). The script's
# waits between tries go to a fake sleep that records them, so no case waits.

set -u
script="$(cd "$(dirname "$0")" && pwd)/unregister-other-copies.sh"
tmp=$(cd "$(mktemp -d)" && pwd -P)
trap 'rm -rf "$tmp"' EXIT
failures=0

pass() { echo "ok    $1"; }
fail() {
  echo "FAIL  $1"
  failures=$((failures + 1))
}

# The fake lsregister: -dump lists each path in $tmp/registered as the real
# one's dump does; -u <path> takes the path out of that list, and records it in
# $tmp/unregistered, unless $tmp/refusals still holds a refusal for it, which it
# spends, failing as the real one did.
cat >"$tmp/lsregister" <<'FAKE'
#!/bin/bash
dir=$(dirname "$0")
case $1 in
  -dump)
    while IFS= read -r path; do
      echo "path:                       $path (0x1a2b)"
      echo "name:                       Ficha"
    done <"$dir/registered"
    ;;
  -u)
    if grep -q -x -F "$2" "$dir/refusals" 2>/dev/null; then
      awk -v path="$2" '!done && $0 == path { done = 1; next } { print }' "$dir/refusals" >"$dir/refusals.left"
      mv "$dir/refusals.left" "$dir/refusals"
      echo "lsregister: LSRegisterURL() failed with error -10814 (failed to scan from spotlight) for $2" >&2
      exit 1
    fi
    echo "$2" >>"$dir/unregistered"
    ;;
esac
FAKE
# The fake sleep records each wait instead of waiting.
cat >"$tmp/sleep" <<'FAKE'
#!/bin/bash
echo "$1" >>"$(dirname "$0")/waits"
FAKE
chmod +x "$tmp/lsregister" "$tmp/sleep"

keep="/Applications/Ficha.app"
archive="/Users/someone/ficha/.build/upload/Ficha.xcarchive/Products/Applications/Ficha.app"
worktree="/Users/someone/ficha/.claude/worktrees/mac-cards/.build/DerivedData/Build/Products/Release/Ficha.app"
simulator="/Users/someone/Library/Developer/CoreSimulator/Devices/1/data/Containers/Bundle/Application/2/Ficha.app"

# register <paths…>: a new case, with these copies registered and no refusals.
register() {
  printf '%s\n' "$@" >"$tmp/registered"
  rm -f "$tmp/refusals" "$tmp/unregistered" "$tmp/waits"
  touch "$tmp/unregistered" "$tmp/waits"
}
# refuse <times> <path>: the fake refuses to unregister the path that many times.
refuse() {
  local i
  for ((i = 0; i < $1; i++)); do echo "$2" >>"$tmp/refusals"; done
}
run() {
  output=$(UNREGISTER_LSREGISTER="$tmp/lsregister" UNREGISTER_SLEEP="$tmp/sleep" "$script" Ficha.app "$keep" 2>&1)
  status=$?
}
unregistered() { sort "$tmp/unregistered" | paste -s -d ' ' -; }

register "$keep" "$archive" "$worktree" "$simulator"
run
expected=$(printf '%s\n' "$archive" "$worktree" | sort | paste -s -d ' ' -)
if [[ $status == 0 && $(unregistered) == "$expected" ]]; then
  pass "it unregisters every copy but the one it keeps and the simulator's"
else
  fail "it unregisters every copy but the one it keeps and the simulator's (status $status, unregistered: $(unregistered), output: $output)"
fi

register "$keep" "$archive" "$worktree"
refuse 2 "$archive"
run
if [[ $status == 0 && $(unregistered) == "$expected" && $(wc -l <"$tmp/waits") -eq 2 ]]; then
  pass "a copy lsregister refuses twice, as Spotlight's race did in #608, is unregistered on a later try, after a wait each time, and the script goes on"
else
  fail "a copy lsregister refuses twice, as Spotlight's race did in #608, is unregistered on a later try, after a wait each time, and the script goes on (status $status, unregistered: $(unregistered), waits: $(paste -s -d ' ' "$tmp/waits"), output: $output)"
fi

register "$keep" "$archive"
refuse 100 "$archive"
run
waited=$(($(paste -s -d + "$tmp/waits")))
if [[ $status == 1 && $output == *"$archive"*"tried"*"again"* ]] && ((waited >= 30)); then
  pass "a copy lsregister keeps refusing stops it after it waited at least 30 seconds in all, naming the copy and saying what to do"
else
  fail "a copy lsregister keeps refusing stops it after it waited at least 30 seconds in all, naming the copy and saying what to do (status $status, waited ${waited:-0} seconds, output: $output)"
fi

if ((failures > 0)); then
  echo "$failures test(s) of unregistering an app's other copies failed"
  exit 1
fi
echo "All the tests of unregistering an app's other copies passed"
