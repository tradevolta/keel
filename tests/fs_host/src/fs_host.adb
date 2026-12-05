--  SPDX-License-Identifier: Apache-2.0
--  fs_host: Chapter 7's storage tests. The CRCs against their check
--  values, the key/value store, FAT on real disk images, and the
--  SD card and EEPROM drivers against models.
with Ada.Command_Line;
with Host_Tools;
with Ada.Text_IO;   use Ada.Text_IO;
with Interfaces;    use Interfaces;
with Keel.FS;       use Keel.FS;
with Keel.FS.CRC;   use Keel.FS.CRC;
with EEPROM_Tests;
with FAT_Tests;
with KV_Tests;
with SD_Tests;

procedure FS_Host is
   Failures : Natural := 0;

   --  "123456789", the check string of every CRC catalogue
   Check_String : constant Byte_Array (0 .. 8) :=
     [49, 50, 51, 52, 53, 54, 55, 56, 57];
   CMD0 : constant Byte_Array (0 .. 4) := [16#40#, 0, 0, 0, 0];
   CMD8 : constant Byte_Array (0 .. 4) := [16#48#, 0, 0, 1, 16#AA#];

   procedure Check (Cond : Boolean; What : String) is
   begin
      if not Cond then
         Put_Line ("FAIL: " & What);
         Failures := Failures + 1;
      end if;
   end Check;
begin
   Check (CRC32 (Check_String) = 16#CBF4_3926#, "CRC-32 check value");
   Check (CRC16 (Check_String) = 16#31C3#, "CRC-16 check value");
   Check (CRC7 (Check_String) = 16#75#, "CRC-7 check value");
   Check (CRC7 (CMD0) * 2 + 1 = 16#95#, "CMD0 ends in 0x95");
   Check (CRC7 (CMD8) * 2 + 1 = 16#87#, "CMD8 ends in 0x87");
   Host_Tools.Say ("crc: CRC-32, CRC-16 and CRC-7 match their check values;"
             & " CMD0 0x95, CMD8 0x87");
   KV_Tests.Run (Failures);
   FAT_Tests.Run (Failures);
   SD_Tests.Run (Failures);
   EEPROM_Tests.Run (Failures);
   if Failures = 0 then
      Put_Line ("fs_host: all passed");
   else
      Put_Line ("fs_host:" & Failures'Image & " failed");
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
   end if;
end FS_Host;
