--  SPDX-License-Identifier: Apache-2.0
--  The black box: every Period seconds, the station's latest
--  readings, calibrated, as a CSV line in this hour's file. With the
--  clock set the file is YYMMDDHH.CSV; without, Bbbbbhhh.CSV, from
--  the boot count and the hours since boot.
package Logger is
   Header : constant String :=
     "time,uptime_s,bme_c,bme_hpa,bme_rh,sht_c,sht_rh,lux";

   subtype Seconds is Positive range 1 .. 86_400;

   --  Count this boot and read the period from the settings
   procedure Start;
   procedure Poll;

   function Period return Seconds;
   procedure Set_Period (S : Seconds; Saved : out Boolean);

   function File_Name return String;
   function Boot return Natural;
   function Lines return Natural;
   function Failures return Natural;
end Logger;
