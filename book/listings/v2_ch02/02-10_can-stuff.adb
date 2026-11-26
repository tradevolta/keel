procedure Stuff
  (Raw : Bit_Array; B : out Frame_Bits; Last : out Natural)
is
   Run  : Positive := 1;            --  equal bits in a row
   Prev : Boolean  := Raw (1);
begin
   B := [others => True];
   B (1) := Raw (1);
   Last := 1;
   for I in 2 .. Raw'Last loop
      pragma Loop_Invariant
        (Run in 1 .. 4
         and then Last >= I - 1
         and then 4 * (Last - (I - 1)) + Run <= I - 1);
      if Raw (I) = Prev then
         Run := Run + 1;
      else
         Run := 1;
         Prev := Raw (I);
      end if;
      Last := Last + 1;
      B (Last) := Raw (I);
      if Run = 5 then
         Last := Last + 1;
         B (Last) := not Prev;
         Prev := not Prev;
         Run := 1;
      end if;
   end loop;
end Stuff;
