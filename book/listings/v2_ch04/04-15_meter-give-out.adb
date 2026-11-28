--  The chime's next 1 024 frames, the same on left and right
procedure Give_Out is
   Whole : Boolean;
   Y1, Y2 : Sample_16;
   S : Sample_16;
begin
   for I in Frames'Range loop
      if Low_In > 0 then
         Low_In := Low_In - 1;
         if Low_In = 0 then
            Strike (Low, Step_For (1_047, Sample_Rate), 12_000, 13);
         end if;
      end if;
      Next (High, Y1);
      Next (Low, Y2);
      S := Mix (Y1, Y2);
      Frames (I) := Pack (S, S);
   end loop;
   Play (Frames, Whole);
end Give_Out;
