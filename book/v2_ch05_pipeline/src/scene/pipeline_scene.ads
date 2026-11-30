--  SPDX-License-Identifier: Apache-2.0
--  What the screen shows: the filtered readings and how busy each
--  core is. The painter draws them; nothing here knows how.
package Pipeline_Scene is
   subtype Per_Mille is Natural range 0 .. 1_000;

   History_Length : constant := 48;
   type History is array (1 .. History_Length) of Per_Mille;

   type Readings is record
      Centi_C  : Integer := 0;
      Centi_RH : Natural := 0;
      Pascals  : Natural := 0;
      Seq      : Natural := 0;
      --  Each task's share of its core, in thousandths
      Sampler  : Per_Mille := 0;
      Filter   : Per_Mille := 0;
      Past     : History := [others => 0];
   end record;

   --  A temperature as a place on the history's scale: 15 C is 0
   --  and 30 C is 1 000
   function Scaled (Centi_C : Integer) return Per_Mille is
     (if Centi_C <= 1_500 then 0
      elsif Centi_C >= 3_000 then 1_000
      else (Centi_C - 1_500) * 2 / 3);

   --  The oldest drops off the front
   procedure Push (R : in out Readings; Centi_C : Integer);

   function Fixed (N : Integer; Shown : Natural; Implied : Natural)
     return String
     with Pre => Shown <= Implied and then Implied <= 4;
end Pipeline_Scene;
