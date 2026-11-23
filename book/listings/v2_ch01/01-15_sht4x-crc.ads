--  CRC-8 as Sensirion defines it (4.4, Table 7): polynomial 0x31,
--  initial value 0xFF, no reflection, no final XOR. The definition,
--  one bit at a time:
function Step (CRC : Byte) return Byte is
  (if CRC >= 16#80# then (CRC * 2) xor 16#31# else CRC * 2);
function Bits (CRC : Byte; N : Natural) return Byte is
  (if N = 0 then CRC else Bits (Step (CRC), N - 1))
  with Pre => N <= 8, Subprogram_Variant => (Decreases => N);
function Spec_CRC (Hi, Lo : Byte) return Byte is
  (Bits (Bits (16#FF# xor Hi, 8) xor Lo, 8));

--  The same CRC as the driver computes it, eight steps in a loop
function Eight_Steps (C : Byte) return Byte
  with Post => Eight_Steps'Result = Bits (C, 8);
function CRC8 (Hi, Lo : Byte) return Byte is
  (Eight_Steps (Eight_Steps (16#FF# xor Hi) xor Lo))
  with Post => CRC8'Result = Spec_CRC (Hi, Lo);
