procedure Save (D : Keel.Crash.Dump; R : out Result) is
   N : constant Slot_Count := Count;
   Stat : Status;
begin
   if N = Slots then
      R := Full;
      return;
   end if;
   Flash.Program
     (N * Crash.Slot_Size, Crash.Encode (D, Unsigned_32 (N) + 1),
      Stat);
   R := (if Stat = Keel.Ok then Ok else Device_Error);
end Save;
