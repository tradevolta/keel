procedure Next (V : in out Voice; Y : out Sample_16) is
   --  The top ten bits of the phase pick the table's entry
   Wave : constant Integer :=
     Integer (Sine (Sine_Index (V.At_Phase / 2**22)));
   Gain : constant Natural := V.Level / 2**15;
begin
   --  |Wave| <= 32 767 and Gain <= 32 768: the product is at most
   --  2**30, and over 2**15 it fits a sample
   Y := Sample_16 (Wave * Gain / 2**15);
   V.At_Phase := V.At_Phase + V.Step;
   --  Lose Level / 2**Decay, by halving Decay times
   declare
      Loss : Envelope := V.Level;
   begin
      for K in 1 .. V.Decay loop
         pragma Loop_Invariant (Loss <= V.Level);
         Loss := Loss / 2;
      end loop;
      V.Level := V.Level - Loss;
   end;
end Next;
