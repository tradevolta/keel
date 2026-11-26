procedure Poll is
   F   : Frame;
   Got : Boolean;
begin
   if not Is_Open then
      return;
   end if;
   --  At most eight frames a poll, so the shell stays quick
   for I in 1 .. 8 loop
      exit when not Waiting;
      Receive (Port, F, Got);
      exit when not Got;
      Take (F);
   end loop;
   if Due (Next_Check, Check_Ms) then
      Watch_Health;
   end if;
   if not Sends or else Running /= Normal then
      return;
   end if;
   if Due (Next_Beat, Heartbeat_Ms) then
      Send_Counted (Heartbeat_Frame
        (Me, (State     => Now.State,
              TEC       => Now.TEC,
              REC       => Now.REC,
              Uptime_Ms => Board.Uptime_Ms,
              Sequence  => Beats)));
      Beats := (Beats + 1) mod 256;
   end if;
   if Due (Next_Air, Sensor_Ms) then
      Send_Counted (Sensor_Frame (Me, Air_Now));
      Readings := (Readings + 1) mod 16;
   end if;
end Poll;
