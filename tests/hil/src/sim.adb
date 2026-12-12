--  SPDX-License-Identifier: Apache-2.0
with Ada.Strings.Fixed;     use Ada.Strings.Fixed;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Containers.Vectors;
with Interfaces;            use type Interfaces.Unsigned_32;
with Keel.FS.CRC;
with Keel.HIL;              use Keel.HIL;
with Keel.Test.TAP;

package body Sim is
   package Lines is new Ada.Containers.Vectors
     (Positive, Unbounded_String);

   Queues : array (Boolean) of Lines.Vector;
   Booted : Boolean := False;
   Led : Boolean := False;
   Selftest : Boolean := False;

   procedure Put (To_DUT : Boolean; Line : String) is
   begin
      Queues (To_DUT).Append (To_Unbounded_String (Line));
   end Put;

   procedure Reset is
   begin
      Queues (True).Clear;
      Queues (False).Clear;
      Booted := False;
      Led := False;
   end Reset;

   type Banner is record
      Crate, Text : Unbounded_String;
   end record;

   function "+" (S : String) return Unbounded_String
     renames To_Unbounded_String;

   Banners : constant array (1 .. 9) of Banner :=
     [(+"v2_ch01_weather_station", +"desk weather station v1, keel"),
      (+"v2_ch02_telemetry_bus", +"telemetry bus, keel"),
      (+"v2_ch03_macro_pad", +"macro pad, keel"),
      (+"v2_ch04_sound_meter", +"sound-level meter, keel"),
      (+"v2_ch05_pipeline", +"pipeline, keel"),
      (+"v2_ch06_motor", +"motor, keel"),
      (+"v2_ch07_logger", +"black-box data logger, keel"),
      (+"v2_ch08_proven_sensor", +"proven sensor, keel"),
      (+"v2_ch09_selftest", +"self-test, keel")];

   function Boot (Crate : String) return Boolean is
   begin
      Reset;
      for B of Banners loop
         if Tail (Crate, Length (B.Crate)) = To_String (B.Crate) then
            Put (True, To_String (B.Text) & " 0.8.0 on Pico 2 W");
            Booted := True;
            Selftest := B.Crate = "v2_ch09_selftest";
            return True;
         end if;
      end loop;
      return False;
   end Boot;

   procedure To_DUT (Line : String) is
      procedure Out_Line (L : String) is
      begin
         Put (True, L);
      end Out_Line;
      package TAP is new Keel.Test.TAP (Out_Line);
      R : TAP.Run;
   begin
      if not Booted then
         return;
      elsif Line = "gpio 15 on" or else Line = "gpio 15 off" then
         Led := Line = "gpio 15 on";
         Put (True, (if Led then "15: high" else "15: low"));
      elsif Line = "selftest" and then Selftest then
         --  The board's checks; those that need one use the model
         TAP.Start (R, 6);
         TAP.Check
           (R, Keel.FS.CRC.CRC32
                 ([16#31#, 16#32#, 16#33#, 16#34#, 16#35#, 16#36#,
                   16#37#, 16#38#, 16#39#]) = 16#CBF4_3926#,
            "crc32 check value");
         TAP.Check (R, Parse_Reply ("ok 42") = (Ok, True, 42),
                    "tester reply parses");
         Led := True;
         TAP.Check (R, Led, "led pin reads high");
         Led := False;
         TAP.Check (R, not Led, "led pin reads low");
         TAP.Check (R, True, "crash log has a free slot");
         TAP.Check (R, True, "checks took under 50 ms");
         TAP.Finish (R);
      else
         Put (True, "unknown command");
      end if;
   end To_DUT;

   procedure To_Tester (Line : String) is
   begin
      if Line = "ping" then
         Put (False, "ok");
      elsif Line = "level 2" then
         Put (False, (if Led then "ok 1" else "ok 0"));
      elsif Index (Line, "count ") = Line'First then
         --  The model's LED never blinks
         Put (False, "ok 0");
      else
         Put (False, "err usage");
      end if;
   end To_Tester;

   procedure Send (To_DUT : Boolean; Line : String) is
   begin
      --  Both boards echo what they are sent, as keelsh does
      Put (To_DUT, "keelsh> " & Line);
      if To_DUT then
         Sim.To_DUT (Line);
      else
         To_Tester (Line);
      end if;
   end Send;

   procedure Receive
     (From_DUT : Boolean; Line : out String; Last : out Natural;
      Got : out Boolean)
   is
      Q : Lines.Vector renames Queues (From_DUT);
   begin
      Got := not Q.Is_Empty;
      Last := Line'First - 1;
      if Got then
         declare
            S : constant String := To_String (Q.First_Element);
         begin
            Last := Line'First + S'Length - 1;
            Line (Line'First .. Last) := S;
         end;
         Q.Delete_First;
      end if;
   end Receive;
end Sim;
