--  SPDX-License-Identifier: Apache-2.0
with AUnit.Assertions; use AUnit.Assertions;
with Interfaces; use Interfaces;
with Keel;
with Keel.Bus.I2C; use Keel.Bus.I2C;
with Keel.Bus.I2C.Fake;
with Keel.Bus.I2C.Fake.Script;
with Keel.Drivers; use Keel.Drivers;
with Keel.Drivers.SHT4x;
with Keel.Crash;
with Keel.FS; use type Keel.FS.Result;
with Keel.FS.Crash;
with Keel.FS.Crash_Log;
with Keel.HIL; use Keel.HIL;
with Keel.Test.TAP;
with Ram_Flash;

package body Keel_Tests is
   use AUnit.Test_Cases.Registration;
   package Script renames Keel.Bus.I2C.Fake.Script;
   package SHT is new Keel.Drivers.SHT4x (Keel.Bus.I2C.Fake.Signature);
   use type Keel.Crash.Dump;

   Bus : Keel.Bus.I2C.Fake.Controller;

   --  The SHT40 driver against a script: measure, refused, read
   procedure SHT40_Script
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      Dev : SHT.Device;
      C : SHT.Centi_Celsius;
      RH : SHT.Centi_Percent;
      Stat : Reading_Status;
   begin
      Keel.Bus.I2C.Fake.Reset_Bus;
      Keel.Bus.I2C.Fake.Open (Bus);
      Script.Attach (16#44#);
      Script.Expect_Write ([16#FD#]);
      Script.Expect_Nack;
      Script.Expect_Read
        ([16#66#, 16#66#, 16#93#, 16#80#, 16#00#, 16#A2#]);
      SHT.Start (Dev, Bus, Stat);
      Assert (Stat = Keel.Drivers.Ok, "start: " & Stat'Image);
      SHT.Collect (Dev, Bus, C, RH, Stat);
      Assert (Stat = Not_Ready, "busy sensor: " & Stat'Image);
      SHT.Collect (Dev, Bus, C, RH, Stat);
      Assert (Stat = Keel.Drivers.Ok, "collect: " & Stat'Image);
      Assert (C = 2_500, "T " & C'Image);
      Assert (RH = 5_650, "RH " & RH'Image);
      Assert (Script.Done, Script.Problem);
   end SHT40_Script;

   --  A driver that sends the wrong command is caught at that byte
   procedure Script_Catches
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      S : Keel.Bus.I2C.Status;
   begin
      Keel.Bus.I2C.Fake.Reset_Bus;
      Keel.Bus.I2C.Fake.Open (Bus);
      Script.Attach (16#44#);
      Script.Expect_Write ([16#FD#]);
      Keel.Bus.I2C.Fake.Write (Bus, 16#44#, [16#F6#], S);
      Assert (S /= Ok, "the wrong command was acknowledged");
      Assert (Script.Problem
              = "step 1: byte 1 was 16#F6#, expected 16#FD#",
              Script.Problem);
   end Script_Catches;

   --  TAP into a buffer
   Out_Text : String (1 .. 400);
   Out_Last : Natural := 0;
   procedure Put (Line : String) is
   begin
      Out_Text (Out_Last + 1 .. Out_Last + Line'Length + 1) :=
        Line & ASCII.LF;
      Out_Last := Out_Last + Line'Length + 1;
   end Put;
   package TAP is new Keel.Test.TAP (Put);
   use type TAP.Line_Kind;

   procedure TAP_Lines (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      R : TAP.Run;
      LF : constant Character := ASCII.LF;
   begin
      Out_Last := 0;
      TAP.Start (R, 3);
      TAP.Check (R, True, "first");
      TAP.Check (R, False, "second");
      TAP.Finish (R);
      Assert (Out_Text (1 .. Out_Last) =
                "TAP version 14" & LF & "1..3" & LF & "ok 1 - first"
                & LF & "not ok 2 - second" & LF
                & "# planned 3 but ran 2" & LF & "# passed 1 of 3"
                & LF, Out_Text (1 .. Out_Last));
      Assert (not TAP.Passed (R), "a failed run passed");
      Assert (TAP.Classify ("not ok 2 - x") = TAP.Fail, "fail");
      Assert (TAP.Plan_Count ("1..12") = 12, "plan");
      Assert (TAP.Plan_Count ("1..x") = 0, "bad plan");
   end TAP_Lines;

   procedure Replies (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert (Parse_Reply ("ok") = (Ok, False, 0), "ok");
      Assert (Parse_Reply ("ok 1234") = (Ok, True, 1234), "ok N");
      Assert (Parse_Reply ("ok 999999999").N = 999_999_999, "max");
      Assert (Parse_Reply ("ok 1000000000").Kind = None, "too big");
      Assert (Parse_Reply ("ok 12a").Kind = None, "not a number");
      Assert (Parse_Reply ("err timeout").Kind = Err, "err");
      Assert (Parse_Reply ("keelsh> count 2 1000").Kind = None, "echo");
   end Replies;

   package Log is new Keel.FS.Crash_Log (Ram_Flash.Region);

   procedure Crash_Dumps
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      D : constant Keel.Crash.Dump :=
        (PC => 16#1000_0F3C#, LR => 16#1000_0E21#,
         xPSR => 16#2100_0000#, Frame => 16#2007_FF60#,
         CFSR => 16#0200_0000#, HFSR => 16#4000_0000#,
         MMFAR => 0, BFAR => 0, Breadcrumb => 7);
      Got : Keel.Crash.Dump;
      Seq : Unsigned_32;
      Valid : Boolean;
      R : Keel.FS.Result;
      S : Keel.FS.Crash.Slot;
   begin
      Log.Clear (R);
      Assert (R = Keel.FS.Ok and then Log.Count = 0, "clear");
      for I in 1 .. Log.Slots loop
         Log.Save (D, R);
         Assert (R = Keel.FS.Ok, "save" & I'Image);
      end loop;
      Log.Save (D, R);
      Assert (R = Keel.FS.Full, "a full log saved");
      Log.Get (3, Got, Seq, Valid);
      Assert (Valid and then Got = D and then Seq = 3, "get");
      --  One bit flipped in a stored dump: its CRC catches it
      S := Keel.FS.Crash.Encode (D, 1);
      S (8) := S (8) xor 16#01#;
      Keel.FS.Crash.Decode (S, Got, Seq, Valid);
      Assert (not Valid, "a damaged dump passed");
      Log.Clear (R);
      Ram_Flash.Refuse := True;
      Log.Save (D, R);
      Assert (R = Keel.FS.Device_Error, "refused: " & R'Image);
   end Crash_Dumps;

   overriding procedure Register_Tests (T : in out Case_Type) is
   begin
      Register_Routine (T, SHT40_Script'Access, "SHT40 on a script");
      Register_Routine (T, Script_Catches'Access,
                        "script catches a wrong byte");
      Register_Routine (T, TAP_Lines'Access, "TAP lines");
      Register_Routine (T, Replies'Access, "tester replies");
      Register_Routine (T, Crash_Dumps'Access, "crash log");
   end Register_Tests;

   overriding function Name (T : Case_Type) return AUnit.Message_String
   is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Keel test tools");
   end Name;
end Keel_Tests;
