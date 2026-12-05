--  SPDX-License-Identifier: Apache-2.0
--  A disk image as a block device: the whole image in memory, read
--  from and saved to a file that mkfs.fat, fsck.fat and mtools work
--  on. Budget counts the block writes power lasts for; at zero,
--  Cuts.Power_Cut is raised and the block is not written.
with Ada.Streams;
with Keel;       use Keel;
with Keel.FS;    use Keel.FS;

package Image_Disk is
   subtype Image is Ada.Streams.Stream_Element_Array;
   type Image_Access is access Image;

   type Device is limited record
      Data   : Image_Access;
      Budget : Integer := -1;
      Writes : Natural := 0;
   end record;

   procedure Load (D : in out Device; Path : String);
   procedure Save (D : Device; Path : String);

   procedure Read
     (D : in out Device; N : Block_Number; Data : out Block;
      Stat : out Status);
   procedure Write
     (D : in out Device; N : Block_Number; Data : Block;
      Stat : out Status);
   function Blocks (D : Device) return Block_Number;
end Image_Disk;
