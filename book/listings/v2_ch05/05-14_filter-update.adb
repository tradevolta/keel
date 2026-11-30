procedure Update
  (F : in out Smoother; X : Reading; Shift : Shift_Count)
is
   Target : constant Long_Long_Integer :=
     Long_Long_Integer (X) * 256;
   Pow    : constant Long_Long_Integer := 2**Shift;
   Gap    : constant Long_Long_Integer := Target - F.Y;
begin
   pragma Assert (Pow in 2 .. 256);
   declare
      --  Toward zero, so the average never passes the target
      Step : constant Long_Long_Integer :=
        (if Gap >= 0 then Gap / Pow else -((-Gap) / Pow));
   begin
      pragma Assert (if Gap >= 0 then Step in 0 .. Gap
                     else Step in Gap .. 0);
      F.Y := F.Y + Step;
   end;
end Update;
