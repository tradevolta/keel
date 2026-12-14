#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# no-invariant.sh -- Volume 2, Chapter 8, exercise 5: prove the
# 32-step CRC loop without its invariant, on a copy, and show what
# GNATprove says. Passes if GNATprove refuses.
set -uo pipefail
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../../.." && pwd)
tmp=$(mktemp -d)
mkdir -p "$tmp/tests/v2_answers" "$tmp/crates/keel_core" \
  "$tmp/book/v2_ch08_proven_sensor"
cp -r "$here" "$tmp/tests/v2_answers/proof"
rm -rf "$tmp/tests/v2_answers/proof/obj"
cp -r "$root/crates/keel_core/src" "$tmp/crates/keel_core/"
cp -r "$root/book/v2_ch08_proven_sensor/src" \
  "$tmp/book/v2_ch08_proven_sensor/"
f="$tmp/tests/v2_answers/proof/src/crc_word.adb"
sed -i '/Loop_Invariant/d' "$f"
out=$(cd "$tmp/tests/v2_answers/proof" \
      && alr -n exec -- gnatprove -P answers_proof.gpr -j0 \
         -u crc_word.adb 2>&1)
rc=$?
echo "$out" | grep -E -B1 "^--> crc_word" \
  | grep -E "medium|high|low|-->" | sed "s/^ *//" | cut -c1-70
rm -rf "$tmp"
if [ $rc -ne 0 ]; then
  echo "no-invariant.sh: refused, as it should be"
else
  echo "no-invariant.sh: FAILED, proved without the invariant"
  exit 1
fi
