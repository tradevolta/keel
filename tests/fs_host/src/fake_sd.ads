--  SPDX-License-Identifier: Apache-2.0
--  An SD card in SPI mode, byte by byte, behind a fake SPI device:
--  the wake-up clocks, CMD0 to ACMD41, CRCs once CMD59 turns them
--  on, CSDs of both versions, and single-block reads and writes.
with Interfaces; use Interfaces;
with Keel; use Keel;
with Keel.Bus.SPI; use Keel.Bus.SPI;
with Keel.DMA;
with Keel.Time;
with Image_Disk;

package Fake_SD is
   type Model is (Missing, SDSC_V1, SDSC_V2, SDHC, Stuck_Idle);

   --  Put in a card of Model holding Data, whole 512-byte blocks
   procedure Insert (M : Model; Data : Image_Disk.Image_Access);

   --  Faults: flip a bit in the next N blocks the card sends, or in
   --  the next N it receives
   Spoil_Reads : Natural := 0;
   Spoil_Writes : Natural := 0;

   --  What the card saw
   Wake_Clocks : Natural := 0;
   Fastest_Idle : Natural := 0;
   CRC_On : Boolean := False;
   Saw_CMD16 : Boolean := False;
   Last_Arg : Unsigned_32 := 0;
   Writes : Natural := 0;

   --  The SPI device the card sits on
   type Device is limited null record;
   Card_Bus : Device;

   procedure Acquire (D : in out Device; Stat : out Status);
   procedure Release (D : in out Device);
   procedure Write (D : in out Device; Data : Byte_Array);
   procedure Exchange (D : in out Device; Data : in out Byte_Array);
   procedure Start_Stream
     (D : in out Device;
      From : Keel.DMA.Region;
      Count : Positive;
      Stat : out Status);
   procedure Finish_Stream
     (D : in out Device; Done : out Keel.DMA.Receipt);
   procedure Set_Rate
     (D : in out Device; Max : Bit_Rate; Stat : out Status);
   procedure Write_Deselected
     (D : in out Device; Data : Byte_Array; Stat : out Status);
   function Rate return Natural;

   package Link is new Device_Signature
     (Device, Acquire, Release, Write, Exchange, Start_Stream,
      Finish_Stream);

   --  A clock that moves 10 us at each look
   function Clock return Keel.Time.Time;
   procedure Wait_Until (Deadline : Keel.Time.Time);
   package Timer is new Keel.Time.Clock_Signature (Clock, Wait_Until);
end Fake_SD;
