procedure Read (C : Counter; Value : out Count; Stat : out Status)
is
   W : Keel.PIO.Word := 0;
   Got : Boolean;
begin
   --  At most eight old words (the joined FIFO's depth)
   for I in 1 .. 8 loop
      PIO.Take (C.B, C.M, W, Got);
      exit when not Got;
   end loop;
   --  A fresh one comes within one time round the loop
   for I in 1 .. 1_000 loop
      PIO.Take (C.B, C.M, W, Got);
      if Got then
         --  Y counts down on a forward step
         Value := 0 - Count (W);
         Stat := Ok;
         return;
      end if;
   end loop;
   Value := 0;
   Stat := Timeout;
end Read;
