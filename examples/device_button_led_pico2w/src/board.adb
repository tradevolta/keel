--  SPDX-License-Identifier: Apache-2.0
with Keel.Device.Gpio.RP2350;
with Keel.Time.Bare;
with Keel.Trace;

package body Board is
   use type Keel.Device.Status;

   Controller : aliased Keel.Device.Gpio.RP2350.Controller;

   procedure Initialize is
   begin
      Keel.Trace.Initialize;
      --  clk_ref runs at 12 MHz from the crystal after reset
      Keel.Time.Bare.Start (12_000_000);
   end Initialize;

   function Gpio
     return not null access Keel.Device.Gpio.Controller'Class
   is (Controller'Access);

   function Now return Keel.Time.Time is (Keel.Time.Bare.Clock);

   procedure Wait_Until (T : Keel.Time.Time) is
   begin
      Keel.Time.Bare.Wait_Until (T);
   end Wait_Until;

   procedure Check (Stat : Keel.Device.Status; What : String) is
   begin
      if Stat /= Keel.Device.Ok then
         Keel.Trace.Put_Line
           ("button_led: " & What & ": " & Stat'Image);
         loop
            null;
         end loop;
      end if;
   end Check;
end Board;
