--  SPDX-License-Identifier: Apache-2.0
--  A register model of the WIZnet W5500 (Datasheet v1.1.0) behind the
--  Keel.Bus.SPI device signature: it decodes each frame (address,
--  control byte, data) while the chip select is low, keeps the common
--  and socket registers and the socket buffers, and carries out the
--  Sn_CR commands. The test plays the network with the Peer_ calls.
with Interfaces; use Interfaces;
with Keel;
with Keel.DMA;
with Keel.Bus.SPI;

package W5500_Model is
   subtype Byte is Unsigned_8;
   subtype Socket is Natural range 0 .. 7;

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

   --  The test's side
   procedure Power_On;                        --  reset values
   procedure Set_Link (Up : Boolean);
   procedure Set_Version (V : Byte);
   function Common_Of (Address : Natural) return Byte;
   function Register_Of (S : Socket; Address : Natural) return Byte;
   function Register_16_Of (S : Socket; Address : Natural) return Unsigned_16;
   function Frames_Of return Natural;
   procedure Peer_Accept (S : Socket);
   procedure Peer_Refuse (S : Socket);
   procedure Peer_Time_Out (S : Socket);
   procedure Peer_Fin (S : Socket);
   procedure Peer_Reset (S : Socket);
   procedure Peer_Data (S : Socket; Data : Keel.Bus.SPI.Byte_Array);
   procedure Peer_Datagram
     (S : Socket; From : Keel.Bus.SPI.Byte_Array; Port : Unsigned_16;
      Data : Keel.Bus.SPI.Byte_Array);
   --  Bytes the chip sent, since the last call
   function Wire_Take (S : Socket) return Keel.Bus.SPI.Byte_Array;
   --  Every pointer of S's buffers set to P, as if after much traffic
   procedure Set_Pointers (S : Socket; P : Unsigned_16);
end W5500_Model;
