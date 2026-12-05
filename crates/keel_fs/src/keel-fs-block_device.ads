--  SPDX-License-Identifier: Apache-2.0
--  Keel.FS.Block_Device: what a file system needs from a medium. It
--  reads and writes whole 512-byte blocks by number and knows how
--  many it has. Keel.FS.SD_SPI provides it on a board, a disk
--  image on the host.
generic
   type Device (<>) is limited private;
   with procedure Read
     (D : in out Device; N : Block_Number; Data : out Block;
      Stat : out Status);
   with procedure Write
     (D : in out Device; N : Block_Number; Data : Block;
      Stat : out Status);
   with function Blocks (D : Device) return Block_Number;
package Keel.FS.Block_Device
  with Pure, SPARK_Mode
is
   pragma Warnings (Off, Read);
   pragma Warnings (Off, Write);
   pragma Warnings (Off, Blocks);
end Keel.FS.Block_Device;
