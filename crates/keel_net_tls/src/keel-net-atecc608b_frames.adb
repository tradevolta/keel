--  SPDX-License-Identifier: Apache-2.0
package body Keel.Net.ATECC608B_Frames
  with SPARK_Mode
is
   function CRC16 (Data : Byte_Array) return Unsigned_16 is
      CRC : Unsigned_16 := 0;
   begin
      for B of Data loop
         CRC := CRC xor Shift_Left (Unsigned_16 (B), 8);
         for Bit in 1 .. 8 loop
            pragma Loop_Invariant (True);
            if (CRC and 16#8000#) /= 0 then
               CRC := Shift_Left (CRC, 1) xor 16#8005#;
            else
               CRC := Shift_Left (CRC, 1);
            end if;
         end loop;
      end loop;
      return CRC;
   end CRC16;

   procedure Append_CRC (Packet : in out Byte_Array; Last : in out Natural) is
      C : constant Unsigned_16 :=
        CRC16 (Packet (Packet'First .. Packet'First + Last - 1));
   begin
      Packet (Packet'First + Last) := Byte (C and 16#FF#);
      Packet (Packet'First + Last + 1) := Byte (Shift_Right (C, 8));
      Last := Last + 2;
      Packet (Packet'First) := Byte (Last);
   end Append_CRC;
end Keel.Net.ATECC608B_Frames;
