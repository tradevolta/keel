--  SPDX-License-Identifier: Apache-2.0
--  The console for CLI_Shell: UART0 as a text console, the shell and
--  the logger on it, and the commands. Shell handlers are reached
--  through an access type, so they must be library-level procedures,
--  as here, not nested in the main program.
with Keel.Bus.UART.RP2350;
with Keel.CLI.Shell;
with Keel.CLI.Words;
with Keel.GPIO.RP2350;
with Keel.Log.Logger;
with Keel.Log.UART_Sink;

package Console_IO is
   package Serial is new Keel.Bus.UART.RP2350.Console (Keel.Bus.UART.RP2350.UART0);
   package Shell is new Keel.CLI.Shell (Serial.Fits, Prompt => "keel> ");
   package Sink is new Keel.Log.UART_Sink (Serial.Fits);

   function Uptime_Ms return Natural;
   package Log is new Keel.Log.Logger (Sink.Write, Uptime_Ms);

   LED : Keel.GPIO.RP2350.Output_Pin (15);

   procedure LED_Command (Args : Keel.CLI.Words.Arguments);
   procedure Add_Command (Args : Keel.CLI.Words.Arguments);
end Console_IO;
