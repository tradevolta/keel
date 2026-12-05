--  SPDX-License-Identifier: Apache-2.0
with Keel;
with Keel.Control;
with Keel.Drivers.TB6612;
with Motor_IO;

package body Motor_Control is
   use type Interfaces.Unsigned_32;
   use type Keel.Status;
   use type Keel.Control.Wide;
   package PID renames Keel.Control.PID;

   protected body Console_Orders is
      procedure Set_Target (T : Deci_RPM) is
      begin
         Now.Target := T;
      end Set_Target;

      procedure Set_Gains (G : PID.Gains) is
      begin
         Now.Gains := G;
      end Set_Gains;

      procedure Set_Run (On : Boolean) is
      begin
         Now.Run := On;
      end Set_Run;

      procedure Set_Pot (On : Boolean) is
      begin
         Now.Use_Pot := On;
      end Set_Pot;

      function Get return Orders is (Now);
   end Console_Orders;

   protected body Guard is
      procedure Set_Limit (Max : PID.Limit) is
      begin
         Guard.Max := Max;
      end Set_Limit;

      procedure Trip (F : Fault) is
      begin
         if Fired = None then
            Fired := F;
         end if;
      end Trip;

      procedure Clear is
      begin
         Fired := None;
      end Clear;

      function Limit return PID.Limit is (Max);
      function Tripped return Fault is (Fired);
   end Guard;

   protected body Recorder is
      procedure Add (S : Sample) is
      begin
         Ring (Next) := S;
         Next := (Next + 1) mod History;
         if Added < History then
            Added := Added + 1;
         end if;
      end Add;

      function Get (Age : History_Index) return Sample is
        (Ring ((Next - 1 - Age) mod History));

      function Latest return Sample is (Get (0));
      function Count return Natural is (Added);
   end Recorder;

   protected Meter
     with Priority => Control_Priority
   is
      procedure Note (Cycles : Interfaces.Unsigned_32);
      procedure Clear;
      function Get return Cost;
   private
      Seen : Cost;
   end Meter;

   protected body Meter is
      procedure Note (Cycles : Interfaces.Unsigned_32) is
      begin
         Seen.Last := Cycles;
         Seen.Most := Interfaces.Unsigned_32'Max (Seen.Most, Cycles);
      end Note;

      procedure Clear is
      begin
         Seen := (others => 0);
      end Clear;

      function Get return Cost is (Seen);
   end Meter;

   function Job_Cost return Cost is (Meter.Get);
   procedure Clear_Cost is
   begin
      Meter.Clear;
   end Clear_Cost;

   --  Only the control task touches these
   Loop_State : PID.Controller := PID.Start (0);
   Speeds : Keel.Encoder.Window (Window);
   Started : Boolean := False;
   Speed : Deci_RPM := 0;
   Misses : Natural := 0;
   Slow_Runs : Natural := 0;
   Tick : Natural := 0;

   --  Three reads in a row without a count, and the loop is blind
   Most_Misses : constant := 3;
   --  Half the duty or more, under 2 rpm, for 300 ms: stalled
   Stall_Speed : constant := 20;
   Stall_Runs : constant := 300;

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

   procedure Watch_For_Stall is
   begin
      if 2 * abs Motor_IO.Applied >= Motor_IO.Full
        and then abs Speed < Stall_Speed
      then
         Slow_Runs := Slow_Runs + 1;
         if Slow_Runs >= Stall_Runs then
            Guard.Trip (Stalled);
         end if;
      else
         Slow_Runs := 0;
      end if;
   end Watch_For_Stall;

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
end Motor_Control;
