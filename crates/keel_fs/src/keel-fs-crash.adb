--  SPDX-License-Identifier: Apache-2.0
with Keel.FS.CRC;

package body Keel.FS.Crash
  with SPARK_Mode
is
   subtype Word_Index is Natural range 0 .. Slot_Size / 4 - 1;

   procedure Put (S : in out Slot; I : Word_Index; W : Unsigned_32) is
   begin
      for K in 0 .. 3 loop
         S (4 * I + K) := Byte (Shift_Right (W, 8 * K) and 16#FF#);
      end loop;
   end Put;

   function Get (S : Slot; I : Word_Index) return Unsigned_32 is
     (Unsigned_32 (S (4 * I))
      or Shift_Left (Unsigned_32 (S (4 * I + 1)), 8)
      or Shift_Left (Unsigned_32 (S (4 * I + 2)), 16)
      or Shift_Left (Unsigned_32 (S (4 * I + 3)), 24));

   function Encode (D : Keel.Faults.Dump; Sequence : Unsigned_32)
     return Slot
   is
      S : Slot := [others => 0];
   begin
      Put (S, 0, Magic);
      Put (S, 1, Sequence);
      Put (S, 2, D.PC);
      Put (S, 3, D.LR);
      Put (S, 4, D.xPSR);
      Put (S, 5, D.Frame);
      Put (S, 6, D.CFSR);
      Put (S, 7, D.HFSR);
      Put (S, 8, D.MMFAR);
      Put (S, 9, D.BFAR);
      Put (S, 10, D.Breadcrumb);
      Put (S, 15, CRC.CRC32 (S (0 .. 59)));
      return S;
   end Encode;

   procedure Decode
     (S : Slot; D : out Keel.Faults.Dump; Sequence : out Unsigned_32;
      Valid : out Boolean)
   is
   begin
      Valid := Get (S, 0) = Magic
        and then Get (S, 15) = CRC.CRC32 (S (0 .. 59));
      Sequence := Get (S, 1);
      D := (PC => Get (S, 2), LR => Get (S, 3), xPSR => Get (S, 4),
            Frame => Get (S, 5), CFSR => Get (S, 6),
            HFSR => Get (S, 7), MMFAR => Get (S, 8),
            BFAR => Get (S, 9), Breadcrumb => Get (S, 10));
   end Decode;
end Keel.FS.Crash;
