--  SPDX-License-Identifier: Apache-2.0
--  Keel.Net.ATECC608B_Frames (experimental): ATECC608B packet CRC-16
--  and bounds, proved. Polynomial 0x8005, as in the CryptoAuthLib
--  atCRC and the ATECC608B datasheet command format.
with Interfaces; use Interfaces;

package Keel.Net.ATECC608B_Frames
  with SPARK_Mode
is
   Max_Packet : constant := 160;
   CRC_Length : constant := 2;

   function CRC16 (Data : Byte_Array) return Unsigned_16
     with Pre => Data'Length <= Max_Packet;

   function Packet_Valid (Packet : Byte_Array) return Boolean is
     (Packet'Length >= 4
      and then Packet'Length <= Max_Packet
      and then Natural (Packet (Packet'First)) = Packet'Length);

   procedure Append_CRC (Packet : in out Byte_Array; Last : in out Natural)
     with Pre => Last >= 1
                 and then Last <= Max_Packet
                 and then CRC_Length <= Packet'Length
                 and then Last <= Packet'Length - CRC_Length;
end Keel.Net.ATECC608B_Frames;
