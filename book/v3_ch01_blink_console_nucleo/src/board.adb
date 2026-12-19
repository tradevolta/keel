--  SPDX-License-Identifier: Apache-2.0
--  The NUCLEO-G474RE body of Board. The LED and the console pins
--  come from Keel.Boards.Nucleo_G474RE: LD2 on PA5, and LPUART1 on
--  PA2 and PA3, which the board wires to the ST-LINK's virtual COM
--  port. The clock is the 16 MHz HSI16, as in Volume 1's ports.
with Keel.Boards;
with Keel.Boards.Nucleo_G474RE;
with Keel.Bus.UART;          use Keel.Bus.UART;
with Keel.Bus.UART.STM32G4;  use Keel.Bus.UART.STM32G4;
with Keel.Clock.STM32G4;     use Keel.Clock.STM32G4;
with Keel.GPIO;              use Keel.GPIO;
with Keel.GPIO.STM32G4;      use Keel.GPIO.STM32G4;
with Keel.Time;              use Keel.Time;
with Keel.Time.Bare;

package body Board is
   package Pins renames Keel.Boards.Nucleo_G474RE;

   package GPIO renames Keel.GPIO.STM32G4;

   function Port_Of (P : Keel.Boards.ST_Port) return GPIO.Port_Id is
     (case P is
         when Keel.Boards.A => GPIO.A,
         when Keel.Boards.B => GPIO.B,
         when Keel.Boards.C => GPIO.C,
         when Keel.Boards.D => GPIO.D,
         when Keel.Boards.E => GPIO.E,
         when Keel.Boards.F => GPIO.F,
         when Keel.Boards.G => GPIO.G);

   LED : Output_Pin
     (Port => Port_Of (Pins.LED.Port),
      Pin  => Pin_Number (Pins.LED.Number));

   function Name return String is (Pins.Name);

   procedure Initialize (Stat : out Status) is
   begin
      Keel.Time.Bare.Start (Sys_Frequency);
      Open (LPUART1, Baud => 115_200, Stat => Stat, How => Polled);
      if Stat /= Ok then
         return;
      end if;
      Claim (LED, (Initial => Low, others => <>), Stat);
   end Initialize;

   procedure LED_On is
   begin
      Set (LED, High);
   end LED_On;

   procedure LED_Off is
   begin
      Set (LED, Low);
   end LED_Off;

   procedure Put_Line (Text : String) is
   begin
      Write (LPUART1, Text & ASCII.CR & ASCII.LF);
   end Put_Line;

   procedure Wait_Ms (Ms : Natural) is
   begin
      Keel.Time.Bare.Wait_Until
        (Keel.Time.Bare.Clock + Keel.Time.Milliseconds (Ms));
   end Wait_Ms;
end Board;
