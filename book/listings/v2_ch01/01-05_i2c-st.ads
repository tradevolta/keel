--  STM32G4, I2C_TIMINGR (RM0440 Rev 9, 39.4.5 and 39.9.5): a tick
--  is PRESC + 1 cycles of I2CCLK; SCL is low for SCLL + 1 ticks
--  and high for SCLH + 1, plus the time the peripheral takes to
--  see each edge, at least 4 cycles in all (39.4.10, notes to
--  Table 360). SDADEL ticks delay the data after SCL falls, and
--  SCLDEL + 1 ticks hold SCL low after the data changes.
subtype Nibble is Natural range 0 .. 15;
subtype Count_8 is Natural range 0 .. 255;
type ST_Timing is record
   PRESC  : Nibble  := 0;
   SCLDEL : Nibble  := 0;
   SDADEL : Nibble  := 0;
   SCLH   : Count_8 := 0;
   SCLL   : Count_8 := 0;
end record;

function Tick (T : ST_Timing) return Positive is (T.PRESC + 1);
function ST_Low (T : ST_Timing) return Positive is
  ((T.SCLL + 1) * Tick (T));
function ST_High (T : ST_Timing) return Positive is
  ((T.SCLH + 1) * Tick (T));

--  T keeps SCL at or below Rate even with the fastest edges, meets
--  the specification's low and high times, and the two delays
--  bridge the slowest fall and rise (RM0440 Rev 9, 39.4.5, with
--  no digital filter and the analog filter's delay taken as 0)
function ST_Valid
  (Clock : Clock_Hz; Rate : Bus_Rate; T : ST_Timing) return Boolean
is (ST_Low (T) >= Cycles (Clock, Spec (Speed_For (Rate)).Low_Min)
    and then ST_High (T)
             >= Cycles (Clock, Spec (Speed_For (Rate)).High_Min)
    and then ST_Low (T) + ST_High (T) + 4 >= Period (Clock, Rate)
    and then (T.SCLDEL + 1) * Tick (T)
             >= Cycles (Clock, Spec (Speed_For (Rate)).Rise_Max
                               + Spec (Speed_For (Rate)).Setup_Min)
    and then T.SDADEL * Tick (T) + 3
             >= Cycles (Clock, Spec (Speed_For (Rate)).Fall_Max));

--  The I2C_TIMINGR fields for Rate from I2CCLK at Clock, with the
--  smallest prescaler that fits. Found is False if none does.
procedure Solve_ST
  (Clock : Clock_Hz; Rate : Bus_Rate; T : out ST_Timing;
   Found : out Boolean)
  with Post => (if Found then ST_Valid (Clock, Rate, T));
