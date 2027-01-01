--  SPDX-License-Identifier: Apache-2.0
--  Experimental: a Pico 2 W advertises as Keel-BLE and serves one
--  readable GATT characteristic whose value is "Keel". Progress is
--  printed on Keel.Trace. Not yet run on hardware.
with Keel;              use type Keel.Status;
with Keel.Clock;
with Keel.Clock.RP2350; use Keel.Clock.RP2350;
with Keel.GPIO.RP2350;
with Keel.Time.Bare;
with Keel.Trace;
with Keel.BLE;          use Keel.BLE;
with Keel.BLE.CYW43;
with Keel.BLE.Peripheral; use Keel.BLE.Peripheral;
with Rig;

procedure Ble_Advertise is
   Stat : BLE_Status;
   Clock_Stat : Keel.Status;
   Svc  : constant UUID_128 :=
     [16#FB#, 16#34#, 16#9B#, 16#5F#, 16#80#, 16#00#, 16#00#, 16#80#,
      16#00#, 16#40#, 16#01#, 16#00#, 16#6C#, 16#65#, 16#65#, 16#6B#];
   Chr  : constant UUID_128 :=
     [16#FB#, 16#34#, 16#9B#, 16#5F#, 16#80#, 16#00#, 16#00#, 16#80#,
      16#00#, 16#40#, 16#02#, 16#00#, 16#6C#, 16#65#, 16#65#, 16#6B#];
   Val  : constant Byte_Array :=
     [Character'Pos ('K'), Character'Pos ('e'),
      Character'Pos ('e'), Character'Pos ('l')];
   Last : State := Idle;

   procedure Halt (What : String) is
   begin
      Keel.Trace.Put_Line (What);
      loop
         null;
      end loop;
   end Halt;
begin
   Keel.Trace.Initialize;
   Start_Crystal (Clock_Stat);
   Keel.Time.Bare.Start (Crystal);
   Keel.GPIO.RP2350.Enable;

   Rig.Radio.Open (Stat);
   if Stat /= Ok then
      Halt ("CYW43 BLE: " & Stat'Image);
   end if;
   Keel.Trace.Put_Line ("CYW43 HCI up");

   Open (Rig.Per, "Keel-BLE", Svc, Chr, Val, Stat);
   if Stat /= Ok then
      Halt ("Peripheral: " & Stat'Image);
   end if;

   loop
      Service (Rig.Per, Stat);
      if Stat /= Ok then
         Halt ("Service: " & Stat'Image);
      end if;
      if State_Of (Rig.Per) /= Last then
         Last := State_Of (Rig.Per);
         Keel.Trace.Put_Line ("state " & Last'Image);
      end if;
   end loop;
end Ble_Advertise;
