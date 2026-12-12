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
