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
