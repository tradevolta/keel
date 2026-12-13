--  SPDX-License-Identifier: Apache-2.0
package body Test_Models is
   function Invert
     (Who : Keel.Bus.SPI.Device_Number; Sent : Unsigned_8)
     return Unsigned_8
   is
      pragma Unreferenced (Who);
   begin
      return not Sent;
   end Invert;

   Col, Col_Start, Pg, Pg_Start : Natural := 0;
   Col_End : Natural := 127;
   Pg_End : Natural := 7;
   --  A command waiting for its arguments
   Pending_Cmd : Unsigned_8 := 0;
   Pending : Natural := 0;
   Args : array (1 .. 2) of Natural := [0, 0];

   procedure Reset_Oled is
   begin
      Ram := [others => 16#AA#];
      Commands := [others => 0];
      Command_Count := 0;
      Col := 0;
      Col_Start := 0;
      Col_End := 127;
      Pg := 0;
      Pg_Start := 0;
      Pg_End := 7;
      Pending := 0;
   end Reset_Oled;

   function Arguments (C : Unsigned_8) return Natural is
     (case C is
        when 16#21# | 16#22# => 2,
        when 16#D5# | 16#A8# | 16#D3# | 16#8D# | 16#20# | 16#DA#
           | 16#81# | 16#D9# | 16#DB# => 1,
        when others => 0);

   procedure Command (B : Unsigned_8) is
   begin
      if Command_Count < Commands'Last then
         Command_Count := Command_Count + 1;
         Commands (Command_Count) := B;
      end if;
      if Pending > 0 then
         Args (Arguments (Pending_Cmd) - Pending + 1) := Natural (B);
         Pending := Pending - 1;
         if Pending = 0 and then Pending_Cmd = 16#21# then
            Col_Start := Args (1);
            Col_End := Args (2);
            Col := Col_Start;
         elsif Pending = 0 and then Pending_Cmd = 16#22# then
            Pg_Start := Args (1);
            Pg_End := Args (2);
            Pg := Pg_Start;
         end if;
      else
         Pending_Cmd := B;
         Pending := Arguments (B);
      end if;
   end Command;

   procedure Data_Byte (B : Unsigned_8) is
   begin
      Ram (Pg * 128 + Col) := B;
      if Col = Col_End then
         Col := Col_Start;
         Pg := (if Pg = Pg_End then Pg_Start else Pg + 1);
      else
         Col := Col + 1;
      end if;
   end Data_Byte;

   procedure Oled_Write
     (Addr : Keel.Bus.I2C.Device_Address;
      Data : Keel.Bus.I2C.Byte_Array;
      Ack : out Boolean)
   is
      pragma Unreferenced (Addr);
   begin
      Ack := True;
      for J in Data'First + 1 .. Data'Last loop
         if Data (Data'First) = 16#40# then
            Data_Byte (Data (J));
         else
            Command (Data (J));
         end if;
      end loop;
   end Oled_Write;

   procedure Oled_Read
     (Addr : Keel.Bus.I2C.Device_Address;
      Data : out Keel.Bus.I2C.Byte_Array;
      Ack : out Boolean)
   is
      pragma Unreferenced (Addr);
   begin
      Data := [others => 0];
      Ack := True;
   end Oled_Read;
end Test_Models;
