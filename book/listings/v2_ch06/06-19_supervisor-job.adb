procedure Supervisor_Job is
   uA : Integer;
   Stat : Keel.Status;
   Code, Millivolts : Natural;
   Sent : Keel.Drivers.Reading_Status;
   mA : Integer;
begin
   --  The current; a failed read counts as a trip-level one
   Meter.Read_Current (Sensor_Bus.Port, LSB, uA, Stat);
   mA := (if Stat = Keel.Ok then uA / 1_000 else Trip_mA);
   if Guard.Tripped = None and then Rule.Trip then
      Rule := (others => <>);
   end if;
   Current_Limit.Next
     (Rule, Integer'Max (-100_000, Integer'Min (100_000, mA)),
      Motor_IO.Full, Limit_mA, Trip_mA);
   Guard.Set_Limit (Keel.Control.PID.Limit (Rule.Max));
   if Rule.Trip then
      Guard.Trip
        (if Stat = Keel.Ok then Over_Current else No_Current);
   end if;

   --  The pot, 0 to 4095, as 0 to Max_Target
   if Console_Orders.Get.Use_Pot then
      Board.Read_ADC (0, Code, Millivolts, Stat);
      if Stat = Keel.Ok then
         Console_Orders.Set_Target
           (Deci_RPM (Code * Integer (Max_Target) / 4_095));
      end if;
   end if;

   --  One page of the screen; a new picture every eight
   if Shown = 0 then
      Draw (mA);
   end if;
   if Have_Pic then
      Screen.Flush_Page
        (Display, Sensor_Bus.Port, Picture, Shown, Sent);
   end if;
   Readings.Set (mA, Shown = Screen.Page'Last);
   Shown := (if Shown = Screen.Page'Last then 0 else Shown + 1);
end Supervisor_Job;
