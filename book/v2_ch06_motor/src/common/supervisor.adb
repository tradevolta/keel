--  SPDX-License-Identifier: Apache-2.0
with Board;
with Bus_Registers;
with Current_Limit;
with Keel.Control.PID;
with Keel.Drivers.INA219;
with Keel.Drivers.SSD1306;
with Motor_Control; use Motor_Control;
with Motor_IO;
with Sensor_Bus;
with Step_Plot;

package body Supervisor is
   use type Keel.Status;
   use type Keel.Control.Wide;

   package Meter is new Keel.Drivers.INA219
     (Sensor_Bus.Handle, Bus_Registers.Read_Word,
      Bus_Registers.Write_Word);
   package Screen is new Keel.Drivers.SSD1306 (Sensor_Bus.Signature);

   --  Adafruit's breakout: a 0.1 ohm shunt; 100 uA a count
   Shunt : constant := 100;
   LSB : constant := 100;

   Display : Screen.Device;
   Picture : Screen.Frame;
   Shown : Screen.Page := 0;
   Rule : Current_Limit.State;
   Have_Pic : Boolean := False;

   --  Read by the console
   protected Readings
     with Priority => 20
   is
      procedure Set (mA : Integer; Sent : Boolean);
      function Current return Integer;
      function Sent return Natural;
   private
      Last : Integer := 0;
      Count : Natural := 0;
   end Readings;

   protected body Readings is
      procedure Set (mA : Integer; Sent : Boolean) is
      begin
         Last := mA;
         if Sent then
            Count := Count + 1;
         end if;
      end Set;

      function Current return Integer is (Last);
      function Sent return Natural is (Count);
   end Readings;

   function Milliamps return Integer is (Readings.Current);
   function Frames return Natural is (Readings.Sent);

   procedure Initialize
     (Meter : out Keel.Status;
      Screen : out Keel.Drivers.Reading_Status)
   is
   begin
      Supervisor.Meter.Calibrate
        (Sensor_Bus.Port, Supervisor.Meter.Calibration_For (LSB, Shunt),
         Meter);
      Supervisor.Screen.Initialize (Display, Sensor_Bus.Port, Screen);
   end Initialize;

   --  The picture, from the recorder: oldest sample on the left
   procedure Draw (mA : Integer) is
      T : Step_Plot.Trace (0 .. History - 1);
      P : Step_Plot.Pages;
      N : constant Natural := Natural'Min (Recorder.Count, History);
      L : constant Sample := Recorder.Latest;
   begin
      for I in T'Range loop
         if I >= History - N then
            declare
               S : constant Sample := Recorder.Get (History - 1 - I);
            begin
               T (I) := (Integer (S.Target), Integer (S.Speed));
            end;
         end if;
      end loop;
      Step_Plot.Draw
        (P, T,
         (case Guard.Tripped is
            when None => Step_Plot.Header
                           (Integer (L.Target), Integer (L.Speed)),
            when others => Guard.Tripped'Image),
         Step_Plot.Footer (mA, L.Duty * 100 / Motor_IO.Full));
      for Pg in Screen.Page loop
         for X in Screen.Column loop
            Picture (Pg, X) := P (Pg, X);
         end loop;
      end loop;
      Have_Pic := True;
   end Draw;

   procedure Supervisor_Job is
      uA : Integer;
      Stat : Keel.Status;
      Code, Millivolts : Natural;
      Sent : Keel.Drivers.Reading_Status;
      mA : Integer;
   begin
      --  The current; a failed read counts as a trip-level one
      Meter.Read_Current (Sensor_Bus.Port, LSB, uA, Stat);
      mA := (if Stat = Keel.Ok then uA / 1_000 else Trip_mA);
      if Guard.Tripped = None and then Rule.Trip then
         Rule := (others => <>);
      end if;
      Current_Limit.Next
        (Rule, Integer'Max (-100_000, Integer'Min (100_000, mA)),
         Motor_IO.Full, Limit_mA, Trip_mA);
      Guard.Set_Limit (Keel.Control.PID.Limit (Rule.Max));
      if Rule.Trip then
         Guard.Trip
           (if Stat = Keel.Ok then Over_Current else No_Current);
      end if;

      --  The pot, 0 to 4095, as 0 to Max_Target
      if Console_Orders.Get.Use_Pot then
         Board.Read_ADC (0, Code, Millivolts, Stat);
         if Stat = Keel.Ok then
            Console_Orders.Set_Target
              (Deci_RPM (Code * Integer (Max_Target) / 4_095));
         end if;
      end if;

      --  One page of the screen; a new picture every eight
      if Shown = 0 then
         Draw (mA);
      end if;
      if Have_Pic then
         Screen.Flush_Page
           (Display, Sensor_Bus.Port, Picture, Shown, Sent);
      end if;
      Readings.Set (mA, Shown = Screen.Page'Last);
      Shown := (if Shown = Screen.Page'Last then 0 else Shown + 1);
   end Supervisor_Job;
end Supervisor;
