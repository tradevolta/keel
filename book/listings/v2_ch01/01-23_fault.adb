--  Leave a BME280 read of its chip id, 0x60 = 2#0110_0000#, after
--  three bits: the fourth is a 0, so the sensor holds SDA low
procedure Fault is
   Id   : Byte;
   Stat : Status;
   Done : Keel.Status;
begin
   Bus_Registers.Read_8 (Port, 16#77#, 16#D0#, Id, Stat);
   if Stat /= Ok then
      Put_Line ("fault: no BME280 at 0x77 (" & Lower (Stat'Image)
                & ")");
      return;
   end if;
   Abandon (16#77#, 3, Done);
   if Done /= Keel.Ok then
      Put_Line ("fault: " & Lower (Done'Image));
      return;
   end if;
   --  The register pointer still says 0xD0: a plain read restarts
   --  there, which is what Abandon does by hand
   Put_Line ("read of 0x77 left after 3 data bits; "
             & "try sensors, then i2c recover");
end Fault;
