--  SPDX-License-Identifier: Apache-2.0
--  Keel.FS: storage that survives a reset. Blocks of 512 bytes on a
--  block device such as an SD card, the results the stores report,
--  and the byte arrays they share with Keel.Flash.
with Interfaces;
with Keel.Flash;

package Keel.FS
  with Pure, SPARK_Mode
is
   subtype Byte is Keel.Flash.Byte;
   subtype Byte_Array is Keel.Flash.Byte_Array;

   Block_Size : constant := 512;
   subtype Block is Byte_Array (0 .. Block_Size - 1);
   subtype Block_Number is Interfaces.Unsigned_32;

   --  What a store's operation comes back with.
   --  Not_Found: no such key or file.
   --  Full: no room, even after tidying up.
   --  Corrupt: the data on the medium makes no sense.
   --  Device_Error: the flash or the card refused an operation.
   --  Unsupported: a format the store doesn't handle, such as FAT12.
   --  Bad_Name: a key or a file name the store can't hold.
   type Result is
     (Ok, Not_Found, Full, Corrupt, Device_Error, Unsupported,
      Bad_Name);
end Keel.FS;
