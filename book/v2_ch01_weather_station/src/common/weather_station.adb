--  SPDX-License-Identifier: Apache-2.0
--  Desk weather station v1: Chapter 15's shell from Volume 1, the
--  sensor bus, and the station's cycle every time round the loop.
with Board;
with Commands;
with Console_Log;     use Console_Log;
with Console_Shell;
with I2C_Commands;
with Keel;            use Keel;
with Sensor_Bus;
with Station;

procedure Weather_Station is
   Stat : Status;
begin
   Board.Initialize;
   Commands.Register_All;
   I2C_Commands.Register;
   Sensor_Bus.Open (Stat);
   Console_Shell.Start ("desk weather station v1, keel " & Keel.Version
                        & " on " & Board.Name & ", "
                        & Sensor_Bus.Name);
   if Stat /= Ok then
      Log.Error ("i2c: " & Stat'Image);
   else
      Station.Initialize;
   end if;
   loop
      Console_Shell.Poll;
      if Sensor_Bus.Is_Open then
         Station.Poll;
      end if;
      Board.Idle;
   end loop;
end Weather_Station;
