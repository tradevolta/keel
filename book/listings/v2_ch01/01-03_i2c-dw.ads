--  RP2350, DW_apb_i2c (datasheet 12.2.14): SCL is low for LCNT + 1
--  cycles of clk_sys and high for HCNT + SPKLEN + 7. LCNT must be
--  above SPKLEN + 7 and HCNT above SPKLEN + 5 (12.2.14.1). SPKLEN
--  is the longest spike filtered out, 1 or more (Table 1146), and
--  Hold, IC_SDA_TX_HOLD, at most the low time less 2 (Table 1137).
subtype Count_16 is Natural range 0 .. 65_535;
type DW_Timing is record
   Mode   : Speed               := Standard;
   LCNT   : Count_16            := 16;
   HCNT   : Count_16            := 16;
   SPKLEN : Positive range 1 .. 255 := 1;
   Hold   : Count_16            := 1;
end record;

function DW_Low (T : DW_Timing) return Positive is (T.LCNT + 1);
function DW_High (T : DW_Timing) return Positive is
  (T.HCNT + T.SPKLEN + 7);

--  T meets the hardware's rules and the specification's limits
--  for Rate, from clk_sys at Clock, and keeps SCL at or below Rate
function DW_Valid
  (Clock : Clock_Hz; Rate : Bus_Rate; T : DW_Timing) return Boolean
is (T.Mode = Speed_For (Rate)
    and then T.LCNT > T.SPKLEN + 7
    and then T.HCNT > T.SPKLEN + 5
    and then T.SPKLEN >= Cycles (Clock, Spec (T.Mode).Spike_Max)
    and then DW_Low (T) >= Cycles (Clock, Spec (T.Mode).Low_Min)
    and then T.HCNT + 1 >= Cycles (Clock, Spec (T.Mode).High_Min)
    and then DW_Low (T) + DW_High (T) >= Period (Clock, Rate)
    and then T.Hold >= Cycles (Clock, Spec (T.Mode).Fall_Max)
    and then T.Hold <= DW_Low (T) - 2);

--  The DW_apb_i2c settings for Rate: low for three fifths of the
--  period, or the specification's minimum if that is longer, high
--  for the rest
function Solve_DW
  (Clock : Clock_Hz; Rate : Bus_Rate) return DW_Timing
  with Post => DW_Valid (Clock, Rate, Solve_DW'Result);
