#!/bin/sh
# Run from the repo root or tests/. Needs a Lua 5.1-5.4 interpreter (texlua, lua5.4, ...).
cd "$(dirname "$0")" || exit 1
LUA=${LUA:-$(command -v texlua || command -v lua5.4 || command -v lua5.3 || command -v lua5.1 || command -v lua)}
LUAC=${LUAC:-$(command -v texluac || command -v luac5.4 || command -v luac5.3 || command -v luac)}
fail=0
if [ -n "$LUAC" ]; then
  for f in ../GearScout/*.lua; do "$LUAC" -p "$f" || fail=1; done
fi
for t in statdata_test.lua trinketdata_test.lua enchantdata_test.lua orders_test.lua talents_test.lua sim_test.lua ui_test.lua run4.lua run5.lua run6.lua tracker2_test.lua probe_test.lua season_test.lua; do
  out=$("$LUA" "$t" 2>&1); code=$?
  last=$(printf '%s\n' "$out" | tail -1)
  if [ $code -ne 0 ] || printf '%s' "$out" | grep -q "FAIL"; then echo "FAIL $t: $last"; fail=1; else echo "ok   $t: $last"; fi
done
exit $fail
