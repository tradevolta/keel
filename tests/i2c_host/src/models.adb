--  SPDX-License-Identifier: Apache-2.0
with Keel.Drivers.SHT4x;
with Keel.Drivers.VEML7700; use Keel.Drivers.VEML7700;
with Keel.Bus.I2C.Fake;

package body Models is
   pragma Warnings (Off, "formal parameter ""Addr"" is not referenced");
   use type Interfaces.Unsigned_8;
   use type Interfaces.Unsigned_16;

   package SHT is new Keel.Drivers.SHT4x (Keel.Bus.I2C.Fake.Signature);

   Pending  : Byte_Array (0 .. 5) := [others => 0];
   Waiting  : Natural := 0;
   Pointer  : Byte := 0;

   procedure SHT_Write
     (Addr : Device_Address; Data : Byte_Array; Ack : out Boolean)
   is
      procedure Word (At_Index : Natural; W : Natural) is
         Hi : constant Byte := Byte (W / 256);
         Lo : constant Byte := Byte (W mod 256);
      begin
         Pending (At_Index) := Hi;
         Pending (At_Index + 1) := Lo;
         Pending (At_Index + 2) := SHT.CRC8 (Hi, Lo);
      end Word;
   begin
      Ack := True;
      if Data (Data'First) = SHT.Measure_High then
         Word (0, SHT_T_Raw);
         Word (3, SHT_RH_Raw);
         if SHT_Bad_CRC then
            Pending (5) := Pending (5) xor 1;
         end if;
         Waiting := SHT_Busy;
      elsif Data (Data'First) = SHT.Read_Serial then
         Word (0, 16#1234#);
         Word (3, 16#5678#);
         Waiting := 0;
      end if;
   end SHT_Write;

   procedure SHT_Read
     (Addr : Device_Address; Data : out Byte_Array; Ack : out Boolean)
   is
   begin
      Data := [others => 16#FF#];
      if Waiting > 0 then
         Waiting := Waiting - 1;
         SHT_Refusals := SHT_Refusals + 1;
         Ack := False;
         return;
      end if;
      for I in 0 .. Integer'Min (Data'Length, 6) - 1 loop
         Data (Data'First + I) := Pending (I);
      end loop;
      Ack := True;
   end SHT_Read;

   function Setting_Of (Conf : Interfaces.Unsigned_16) return Setting is
      S : Setting := First;
   begin
      for G in Gain_Step loop
         if Natural (Conf / 2**11 and 2#11#) = Gain_Code (G) then
            S.G := G;
         end if;
      end loop;
      for T in Time_Step loop
         if Natural (Conf / 2**6 and 2#1111#) = Time_Code (T) then
            S.IT := T;
         end if;
      end loop;
      return S;
   end Setting_Of;

   procedure VEML_Write
     (Addr : Device_Address; Data : Byte_Array; Ack : out Boolean) is
   begin
      Ack := True;
      Pointer := Data (Data'First);
      if Pointer = Reg_Conf and then Data'Length = 3 then
         VEML_Conf := Interfaces.Unsigned_16 (Data (Data'First + 1))
           + Interfaces.Unsigned_16 (Data (Data'First + 2)) * 256;
      end if;
   end VEML_Write;

   procedure VEML_Read
     (Addr : Device_Address; Data : out Byte_Array; Ack : out Boolean)
   is
      W : Natural := 0;
   begin
      Ack := True;
      if Pointer = Reg_ALS then
         W := Natural (Long_Long_Integer'Min
           (65_535, VEML_Light * 10
                    / Long_Long_Integer (Resolution (Setting_Of
                        (VEML_Conf)))));
      elsif Pointer = Reg_Id then
         W := 16#C481#;
      elsif Pointer = Reg_Conf then
         W := Natural (VEML_Conf);
      end if;
      Data := [others => 0];
      Data (Data'First) := Byte (W mod 256);
      if Data'Length > 1 then
         Data (Data'First + 1) := Byte (W / 256);
      end if;
   end VEML_Read;
end Models;
