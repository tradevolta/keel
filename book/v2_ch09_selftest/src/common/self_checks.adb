--  SPDX-License-Identifier: Apache-2.0
with Board;
with Console_Shell;
with Crash_Store;
with Interfaces;  use Interfaces;
with Keel;        use Keel;
with Keel.FS.CRC;
with Keel.HIL;    use Keel.HIL;
with Keel.Test.TAP;
with Rig_Pins;

package body Self_Checks is
   package TAP is new Keel.Test.TAP (Console_Shell.Put_Line);

   procedure Run is
      R : TAP.Run;
      Level : Boolean;
      Stat : Status;
      Crc_Ok, Led_On, Led_Off, Fast : Boolean;
      T0 : constant Natural := Board.Uptime_Ms;
   begin
      TAP.Start (R, 6);
      --  The check value of CRC-32 over "123456789"
      Crc_Ok := Keel.FS.CRC.CRC32
        ([16#31#, 16#32#, 16#33#, 16#34#, 16#35#, 16#36#, 16#37#,
          16#38#, 16#39#]) = 16#CBF4_3926#;
      TAP.Check (R, Crc_Ok, "crc32 check value");
      TAP.Check (R, Parse_Reply ("ok 42") = (Ok, True, 42),
                 "tester reply parses");
      if Rig_Pins.Has_LED then
         Board.Pin (Rig_Pins.LED, Board.On, Level, Stat);
         Led_On := Stat = Ok and then Level;
         TAP.Check (R, Led_On, "led pin reads high");
         Board.Pin (Rig_Pins.LED, Board.Off, Level, Stat);
         Led_Off := Stat = Ok and then not Level;
         TAP.Check (R, Led_Off, "led pin reads low");
      else
         TAP.Skip (R, "led pin reads high", "no LED pin");
         TAP.Skip (R, "led pin reads low", "no LED pin");
      end if;
      TAP.Check (R, Crash_Store.Log.Count < Crash_Store.Log.Slots,
                 "crash log has a free slot");
      Fast := Board.Uptime_Ms - T0 < 50;
      TAP.Check (R, Fast, "checks took under 50 ms");
      TAP.Finish (R);
   end Run;
end Self_Checks;
