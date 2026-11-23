--  The three speeds and their fastest SCL (UM10204, Table 10)
type Speed is (Standard, Fast, Fast_Plus);
subtype Bus_Rate is Positive range 10_000 .. 1_000_000;
function Speed_For (Rate : Bus_Rate) return Speed is
  (if Rate <= 100_000 then Standard
   elsif Rate <= 400_000 then Fast
   else Fast_Plus);

--  The specification's limits that the clock settings depend on,
--  in nanoseconds: the shortest SCL low and high, the longest
--  rise and fall, the shortest data set-up, and the longest spike
--  a Fast-mode input must ignore (UM10204, Table 10; RM0440 Rev 9,
--  Tables 356 and 358)
type Limits is record
   Low_Min    : Positive;
   High_Min   : Positive;
   Rise_Max   : Positive;
   Fall_Max   : Positive;
   Setup_Min  : Positive;
   Spike_Max  : Positive;
end record;

Spec : constant array (Speed) of Limits :=
  [Standard  => (4_700, 4_000, 1_000, 300, 250, 50),
   Fast      => (1_300,   600,   300, 300, 100, 50),
   Fast_Plus => (  500,   260,   120, 120,  50, 50)];
