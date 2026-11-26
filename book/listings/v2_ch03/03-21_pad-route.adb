procedure Class_Setup
  (C      : in out USB_Port.Controller;
   S      : Setup_Packet;
   Act    : out Class_Action;
   Reply  : out Reply_Bytes;
   Length : out Natural) is
begin
   if For_Keyboard (S) then
      Keys.Setup (C, S, Act, Reply, Length);
   elsif For_Console (S) then
      Console.Setup (C, S, Act, Reply, Length);
   else
      Act := Refuse;
      Reply := [others => 0];
      Length := 0;
   end if;
end Class_Setup;
