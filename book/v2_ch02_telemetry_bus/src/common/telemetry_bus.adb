--  SPDX-License-Identifier: Apache-2.0
--  Two-node telemetry bus: Chapter 15's shell from Volume 1,
--  Chapter 1's weather station, and a node on the CAN bus at
--  125 kbit/s, each moved on a step every time round the loop.
with Board;
with Can_Commands;
with Can_Port;
with Commands;
with Console_Log;     use Console_Log;
with Console_Shell;
with I2C_Commands;
with Keel;            use Keel;
with Keel.Bus.CAN;
with Node;
with Sensor_Bus;
with Station;

procedure Telemetry_Bus is
   Stat : Status;
   CAN  : Status;
begin
   Board.Initialize;
   Commands.Register_All;
   I2C_Commands.Register;
   Can_Commands.Register;
   Sensor_Bus.Open (Stat);
   Can_Port.Open (125_000, Keel.Bus.CAN.Normal, CAN);
   Console_Shell.Start ("telemetry bus, keel " & Keel.Version & " on "
                        & Board.Name & ", " & Can_Port.Name);
   if Stat /= Ok then
      Log.Error ("i2c: " & Stat'Image);
   else
      Station.Initialize;
   end if;
   if CAN /= Ok then
      Log.Error ("can: " & CAN'Image);
   end if;
   loop
      Console_Shell.Poll;
      if Sensor_Bus.Is_Open then
         Station.Poll;
      end if;
      Node.Poll;
      Board.Idle;
   end loop;
end Telemetry_Bus;
