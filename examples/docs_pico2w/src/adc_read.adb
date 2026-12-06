--  SPDX-License-Identifier: Apache-2.0
--  Read a potentiometer on GP26 (ADC input 0; ends to 3V3 and GND)
--  and the chip's temperature sensor, once a second. The pot's code
--  is oversampled by 16 samples for 2 extra bits.
with Keel;              use type Keel.Status;
with Keel.ADC;          use Keel.ADC;
with Keel.ADC.RP2350;   use Keel.ADC.RP2350;
with Keel.Clock;
with Keel.Clock.RP2350; use Keel.Clock.RP2350;
with Keel.GPIO.RP2350;
with Keel.Time;         use Keel.Time;
with Keel.Time.Bare;
with Keel.Trace;
with Keel.Units;        use Keel.Units;

procedure ADC_Read is
   Pot   : constant Channel := 0;   --  GP26
   Stat  : Keel.Status;
   PLL   : Keel.Clock.PLL_Config;
   Found : Boolean;
   Value : Code;
   Total : Natural;
   Next  : Time;

   procedure Check (What : String) is
   begin
      if Stat /= Keel.Ok then
         Keel.Trace.Put_Line (What & ": " & Stat'Image);
         loop
            null;
         end loop;
      end if;
   end Check;
begin
   Keel.Trace.Initialize;
   Start_Crystal (Stat);
   Check ("crystal");
   Keel.Time.Bare.Start (Crystal);
   Keel.GPIO.RP2350.Enable;

   --  The ADC needs clk_adc at 48 MHz, from pll_usb
   Keel.Clock.Solve (PLL_SYS, Crystal, 48_000_000, False, PLL, Found);
   Start_ADC_Clock (PLL, Stat);
   Check ("clk_adc");
   Enable (Stat);
   Check ("ADC");
   Claim (Pot, Stat);
   Check ("GP26");
   Claim (Temperature_Sensor, Stat);
   Check ("sensor");

   Next := Keel.Time.Bare.Clock;
   loop
      Total := 0;
      for I in 1 .. Samples_For (2) loop
         Read (Pot, Value, Stat);
         Total := Total + Value;
      end loop;
      Value := Oversample (Converter, Total, 2);
      Keel.Trace.Put_Line
        ("pot" & Value'Image & " of" & Top (Converter, 2)'Image & ", "
         & Volts'Image (To_Volts (Converter, Value, 2)) & " V");

      Read (Temperature_Sensor, Value, Stat);
      Keel.Trace.Put_Line
        ("chip " & Celsius'Image
           (Temperature (Sensor, To_Volts (Converter, Value)))
         & " C");

      Next := Next + Milliseconds (1_000);
      Keel.Time.Bare.Wait_Until (Next);
   end loop;
end ADC_Read;
