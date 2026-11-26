--  MCP2515 (DS20001801K, 5.3 to 5.5): TQ is 2 x (BRP + 1) cycles
--  of the oscillator, BRP 0 to 63; PropSeg and PS1 1 to 8 quanta,
--  PS2 2 to 8, SJW 1 to 4
MCP2515_Limits : constant Timing_Limits :=
  (Prescaler_Min => 2, Prescaler_Max => 128, Prescaler_Step => 2,
   Split => True, Segment_Max => 8, Before_Max => 16,
   Phase2_Min => 2, Phase2_Max => 8, SJW_Max => 4,
   Quanta_Min => 5, Quanta_Max => 25);

--  FDCAN nominal timing (RM0440 Rev 9, 44.4.7): NBRP 0 to 511,
--  NTSEG1 0 to 255, NTSEG2 0 to 127, NSJW 0 to 127, each one
--  less than it gives; and a bit of 4 to 81 quanta
FDCAN_Limits : constant Timing_Limits :=
  (Prescaler_Min => 1, Prescaler_Max => 512, Prescaler_Step => 1,
   Split => False, Segment_Max => 1, Before_Max => 256,
   Phase2_Min => 1, Phase2_Max => 128, SJW_Max => 128,
   Quanta_Min => 4, Quanta_Max => 81);

--  CiA's recommendation for the sample point: as close as
--  possible to 87.5 percent
Recommended_Sample_Point : constant Per_Mille := 875;

--  The timing for exactly Rate from Clock: of the prescalers that
--  give a whole number of quanta L allows, the one whose sample
--  point comes closest to Target, the smallest on a tie; SJW as
--  long as the rules let it be. Found is False if no prescaler
--  gives an exact rate.
procedure Solve
  (L      : Timing_Limits;
   Clock  : Clock_Hz;
   Rate   : Bit_Rate;
   Target : Per_Mille;
   T      : out Bit_Timing;
   Found  : out Boolean)
  with Post => (if Found then Valid (L, T)
                              and then Exact (Clock, Rate, T));
