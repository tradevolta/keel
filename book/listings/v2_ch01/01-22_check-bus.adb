--  A failure of the bus itself, rather than of one device: clear
--  it now, so the next cycle has a bus to work with
procedure Check_Bus (B : Status) is
   Result : Clear_Result;
   Clocks : Natural;
begin
   if B in Bus_Stuck | Timeout then
      Recover (Result, Clocks);
      Fixes := Fixes + 1;
      Log.Warn ("i2c: " & Lower (B'Image) & ", bus clear: "
                   & Lower (Result'Image) & " after "
                   & Image (Clocks) & " clocks");
   end if;
end Check_Bus;
