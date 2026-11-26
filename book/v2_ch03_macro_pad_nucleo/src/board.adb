--  SPDX-License-Identifier: Apache-2.0
--  The NUCLEO-G474RE board for the macro pad: Chapter 16's, with
--  the console moved from LPUART1 to the G474's own USB, on PA11
--  and PA12 through a breakout cable to CN10 (pins 14 and 12). The
--  ST-LINK cable still powers and flashes the board. SYSCLK stays
--  150 MHz; USB takes its 48 MHz from HSI48. B1 on PC13 is the
--  input, D5 (PB4) the PWM output; the macro keys are Pad_Buttons'.
with Interfaces;             use Interfaces;
with Keel.Clock;             use type Keel.Clock.Frequency;
with Keel.Clock.STM32G4;     use Keel.Clock.STM32G4;
with Keel.GPIO;              use Keel.GPIO;
with Keel.GPIO.STM32G4;      use Keel.GPIO.STM32G4;
with Keel.PWM;               use Keel.PWM;
with Keel.PWM.STM32G4;
with Keel.Time;              use Keel.Time;
with Keel.Time.Bare;
with Keel.Units;             use Keel.Units;
with Keel.Watchdog.STM32G4;
with Pad_USB;

package body Board is
   package Dog renames Keel.Watchdog.STM32G4;
   package PWM renames Keel.PWM.STM32G4;

   Button : Input_Pin (Port => C, Pin => 13);
   Dimmer : PWM.Output (PWM.TIM3, 1, B, 4);

   --  TIM3 on PB4 is AF2, as in Chapter 10
   Timer_AF : constant Alternate_Function := 2;

   Started : Keel.Time.Time := 0;

   Target : constant Keel.Clock.Frequency := 150_000_000;

   procedure Check (Stat : Status) is
   begin
      if Stat /= Ok then
         loop
            null;
         end loop;
      end if;
   end Check;

   procedure Initialize is
      Stat     : Status;
      Dimming  : Setting;
      Clocking : Keel.Clock.PLL_Config;
      Found    : Boolean;
   begin
      Keel.Clock.Solve (PLL, HSI16, Target, False, Clocking, Found);
      Check (if Found then Ok else Not_Supported);
      Run_From_PLL (Clocking, Stat);
      Check (Stat);
      Keel.Time.Bare.Start (Sys_Frequency);
      Started := Keel.Time.Bare.Clock;

      --  The console: the host sees the device arrive now
      Pad_USB.Start (Stat);
      Check (Stat);

      Claim (Button, (Bias => Floating), Stat);
      Check (Stat);
      Solve (PWM.Timer_Limits, Hertz (Sys_Frequency), "1 kHz",
             Trailing_Edge, Dimming, Stat);
      Check (Stat);
      PWM.Claim (Dimmer, Dimming, Timer_AF, Stat);
      Check (Stat);
   end Initialize;

   function Name return String is ("NUCLEO-G474RE");

   --  The console: the CDC-ACM serial port. A port has no baud
   --  rate of its own; the one shown is the terminal's.

   procedure Write (Text : String) renames Pad_USB.Console.Write;
   procedure Read (C : out Character; Got : out Boolean)
     renames Pad_USB.Console.Read;
   function Space return Natural renames Pad_USB.Console.Space;

   function Console_Name return String is
     ("USB CDC-ACM on PA11/PA12 (CN10)");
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
      if Pin_Name = "pc13" and then Act = Read then
         Level := Get (Button) = High;
      else
         Stat := Not_Supported;
      end if;
   end Pin;

   function Pin_Names return String is ("pc13 (B1, read only)");

   procedure Set_Duty
     (Pin_Name : String; P : Percent; Stat : out Status)
   is
   begin
      if Pin_Name /= "pb4" then
         Stat := Not_Supported;
         return;
      end if;
      PWM.Set_Level
        (Dimmer, (Top (PWM.Setting_Of (Dimmer)) + 1) * P / 100);
      Stat := Ok;
   end Set_Duty;

   function PWM_Names return String is ("pb4");

   procedure Read_ADC
     (Input : Natural; Code, Millivolts : out Natural;
      Stat : out Status)
   is
      pragma Unreferenced (Input);
   begin
      Code := 0;
      Millivolts := 0;
      Stat := Not_Supported;
   end Read_ADC;

   function ADC_Inputs return String is ("none: no STM32G4 ADC driver");

   procedure Read_Temperature (Centi : out Integer; Stat : out Status)
   is
   begin
      Centi := 0;
      Stat := Not_Supported;
   end Read_Temperature;

   --  Clocks and resets

   function Sys_Hz return Natural is (Natural (Sys_Frequency));
   function Peri_Hz return Natural is (Natural (Sys_Frequency));
   function Measured_kHz return Natural is (0);

   function Cause return Keel.Watchdog.Reset_Cause is (Dog.Last_Cause);
   function Reset_Flags return Natural is (Dog.Reset_Flags);

   --  No reset request in Keel here: the IWDG at its shortest
   procedure Reboot is
      Stat       : Status;
      Until_Time : constant Keel.Time.Time :=
        Keel.Time.Bare.Clock + Milliseconds (50);
   begin
      --  50 ms to send what the console holds
      while Keel.Time.Bare.Clock < Until_Time loop
         Pad_USB.Poll;
      end loop;
      Dog.Start (1, Stat);
      loop
         null;
      end loop;
   end Reboot;
end Board;
