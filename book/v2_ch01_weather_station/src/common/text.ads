--  SPDX-License-Identifier: Apache-2.0
--  Numbers as the station prints them
with Commands;

package Text is
   function Image (N : Integer) return String renames Commands.Image;
   function Hex (N : Natural) return String renames Commands.Hex;

   function Lower (S : String) return String;

   --  N holds Implied decimal places; show Shown of them, rounded
   --  half away from zero: Fixed (2_134, 2) is "21.34" and
   --  Fixed (4_567, 1, 2) is "45.7"
   function Fixed
     (N : Integer; Shown : Natural; Implied : Natural := Natural'Last)
      return String
     with Pre => Shown <= 4
                 and then (Implied = Natural'Last
                           or else Implied in Shown .. 4);
end Text;
