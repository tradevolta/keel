--  SPDX-License-Identifier: Apache-2.0
--  Keel.FS.CRC: the three checksums storage uses. CRC-7 guards an SD
--  command and CRC-16 an SD data block (SD Physical Layer Simplified
--  Specification 9.10, 4.5); CRC-32 guards each key/value record.
--  All are computed a bit at a time: small, and fast enough here.
with Interfaces; use Interfaces;

package Keel.FS.CRC
  with Pure, SPARK_Mode
is
   --  x^7 + x^3 + 1, from zero, over the command's first five bytes.
   --  The command's last byte is the result shifted left, with bit 0
   --  set: 0x95 for CMD0.
   subtype CRC_7 is Byte range 0 .. 127;
   function CRC7 (Data : Byte_Array) return CRC_7;

   --  x^16 + x^12 + x^5 + 1 (CCITT), from zero, unreflected; sent
   --  after the 512 data bytes, most significant byte first
   function CRC16 (Data : Byte_Array; From : Unsigned_16 := 0)
     return Unsigned_16;

   --  The CRC-32 of zlib and Ethernet: reflected polynomial
   --  0xEDB88320, from all ones, inverted at the end. Update carries
   --  a running value across pieces; Start and Finish wrap it.
   Start : constant Unsigned_32 := 16#FFFF_FFFF#;
   function Update (C : Unsigned_32; Data : Byte_Array)
     return Unsigned_32;
   function Finish (C : Unsigned_32) return Unsigned_32 is (not C);
   function CRC32 (Data : Byte_Array) return Unsigned_32 is
     (Finish (Update (Start, Data)));
end Keel.FS.CRC;
