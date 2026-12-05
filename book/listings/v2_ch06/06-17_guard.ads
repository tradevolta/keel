protected Guard
  with Priority => Control_Priority
is
   procedure Set_Limit (Max : Keel.Control.PID.Limit);
   procedure Trip (F : Fault);
   procedure Clear;
   function Limit return Keel.Control.PID.Limit;
   function Tripped return Fault;
private
   Max : Keel.Control.PID.Limit := 0;
   Fired : Fault := None;
end Guard;
