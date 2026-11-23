function Solve_DW
  (Clock : Clock_Hz; Rate : Bus_Rate) return DW_Timing
is
   M     : constant Speed := Speed_For (Rate);
   P     : constant Positive := Period (Clock, Rate);
   Spike : constant Positive :=
     Integer'Max (1, Cycles (Clock, Spec (M).Spike_Max));
   Low   : Positive;
   High  : Natural;
   Hold  : Positive;
begin
   pragma Assert (P <= 50_000);
   pragma Assert (Spike <= 25);
   --  Low: three fifths of the period, at least the minimum low
   --  time, and above SPKLEN + 8 cycles
   Low := Integer'Max (Ceiling (3 * P, 5),
            Integer'Max (Cycles (Clock, Spec (M).Low_Min),
                         Spike + 9));
   --  HCNT: the rest of the period, at least the minimum high
   --  time, and above SPKLEN + 5
   High := Integer'Max (P - Low - Spike - 7,
             Integer'Max (Cycles (Clock, Spec (M).High_Min) - 1,
                          Spike + 6));
   Hold := Cycles (Clock, Spec (M).Fall_Max);
   pragma Assert (Low <= 50_000);
   pragma Assert (High <= 50_000);
   return (Mode   => M,
           LCNT   => Low - 1,
           HCNT   => High,
           SPKLEN => Spike,
           Hold   => Hold);
end Solve_DW;
