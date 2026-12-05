--  SPDX-License-Identifier: Apache-2.0
with Ada.Directories;
with Ada.Streams; use Ada.Streams;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Text_IO; use Ada.Text_IO;
with Interfaces; use Interfaces;
with Keel; use Keel;
with Keel.FS; use Keel.FS;
with Keel.FS.Block_Device;
with Keel.FS.FAT;
with Keel.FS.SD_SPI;
with Fake_SD;
with Host_Tools; use Host_Tools;
with Image_Disk;

package body SD_Tests is
   use type Keel.FS.Byte_Array;

   package SD is new Keel.FS.SD_SPI
     (Fake_SD.Link, Fake_SD.Set_Rate, Fake_SD.Write_Deselected,
      Fake_SD.Timer, Fake_SD.Card_Bus);
   use type SD.Card_Kind;
   use type SD.Error;

   package Card_Disk is new Keel.FS.Block_Device
     (SD.Card, SD.Read, SD.Write, SD.Blocks);

   function Now return Unsigned_32 is
     (Shift_Left (Unsigned_32 ((2026 - 1980) * 512 + 12 * 32 + 4), 16)
      or Unsigned_32 (11 * 2048));
   package FAT is new Keel.FS.FAT (Card_Disk, Now);

   Failed : Natural := 0;

   procedure Check (Cond : Boolean; What : String) is
   begin
      if not Cond then
         Put_Line ("FAIL: sd: " & What);
         Failed := Failed + 1;
      end if;
   end Check;

   function Image (N : Natural) return String is
     (Ada.Strings.Fixed.Trim (N'Image, Ada.Strings.Left));

   --  An 8 MB card, all zeros
   function Blank return Image_Disk.Image_Access is
     (new Image_Disk.Image'(1 .. 8 * 1024 * 1024 => 0));

   function Pattern (Seed : Natural) return Block is
      R : Block;
   begin
      for I in R'Range loop
         R (I) := Byte ((I * 7 + Seed) mod 256);
      end loop;
      return R;
   end Pattern;

   Notes : Unbounded_String;

   --  Start each kind of card, then a block each way
   procedure Kind_Test
     (M : Fake_SD.Model; Want : SD.Card_Kind; Label : String)
   is
      C : SD.Card;
      S : Status;
      Back : Block;
   begin
      Fake_SD.Insert (M, Blank);
      SD.Init (C, S);
      Check (S = Ok, Label & ": init " & S'Image
             & " " & SD.Last_Error (C)'Image);
      Check (SD.Kind (C) = Want, Label & ": kind");
      Check (SD.Blocks (C) = 16_384, Label & ": blocks"
             & SD.Blocks (C)'Image);
      Check (Fake_SD.Fastest_Idle <= 400_000,
             Label & ": init above 400 kHz");
      Check (Fake_SD.CRC_On, Label & ": CRC not on");
      Check (Fake_SD.Saw_CMD16 = (Want /= SD.SDHC), Label & ": CMD16");
      SD.Write (C, 1000, Pattern (3), S);
      Check (S = Ok, Label & ": write");
      Check (Fake_SD.Last_Arg
             = (if Want = SD.SDHC then 1000 else 1000 * 512),
             Label & ": address");
      SD.Read (C, 1000, Back, S);
      Check (S = Ok and then Back = Pattern (3), Label & ": read back");
      Append (Notes, " " & Label);
   end Kind_Test;

   procedure Faults is
      C : SD.Card;
      S : Status;
      Back : Block;
   begin
      Fake_SD.Insert (Fake_SD.Missing, Blank);
      SD.Init (C, S);
      Check (S = Keel.Timeout and then SD.Last_Error (C) = SD.No_Card,
             "no card");

      Fake_SD.Insert (Fake_SD.Stuck_Idle, Blank);
      SD.Init (C, S);
      Check (S = Keel.Timeout and then SD.Last_Error (C) = SD.Timeout,
             "card that stays idle");

      Fake_SD.Insert (Fake_SD.SDHC, Blank);
      SD.Init (C, S);
      Check (S = Ok, "init for faults");
      SD.Write (C, 5, Pattern (9), S);
      Fake_SD.Spoil_Reads := 1;
      SD.Read (C, 5, Back, S);
      Check (S = Ok and then Back = Pattern (9)
             and then SD.Retries (C) = 1, "one bad read CRC");
      Fake_SD.Spoil_Writes := 1;
      SD.Write (C, 6, Pattern (11), S);
      SD.Read (C, 6, Back, S);
      Check (S = Ok and then Back = Pattern (11)
             and then SD.Retries (C) = 2, "one bad write CRC");
      Fake_SD.Spoil_Reads := 3;
      SD.Read (C, 5, Back, S);
      Check (S /= Ok and then SD.Last_Error (C) = SD.Bad_CRC,
             "three bad read CRCs");
      SD.Read (C, 16_384, Back, S);
      Check (S /= Ok, "read past the end");
      Append (Notes, "; no card, stuck idle, CRC retries "
              & Image (SD.Retries (C)));
   end Faults;

   --  mkfs.fat formats an image; Keel writes a log onto it through
   --  the driver and the fake card; fsck.fat and mcopy check it
   procedure Through_FAT is
      Dir : constant String := "bin/images";
      Img : constant String := Dir & "/sd.img";
      Log : constant String := Dir & "/tool.log";
      D : Image_Disk.Device;
      C : SD.Card;
      S : Status;
      V : FAT.Volume;
      F : FAT.File;
      R : Result;
      Text : Unbounded_String;
   begin
      Ada.Directories.Create_Path (Dir);
      if Ada.Directories.Exists (Img) then
         Ada.Directories.Delete_File (Img);
      end if;
      Check (Run ("mkfs.fat", "-C -F 16 -s 1 " & Img & " 8192", Log)
             = 0, "mkfs.fat");
      Image_Disk.Load (D, Img);
      Fake_SD.Insert (Fake_SD.SDHC, D.Data);
      SD.Init (C, S);
      FAT.Mount (V, C, R);
      Check (R = Ok, "mount through the driver");
      FAT.Open (V, C, F, "SDLOG.CSV", FAT.Append, R);
      for I in 1 .. 400 loop
         declare
            L : constant String :=
              "row," & Image (I) & "," & Image (I * 3) & ASCII.LF;
            B : Byte_Array (0 .. L'Length - 1);
         begin
            for J in B'Range loop
               B (J) := Character'Pos (L (L'First + J));
            end loop;
            FAT.Write (V, C, F, B, R);
            Append (Text, L);
         end;
         if I mod 10 = 0 then
            FAT.Sync (V, C, F, R);
         end if;
      end loop;
      FAT.Close (V, C, F, R);
      Check (R = Ok, "close");
      Image_Disk.Save (D, Img);
      Check (Run ("fsck.fat", "-n " & Img, Log) = 0,
             "fsck.fat: " & To_String (Output));
      Check (Run ("mcopy", "-o -i " & Img & " ::SDLOG.CSV "
                  & Dir & "/sdlog.csv", Log) = 0, "mcopy");
      Check (Text_Of (Dir & "/sdlog.csv") = To_String (Text),
             "mcopy's copy differs");
      Append (Notes, "; FAT16 through the driver: "
              & Image (Length (Text)) & " bytes in "
              & Image (Fake_SD.Writes) & " block writes, fsck.fat"
              & " clean, mcopy equal");
   end Through_FAT;

   procedure Run (Failures : in out Natural) is
   begin
      Kind_Test (Fake_SD.SDHC, SD.SDHC, "SDHC");
      Kind_Test (Fake_SD.SDSC_V2, SD.SDSC_V2, "SDSC v2");
      Kind_Test (Fake_SD.SDSC_V1, SD.SDSC_V1, "SDSC v1");
      Faults;
      Through_FAT;
      Host_Tools.Say ("sd: init, write, read back:" & To_String (Notes));
      Failures := Failures + Failed;
   end Run;
end SD_Tests;
