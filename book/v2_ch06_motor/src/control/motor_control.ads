--  SPDX-License-Identifier: Apache-2.0
--  Motor_Control: the 1 kHz loop, and what the other tasks share
--  with it. The job reads the encoder, works out the speed over the
--  last 16 ms, steps the PID toward the target and drives the
--  bridge. The console's orders, the supervisor's limit and the
--  record of what happened pass through protected objects whose
--  ceiling is the control task's priority, so that any task may
--  call them and none can be preempted by the loop inside one.
with Interfaces;
with Keel.Control.PID;
with Keel.Encoder;
with System;

package Motor_Control is
   --  The highest priority of the program: rate monotonic, the
   --  shortest period first
   Control_Priority : constant System.Priority := 40;

   Period_Us : constant := 1_000;
   --  The speed over the last 16 periods
   Window : constant := 16;

   --  Adafruit 4416: 14 pulses a motor turn on each channel, so 56
   --  counts in quadrature, and a 30613:1500 gearbox: 56 * 30613 /
   --  1500 = 428_582 / 375 counts a turn of the output shaft
   Output_Turn : constant Keel.Encoder.Per_Turn :=
     (Num => 428_582, Den => 375);

   --  Speeds and targets in tenths of a turn a minute
   subtype Deci_RPM is Keel.Control.PID.Signal;
   Max_Target : constant Deci_RPM := 3_000;

   --  Tuned on the host's model motor (tests/motor_host); a real
   --  motor needs its own
   Default_Gains : constant Keel.Control.PID.Gains :=
     (Kp => 16_384, Ki => 656, Kd => 0);

   type Fault is (None, Over_Current, No_Current, Stalled, No_Encoder);

   --  Use_Pot: the supervisor sets the target from the pot
   type Orders is record
      Target : Deci_RPM := 0;
      Gains : Keel.Control.PID.Gains := Default_Gains;
      Run : Boolean := False;
      Use_Pot : Boolean := False;
   end record;

   --  What the console asks for
   protected Console_Orders
     with Priority => Control_Priority
   is
      procedure Set_Target (T : Deci_RPM);
      procedure Set_Gains (G : Keel.Control.PID.Gains);
      procedure Set_Run (On : Boolean);
      procedure Set_Pot (On : Boolean);
      function Get return Orders;
   private
      Now : Orders;
   end Console_Orders;

   --  The supervisor's bound on the duty, and a fault that stops
   --  the motor until the console clears it
   protected Guard
     with Priority => Control_Priority
   is
      procedure Set_Limit (Max : Keel.Control.PID.Limit);
      procedure Trip (F : Fault);
      procedure Clear;
      function Limit return Keel.Control.PID.Limit;
      function Tripped return Fault;
   private
      Max : Keel.Control.PID.Limit := 0;
      Fired : Fault := None;
   end Guard;

   type Sample is record
      Target : Deci_RPM := 0;
      Speed : Deci_RPM := 0;
      Duty : Integer := 0;
   end record;

   --  One sample every 10 periods, the last 128: 1.28 s
   Every : constant := 10;
   History : constant := 128;
   subtype History_Index is Natural range 0 .. History - 1;
   type History_Array is array (History_Index) of Sample;

   protected Recorder
     with Priority => Control_Priority
   is
      procedure Add (S : Sample);
      --  The Age'th sample before the newest, 0 the newest
      function Get (Age : History_Index) return Sample;
      function Latest return Sample;
      function Count return Natural;
   private
      Ring : History_Array;
      Next : History_Index := 0;
      Added : Natural := 0;
   end Recorder;

   --  What the job costs, in its core's cycles: the last and the
   --  most since Clear_Cost
   type Cost is record
      Last, Most : Interfaces.Unsigned_32 := 0;
   end record;
   function Job_Cost return Cost;
   procedure Clear_Cost;

   --  The job: once a period, from the control task
   procedure Control_Job;
end Motor_Control;
