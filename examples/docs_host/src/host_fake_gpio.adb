--  SPDX-License-Identifier: Apache-2.0
--  Test application logic with no board: Lamp_Logic drives a fake
--  pin, and the test reads back what the pin did. A debouncer is
--  fed a bouncing button the same way.
with Ada.Text_IO;      use Ada.Text_IO;
with Keel;             use type Keel.Status;
with Keel.GPIO;        use Keel.GPIO;
with Keel.GPIO.Debounce;
with Keel.GPIO.Fake;   use Keel.GPIO.Fake;
with Keel.GPIO.Output_Signature;
with Lamp_Logic;

procedure Host_Fake_GPIO is
   procedure No_Wait is null;   --  the host doesn't need to wait
   package Fake_Pins is new Keel.GPIO.Output_Signature (Output_Pin, Set);
   package Flasher is new Lamp_Logic (Fake_Pins, No_Wait);

   LED    : Output_Pin (15);
   Button : Input_Pin (16);
   Stat   : Keel.Status;
   Clean  : Keel.GPIO.Debounce.Debouncer (Samples => 3);
   Bounce : constant array (1 .. 8) of Level :=
     [High, Low, High, High, High, High, Low, High];
   Changed : Boolean;
begin
   Reset_All;
   Claim (LED, (others => <>), Stat);
   Flasher.Flash (LED, Count => 3);
   Put_Line ("pin 15 changed" & Edges (15)'Image & " times, now "
             & Lamp (15)'Image);
   pragma Assert (Edges (15) = 6 and then Lamp (15) = Low);

   Claim (Button, (Bias => Pull_Down), Stat);
   Keel.GPIO.Debounce.Reset (Clean, Low);
   for Raw of Bounce loop
      Press (16, Raw);   --  the "world" drives the pin
      Keel.GPIO.Debounce.Sample (Clean, Get (Button), Changed);
      if Changed then
         Put_Line ("button is now " & Keel.GPIO.Debounce.Stable (Clean)'Image);
      end if;
   end loop;
end Host_Fake_GPIO;
