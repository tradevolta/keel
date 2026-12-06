--  SPDX-License-Identifier: Apache-2.0
--  Run clk_sys at 150 MHz from pll_sys, check it with the frequency
--  counter, and put clk_sys / 1000 on GP21 for a meter or a scope.
with Keel;              use type Keel.Status;
with Keel.Clock;        use type Keel.Clock.Frequency;
with Keel.Clock.RP2350; use Keel.Clock.RP2350;
with Keel.GPIO.RP2350;
with Keel.Trace;
with RP2350_SVD;        use type RP2350_SVD.Byte;
with RP2350_SVD.QMI;    use RP2350_SVD.QMI;

procedure Clock_PLL is
   Target : constant Keel.Clock.Frequency := 150_000_000;

   --  The flash is rated to 133 MHz; its clock is clk_sys / CLKDIV
   Flash_Max : constant Keel.Clock.Frequency := 133_000_000;
   function Flash_Divisor return Keel.Clock.Frequency is
     (if QMI_Periph.M0_TIMING.CLKDIV = 0 then 256
      else Keel.Clock.Frequency (QMI_Periph.M0_TIMING.CLKDIV));

   Stat  : Keel.Status;
   PLL   : Keel.Clock.PLL_Config;
   Found : Boolean;
begin
   Keel.Trace.Initialize;
   Start_Crystal (Stat);
   Keel.Trace.Put_Line ("crystal: " & Stat'Image);

   --  Solve finds dividers inside the datasheet's limits, or none
   Keel.Clock.Solve (PLL_SYS, Crystal, Target, False, PLL, Found);
   if Found and then Target / Flash_Divisor <= Flash_Max then
      Keel.Trace.Put_Line
        ("pll_sys: VCO" & Keel.Clock.VCO (PLL)'Image
         & " Hz, post dividers" & Keel.Clock.Post_1 (PLL)'Image
         & Keel.Clock.Post_2 (PLL)'Image);
      Run_From_PLL (PLL, Stat);
      Keel.Trace.Put_Line ("Run_From_PLL: " & Stat'Image);
   end if;

   Keel.Trace.Put_Line ("clk_sys set to" & Sys_Frequency'Image & " Hz");
   Keel.Trace.Put_Line ("measured" & Measure_Sys_kHz'Image & " kHz");

   Keel.GPIO.RP2350.Enable;
   Start_Clock_Out (1_000, Stat);
   Keel.Trace.Put_Line ("GP21 = clk_sys / 1000: " & Stat'Image);
   loop
      null;
   end loop;
end Clock_PLL;
