--  SPDX-License-Identifier: Apache-2.0
--  Models for the tests: an MCP2515 built from its data sheet
--  (DS20001801K), down to its SPI instructions (Table 12-1) and the
--  registers the driver touches, and a bus that can join two of
--  them. The bus moves one frame a Step and counts errors by
--  Keel.Bus.CAN.Confinement, so what it shows is what the rules
--  say, not what silicon measured.
with Keel;
with Keel.Bus.CAN;              use Keel.Bus.CAN;
with Keel.Bus.CAN.Confinement;
with Keel.Bus.SPI;
with Keel.DMA;
with Keel.Time;

package CAN_Models is
   subtype Byte is Keel.Bus.SPI.Byte;
   subtype Byte_Array is Keel.Bus.SPI.Byte_Array;

   type Chip_Index is range 1 .. 2;

   --  The SPI device for chip N: CS low from Acquire to Release
   type Device (N : Chip_Index) is limited null record;
   procedure Acquire (D : in out Device; Stat : out Keel.Status);
   procedure Release (D : in out Device);
   procedure Write (D : in out Device; Data : Byte_Array);
   procedure Exchange (D : in out Device; Data : in out Byte_Array);
   procedure Start_Stream
     (D     : in out Device;
      From  : Keel.DMA.Region;
      Count : Positive;
      Stat  : out Keel.Status);
   procedure Finish_Stream
     (D : in out Device; Done : out Keel.DMA.Receipt);
   package Link is new Keel.Bus.SPI.Device_Signature
     (Device, Acquire, Release, Write, Exchange, Start_Stream,
      Finish_Stream);

   --  A clock that moves on 10 us each time it is read
   function Clock return Keel.Time.Time;
   procedure Wait_Until (Deadline : Keel.Time.Time);
   package Timer is new Keel.Time.Clock_Signature (Clock, Wait_Until);

   --  Chip N powered with its reset values (Table 11-2), with a
   --  crystal of Crystal Hz; or not fitted: its SO floats, and reads
   --  0xFF
   procedure Power_On (N : Chip_Index; Crystal : Positive := 8_000_000);
   procedure Remove (N : Chip_Index);
   --  The two chips' CANH and CANL joined, or apart
   procedure Connect (Joined : Boolean);

   --  One frame time on the bus. A chip in Loopback takes its own
   --  frame back. Otherwise the chips with a frame waiting arbitrate,
   --  and the winner's frame reaches the other chip if that one's
   --  CNF registers and crystal make the same bit rate; it is
   --  acknowledged if that one is in
   --  Normal mode. An unacknowledged frame stays waiting, as the
   --  chip retries it. A bus-off chip comes back after
   --  Recovery_Steps steps: 128 x 11 bits is about 11 frame times.
   Recovery_Steps : constant := 11;
   procedure Step;

   function Register (N : Chip_Index; Address : Byte) return Byte;
   --  The bit rate chip N's CNF registers make from its crystal
   function Bit_Rate_Of (N : Chip_Index) return Natural;
   function Counters (N : Chip_Index) return Confinement.Counters;
   --  Bytes chip N has clocked on SPI, and transactions (CS lows)
   function SPI_Bytes (N : Chip_Index) return Natural;
   function Transactions (N : Chip_Index) return Natural;
   --  Frames that crossed the bus and were acknowledged
   function Delivered return Natural;
end CAN_Models;
