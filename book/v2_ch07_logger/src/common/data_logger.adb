--  SPDX-License-Identifier: Apache-2.0
--  Black-box data logger: Chapter 1's station, its readings as CSV
--  lines in hourly files, settings in flash, calibration in EEPROM,
--  and keelsh beside it, all in one loop.
with Board;
with Calibration;
with Commands;
with Console_Log; use Console_Log;
with Console_Shell;
with I2C_Commands;
with Keel; use Keel;
with Keel.Bus.I2C; use type Keel.Bus.I2C.Status;
with Keel.FS; use type Keel.FS.Result;
with Logger;
with Logger_Commands;
with Sensor_Bus;
with Settings;
with Sink;
with Station;

procedure Data_Logger is
   Stat : Status;
   Mounted : Keel.FS.Result;
   Bus : Keel.Bus.I2C.Status;
begin
   Board.Initialize;
   Commands.Register_All;
   I2C_Commands.Register;
   Logger_Commands.Register;
   Sensor_Bus.Open (Stat);
   Console_Shell.Start ("black-box data logger, keel " & Keel.Version
                        & " on " & Board.Name & ", " & Sink.Name);
   Settings.Mount (Mounted);
   if Mounted /= Keel.FS.Ok then
      Log.Error ("settings: " & Mounted'Image);
   end if;
   if Stat /= Ok then
      Log.Error ("i2c: " & Stat'Image);
   else
      Station.Initialize;
      Calibration.Load (Bus);
      if Bus /= Keel.Bus.I2C.Ok then
         Log.Warn ("eeprom: " & Bus'Image);
      end if;
   end if;
   Sink.Open (Stat);
   if Stat /= Ok then
      Log.Warn ("sd: " & Stat'Image & ", " & Sink.Describe);
   end if;
   Logger.Start;
   loop
      Console_Shell.Poll;
      if Sensor_Bus.Is_Open then
         Station.Poll;
      end if;
      Logger.Poll;
      Board.Idle;
   end loop;
end Data_Logger;
