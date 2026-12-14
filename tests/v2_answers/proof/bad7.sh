#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# bad7.sh -- Volume 2, Chapter 8, exercise 6: a seventh change for
# tests/spark_proof/bad.sh, run by bad.sh's own machinery: forget to
# count a reading that was pushed. Only Step's postcondition can
# catch it: nothing overflows and the ring's precondition holds.
set -uo pipefail
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../../.." && pwd)
spark="$root/tests/spark_proof"
seventh='  "count|$app/sampler.adb|forget to count a pushed reading'
seventh="$seventh|s/S.Pushed := S.Pushed + 1;/null;/\""
script=$(mktemp)
sed -e "s|^here=.*|here=$spark|" \
    -e "/^mutations=(/a\\
$seventh" "$spark/bad.sh" > "$script"
bash "$script" count
rc=$?
rm -f "$script"
exit $rc
