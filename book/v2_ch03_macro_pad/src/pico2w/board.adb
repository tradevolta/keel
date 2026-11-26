--  SPDX-License-Identifier: Apache-2.0
--  The Pico 2 W board with its console on USB: the micro-USB socket
--  carries the macro pad's serial port and keyboard, and the Debug
--  Probe's UART cable can go. Chapter 16's pins stay: the LED on
--  GP15 (pin 20), the button on GP16 (pin 21), the PWM LED on GP14
--  (pin 19), ADC inputs 0 to 2 on GP26 to GP28. clk_sys is 150 MHz
--  from pll_sys; pll_usb makes 48 MHz for clk_usb and clk_adc both.
--  The macro keys are Pad_Buttons'.
with Keel.ADC;              use Keel.ADC;
with Keel.ADC.RP2350;
with Interfaces;            use Interfaces;
with Keel.Clock;            use type Keel.Clock.Frequency;
with Keel.Clock.RP2350;     use Keel.Clock.RP2350;
with Keel.DMA.RP2350;
with Keel.GPIO;             use Keel.GPIO;
with Keel.GPIO.RP2350;      use Keel.GPIO.RP2350;
with Keel.PWM;              use Keel.PWM;
with Keel.PWM.RP2350;
with Keel.Time;             use Keel.Time;
with Keel.Time.Bare;
with Keel.Units;            use Keel.Units;
with Keel.Watchdog.RP2350;
with RP2350_SVD;            use type RP2350_SVD.Byte;
with RP2350_SVD.QMI;        use RP2350_SVD.QMI;
with Pad_USB;

package body Board is
   package ADC renames Keel.ADC.RP2350;
   package Dog renames Keel.Watchdog.RP2350;
   package PWM renames Keel.PWM.RP2350;

   LED    : Output_Pin (15);
   Button : Input_Pin (16);
   Dimmer : PWM.Output (14);

   Started : Keel.Time.Time := 0;

   --  The flash's limit, as in Chapter 10
   Flash_Max : constant Keel.Clock.Frequency := 133_000_000;
   Target    : constant Keel.Clock.Frequency := 150_000_000;

   function Flash_Divisor return Keel.Clock.Frequency is
     (if QMI_Periph.M0_TIMING.CLKDIV = 0 then 256
      else Keel.Clock.Frequency (QMI_Periph.M0_TIMING.CLKDIV));

   --  Before the console runs there is nowhere to say what failed:
   --  stop, and let the debugger show where
   procedure Check (Stat : Status) is
   begin
      if Stat /= Ok then
         loop
            null;
         end loop;
      end if;
   end Check;

   procedure Initialize is
      Stat    : Status;
      PLL     : Keel.Clock.PLL_Config;
      Found   : Boolean;
      Dimming : Setting;
   begin
      Start_Crystal (Stat);
      Check (Stat);
      Keel.Clock.Solve (PLL_SYS, Crystal, Target, False, PLL, Found);
      if Found and then Target / Flash_Divisor <= Flash_Max then
         Run_From_PLL (PLL, Stat);
         Check (Stat);
      end if;
      Keel.Time.Bare.Start (Crystal);
      Started := Keel.Time.Bare.Clock;
      Keel.GPIO.RP2350.Enable;
      Keel.PWM.RP2350.Enable;
      Keel.DMA.RP2350.Enable;

      --  48 MHz from pll_usb: clk_usb for the console and the
      --  keys, clk_adc for the ADC, as in Chapter 11
      Keel.Clock.Solve (PLL_SYS, Crystal, 48_000_000, False, PLL,
                        Found);
      Check (if Found then Ok else Not_Supported);
      Start_USB_Clock (PLL, Stat);
      Check (Stat);
      Start_ADC_Clock (PLL, Stat);
      Check (Stat);

      --  The console: the host sees the device arrive now, and the
      --  terminal can open it once the host has configured it
      Pad_USB.Start (Stat);
      Check (Stat);

      Claim (LED, (Initial => Low, others => <>), Stat);
      Check (Stat);
      Claim (Button, (Bias => Pull_Up), Stat);
      Check (Stat);
      Solve (PWM.Slice_Limits, Hertz (Sys_Frequency), "1 kHz",
             Trailing_Edge, Dimming, Stat);
      Check (Stat);
      PWM.Claim (Dimmer, Dimming, Stat);
      Check (Stat);

      ADC.Enable (Stat);
      Check (Stat);
      for Ch in ADC.Channel range 0 .. 2 loop
         ADC.Claim (Ch, Stat);
         Check (Stat);
      end loop;
      ADC.Claim (ADC.Temperature_Sensor, Stat);
      Check (Stat);
   end Initialize;

   function Name return String is ("Pico 2 W");

   --  The console: the CDC-ACM serial port. A port has no baud
   --  rate of its own; the one shown is the terminal's.

   procedure Write (Text : String) renames Pad_USB.Console.Write;
   procedure Read (C : out Character; Got : out Boolean)
     renames Pad_USB.Console.Read;
   function Space return Natural renames Pad_USB.Console.Space;

   function Console_Name return String is
     ("USB CDC-ACM on the micro-USB socket");
   function Console_Mode return Keel.Bus.UART.Mode is
     (Keel.Bus.UART.Polled);
   function Console_Counts return Keel.Bus.UART.Counts is
     ((Received => Pad_USB.Console.Statistics.Received,
       Sent     => Pad_USB.Console.Statistics.Sent,
       Dropped  => Pad_USB.Console.Statistics.Dropped,
       others   => 0));
   function Console_Baud return Natural is
     (Natural (Unsigned_32'Min (Pad_USB.Console.Coding.Rate,
                                Unsigned_32 (Natural'Last))));
   function Console_Divisor return Natural is (0);

   function Uptime_Ms return Natural is
     (Natural (((Keel.Time.Bare.Clock - Started) / 1_000)
               mod (Time_Span (Natural'Last) + 1)));

   --  USB is polled: between polls, poll it
   procedure Idle is
   begin
      Pad_USB.Poll;
   end Idle;

   --  Pins, PWM, ADC

   procedure Pin
     (Pin_Name : String; Act : Pin_Action; Level : out Boolean;
      Stat : out Status) is
   begin
      Level := False;
      Stat := Ok;
      if Pin_Name = "15" then
         case Act is
            when On     => Set (LED, High);
            when Off    => Set (LED, Low);
            when Toggle =>
               Set (LED, (if Driven (LED) = High then Low else High));
            when Read   => null;
         end case;
         Level := Driven (LED) = High;
      elsif Pin_Name = "16" and then Act = Read then
         Level := Get (Button) = High;
      else
         Stat := Not_Supported;
      end if;
   end Pin;

   function Pin_Names return String is
     ("15 (LED), 16 (button, read only)");

   procedure Set_Duty
     (Pin_Name : String; P : Percent; Stat : out Status)
   is
   begin
      if Pin_Name /= "14" then
         Stat := Not_Supported;
         return;
      end if;
      PWM.Set_Level
        (Dimmer, (Top (PWM.Setting_Of (Dimmer)) + 1) * P / 100);
      Stat := Ok;
   end Set_Duty;

   function PWM_Names return String is ("14");

   procedure Read_ADC
     (Input : Natural; Code, Millivolts : out Natural;
      Stat : out Status)
   is
      Value : Keel.ADC.Code := 0;
   begin
      Code := 0;
      Millivolts := 0;
      if Input > 2 then
         Stat := Not_Supported;
         return;
      end if;
      ADC.Read (ADC.Channel (Input), Value, Stat);
      if Stat = Ok then
         Code := Value;
         Millivolts := Natural
           (Long_Float (To_Volts (ADC.Converter, Value)) * 1000.0);
      end if;
   end Read_ADC;

   function ADC_Inputs return String is ("0 to 2 (GP26 to GP28)");

   procedure Read_Temperature (Centi : out Integer; Stat : out Status)
   is
      Value : Keel.ADC.Code := 0;
   begin
      Centi := 0;
      ADC.Read (ADC.Temperature_Sensor, Value, Stat);
      if Stat = Ok then
         Centi := Integer
           (Temperature (ADC.Sensor, To_Volts (ADC.Converter, Value))
            * 100);
      end if;
   end Read_Temperature;

   --  Clocks and resets

   function Sys_Hz return Natural is (Natural (Sys_Frequency));
   function Peri_Hz return Natural is (Natural (Peri_Frequency));
   function Measured_kHz return Natural is (Measure_Sys_kHz);

   function Cause return Keel.Watchdog.Reset_Cause is (Dog.Last_Cause);
   function Reset_Flags return Natural is (Dog.Chip_Reset_Flags);

   --  50 ms to send what the console holds, then the watchdog
   procedure Reboot is
      Until_Time : constant Keel.Time.Time :=
        Keel.Time.Bare.Clock + Milliseconds (50);
   begin
      while Keel.Time.Bare.Clock < Until_Time loop
         Pad_USB.Poll;
      end loop;
      Dog.Force;
      loop
         null;
      end loop;
   end Reboot;
end Board;
