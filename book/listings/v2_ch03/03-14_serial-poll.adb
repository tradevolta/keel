procedure Poll (C : in out Port.Controller) is
   Packet : Byte_Array (0 .. Max_Packet - 1);
   N      : Natural := 0;
begin
   if not Active then
      return;
   end if;
   if not Armed and then Capacity - Length (From_Host) >= Max_Packet
   then
      Port.Arm (C, Data_Out);
      Armed := True;
   end if;
   if Busy then
      return;
   end if;
   while N < Max_Packet and then not Is_Empty (To_Host) loop
      Pop (To_Host, Packet (N));
      N := N + 1;
   end loop;
   if N > 0 or else Must_End then
      Port.Send (C, Data_In, Packet (0 .. N - 1));
      Busy := True;
      Must_End := N = Max_Packet;
      Add (Stats.Sent, N);
      Add (Stats.Packets, 1);
   end if;
end Poll;
