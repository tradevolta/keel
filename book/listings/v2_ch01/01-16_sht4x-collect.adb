procedure Collect
  (Dev  : in out Device;
   Port : in out Bus.Controller;
   T    : out Centi_Celsius;
   RH   : out Centi_Percent;
   Stat : out Reading_Status;
   Addr : Device_Address := Default_Address)
is
   B : Byte_Array (0 .. 5);
begin
   T := 0;
   RH := 0;
   if not Dev.Busy then
      Stat := Not_Ready;
      return;
   end if;
   Bus.Read (Port, Addr, B, Dev.Last);
   Dev.Busy := Dev.Last = No_Device;
   if Dev.Last = No_Device then
      --  It answered Start, so it is there: still measuring
      Stat := Not_Ready;
   elsif Dev.Last /= Ok then
      Stat := Bus_Error;
   elsif CRC8 (B (0), B (1)) /= B (2)
     or else CRC8 (B (3), B (4)) /= B (5)
   then
      Stat := Bad_CRC;
   else
      T := Temperature (Natural (B (0)) * 256 + Natural (B (1)));
      RH := Humidity (Natural (B (3)) * 256 + Natural (B (4)));
      Stat := Ok;
   end if;
end Collect;
