--  SPDX-License-Identifier: Apache-2.0
--  The second Pico as an I2C target at 0x30, on the same pins as
--  the station's controller: GP4 (pin 6) to the station's GP4, GP5
--  (pin 7) to its GP5, and the grounds joined. The pull-ups come
--  from the sensor breakouts on the chain.

--  Its 256 registers: 0x00 holds 0x4B, "K"; 0x01 the layout's
--  version, 1; 0x10 to 0x13 the uptime in milliseconds, least
--  significant first; 0x20 to 0x3F are free for the controller to
--  write and read back. The shell's "target" command shows the
--  traffic and the registers.

with Board;
with Commands;
with Console_Shell;
with Keel;
with Target_Command;

procedure I2C_Target is
begin
   Board.Initialize;
   Commands.Register_All;
   Target_Command.Start;
   Console_Shell.Start ("i2c target, keel " & Keel.Version & " on "
                        & Board.Name & ", address "
                        & Commands.Hex
                            (Natural (Target_Command.Own_Address)));
   loop
      Console_Shell.Poll;
      Target_Command.Update;
   end loop;
end I2C_Target;
