--  SPDX-License-Identifier: Apache-2.0
with Keel.Bus.I2C;              use Keel.Bus.I2C;
with Keel.Bus.I2C.Fake;
with Keel.Drivers;              use Keel.Drivers;
with Keel.Drivers.BME280;
with Keel.Drivers.BME280.I2C;
with Keel.Exec.Jorvik.Periodic;
with Keel.Sync.Double_Buffer;
with Keel.Sync.Jorvik.Double_Buffer;
with Keel.Time.Jorvik;
with System;

package body Rig is
   use type Keel.Time.Time;
   use type Keel.Time.Time_Span;

   ---------------------
   -- The helper task --
   ---------------------

   protected Orders is
      procedure Post (Target : Natural; Millis : Natural);
      entry Take (Target : out Natural; Millis : out Natural);
   private
      Pending : Boolean := False;
      T, M    : Natural := 0;
   end Orders;

   protected body Orders is
      procedure Post (Target : Natural; Millis : Natural) is
      begin
         T := Target;
         M := Millis;
         Pending := True;
      end Post;

      entry Take (Target : out Natural; Millis : out Natural)
        when Pending is
      begin
         Target := T;
         Millis := M;
         Pending := False;
      end Take;
   end Orders;

   task Helper with Priority => System.Default_Priority;

   task body Helper is
      Target, Millis : Natural;
   begin
      loop
         Orders.Take (Target, Millis);
         Keel.Time.Jorvik.Wait_Until
           (Keel.Time.Jorvik.Clock + Keel.Time.Milliseconds (Millis));
         if Target = 1 then
            Keel.Sync.Jorvik.Signal (Plain);
         else
            Keel.Sync.Jorvik.Signal (Timed);
         end if;
      end loop;
   end Helper;

   procedure Signal_After (Target : Natural; Millis : Natural) is
   begin
      Orders.Post (Target, Millis);
   end Signal_After;

   ---------------------
   -- Periodic jobs   --
   ---------------------

   Grid : constant := 20_000;   --  20 ms

   protected type Marks is
      procedure Note (T, Origin : Keel.Time.Time);
      function Worst return Keel.Time.Time_Span;
   private
      First : Keel.Time.Time := 0;
      Max   : Keel.Time.Time_Span := 0;
      Seen  : Boolean := False;
   end Marks;

   protected body Marks is
      procedure Note (T, Origin : Keel.Time.Time) is
         pragma Unreferenced (Origin);
         Off : Keel.Time.Time_Span;
      begin
         if not Seen then
            First := T;
            Seen := True;
         end if;
         Off := Keel.Time.Time_Span ((T - First) mod Grid);
         --  Distance to the nearest line of the grid
         Off := Keel.Time.Time_Span'Min (Off, Grid - Off);
         Max := Keel.Time.Time_Span'Max (Max, Off);
      end Note;

      function Worst return Keel.Time.Time_Span is (Max);
   end Marks;

   Fast_Marks, Slow_Marks : Marks;

   procedure Fast_Job is
   begin
      Fast_Marks.Note (Keel.Time.Jorvik.Clock, 0);
   end Fast_Job;

   procedure Slow_Job is
   begin
      Slow_Marks.Note (Keel.Time.Jorvik.Clock, 0);
      Keel.Time.Jorvik.Wait_Until
        (Keel.Time.Jorvik.Clock + Keel.Time.Milliseconds (50));
   end Slow_Job;

   package Fast is new Keel.Exec.Jorvik.Periodic
     (Period => Grid, Job => Fast_Job);
   package Slow is new Keel.Exec.Jorvik.Periodic
     (Period => Grid, Job => Slow_Job);

   task Fast_Task with Priority => System.Default_Priority + 1;
   task body Fast_Task is
   begin
      Fast.Run;
   end Fast_Task;

   task Slow_Task with Priority => System.Default_Priority;
   task body Slow_Task is
   begin
      Slow.Run;
   end Slow_Task;

   procedure Start_Jobs is
   begin
      Fast.Start;
      Slow.Start;
   end Start_Jobs;

   function Fast_Stats return Keel.Exec.Jorvik.Statistics is
     (Fast.Statistics);
   function Slow_Stats return Keel.Exec.Jorvik.Statistics is
     (Slow.Statistics);
   function Fast_Jitter return Keel.Time.Time_Span is (Fast_Marks.Worst);
   function Slow_Jitter return Keel.Time.Time_Span is (Slow_Marks.Worst);

   ---------------------
   -- Double buffer   --
   ---------------------

   type Sample is record
      A, B, C, D : Integer := 0;
   end record;

   package Buffer is new Keel.Sync.Jorvik.Double_Buffer (Sample);

   protected Tally is
      procedure Torn;
      procedure Out_Of_Order;
      procedure Seen (N : Integer);
      procedure Swapped (Yes : Boolean);
      function Get return Buffer_Report;
   private
      R    : Buffer_Report := (others => 0);
      Last : Integer := 0;
   end Tally;

   protected body Tally is
      procedure Torn is
      begin
         R.Torn := R.Torn + 1;
      end Torn;
      procedure Out_Of_Order is
      begin
         R.Out_Of_Order := R.Out_Of_Order + 1;
      end Out_Of_Order;
      procedure Seen (N : Integer) is
      begin
         R.Seen := R.Seen + 1;
         if N <= Last then
            R.Out_Of_Order := R.Out_Of_Order + 1;
         end if;
         Last := N;
      end Seen;
      procedure Swapped (Yes : Boolean) is
      begin
         if Yes then
            R.Swapped := R.Swapped + 1;
         else
            R.Refused := R.Refused + 1;
         end if;
      end Swapped;
      function Get return Buffer_Report is (R);
   end Tally;

   Sequence : Integer := 0;

   procedure Write_Job is
      P  : constant Buffer.Element_Access := Buffer.Claim;
      Ok : Boolean;
   begin
      Sequence := Sequence + 1;
      --  Fill it a field at a time, with time to be caught at it
      P.A := Sequence;
      P.B := Sequence;
      Keel.Time.Jorvik.Wait_Until
        (Keel.Time.Jorvik.Clock + Keel.Time.Microseconds (300));
      P.C := Sequence;
      P.D := Sequence;
      Buffer.Publish (Ok);
      Tally.Swapped (Ok);
   end Write_Job;

   --  The reader holds the front for 2.5 ms, a bit longer than a
   --  period of the writer, and checks it didn't change meanwhile
   procedure Read_Job is
      P   : Buffer.Element_Access;
      Got : Boolean;
   begin
      Buffer.Acquire (P, Got);
      if Got then
         declare
            Copy : constant Sample := P.all;
         begin
            Tally.Seen (Copy.A);
            if Copy.B /= Copy.A or else Copy.C /= Copy.A
              or else Copy.D /= Copy.A
            then
               Tally.Torn;
            end if;
            Keel.Time.Jorvik.Wait_Until
              (Keel.Time.Jorvik.Clock + Keel.Time.Microseconds (2_500));
            if P.all /= Copy then
               Tally.Torn;
            end if;
         end;
         Buffer.Release;
      end if;
   end Read_Job;

   package Writer is new Keel.Exec.Jorvik.Periodic
     (Period => 2_000, Job => Write_Job);
   package Reader is new Keel.Exec.Jorvik.Periodic
     (Period => 5_000, Phase => 1_000, Job => Read_Job);

   task Writer_Task with Priority => System.Default_Priority + 1;
   task body Writer_Task is
   begin
      Writer.Run;
   end Writer_Task;

   task Reader_Task with Priority => System.Default_Priority;
   task body Reader_Task is
   begin
      Reader.Run;
   end Reader_Task;

   procedure Start_Buffer is
   begin
      Writer.Start;
      Reader.Start;
   end Start_Buffer;

   function Buffer_Result return Buffer_Report is (Tally.Get);
   function Buffer_Rules_Hold return Boolean is
     (Keel.Sync.Double_Buffer.Consistent (Buffer.Counts));

   ---------------------
   -- The sensor      --
   ---------------------

   package Fake renames Keel.Bus.I2C.Fake;
   package Weather is new Keel.Drivers.BME280.I2C (Fake.Signature);
   package KB renames Keel.Drivers.BME280;

   --  A calibration made up for the test, as in i2c_host
   Cal : constant KB.Calibration :=
     (T1 => 27_000, T2 => 26_000, T3 => 50,
      P1 => 36_000, P2 => -10_000, P3 => 3_000, P4 => 5_000,
      P5 => -100, P6 => -7, P7 => 10_000, P8 => -10_000, P9 => 5_000,
      H1 => 75, H2 => 360, H3 => 0, H4 => 320, H5 => 50, H6 => 30);

   function Lo (V : Integer) return Byte is
     (Byte ((if V < 0 then V + 65_536 else V) mod 256));
   function Hi (V : Integer) return Byte is
     (Byte ((if V < 0 then V + 65_536 else V) / 256));

   Bus   : Fake.Controller;
   Chip  : Weather.Device;
   Reads : Natural := 0;
   Good  : Natural := 0;
   Last  : KB.Reading;

   protected Sensor_Book is
      procedure Add (Ok : Boolean; R : KB.Reading);
      function Get return Sensor_Report;
   private
      N, G : Natural := 0;
      L    : KB.Reading;
   end Sensor_Book;

   protected body Sensor_Book is
      procedure Add (Ok : Boolean; R : KB.Reading) is
      begin
         N := N + 1;
         if Ok then
            G := G + 1;
            L := R;
         end if;
      end Add;
      function Get return Sensor_Report is
        (Reads => N, Good => G, Centi_C => Integer (L.Centi_C),
         Pascals => Integer (L.Pascals));
   end Sensor_Book;

   --  What the task does every 100 ms: start a measurement, wait
   --  for it with the seam's clock, and collect it
   procedure Sensor_Job is
      Stat : Reading_Status;
      R    : KB.Reading;
   begin
      Weather.Start (Chip, Bus, Stat);
      Keel.Time.Jorvik.Wait_Until
        (Keel.Time.Jorvik.Clock + Keel.Time.Milliseconds (12));
      if Stat = Ok then
         Weather.Collect (Chip, Bus, R, Stat);
      end if;
      Sensor_Book.Add (Stat = Ok, R);
   end Sensor_Job;

   package Sensor is new Keel.Exec.Jorvik.Periodic
     (Period => 100_000, Job => Sensor_Job);

   task Sensor_Task with Priority => System.Default_Priority;
   task body Sensor_Task is
   begin
      Sensor.Run;
   end Sensor_Task;

   procedure Start_Sensor is
      Stat : Reading_Status;
   begin
      Fake.Open (Bus, 400_000);
      Fake.Attach_Registers (16#77#);
      Fake.Poke (16#77#, 16#D0#, [16#60#]);
      Fake.Poke (16#77#, 16#88#,
        [Lo (Cal.T1), Hi (Cal.T1), Lo (Cal.T2), Hi (Cal.T2),
         Lo (Cal.T3), Hi (Cal.T3), Lo (Cal.P1), Hi (Cal.P1),
         Lo (Cal.P2), Hi (Cal.P2), Lo (Cal.P3), Hi (Cal.P3),
         Lo (Cal.P4), Hi (Cal.P4), Lo (Cal.P5), Hi (Cal.P5),
         Lo (Cal.P6), Hi (Cal.P6), Lo (Cal.P7), Hi (Cal.P7),
         Lo (Cal.P8), Hi (Cal.P8), Lo (Cal.P9), Hi (Cal.P9),
         0, Byte (Cal.H1)]);
      Fake.Poke (16#77#, 16#E1#,
        [Lo (Cal.H2), Hi (Cal.H2), Byte (Cal.H3),
         Byte (Cal.H4 mod 4_096 / 16),
         Byte (Cal.H5 mod 16 * 16 + Cal.H4 mod 16),
         Byte (Cal.H5 mod 4_096 / 16), Byte (Cal.H6)]);
      --  A raw reading: about 20 C and 100 kPa, as in the register
      --  file the driver reads it from
      Fake.Poke (16#77#, 16#F7#,
        [16#65#, 16#5A#, 16#C0#, 16#7E#, 16#ED#, 16#00#,
         16#80#, 16#00#]);
      Weather.Initialize (Chip, Bus, Stat);
      pragma Assert (Stat = Ok);
      Sensor.Start;
   end Start_Sensor;

   function Sensor_Result return Sensor_Report is (Sensor_Book.Get);

   procedure Read_Directly (Centi_C, Pascals : out Integer) is
      Stat : Reading_Status;
      R    : KB.Reading;
      Own  : Weather.Device;
   begin
      Weather.Initialize (Own, Bus, Stat);
      Weather.Start (Own, Bus, Stat);
      Weather.Collect (Own, Bus, R, Stat);
      Centi_C := Integer (R.Centi_C);
      Pascals := Integer (R.Pascals);
   end Read_Directly;
end Rig;
