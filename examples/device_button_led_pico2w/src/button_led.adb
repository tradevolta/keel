--  SPDX-License-Identifier: Apache-2.0
--  Experimental: a button and an LED through Keel.Device, the same
--  program on every board; only Board names the chip and the pins.
--  As with nanoFramework's GpioButton, a press is a release: Press
--  toggles the LED, Double_Press starts a blink, Holding_Started
--  lights it and Holding_Completed puts it out.
with Keel.Time;   use Keel.Time;
with Keel.Device; use Keel.Device;
with Keel.Device.Button;      use Keel.Device.Button;
with Keel.Device.Button.Gpio; use Keel.Device.Button.Gpio;
with Keel.Device.LED.Gpio;    use Keel.Device.LED.Gpio;
with Board;

procedure Button_Led is
   --  Polled every 10 ms: two polls in a row debounce 20 ms
   Button : Gpio_Button (Samples => 2);
   LED    : Gpio_LED;
   Events : Event_Set;
   Stat   : Status;
   Next   : Time;
begin
   Board.Initialize;
   Open (Button, Board.Gpio.all, Board.Button_Pin, Board.Now, Stat,
         Mode   => Board.Button_Mode,
         Active => Board.Button_Active,
         Config => (Holding              => Milliseconds (1_000),
                    Double_Press         => Milliseconds (400),
                    Holding_Enabled      => True,
                    Double_Press_Enabled => True));
   Board.Check (Stat, "button");
   Open (LED, Board.Gpio.all, Board.LED_Pin, Stat);
   Board.Check (Stat, "LED");

   --  Three short blinks: the program is running
   for J in 1 .. 6 loop
      Toggle (LED, Stat);
      Board.Wait_Until (Board.Now + Milliseconds (120));
   end loop;

   Next := Board.Now;
   loop
      Poll (Button, Board.Now, Events, Stat);
      if Events (Press) then
         Toggle (LED, Stat);
      end if;
      if Events (Double_Press) then
         Blink (LED, Milliseconds (250), 50, Board.Now, Stat);
      end if;
      if Events (Holding_Started) then
         On (LED, Stat);
      end if;
      if Events (Holding_Completed) then
         Off (LED, Stat);
      end if;
      Update (LED, Board.Now, Stat);

      Next := Next + Milliseconds (10);
      Board.Wait_Until (Next);
   end loop;
end Button_Led;
