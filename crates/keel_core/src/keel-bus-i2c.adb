--  SPDX-License-Identifier: Apache-2.0
package body Keel.Bus.I2C
  with SPARK_Mode
is
   --  A / B rounded up, for the solvers
   function Ceiling (A : Natural; B : Positive) return Natural is
     ((A + B - 1) / B)
     with Pre  => A <= 2**30 and then B <= 2**16,
          Post => Ceiling'Result * B >= A
                  and then (if A > 0 then (Ceiling'Result - 1) * B < A);

   function Solve_DW
     (Clock : Clock_Hz; Rate : Bus_Rate) return DW_Timing
   is
      M     : constant Speed := Speed_For (Rate);
      P     : constant Positive := Period (Clock, Rate);
      Spike : constant Positive :=
        Integer'Max (1, Cycles (Clock, Spec (M).Spike_Max));
      Low   : Positive;
      High  : Natural;
      Hold  : Positive;
   begin
      pragma Assert (P <= 50_000);
      pragma Assert (Spike <= 25);
      --  Low: three fifths of the period, at least the minimum low
      --  time, and above SPKLEN + 8 cycles
      Low := Integer'Max (Ceiling (3 * P, 5),
               Integer'Max (Cycles (Clock, Spec (M).Low_Min),
                            Spike + 9));
      --  HCNT: the rest of the period, at least the minimum high
      --  time, and above SPKLEN + 5
      High := Integer'Max (P - Low - Spike - 7,
                Integer'Max (Cycles (Clock, Spec (M).High_Min) - 1,
                             Spike + 6));
      Hold := Cycles (Clock, Spec (M).Fall_Max);
      pragma Assert (Low <= 50_000);
      pragma Assert (High <= 50_000);
      return (Mode   => M,
              LCNT   => Low - 1,
              HCNT   => High,
              SPKLEN => Spike,
              Hold   => Hold);
   end Solve_DW;

   procedure Solve_ST
     (Clock : Clock_Hz; Rate : Bus_Rate; T : out ST_Timing;
      Found : out Boolean)
   is
      L          : constant Limits := Spec (Speed_For (Rate));
      Need_Low   : constant Natural := Cycles (Clock, L.Low_Min);
      Need_High  : constant Natural := Cycles (Clock, L.High_Min);
      Need_Setup : constant Natural :=
        Cycles (Clock, L.Rise_Max + L.Setup_Min);
      Need_Fall  : constant Natural := Cycles (Clock, L.Fall_Max);
      P          : constant Positive := Period (Clock, Rate);
   begin
      T := (others => <>);
      Found := False;
      for Pre in Nibble loop
         pragma Loop_Invariant (not Found);
         declare
            K     : constant Positive := Pre + 1;
            Lo    : Natural := Integer'Max (1, Ceiling (Need_Low, K));
            Hi    : Natural := Integer'Max (1, Ceiling (Need_High, K));
            Del   : constant Positive :=
              Integer'Max (1, Ceiling (Need_Setup, K));
            Sda   : constant Natural :=
              Ceiling (Integer'Max (0, Need_Fall - 3), K);
            Extra : Natural;
         begin
            if Lo <= 256 and then Hi <= 256 then
               --  Lengthen both halves until the period is long enough,
               --  the low half first
               if (Lo + Hi) * K + 4 < P then
                  Extra := Ceiling (P - 4 - (Lo + Hi) * K, K);
                  pragma Assert (Extra * K >= P - 4 - (Lo + Hi) * K);
                  pragma Assert ((Extra + 1) / 2 + Extra / 2 = Extra);
                  pragma Assert
                    ((Lo + Hi + Extra) * K = (Lo + Hi) * K + Extra * K);
                  Lo := Lo + (Extra + 1) / 2;
                  Hi := Hi + Extra / 2;
                  pragma Assert ((Lo + Hi) * K + 4 >= P);
               end if;
               if Lo <= 256 and then Hi <= 256 and then Del <= 16
                 and then Sda <= 15
               then
                  T := (PRESC  => Pre,
                        SCLDEL => Del - 1,
                        SDADEL => Sda,
                        SCLH   => Hi - 1,
                        SCLL   => Lo - 1);
                  pragma Assert (ST_Low (T) = Lo * K);
                  pragma Assert (ST_High (T) = Hi * K);
                  Found := True;
                  exit;
               end if;
            end if;
         end;
      end loop;
   end Solve_ST;
end Keel.Bus.I2C;
