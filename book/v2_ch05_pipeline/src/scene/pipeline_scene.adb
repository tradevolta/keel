--  SPDX-License-Identifier: Apache-2.0
package body Pipeline_Scene is
   procedure Push (R : in out Readings; Centi_C : Integer) is
   begin
      for I in 1 .. History_Length - 1 loop
         R.Past (I) := R.Past (I + 1);
      end loop;
      R.Past (History_Length) := Scaled (Centi_C);
   end Push;

   function Fixed (N : Integer; Shown : Natural; Implied : Natural)
     return String
   is
      type Wide is range -2**63 .. 2**63 - 1;
      Cut  : constant Wide := 10 ** (Implied - Shown);
      Unit : constant Wide := 10 ** Shown;
      M    : constant Wide := (abs Wide (N) + Cut / 2) / Cut;
      Sign : constant String := (if N < 0 and then M > 0 then "-" else "");
      Frac : String (1 .. Shown);
      F    : Wide := M mod Unit;
      Whole : constant String := Wide'Image (M / Unit);
   begin
      for I in reverse Frac'Range loop
         Frac (I) := Character'Val (Character'Pos ('0') + F mod 10);
         F := F / 10;
      end loop;
      return Sign & Whole (Whole'First + 1 .. Whole'Last)
        & (if Shown = 0 then "" else "." & Frac);
   end Fixed;
end Pipeline_Scene;
