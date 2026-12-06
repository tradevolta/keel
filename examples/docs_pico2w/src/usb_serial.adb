--  SPDX-License-Identifier: Apache-2.0
--  Echo over a USB serial port on the micro-USB socket. Open it with
--  any terminal (screen /dev/ttyACM0, PuTTY, the Arduino monitor);
--  what you type comes back with a line count.
with Keel;              use type Keel.Status;
with Keel.Clock;        use type Keel.Clock.Frequency;
with Keel.Clock.RP2350; use Keel.Clock.RP2350;
with Keel.Time.Bare;
with Keel.Trace;
with RP2350_SVD;        use type RP2350_SVD.Byte;
with RP2350_SVD.QMI;    use RP2350_SVD.QMI;
with Serial_USB;        use Serial_USB;

procedure USB_Serial is
   Flash_Max : constant Keel.Clock.Frequency := 133_000_000;
   Target    : constant Keel.Clock.Frequency := 150_000_000;
   function Flash_Divisor return Keel.Clock.Frequency is
     (if QMI_Periph.M0_TIMING.CLKDIV = 0 then 256
      else Keel.Clock.Frequency (QMI_Periph.M0_TIMING.CLKDIV));

   Stat     : Keel.Status;
   PLL      : Keel.Clock.PLL_Config;
   Found    : Boolean;
   C        : Character;
   Got      : Boolean;
   Lines    : Natural := 0;
   Was_Open : Boolean := False;
begin
   Keel.Trace.Initialize;
   Start_Crystal (Stat);
   --  USB needs clk_usb at 48 MHz, and clk_sys faster than that
   Keel.Clock.Solve (PLL_SYS, Crystal, Target, False, PLL, Found);
   if Found and then Target / Flash_Divisor <= Flash_Max then
      Run_From_PLL (PLL, Stat);
   end if;
   Keel.Time.Bare.Start (Crystal);
   Keel.Clock.Solve (PLL_SYS, Crystal, 48_000_000, False, PLL, Found);
   Start_USB_Clock (PLL, Stat);
   Keel.Trace.Put_Line ("clk_usb: " & Stat'Image);

   Start (Stat);
   Keel.Trace.Put_Line ("USB: " & Stat'Image);

   loop
      Poll;
      if Console.Is_Open and then not Was_Open then
         Console.Write ("Hello from Keel over USB" & ASCII.CR & ASCII.LF);
      end if;
      Was_Open := Console.Is_Open;

      Console.Read (C, Got);
      if Got then
         Console.Write ([C]);
         if C = ASCII.CR then
            Lines := Lines + 1;
            Console.Write (ASCII.LF & "line" & Lines'Image & ASCII.CR
                           & ASCII.LF);
         end if;
      end if;
   end loop;
end USB_Serial;
