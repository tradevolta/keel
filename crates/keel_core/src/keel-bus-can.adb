--  SPDX-License-Identifier: Apache-2.0
package body Keel.Bus.CAN
  with SPARK_Mode
is
   procedure Standard_First
     (S : Standard_Id; E : Extended_Id; R1, R2 : Boolean) is null;

   procedure Data_First (Id : Identifier) is null;

   procedure Lower_First (A, B : Standard_Id; R1, R2 : Boolean)
   is null;

   procedure One_Winner (A, B : Identifier; R1, R2 : Boolean) is
   begin
      --  Bit 19 is IDE: 0 in a standard key, 1 in an extended one
      pragma Assert (A.Kind = B.Kind);
      if A.Kind = Standard_Format then
         pragma Assert (A.Base = B.Base);
      else
         pragma Assert (A.Full / 2**18 = B.Full / 2**18);
         pragma Assert (A.Full mod 2**18 = B.Full mod 2**18);
         pragma Assert (A.Full = B.Full);
      end if;
      pragma Assert (R1 = R2);
   end One_Winner;

   --  The rest of the bit for a bit of N quanta from Prescaler:
   --  PHASE_SEG2 from Target, then the time before the sample point
   --  shared out between PROP_SEG and PHASE_SEG1 where L splits it.
   --  Ok is False if L allows no such bit.
   procedure Split_Quanta
     (L         : Timing_Limits;
      Prescaler : Positive;
      N         : Positive;
      Target    : Per_Mille;
      T         : out Bit_Timing;
      Ok        : out Boolean)
     with Pre  => Prescaler in L.Prescaler_Min .. L.Prescaler_Max
                  and then Prescaler mod L.Prescaler_Step = 0
                  and then N in L.Quanta_Min .. L.Quanta_Max,
          Post => (if Ok then Valid (L, T)
                              and then Quanta (T) = N
                              and then T.Prescaler = Prescaler)
   is
      --  Quanta up to the sample point, SYNC_SEG included, rounded
      Upto   : constant Natural := (N * Target + 500) / 1_000;
      Phase2 : Integer := N - Upto;
      Before : Integer;
      Phase1 : Positive;
      Prop   : Natural;
   begin
      T := (others => <>);
      Ok := False;
      if Phase2 < L.Phase2_Min then
         Phase2 := L.Phase2_Min;
      elsif Phase2 > L.Phase2_Max then
         Phase2 := L.Phase2_Max;
      end if;
      if Phase2 not in L.Phase2_Min .. L.Phase2_Max then
         return;
      end if;
      Before := N - 1 - Phase2;
      if Before < Phase2 or else Before > L.Before_Max
        or else (L.Split and then Before < 2)
      then
         return;
      end if;
      if L.Split then
         Phase1 := Integer'Min (L.Segment_Max, Before - 1);
         Prop := Before - Phase1;
         if Prop > L.Segment_Max then
            return;
         end if;
      else
         Phase1 := Before;
         Prop := 0;
      end if;
      T := (Prescaler => Prescaler,
            Prop      => Prop,
            Phase1    => Phase1,
            Phase2    => Phase2,
            SJW       => Integer'Min (L.SJW_Max,
                           Integer'Min (Phase1, Phase2)));
      Ok := True;
   end Split_Quanta;

   procedure Solve
     (L      : Timing_Limits;
      Clock  : Clock_Hz;
      Rate   : Bit_Rate;
      Target : Per_Mille;
      T      : out Bit_Timing;
      Found  : out Boolean)
   is
      Best : Natural := Natural'Last;
   begin
      T := (others => <>);
      Found := False;
      for P in L.Prescaler_Min .. L.Prescaler_Max loop
         pragma Loop_Invariant
           (if Found then Valid (L, T) and then Exact (Clock, Rate, T));
         declare
            Per_Quantum : constant Long_Long_Integer :=
              Long_Long_Integer (P) * Long_Long_Integer (Rate);
            N : constant Long_Long_Integer :=
              Long_Long_Integer (Clock) / Per_Quantum;
            C  : Bit_Timing;
            Ok : Boolean;
         begin
            if P mod L.Prescaler_Step = 0
              and then N * Per_Quantum = Long_Long_Integer (Clock)
              and then N in Long_Long_Integer (L.Quanta_Min)
                         .. Long_Long_Integer (L.Quanta_Max)
            then
               Split_Quanta (L, P, Positive (N), Target, C, Ok);
               if Ok and then abs (Sample_Point (C) - Target) < Best then
                  pragma Assert
                    (Long_Long_Integer (Quanta (C)) * Per_Quantum
                     = Long_Long_Integer (Clock));
                  T := C;
                  Found := True;
                  Best := abs (Sample_Point (C) - Target);
               end if;
            end if;
         end;
      end loop;
   end Solve;
end Keel.Bus.CAN;
