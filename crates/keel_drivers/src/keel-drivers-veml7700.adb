--  SPDX-License-Identifier: Apache-2.0
package body Keel.Drivers.VEML7700
  with SPARK_Mode
is
   procedure Next
     (S : in out Setting; Counts : Count; D : out Decision) is
   begin
      D := Measure_Again;
      if Counts <= 100 then
         --  Too dark to count well: more gain, then more time
         if S.G < 4 then
            S.G := S.G + 1;
         elsif S.IT < 3 then
            S.IT := S.IT + 1;
         else
            D := Use_It;
         end if;
      elsif Counts > 10_000 and then S.IT > -2 then
         --  Bright: a shorter time. At 25 ms there is none shorter,
         --  so that count is used.
         S.IT := S.IT - 1;
      else
         D := Use_It;
      end if;
   end Next;

   subtype S64 is Long_Long_Integer;

   --  A product of bounded factors is bounded (as in BME280)
   procedure Lemma_Mul (A, B, MA, MB : S64)
     with Ghost, Global => null,
          Pre  => MA in 0 .. 2**62 and then MB in 1 .. 2**62
                  and then MA <= S64'Last / MB
                  and then A in -MA .. MA and then B in -MB .. MB,
          Post => A * B in -(MA * MB) .. MA * MB;

   procedure Lemma_Mul (A, B, MA, MB : S64) is
   begin
      pragma Assert (abs A * abs B <= MA * abs B);
      pragma Assert (MA * abs B <= MA * MB);
      pragma Assert (abs (A * B) = abs A * abs B);
   end Lemma_Mul;

   function Corrected (L : Linear_Milli_Lux) return Long_Long_Integer
   is
      --  With x = L / 1000 lux, each term times 1000:
      --  1.0023 x       ->  L + L * 23 / 10**4
      --  8.1488E-05 x**2 -> (L**2 / 10**6) * 81_488 / 10**6
      --  9.3924E-09 x**3 -> ((L**2 / 10**6) * L / 10**6) * 93_924
      --                     / 10**7
      --  6.0135E-13 x**4 -> ((L**2 / 10**9)**2 / 10**3) * 60_135
      --                     / 10**5
      A  : S64;
      B  : S64;
      C  : S64;
      T1 : S64;
      T2 : S64;
      T3 : S64;
      T4 : S64;
   begin
      Lemma_Mul (L, L, 2 * 10**8, 2 * 10**8);
      A := L * L / 10**6;
      pragma Assert (A in 0 .. 4 * 10**10);
      T1 := L + L * 23 / 10**4;
      Lemma_Mul (A, 81_488, 4 * 10**10, 81_488);
      T2 := A * 81_488 / 10**6;
      Lemma_Mul (A, L, 4 * 10**10, 2 * 10**8);
      B := A * L / 10**6;
      pragma Assert (B in 0 .. 8 * 10**12);
      Lemma_Mul (B, 93_924, 8 * 10**12, 93_924);
      T3 := B * 93_924 / 10**7;
      C := L * L / 10**9;
      pragma Assert (C in 0 .. 4 * 10**7);
      Lemma_Mul (C, C, 4 * 10**7, 4 * 10**7);
      pragma Assert (C * C / 10**3 in 0 .. 16 * 10**11);
      Lemma_Mul (C * C / 10**3, 60_135, 16 * 10**11, 60_135);
      T4 := (C * C / 10**3) * 60_135 / 10**5;
      pragma Assert (T1 in 0 .. 3 * 10**8);
      pragma Assert (T2 in 0 .. 4 * 10**9);
      pragma Assert (T3 in 0 .. 8 * 10**10);
      pragma Assert (T4 in 0 .. 10**12);
      return T4 - T3 + T2 + T1;
   end Corrected;

   procedure To_Lux
     (S : Setting; Counts : Count; Lux : out Milli_Lux;
      Valid : out Boolean)
   is
      Res : constant Positive := Resolution (S);
      L   : Long_Long_Integer;
      C   : Long_Long_Integer;
   begin
      Lux := 0;
      Valid := False;
      --  Counts times the resolution, in milli-lux
      L := Long_Long_Integer (Counts) * Long_Long_Integer (Res) / 10;
      pragma Assert (L in 0 .. 140_926_464);
      if S.G > 2 or else Counts < 100 then
         Lux := L;
         Valid := True;
         return;
      end if;
      C := Corrected (L);
      if C in Milli_Lux then
         Lux := C;
         Valid := True;
      end if;
   end To_Lux;
end Keel.Drivers.VEML7700;
