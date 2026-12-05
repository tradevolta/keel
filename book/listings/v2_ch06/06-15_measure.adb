procedure Measure is
   Now : Keel.Encoder.Count;
   Stat : Keel.Status;
   Over : Keel.Encoder.Movement;
begin
   Motor_IO.Read_Count (Now, Stat);
   if Stat /= Keel.Ok then
      Misses := Misses + 1;
      if Misses >= Most_Misses then
         Guard.Trip (No_Encoder);
      end if;
      return;
   end if;
   Misses := 0;
   if not Started then
      Speeds := Keel.Encoder.Start (Window, Now);
      Started := True;
   end if;
   Keel.Encoder.Push (Speeds, Now, Over);
   if abs Over > Keel.Encoder.Window_Movement'Last then
      Guard.Trip (No_Encoder);
      return;
   end if;
   Speed := Deci_RPM
     (Keel.Encoder.Speed (Over, Window * Period_Us, Output_Turn));
end Measure;
