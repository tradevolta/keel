--  SPDX-License-Identifier: Apache-2.0
--  FAT on disk images that mkfs.fat formats: files written here and
--  read by mtools, files mtools wrote and read here, fsck.fat after
--  each, then a power cut at every block write of a logging run.
with Ada.Command_Line;
with Ada.Directories;
with Ada.Environment_Variables;
with Ada.Streams;
with Ada.Streams.Stream_IO;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Text_IO;           use Ada.Text_IO;
with Interfaces;            use Interfaces;
with Keel;
with Keel.FS;               use Keel.FS;
with Keel.FS.Block_Device;
with Keel.FS.FAT;
with Cuts;
with Host_Tools; use Host_Tools;
with Image_Disk;

package body FAT_Tests is
   use type Image_Disk.Image_Access;

   --  Every entry is stamped 2026-12-04 10:00:00
   function Now return Unsigned_32 is
     (Shift_Left (Unsigned_32 ((2026 - 1980) * 512 + 12 * 32 + 4), 16)
      or Unsigned_32 (10 * 2048));

   package Disk is new Keel.FS.Block_Device
     (Image_Disk.Device, Image_Disk.Read, Image_Disk.Write,
      Image_Disk.Blocks);
   package FAT is new Keel.FS.FAT (Disk, Now);
   use type FAT.Kind;
   use type Ada.Streams.Stream_Element_Offset;

   Failed : Natural := 0;
   Dir    : Unbounded_String;

   procedure Check (Cond : Boolean; What : String) is
   begin
      if not Cond then
         Put_Line ("FAIL: " & What);
         Failed := Failed + 1;
      end if;
   end Check;

   function Path (Name : String) return String is
     (To_String (Dir) & "/" & Name);

   function Image (N : Natural) return String is
     (Ada.Strings.Fixed.Trim (N'Image, Ada.Strings.Left));

   --  Run a tool; its output, stdout and stderr, in Output
   function Run (Name : String; Args : String) return Integer is
     (Host_Tools.Run (Name, Args, Path ("tool.log")));

   ------------------------------------------------------------
   --  Helpers
   ------------------------------------------------------------

   function Bytes (S : String) return Byte_Array is
      R : Byte_Array (0 .. S'Length - 1);
   begin
      for I in R'Range loop
         R (I) := Character'Pos (S (S'First + I));
      end loop;
      return R;
   end Bytes;

   procedure Write_Text (File_Path, Text : String) is
      use Ada.Streams;
      use Ada.Streams.Stream_IO;
      F   : Ada.Streams.Stream_IO.File_Type;
      Buf : Stream_Element_Array (1 .. Text'Length);
   begin
      for I in Buf'Range loop
         Buf (I) := Character'Pos (Text (Text'First + Integer (I) - 1));
      end loop;
      Create (F, Out_File, File_Path);
      Write (F, Buf);
      Close (F);
   end Write_Text;

   --  Read the whole of Name through Keel
   function Read_All
     (V : in out FAT.Volume; D : in out Image_Disk.Device;
      Name : String; Stat : out Result) return String
   is
      F    : FAT.File;
      Buf  : Byte_Array (0 .. 99);
      Last : Integer;
      R    : Unbounded_String;
   begin
      FAT.Open (V, D, F, Name, FAT.Read, Stat);
      if Stat /= Ok then
         return "";
      end if;
      loop
         FAT.Read (V, D, F, Buf, Last, Stat);
         exit when Stat /= Ok or else Last < 0;
         for I in 0 .. Last loop
            Append (R, Character'Val (Buf (I)));
         end loop;
      end loop;
      declare
         Closing : Result;
      begin
         FAT.Close (V, D, F, Closing);
      end;
      return To_String (R);
   end Read_All;

   --  A logger's line: time, then three readings
   function Line (I : Natural) return String is
     ("2026-12-04 10:" & Image (10 + I / 60 mod 50) & ":"
      & Image (10 + I mod 50) & "," & Image (2000 + I mod 97) & ","
      & Image (4000 + I * 7 mod 300) & "," & Image (101_000 + I)
      & ASCII.LF);

   function Lines (From, To : Integer) return String is
      R : Unbounded_String;
   begin
      for I in From .. To loop
         Append (R, Line (I));
      end loop;
      return To_String (R);
   end Lines;

   procedure Append_Lines
     (V : in out FAT.Volume; D : in out Image_Disk.Device;
      Name : String; From, To : Natural; Every : Positive;
      Stat : out Result)
   is
      F : FAT.File;
   begin
      FAT.Open (V, D, F, Name, FAT.Append, Stat);
      if Stat /= Ok then
         return;
      end if;
      for I in From .. To loop
         FAT.Write (V, D, F, Bytes (Line (I)), Stat);
         exit when Stat /= Ok;
         if (I - From + 1) mod Every = 0 then
            FAT.Sync (V, D, F, Stat);
            exit when Stat /= Ok;
         end if;
      end loop;
      if Stat = Ok then
         FAT.Close (V, D, F, Stat);
      end if;
   end Append_Lines;

   ------------------------------------------------------------
   --  FAT16, no partition table
   ------------------------------------------------------------

   procedure FAT16_Image is
      Img   : constant String := Path ("fat16.img");
      D     : Image_Disk.Device;
      V     : FAT.Volume;
      Stat  : Result;
      Hello : constant String := "Hello from mtools." & ASCII.LF;
      Names : Unbounded_String;

      procedure Visit (Name : String; Bytes : Unsigned_32) is
      begin
         Append (Names, " " & Name & Bytes'Image);
      end Visit;
      procedure List_All is new FAT.List (Visit);
   begin
      if Ada.Directories.Exists (Img) then
         Ada.Directories.Delete_File (Img);
      end if;
      Check (Run ("mkfs.fat", "-C -F 16 -n KEELFS16 -i 0C070001 "
                  & Img & " 32768") = 0, "mkfs.fat FAT16");
      Write_Text (Path ("hello.txt"), Hello);
      Check (Run ("mcopy", "-i " & Img & " " & Path ("hello.txt")
                  & " ::HELLO.TXT") = 0,
             "mcopy in: " & To_String (Output));
      Image_Disk.Load (D, Img);
      FAT.Mount (V, D, Stat);
      Check (Stat = Ok and then FAT.Format_Of (V) = FAT.FAT16,
             "mount FAT16");
      Check (Read_All (V, D, "hello.txt", Stat) = Hello,
             "read a file mtools wrote");
      Append_Lines (V, D, "26120410.CSV", 0, 1_999, 10, Stat);
      Check (Stat = Ok, "write 2000 lines");
      Append_Lines (V, D, "26120410.CSV", 2_000, 2_099, 1, Stat);
      Check (Stat = Ok, "append 100 more");
      List_All (V, D, Stat);
      Image_Disk.Save (D, Img);
      Check (Run ("fsck.fat", "-n " & Img) = 0,
             "fsck.fat FAT16: " & To_String (Output));
      Check (Run ("mcopy", "-n -i " & Img & " ::26120410.CSV "
                  & Path ("out16.csv")) = 0,
             "mcopy out: " & To_String (Output));
      Check (Text_Of (Path ("out16.csv")) = Lines (0, 2_099),
             "mtools reads what Keel wrote");
      Host_Tools.Say ("fat16:" & FAT.Clusters (V)'Image & " clusters of"
                & FAT.Cluster_Bytes (V)'Image & " bytes; files:"
                & To_String (Names) & "; fsck.fat clean, mcopy equal");
   end FAT16_Image;

   ------------------------------------------------------------
   --  FAT32 in a partition, as an SD card comes
   ------------------------------------------------------------

   --  A master boot record with one FAT32 (LBA) partition from block
   --  2048 to the end
   procedure Partition (Img : String; Total_Blocks : Natural) is
      D     : Image_Disk.Device;
      MBR   : Block := [others => 0];
      Stat  : Keel.Status;
      Count : constant Unsigned_32 := Unsigned_32 (Total_Blocks - 2_048);
   begin
      D.Data := new Image_Disk.Image
        (0 .. Ada.Streams.Stream_Element_Offset (Total_Blocks)
              * Block_Size - 1);
      D.Data.all := [others => 0];
      MBR (446 + 4) := 16#0C#;
      MBR (446 + 8 .. 446 + 11) := [0, 8, 0, 0];   --  2048
      for I in 0 .. 3 loop
         MBR (446 + 12 + I) :=
           Byte (Shift_Right (Count, 8 * I) and 16#FF#);
      end loop;
      MBR (510) := 16#55#;
      MBR (511) := 16#AA#;
      Image_Disk.Write (D, 0, MBR, Stat);
      Image_Disk.Save (D, Img);
   end Partition;

   --  Save the image from block First on: the partition alone, for
   --  fsck.fat, which takes no offset
   procedure Save_From (D : Image_Disk.Device; P : String;
                        First : Natural)
   is
      use Ada.Streams;
      use Ada.Streams.Stream_IO;
      F : Ada.Streams.Stream_IO.File_Type;
   begin
      Create (F, Out_File, P);
      Write (F, D.Data (Stream_Element_Offset (First) * Block_Size
                        .. D.Data'Last));
      Close (F);
   end Save_From;

   procedure FAT32_Partition is
      Img    : constant String := Path ("fat32.img");
      Part   : constant String := Path ("fat32-part.img");
      Total  : constant := 147_456;   --  72 MB
      D      : Image_Disk.Device;
      V      : FAT.Volume;
      Stat   : Result;
      Files  : Natural := 0;
      Free_1 : Unsigned_32 := 0;
      Free_2 : Unsigned_32 := 0;

      procedure Visit (Name : String; Bytes : Unsigned_32) is
         pragma Unreferenced (Name, Bytes);
      begin
         Files := Files + 1;
      end Visit;
      procedure List_All is new FAT.List (Visit);
   begin
      Partition (Img, Total);
      Check (Run ("mkfs.fat", "-F 32 -s 1 -n KEELFS32 -i 0C070002 "
                  & "--offset=2048 " & Img & " "
                  & Image ((Total - 2_048) / 2)) = 0,
             "mkfs.fat FAT32: " & To_String (Output));
      Image_Disk.Load (D, Img);
      FAT.Mount (V, D, Stat);
      Check (Stat = Ok and then FAT.Format_Of (V) = FAT.FAT32,
             "mount FAT32 through the MBR");
      FAT.Count_Free (V, D, Free_1, Stat);
      --  Forty hourly files: the root directory, one 512-byte
      --  cluster of 16 entries, has to grow
      for H in 0 .. 39 loop
         Append_Lines (V, D, "B0001_" & (if H < 10 then "0" else "")
                       & Image (H) & ".CSV", H * 10, H * 10 + 9, 1,
                       Stat);
         Check (Stat = Ok, "hourly file" & H'Image);
      end loop;
      --  And one long file: about 900 clusters, each linked in turn
      Append_Lines (V, D, "LONG.CSV", 0, 9_999, 25, Stat);
      Check (Stat = Ok, "long file");
      FAT.Count_Free (V, D, Free_2, Stat);
      List_All (V, D, Stat);
      Check (Files = 41, "41 files listed");
      Image_Disk.Save (D, Img);
      Save_From (D, Part, 2_048);
      Check (Run ("fsck.fat", "-n " & Part) = 0,
             "fsck.fat FAT32: " & To_String (Output));
      Check (Run ("mcopy", "-n -i " & Img & "@@1048576 ::LONG.CSV "
                  & Path ("long.csv")) = 0,
             "mcopy long: " & To_String (Output));
      Check (Text_Of (Path ("long.csv")) = Lines (0, 9_999),
             "mtools reads the long file");
      Check (Run ("mcopy", "-n -i " & Img & "@@1048576 ::B0001_39.CSV "
                  & Path ("b39.csv")) = 0, "mcopy b39");
      Check (Text_Of (Path ("b39.csv")) = Lines (390, 399),
             "mtools reads an hourly file");
      Host_Tools.Say
        ("fat32: partition at block 2048," & FAT.Clusters (V)'Image
                & " clusters of" & FAT.Cluster_Bytes (V)'Image
                & " bytes; 41 files, " & Image (Natural (Free_1 - Free_2))
                & " clusters used; fsck.fat clean, mcopy equal");
   end FAT32_Partition;

   ------------------------------------------------------------
   --  Power cuts while logging
   ------------------------------------------------------------

   --  The lines whose Sync returned, in each file
   Synced_New, Synced_Old : Natural := 0;

   procedure Log_Run
     (V : in out FAT.Volume; D : in out Image_Disk.Device;
      Stat : out Result)
   is
      F : FAT.File;
   begin
      FAT.Mount (V, D, Stat);
      if Stat /= Ok then
         return;
      end if;
      FAT.Open (V, D, F, "NEW.CSV", FAT.Append, Stat);
      for I in 0 .. 59 loop
         exit when Stat /= Ok;
         FAT.Write (V, D, F, Bytes (Line (I)), Stat);
         exit when Stat /= Ok;
         FAT.Sync (V, D, F, Stat);
         exit when Stat /= Ok;
         Synced_New := I + 1;
      end loop;
      FAT.Close (V, D, F, Stat);
      FAT.Open (V, D, F, "OLD.CSV", FAT.Append, Stat);
      for I in 20 .. 39 loop
         exit when Stat /= Ok;
         FAT.Write (V, D, F, Bytes (Line (I)), Stat);
         exit when Stat /= Ok;
         FAT.Sync (V, D, F, Stat);
         exit when Stat /= Ok;
         Synced_Old := I - 19;
      end loop;
      FAT.Close (V, D, F, Stat);
   end Log_Run;

   --  What fsck.fat -n said. Clean: nothing. Otherwise the worst
   --  of: the two FAT copies differ; a cluster marked used that no
   --  file owns (Lost); a chain longer than its file (Long); a line
   --  that is none of those (Other). "Free cluster summary
   --  uninitialized" comes with the others: FSInfo's count is left
   --  unknown on purpose.
   type Verdict is (Clean, Differ, Lost_Cluster, Long_Chain, Other);

   function Judge (Code : Integer; Said : String) return Verdict is
      use Ada.Strings.Fixed;
      Worst : Verdict := Clean;
      From  : Positive := Said'First;
      Stop  : Natural;

      procedure Note (V : Verdict) is
      begin
         if V > Worst then
            Worst := V;
         end if;
      end Note;
   begin
      if Code = 0 then
         return Clean;
      end if;
      while From <= Said'Last loop
         Stop := Index (Said (From .. Said'Last), [ASCII.LF]);
         if Stop = 0 then
            Stop := Said'Last + 1;
         end if;
         declare
            L : constant String (1 .. Stop - From) :=
              Said (From .. Stop - 1);
         begin
            if L'Length = 0 or else Index (L, "fsck.fat ") = 1
              or else Index (L, "Leaving filesystem") = 1
              or else Index (L, "Using first FAT") > 0
              or else Index (L, "Free cluster summary") = 1
              or else Index (L, " files, ") > 0
              or else Index (L, "Truncating file") > 0
              or else (L (1) = '/' and then Index (L, " ") = 0)
            then
               null;
            elsif Index (L, "FATs differ but appear to be intact") = 1
            then
               Note (Differ);
            elsif Index (L, "Reclaimed") = 1 then
               Note (Lost_Cluster);
            elsif Index (L, "cluster chain length is") > 0 then
               Note (Long_Chain);
            else
               Note (Other);
            end if;
         end;
         From := Stop + 1;
      end loop;
      return (if Worst = Clean then Other else Worst);
   end Judge;

   First_Said : array (Verdict) of Unbounded_String;

   procedure Sweep (Format_Args, Label : String; KiB : Positive) is
      Img    : constant String := Path ("sweep.img");
      Base   : Image_Disk.Device;
      D      : Image_Disk.Device;
      V      : FAT.Volume;
      Stat   : Result;
      Total  : Natural;
      Seen   : array (Verdict) of Natural := [others => 0];
      Healed : array (Verdict) of Natural := [others => 0];
   begin
      if Ada.Directories.Exists (Img) then
         Ada.Directories.Delete_File (Img);
      end if;
      Check (Run ("mkfs.fat", "-C " & Format_Args & " " & Img & " "
                  & Image (KiB)) = 0, "mkfs.fat sweep");
      Image_Disk.Load (Base, Img);
      FAT.Mount (V, Base, Stat);
      Append_Lines (V, Base, "OLD.CSV", 0, 19, 20, Stat);
      Check (Stat = Ok, "OLD.CSV");

      --  Once with power throughout, counting block writes
      D.Data := new Image_Disk.Image'(Base.Data.all);
      D.Writes := 0;
      Log_Run (V, D, Stat);
      Total := D.Writes;
      Check (Stat = Ok and then Synced_New = 60 and then Synced_Old = 20,
             Label & ": the run without a cut");

      for K in 0 .. Total - 1 loop
         D.Data.all := Base.Data.all;
         D.Budget := K;
         Synced_New := 0;
         Synced_Old := 0;
         begin
            Log_Run (V, D, Stat);
            Check (False, Label & ": no cut at" & K'Image);
         exception
            when Cuts.Power_Cut => null;
         end;
         D.Budget := -1;

         --  After the cut: each file holds exactly its synced lines
         declare
            W : FAT.Volume;
         begin
            FAT.Mount (W, D, Stat);
            Check (Stat = Ok, Label & ": mount after cut" & K'Image);
            declare
               Got_New   : constant String :=
                 Read_All (W, D, "NEW.CSV", Stat);
               New_Found : constant Boolean := Stat = Ok;
               Got_Old   : constant String :=
                 Read_All (W, D, "OLD.CSV", Stat);
            begin
               Check ((not New_Found and then Synced_New = 0)
                      or else Got_New = Lines (0, Synced_New - 1),
                      Label & ": NEW.CSV after cut" & K'Image
                      & ", synced" & Synced_New'Image & ", read"
                      & Got_New'Length'Image & " bytes");
               Check (Got_Old = Lines (0, 19 + Synced_Old),
                      Label & ": OLD.CSV after cut" & K'Image);
            end;
            Image_Disk.Save (D, Img);
            declare
               Code : constant Integer := Run ("fsck.fat", "-n " & Img);
               Said : constant String := To_String (Output);
               J    : constant Verdict := Judge (Code, Said);
            begin
               Seen (J) := Seen (J) + 1;
               if First_Said (J) = Null_Unbounded_String then
                  First_Said (J) := To_Unbounded_String (Said);
               end if;
               Check (J /= Other, Label & ": fsck after cut" & K'Image
                      & ": " & Said);
            end;

            --  Carry on logging into both files, then check again: a
            --  chain left too long is used up by the next cluster
            Append_Lines (W, D, "NEW.CSV", Synced_New, Synced_New + 29,
                          1, Stat);
            Check (Stat = Ok and then Read_All (W, D, "NEW.CSV", Stat)
                   = Lines (0, Synced_New + 29),
                   Label & ": logging on after cut" & K'Image);
            Append_Lines (W, D, "OLD.CSV", 20 + Synced_Old,
                          49 + Synced_Old, 1, Stat);
            Check (Stat = Ok and then Read_All (W, D, "OLD.CSV", Stat)
                   = Lines (0, 49 + Synced_Old),
                   Label & ": OLD.CSV on after cut" & K'Image);
            Image_Disk.Save (D, Img);
            declare
               Code : constant Integer := Run ("fsck.fat", "-n " & Img);
               J    : constant Verdict := Judge (Code, To_String (Output));
            begin
               Healed (J) := Healed (J) + 1;
               Check (J in Clean | Differ | Lost_Cluster,
                      Label & ": fsck after logging on, cut" & K'Image
                      & ": " & To_String (Output));
            end;
         end;
      end loop;
      Host_Tools.Say (Label & " power cuts:" & Total'Image
                & " cut points, every file exactly its synced lines;"
                & " fsck.fat -n: clean" & Seen (Clean)'Image
                & ", FAT copies differ" & Seen (Differ)'Image
                & ", lost cluster" & Seen (Lost_Cluster)'Image
                & ", chain too long" & Seen (Long_Chain)'Image
                & "; after logging on: clean" & Healed (Clean)'Image
                & ", differ" & Healed (Differ)'Image
                & ", lost" & Healed (Lost_Cluster)'Image
                & ", too long" & Healed (Long_Chain)'Image);
   end Sweep;

   procedure Run (Failures : in out Natural) is
      Exe : constant String := Ada.Command_Line.Command_Name;
   begin
      Dir := To_Unbounded_String
        (Ada.Directories.Containing_Directory (Exe) & "/images");
      Ada.Directories.Create_Path (To_String (Dir));
      FAT16_Image;
      FAT32_Partition;
      Sweep ("-F 16 -s 1 -i 0C070003", "fat16", 4_096);
      Sweep ("-F 32 -s 1 -i 0C070004", "fat32", 34_000);
      if Ada.Environment_Variables.Exists ("FS_HOST_VERBOSE") then
         for J in Verdict loop
            Put_Line (J'Image & ": " & To_String (First_Said (J)));
         end loop;
      end if;
      Failures := Failures + Failed;
   end Run;
end FAT_Tests;
