procedure Step (C : in out Channel; Raw : Keel.Filter.Reading) is
   Mid : constant Keel.Filter.Reading :=
     Keel.Filter.Median3 (C.Older, C.Old, Raw);
begin
   if Primed < Window then
      C.Smooth := Keel.Filter.Start (Raw);
   else
      if Mid /= Raw then
         Spike_N := Spike_N + 1;
      end if;
      Keel.Filter.Update (C.Smooth, Mid, Shift);
   end if;
   C.Older := C.Old;
   C.Old := Raw;
end Step;
