procedure Poll is
begin
   if not Reached (Due) then
      return;
   end if;
   case At_Phase is
      when Waiting    => Start_Cycle;
      when Converting => Collect;
      when Lighting   => Step_Light;
   end case;
end Poll;
