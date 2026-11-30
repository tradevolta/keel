procedure Look (Which : Task_Name; R : out Report) is
   S : Slot renames Slots (Which);
begin
   R := (others => <>);
   if not S.Known then
      return;
   end if;
   declare
      Total : constant Keel.Exec.Load.Span := Busy_Of (S.Id);
      Now   : constant Keel.Time.Time := Keel.Time.Jorvik.Clock;
      Words : Keel.Exec.Stack.Words (1 .. S.Size / 4)
        with Import, Address => S.Bottom;
   begin
      if Total >= S.Meter.Last_Busy and then Now > S.Meter.Last_At
        and then Keel.Time.Time_Span (Now - S.Meter.Last_At)
                 in Keel.Exec.Load.Span
      then
         Keel.Exec.Load.Look (S.Meter, Total, Now);
      end if;
      R := (Known      => True,
            Stack_Size => S.Size,
            Stack_Used => Keel.Exec.Stack.Used_Bytes (Words),
            Load       => S.Meter.Current,
            Peak       => S.Meter.Peak);
   end;
end Look;
