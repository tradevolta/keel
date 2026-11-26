--  After the status stage: what the request changes
procedure Apply (C : in out Port.Controller) is
begin
   case Pending.Change is
      when Nothing =>
         null;
      when New_Address =>
         Port.Set_Address (C, Pending.Address);
         Given := Pending.Address;
         K.State :=
           (if Pending.Address = 0 then Default else Addressed);
      when New_Configuration =>
         Use_Configuration (C, Pending.Config);
      when Halt | Unhalt =>
         Port.Stall (C, Pending.Target, Pending.Change = Halt);
         K.Halted (Pending.Target.Number, Pending.Target.Dir) :=
           Pending.Change = Halt;
   end case;
   Pending := (others => <>);
end Apply;
