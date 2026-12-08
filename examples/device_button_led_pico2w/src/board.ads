--  SPDX-License-Identifier: Apache-2.0
--  The Pico 2 W: its controller and the pins the program uses.
with Keel.GPIO;
with Keel.Time;
with Keel.Device;
with Keel.Device.Gpio;

package Board is
   procedure Initialize;

   function Gpio
     return not null access Keel.Device.Gpio.Controller'Class;

   --  A button from GP16 to GND, on the internal pull-up
   Button_Pin    : constant Keel.Device.Pin_Number := 16;
   Button_Mode   : constant Keel.Device.Pin_Mode :=
     Keel.Device.Input_Pull_Up;
   Button_Active : constant Keel.GPIO.Polarity := Keel.GPIO.Active_Low;

   --  An LED from GP15 through a resistor to GND
   LED_Pin       : constant Keel.Device.Pin_Number := 15;

   function Now return Keel.Time.Time;
   procedure Wait_Until (T : Keel.Time.Time);

   --  Stops with a trace line unless Stat is Ok
   procedure Check (Stat : Keel.Device.Status; What : String);
end Board;
