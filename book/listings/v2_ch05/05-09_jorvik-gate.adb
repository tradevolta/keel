protected body Gate is
   procedure Signal is
   begin
      Set := True;
   end Signal;

   procedure Expire
     (T : in out Ada.Real_Time.Timing_Events.Timing_Event) is
   begin
      Expired := True;
   end Expire;

   procedure Forget is
   begin
      Expired := False;
   end Forget;

   --  The event wins if both are true: a signal at the deadline
   --  is not a timeout
   entry Wait (Timed_Out : out Boolean) when Set or else Expired is
   begin
      Timed_Out := not Set;
      if Set then
         Set := False;
      else
         Expired := False;
      end if;
   end Wait;

   function Is_Set return Boolean is (Set);
end Gate;
