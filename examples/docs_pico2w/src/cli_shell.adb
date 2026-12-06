--  SPDX-License-Identifier: Apache-2.0
--  A command shell on UART0 (TX GP0, RX GP1; the Debug Probe's UART)
--  at 115 200 baud, with log lines on the same console. Try "help",
--  "led on", "led off" and "add 2 40". Console_IO holds the shell.
with Console_IO;           use Console_IO;
with Keel;                 use type Keel.Status;
with Keel.Bus.UART.RP2350; use Keel.Bus.UART.RP2350;
with Keel.Clock.RP2350;
with Keel.GPIO.RP2350;
with Keel.Log;
with Keel.Time.Bare;
with Keel.Trace;

procedure CLI_Shell is
   Stat : Keel.Status;
begin
   Keel.Trace.Initialize;
   Keel.Clock.RP2350.Start_Crystal (Stat);
   Keel.Time.Bare.Start (Keel.Clock.RP2350.Crystal);
   Keel.GPIO.RP2350.Enable;
   Keel.GPIO.RP2350.Claim (LED, (others => <>), Stat);
   Open (UART0, TX => 0, RX => 1, Baud => 115_200, Stat => Stat);

   Shell.Register ("led", "led on|off", LED_Command'Access, Stat);
   Shell.Register ("add", "add <a> <b>", Add_Command'Access, Stat);
   Log.Set_Threshold (Keel.Log.Info);
   Log.Info ("shell starting");
   Shell.Start ("Keel " & Keel.Version & " shell");
   loop
      Shell.Poll;   --  never waits: do other work in this loop too
   end loop;
end CLI_Shell;
