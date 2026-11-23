--  SPDX-License-Identifier: Apache-2.0
package body Keel.Drivers.BME280
  with SPARK_Mode
is
   subtype S64 is Long_Long_Integer;

   --  C's >> on a signed value, as the datasheet's code assumes it
   --  works: an arithmetic shift, which rounds toward minus infinity.
   --  Ada's / rounds toward zero, so a negative value is moved down
   --  by D - 1 first. Shr (X, 2**N) is X >> N.
   function Shr (X : S64; D : S64) return S64 is
     (if X >= 0 then X / D else (X - D + 1) / D)
     with Pre  => D in 1 .. 2**47 and then X >= S64'First + 2**47,
          Post => Shr'Result in X / D - 1 .. X / D;

   --  Two facts about bounds that the provers need spelled out, each
   --  proved on its own: a product of bounded factors is bounded, and
   --  so is a quotient
   procedure Lemma_Mul (A, B, MA, MB : S64)
     with Ghost, Global => null,
          Pre  => MA in 0 .. 2**62 and then MB in 1 .. 2**62
                  and then MA <= S64'Last / MB
                  and then A in -MA .. MA and then B in -MB .. MB,
          Post => A * B in -(MA * MB) .. MA * MB;

   procedure Lemma_Div (X, M, D : S64)
     with Ghost, Global => null,
          Pre  => M >= 0 and then D in 1 .. 2**47
                  and then X in -M .. M,
          Post => X / D in -(M / D) .. M / D;

   procedure Lemma_Mul (A, B, MA, MB : S64) is
   begin
      pragma Assert (abs A * abs B <= MA * abs B);
      pragma Assert (MA * abs B <= MA * MB);
      pragma Assert (abs (A * B) = abs A * abs B);
   end Lemma_Mul;

   procedure Lemma_Div (X, M, D : S64) is null;

   ------------
   -- Decode --
   ------------

   function Decode (B1 : Block_1; B2 : Block_2) return Calibration is
      function U (Lo, Hi : Byte) return U16 is
        (Natural (Hi) * 256 + Natural (Lo));
      function S (Lo, Hi : Byte) return S16 is
        (if Hi >= 16#80# then U (Lo, Hi) - 65_536 else U (Lo, Hi));
      --  dig_H4 and dig_H5 are 12-bit: a signed byte and a nibble
      function S12_Of (High : Byte; Low_Nibble : Natural) return S12 is
        ((if High >= 16#80# then Integer (High) - 256
          else Integer (High)) * 16 + Low_Nibble)
        with Pre => Low_Nibble <= 15;
   begin
      return
        (T1 => U (B1 (0), B1 (1)),
         T2 => S (B1 (2), B1 (3)),
         T3 => S (B1 (4), B1 (5)),
         P1 => U (B1 (6), B1 (7)),
         P2 => S (B1 (8), B1 (9)),
         P3 => S (B1 (10), B1 (11)),
         P4 => S (B1 (12), B1 (13)),
         P5 => S (B1 (14), B1 (15)),
         P6 => S (B1 (16), B1 (17)),
         P7 => S (B1 (18), B1 (19)),
         P8 => S (B1 (20), B1 (21)),
         P9 => S (B1 (22), B1 (23)),
         --  0xA1; B1 (24) is 0xA0, unused
         H1 => Natural (B1 (25)),
         H2 => S (B2 (0), B2 (1)),
         H3 => Natural (B2 (2)),
         --  0xE4 is dig_H4 [11:4], 0xE5 [3:0] its [3:0]
         H4 => S12_Of (B2 (3), Natural (B2 (4) and 16#0F#)),
         --  0xE6 is dig_H5 [11:4], 0xE5 [7:4] its [3:0]
         H5 => S12_Of (B2 (5), Natural (B2 (4) / 16)),
         H6 => (if B2 (6) >= 16#80# then Integer (B2 (6)) - 256
                else Integer (B2 (6))));
   end Decode;

   ------------------
   -- Compensate_T --
   ------------------

   procedure Compensate_T
     (Cal  : Calibration;
      ADC  : Raw_20;
      T    : out Centi_Celsius;
      Fine : out Fine_Temp)
   is
      --  var1 = (((adc_T >> 3) - (dig_T1 << 1)) * dig_T2) >> 11
      E    : constant S64 := S64 (ADC / 8) - 2 * S64 (Cal.T1);
      --  var2 = ((((adc_T >> 4) - dig_T1) ** 2 >> 12) * dig_T3) >> 14
      D    : constant S64 := S64 (ADC / 16) - S64 (Cal.T1);
      Var1 : S64;
      Sq   : S64;
      Var2 : S64;
   begin
      Lemma_Mul (E, S64 (Cal.T2), 2**17, 2**15);
      Lemma_Div (E * S64 (Cal.T2), 2**32, 2**11);
      Var1 := Shr (E * S64 (Cal.T2), 2**11);
      pragma Assert (Var1 in -2**21 - 1 .. 2**21);
      Lemma_Mul (D, D, 2**16, 2**16);
      Lemma_Div (D * D, 2**32, 2**12);
      Sq := Shr (D * D, 2**12);
      pragma Assert (Sq in -2**20 - 1 .. 2**20);
      Lemma_Mul (Sq, S64 (Cal.T3), 2**21, 2**15);
      Lemma_Div (Sq * S64 (Cal.T3), 2**36, 2**14);
      Var2 := Shr (Sq * S64 (Cal.T3), 2**14);
      pragma Assert (Var2 in -2**22 - 1 .. 2**22);
      Fine := Integer (Var1 + Var2);
      Lemma_Div (S64 (Fine) * 5 + 128, 2**26, 2**8);
      T := Integer (Shr (S64 (Fine) * 5 + 128, 2**8));
   end Compensate_T;

   ------------------
   -- Compensate_P --
   ------------------

   procedure Compensate_P
     (Cal   : Calibration;
      Fine  : Fine_Temp;
      ADC   : Raw_20;
      Q24_8 : out Q24_8_Pa;
      Valid : out Boolean)
   is
      --  var1 = t_fine - 128000
      W   : constant S64 := S64 (Fine) - 128_000;
      WW  : S64;
      V1  : S64;
      V2  : S64;
      X   : S64;
      P   : S64;
      Num : S64;
      Q   : S64;
   begin
      Q24_8 := 0;
      Valid := False;
      pragma Assert (W in -8_516_608 .. 8_516_608);
      Lemma_Mul (W, W, 8_516_608, 8_516_608);
      WW := W * W;
      pragma Assert (WW in 0 .. 2**47);
      --  var2 = var1 * var1 * dig_P6 + ((var1 * dig_P5) << 17)
      --         + (dig_P4 << 35)
      Lemma_Mul (WW, S64 (Cal.P6), 2**47, 2**15);
      Lemma_Mul (W, S64 (Cal.P5), 2**24, 2**15);
      V2 := WW * S64 (Cal.P6) + W * S64 (Cal.P5) * 2**17
        + S64 (Cal.P4) * 2**35;
      pragma Assert (V2 in -2**63 + 2**61 .. 2**63 - 2**61);
      --  var1 = ((var1 * var1 * dig_P3) >> 8) + ((var1 * dig_P2) << 12)
      Lemma_Mul (WW, S64 (Cal.P3), 2**47, 2**15);
      Lemma_Div (WW * S64 (Cal.P3), 2**62, 2**8);
      Lemma_Mul (W, S64 (Cal.P2), 2**24, 2**15);
      V1 := Shr (WW * S64 (Cal.P3), 2**8) + W * S64 (Cal.P2) * 2**12;
      pragma Assert (V1 in -2**56 .. 2**56);
      --  var1 = ((1 << 47) + var1) * dig_P1 >> 33. The guard keeps
      --  the product in 64 bits; a product of zero or less is where
      --  the datasheet's code would divide by zero or worse.
      X := 2**47 + V1;
      if Cal.P1 = 0 or else X <= 0
        or else X > S64'Last / S64 (Cal.P1)
      then
         return;
      end if;
      Lemma_Mul (X, S64 (Cal.P1), X, S64 (Cal.P1));
      pragma Assert (X * S64 (Cal.P1) >= 1);
      V1 := Shr (X * S64 (Cal.P1), 2**33);
      if V1 <= 0 then
         return;
      end if;
      --  p = 1048576 - adc_P; p = (((p << 31) - var2) * 3125) / var1
      P := 1_048_576 - S64 (ADC);
      pragma Assert (P in 1 .. 2**20);
      Num := P * 2**31 - V2;
      if Num not in -(S64'Last / 3_125) .. S64'Last / 3_125 then
         return;
      end if;
      Q := Num * 3_125;
      Lemma_Div (Q, S64'Last, V1);
      --  V1 may exceed 2**47 only if the guard above let it; it can't
      pragma Assert (V1 <= 2**47);
      P := Q / V1;
      --  The rest of the formula assumes a pressure in 35 bits
      if P not in 0 .. 2**35 then
         return;
      end if;
      --  var1 = (dig_P9 * (p >> 13) * (p >> 13)) >> 25
      --  var2 = (dig_P8 * p) >> 19
      declare
         P13 : constant S64 := Shr (P, 2**13);
         Sq  : S64;
         A   : S64;
         B   : S64;
      begin
         pragma Assert (P13 in 0 .. 2**22);
         Lemma_Mul (P13, P13, 2**22, 2**22);
         Sq := P13 * P13;
         Lemma_Mul (Sq, S64 (Cal.P9), 2**44, 2**15);
         Lemma_Div (Sq * S64 (Cal.P9), 2**59, 2**25);
         A := Shr (Sq * S64 (Cal.P9), 2**25);
         pragma Assert (A in -2**34 - 1 .. 2**34);
         Lemma_Mul (P, S64 (Cal.P8), 2**35, 2**15);
         Lemma_Div (P * S64 (Cal.P8), 2**50, 2**19);
         B := Shr (P * S64 (Cal.P8), 2**19);
         pragma Assert (B in -2**31 - 1 .. 2**31);
         --  p = ((p + var1 + var2) >> 8) + (dig_P7 << 4)
         Lemma_Div (P + A + B, 2**37, 2**8);
         P := Shr (P + A + B, 2**8) + S64 (Cal.P7) * 2**4;
      end;
      if P not in Q24_8_Pa then
         return;
      end if;
      Q24_8 := P;
      Valid := True;
   end Compensate_P;

   ------------------
   -- Compensate_H --
   ------------------

   procedure Compensate_H
     (Cal    : Calibration;
      Fine   : Fine_Temp;
      ADC    : Raw_16;
      Q22_10 : out Q22_10_RH;
      Valid  : out Boolean)
   is
      --  v_x1_u32r = t_fine - 76800
      W  : constant S64 := S64 (Fine) - 76_800;
      A  : S64;
      B  : S64;
      C  : S64;
      V  : S64;
      V5 : S64;
      Sq : S64;
   begin
      Q22_10 := 0;
      Valid := False;
      pragma Assert (W in -2**24 .. 2**24);
      --  ((adc_H << 14) - (dig_H4 << 20) - dig_H5 * v + 16384) >> 15
      Lemma_Mul (W, S64 (Cal.H5), 2**24, 2**11);
      Lemma_Div (S64 (ADC) * 2**14 - S64 (Cal.H4) * 2**20
                 - S64 (Cal.H5) * W + 16_384, 2**36, 2**15);
      A := Shr (S64 (ADC) * 2**14 - S64 (Cal.H4) * 2**20
                - S64 (Cal.H5) * W + 16_384, 2**15);
      pragma Assert (A in -2**21 - 1 .. 2**21);
      --  (((v * dig_H6) >> 10) * (((v * dig_H3) >> 11) + 32768)) >> 10
      Lemma_Mul (W, S64 (Cal.H6), 2**24, 2**7);
      Lemma_Div (W * S64 (Cal.H6), 2**31, 2**10);
      Lemma_Mul (W, S64 (Cal.H3), 2**24, 2**8);
      Lemma_Div (W * S64 (Cal.H3), 2**32, 2**11);
      declare
         F : constant S64 := Shr (W * S64 (Cal.H6), 2**10);
         G : constant S64 := Shr (W * S64 (Cal.H3), 2**11) + 32_768;
      begin
         pragma Assert (F in -2**21 - 1 .. 2**21);
         pragma Assert (G in -2**22 .. 2**22);
         Lemma_Mul (F, G, 2**22, 2**22);
         Lemma_Div (F * G, 2**44, 2**10);
         B := Shr (F * G, 2**10);
      end;
      pragma Assert (B in -2**34 - 1 .. 2**34);
      --  ((B + 2097152) * dig_H2 + 8192) >> 14
      Lemma_Mul (B + 2_097_152, S64 (Cal.H2), 2**35, 2**15);
      Lemma_Div ((B + 2_097_152) * S64 (Cal.H2) + 8_192, 2**51, 2**14);
      C := Shr ((B + 2_097_152) * S64 (Cal.H2) + 8_192, 2**14);
      pragma Assert (C in -2**37 - 1 .. 2**37);
      Lemma_Mul (A, C, 2**22, 2**38);
      V := A * C;
      --  The datasheet's code works in 32 bits, so a value beyond
      --  them is one its own code couldn't have computed
      if V not in -2**31 .. 2**31 - 1 then
         return;
      end if;
      --  v - ((((v >> 15) * (v >> 15)) >> 7) * dig_H1) >> 4
      V5 := Shr (V, 2**15);
      Lemma_Div (V, 2**31, 2**15);
      pragma Assert (V5 in -2**16 - 1 .. 2**16);
      Lemma_Mul (V5, V5, 2**17, 2**17);
      Sq := Shr (V5 * V5, 2**7);
      pragma Assert (Sq in 0 .. 2**27);
      Lemma_Mul (Sq, S64 (Cal.H1), 2**27, 2**8);
      V := V - Shr (Sq * S64 (Cal.H1), 2**4);
      --  Clamp to 0 .. 100 % in Q22.10 << 12
      V := S64'Max (0, S64'Min (419_430_400, V));
      Q22_10 := Integer (Shr (V, 2**12));
      Valid := True;
   end Compensate_H;
end Keel.Drivers.BME280;
