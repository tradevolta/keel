--  SPDX-License-Identifier: Apache-2.0
with Host_Clock;
with Interfaces;
with Keel.Bus.I2C.Fake;

package body SHT_Model is
   use type Interfaces.Unsigned_8;

   Pending  : Byte_Array (0 .. 5) := [others => 0];
   Ready_At : Natural := 0;
   Active   : Boolean := False;

   --  Sensirion's CRC-8 (datasheet 4.4): polynomial 0x31, start at
   --  0xFF, over the two bytes
   function CRC (Hi, Lo : Byte) return Byte is
      R : Interfaces.Unsigned_8 := 16#FF#;
      procedure Feed (B : Byte) is
      begin
         R := R xor B;
         for Bit in 1 .. 8 loop
            if (R and 16#80#) /= 0 then
               R := Interfaces.Shift_Left (R, 1) xor 16#31#;
            else
               R := Interfaces.Shift_Left (R, 1);
            end if;
         end loop;
      end Feed;
   begin
      Feed (Hi);
      Feed (Lo);
      return R;
   end CRC;

   procedure On_Write
     (Addr : Device_Address; Data : Byte_Array; Ack : out Boolean)
   is
      pragma Unreferenced (Addr);
      procedure Word (At_Index : Natural; W : Natural) is
         Hi : constant Byte := Byte (W / 256);
         Lo : constant Byte := Byte (W mod 256);
      begin
         Pending (At_Index) := Hi;
         Pending (At_Index + 1) := Lo;
         Pending (At_Index + 2) := CRC (Hi, Lo);
      end Word;
   begin
      Ack := True;
      if Data (Data'First) = 16#FD# then
         Word (0, T_Raw);
         Word (3, RH_Raw);
         Measures := Measures + 1;
         if Spoil > 0 then
            Spoil := Spoil - 1;
            Pending (2) := Pending (2) xor 16#01#;
         end if;
         Ready_At := Host_Clock.Now + Measure_Ms;
         Active := True;
      end if;
   end On_Write;

   procedure On_Read
     (Addr : Device_Address; Data : out Byte_Array; Ack : out Boolean)
   is
      pragma Unreferenced (Addr);
   begin
      Data := [others => 16#FF#];
      if not Active or else Host_Clock.Now < Ready_At then
         Ack := False;
         return;
      end if;
      for I in 0 .. Integer'Min (Data'Length, 6) - 1 loop
         Data (Data'First + I) := Pending (I);
      end loop;
      Active := False;
      Ack := True;
   end On_Read;

   procedure Attach is
   begin
      Keel.Bus.I2C.Fake.Attach_Model (Address, On_Write'Access,
                                      On_Read'Access);
   end Attach;

   procedure Detach is
   begin
      Keel.Bus.I2C.Fake.Detach (Address);
   end Detach;
end SHT_Model;
