--  SPDX-License-Identifier: Apache-2.0
--  Echo what arrives on UART0 (TX GP0, RX GP1; the Debug Probe's
--  UART pins) at 115 200 baud, 8N1, by interrupt. Each line typed
--  comes back in capitals.
with Keel;                 use type Keel.Status;
with Keel.Bus.UART;        use Keel.Bus.UART;
with Keel.Bus.UART.RP2350; use Keel.Bus.UART.RP2350;
with Keel.Clock.RP2350;
with Keel.GPIO.RP2350;
with Keel.Time.Bare;
with Keel.Trace;

procedure UART_Echo is
   Stat : Keel.Status;
   C    : Character;
   Got  : Boolean;
begin
   Keel.Trace.Initialize;
   Keel.Clock.RP2350.Start_Crystal (Stat);
   Keel.Time.Bare.Start (Keel.Clock.RP2350.Crystal);
   Keel.GPIO.RP2350.Enable;

   Open (UART0, TX => 0, RX => 1, Baud => 115_200, Stat => Stat,
         F => Eight_N_One, How => Interrupt);
   Keel.Trace.Put_Line ("UART0: " & Stat'Image & ", divisor"
                        & Divisor_Of (UART0)'Image);
   Write (UART0, "Type something:" & ASCII.CR & ASCII.LF);

   loop
      Read (UART0, C, Got);   --  never waits
      if Got then
         if C in 'a' .. 'z' then
            C := Character'Val (Character'Pos (C) - 32);
         end if;
         Write (UART0, [C]);
         if C = ASCII.CR then
            Write (UART0, [ASCII.LF]);
         end if;
      end if;
   end loop;
end UART_Echo;
