--  SPDX-License-Identifier: Apache-2.0
--  What every answer prints: a line of what was worked out, and a
--  check that fails the run if Keel disagrees with the appendix
package Report is
   procedure Say (Line : String);
   procedure Check (Cond : Boolean; What : String);
   function Failures return Natural;
   --  N without Ada's leading space
   function Img (N : Long_Long_Integer) return String;
   function Img (N : Integer) return String is
     (Img (Long_Long_Integer (N)));
   function Hex (N : Long_Long_Integer; Digits_Wanted : Positive := 2)
     return String;
end Report;
