--  SPDX-License-Identifier: Apache-2.0
--  A one-key macro pad: each press of a button from GP16 to GND
--  types "Hello from Keel!" and Enter on the computer the Pico 2 W
--  is plugged into, as a USB keyboard.
with Keel;               use type Keel.Status;
with Keel.Clock;         use type Keel.Clock.Frequency;
with Keel.Clock.RP2350;  use Keel.Clock.RP2350;
with Keel.GPIO;          use Keel.GPIO;
with Keel.GPIO.Debounce; use Keel.GPIO.Debounce;
with Keel.GPIO.RP2350;   use Keel.GPIO.RP2350;
with Keel.Time;          use Keel.Time;
with Keel.Time.Bare;
with Keel.Trace;
with Keys_USB;           use Keys_USB;
with RP2350_SVD;         use type RP2350_SVD.Byte;
with RP2350_SVD.QMI;     use RP2350_SVD.QMI;

procedure USB_Keyboard is
   Flash_Max : constant Keel.Clock.Frequency := 133_000_000;
   Target    : constant Keel.Clock.Frequency := 150_000_000;
   function Flash_Divisor return Keel.Clock.Frequency is
     (if QMI_Periph.M0_TIMING.CLKDIV = 0 then 256
      else Keel.Clock.Frequency (QMI_Periph.M0_TIMING.CLKDIV));

   Button  : Input_Pin (16);
   Bounce  : Debouncer (Samples => 5);
   Changed : Boolean;
   Stat    : Keel.Status;
   PLL     : Keel.Clock.PLL_Config;
   Found   : Boolean;
   Typed   : Natural;
   Next    : Time;
begin
   Keel.Trace.Initialize;
   Start_Crystal (Stat);
   Keel.Clock.Solve (PLL_SYS, Crystal, Target, False, PLL, Found);
   if Found and then Target / Flash_Divisor <= Flash_Max then
      Run_From_PLL (PLL, Stat);
   end if;
   Keel.Time.Bare.Start (Crystal);
   Keel.Clock.Solve (PLL_SYS, Crystal, 48_000_000, False, PLL, Found);
   Start_USB_Clock (PLL, Stat);

   Keel.GPIO.RP2350.Enable;
   Claim (Button, (Bias => Pull_Up), Stat);
   Reset (Bounce, To => High);

   Start (Stat);
   Keel.Trace.Put_Line ("USB keyboard: " & Stat'Image);

   Next := Keel.Time.Bare.Clock;
   loop
      Poll;   --  often: the host polls the keyboard every 10 ms
      if Keel.Time.Bare.Clock >= Next then
         Next := Next + Milliseconds (1);
         Sample (Bounce, Get (Button), Changed);
         if Changed and then Stable (Bounce) = Low
           and then Keys.Is_Ready
         then
            Keys.Type_Text ("Hello from Keel!" & ASCII.LF, Typed);
            Keel.Trace.Put_Line ("queued" & Typed'Image & " keys");
         end if;
      end if;
   end loop;
end USB_Keyboard;
