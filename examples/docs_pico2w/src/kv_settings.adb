--  SPDX-License-Identifier: Apache-2.0
--  Keep settings in flash that survive a reset and a reflash: a
--  key-value store in the last two 4 KB sectors of the Pico 2 W's
--  flash. Here, a boot counter and a name.
with Interfaces;       use Interfaces;
with Keel;
with Keel.Clock.RP2350;
with Keel.Flash.RP2350;
with Keel.FS;          use Keel.FS;
with Keel.FS.KV;
with Keel.Time.Bare;
with Keel.Trace;

procedure KV_Settings is
   --  Sectors 1022 and 1023 of 1024: far past the program image
   package Region is new Keel.Flash.RP2350.Region (First => 1_022, Count => 2);
   package Settings is new Keel.FS.KV (Region.Signature);

   Store  : Settings.Store;
   Value  : Settings.Value_Buffer;
   Length : Natural;
   Stat   : Result;
   KStat  : Keel.Status;
   Boots  : Unsigned_8 := 0;
begin
   Keel.Trace.Initialize;
   Keel.Clock.RP2350.Start_Crystal (KStat);
   Keel.Time.Bare.Start (Keel.Clock.RP2350.Crystal);

   Settings.Mount (Store, Stat);
   if Stat /= Ok then   --  first time: erase and set up the sectors
      Keel.Trace.Put_Line ("mount: " & Stat'Image & ", formatting");
      Settings.Format (Store, Stat);
   end if;

   Settings.Get (Store, "boots", Value, Length, Stat);
   if Stat = Ok and then Length = 1 then
      Boots := Value (0);
   end if;
   Boots := Boots + 1;
   Settings.Put (Store, "boots", [Boots], Stat);
   Keel.Trace.Put_Line ("boot number" & Boots'Image & ": " & Stat'Image);

   Settings.Put (Store, "name", [Character'Pos ('k'), Character'Pos ('e'),
                                 Character'Pos ('e'), Character'Pos ('l')],
                 Stat);
   Keel.Trace.Put_Line ("used" & Settings.Used (Store)'Image & " of"
                        & Settings.Capacity'Image & " bytes");
   loop
      null;
   end loop;
end KV_Settings;
