--  SPDX-License-Identifier: Apache-2.0
--  The speed-controlled motor: Volume 1's keelsh on the console,
--  the control loop on core 1 at 1 kHz, the supervisor on core 0.
--  The motor stays in standby until "motor arm".
with Board;
with Bridges;
with Commands;
with Console_Log; use Console_Log;
with Console_Shell;
with Keel; use Keel;
with Keel.Drivers;
with Keel.Time;
with Keel.Time.Jorvik;
with Motor_Commands;
with Motor_IO;
with Motor_Tasks;
with Sensor_Bus;
with Supervisor;

procedure Motor_Speed is
   --  Below both tasks
   pragma Priority (1);

   use type Keel.Time.Time;
   use type Keel.Drivers.Reading_Status;

   Motor, Bus, Meter : Status;
   Screen : Keel.Drivers.Reading_Status;
begin
   Board.Initialize;
   Commands.Register_All;
   Motor_Commands.Register;
   Motor_IO.Initialize (Motor);
   Sensor_Bus.Open (Bus);
   Supervisor.Initialize (Meter, Screen);
   Bridges.Prepare;
   Console_Shell.Start ("motor, keel " & Keel.Version & " on "
                        & Board.Name & ", two cores");
   if Motor /= Ok then
      Log.Error ("motor: " & Motor'Image);
   end if;
   if Bus /= Ok or else Meter /= Ok then
      Log.Error ("INA219: " & Bus'Image & " " & Meter'Image
                 & ", so the motor will not arm");
   end if;
   if Screen /= Keel.Drivers.Ok then
      Log.Warn ("display: " & Screen'Image);
   end if;
   if Motor = Ok then
      Motor_Tasks.Start;
   end if;
   loop
      Console_Shell.Poll;
      Keel.Time.Jorvik.Wait_Until (Keel.Time.Jorvik.Clock + 2_000);
   end loop;
end Motor_Speed;
