procedure Poll is
   Start_At : constant Keel.Time.Time := Keel.Time.Bare.Clock;
   Worked : Boolean := False;
begin
   if Microphone_Open and then Heard then
      Take_In;
      Worked := True;
   end if;
   if Speaker_Open and then Wants then
      Give_Out;
      Worked := True;
   end if;
   if Worked then
      Work_Last := Natural (Time_Span'Min
        (Time_Span'(Keel.Time.Bare.Clock - Start_At),
         Time_Span (Natural'Last)));
      Work_Max := Natural'Max (Work_Max, Work_Last);
   end if;
end Poll;
