--  SPDX-License-Identifier: Apache-2.0
with Ada.Calendar;
with Ada.Calendar.Conversions;
with GNAT.OS_Lib; use GNAT.OS_Lib;

package body Host_Platform is
   use Interfaces;
   use Keel.Net;

   procedure Host_Entropy
     (Data : out Byte_Array; Stat : out Net_Status)
   is
      FD  : File_Descriptor;
      Got : Integer;
   begin
      Data := [others => 0];
      FD := Open_Read ("/dev/urandom", Binary);
      if FD = Invalid_FD then
         Stat := Io_Error;
         return;
      end if;
      Got := Read (FD, Data (Data'First)'Address, Data'Length);
      Close (FD);
      Stat := (if Got = Data'Length then Ok else Io_Error);
   end Host_Entropy;

   function Host_Clock return Integer_64 is
     (Integer_64
        (Ada.Calendar.Conversions.To_Unix_Time_64 (Ada.Calendar.Clock)));

   function Future_Clock return Integer_64 is
     (Host_Clock + 2 * 365 * 86_400);

   function Past_Clock return Integer_64 is
     (946_684_800);
end Host_Platform;
