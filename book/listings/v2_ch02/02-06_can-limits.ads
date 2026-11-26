--  What a controller's bit-timing registers can hold. Step 2:
--  even prescalers only. Split: PROP_SEG and PHASE_SEG1 are
--  fields of their own, each 1 to Segment_Max. Before_Max: the
--  most quanta between SYNC_SEG and the sample point.
type Timing_Limits is record
   Prescaler_Min  : Positive range 1 .. 1_024;
   Prescaler_Max  : Positive range 1 .. 1_024;
   Prescaler_Step : Positive range 1 .. 2;
   Split          : Boolean;
   Segment_Max    : Positive range 1 .. 8;
   Before_Max     : Positive range 2 .. 256;
   Phase2_Min     : Positive range 1 .. 128;
   Phase2_Max     : Positive range 1 .. 128;
   SJW_Max        : Positive range 1 .. 128;
   Quanta_Min     : Positive range 4 .. 400;
   Quanta_Max     : Positive range 4 .. 400;
end record;

--  T fits L, and keeps the rules every controller shares: the
--  time before the sample point at least PHASE_SEG2, and SJW no
--  longer than either phase segment (Part B, 10; MCP2515 data
--  sheet, 5.5)
function Valid (L : Timing_Limits; T : Bit_Timing) return Boolean is
  (T.Prescaler in L.Prescaler_Min .. L.Prescaler_Max
   and then T.Prescaler mod L.Prescaler_Step = 0
   and then (if L.Split
             then T.Prop in 1 .. L.Segment_Max
                  and then T.Phase1 <= L.Segment_Max
             else T.Prop = 0)
   and then T.Prop + T.Phase1 <= L.Before_Max
   and then T.Phase2 in L.Phase2_Min .. L.Phase2_Max
   and then T.Prop + T.Phase1 >= T.Phase2
   and then T.SJW <= L.SJW_Max
   and then T.SJW <= T.Phase1
   and then T.SJW <= T.Phase2
   and then Quanta (T) in L.Quanta_Min .. L.Quanta_Max);
