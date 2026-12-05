--  SPDX-License-Identifier: Apache-2.0
with Interfaces; use Interfaces;
with Keel.Bus.I2C; use Keel.Bus.I2C;
with Keel.Drivers.EEPROM_24LC;
with Keel.FS;
with Keel.FS.Bytes; use Keel.FS.Bytes;
with Keel.FS.CRC;
with Keel.Time;
with Keel.Time.Bare;
with Sensor_Bus;
with Text; use Text;

package body Calibration is
   package Timer is new Keel.Time.Clock_Signature
     (Keel.Time.Bare.Clock, Keel.Time.Bare.Wait_Until);
   package EE is new Keel.Drivers.EEPROM_24LC
     (Sensor_Bus.Signature, Timer);

   --  A copy: sequence, the three offsets, then the CRC-32 of those
   --  16 bytes. Copy A is in page 0, copy B in page 1.
   Copy_Size : constant := 20;
   subtype Raw is Keel.FS.Byte_Array (0 .. Copy_Size - 1);
   type Copy is (A, B);
   Place : constant array (Copy) of Natural := [A => 0, B => 32];

   Valid : array (Copy) of Boolean := [others => False];
   Sequence : array (Copy) of Unsigned_32 := [others => 0];
   Values : Offsets;

   function Signed (V : Unsigned_32) return Integer is
     (if V < 2**31 then Integer (V)
      else Integer (Long_Long_Integer (V) - 2**32));

   function Encode (O : Offsets; N : Unsigned_32) return Raw is
      R : Raw := [others => 0];
   begin
      Put_32 (R, 0, N);
      Put_32 (R, 4, Unsigned_32'Mod (O.Centi_C));
      Put_32 (R, 8, Unsigned_32'Mod (O.Pascals));
      Put_32 (R, 12, Unsigned_32'Mod (O.Centi_RH));
      Put_32 (R, 16, Keel.FS.CRC.CRC32 (R (0 .. 15)));
      return R;
   end Encode;

   procedure Load (Stat : out Status) is
      Got : Byte_Array (0 .. Copy_Size - 1);
      Found : Boolean := False;
      Newest : Copy := A;
   begin
      Values := (others => 0);
      for C in Copy loop
         EE.Read (Sensor_Bus.Port, Place (C), Got, Stat);
         if Stat /= Ok then
            return;
         end if;
         declare
            R : constant Raw := Raw (Got);
         begin
            Valid (C) :=
              Get_32 (R, 16) = Keel.FS.CRC.CRC32 (R (0 .. 15));
            Sequence (C) := Get_32 (R, 0);
            if Valid (C)
              and then (not Found
                        or else Sequence (C) > Sequence (Newest))
            then
               Found := True;
               Newest := C;
               Values := (Centi_C => Signed (Get_32 (R, 4)),
                          Pascals => Signed (Get_32 (R, 8)),
                          Centi_RH => Signed (Get_32 (R, 12)));
            end if;
         end;
      end loop;
   end Load;

   function Current return Offsets is (Values);

   procedure Save (O : Offsets; Stat : out Status) is
      Target : constant Copy :=
        (if not Valid (A) then A
         elsif not Valid (B) then B
         elsif Sequence (A) <= Sequence (B) then A
         else B);
      Next : constant Unsigned_32 :=
        Unsigned_32'Max ((if Valid (A) then Sequence (A) else 0),
                         (if Valid (B) then Sequence (B) else 0)) + 1;
   begin
      EE.Write (Sensor_Bus.Port, Place (Target),
                Byte_Array (Encode (O, Next)), Stat);
      if Stat = Ok then
         --  Read both back: what Current gives is what the chip holds
         Load (Stat);
      end if;
   end Save;

   function Copies return String is
      function One (C : Copy) return String is
        ("copy " & C'Image & " sequence "
         & Image (Natural (Sequence (C) mod 2**30))
         & (if Valid (C) then " valid" else " invalid"));
   begin
      return One (A) & ", " & One (B);
   end Copies;
end Calibration;
