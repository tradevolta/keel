--  CNF1 to CNF3 for T (Registers 5-1 to 5-3): CNF1 is SJW - 1 in
--  bits 7 and 6, BRP below; CNF2 has BTLMODE set, so PS2 comes
--  from CNF3, one sample, PHSEG1 - 1 in bits 5 to 3, PRSEG - 1
--  below; CNF3 holds PHSEG2 - 1
type Config_Bytes is record
   CNF1, CNF2, CNF3 : Byte := 0;
end record;

function Config_Of (T : Bit_Timing) return Config_Bytes is
  ((CNF1 => Byte ((T.SJW - 1) * 64 + (T.Prescaler / 2 - 1)),
    CNF2 => Byte (16#80# + (T.Phase1 - 1) * 8 + (T.Prop - 1)),
    CNF3 => Byte (T.Phase2 - 1)))
  with Pre => Valid (MCP2515_Limits, T);
