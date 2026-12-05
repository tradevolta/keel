--  SPDX-License-Identifier: Apache-2.0
--  The microSD card on the back of Adafruit's 1.3-inch display
--  board, wired for it in Volume 1, Chapter 16: SCK GP10, SI GP11,
--  SO GP12 (SPI1), and its CCS pin now to GP17 (pin 22). The TFT's
--  own chip select, GP13, is held high so the panel stays off the
--  bus. The card starts at 400 kHz and then runs at 12.5 MHz.
with Ada.Characters.Latin_1;
with Console_Shell;
with Interfaces; use Interfaces;
with Keel; use type Keel.Status;
with Keel.Bus.SPI;
with Keel.Bus.SPI.RP2350;
with Keel.FS; use Keel.FS;
with Keel.FS.Block_Device;
with Keel.FS.FAT;
with Keel.FS.SD_SPI;
with Keel.GPIO; use Keel.GPIO;
with Keel.GPIO.RP2350; use Keel.GPIO.RP2350;
with Keel.Time;
with Keel.Time.Bare;
with Text; use Text;
with Wall_Clock;

package body Sink is
   package SPI renames Keel.Bus.SPI.RP2350;
   LF : constant Character := Ada.Characters.Latin_1.LF;

   Card_Bus : SPI.Device (SPI.SPI1, CS => 17);
   TFT_CS : Output_Pin (13);

   package Link is new Keel.Bus.SPI.Device_Signature
     (SPI.Device, SPI.Acquire, SPI.Release, SPI.Write, SPI.Exchange,
      SPI.Start_Stream, SPI.Finish_Stream);
   package Timer is new Keel.Time.Clock_Signature
     (Keel.Time.Bare.Clock, Keel.Time.Bare.Wait_Until);
   package SD is new Keel.FS.SD_SPI
     (Link, SPI.Set_Rate, SPI.Write_Deselected, Timer, Card_Bus);
   package Card_Disk is new Keel.FS.Block_Device
     (SD.Card, SD.Read, SD.Write, SD.Blocks);
   package FAT is new Keel.FS.FAT (Card_Disk, Wall_Clock.Stamp);
   use type FAT.Kind;

   Card : SD.Card;
   Volume : FAT.Volume;
   Log_File : FAT.File;
   Open_Name : String (1 .. 12) := [others => ' '];
   Open_Length : Natural := 0;
   Last_Result : Result := Ok;
   Fails : Natural := 0;

   function Bytes (S : String) return Byte_Array is
      R : Byte_Array (0 .. S'Length - 1);
   begin
      for I in R'Range loop
         R (I) := Character'Pos (S (S'First + I));
      end loop;
      return R;
   end Bytes;

   procedure Open (Stat : out Keel.Status) is
   begin
      SPI.Open (SPI.SPI1, SCK => 10, TX => 11, RX => 12, Stat => Stat);
      if Stat = Keel.Ok then
         Claim (TFT_CS, (Initial => High, others => <>), Stat);
      end if;
      if Stat = Keel.Ok then
         SPI.Attach (Card_Bus, (Mode => 0, Max_Rate => 400_000), Stat);
      end if;
      if Stat = Keel.Ok then
         SD.Init (Card, Stat);
      end if;
      if Stat = Keel.Ok then
         FAT.Mount (Volume, Card, Last_Result);
         if Last_Result /= Ok then
            Stat := Keel.Not_Supported;
         end if;
      end if;
   end Open;

   function Ready return Boolean is (FAT.Is_Mounted (Volume));

   --  Forget the open file after a failure, so the next line opens
   --  it again from what the card holds
   procedure Drop is
      R : Result;
   begin
      Fails := Fails + 1;
      if FAT.Is_Open (Log_File) then
         FAT.Close (Volume, Card, Log_File, R);
      end if;
      Open_Length := 0;
   end Drop;

   procedure Append (Name, Header, Line : String; Good : out Boolean)
   is
      R : Result;
   begin
      Good := False;
      if not Ready or else Name'Length > Open_Name'Length then
         Fails := Fails + 1;
         return;
      end if;
      if Open_Length = 0 or else Open_Name (1 .. Open_Length) /= Name
      then
         if FAT.Is_Open (Log_File) then
            FAT.Close (Volume, Card, Log_File, R);
         end if;
         Open_Length := 0;
         FAT.Open (Volume, Card, Log_File, Name, FAT.Append, R);
         if R /= Ok then
            Last_Result := R;
            Fails := Fails + 1;
            return;
         end if;
         Open_Name (1 .. Name'Length) := Name;
         Open_Length := Name'Length;
         if FAT.Size (Log_File) = 0 then
            FAT.Write (Volume, Card, Log_File, Bytes (Header & LF), R);
         end if;
      end if;
      FAT.Write (Volume, Card, Log_File, Bytes (Line & LF), R);
      if R = Ok then
         FAT.Sync (Volume, Card, Log_File, R);
      end if;
      Last_Result := R;
      if R = Ok then
         Good := True;
      else
         Drop;
      end if;
   end Append;

   function Name return String is
     ("microSD on SPI1, CS GP17");

   function Describe return String is
   begin
      if not Ready then
         return "no volume: card " & Lower (SD.Kind (Card)'Image)
           & ", " & Lower (SD.Last_Error (Card)'Image) & ", fat "
           & Lower (Last_Result'Image);
      end if;
      return Lower (SD.Kind (Card)'Image) & " "
        & Image (Natural (SD.Blocks (Card) / 2_048)) & " MB at "
        & Image (SPI.Rate_Of (Card_Bus) / 1_000) & " kHz, "
        & (if FAT.Format_Of (Volume) = FAT.FAT32 then "FAT32"
           else "FAT16")
        & ", clusters of " & Image (FAT.Cluster_Bytes (Volume))
        & " bytes, CRC retries " & Image (SD.Retries (Card));
   end Describe;

   procedure List is
      R : Result;
      procedure Visit (File_Name : String; Size : Unsigned_32) is
      begin
         Console_Shell.Put_Line
           (File_Name & " " & Image (Natural (Size)));
      end Visit;
      procedure Each is new FAT.List (Visit);
   begin
      if Ready then
         Each (Volume, Card, R);
      else
         Console_Shell.Put_Line ("no volume");
      end if;
   end List;

   procedure Show (File_Name : String) is
      F : FAT.File;
      Buffer : Byte_Array (0 .. 63);
      Last : Integer;
      R : Result;
   begin
      if not Ready then
         Console_Shell.Put_Line ("no volume");
         return;
      end if;
      FAT.Open (Volume, Card, F, File_Name, FAT.Read, R);
      if R /= Ok then
         Console_Shell.Put_Line (Lower (R'Image));
         return;
      end if;
      loop
         FAT.Read (Volume, Card, F, Buffer, Last, R);
         exit when R /= Ok or else Last < Buffer'First;
         declare
            S : String (1 .. Last + 1);
         begin
            for I in S'Range loop
               S (I) := Character'Val (Buffer (I - 1));
            end loop;
            Console_Shell.Put (S);
         end;
      end loop;
      FAT.Close (Volume, Card, F, R);
   end Show;

   function Failures return Natural is (Fails);
end Sink;
