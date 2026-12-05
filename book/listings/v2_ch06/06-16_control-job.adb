procedure Control_Job is
   Began : constant Interfaces.Unsigned_32 := Motor_IO.Cycles;
   Order : constant Orders := Console_Orders.Get;
   Max : constant PID.Limit := Guard.Limit;
   Duty : PID.Signal;
   Done : Boolean;
begin
   Motor_IO.Probe (True);
   Measure;
   if not Order.Run or else Guard.Tripped /= None then
      if Motor_IO.Is_Armed then
         Motor_IO.Disarm;
      end if;
      Loop_State := PID.Start (Speed);
      Slow_Runs := 0;
   else
      if not Motor_IO.Is_Armed then
         Motor_IO.Arm (0, Done);
         Loop_State := PID.Start (Speed);
      end if;
      PID.Step
        (Loop_State, Order.Gains, Order.Target, Speed, Max, Duty);
      Motor_IO.Drive (Keel.Drivers.TB6612.Command (Duty));
      Watch_For_Stall;
   end if;
   Tick := (Tick + 1) mod Every;
   if Tick = 0 then
      Recorder.Add
        ((Target => Order.Target, Speed => Speed,
          Duty => Motor_IO.Applied));
   end if;
   Motor_IO.Probe (False);
   Meter.Note (Motor_IO.Cycles - Began);
end Control_Job;
