#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# bad.sh -- break the proven code six ways, one at a time, and check
# that GNATprove refuses each. Works on a copy in a temporary
# directory; the sources in the repository are never touched.
#   bad.sh              all six; fails if GNATprove accepts any
#   bad.sh NAME         one of them
set -uo pipefail
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../.." && pwd)
core=crates/keel_core/src
drv=crates/keel_drivers/src
app=book/v2_ch08_proven_sensor/src/common

# name | file | what to change | sed expression
mutations=(
  "full|$app/sampler.adb|skip the full-queue test before Push|s/if Rings.Is_Full (Q) then/if False then/"
  "crc_start|$drv/keel-drivers-sht4x.ads|start the CRC at 0 instead of 0xFF|s/Eight_Steps (16#FF# xor Hi)/Eight_Steps (16#00# xor Hi)/"
  "crc_loop|$drv/keel-drivers-sht4x.adb|run the CRC loop seven times, not eight|s/for I in 1 .. 8 loop/for I in 1 .. 7 loop/"
  "clamp|$drv/keel-drivers-sht4x.ads|drop the humidity clamp below zero|s/Integer'Max (0, Integer'Min (10_000,/Integer'Min (10_000,/;s/65_535)));/65_535));/"
  "min|$app/window.adb|take the larger one for the minimum|s/Lo := Centi_Celsius'Min (Lo, E.T);/Lo := Centi_Celsius'Max (Lo, E.T);/"
  "wrap|$app/sampler.adb|forget the wrap of the clock in Elapsed|s/               mod 2\*\*31));/               ));/"
)

want=${1:-}
bad=0
for m in "${mutations[@]}"; do
  IFS='|' read -r name file what expr <<<"$m"
  [ -z "$want" ] || [ "$want" = "$name" ] || continue
  tmp=$(mktemp -d)
  mkdir -p "$tmp/crates/keel_core" "$tmp/crates/keel_drivers" \
    "$tmp/book/v2_ch08_proven_sensor" "$tmp/tests"
  cp -r "$root/crates/keel_core/src" "$tmp/crates/keel_core/"
  cp -r "$root/crates/keel_drivers/src" "$tmp/crates/keel_drivers/"
  cp -r "$root/book/v2_ch08_proven_sensor/src" \
    "$tmp/book/v2_ch08_proven_sensor/"
  mkdir -p "$tmp/tests/spark_proof"
  cp -r "$here/src" "$here/spark_proof.gpr" "$here/alire.toml" \
    "$tmp/tests/spark_proof/"
  if ! sed -i "$expr" "$tmp/$file" \
     || cmp -s "$tmp/$file" "$root/$file"; then
    echo "bad.sh: $name: the change did not apply to $file"
    bad=1; rm -rf "$tmp"; continue
  fi
  echo "== $name: $what"
  echo "   in $file"
  diff -u "$root/$file" "$tmp/$file" | sed -n '3,$p' | grep '^[-+]' \
    | sed -E 's/^([-+])[[:space:]]+/\1 /; s/^/   /'
  out=$(cd "$tmp/tests/spark_proof" \
        && alr -n exec -- gnatprove -P spark_proof.gpr -j0 2>&1)
  rc=$?
  # The first message, without the instantiation chain, wrapped
  echo "$out" | grep -E -A1 '^ ?(medium|high|low|error):' | head -2 \
    | sed -E 's/, in instantiation at .*$//' \
    | while IFS= read -r l; do
        case "$l" in
          --)  ;;
          --*) echo "   $l" ;;
          *)   echo "   ${l# }" | fold -s -w 66 | sed '2,$s/^/      /' ;;
        esac
      done
  if [ $rc -eq 0 ]; then
    echo "   NOT REFUSED: GNATprove accepted the broken code"
    bad=1
  else
    echo "   refused (gnatprove exit $rc)"
  fi
  rm -rf "$tmp"
done
if [ $bad -eq 0 ]; then
  echo "bad.sh: every change refused"
else
  echo "bad.sh: FAILED"
fi
exit $bad
