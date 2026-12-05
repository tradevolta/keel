--  SPDX-License-Identifier: Apache-2.0
--  Keel.FS.Dates: a FAT directory entry's date and time, packed into
--  16 bits each (Microsoft FAT specification, 6.1): the date in the
--  high half, the time, to two seconds, in the low half. FAT dates
--  run from 1980; an earlier clock gives 1980-01-01 00:00.
with Interfaces; use Interfaces;
with Keel.RTC; use Keel.RTC;

package Keel.FS.Dates
  with Pure, SPARK_Mode
is
   function Pack (T : Date_Time) return Unsigned_32 is
     (if T.Year < 1980 or else T.Year > 2107
      then Shift_Left (Unsigned_32 (1 * 32 + 1), 16)
      else Shift_Left (Unsigned_32 ((T.Year - 1980) * 512
                                    + T.Month * 32 + T.Day), 16)
           or Unsigned_32 (T.Hour * 2048 + T.Minute * 32
                           + T.Second / 2));
end Keel.FS.Dates;
