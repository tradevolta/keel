   type Cursor is record
      --  The round whose half the program takes next
      Next : Natural := 0;
      --  Rounds whose halves the program missed or lost
      Lost : Natural := 0;
   end record;

   --  Round C.Next has ended: its half is the program's
   function Ready (C : Cursor; Rounds : Natural) return Boolean is
     (C.Next < Rounds);

   --  If the channel is two or more rounds ahead, the halves of all
   --  but the latest have been overwritten, or replayed: skip them,
   --  counting them as lost
   procedure Catch_Up (C : in out Cursor; Rounds : Natural)
     with Pre  => Ready (C, Rounds)
                  and then C.Lost <= Natural'Last - Rounds,
          Post => Ready (C, Rounds)
                  and then C.Next = Rounds - 1
                  and then C.Lost =
                    C.Lost'Old + (Rounds - 1 - C.Next'Old);

   --  The program is done with round C.Next's half, and the channel
   --  has now ended Rounds_Now rounds. Kept: the channel was on the
   --  other half the whole time, so what the program read or wrote
   --  is whole; else the half counts as lost.
   procedure Finish
     (C : in out Cursor; Rounds_Now : Natural; Kept : out Boolean)
     with Pre  => C.Next < Natural'Last and then C.Lost < Natural'Last,
          Post => C.Next = C.Next'Old + 1
                  and then Kept = (Rounds_Now <= C.Next'Old + 1)
                  and then C.Lost =
                    (if Kept then C.Lost'Old else C.Lost'Old + 1)
                  and then (if Kept and then Rounds_Now > C.Next'Old
                            then Half_Of (Rounds_Now)
                                 /= Half_Of (C.Next'Old));
end Keel.DMA.Ping_Pong;
