--  SPDX-License-Identifier: Apache-2.0
with AUnit.Assertions;      use AUnit.Assertions;
with Keel.Bus.I2C;          use Keel.Bus.I2C;
with Keel.Bus.I2C.Fake;
with Keel.Bus.I2C.Fake.Script;
with Keel.Drivers;          use Keel.Drivers;
with Keel.Drivers.SHT4x;

package body Answer_Tests is
   use AUnit.Test_Cases.Registration;
   package Script renames Keel.Bus.I2C.Fake.Script;
   package SHT is new Keel.Drivers.SHT4x (Keel.Bus.I2C.Fake.Signature);

   Bus : Keel.Bus.I2C.Fake.Controller;

   --  Exercise 2: the sensor refuses the read twice, then answers
   procedure Refused_Twice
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
      Script.Expect_Nack;
      Script.Expect_Read
        ([16#66#, 16#66#, 16#93#, 16#80#, 16#00#, 16#A2#]);
      SHT.Start (Dev, Bus, Stat);
      Assert (Stat = Keel.Drivers.Ok, "start: " & Stat'Image);
      SHT.Collect (Dev, Bus, C, RH, Stat);
      Assert (Stat = Not_Ready, "first: " & Stat'Image);
      SHT.Collect (Dev, Bus, C, RH, Stat);
      Assert (Stat = Not_Ready, "second: " & Stat'Image);
      SHT.Collect (Dev, Bus, C, RH, Stat);
      Assert (Stat = Keel.Drivers.Ok, "third: " & Stat'Image);
      Assert (C = 2_500 and then RH = 5_650, "values");
      Assert (Script.Done, Script.Problem);
   end Refused_Twice;

   --  Exercise 3: a read where the script expects a write
   procedure Read_For_Write
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      S : Keel.Bus.I2C.Status;
      Data : Byte_Array (0 .. 5);
   begin
      Keel.Bus.I2C.Fake.Reset_Bus;
      Keel.Bus.I2C.Fake.Open (Bus);
      Script.Attach (16#44#);
      Script.Expect_Write ([16#FD#]);
      Keel.Bus.I2C.Fake.Read (Bus, 16#44#, Data, S);
      Assert (S /= Ok, "a read where a write belongs was answered");
      Assert (Script.Problem = "step 1: a read, expected a write",
              Script.Problem);
      Assert (not Script.Done, "the script says it is done");
   end Read_For_Write;

   overriding procedure Register_Tests (T : in out Case_Type) is
   begin
      Register_Routine (T, Refused_Twice'Access,
                        "SHT40 refuses the read twice");
      Register_Routine (T, Read_For_Write'Access,
                        "script: a read where a write belongs");
   end Register_Tests;

   overriding function Name (T : Case_Type) return AUnit.Message_String
   is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Volume 2, Chapter 9 answers");
   end Name;
end Answer_Tests;
