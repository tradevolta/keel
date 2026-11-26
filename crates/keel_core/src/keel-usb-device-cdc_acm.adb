--  SPDX-License-Identifier: Apache-2.0
package body Keel.USB.Device.CDC_ACM
  with SPARK_Mode
is
   use Interfaces;

   --  dwDTERate is little-endian, then bCharFormat, bParityType and
   --  bDataBits
   function Encode (L : Line_Coding) return Coding_Bytes is
     ([Byte (L.Rate and 16#FF#),
       Byte (Shift_Right (L.Rate, 8) and 16#FF#),
       Byte (Shift_Right (L.Rate, 16) and 16#FF#),
       Byte (Shift_Right (L.Rate, 24)),
       Stop_Bits'Pos (L.Stop), Parity_Kind'Pos (L.Parity), L.Bits]);

   procedure Decode
     (B : Coding_Bytes; L : out Line_Coding; Valid : out Boolean) is
   begin
      L := (others => <>);
      Valid := B (4) <= 2 and then B (5) <= 4
               and then B (6) in 5 | 6 | 7 | 8 | 16;
      if Valid then
         L :=
           (Rate   => Unsigned_32 (B (0))
                      or Shift_Left (Unsigned_32 (B (1)), 8)
                      or Shift_Left (Unsigned_32 (B (2)), 16)
                      or Shift_Left (Unsigned_32 (B (3)), 24),
            Stop   => Stop_Bits'Val (B (4)),
            Parity => Parity_Kind'Val (B (5)),
            Bits   => B (6));
      end if;
   end Decode;
end Keel.USB.Device.CDC_ACM;
