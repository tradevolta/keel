--  SPDX-License-Identifier: Apache-2.0
--  The Pico 2 W body of Board. The LED and the console pins come
--  from Keel.Boards.Pico_2_W: the LED on GP15, UART0 on GP0 and GP1.
--  The clock is the 12 MHz crystal, as in Volume 1, Chapter 15.
with Keel.Boards.Pico_2_W;
with Keel.Bus.UART;          use Keel.Bus.UART;
with Keel.Bus.UART.RP2350;   use Keel.Bus.UART.RP2350;
with Keel.Clock.RP2350;      use Keel.Clock.RP2350;
with Keel.GPIO;              use Keel.GPIO;
with Keel.GPIO.RP2350;       use Keel.GPIO.RP2350;
with Keel.Time;              use Keel.Time;
with Keel.Time.Bare;

package body Board is
   package Pins renames Keel.Boards.Pico_2_W;

   LED : Output_Pin (Pin_Id (Pins.LED));

   function Name return String is (Pins.Name);

   procedure Initialize (Stat : out Status) is
   begin
      Start_Crystal (Stat);
      if Stat /= Ok then
         return;
      end if;
      Keel.Time.Bare.Start (Crystal);
      Keel.GPIO.RP2350.Enable;
      Open (UART0, TX => Pin_Id (Pins.Console_TX),
            RX => Pin_Id (Pins.Console_RX),
            Baud => 115_200, Stat => Stat, How => Polled);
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
      Write (UART0, Text & ASCII.CR & ASCII.LF);
   end Put_Line;

   procedure Wait_Ms (Ms : Natural) is
   begin
      Keel.Time.Bare.Wait_Until
        (Keel.Time.Bare.Clock + Keel.Time.Milliseconds (Ms));
   end Wait_Ms;
end Board;
