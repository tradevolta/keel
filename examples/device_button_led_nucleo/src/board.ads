--  SPDX-License-Identifier: Apache-2.0
--  The NUCLEO-G474RE: its controller and the pins the program uses.
with Keel.GPIO;
with Keel.Time;
with Keel.Device;
with Keel.Device.Gpio;
with Keel.Device.Gpio.STM32G4;

package Board is
   package G4 renames Keel.Device.Gpio.STM32G4;

   procedure Initialize;

   function Gpio
     return not null access Keel.Device.Gpio.Controller'Class;

   --  B1, the blue user button on PC13: high when pressed, with
   --  the board's own pull-down
   Button_Pin    : constant Keel.Device.Pin_Number :=
     G4.Number_Of (G4.Chip.C, 13);
   Button_Mode   : constant Keel.Device.Pin_Mode :=
     Keel.Device.Input;
   Button_Active : constant Keel.GPIO.Polarity := Keel.GPIO.Active_High;

   --  LD2, the green user LED on PA5, lit when high
   LED_Pin       : constant Keel.Device.Pin_Number :=
     G4.Number_Of (G4.Chip.A, 5);

   function Now return Keel.Time.Time;
   procedure Wait_Until (T : Keel.Time.Time);

   --  Stops with a trace line unless Stat is Ok
   procedure Check (Stat : Keel.Device.Status; What : String);
end Board;
