--  SPDX-License-Identifier: Apache-2.0
--  A model of the ESP32 coprocessor on SPI: chip select bounds each
--  transaction, the slave shifts out a prepared frame, and after the
--  select rises it decodes the master's frame and prepares a reply.
--  The test injects CRC errors, dropped replies, truncated frames,
--  partial clocks and resets.
with Interfaces; use Interfaces;
with Keel;
with Keel.DMA;
with Keel.Bus.SPI;
with Keel.Net;

package Coprocessor_Model is
   subtype Byte is Unsigned_8;

   type Chip is limited record
      Pending : Keel.DMA.Receipt;
   end record;

   procedure Acquire (D : in out Chip; Stat : out Keel.Status);
   procedure Release (D : in out Chip);
   procedure Write (D : in out Chip; Data : Keel.Bus.SPI.Byte_Array);
   procedure Exchange (D : in out Chip; Data : in out Keel.Bus.SPI.Byte_Array);
   procedure Start_Stream
     (D : in out Chip; From : Keel.DMA.Region; Count : Positive;
      Stat : out Keel.Status);
   procedure Finish_Stream (D : in out Chip; Done : out Keel.DMA.Receipt);

   procedure Power_On;
   function Data_Ready return Boolean;
   function Frames_Of return Natural;
   function Last_Command return Interfaces.Unsigned_16;

   --  Fault injection, cleared by Power_On
   procedure Inject_CRC_Error (On : Boolean);
   procedure Inject_Drop_Reply (On : Boolean);
   procedure Inject_Truncate (On : Boolean);
   procedure Inject_Partial (Bytes : Natural);  --  0: off
   procedure Inject_Bad_Version (On : Boolean);

   --  Network and socket side
   procedure Set_Address (A : Keel.Net.IPv4_Address);
   procedure Peer_Accept (Slot : Byte);
   procedure Peer_Refuse (Slot : Byte);
   procedure Peer_Data (Slot : Byte; Data : Keel.Bus.SPI.Byte_Array);
   procedure Peer_Close (Slot : Byte);
   procedure Peer_Datagram
     (Slot : Byte; From : Keel.Net.IPv4_Address; Port : Unsigned_16;
      Data : Keel.Bus.SPI.Byte_Array);
   function Wire_Take (Slot : Byte) return Keel.Bus.SPI.Byte_Array;

   --  Matter: last attribute written
   function Matter_Started return Boolean;
   function Attr_Endpoint return Unsigned_16;
   function Attr_Cluster return Unsigned_32;
   function Attr_Id return Unsigned_32;
   function Attr_Value return Keel.Bus.SPI.Byte_Array;

   procedure Force_Reset;
end Coprocessor_Model;
