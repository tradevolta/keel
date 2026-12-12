#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# tests/test_host/coverage.sh -- line coverage of the units test_host
# tests. Builds a second copy with gcov's instrumentation under cov/,
# runs it, and prints gcov's summary for each body named below
# (a generic's lines are counted where it is instantiated).
set -euo pipefail
cd "$(dirname "$0")"
bodies="keel-test-tap.adb keel-hil.adb keel-fs-crash.adb"
bodies="$bodies keel-fs-crash_log.adb keel-bus-i2c-fake-script.adb"
rm -rf cov
alr -n exec -- gprbuild -q -p -P test_host.gpr \
  --relocate-build-tree=cov --root-dir=../.. \
  -cargs -fprofile-arcs -ftest-coverage -largs --coverage \
  2> /dev/null
cov/tests/test_host/bin/test_host > /dev/null
find cov -name '*.gcda' | while read -r gcda; do
  (cd "$(dirname "$gcda")" &&
    alr -n exec -- gcov -n "$(basename "$gcda")" 2> /dev/null)
done | awk -v want="$bodies" '
  BEGIN { n = split(want, w, " ")
          for (i = 1; i <= n; i++) ok[w[i]] = 1 }
  /^File / { f = $2; gsub(/\x27/, "", f); sub(/.*\//, "", f); next }
  /^Lines executed/ && (f in ok) && !(f in done) {
    sub(/^Lines executed:/, ""); print f ": " $0; done[f] = 1 }' |
  sort
