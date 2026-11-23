--  SPDX-License-Identifier: Apache-2.0
package body Text is
   function Lower (S : String) return String is
      R : String := S;
   begin
      for C of R loop
         if C in 'A' .. 'Z' then
            C := Character'Val (Character'Pos (C) + 32);
         elsif C = '_' then
            C := '-';
         end if;
      end loop;
      return R;
   end Lower;

   function Fixed
     (N : Integer; Shown : Natural; Implied : Natural := Natural'Last)
      return String
   is
      type Wide is range -2**63 .. 2**63 - 1;
      In_N : constant Natural :=
        (if Implied = Natural'Last then Shown else Implied);
      Cut  : constant Wide := 10 ** (In_N - Shown);
      Unit : constant Wide := 10 ** Shown;
      M    : constant Wide := (abs Wide (N) + Cut / 2) / Cut;
      Sign : constant String := (if N < 0 and then M > 0 then "-"
                                 else "");
      Frac : String (1 .. Shown);
      F    : Wide := M mod Unit;
   begin
      for I in reverse Frac'Range loop
         Frac (I) := Character'Val (Character'Pos ('0') + F mod 10);
         F := F / 10;
      end loop;
      return Sign & Image (Integer (M / Unit))
        & (if Shown = 0 then "" else "." & Frac);
   end Fixed;
end Text;
