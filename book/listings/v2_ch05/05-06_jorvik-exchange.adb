protected body Exchange is
   function Back_Slot return Rules.Slot is (Rules.Back (Book));

   procedure Publish (Swapped : out Boolean) is
   begin
      if Book.Written >= Rules.Count'Last - 2 then
         --  Start the books again rather than overflow
         Book := (Front => Book.Front, Fresh => False,
                  Reading => Book.Reading, others => 0);
      end if;
      Rules.Publish (Book, Swapped);
   end Publish;

   procedure Acquire (Slot : out Rules.Slot; Got : out Boolean) is
   begin
      Rules.Acquire (Book, Got);
      Slot := Book.Front;
   end Acquire;

   procedure Release is
   begin
      Rules.Release (Book);
   end Release;

   function Get return Rules.State is (Book);
end Exchange;
