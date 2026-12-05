--  SPDX-License-Identifier: Apache-2.0
with Host_Tools;
with Ada.Text_IO; use Ada.Text_IO;
with Keel.Bus.I2C; use Keel.Bus.I2C;
with Keel.Drivers.EEPROM_24LC;
with Model_24LC;

package body EEPROM_Tests is
   package EE is new Keel.Drivers.EEPROM_24LC
     (Model_24LC.Sig, Model_24LC.Timer);

   Failed : Natural := 0;

   procedure Check (Cond : Boolean; What : String) is
   begin
      if not Cond then
         Put_Line ("FAIL: eeprom: " & What);
         Failed := Failed + 1;
      end if;
   end Check;

   procedure Run (Failures : in out Natural) is
      Data : Byte_Array (0 .. 99);
      Back : Byte_Array (0 .. 99);
      Big : Byte_Array (0 .. 299);
      S : Status;
   begin
      for I in Data'Range loop
         Data (I) := Byte (I + 1);
      end loop;
      --  100 bytes from 20: 12, 32, 32 and 24 bytes, four pages
      EE.Write (Model_24LC.Port, 20, Data, S);
      Check (S = Ok, "write " & S'Image);
      Check (Model_24LC.Page_Writes = 4, "page writes"
             & Model_24LC.Page_Writes'Image);
      Check (Model_24LC.Refusals > 0, "no ACK polling seen");
      Check (Model_24LC.Memory (20 .. 119) = Data, "memory");
      Check (Model_24LC.Memory (0 .. 19) = [0 .. 19 => 16#FF#]
             and then Model_24LC.Memory (120 .. 127)
                      = [120 .. 127 => 16#FF#],
             "bytes outside the write");
      EE.Read (Model_24LC.Port, 20, Back, S);
      Check (S = Ok and then Back = Data, "read back");
      EE.Read (Model_24LC.Port, 0, Big, S);
      Check (S = Ok and then Big (20 .. 119) = Data, "300-byte read");
      Model_24LC.Present := False;
      EE.Read (Model_24LC.Port, 0, Back, S);
      Check (S = No_Device, "no chip");
      Model_24LC.Present := True;
      Host_Tools.Say ("eeprom: 100 bytes at 20 in"
                & Model_24LC.Page_Writes'Image & " page writes,"
                & Model_24LC.Refusals'Image & " polls refused;"
                & " read back in 128-byte pieces");
      Failures := Failures + Failed;
   end Run;
end EEPROM_Tests;
