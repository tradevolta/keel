--  SPDX-License-Identifier: Apache-2.0
--  Keel.Flash.RP2350: a region of the Pico 2 W's 4 MB QSPI flash,
--  erased and programmed through the boot ROM (RP2350 datasheet,
--  5.4.8). XIP is off while the ROM works, so that part runs from
--  RAM, interrupts masked; core 1 and the DMA must keep off flash.
package Keel.Flash.RP2350 is
   Sector_Size : constant := 4_096;
   Page_Size : constant := 256;
   Flash_Size : constant := 4 * 1_024 * 1_024;

   --  The end of the program image, as an offset into flash
   function Image_End return Natural;

   --  Count sectors from sector First of the flash. Not_Supported
   --  from every operation if they overlap the image or run off the
   --  end of the flash.
   generic
      First : Natural;
      Count : Positive;
   package Region is
      function Usable return Boolean;
      procedure Read (Offset : Natural; Data : out Byte_Array);
      procedure Program
        (Offset : Natural; Data : Byte_Array; Stat : out Status);
      procedure Erase (S : Natural; Stat : out Status);
      package Signature is new Region_Signature
        (Sector_Size, Count, Read, Program, Erase);
   end Region;
end Keel.Flash.RP2350;
