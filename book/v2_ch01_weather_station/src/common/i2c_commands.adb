--  SPDX-License-Identifier: Apache-2.0
with Bus_Registers;
with Console_Shell;   use Console_Shell;
with Keel.Bus.I2C;    use Keel.Bus.I2C;
with Keel.CLI.Words;  use Keel.CLI.Words;
with Keel.Drivers;    use Keel.Drivers;
with Keel.Drivers.VEML7700;
with Keel;
with Sensor_Bus;      use Sensor_Bus;
with Station;         use Station;
with Text;            use Text;

package body I2C_Commands is
   use type Keel.Status;
   package VEML renames Keel.Drivers.VEML7700;
   subtype Presence is Bus_Registers.Presence;

   --  The command's Nth word
   function Arg (Args : Arguments; N : Positive) return String
     renames Keel.CLI.Words.Word;

   --  A hex number of one or two digits, as "77" or "0x77"; -1 if
   --  the word isn't one
   function Hex_Value (S : String) return Integer is
      F : constant Natural :=
        (if S'Length > 2 and then S (S'First .. S'First + 1) = "0x"
         then S'First + 2 else S'First);
      V : Natural := 0;
   begin
      if S'Last - F + 1 not in 1 .. 2 then
         return -1;
      end if;
      for C of S (F .. S'Last) loop
         case C is
            when '0' .. '9' => V := V * 16 + Character'Pos (C) - 48;
            when 'a' .. 'f' => V := V * 16 + Character'Pos (C) - 87;
            when 'A' .. 'F' => V := V * 16 + Character'Pos (C) - 55;
            when others     => return -1;
         end case;
      end loop;
      return V;
   end Hex_Value;

   function Two (N : Natural) return String is
      H : constant String := Hex (N);
   begin
      return (if N < 16 then "0" & H (H'Last)
              else H (H'Last - 1 .. H'Last));
   end Two;

   procedure Scan is
      Found : Presence;
      N     : Natural;
      Stat  : Status;
   begin
      Bus_Registers.Scan (Port, Found, N, Stat);
      if Stat /= Ok then
         Put_Line ("scan stopped: " & Lower (Stat'Image));
      end if;
      Put_Line ("     0  1  2  3  4  5  6  7  8  9  a  b  c  d  e  f");
      for Row in 0 .. 7 loop
         declare
            L : String (1 .. 52) := [others => ' '];
         begin
            L (1 .. 3) := Two (Row * 16) & ":";
            for Col in 0 .. 15 loop
               declare
                  A : constant Natural := Row * 16 + Col;
                  At_Col : constant Positive := 5 + Col * 3;
               begin
                  L (At_Col .. At_Col + 1) :=
                    (if A not in 16#08# .. 16#77# then "  "
                     elsif Found (Device_Address (A)) then Two (A)
                     else "--");
               end;
            end loop;
            Put_Line (L);
         end;
      end loop;
      Put_Line (Image (N) & " found");
   end Scan;

   --  i2c read AA RR [N] / i2c write AA RR BB...
   procedure Registers (Args : Arguments; Reading : Boolean) is
      A : constant Integer :=
        (if Count (Args) >= 4 then Hex_Value (Arg (Args, 3))
         else -1);
      R : constant Integer :=
        (if Count (Args) >= 4 then Hex_Value (Arg (Args, 4))
         else -1);
      Stat : Status;
   begin
      if A not in 16#08# .. 16#77# or else R < 0 then
         Show_Usage ("i2c");
         return;
      end if;
      if Reading then
         declare
            N : constant Integer :=
              (if Count (Args) = 5
               then Integer'Value (Arg (Args, 5))
               elsif Count (Args) = 4 then 1 else 0);
         begin
            if N not in 1 .. 16 then
               Show_Usage ("i2c");
               return;
            end if;
            declare
               Data : Byte_Array (1 .. N);
               Line : String (1 .. 3 * N);
            begin
               Bus_Registers.Read
                 (Port, Device_Address (A), Byte (R), Data, Stat);
               if Stat /= Ok then
                  Put_Line ("i2c: " & Lower (Stat'Image));
                  return;
               end if;
               for I in Data'Range loop
                  Line (3 * I - 2 .. 3 * I) :=
                    " " & Two (Natural (Data (I)));
               end loop;
               Put_Line (Two (A) & " " & Two (R) & ":" & Line);
            end;
         end;
      else
         declare
            N    : constant Natural := Count (Args) - 4;
            Data : Byte_Array (1 .. Integer'Max (N, 1));
         begin
            if N not in 1 .. 16 then
               Show_Usage ("i2c");
               return;
            end if;
            for I in 1 .. N loop
               declare
                  V : constant Integer :=
                    Hex_Value (Arg (Args, 4 + I));
               begin
                  if V < 0 then
                     Show_Usage ("i2c");
                     return;
                  end if;
                  Data (I) := Byte (V);
               end;
            end loop;
            Bus_Registers.Write
              (Port, Device_Address (A), Byte (R), Data, Stat);
            Put_Line ("i2c: " & Lower (Stat'Image));
         end;
      end if;
   exception
      when Constraint_Error =>
         Show_Usage ("i2c");
   end Registers;

   procedure Clear_Bus is
      Result : Clear_Result;
      Clocks : Natural;
   begin
      Recover (Result, Clocks);
      Put_Line ("bus clear: " & Lower (Result'Image) & " after "
                & Image (Clocks) & " clocks");
      Station.Restart;
   end Clear_Bus;

   --  Leave a BME280 read of its chip id, 0x60 = 2#0110_0000#, after
   --  three bits: the fourth is a 0, so the sensor holds SDA low
   procedure Fault is
      Id   : Byte;
      Stat : Status;
      Done : Keel.Status;
   begin
      Bus_Registers.Read_8 (Port, 16#77#, 16#D0#, Id, Stat);
      if Stat /= Ok then
         Put_Line ("fault: no BME280 at 0x77 (" & Lower (Stat'Image)
                   & ")");
         return;
      end if;
      Abandon (16#77#, 3, Done);
      if Done /= Keel.Ok then
         Put_Line ("fault: " & Lower (Done'Image));
         return;
      end if;
      --  The register pointer still says 0xD0: a plain read restarts
      --  there, which is what Abandon does by hand
      Put_Line ("read of 0x77 left after 3 data bits; "
                & "try sensors, then i2c recover");
   end Fault;

   --  i2c scan | read AA RR [N] | write AA RR BB.. | recover | fault
   --  | stats
   procedure I2C (Args : Arguments) is
      Sub : constant String :=
        (if Count (Args) >= 2 then Arg (Args, 2) else "stats");
   begin
      if Sub = "scan" and then Count (Args) = 2 then
         Scan;
      elsif Sub = "read" then
         Registers (Args, Reading => True);
      elsif Sub = "write" then
         Registers (Args, Reading => False);
      elsif Sub = "recover" and then Count (Args) = 2 then
         Clear_Bus;
      elsif Sub = "fault" and then Count (Args) = 2 then
         Fault;
      elsif Sub = "stats" and then Count (Args) <= 2 then
         Put_Line (Sensor_Bus.Name);
         Put_Line (Sensor_Bus.Timing);
         Put_Line (Sensor_Bus.Counts);
         Put_Line ("station recoveries " & Image (Station.Recoveries));
      else
         Show_Usage ("i2c");
      end if;
   end I2C;

   function Status_Of (P : Part) return String is
     (Lower (P'Image) & " " & Hex (Natural (State (P).Address)) & ": "
      & (if State (P).Status = Ok then ""
         else Lower (State (P).Status'Image)
              & (if State (P).Bus /= Ok
                 then " (" & Lower (State (P).Bus'Image) & ")"
                 else "")));

   Gain_Names : constant array (VEML.Gain_Step)
     of String (1 .. 3) := ["1/8", "1/4", "1  ", "2  "];

   --  sensors
   procedure Sensors (Args : Arguments) is
      R : constant Readings := Last;
   begin
      if Count (Args) /= 1 then
         Show_Usage ("sensors");
         return;
      end if;
      Put_Line (Status_Of (Station.BME280)
                & (if State (Station.BME280).Status = Ok
                   then Fixed (R.Air.Centi_C, 2) & " C, "
                        & Fixed (R.Air.Pascals, 2) & " hPa, "
                        & Fixed (R.Air.Centi_RH, 2) & " %RH"
                   else ""));
      Put_Line (Status_Of (Station.SHT40)
                & (if State (Station.SHT40).Status = Ok
                   then Fixed (R.SHT_C, 2) & " C, "
                        & Fixed (R.SHT_RH, 2) & " %RH"
                   else ""));
      Put_Line (Status_Of (Station.VEML7700)
                & (if State (Station.VEML7700).Status = Ok
                   then Fixed (Integer (Long_Long_Integer'Min
                                     (R.Milli_Lux, 2**31 - 1)), 3)
                        & " lx ("
                        & Image (R.Counts) & " counts, gain "
                        & Gain_Names (R.Gain) (1 .. (if R.Gain <= 2
                                                     then 3 else 1))
                        & ", "
                        & Image (VEML.Integration_Ms
                                   (R.IT))
                        & " ms)"
                   else ""));
      Put_Line (Status_Of (Station.OLED)
                & (if State (Station.OLED).Status = Ok then "128x64"
                   else ""));
      Put_Line ("cycle " & Image (R.Cycles) & ", "
                & Image (R.Took_Ms) & " ms");
   end Sensors;

   procedure Register is
      procedure Add (Name, Usage : String; Run : not null Handler) is
         Stat : Keel.Status;
      begin
         Console_Shell.Register (Name, Usage, Run, Stat);
         pragma Assert (Stat = Keel.Ok);
      end Add;
   begin
      Add ("sensors", "sensors", Sensors'Access);
      Add ("i2c", "i2c [scan|read AA RR [N]|write AA RR BB..|recover"
           & "|fault|stats]", I2C'Access);
   end Register;
end I2C_Commands;
