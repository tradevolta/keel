--  SPDX-License-Identifier: Apache-2.0
--  Keel.Control: closing a loop. A controller compares what a plant
--  does with what it should do and decides the next command, once a
--  period. The arithmetic is in integers, so that a step costs the
--  same every time and GNATprove can bound every value in it.
package Keel.Control
  with Pure, SPARK_Mode
is
   --  Wide enough for any product the controllers form
   type Wide is range -(2**63 - 1) .. 2**63 - 1;

   --  V held inside -Limit .. Limit
   function Clamp (V : Wide; Limit : Wide) return Wide is
     (if V > Limit then Limit elsif V < -Limit then -Limit else V)
     with Pre => Limit >= 0,
          Post => Clamp'Result in -Limit .. Limit
                  and then (if V in -Limit .. Limit
                            then Clamp'Result = V);

   --  N / D to the nearest whole number, halves away from zero
   function Rounded (N : Wide; D : Wide) return Wide is
     (if N >= 0 then (N + D / 2) / D else -((-N + D / 2) / D))
     with Pre => D in 1 .. 2**30 and then N in -2**60 .. 2**60;
end Keel.Control;
