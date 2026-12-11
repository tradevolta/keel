--  Milliseconds from Since to Now, both on a clock that wraps at
--  2**31: the difference modulo the wrap
function Elapsed (Now, Since : Natural) return Natural is
  (Natural ((Long_Long_Integer (Now) - Long_Long_Integer (Since))
            mod 2**31));
