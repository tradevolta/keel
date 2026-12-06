--  SPDX-License-Identifier: Apache-2.0
--  A sensor logger: every 10 s, read a BME280 on I2C0 (SDA GP4, SCL
--  GP5), stamp the reading with the date and time from the always-on
--  timer, append it to LOG.CSV on a microSD card on SPI1 (SCK GP10,
--  MOSI GP11, MISO GP12, CS GP17), and blink the LED on GP15. The file
--  gets the right modification time too. Set First to the time now.
with Interfaces;           use Interfaces;
with Keel;                 use type Keel.Status;
with Keel.Bus.I2C;         use Keel.Bus.I2C;
with Keel.Bus.I2C.RP2350;  use Keel.Bus.I2C.RP2350;
with Keel.Bus.SPI;
with Keel.Bus.SPI.RP2350;
with Keel.Clock.RP2350;
with Keel.Drivers;         use Keel.Drivers;
with Keel.Drivers.BME280;  use Keel.Drivers.BME280;
with Keel.Drivers.BME280.I2C;
with Keel.FS;              use Keel.FS;
with Keel.FS.Block_Device;
with Keel.FS.Dates;
with Keel.FS.FAT;
with Keel.FS.SD_SPI;
with Keel.GPIO;            use Keel.GPIO;
with Keel.GPIO.RP2350;
with Keel.RTC;             use Keel.RTC;
with Keel.RTC.RP2350;
with Keel.Time;            use Keel.Time;
with Keel.Time.Bare;
with Keel.Trace;

procedure Sensor_Logger is
   package AON renames Keel.RTC.RP2350;
   package SPI renames Keel.Bus.SPI.RP2350;

   First : constant Date_Time :=
     (Year => 2026, Month => 12, Day => 6, Hour => 9, others => 0);

   --  The sensor
   package Port is new Controller_Signature
     (Controller, Keel.Bus.I2C.RP2350.Write, Keel.Bus.I2C.RP2350.Read,
      Keel.Bus.I2C.RP2350.Write_Read);
   package BME is new Keel.Drivers.BME280.I2C (Port);

   --  The card: SPI device, SD protocol, block device, FAT
   Card_Bus : SPI.Device (SPI.SPI1, CS => 17);
   package Link is new Keel.Bus.SPI.Device_Signature
     (SPI.Device, SPI.Acquire, SPI.Release, SPI.Write, SPI.Exchange,
      SPI.Start_Stream, SPI.Finish_Stream);
   package Timer is new Keel.Time.Clock_Signature
     (Keel.Time.Bare.Clock, Keel.Time.Bare.Wait_Until);
   package SD is new Keel.FS.SD_SPI
     (Link, SPI.Set_Rate, SPI.Write_Deselected, Timer, Card_Bus);
   package Disk is new Keel.FS.Block_Device
     (SD.Card, SD.Read, SD.Write, SD.Blocks);
   function Stamp return Unsigned_32 is
     (Keel.FS.Dates.Pack (Split (AON.Now)));   --  FAT time stamps
   package FAT is new Keel.FS.FAT (Disk, Stamp);

   --  Text helpers
   function Bytes (S : String) return Keel.FS.Byte_Array is
      R : Keel.FS.Byte_Array (0 .. S'Length - 1);
   begin
      for I in R'Range loop
         R (I) := Character'Pos (S (S'First + I));
      end loop;
      return R;
   end Bytes;

   function Two (N : Natural) return String is
     ([Character'Val (48 + N / 10 mod 10), Character'Val (48 + N mod 10)]);

   function Image (D : Date_Time) return String is
     (Two (D.Year / 100) & Two (D.Year mod 100) & "-" & Two (D.Month) & "-"
      & Two (D.Day) & " " & Two (D.Hour) & ":" & Two (D.Minute) & ":"
      & Two (D.Second));

   function Fixed (N : Integer) return String is   --  hundredths
     ((if N < 0 then "-" else "") & Natural'Image (abs N / 100)
      (2 .. Natural'Image (abs N / 100)'Last) & "." & Two (abs N mod 100));

   Sensor : BME.Device;
   I2C_Bus : Controller (I2C0);
   LED    : Keel.GPIO.RP2350.Output_Pin (15);
   Card   : SD.Card;
   Volume : FAT.Volume;
   Log    : FAT.File;
   Stat   : Keel.Status;
   RStat  : Reading_Status;
   R      : Result;
   Data   : Reading;
   Next   : Time;
begin
   Keel.Trace.Initialize;
   Keel.Clock.RP2350.Start_Crystal (Stat);
   Keel.Time.Bare.Start (Keel.Clock.RP2350.Crystal);
   if not AON.Running then   --  only after a power-on
      AON.Start (Join (First));
   end if;
   Keel.GPIO.RP2350.Enable;
   Keel.GPIO.RP2350.Claim (LED, (others => <>), Stat);

   Open (I2C_Bus, SDA => 4, SCL => 5, Rate => 400_000, Result => Stat);
   BME.Initialize (Sensor, I2C_Bus, RStat);
   Keel.Trace.Put_Line ("BME280: " & RStat'Image);

   SPI.Open (SPI.SPI1, SCK => 10, TX => 11, RX => 12, Stat => Stat);
   SPI.Attach (Card_Bus, (Mode => 0, Max_Rate => 400_000), Stat);
   SD.Init (Card, Stat);
   FAT.Mount (Volume, Card, R);
   if R = Ok then
      FAT.Open (Volume, Card, Log, "LOG.CSV", FAT.Append, R);
   end if;
   if R = Ok and then FAT.Size (Log) = 0 then
      FAT.Write (Volume, Card, Log,
                 Bytes ("time,temp_c,pressure_pa,humidity_pct" & ASCII.LF), R);
   end if;
   Keel.Trace.Put_Line ("card: " & Stat'Image & ", LOG.CSV: " & R'Image);

   Next := Keel.Time.Bare.Clock;
   loop
      BME.Start (Sensor, I2C_Bus, RStat);
      Keel.Time.Bare.Wait_Until
        (Keel.Time.Bare.Clock + Microseconds (Measure_Time));
      BME.Collect (Sensor, I2C_Bus, Data, RStat);

      if RStat = Ok then
         declare
            Line : constant String :=
              Image (Split (AON.Now)) & "," & Fixed (Integer (Data.Centi_C))
              & "," & Natural'Image (Data.Pascals) & ","
              & Fixed (Data.Centi_RH);
         begin
            Keel.Trace.Put_Line (Line);
            if R = Ok then
               FAT.Write (Volume, Card, Log, Bytes (Line & ASCII.LF), R);
            end if;
            if R = Ok then
               FAT.Sync (Volume, Card, Log, R);   --  safe if the power goes
            end if;
         end;
      else
         Keel.Trace.Put_Line ("BME280: " & RStat'Image);
      end if;

      Keel.GPIO.RP2350.Set (LED, High);   --  a short blink: alive
      Keel.Time.Bare.Wait_Until (Keel.Time.Bare.Clock + Milliseconds (20));
      Keel.GPIO.RP2350.Set (LED, Low);

      Next := Next + Milliseconds (10_000);
      Keel.Time.Bare.Wait_Until (Next);
   end loop;
end Sensor_Logger;
