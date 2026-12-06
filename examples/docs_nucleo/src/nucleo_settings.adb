--  SPDX-License-Identifier: Apache-2.0
--  The key-value store in flash on the STM32G474: two 2 KB pages at
--  the end of bank 2, which the program in bank 1 never touches. The
--  store's code is the same as on the Pico 2 W.
with Interfaces;          use Interfaces;
with Keel;
with Keel.Clock;
with Keel.Clock.STM32G4;  use Keel.Clock.STM32G4;
with Keel.Flash.STM32G4;
with Keel.FS;             use Keel.FS;
with Keel.FS.KV;
with Keel.Time.Bare;
with Keel.Trace;

procedure Nucleo_Settings is
   package Region is new Keel.Flash.STM32G4.Region (First => 126, Count => 2);
   package Settings is new Keel.FS.KV (Region.Signature);

   Store  : Settings.Store;
   Value  : Settings.Value_Buffer;
   Length : Natural;
   Stat   : Result;
   KStat  : Keel.Status;
   Setup  : Keel.Clock.PLL_Config;
   Found  : Boolean;
   Boots  : Unsigned_8 := 0;
begin
   Keel.Trace.Initialize;
   Keel.Clock.Solve (PLL, HSI16, 150_000_000, False, Setup, Found);
   if Found then
      Run_From_PLL (Setup, KStat);
   end if;
   Keel.Time.Bare.Start (Sys_Frequency);
   Keel.Trace.Put_Line ("dual bank: " & Keel.Flash.STM32G4.Dual_Bank'Image);

   Settings.Mount (Store, Stat);
   if Stat /= Ok then
      Settings.Format (Store, Stat);
   end if;
   Settings.Get (Store, "boots", Value, Length, Stat);
   if Stat = Ok and then Length = 1 then
      Boots := Value (0);
   end if;
   Boots := Boots + 1;
   Settings.Put (Store, "boots", [Boots], Stat);
   Keel.Trace.Put_Line ("boot number" & Boots'Image & ": " & Stat'Image);
   loop
      null;
   end loop;
end Nucleo_Settings;
