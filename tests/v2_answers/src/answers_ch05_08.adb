--  SPDX-License-Identifier: Apache-2.0
with Ada.Directories;
with Interfaces;               use Interfaces;
with Keel;
with Keel.Time;
with Keel.Exec.Schedule;
with Keel.Filter;
with Keel.Sync.Double_Buffer;
with Keel.Control;
with Keel.Control.PID;
with Keel.Encoder;
with Keel.Flash;
with Keel.FS;                  use Keel.FS;
with Keel.FS.KV;
with Keel.FS.FAT;
with Keel.FS.Block_Device;
with Keel.Drivers.EEPROM_24LC;
with Keel.Bus.I2C;
with Keel.Bus.I2C.Fake;
with Keel.Drivers.SHT4x;
with Sim_Flash;
with Image_Disk;
with Model_24LC;
with Host_Tools;
with Timing;                   use Timing;
with Report;                   use Report;

package body Answers_Ch05_08 is
   function L (N : Integer) return Long_Long_Integer is
     (Long_Long_Integer (N));

   ------------------------------------------------------------------
   procedure Chapter_5 is
      use Keel.Exec.Schedule;
      use type Keel.Time.Time;
      S : State;
   begin
      Say ("== Chapter 5");
      for Ends in 1 .. 2 loop
         S := Start (0, 0);
         Advance (S, (if Ends = 1 then 130_000 else 100_000), 100_000);
         Say ("ex2: run ends at " & (if Ends = 1 then "130" else "100")
              & " ms: Next " & Img (Long_Long_Integer (S.Next / 1_000))
              & " ms, overruns " & Img (S.Overruns));
         Check (S.Next = 200_000 and then S.Overruns = 1,
                "ch5 ex2: Next 200 ms, one overrun");
      end loop;

      declare
         use Keel.Filter;
         F : Smoother := Start (0);
         Y : Integer := 0;
         Last : Integer := -1;
      begin
         Update (F, 800, 3);
         Say ("ex3: after one update " & Img (Value (F)));
         Check (Value (F) = 100, "ch5 ex3: 100 after the first");
         Update (F, 800, 3);
         Say ("ex3: after two updates " & Img (Value (F)));
         Check (Value (F) = 188, "ch5 ex3: 188 after the second");
         while Y /= Last loop
            Last := Y;
            Y := Y + (800 - Y) / 8;
         end loop;
         Say ("ex3: the plain integer average stops at " & Img (Y));
         Check (Y = 793, "ch5 ex3: it stops at 793");
      end;

      declare
         use Keel.Sync.Double_Buffer;
         B : Keel.Sync.Double_Buffer.State;
         Swapped, Got : Boolean;
      begin
         Publish (B, Swapped);
         Acquire (B, Got);
         for I in 1 .. 5 loop
            Publish (B, Swapped);
         end loop;
         Release (B);
         Publish (B, Swapped);
         Say ("ex4: Written " & Img (B.Written) & ", Taken "
              & Img (B.Taken) & ", Lost " & Img (B.Lost) & ", fresh "
              & B.Fresh'Image);
         Check (B.Written = 7 and then B.Taken = 1 and then B.Lost = 5
                and then B.Fresh, "ch5 ex4: 7, 1, 5 and one waiting");
      end;
   end Chapter_5;

   ------------------------------------------------------------------
   procedure Chapter_6 is
      function N (S : String) return Name is
        (S & [1 .. 10 - S'Length => ' ']);
      Set : Job_Set :=
        [(N ("t5"), 1_000, 5_000, 5_000, 0),
         (N ("t10"), 3_000, 10_000, 10_000, 0),
         (N ("t20"), 6_000, 20_000, 20_000, 0)];
   begin
      Say ("== Chapter 6");
      Say ("ex1: load " & Img (Load (Set)) & " per mille, bound "
           & Img (Bound (3)) & "; R = " & Img (Response (Set, 1))
           & ", " & Img (Response (Set, 2)) & ", "
           & Img (Response (Set, 3)) & " us");
      Check (Response (Set, 1) = 1_000 and then Response (Set, 2) = 4_000
             and then Response (Set, 3) = 15_000,
             "ch6 ex1: 1, 4 and 15 ms");
      Set (1).Blocking := 500;
      Set (2).Blocking := 500;
      Say ("ex2: B 0.5, 0.5, 0: R = " & Img (Response (Set, 1))
           & ", " & Img (Response (Set, 2)) & ", "
           & Img (Response (Set, 3)) & " us");
      Check (Response (Set, 1) = 1_500 and then Response (Set, 2) = 4_500
             and then Response (Set, 3) = 15_000,
             "ch6 ex2: 1.5, 4.5 and 15 ms");

      declare
         use Keel.Control;
         use Keel.Control.PID;
         --  Motor_Control.Default_Gains (book/v2_ch06_motor)
         G : constant Gains := (Kp => 16_384, Ki => 656, Kd => 0);
         C : Controller := Start (1_900);
         Output : Wide;
      begin
         Say ("ex4: P term " & Img (Long_Long_Integer
                                     (P_Term (G, 2_000, 1_900)))
              & " / 4096 = "
              & Img (Long_Long_Integer (P_Term (G, 2_000, 1_900)
                                        / Unity)) & " levels");
         Step (C, G, 2_000, 1_900, 7_500, Output);
         Say ("ex4: output " & Img (Long_Long_Integer (Output))
              & ", integral now " & Img (Long_Long_Integer
                                         (Integral (C))));
         Check (Output = 416, "ch6 ex4: output 416");
      end;

      declare
         use Keel.Encoder;
         P : constant Per_Turn := (Num => 428_582, Den => 375);
         Windows : constant array (1 .. 3) of Positive := [4, 16, 64];
      begin
         for W of Windows loop
            Say ("ex5: window " & Img (W) & " ms: one count is "
                 & Img (Speed (1, W * 1_000, P)) & " deci-rpm");
         end loop;
         Say ("ex6: 15 000 000 counts/s is "
              & Img (Integer'(15_000_000 * 375 * 60 / 428_582))
              & " rpm at the output shaft");
      end;
   end Chapter_6;

   ------------------------------------------------------------------
   function Bytes (S : String) return Keel.Flash.Byte_Array is
      R : Keel.Flash.Byte_Array (0 .. S'Length - 1);
   begin
      for I in R'Range loop
         R (I) := Character'Pos (S (S'First + I));
      end loop;
      return R;
   end Bytes;

   procedure KV_Wear (Sectors : Positive) is
      package Mem is new Sim_Flash (4_096, Sectors);
      package Sig is new Keel.Flash.Region_Signature
        (4_096, Sectors, Mem.Read, Mem.Program, Mem.Erase);
      package KV is new Keel.FS.KV (Sig);
      S : KV.Store;
      Stat : Result;
      Puts : constant := 100_000;
      Before : Natural;
   begin
      KV.Format (S, Stat);
      Before := Mem.Erases (0);
      KV.Put (S, "period", Bytes ("30"), Stat);
      if Sectors = 2 then
         Say ("ex1: one record of period=30: "
              & Img (KV.Used (S)) & " bytes used with the header");
         Check (KV.Used (S) = 32, "ch7 ex1: a 16-byte record");
      end if;
      for I in 2 .. Puts loop
         KV.Put (S, "period", Bytes ("30"), Stat);
      end loop;
      Say ("ex2: " & Img (Sectors) & " sectors, " & Img (Integer'(Puts))
           & " Puts: sector 0 erased "
           & Img (Mem.Erases (0) - Before) & " times");
      Say ("ex2: so one erase of each sector per "
           & Img (Integer'(Puts / (Mem.Erases (0) - Before))) & " Puts");
   end KV_Wear;

   procedure Chapter_7 is
   begin
      Say ("== Chapter 7");
      KV_Wear (2);
      KV_Wear (8);

      --  Exercise 4: 40 bytes at 20
      declare
         package EE is new Keel.Drivers.EEPROM_24LC
           (Model_24LC.Sig, Model_24LC.Timer);
         use Keel.Bus.I2C;
         Data : Keel.Bus.I2C.Byte_Array (0 .. 39);
         Frame : Keel.Bus.I2C.Byte_Array (0 .. 41);
         Stat : Status;
         Line : String (1 .. 32 * 3) := [others => ' '];
      begin
         Say ("ex4: chunks " & Img (EE.Chunk (20, 40)) & " then "
              & Img (EE.Chunk (32, 28)));
         Check (EE.Chunk (20, 40) = 12 and then EE.Chunk (32, 28) = 28,
                "ch7 ex4: 12 then 28");
         for I in Data'Range loop
            Data (I) := Keel.Bus.I2C.Byte (I);
         end loop;
         Frame := [0, 20] & Data;
         Model_24LC.Write (Model_24LC.Port, 16#50#, Frame, Stat);
         for A in 0 .. 31 loop
            Line (A * 3 + 1 .. A * 3 + 2) :=
              Hex (Long_Long_Integer (Model_24LC.Memory (A)));
         end loop;
         Say ("ex4: one 40-byte write leaves page 0 as");
         Say ("  " & Line (1 .. 48));
         Say ("  " & Line (49 .. 96));
         Check (Model_24LC.Memory (0) = 12
                and then Model_24LC.Memory (20) = 32
                and then Model_24LC.Memory (28) = 8
                and then Model_24LC.Memory (32) = 16#FF#,
                "ch7 ex4: the page wraps over its own start");
      end;

      Say ("ex5: (4095 + 1) * 2**(7 + 2) * 2**9 / 512 = "
           & Img (L (4_096 * 2**9 * 2**9 / 512)) & " blocks; block 10"
           & " is byte address " & Img (L (10 * 512)));

      declare
         function Now return Unsigned_32 is (0);
         package Disk is new Keel.FS.Block_Device
           (Image_Disk.Device, Image_Disk.Read, Image_Disk.Write,
            Image_Disk.Blocks);
         package FAT is new Keel.FS.FAT (Disk, Now);
         D : Image_Disk.Device;
         V : FAT.Volume;
         F : FAT.File;
         Stat : Result;
         Img_Path : constant String := "obj/answers.img";
         Line : constant String :=
           "2026-12-04 14:00:00,3600,21.53,1013.25,45.10,21.40,44.80,"
           & "123.40" & ASCII.LF;
         Every : Natural;
         Syncs : constant array (1 .. 2) of Positive := [1, 6];
      begin
         --  Exercise 6: a FAT32 volume with too few clusters
         --  tools/ci-build runs this from the repo root, where obj/
         --  may not exist yet
         Ada.Directories.Create_Path ("obj");
         if Ada.Directories.Exists (Img_Path) then
            Ada.Directories.Delete_File (Img_Path);
         end if;
         Check (Host_Tools.Run ("mkfs.fat", "-C -F 32 -s 4 " & Img_Path
                                & " 32768", "obj/mkfs.log") = 0,
                "ch7 ex6: mkfs.fat 4.2 makes FAT32 on 32 MiB, with"
                & " a warning");
         Image_Disk.Load (D, Img_Path);
         FAT.Mount (V, D, Stat);
         Say ("ex6: Keel mounts it as "
              & (if Stat = Ok then FAT.Format_Of (V)'Image & " with "
                   & Img (Long_Long_Integer (FAT.Clusters (V)))
                   & " clusters"
                 else Stat'Image));

         --  Exercise 8: block writes per line
         for Sync_Every of Syncs loop
            Ada.Directories.Delete_File (Img_Path);
            Check (Host_Tools.Run ("mkfs.fat", "-C -F 32 -s 8 "
                                   & Img_Path & " 307200",
                                   "obj/mkfs.log") = 0,
                   "mkfs.fat 300 MiB FAT32, 4 KB clusters");
            Image_Disk.Load (D, Img_Path);
            FAT.Mount (V, D, Stat);
            FAT.Open (V, D, F, "26120414.CSV", FAT.Append, Stat);
            D.Writes := 0;
            Every := 0;
            for I in 1 .. 6_000 loop
               FAT.Write (V, D, F, Bytes (Line), Stat);
               Every := Every + 1;
               if Every = Sync_Every then
                  FAT.Sync (V, D, F, Stat);
                  Every := 0;
               end if;
            end loop;
            Say ("ex8: " & Img (Integer'(Line'Length)) & "-byte lines, sync every "
                 & Img (Sync_Every) & ": " & Img (D.Writes)
                 & " block writes for 6000 lines, cluster "
                 & Img (FAT.Cluster_Bytes (V)) & " bytes");
            FAT.Close (V, D, F, Stat);
         end loop;
         Ada.Directories.Delete_File (Img_Path);
      end;
      Say ("ex9: 150 MHz / 256 = " & Img (Integer'(150_000_000 / 256))
           & " Hz; with PPRE2 /2, 75 MHz / 256 = "
           & Img (Integer'(75_000_000 / 256)) & " Hz");
   end Chapter_7;

   ------------------------------------------------------------------
   procedure Chapter_8 is
      package SHT is new Keel.Drivers.SHT4x (Keel.Bus.I2C.Fake.Signature);
      --  The sampler's Elapsed, from book/v2_ch08_proven_sensor
      function Elapsed (Now, Since : Natural) return Natural is
        (Natural ((Long_Long_Integer (Now) - Long_Long_Integer (Since))
                  mod 2**31));
   begin
      Say ("== Chapter 8");
      Say ("ex2: Elapsed (5, 2_147_483_000) = "
           & Img (Elapsed (5, 2_147_483_000)) & "; without mod: "
           & Img (L (5) - L (2_147_483_000)));
      Check (Elapsed (5, 2_147_483_000) = 653, "ch8 ex2: 653 ms");
      Say ("ex3: largest reading with 17 500 x reading in 32 bits: "
           & Img (L (Integer'Last) / 17_500) & "; with the + 32 767: "
           & Img ((L (Integer'Last) - 32_767) / 17_500)
           & "; at 65 535 the sum is "
           & Img (17_500 * L (65_535) + 32_767));
      Check (SHT.Temperature (65_535) = 13_000
             and then SHT.Temperature (0) = -4_500,
             "ch8 ex3: -45.00 to 130.00 C over the whole range");
   end Chapter_8;

   procedure Run is
   begin
      Chapter_5;
      Chapter_6;
      Chapter_7;
      Chapter_8;
   end Run;
end Answers_Ch05_08;
