--  Bit timing (Part B, 10). A bit is a whole number of time
--  quanta, each Prescaler cycles of the controller's clock: one
--  for SYNC_SEG, then PROP_SEG and PHASE_SEG1, then the sample
--  point, then PHASE_SEG2. Resynchronizing lengthens PHASE_SEG1
--  or shortens PHASE_SEG2 by up to SJW quanta. A controller with
--  one field for the time before the sample point has Prop 0 and
--  that whole time in Phase1.
type Bit_Timing is record
   Prescaler : Positive range 1 .. 1_024 := 1;
   Prop      : Natural range 0 .. 8     := 0;
   Phase1    : Positive range 1 .. 256  := 1;
   Phase2    : Positive range 1 .. 128  := 1;
   SJW       : Positive range 1 .. 128  := 1;
end record;

function Quanta (T : Bit_Timing) return Positive is
  (1 + T.Prop + T.Phase1 + T.Phase2);

--  The sample point, in thousandths of the bit
subtype Per_Mille is Natural range 0 .. 1_000;
function Sample_Point (T : Bit_Timing) return Per_Mille is
  ((1 + T.Prop + T.Phase1) * 1_000 / Quanta (T));

subtype Clock_Hz is Positive range 1_000_000 .. 500_000_000;
subtype Bit_Rate is Positive range 10_000 .. 1_000_000;

--  T makes exactly Rate from Clock
function Exact (Clock : Clock_Hz; Rate : Bit_Rate; T : Bit_Timing)
  return Boolean
is (Long_Long_Integer (T.Prescaler) * Long_Long_Integer (Quanta (T))
    * Long_Long_Integer (Rate) = Long_Long_Integer (Clock));
