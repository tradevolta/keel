--  SPDX-License-Identifier: Apache-2.0
--  Keel.Filter and Keel.Control.PID on the host: clean up noisy
--  readings, then hold a simulated heater at 50.00 degrees C. The
--  same code runs unchanged on a board.
with Ada.Text_IO;       use Ada.Text_IO;
with Keel.Control;      use Keel.Control;
with Keel.Control.PID;  use Keel.Control.PID;
with Keel.Filter;       use Keel.Filter;

procedure Host_Filter_PID is
   Noisy : constant array (1 .. 8) of Reading :=
     [2_000, 2_010, 9_999, 2_005, 1_995, 2_002, -500, 2_001];
   A, B   : Reading := Noisy (1);
   Smooth : Smoother := Start (Noisy (1));

   --  The plant: temperature in centi-degrees C, heater power 0 .. 1000
   Temp   : Wide := 2_000;
   G      : constant Gains := (Kp => 3 * Unity, Ki => Unity / 8, Kd => 0);
   Loop_C : Controller := Start (Measured => Signal (Temp));
   Power  : Wide;
begin
   for X of Noisy loop
      --  Median3 throws away the single wild reading; Smoother follows
      Update (Smooth, Median3 (A, B, X), Shift => 2);
      A := B;
      B := X;
      Put_Line ("raw" & X'Image & "  smooth" & Value (Smooth)'Image);
   end loop;

   for Second in 1 .. 60 loop
      --  Max => 1000: Power stays in -1000 .. 1000; a heater can't
      --  cool, so negative power is clipped to 0 below
      Step (Loop_C, G, Set => 5_000, Now => Signal (Temp), Max => 1_000,
            Output => Power);
      Temp := Temp + Wide'Max (Power, 0) / 10 - (Temp - 2_000) / 50;
      if Second mod 10 = 0 then
         Put_Line ("t=" & Second'Image & " s  power" & Power'Image
                   & "  temp" & Temp'Image & " cC");
      end if;
   end loop;
end Host_Filter_PID;
