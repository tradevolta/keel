--  SPDX-License-Identifier: Apache-2.0
--  Append a line a second to LOG.CSV on a FAT16/FAT32 microSD card,
--  over SPI1: SCK GP10, MOSI GP11, MISO GP12, card CS GP17 (Adafruit's
--  ST7789 board's CCS pin, for one). The card starts at 400 kHz, as
--  SD cards require, and the driver speeds up once it's ready. Each
--  line is synced, so pulling the card or the power loses at most the
--  line being written.
with Interfaces;         use Interfaces;
with Keel;               use type Keel.Status;
with Keel.Bus.SPI;
with Keel.Bus.SPI.RP2350;
with Keel.Clock.RP2350;
with Keel.FS;            use Keel.FS;
with Keel.FS.Block_Device;
with Keel.FS.Dates;
with Keel.FS.FAT;
with Keel.FS.SD_SPI;
with Keel.GPIO.RP2350;
with Keel.Time;          use Keel.Time;
with Keel.Time.Bare;
with Keel.Trace;

procedure SD_Logger is
   package SPI renames Keel.Bus.SPI.RP2350;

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

   --  No real-time clock here: every file gets 2026-01-01 00:00
   function Stamp return Unsigned_32 is
     (Keel.FS.Dates.Pack ((Year => 2026, others => <>)));
   package FAT is new Keel.FS.FAT (Disk, Stamp);

   function Bytes (S : String) return Byte_Array is
      R : Byte_Array (0 .. S'Length - 1);
   begin
      for I in R'Range loop
         R (I) := Character'Pos (S (S'First + I));
      end loop;
      return R;
   end Bytes;

   Card   : SD.Card;
   Volume : FAT.Volume;
   Log    : FAT.File;
   Stat   : Keel.Status;
   R      : Result;
   N      : Natural := 0;
   Next   : Time;
begin
   Keel.Trace.Initialize;
   Keel.Clock.RP2350.Start_Crystal (Stat);
   Keel.Time.Bare.Start (Keel.Clock.RP2350.Crystal);
   Keel.GPIO.RP2350.Enable;

   SPI.Open (SPI.SPI1, SCK => 10, TX => 11, RX => 12, Stat => Stat);
   SPI.Attach (Card_Bus, (Mode => 0, Max_Rate => 400_000), Stat);
   SD.Init (Card, Stat);
   Keel.Trace.Put_Line ("card: " & Stat'Image & ", "
                        & SD.Kind (Card)'Image & ","
                        & SD.Blocks (Card)'Image & " blocks");
   FAT.Mount (Volume, Card, R);
   Keel.Trace.Put_Line ("mount: " & R'Image);

   FAT.Open (Volume, Card, Log, "LOG.CSV", FAT.Append, R);
   if R = Ok and then FAT.Size (Log) = 0 then
      FAT.Write (Volume, Card, Log, Bytes ("n,uptime_ms" & ASCII.LF), R);
   end if;

   Next := Keel.Time.Bare.Clock;
   while R = Ok loop
      N := N + 1;
      FAT.Write (Volume, Card, Log,
                 Bytes (N'Image & "," & Time'Image (Next / 1_000)
                        & ASCII.LF), R);
      if R = Ok then
         FAT.Sync (Volume, Card, Log, R);   --  size and FAT on the card
      end if;
      Keel.Trace.Put_Line ("line" & N'Image & ": " & R'Image);
      Next := Next + Milliseconds (1_000);
      Keel.Time.Bare.Wait_Until (Next);
   end loop;
   loop
      null;
   end loop;
end SD_Logger;
