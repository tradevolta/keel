--  SPDX-License-Identifier: Apache-2.0
--  The motor's loop on the NUCLEO: the same control job, a script
--  of targets in place of the console and the pot, and no current
--  sensor, so the duty is bounded at half. Over RTT, every 100 ms,
--  the target, the speed and the duty; every second, the timing.
with Keel;
with Keel.Exec.Jorvik;
with Keel.Control;
with Keel.Control.PID;
with Keel.Time;
with Keel.Time.Jorvik;
with Keel.Trace;
with Motor_Control; use Motor_Control;
with Motor_IO;
with Loop_Task;

procedure Nucleo_Motor is
   pragma Priority (1);
   use type Keel.Time.Time;
   use type Keel.Status;
   use type Keel.Control.Wide;

   function Image (N : Long_Long_Integer) return String is
      S : constant String := N'Image;
   begin
      return (if N < 0 then S else S (S'First + 1 .. S'Last));
   end Image;

   function Image (N : Integer) return String is
     (Image (Long_Long_Integer (N)));

   --  The script: a target for each second, round and round
   Script : constant array (0 .. 5) of Deci_RPM :=
     [0, 1_500, 1_500, 750, -750, 0];

   Stat : Keel.Status;
   Ticks : Natural := 0;
begin
   Keel.Trace.Initialize;
   Motor_IO.Initialize (Stat);
   if Stat /= Keel.Ok then
      Keel.Trace.Put_Line ("motor: " & Stat'Image);
      loop
         Keel.Time.Jorvik.Wait_Until
           (Keel.Time.Jorvik.Clock + 1_000_000);
      end loop;
   end if;
   Keel.Trace.Put_Line ("motor: " & Motor_IO.Name);
   Guard.Set_Limit (Keel.Control.PID.Limit (Motor_IO.Full / 2));
   Console_Orders.Set_Run (True);
   Loop_Task.Start;
   loop
      Keel.Time.Jorvik.Wait_Until (Keel.Time.Jorvik.Clock + 100_000);
      Ticks := Ticks + 1;
      Console_Orders.Set_Target (Script (Ticks / 10 mod Script'Length));
      declare
         S : constant Sample := Recorder.Latest;
      begin
         Keel.Trace.Put_Line
           (Image (Ticks * 100) & " ms: set "
            & Image (Integer (S.Target))
            & " is " & Image (Integer (S.Speed)) & " duty "
            & Image (S.Duty) & " " & Guard.Tripped'Image);
      end;
      if Ticks mod 10 = 0 then
         declare
            T : constant Keel.Exec.Jorvik.Statistics :=
              Loop_Task.Statistics;
            C : constant Cost := Job_Cost;
         begin
            Keel.Trace.Put_Line
              ("  runs " & Image (Long_Long_Integer (T.Releases))
               & " over " & Image (Long_Long_Integer (T.Overruns))
               & " late " & Image (Long_Long_Integer (T.Least_Late))
               & ".." & Image (Long_Long_Integer (T.Most_Late))
               & " us, job " & Image (Long_Long_Integer (C.Most))
               & " cycles at most");
         end;
      end if;
   end loop;
end Nucleo_Motor;
