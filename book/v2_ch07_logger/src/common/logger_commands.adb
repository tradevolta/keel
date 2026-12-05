--  SPDX-License-Identifier: Apache-2.0
with Calibration;
with Console_Shell; use Console_Shell;
with Keel;
with Keel.Bus.I2C; use type Keel.Bus.I2C.Status;
with Keel.CLI.Words; use Keel.CLI.Words;
with Keel.FS;
with Keel.RTC;
with Logger;
with Settings;
with Sink;
with Text; use Text;
with Wall_Clock;

package body Logger_Commands is
   use type Keel.Status;

   function Arg (Args : Arguments; N : Positive) return String
     renames Keel.CLI.Words.Word;

   procedure Number (S : String; N : out Integer; OK : out Boolean) is
      V : Keel.CLI.Words.Number;
   begin
      To_Number (S, V, OK);
      N := (if OK then V else 0);
   end Number;

   --  kv [set KEY N|del KEY]
   procedure KV (Args : Arguments) is
      N : Integer;
      OK : Boolean;
      R : Keel.FS.Result;
   begin
      if Count (Args) = 1 then
         Settings.Show;
         Put_Line (Settings.Summary);
      elsif Count (Args) = 4 and then Arg (Args, 2) = "set" then
         Number (Arg (Args, 4), N, OK);
         if not OK or else N < 0 then
            Show_Usage ("kv");
            return;
         end if;
         Settings.Put (Arg (Args, 3), N, R);
         Put_Line (Lower (R'Image));
      elsif Count (Args) = 3 and then Arg (Args, 2) = "del" then
         Settings.Remove (Arg (Args, 3), R);
         Put_Line (Lower (R'Image));
      else
         Show_Usage ("kv");
      end if;
   end KV;

   --  cal [c|pa|rh N]
   procedure Cal (Args : Arguments) is
      O : Calibration.Offsets := Calibration.Current;
      N : Integer;
      OK : Boolean;
      S : Keel.Bus.I2C.Status;
   begin
      if Count (Args) = 3 then
         Number (Arg (Args, 3), N, OK);
         if OK and then Arg (Args, 2) = "c" then
            O.Centi_C := N;
         elsif OK and then Arg (Args, 2) = "pa" then
            O.Pascals := N;
         elsif OK and then Arg (Args, 2) = "rh" then
            O.Centi_RH := N;
         else
            Show_Usage ("cal");
            return;
         end if;
         Calibration.Save (O, S);
         if S /= Keel.Bus.I2C.Ok then
            Put_Line ("eeprom: " & Lower (S'Image));
         end if;
      elsif Count (Args) /= 1 then
         Show_Usage ("cal");
         return;
      end if;
      O := Calibration.Current;
      Put_Line ("offsets: " & Fixed (O.Centi_C, 2) & " C, "
                & Fixed (O.Pascals, 2) & " hPa, "
                & Fixed (O.Centi_RH, 2) & " %RH");
      Put_Line (Calibration.Copies);
   end Cal;

   --  sd [ls|cat NAME]
   procedure SD (Args : Arguments) is
   begin
      if Count (Args) = 1 then
         Put_Line (Sink.Name);
         Put_Line (Sink.Describe);
      elsif Count (Args) = 2 and then Arg (Args, 2) = "ls" then
         Sink.List;
      elsif Count (Args) = 3 and then Arg (Args, 2) = "cat" then
         Sink.Show (Arg (Args, 3));
      else
         Show_Usage ("sd");
      end if;
   end SD;

   --  "2026-12-04" and "10:30:00" as a date and time; Valid False if
   --  they aren't
   procedure Parse
     (Day, Time : String; T : out Keel.RTC.Date_Time;
      Valid : out Boolean)
   is
      function Field (S : String; From, Width : Positive) return Integer
      is
         V : Natural := 0;
      begin
         for C of S (S'First + From - 1 .. S'First + From + Width - 2)
         loop
            if C not in '0' .. '9' then
               return -1;
            end if;
            V := V * 10 + Character'Pos (C) - 48;
         end loop;
         return V;
      end Field;
      Y, Mo, D, H, Mi, S : Integer;
   begin
      T := (others => <>);
      Valid := False;
      if Day'Length /= 10 or else Time'Length /= 8 then
         return;
      end if;
      Y := Field (Day, 1, 4);
      Mo := Field (Day, 6, 2);
      D := Field (Day, 9, 2);
      H := Field (Time, 1, 2);
      Mi := Field (Time, 4, 2);
      S := Field (Time, 7, 2);
      if Y not in 1970 .. 2369 or else Mo not in 1 .. 12
        or else D not in 1 .. 31 or else H not in 0 .. 23
        or else Mi not in 0 .. 59 or else S not in 0 .. 59
      then
         return;
      end if;
      T := (Year => Y, Month => Mo, Day => D, Hour => H, Minute => Mi,
            Second => S, Milli => 0);
      Valid := Keel.RTC.Valid (T);
   end Parse;

   --  logger [period N|time YYYY-MM-DD HH:MM:SS]
   procedure Log_Command (Args : Arguments) is
      N : Integer;
      OK : Boolean;
      T : Keel.RTC.Date_Time;
      S : Keel.Status;
   begin
      if Count (Args) = 3 and then Arg (Args, 2) = "period" then
         Number (Arg (Args, 3), N, OK);
         if not OK or else N not in Logger.Seconds then
            Show_Usage ("logger");
            return;
         end if;
         Logger.Set_Period (N, OK);
         if not OK then
            Put_Line ("not saved: the settings aren't mounted");
         end if;
      elsif Count (Args) = 4 and then Arg (Args, 2) = "time" then
         Parse (Arg (Args, 3), Arg (Args, 4), T, OK);
         if not OK then
            Show_Usage ("logger");
            return;
         end if;
         Wall_Clock.Set (T, S);
         if S /= Keel.Ok then
            Put_Line ("no clock on this board");
         end if;
      elsif Count (Args) /= 1 then
         Show_Usage ("logger");
         return;
      end if;
      Put_Line ("file " & Logger.File_Name & ", every "
                & Image (Logger.Period) & " s, boot "
                & Image (Logger.Boot) & ", lines "
                & Image (Logger.Lines) & ", failures "
                & Image (Logger.Failures + Sink.Failures));
   end Log_Command;

   procedure Register is
      procedure Add
        (Name, Usage : String; Run : not null Handler)
      is
         Stat : Keel.Status;
      begin
         Console_Shell.Register (Name, Usage, Run, Stat);
         pragma Assert (Stat = Keel.Ok);
      end Add;
   begin
      Add ("kv", "kv [set KEY N|del KEY]", KV'Access);
      Add ("cal", "cal [c|pa|rh N], hundredths or pascals", Cal'Access);
      Add ("sd", "sd [ls|cat NAME]", SD'Access);
      Add ("logger", "logger [period N|time YYYY-MM-DD HH:MM:SS]",
           Log_Command'Access);
   end Register;
end Logger_Commands;
