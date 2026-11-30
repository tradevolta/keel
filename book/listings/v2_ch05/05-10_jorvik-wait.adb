procedure Wait
  (E : in out Event; Deadline : Keel.Time.Time; Stat : out Status)
is
   use Ada.Real_Time.Timing_Events;
   Timed_Out : Boolean;
   Cancelled : Boolean;
begin
   if Deadline <= Keel.Time.Jorvik.Clock and then not E.Gate.Is_Set then
      Stat := Timeout;
      return;
   end if;
   Set_Handler
     (E.Timer, Keel.Time.Jorvik.To_Real_Time (Deadline),
      E.Gate.Expire'Unrestricted_Access);
   E.Gate.Wait (Timed_Out);
   --  After this the timer will not fire, or has fired already
   Cancel_Handler (E.Timer, Cancelled);
   E.Gate.Forget;
   Stat := (if Timed_Out then Timeout else Ok);
end Wait;
